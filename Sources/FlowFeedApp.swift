import SwiftUI

@main
struct FlowFeedApp: App {
    @StateObject private var library = MediaLibrary()

    var body: some Scene {
        WindowGroup {
            FeedView()
                .environmentObject(library)
                .preferredColorScheme(.dark)
        }
    }
}
