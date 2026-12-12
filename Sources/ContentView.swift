
import SwiftUI
import Darwin

struct ContentView: View {
    @EnvironmentObject var appMgr: AppManager
    @StateObject private var manager = GestaltManager.shared
    @StateObject private var console = Console()

    @State private var realModel = "Loading..."
    
    @State private var showRenameAlert = false
    @State private var backupToRename: GestaltBackup?
    @State private var newBackupName = ""

    @State private var showDeleteAlert = false
    @State private var backupToDelete: GestaltBackup?

    @State private var showStartupAlert = false
    @State private var startupAlertTitle = ""
    @State private var startupAlertMessage = ""
    @State private var didPerformStartupCheck = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Real Model")
                        Spacer()
                        Text(realModel)
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }

                    HStack {
                        Text("Current Model")
                        Spacer()
                        Text(manager.currentModelName)
                            .foregroundColor(.secondary)
                    }

                    TextField("New Model Name", text: $manager.newModelName)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)

                } header: {
                    Text("Device Spoofing")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Liquid Glass Effects")
                            .font(.body)

                        Picker("Liquid Glass Mode", selection: $manager.liquidGlassMode) {
                            ForEach(LiquidGlassMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text("Force full rendering or use reduced effects to save battery.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)

                    Button("Force Disable via SwiftUI Flag") {
                        manager.forceDisableSwiftUISolarium()
                    }
                    .foregroundColor(.blue)

                    ForEach(GestaltPreset.all) { preset in
                        Toggle(isOn: Binding(
                            get: { manager.activePresets[preset.id] ?? false },
                            set: { manager.activePresets[preset.id] = $0 }
                        )) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preset.title)
                                Text(preset.description)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Tweaks")
                } footer: {
                    Text("A backup is automatically created when you press Apply.")
                }

                Section {
                    Button("Apply Changes") {
                        manager.applyChanges()
                    }
                    .disabled(manager.isBusy)

                    Button("Respring") {
                        appMgr.shouldRespring = true
                    }
                }

                Section {
                    ForEach(manager.backups) { backup in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(backup.name)
                                .font(.headline)

                            Text(backup.date.formatted(
                                date: .abbreviated,
                                time: .shortened
                            ))
                            .font(.caption)
                            .foregroundColor(.secondary)

                            HStack(spacing: 12) {
                                Button("Restore") {
                                    manager.restoreBackup(backup)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("Rename") {
                                    backupToRename = backup
                                    newBackupName = backup.name
                                    showRenameAlert = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("Delete") {
                                    backupToDelete = backup
                                    showDeleteAlert = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Backups")
                }

                Section("Console Log") {
                    ScrollViewReader { proxy in
                        ScrollView {
                            Text(console.output)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id("bottom")
                        }
                        .frame(height: 150)
                        .onChange(of: console.output) { _, _ in
                            withAnimation {
                                proxy.scrollTo("bottom", anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .navigationTitle("SharkTweaks")
            .overlay {
                if manager.isBusy {
                    ProgressView()
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(10)
                }
            }
            .alert(startupAlertTitle, isPresented: $showStartupAlert) {
                Button("OK") {
                    exit(0)
                }
            } message: {
                Text(startupAlertMessage)
            }
            .alert("Rename Backup", isPresented: $showRenameAlert) {
                TextField("New Name", text: $newBackupName)

                Button("Cancel", role: .cancel) {}

                Button("Rename") {
                    if let backup = backupToRename, !newBackupName.isEmpty {
                        manager.renameBackup(backup, to: newBackupName)
                    }
                }
            }
            .alert("Delete Backup?", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) {}

                Button("Delete", role: .destructive) {
                    if let backup = backupToDelete {
                        manager.deleteBackup(backup)
                    }
                }
            }
            .alert(
                "SharkTweaks",
                isPresented: Binding(
                    get: { manager.message != nil },
                    set: { if !$0 { manager.message = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    manager.message = nil
                }
            } message: {
                Text(manager.message ?? "")
            }
            .onAppear {
                realModel = getRealModel()

                if !didPerformStartupCheck {
                    didPerformStartupCheck = true
                    performStartupCheck()
                }
            }
        }
    }

    // MARK: - Real Hardware Model

    private func getRealModel() -> String {
        var size = 0

        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0,
              size > 0 else {
            return "Unknown"
        }

        var machine = [CChar](repeating: 0, count: size)

        guard sysctlbyname("hw.machine", &machine, &size, nil, 0) == 0 else {
            return "Unknown"
        }

        return String(cString: machine)
    }

    // MARK: - Startup Check

    private func performStartupCheck() {
        let version = ProcessInfo.processInfo.operatingSystemVersion

        if version.majorVersion > 27 ||
            (version.majorVersion == 27 && version.minorVersion >= 3) {

            startupAlertTitle = "Unsupported iOS Version"

            startupAlertMessage = """
            Your iOS version (\(version.majorVersion).\(version.minorVersion)) is not supported.

            Supported versions:
            - iOS 26.0 to 26.7.2
            - iOS 27.0 to 27.3 Beta 1

            Apple patched this exploit in iOS 27.3 Beta 2 and newer.
            """

            showStartupAlert = true
            return
        }

        let handle = manager.consumeExtension(manager.mgDir)

        if handle > 0 {
            manager.releaseExtension(handle)
            console.start()
            manager.loadCurrentState()
        } else {
            startupAlertTitle = "Sandbox Escape Failed"

            startupAlertMessage = """
            Failed to get access to the SystemGroup.
            Error code: \(handle)

            Possible reasons:
            - You are not using LiveContainer or SideStore.
            - The App Group entitlement was stripped during installation.
            """

            showStartupAlert = true
        }
    }
}
