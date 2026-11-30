import SwiftUI

@main
struct StarterApp: App {
    var body: some Scene {
        WindowGroup {
            Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "")
                .padding(40)
        }
    }
}
