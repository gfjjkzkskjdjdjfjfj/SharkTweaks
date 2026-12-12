
import SwiftUI
import UIKit

struct CaskStretchModifier: ViewModifier {
    @AppStorage("caskStretchEnabled")
    private var enabled = true

    @AppStorage("caskStretchDuration")
    private var duration = 0.5

    @AppStorage("caskAnimationStyle")
    private var animationStyle = "stretch"

    func body(content: Content) -> some View {
        content
            .background {
                CaskCellAnimationProbe(
                    enabled: enabled,
                    duration: duration,
                    style: animationStyle
                )
                .frame(width: 0, height: 0)
            }
    }
}

extension View {
    func caskStretch() -> some View {
        modifier(CaskStretchModifier())
    }
}

// MARK: - UIKit Cell Probe

struct CaskCellAnimationProbe: UIViewRepresentable {
    let enabled: Bool
    let duration: Double
    let style: String

    func makeUIView(context: Context) -> CaskProbeView {
        let view = CaskProbeView()
        view.configure(
            enabled: enabled,
            duration: duration,
            style: style
        )
        return view
    }

    func updateUIView(
        _ uiView: CaskProbeView,
        context: Context
    ) {
        uiView.configure(
            enabled: enabled,
            duration: duration,
            style: style
        )
    }
}

// MARK: - Probe View

final class CaskProbeView: UIView {
    private var animationEnabled = true
    private var animationDuration: Double = 0.5
    private var animationStyle = "stretch"

    private var configurationKey = ""

    private weak var lastAnimatedCell: UITableViewCell?

    override init(frame: CGRect) {
        super.init(frame: frame)

        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override var intrinsicContentSize: CGSize {
        .zero
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()

        if window != nil {
            scheduleAnimation()
        } else {
            lastAnimatedCell = nil
        }
    }

    func configure(
        enabled: Bool,
        duration: Double,
        style: String
    ) {
        let newKey = "\(enabled)-\(duration)-\(style)"

        animationEnabled = enabled
        animationDuration = duration
        animationStyle = style

        guard configurationKey != newKey else {
            return
        }

        configurationKey = newKey
        lastAnimatedCell = nil

        scheduleAnimation()
    }

    private func scheduleAnimation() {
        guard animationEnabled, window != nil else {
            return
        }

        DispatchQueue.main.async { [weak self] in
            guard let self,
                  self.animationEnabled,
                  let cell = self.findTableViewCell(),
                  cell !== self.lastAnimatedCell else {
                return
            }

            self.lastAnimatedCell = cell
            self.animate(cell)
        }
    }

    private func findTableViewCell() -> UITableViewCell? {
        var current = superview

        while let view = current {
            if let cell = view as? UITableViewCell {
                return cell
            }

            current = view.superview
        }

        return nil
    }

    private func animate(_ cell: UITableViewCell) {
        let originalTransform = cell.transform

        let initialTransform: CGAffineTransform

        switch animationStyle {
        case "slide":
            let distance = max(cell.bounds.width, 320)

            initialTransform = originalTransform.concatenating(
                CGAffineTransform(
                    translationX: distance,
                    y: 0
                )
            )

        default:
            initialTransform = originalTransform.concatenating(
                CGAffineTransform(
                    scaleX: 0.01,
                    y: 1.0
                )
            )
        }

        cell.transform = initialTransform

        UIView.animate(
            withDuration: max(0.1, animationDuration),
            delay: 0,
            options: [
                .allowUserInteraction,
                .allowAnimatedContent,
                .curveEaseOut
            ],
            animations: {
                cell.transform = originalTransform
            }
        )
    }
}
