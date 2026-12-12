import SwiftUI

@main
struct worse_queryApp: App {
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            TabView { // Добавляем вкладки, как в Erosion
                ContentView()
                    .tabItem { Label("Logs", systemImage: "terminal") }
                
                TweaksView() // Твой экран с твиками (создай его, если еще нет)
                    .tabItem { Label("Tweaks", systemImage: "wrench.and.screwdriver") }
            }
            .environmentObject(mgr)
            .overlay {
                // Глобальный оверлей для респринга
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
