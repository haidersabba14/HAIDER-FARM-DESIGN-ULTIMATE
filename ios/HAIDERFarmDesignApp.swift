import SwiftUI

@main
struct HAIDERFarmDesignApp: App {
    @StateObject private var store = FarmStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.darkMode ? .dark : .light)
        }
    }
}