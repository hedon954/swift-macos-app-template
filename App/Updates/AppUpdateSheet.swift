import SwiftUI

struct AppUpdateSheet: View {
    @ObservedObject var updates: AppUpdateCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.title2.weight(.semibold))
            Text("当前版本 \(updates.version)").foregroundStyle(.secondary)
            switch updates.status {
            case let .available(offer):
                ScrollView {
                    MarkdownText(markdown: offer.notes.isEmpty ? "这个版本没有发布说明。" : offer.notes)
                }
                .frame(minHeight: 140, maxHeight: 260)
            case .checking:
                ProgressView("正在查询官方发布…").controlSize(.small)
            case let .failed(message):
                Text(message).foregroundStyle(.secondary).textSelection(.enabled)
            default:
                EmptyView()
            }
            Toggle("启动时检查更新", isOn: $updates.checksOnLaunch)
            if case let .available(offer) = updates.status {
                UpdateInstallControls(updates: updates, offer: offer) {
                    updates.showsSheet = false
                    updates.showsBanner = false
                }
            } else {
                HStack {
                    Spacer()
                    Button("关闭") { updates.showsSheet = false }
                    if case .failed = updates.status {
                        Button("重试") { Task { await updates.checkManually() } }
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private var title: String {
        switch updates.status {
        case let .available(offer): "发现新版本 " + offer.version
        case .checking: "正在检查更新"
        case .upToDate: "已是最新版本"
        default: "检查更新"
        }
    }
}

struct UpdateInstallControls: View {
    @ObservedObject var updates: AppUpdateCenter
    let offer: AppUpdateOffer
    var dismiss: (() -> Void)?

    var body: some View {
        if updates.isInstalling {
            ProgressView("正在退出并更新应用…")
        } else if let fraction = updates.downloadFraction {
            ProgressView(value: fraction) { Text(fraction >= 1 ? "正在校验安装包…" : "正在下载更新…") }
            Button("取消", action: updates.cancelInstall)
        } else {
            if !updates.installMessage.isEmpty {
                Text(updates.installMessage).foregroundStyle(.secondary).textSelection(.enabled)
            }
            HStack {
                if offer.asset == nil || !updates.installMessage.isEmpty {
                    Link("打开发行页", destination: offer.url)
                }
                Spacer()
                if let dismiss {
                    Button("稍后", action: dismiss)
                }
                if offer.asset != nil {
                    Button("立即更新", action: updates.installCurrentOffer)
                        .buttonStyle(.borderedProminent)
                } else {
                    Text("此版本没有可校验的 DMG。").foregroundStyle(.secondary)
                }
            }
        }
    }
}
