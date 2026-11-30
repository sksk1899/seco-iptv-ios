import SwiftUI

@main
struct SECOIPTVApp: App {
    @StateObject private var store = IPTVStore()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store).preferredColorScheme(.dark)
        }
    }
}
