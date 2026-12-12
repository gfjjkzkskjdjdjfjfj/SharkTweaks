
import SwiftUI

final class CaskSettings: ObservableObject {
    static let shared = CaskSettings()

    @AppStorage("caskStretchEnabled")
    var stretchEnabled = false

    private init() {}
}
