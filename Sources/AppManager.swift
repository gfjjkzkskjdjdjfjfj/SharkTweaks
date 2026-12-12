import SwiftUI
import Combine

final class AppManager: ObservableObject {
    static let shared = AppManager()
    @Published var shouldRespring = false
    private init() {}
}
