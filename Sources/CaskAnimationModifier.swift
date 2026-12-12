
import SwiftUI

struct CaskStretchModifier: ViewModifier {
    @AppStorage("caskStretchEnabled")
    private var enabled = true

    @AppStorage("caskStretchDuration")
    private var duration = 0.5

    @State private var scaleX: CGFloat = 1.0

    func body(content: Content) -> some View {
        content
            .scaleEffect(
                x: scaleX,
                y: 1.0,
                anchor: .center
            )
            .onAppear {
                playAnimation()
            }
            .onChange(of: enabled) { _, newValue in
                if newValue {
                    playAnimation()
                } else {
                    scaleX = 1.0
                }
            }
    }

    private func playAnimation() {
        guard enabled else {
            scaleX = 1.0
            return
        }

        scaleX = 0.01

        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: duration)) {
                scaleX = 1.0
            }
        }
    }
}

extension View {
    func caskStretch() -> some View {
        modifier(CaskStretchModifier())
    }
}
