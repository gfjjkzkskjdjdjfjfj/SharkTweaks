import SwiftUI

@main
struct SharkTweaksApp: App {
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(mgr)
                .overlay {
                    if mgr.shouldRespring {
                        RespringView()
                            .brightness(-1.0)
                            .ignoresSafeArea()
                    }
                }
        }
    }
}
