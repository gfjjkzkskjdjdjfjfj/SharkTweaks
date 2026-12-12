
import SwiftUI

struct CaskStretchModifier: ViewModifier {
    @AppStorage("caskStretchEnabled")
    private var enabled = false

    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(
                enabled && !visible ? 0.01 : 1.0,
                anchor: .center
            )
            .onAppear {
                guard enabled else {
                    visible = true
                    return
                }

                withAnimation(.easeOut(duration: 0.5)) {
                    visible = true
                }
            }
            .onChange(of: enabled) { _, newValue in
                if !newValue {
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
