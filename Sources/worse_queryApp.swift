import SwiftUI

@main
struct worse_queryApp: App {
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(mgr)
                .overlay {
                    if mgr.shouldRespring {
                        // ТОЧНО КАК В EROSION: WebView на весь экран, и затемняем его
                        RespringView()
                            .brightness(-1.0)
                            .ignoresSafeArea()
                    }
                }
        }
    }
}
