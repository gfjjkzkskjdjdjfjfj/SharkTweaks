import SwiftUI

@main
struct worse_queryApp: App {
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("Logs", systemImage: "terminal") }
                
                Text("Tweaks Screen (Not Implemented)")
                    .tabItem { Label("Tweaks", systemImage: "wrench.and.screwdriver") }
            }
            .environmentObject(mgr)
            .overlay {
                if mgr.shouldRespring {
                    ZStack {
                        Color.black.ignoresSafeArea()
                        RespringView()
                            .frame(width: 1, height: 1)
                            .opacity(0.01)
                    }
                }
            }
        }
    }
}
