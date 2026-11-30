import CryptoKit
import Foundation
import Security

enum InstallFailure: String, LocalizedError {
    case location = "请把 App 移到可写的「应用程序」目录后重试，也可从发布页手动安装。"
    case download = "下载更新失败，请稍后重试。"
    case checksum = "磁盘映像的 SHA-256 校验失败。"
    case package = "安装包的签名、应用标识或版本与本次更新不符。"
    case replace = "无法准备或替换应用，保留了当前版本。"

    var errorDescription: String? {
        rawValue
    }
}

enum AppUpdateInstaller {
    static func prepare(
        asset: UpdateAsset, version: String, target: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        let manager = FileManager.default
        let parent = target.deletingLastPathComponent()
        guard manager.isWritableFile(atPath: parent.path),
              !target.path.contains("/AppTranslocation/"),
              try target.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly != true
        else { throw InstallFailure.location }

        let delegate = DownloadProgress(report: progress)
        let (image, response) = try await URLSession.shared.download(from: asset.url, delegate: delegate)
        defer { try? manager.removeItem(at: image) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw InstallFailure.download }
        try verifyDigest(at: image, expected: asset.sha256)
        let stage = parent.appending(component: ".app-update-" + UUID().uuidString)
        try manager.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            let mount = stage.appending(component: "volume")
            try manager.createDirectory(at: mount, withIntermediateDirectories: false)
            try command("/usr/bin/hdiutil", ["attach", "-readonly", "-nobrowse", "-mountpoint", mount.path, image.path])
            // Detach before handing the staged app to the relaunch helper.
            defer { try? command("/usr/bin/hdiutil", ["detach", "-force", mount.path]) }
            let apps = try manager.contentsOfDirectory(at: mount, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "app" }
            guard apps.count == 1, let source = apps.first,
                  try source.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
            else { throw InstallFailure.package }
            let candidate = stage.appending(component: "Candidate.app")
            try command("/usr/bin/ditto", [source.path, candidate.path])
            try validate(candidate, replacing: target, version: version)
            try Task.checkCancellation()
            return stage
        } catch {
            // A mounted volume is read-only. Never recursively traverse it during cleanup.
            if (try? URL(fileURLWithPath: stage.path + "/volume").resourceValues(forKeys: [.isVolumeKey]).isVolume) != true {
                try? manager.removeItem(at: stage)
            }
            throw error
        }
    }

    static func verifyDigest(at file: URL, expected: String) throws {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1024 * 1024), !data.isEmpty {
            try Task.checkCancellation()
            hasher.update(data: data)
        }
        guard hasher.finalize().map({ String(format: "%02x", $0) }).joined() == expected else { throw InstallFailure.checksum }
    }

    static func validate(_ candidate: URL, replacing target: URL, version: String) throws {
        guard let old = Bundle(url: target), let new = Bundle(url: candidate),
              let identifier = old.bundleIdentifier, new.bundleIdentifier == identifier,
              let newVersion = new.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let actual = AppVersion(newVersion), actual == AppVersion(version),
              let oldVersion = old.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let installed = AppVersion(oldVersion), installed < actual else { throw InstallFailure.package }

        try command("/usr/bin/codesign", ["--verify", "--deep", "--strict", candidate.path])
        var oldCode: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(target as CFURL, [], &oldCode) == errSecSuccess, let oldCode,
              SecCodeCopySigningInformation(oldCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
        else { throw InstallFailure.package }
        // Ad-hoc builds have no signing certificate. Certificate-signed builds retain their designated requirement.
        if (info as NSDictionary?)?[kSecCodeInfoCertificates] != nil {
            var requirement: SecRequirement?
            var newCode: SecStaticCode?
            guard SecCodeCopyDesignatedRequirement(oldCode, [], &requirement) == errSecSuccess, let requirement,
                  SecStaticCodeCreateWithPath(candidate as CFURL, [], &newCode) == errSecSuccess, let newCode,
                  SecStaticCodeCheckValidity(newCode, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), requirement) == errSecSuccess
            else { throw InstallFailure.package }
        }
    }

    static func scheduleRelaunch(stage: URL, target: URL) throws -> Process {
        guard let script = Bundle.main.url(forResource: "relaunch-update", withExtension: "sh") else { throw InstallFailure.replace }
        let helper = stage.appending(component: "relaunch.sh")
        try FileManager.default.copyItem(at: script, to: helper)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nohup")
        process.arguments = ["/bin/bash", helper.path, String(getpid()), target.path, stage.path]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    private static func command(_ path: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw InstallFailure.package }
    }
}

private final class DownloadProgress: NSObject, URLSessionDownloadDelegate {
    let report: @Sendable (Double) -> Void
    init(report: @escaping @Sendable (Double) -> Void) {
        self.report = report
    }

    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void)
    {
        let host = request.url?.host?.lowercased() ?? ""
        let trusted = request.url?.scheme == "https" && (host == "github.com" || host.hasSuffix(".githubusercontent.com"))
        completionHandler(trusted ? request : nil)
    }

    func urlSession(_: URLSession, downloadTask _: URLSessionDownloadTask, didFinishDownloadingTo _: URL) {}

    func urlSession(_: URLSession, downloadTask _: URLSessionDownloadTask, didWriteData _: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64)
    {
        if totalBytesExpectedToWrite > 0 {
            report(min(1, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        }
    }
}
