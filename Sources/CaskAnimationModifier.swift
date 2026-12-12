

import SwiftUI

struct CaskStretchModifier: ViewModifier {
    @AppStorage("caskStretchEnabled")
    private var enabled = true

    @State private var visible = false

    private let duration: Double = 0.5

    func body(content: Content) -> some View {
        content
            .scaleEffect(
                enabled && !visible
                    ? CGAffineTransform(scaleX: 0.01, y: 1.0).scaleX
                    : 1.0,
                anchor: .center
            )
            .onAppear {
                guard enabled else {
                    visible = true
                    return
                }

                visible = false

                DispatchQueue.main.async {
                    withAnimation(.easeOut(duration: duration)) {
                        visible = true
                    }
                }
            }
            .onChange(of: enabled) { _, newValue in
                if newValue {
                    visible = false

                    DispatchQueue.main.async {
                        withAnimation(.easeOut(duration: duration)) {
                            visible = true
                        }
                    }
                } else {
                    visible = true
                }
            }
    }
}

extension View {
    func caskStretch() -> some View {
        modifier(CaskStretchModifier())
    }
}
