
import SwiftUI
import UIKit

struct CaskStretchModifier: ViewModifier {
    @AppStorage("caskStretchEnabled")
    private var enabled = true

    @AppStorage("caskStretchDuration")
    private var duration = 0.5

    @AppStorage("caskAnimationStyle")
    private var animationStyle = "stretch"

    @State private var scaleX: CGFloat = 1.0
    @State private var slideOffset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(
                x: scaleX,
                y: 1.0,
                anchor: .center
            )
            .offset(x: slideOffset)
            .onAppear {
                playAnimation()
            }
            .onChange(of: enabled) { _, newValue in
                if newValue {
                    playAnimation()
                } else {
                    resetAnimation()
                }
            }
            .onChange(of: animationStyle) { _, _ in
                if enabled {
                    playAnimation()
                }
            }
    }

    private func playAnimation() {
        resetAnimation()

        guard enabled else {
            return
        }

        switch animationStyle {
        case "slide":
            slideOffset = max(
                UIScreen.main.bounds.width,
                320
            )

        default:
            scaleX = 0.01
        }

        DispatchQueue.main.async {
            withAnimation(
                .easeOut(
                    duration: max(0.1, min(duration, 2.0))
                )
            ) {
                scaleX = 1.0
                slideOffset = 0
            }
        }
    }

    private func resetAnimation() {
        scaleX = 1.0
        slideOffset = 0
    }
}

extension View {
    func caskStretch() -> some View {
        modifier(CaskStretchModifier())
    }
}
