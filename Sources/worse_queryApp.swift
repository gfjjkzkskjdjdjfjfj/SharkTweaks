import SwiftUI

// ============================================================================
// MARK: - Менеджер приложения (для управления Respring)
// ============================================================================

final class AppManager: ObservableObject {
    static let shared = AppManager()
    
    @Published var shouldRespring = false
    
    private init() {}
}

// ============================================================================
// MARK: - Main App
// ============================================================================

@main
struct worse_queryApp: App {
    // Инициализируем менеджер и подписываемся на его изменения
    @StateObject private var mgr = AppManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(mgr) // Прокидываем менеджер внутрь ContentView
                .overlay {
                    // Если флаг true — накладываем RespringView поверх всего
                    if mgr.shouldRespring {
                        ZStack {
                            Color.black.ignoresSafeArea()
                            
                            // WebView, который вызывает перегрузку ресурсов
                            RespringView()
                                .frame(width: 1, height: 1) // Делаем его невидимым, но активным
                                .opacity(0.01)
                        }
                    }
                }
        }
    }
}
