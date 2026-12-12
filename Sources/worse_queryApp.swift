import SwiftUI

final class AppManager: ObservableObject {
    static let shared = AppManager()
    @Published var shouldRespring = false
    private init() {}
}

@main
struct worse_queryApp: App {
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("Logs", systemImage: "terminal") }
                
                // Если у тебя еще нет TweaksView, пока оставь пустой Text
                // TweaksView()
                Text("Tweaks Screen")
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
