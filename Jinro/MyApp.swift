import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView().tint(NightTheme.gold).font(NightType.ui(.body))
        }
    }
}
