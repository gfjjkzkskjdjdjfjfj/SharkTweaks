
import SwiftUI

enum CaskStretch {
    static let duration: Double = 0.5

    static func animate(_ enabled: Bool) -> AnyTransition {
        guard enabled else {
            return .identity
        }

        return .scale(
            scale: 0.01,
            anchor: .center
        )
    }

    static let animation: Animation = .easeOut(
        duration: duration
    )
}
