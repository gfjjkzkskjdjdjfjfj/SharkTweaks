import SwiftUI
import Darwin

enum ExploitRoute: String, CaseIterable, Identifiable {
    case worseQuery = "worse_query"
    case hotd0g = "hotd0g"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .worseQuery: return "worse_query"
        case .hotd0g: return "hotd0g"
        }
    }
}

// ============================================================================
// MARK: - PasscodeThemeInstaller (Вставлен дословно из исходника)
// ============================================================================

struct PasscodeScanResult {
    let dirPath: String
    let files: [String]
}

enum PasscodeThemeInstaller {
    static let digitSuffixes: [Int: String] = [
        0: "0---", 1: "1---", 2: "2-A B C--", 3: "3-D E F--",
        4: "4-G H I--", 5: "5-J K L--", 6: "6-M N O--",
        7: "7-P Q R S--", 8: "8-T U V--", 9: "9-W X Y Z--"
    ]

    static func defaultButtonPixelSize() -> Int {
        let w = UIScreen.main.bounds.width
        let scale = UIScreen.main.scale
        let pt: CGFloat
        if w >= 428 { pt = 84 }
        else if w >= 390 { pt = 78 }
        else { pt = 75 }
        return Int(round(pt * scale))
    }

    private static func parsePNGSize(_ data: Data) -> (Int, Int) {
        let bytes = [UInt8](data)
        guard bytes.count >= 24,
              bytes[0] == 0x89, bytes[1] == 0x50, bytes[2] == 0x4E, bytes[3] == 0x47 else {
            return (0, 0)
        }
        let w = (Int(bytes[16]) << 24) | (Int(bytes[17]) << 16) | (Int(bytes[18]) << 8) | Int(bytes[19])
        let h = (Int(bytes[20]) << 24) | (Int(bytes[21]) << 16) | (Int(bytes[22]) << 8) | Int(bytes[23])
        return (w, h)
    }

    private static func detectButtonSize(in dirs: [String], log: (String) -> Void) -> Int {
        for dir in dirs {
            let entries = (hd_list(dir) as? [AnyHashable: Any])?["entries"] as? [[AnyHashable: Any]] ?? []
            for e in entries where !isDirEntry(e) {
                let name = e["name"] as? String ?? ""
                guard name.lowercased().hasSuffix(".png") else { continue }
                let rd = hd_read(dir + "/" + name, 0, 32) as? [AnyHashable: Any] ?? [:]
                if let hdr = rd["data"] as? Data {
                    let (w, h) = parsePNGSize(hdr)
                    if w >= 150 && w <= 400 && w == h {
                        log("[Passcode] Detected native button size \(w)x\(h) from \(name)")
                        return w
                    }
                }
            }
        }
        let def = defaultButtonPixelSize()
        log("[Passcode] Using screen-matched button size \(def)x\(def)")
        return def
    }

    static func grantSystemTelephonyUI(log: (String) -> Void) -> String? {
        let attempts = [
            ("/private/var/mobile/Library/Caches/TelephonyUI-10", ""),
            ("/private/var/mobile/Library/Caches", "/TelephonyUI-10"),
            ("/private/var/mobile/Library", "/Caches/TelephonyUI-10")
        ]
        for (grantPath, suffix) in attempts {
            let g = hd_fid_grant(grantPath) as? [AnyHashable: Any] ?? [:]
            let ok = g["ok"] as? Bool ?? false
            let resolved = g["resolved"] as? String ?? ""
            log("[Passcode] fid_grant \(grantPath) -> ok=\(ok) token=\(g["tokenClass"] ?? "none")")
            if ok, !resolved.isEmpty {
                let target = resolved + suffix
                _ = hd_mkdir(target)
                let st = hd_status(target) as? [AnyHashable: Any] ?? [:]
                log("[Passcode] system target \(target) exists=\(st["exists"] ?? false) W_OK=\(st["writable"] ?? false)")
                if st["writable"] as? Bool ?? false {
                    return target
                }
            }
        }
        return nil
    }

    static func collectTargetDirs(log: (String) -> Void) -> [String] {
        var targetDirs: [String] = []
        if let sysDir = grantSystemTelephonyUI(log: log) {
            targetDirs.append(sysDir)
        }
        let telHits = hd_search_inodes("TelephonyUI") ?? []
        var seen = Set<String>(targetDirs)
        for h in telHits {
            let norm = h.hasPrefix("/private") ? h : "/private" + h
            let dir = norm.lowercased().hasSuffix(".png") ? (norm as NSString).deletingLastPathComponent : norm
            if dir.hasPrefix("/private/var/mobile/Containers") && seen.insert(dir).inserted {
                let g = hd_photos_grant(dir) as? [AnyHashable: Any] ?? [:]
                if g["ok"] as? Bool ?? false, let url = g["url"] as? String, !url.isEmpty {
                    targetDirs.append(url)
                }
            }
        }
        return targetDirs
    }

    static func scanTelephonyUI(log: (String) -> Void) -> PasscodeScanResult? {
        let allDirs = collectTargetDirs(log: log)
        guard let primary = allDirs.first else {
            log("[Passcode] No writable TelephonyUI-10 directory found")
            return nil
        }
        let entries = (hd_list(primary) as? [AnyHashable: Any])?["entries"] as? [[AnyHashable: Any]] ?? []
        let files = entries.filter { !isDirEntry($0) }.compactMap { $0["name"] as? String }.sorted()
        log("[Passcode] Primary dir: \(primary) (\(files.count) existing files)")
        return PasscodeScanResult(dirPath: primary, files: files)
    }

    private static func isDirEntry(_ e: [AnyHashable: Any]) -> Bool {
        e["isDir"] as? Bool ?? false
    }
}

// ============================================================================
// MARK: - Main ContentView
// ============================================================================

struct ContentView: View {
    @EnvironmentObject var appMgr: AppManager
    @StateObject private var manager = GestaltManager.shared
    @StateObject private var console = Console() // Твой оригинальный Console

    @AppStorage("selectedExploitRoute")
    private var selectedExploitRouteRaw: String = ExploitRoute.worseQuery.rawValue

    /// In-app style switch (stored in UserDefaults under "toggleStyle").
    @AppStorage("toggleStyle")
    private var ios18Style = true

    @State private var realModel = "Loading..."

    @State private var newBackupName = ""
    @State private var activeAlert: SharkAlertPayload?

    @State private var didPerformStartupCheck = false

    // Passcode Changer states
    @State private var isSearchingTelephony = false
    @State private var telephonySearchResult: String?

    private var selectedExploitRoute: ExploitRoute {
        ExploitRoute(rawValue: selectedExploitRouteRaw) ?? .worseQuery
    }

    var body: some View {
        NavigationStack {
            Form {

                // MARK: Appearance (SharkTweaks-only iOS 18 style)

                Section {
                    Toggle(isOn: $ios18Style) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("iOS 18 Style")
                            Text("Classic iOS 18 toggles, cards and alerts only inside SharkTweaks.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .sharkRowBackground(ios18Style)
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Only changes SharkTweaks' own interface. The system UI and other apps are not affected.")
                }

                // MARK: Exploit Selection

                Section {
                    Picker("Exploit", selection: $selectedExploitRouteRaw) {
                        ForEach(ExploitRoute.allCases) { route in
                            Text(route.title).tag(route.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .sharkRowBackground(ios18Style)
                    .onChange(of: selectedExploitRouteRaw) { _, newRaw in
                        let routeTitle = ExploitRoute(rawValue: newRaw)?.title ?? newRaw
                        presentStartupAlert(
                            title: "Restart Required",
                            message: "To apply the \(routeTitle) exploit route, you need to restart the app.\n\nPress OK to close the app now."
                        )
                    }
                } header: {
                    Text("Sandbox Exploit")
                } footer: {
                    Text("hotd0g is a separate sandbox escape that may work on newer iOS versions where worse_query is patched.")
                }

                // MARK: Device Spoofing

                Section {
                    HStack {
                        Text("Real Model")
                        Spacer()
                        Text(realModel)
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    .sharkRowBackground(ios18Style)

                    HStack {
                        Text("Current Model")
                        Spacer()
                        Text(manager.currentModelName)
                            .foregroundColor(.secondary)
                    }
                    .sharkRowBackground(ios18Style)

                    TextField("New Model Name", text: $manager.newModelName)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .sharkRowBackground(ios18Style)

                } header: {
                    Text("Device Spoofing")
                }

                // MARK: Passcode Changer (ONLY for hotd0g)

                if selectedExploitRoute == .hotd0g {
                    Section {
                        Button {
                            isSearchingTelephony = true
                            telephonySearchResult = nil
                            
                            DispatchQueue.global(qos: .userInitiated).async {
                                // Вызов оригинальной функции из исходника
                                let scan = PasscodeThemeInstaller.scanTelephonyUI { line in
                                    DispatchQueue.main.async { console.output.append(line + "\n") }
                                }
                                
                                DispatchQueue.main.async {
                                    isSearchingTelephony = false
                                    if let scan = scan {
                                        telephonySearchResult = "Found: \(scan.dirPath) (\(scan.files.count) files)"
                                    } else {
                                        telephonySearchResult = "TelephonyUI-* not found or access denied."
                                    }
                                }
                            }
                        } label: {
                            HStack {
                                if isSearchingTelephony {
                                    ProgressView()
                                        .padding(.trailing, 4)
                                }
                                Text("Check TelephonyUI")
                            }
                        }
                        .disabled(isSearchingTelephony)
                        .sharkRowBackground(ios18Style)

                        if let result = telephonySearchResult {
                            Text(result)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .sharkRowBackground(ios18Style)
                        }

                    } header: {
                        Text("Passcode Changer")
                    } footer: {
                        Text("Searches for TelephonyUI-* cache folders used for lock screen passcode digits.")
                    }
                }

                // MARK: Tweaks

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Liquid Glass Effects")
                            .font(.body)

                        if ios18Style {
                            IOS18SegmentedPicker(
                                items: LiquidGlassMode.allCases,
                                selection: $manager.liquidGlassMode
                            ) { mode in
                                mode.rawValue
                            }
                        } else {
                            Picker("Liquid Glass Mode", selection: $manager.liquidGlassMode) {
                                ForEach(LiquidGlassMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        Text("Force full rendering or use reduced effects to save battery.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                    .sharkRowBackground(ios18Style)

                    ForEach(GestaltPreset.all) { preset in
                        Toggle(isOn: Binding(
                            get: { manager.activePresets[preset.id] ?? false },
                            set: { manager.activePresets[preset.id] = $0 }
                        )) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preset.title)
                                Text(preset.description).font(.caption).foregroundColor(.secondary)
                            }
                        }
                        .sharkRowBackground(ios18Style)
                    }

                } header: {
                    Text("Tweaks")
                } footer: {
                    Text("A backup is automatically created when you press Apply.")
                }

                // MARK: Apply

                Section {
                    Button {
                        manager.applyChanges()
                    } label: {
                        HStack(spacing: 8) {
                            if manager.isBusy {
                                ProgressView()
                            }
                            Text("Apply Changes")
                                .fontWeight(ios18Style ? .semibold : .regular)
                        }
                    }
                    .disabled(manager.isBusy)
                    .sharkRowBackground(ios18Style)

                    Button {
                        appMgr.shouldRespring = true
                    } label: {
                        Text("Respring")
                            .fontWeight(ios18Style ? .semibold : .regular)
                    }
                    .sharkRowBackground(ios18Style)
                }

                // MARK: MobileGestalt Backups

                Section {
                    if manager.backups.isEmpty {
                        Text("No backups yet. Apply changes to create one automatically.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .sharkRowBackground(ios18Style)
                    }

                    ForEach(manager.backups) { backup in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(backup.name)
                                .font(.headline)

                            Text(backup.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                SharkCompactButton(title: "Restore", tint: .blue, ios18: ios18Style) {
                                    manager.restoreBackup(backup)
                                }

                                SharkCompactButton(title: "Rename", tint: .blue, ios18: ios18Style) {
                                    presentRenameAlert(for: backup)
                                }

                                SharkCompactButton(title: "Delete", tint: .red, ios18: ios18Style) {
                                    presentDeleteAlert(for: backup)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                        .sharkRowBackground(ios18Style)
                    }

                } header: {
                    Text("Backups")
                }

                // MARK: Console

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
                    .sharkRowBackground(ios18Style)
                }
            }

            .sharkFormStyle(ios18: ios18Style)
            .navigationTitle("SharkTweaks")

            .overlay {
                if manager.isBusy {
                    ProgressView()
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(10)
                }
            }

            // MARK: iOS 18 Style Alerts

            .overlay {
                if let alert = activeAlert {
                    SharkAlertOverlay(payload: alert) {
                        activeAlert = nil
                    }
                    .zIndex(10)
                }
            }

            .onChange(of: manager.message) { _, message in
                guard let message = message, !message.isEmpty else { return }
                presentAlert(
                    SharkAlertPayload(
                        title: "SharkTweaks",
                        message: message,
                        buttons: [
                            SharkAlertButton("OK", role: .cancel) {
                                manager.message = nil
                            }
                        ]
                    )
                )
            }

            // MARK: Startup

            .onAppear {
                realModel = getRealModel()

                if !didPerformStartupCheck {
                    didPerformStartupCheck = true
                    performStartupCheck()
                }
            }
        }
    }

    // MARK: Real Hardware Model

    private func getRealModel() -> String {
        var size = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else {
            return "Unknown"
        }
        var machine = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &machine, &size, nil, 0) == 0 else {
            return "Unknown"
        }
        return String(cString: machine)
    }

    // MARK: Startup Check

    private func performStartupCheck() {
        let version = ProcessInfo.processInfo.operatingSystemVersion

        if version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3) {
            presentStartupAlert(
                title: "Unsupported iOS Version",
                message: """
                Your iOS version (\(version.majorVersion).\(version.minorVersion)) is not supported.
                
                Supported versions:
                - iOS 26.0 to 26.7.2
                - iOS 27.0 to 27.3 Beta 1
                
                Apple patched this exploit in iOS 27.3 Beta 2 and newer.
                """
            )
            return
        }

        console.start()
        NSLog("[SharkTweaks] Active exploit route: %@", selectedExploitRoute.title)

        if selectedExploitRoute == .hotd0g {
            runHotd0gStartupEscape()
            return
        }

        let handle = manager.consumeExtension(manager.mgDir)

        if handle > 0 {
            manager.releaseExtension(handle)
            manager.loadCurrentState()
        } else {
            presentStartupAlert(
                title: "Sandbox Escape Failed",
                message: """
                Failed to get access to the SystemGroup.
                Error code: \(handle)
                
                Possible reasons:
                - You are not using LiveContainer or SideStore.
                - The App Group entitlement was stripped during installation.
                """
            )
        }
    }

    private func runHotd0gStartupEscape() {
        let targetPath = manager.mgDir
        DispatchQueue.global(qos: .userInitiated).async {
            guard let connectDict = hd_connect() else {
                DispatchQueue.main.async {
                    presentStartupAlert(
                        title: "hotd0g Exploit Failed",
                        message: "hd_connect() returned nil — XPC connection could not be established."
                    )
                }
                return
            }

            let connected = connectDict["ok"] as? Bool ?? false

            let grantDict: [AnyHashable: Any]
            if connected {
                let photos = hd_photos_grant(targetPath) ?? [:]
                if (photos["ok"] as? Bool) == true {
                    grantDict = photos
                } else {
                    grantDict = hd_fid_grant(targetPath) ?? [:]
                }
            } else {
                grantDict = [:]
            }

            let granted = connected && ((grantDict["ok"] as? Bool) == true)
            let detailError = (grantDict["error"] as? String)
                ?? (grantDict["detail"] as? String)
                ?? (connectDict["error"] as? String)
                ?? "Unknown error"

            let handle = manager.consumeExtension(targetPath)
            let escaped = granted || handle > 0
            if handle > 0 {
                manager.releaseExtension(handle)
            }

            DispatchQueue.main.async {
                if escaped {
                    NSLog("[SharkTweaks] hotd0g sandbox escape succeeded")
                    manager.loadCurrentState()
                } else {
                    NSLog("[SharkTweaks] hotd0g sandbox escape failed: %@", detailError)
                    presentStartupAlert(
                        title: "hotd0g Exploit Failed",
                        message: """
                        Something went wrong while running the hotd0g exploit.
                        
                        Details: \(detailError)
                        """
                    )
                }
            }
        }
    }

    // MARK: - Alert helpers

    private func presentAlert(_ payload: SharkAlertPayload) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
            activeAlert = payload
        }
    }

    private func presentStartupAlert(title: String, message: String) {
        presentAlert(
            SharkAlertPayload(
                title: title,
                message: message,
                buttons: [
                    SharkAlertButton("OK", role: .cancel) {
                        exit(0)
                    }
                ]
            )
        )
    }

    private func presentRenameAlert(for backup: GestaltBackup) {
        newBackupName = backup.name
        let binding = Binding<String>(
            get: { self.newBackupName },
            set: { self.newBackupName = $0 }
        )
        presentAlert(
            SharkAlertPayload(
                title: "Rename Backup",
                textField: SharkAlertTextField(placeholder: "New Name", text: binding),
                buttons: [
                    SharkAlertButton("Cancel", role: .cancel) {},
                    SharkAlertButton("Rename", requiresNonEmptyText: true) {
                        let trimmed = binding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        manager.renameBackup(backup, to: trimmed)
                    }
                ]
            )
        )
    }

    private func presentDeleteAlert(for backup: GestaltBackup) {
        presentAlert(
            SharkAlertPayload(
                title: "Delete Backup?",
                message: "Are you sure you want to delete \"\(backup.name)\"?",
                buttons: [
                    SharkAlertButton("Cancel", role: .cancel) {},
                    SharkAlertButton("Delete", role: .destructive) {
                        manager.deleteBackup(backup)
                    }
                ]
            )
        )
    }
}
