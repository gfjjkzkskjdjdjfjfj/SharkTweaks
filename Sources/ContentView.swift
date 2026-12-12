import SwiftUI
import Darwin
import UIKit
import PhotosUI
import UniformTypeIdentifiers

// ============================================================================
// MARK: - PasscodeThemeInstaller (Source logic preserved)
// ============================================================================

struct PasscodeScanResult {
    let dirPath: String
    let files: [String]
}

enum PasscodeThemeInstaller {
    static let digitSuffixes: [Int: String] = [
        0: "0---",
        1: "1---",
        2: "2-A B C--",
        3: "3-D E F--",
        4: "4-G H I--",
        5: "5-J K L--",
        6: "6-M N O--",
        7: "7-P Q R S--",
        8: "8-T U V--",
        9: "9-W X Y Z--"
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

    private static func backupDir() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("passcode_backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func digitForFilename(_ name: String) -> Int? {
        let base = (name as NSString).lastPathComponent.lowercased()
        if let first = base.first, let d = Int(String(first)), d >= 0 && d <= 9 {
            return d
        }
        for p in base.split(separator: "-") {
            if p.count == 1, let d = Int(p), d >= 0 && d <= 9 {
                return d
            }
        }
        return nil
    }

    private static func renderCircularButtonPNG(_ data: Data, size: Int) -> Data? {
        guard let img = UIImage(data: data), size > 0 else { return nil }
        let targetSize = CGSize(width: size, height: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let out = renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: targetSize)
            UIBezierPath(ovalIn: rect).addClip()
            let scale = max(targetSize.width / img.size.width, targetSize.height / img.size.height)
            let w = img.size.width * scale
            let h = img.size.height * scale
            let x = (targetSize.width - w) / 2.0
            let y = (targetSize.height - h) / 2.0
            img.draw(in: CGRect(x: x, y: y, width: w, height: h))
        }
        return out.pngData()
    }

    static func installDigitImages(_ pngMap: [Int: Data], preserveOriginalSize: Bool = true, log: (String) -> Void) -> (ok: Bool, replaced: Int, message: String) {
        let targetDirs = collectTargetDirs(log: log)
        guard !targetDirs.isEmpty else {
            return (false, 0, "Failed to open TelephonyUI-10 folder (check log)")
        }

        let btnSize = detectButtonSize(in: targetDirs, log: log)
        let bDir = backupDir()
        var totalWritten = 0
        let locales = ["ru", "en", "be", "other"]
        let variants = ["white.png", "white-bold.png"]

        for dir in targetDirs {
            log("[Passcode] Writing to \(dir) (preserveOriginal=\(preserveOriginalSize)) ...")
            let existing = (hd_list(dir) as? [AnyHashable: Any])?["entries"] as? [[AnyHashable: Any]] ?? []
            for e in existing where !isDirEntry(e) {
                let name = e["name"] as? String ?? ""
                guard name.lowercased().hasSuffix(".png") else { continue }
                let bURL = bDir.appendingPathComponent(name)
                if !FileManager.default.fileExists(atPath: bURL.path) {
                    let rd = hd_read(dir + "/" + name, 0, 5_000_000) as? [AnyHashable: Any] ?? [:]
                    if let orig = rd["data"] as? Data { try? orig.write(to: bURL) }
                }
            }

            for (digit, rawImg) in pngMap {
                guard let suffix = digitSuffixes[digit] else { continue }
                let outData: Data?
                if preserveOriginalSize {
                    let isPNG = rawImg.count >= 8 && rawImg[0] == 0x89 && rawImg[1] == 0x50 && rawImg[2] == 0x4E && rawImg[3] == 0x47
                    outData = isPNG ? rawImg : UIImage(data: rawImg)?.pngData()
                } else {
                    outData = renderCircularButtonPNG(rawImg, size: btnSize)
                }
                guard let finalPNG = outData else { continue }
                for loc in locales {
                    for v in variants {
                        let fname = "\(loc)-\(suffix)\(v)"
                        let wr = hd_write(dir + "/" + fname, finalPNG) as? [AnyHashable: Any] ?? [:]
                        if wr["ok"] as? Bool ?? false {
                            totalWritten += 1
                        }
                    }
                }
            }
        }

        log("[Passcode] Total PNG files written: \(totalWritten)")
        return (totalWritten > 0, totalWritten, totalWritten > 0
            ? "Wrote \(totalWritten) files to TelephonyUI-10! Reboot your iPhone."
            : "Failed to write files (check log)")
    }

    private static func isDirEntry(_ e: [AnyHashable: Any]) -> Bool {
        e["isDir"] as? Bool ?? false
    }

    static func restorePasscode(log: (String) -> Void) -> String {
        var removed = 0
        for dir in collectTargetDirs(log: log) {
            let entries = (hd_list(dir) as? [AnyHashable: Any])?["entries"] as? [[AnyHashable: Any]] ?? []
            for e in entries where !isDirEntry(e) {
                let name = e["name"] as? String ?? ""
                if (hd_remove(dir + "/" + name) as? [AnyHashable: Any])?["ok"] as? Bool ?? false {
                    removed += 1
                }
            }
        }
        log("[Passcode] Cleared \(removed) cached files from TelephonyUI-10")
        return "Cleared \(removed) passcode cache files! Reboot your iPhone to restore default buttons."
    }
}

// ============================================================================
// MARK: - ConsoleModel
// ============================================================================

final class ConsoleModel: ObservableObject {
    @Published var output: String = ""
    private var started = false
    private let logURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.logURL = docs.appendingPathComponent("hotd0g_wallet.log")
    }

    func start() {
        guard !started else { return }
        started = true
        try? "".write(to: logURL, atomically: true, encoding: .utf8)
        hd_set_logger { [weak self] line in
            DispatchQueue.main.async { self?.append(line ?? "") }
        }
        append("Log file: \(logURL.path)")
    }

    func append(_ line: String) {
        let ts = ISO8601DateFormatter().string(from: Date())
        let entry = "[\(ts)] \(line)\n"
        output.append(entry)
        if let data = entry.data(using: .utf8) {
            if let handle = try? FileHandle(forWritingTo: logURL) {
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                try? handle.close()
            } else {
                try? data.write(to: logURL)
            }
        }
    }

    func clear() {
        output = ""
        try? "".write(to: logURL, atomically: true, encoding: .utf8)
    }
}

// ============================================================================
// MARK: - Main ContentView
// ============================================================================

struct ContentView: View {
    @EnvironmentObject var appMgr: AppManager
    @StateObject private var manager = GestaltManager.shared
    @StateObject private var console = ConsoleModel()
    
    @State private var tab = 0

    // Passcode
    @State private var passcodeStatus: String = ""
    @State private var passcodeDirInfo: String = ""
    @State private var passcodeBusy = false
    
    // Gestalt
    @State private var showRenameAlert = false
    @State private var backupToRename: GestaltBackup?
    @State private var newBackupName = ""
    @State private var showDeleteAlert = false
    @State private var backupToDelete: GestaltBackup?
    @State private var realModel = "Loading..."
    @State private var didPerformStartupCheck = false
    @State private var startupAlertTitle = ""
    @State private var startupAlertMessage = ""
    @State private var showStartupAlert = false

    var body: some View {
        TabView(selection: $tab) {
            // Tab 1: Tweaks
            NavigationStack { tweaksTab }
                .tabItem { Label("Tweaks", systemImage: "wrench.and.screwdriver.fill") }
                .tag(0)
            
            // Tab 2: Passcode
            NavigationStack { passcodeTab }
                .tabItem { Label("Passcode", systemImage: "lock.fill") }
                .tag(1)

            // Tab 3: System Logs
            NavigationStack { logTab }
                .tabItem { Label("System", systemImage: "terminal.fill") }
                .tag(2)
        }
        .onAppear {
            realModel = getRealModel()
            console.start()
            
            if !didPerformStartupCheck {
                didPerformStartupCheck = true
                performStartupCheck()
            }
        }
        .alert(startupAlertTitle, isPresented: $showStartupAlert) {
            Button("OK") { exit(0) }
        } message: {
            Text(startupAlertMessage)
        }
    }
    
    // MARK: - Tweaks Tab
    
    private var tweaksTab: some View {
        Form {
            Section {
                HStack {
                    Text("Real Model")
                    Spacer()
                    Text(realModel).foregroundColor(.secondary)
                }
                HStack {
                    Text("Current Model")
                    Spacer()
                    Text(manager.currentModelName).foregroundColor(.secondary)
                }
                TextField("New Model Name", text: $manager.newModelName)
            } header: {
                Text("Device Spoofing")
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Liquid Glass Effects").font(.body)
                    Picker("Liquid Glass Mode", selection: $manager.liquidGlassMode) {
                        ForEach(LiquidGlassMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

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
                }
            } header: {
                Text("Tweaks")
            } footer: {
                Text("A backup is automatically created when you press Apply.")
            }

            Section {
                Button("Apply Changes") { manager.applyChanges() }
                    .disabled(manager.isBusy)
                Button("Respring") { appMgr.shouldRespring = true }
            }

            Section {
                ForEach(manager.backups) { backup in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(backup.name).font(.headline)
                        Text(backup.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundColor(.secondary)
                        HStack(spacing: 12) {
                            Button("Restore") { manager.restoreBackup(backup) }
                            Button("Rename") {
                                backupToRename = backup
                                newBackupName = backup.name
                                showRenameAlert = true
                            }
                            Button("Delete") {
                                backupToDelete = backup
                                showDeleteAlert = true
                            }
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Backups")
            }
        }
        .navigationTitle("SharkTweaks")
    }
    
    // MARK: - Passcode Tab
    
    private var passcodeTab: some View {
        Form {
            Section {
                Button {
                    ensureConnected()
                    DispatchQueue.global(qos: .userInitiated).async {
                        let scan = PasscodeThemeInstaller.scanTelephonyUI { line in
                            DispatchQueue.main.async { console.append(line) }
                        }
                        DispatchQueue.main.async {
                            if let scan {
                                passcodeDirInfo = "Found: \(scan.dirPath) (\(scan.files.count) files)"
                            } else {
                                passcodeDirInfo = "Folder not found (check log)"
                            }
                        }
                    }
                } label: {
                    Text("Check TelephonyUI-*")
                }
                
                if !passcodeDirInfo.isEmpty {
                    Text(passcodeDirInfo).font(.caption).foregroundColor(.secondary)
                }
            } header: {
                Text("Cache Scanner")
            }
            
            Section {
                Button(role: .destructive) {
                    ensureConnected()
                    DispatchQueue.global(qos: .userInitiated).async {
                        let msg = PasscodeThemeInstaller.restorePasscode { line in
                            DispatchQueue.main.async { console.append(line) }
                        }
                        DispatchQueue.main.async { passcodeStatus = msg }
                    }
                } label: {
                    Text("Clear Cache (Restore)")
                }
                
                if !passcodeStatus.isEmpty {
                    Text(passcodeStatus).font(.caption)
                }
            } header: {
                Text("Reset")
            }
        }
        .navigationTitle("Passcode")
    }
    
    // MARK: - Log Tab
    
    private var logTab: some View {
        VStack {
            ScrollView {
                Text(console.output.isEmpty ? "Log is empty" : console.output)
                    .font(.system(.caption2, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            HStack {
                Button("Copy") { UIPasteboard.general.string = console.output }
                Spacer()
                Button("Clear", role: .destructive) { console.clear() }
            }
            .padding()
        }
        .navigationTitle("Logs")
    }

    // MARK: - Helpers
    
    private func ensureConnected() {
        if hd_connect() == nil {
            console.append("Failed to connect to XPC")
        }
    }

    private func getRealModel() -> String {
        var size = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else { return "Unknown" }
        var machine = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &machine, &size, nil, 0) == 0 else { return "Unknown" }
        return String(cString: machine)
    }
    
    private func performStartupCheck() {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3) {
            startupAlertTitle = "Unsupported iOS Version"
            startupAlertMessage = "Your iOS version is not supported."
            showStartupAlert = true
            return
        }

        let handle = manager.consumeExtension(manager.mgDir)
        if handle > 0 {
            manager.releaseExtension(handle)
            manager.loadCurrentState()
        } else {
            startupAlertTitle = "Sandbox Escape Failed"
            startupAlertMessage = "Failed to get access to SystemGroup. Error: \(handle)"
            showStartupAlert = true
        }
    }
}
