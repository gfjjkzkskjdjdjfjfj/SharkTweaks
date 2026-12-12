
import SwiftUI

struct CaskAnimatedToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        CaskAnimatedToggleRow(configuration: configuration)
    }
}

private struct CaskAnimatedToggleRow: View {
    let configuration: ToggleStyleConfiguration

    @AppStorage("caskStretchEnabled")
    private var animationEnabled = true

    @AppStorage("caskStretchDuration")
    private var animationDuration = 0.5

    @AppStorage("caskAnimationStyle")
    private var animationStyle = "stretch"

    @State private var scaleX: CGFloat = 1
    @State private var slideOffset: CGFloat = 0
    @State private var rowWidth: CGFloat = 320

    var body: some View {
        HStack(spacing: 12) {
            configuration.label

            Spacer(minLength: 12)

            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        configuration.isOn
                        ? Color.accentColor
                        : Color(.systemGray4)
                    )

                Circle()
                    .fill(Color.white)
                    .padding(2)
                    .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
            }
            .frame(width: 51, height: 31)
            .animation(.easeInOut(duration: 0.18), value: configuration.isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            configuration.isOn.toggle()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction {
            configuration.isOn.toggle()
        }
        .scaleEffect(x: scaleX, y: 1, anchor: .center)
        .offset(x: slideOffset)
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear {
                        rowWidth = geometry.size.width
                    }
                    .onChange(of: geometry.size.width) { _, newWidth in
                        rowWidth = newWidth
                    }
            }
        }
        .onAppear {
            playAnimation()
        }
        .onChange(of: animationEnabled) { _, enabled in
            if enabled {
                playAnimation()
            } else {
                resetAnimation()
            }
        }
        .onChange(of: animationStyle) { _, _ in
            if animationEnabled {
                playAnimation()
            }
        }
        .onChange(of: configuration.isOn) { _, _ in
            playAnimation()
        }
    }

    private func playAnimation() {
        resetAnimation()

        guard animationEnabled else { return }

        switch animationStyle {
        case "slide":
            slideOffset = rowWidth
        default:
            scaleX = 0.01
        }

        DispatchQueue.main.async {
            withAnimation(
                .easeOut(
                    duration: max(0.1, min(animationDuration, 2.0))
                )
            ) {
                scaleX = 1
                slideOffset = 0
            }
        }
    }

    private func resetAnimation() {
        var transaction = Transaction()
        transaction.disablesAnimations = true

        withTransaction(transaction) {
            scaleX = 1
            slideOffset = 0
        }
    }
}
