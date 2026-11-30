import Combine
import Foundation

@MainActor
final class AppUpdateCenter: ObservableObject {
    enum Status: Equatable {
        case idle, checking, upToDate
        case available(AppUpdateOffer)
        case failed(String)
    }

    @Published private(set) var status: Status = .idle
    @Published var showsBanner = false
    @Published var checksOnLaunch: Bool {
        didSet { defaults.set(checksOnLaunch, forKey: preferenceKey) }
    }

    let repository: ReleaseRepository?
    let version: String
    private let defaults: UserDefaults
    private let preferenceKey: String
    private let lastAttemptKey: String
    private let lookup: @Sendable (ReleaseRepository, String) async throws -> AppUpdateOffer?
    private var didStartAutomatic = false

    init(
        repository: ReleaseRepository? = ReleaseRepository(Bundle.main.object(forInfoDictionaryKey: "UpdateRepository") as? String),
        version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        defaults: UserDefaults = .standard,
        lookup: @escaping @Sendable (ReleaseRepository, String) async throws -> AppUpdateOffer? = GitHubReleaseFeed.check
    ) {
        self.repository = repository
        self.version = version
        self.defaults = defaults
        self.lookup = lookup
        #if DEBUG
            let key = "app_update.debug"
            let defaultEnabled = false
        #else
            let key = "app_update.release"
            let defaultEnabled = true
        #endif
        preferenceKey = key + ".check_on_launch"
        lastAttemptKey = key + ".last_attempt." + (repository?.slug ?? "")
        checksOnLaunch = defaults.object(forKey: preferenceKey) as? Bool ?? defaultEnabled
    }

    func startIfNeeded(now: Date = .now) async {
        guard !didStartAutomatic else { return }
        didStartAutomatic = true
        guard checksOnLaunch, repository != nil else { return }
        if let last = defaults.object(forKey: lastAttemptKey) as? Date,
           (0 ..< 86400).contains(now.timeIntervalSince(last))
        {
            return
        }
        await check(automatic: true, now: now)
    }

    func checkManually() async {
        await check(automatic: false, now: .now)
    }

    private func check(automatic: Bool, now: Date) async {
        guard let repository, status != .checking else { return }
        defaults.set(now, forKey: lastAttemptKey)
        status = .checking
        showsBanner = false
        do {
            if let offer = try await lookup(repository, version) {
                status = .available(offer)
                showsBanner = automatic
            } else {
                status = automatic ? .idle : .upToDate
            }
        } catch {
            status = automatic ? .idle : .failed(error.localizedDescription)
        }
    }
}
