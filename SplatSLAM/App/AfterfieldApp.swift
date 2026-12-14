import SwiftUI

@main
struct AfterfieldApp: App {
    @AppStorage(AppLanguage.preferenceKey) private var language: AppLanguage = .system

    var body: some Scene {
        WindowGroup {
            ContentView().environment(\.locale, language.locale)
        }
    }
}
