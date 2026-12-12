import SwiftUI

@main
struct KreditrechnerApp: App {
    @StateObject private var store = LoanStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
