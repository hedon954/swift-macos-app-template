import SwiftUI

enum SettingsDestination {
    case general, update
}

struct SettingsView: View {
    @Binding var destination: SettingsDestination
    @ObservedObject var updates: AppUpdateCenter

    var body: some View {
        NavigationSplitView {
            List(selection: $destination) {
                Label("通用", systemImage: "gearshape").tag(SettingsDestination.general)
                if updates.repository != nil {
                    Label("更新", systemImage: "arrow.down.circle").tag(SettingsDestination.update)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 260)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .navigationSplitViewColumnWidth(min: 520, ideal: 730)
        }
        .navigationTitle(title)
        .toolbar { pageTitle }
    }

    private var title: String {
        destination == .general ? "通用" : "更新"
    }

    @ToolbarContentBuilder private var pageTitle: some ToolbarContent {
        let item = ToolbarItem(placement: .principal) { Text(title).font(.headline) }
        #if compiler(>=6.2)
            if #available(macOS 26, *) {
                item.sharedBackgroundVisibility(.hidden)
            } else {
                item
            }
        #else
            item
        #endif
    }

    @ViewBuilder
    private var detail: some View {
        if destination == .update, updates.repository != nil {
            AppUpdateSettingsPage(updates: updates)
        } else {
            Form {
                Section("当前版本") {
                    LabeledContent("版本", value: updates.version)
                    LabeledContent("构建号", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
                }
            }
            .formStyle(.grouped)
        }
    }
}

struct AppUpdateSettingsPage: View {
    @ObservedObject var updates: AppUpdateCenter

    var body: some View {
        Form {
            Section("当前版本") {
                LabeledContent("版本", value: updates.version)
                Toggle("启动时检查更新", isOn: $updates.checksOnLaunch)
            }

            Section {
                Button(updates.status == .checking ? "正在检查…" : "检查更新") {
                    Task { await updates.checkManually() }
                }
                .disabled(updates.status == .checking)
                switch updates.status {
                case .checking:
                    ProgressView("正在查询官方发布…").controlSize(.small)
                case .upToDate:
                    Text("已是最新版本 \(updates.version)。")
                case let .failed(message):
                    Text(message).foregroundStyle(.secondary).textSelection(.enabled)
                default:
                    EmptyView()
                }
            }

            if case let .available(offer) = updates.status {
                Section("可用更新") {
                    LabeledContent("新版本", value: offer.version)
                    if !offer.notes.isEmpty {
                        Text(offer.notes).textSelection(.enabled)
                    }
                    Link("查看发行说明并下载", destination: offer.url)
                }
            }
        }
        .formStyle(.grouped)
    }
}
