import SwiftUI
import UIKit

// MARK: - iOS 18 style switch

/// A toggle style that mimics the iOS 18 switch: green capsule, white thumb
/// with a soft shadow and a spring animation.
struct IOS18ToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        IOS18ToggleRow(configuration: configuration)
    }
}

private struct IOS18ToggleRow: View {
    let configuration: ToggleStyleConfiguration

    var body: some View {
        HStack(spacing: 12) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(
                        configuration.isOn
                        ? Color(red: 0.20, green: 0.78, blue: 0.35)
                        : Color(.systemGray4)
                    )
                    .frame(width: 51, height: 31)
                    .animation(.easeInOut(duration: 0.18), value: configuration.isOn)

                Circle()
                    .fill(Color.white)
                    .frame(width: 27, height: 27)
                    .shadow(color: .black.opacity(0.16), radius: 2, x: 0, y: 1)
                    .padding(2)
                    .offset(x: configuration.isOn ? 20 : 0)
                    .animation(
                        .spring(response: 0.28, dampingFraction: 0.78),
                        value: configuration.isOn
                    )
            }
            .frame(width: 51, height: 31)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            UISelectionFeedbackGenerator().selectionChanged()
            configuration.isOn.toggle()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction {
            configuration.isOn.toggle()
        }
    }
}

/// Segmented picker drawn the iOS 18 way: a rounded gray track with a white
/// sliding selector instead of the newer glass pill.
struct IOS18SegmentedPicker<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selection
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                                    .shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            Color(.tertiarySystemFill),
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
    }
}

/// Small action buttons used inside backup rows.
struct SharkCompactButton: View {
    let title: String
    let tint: Color
    let ios18: Bool
    let action: () -> Void

    var body: some View {
        if ios18 {
            Button(action: action) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        tint.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        } else {
            Button(title, action: action)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(tint)
        }
    }
}

// MARK: - iOS 18 style modifiers

extension View {
    /// Applies the in-app iOS 18 look to a Form without affecting the rest of iOS.
    @ViewBuilder
    func sharkFormStyle(ios18: Bool) -> some View {
        if ios18 {
            self
                .scrollContentBackground(.hidden)
                .background(Color(.systemGroupedBackground).ignoresSafeArea())
                .toggleStyle(IOS18ToggleStyle())
        } else {
            self
        }
    }

    /// iOS 18 grouped row background. No-op when the style switch is off.
    @ViewBuilder
    func sharkRowBackground(_ ios18: Bool) -> some View {
        if ios18 {
            self.listRowBackground(Color(.secondarySystemGroupedBackground))
        } else {
            self
        }
    }
}

// MARK: - iOS 18 style alert

struct SharkAlertTextField {
    let placeholder: String
    let text: Binding<String>
}

struct SharkAlertButton: Identifiable {
    let id = UUID()
    let title: String
    let role: ButtonRole?
    let requiresNonEmptyText: Bool
    let action: () -> Void

    init(
        _ title: String,
        role: ButtonRole? = nil,
        requiresNonEmptyText: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.role = role
        self.requiresNonEmptyText = requiresNonEmptyText
        self.action = action
    }
}

struct SharkAlertPayload: Identifiable {
    let id = UUID()
    let title: String
    let message: String?
    let textField: SharkAlertTextField?
    let buttons: [SharkAlertButton]

    init(
        title: String,
        message: String? = nil,
        textField: SharkAlertTextField? = nil,
        buttons: [SharkAlertButton]
    ) {
        self.title = title
        self.message = message
        self.textField = textField
        self.buttons = buttons
    }
}

/// Custom iOS 18 style alert: centered frosted card, rounded corners,
/// stacked full-width actions separated by hairlines.
struct SharkAlertOverlay: View {
    let payload: SharkAlertPayload
    let onDismiss: () -> Void

    @State private var appeared = false
    @FocusState private var textFieldFocused: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                VStack(spacing: 7) {
                    Text(payload.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)

                    if let message = payload.message, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 22)
                .padding(.horizontal, 20)
                .padding(.bottom, payload.textField == nil ? 18 : 12)

                if let field = payload.textField {
                    TextField(field.placeholder, text: field.text)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                        .focused($textFieldFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            if let primary = payload.buttons.first(where: { $0.role != .cancel }) {
                                apply(primary)
                            }
                        }
                }

                Divider().opacity(0.45)

                ForEach(payload.buttons.indices, id: \.self) { index in
                    alertButtonRow(index: index, button: payload.buttons[index])
                }
            }
            .frame(maxWidth: 300)
            .background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: 30, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.26), lineWidth: 0.6)
            )
            .shadow(color: .black.opacity(0.30), radius: 32, x: 0, y: 14)
            .scaleEffect(appeared ? 1 : 0.94)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                appeared = true
            }
            if payload.textField != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    textFieldFocused = true
                }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    @ViewBuilder
    private func alertButtonRow(index: Int, button: SharkAlertButton) -> some View {
        if index > 0 {
            Divider().opacity(0.45)
        }
        let disabled = isDisabled(button)
        Button {
            apply(button)
        } label: {
            Text(button.title)
                .font(.system(size: 17, weight: button.role == .cancel ? .semibold : .regular))
                .foregroundStyle(color(for: button))
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    private func isDisabled(_ button: SharkAlertButton) -> Bool {
        guard button.requiresNonEmptyText else { return false }
        let text = payload.textField?.text.wrappedValue ?? ""
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func color(for button: SharkAlertButton) -> Color {
        if button.role == .destructive {
            return .red
        }
        return .blue
    }

    private func apply(_ button: SharkAlertButton) {
        guard !isDisabled(button) else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        button.action()
        withAnimation(.easeOut(duration: 0.18)) {
            onDismiss()
        }
    }
}
