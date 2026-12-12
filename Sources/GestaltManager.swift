
import Foundation
import SwiftUI

class GestaltManager: ObservableObject {
    static let shared = GestaltManager()

    @Published var isBusy = false
    @Published var message: String?
    @Published var backups: [GestaltBackup] = []
    @Published var activePresets: [String: Bool] = [:]

    @Published var liquidGlassMode: LiquidGlassMode = .system

    @Published var currentModelName = "Unknown"
    @Published var newModelName = ""

    // MARK: - Lock Screen Footnote

    @Published var lockScreenFootnote = ""
    @Published var footnoteStatus = "Not loaded"
    @Published var footnoteBackups: [URL] = []

    let footnoteDir = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.configurationprofiles/Library/ConfigurationProfiles/"

    let footnoteFile = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.configurationprofiles/Library/ConfigurationProfiles/SharedDeviceConfiguration.plist"

    private let footnoteKey = "LockScreenFootnote"

    private let footnoteBackupsDir = FileManager.default.urls(
        for: .documentDirectory,
        in: .userDomainMask
    )[0].appendingPathComponent("SharkTweaksFootnoteBackups")

    // MARK: - MobileGestalt

    let mgDir = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/"

    let mgFile = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"

    private let backupsDir = FileManager.default.urls(
        for: .documentDirectory,
        in: .userDomainMask
    )[0].appendingPathComponent("SharkTweaksBackups")

    init() {
        createBackupsDirIfNeeded()
        loadBackups()
        loadFootnoteBackups()
    }

    // MARK: - Directories

    private func createBackupsDirIfNeeded() {
        let fm = FileManager.default

        for directory in [backupsDir, footnoteBackupsDir] {
            if !fm.fileExists(atPath: directory.path) {
                try? fm.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true
                )
            }
        }
    }

    // MARK: - Existing Backups

    func loadBackups() {
        do {
            let files = try FileManager.default.contentsOfDirectory(
                at: backupsDir,
                includingPropertiesForKeys: [.creationDateKey],
                options: .skipsHiddenFiles
            )

            let plists = files.filter {
                $0.pathExtension == "plist"
            }

            backups = plists
                .map { GestaltBackup(url: $0) }
                .sorted { $0.date > $1.date }

        } catch {
            print("Failed to load backups: \(error)")
        }
    }

    // MARK: - Load MobileGestalt

    func loadCurrentState() {
        let handle = consumeExtension(mgDir)

        defer {
            if handle > 0 {
                releaseExtension(handle)
            }
        }

        guard handle > 0 else { return }

        if let data = try? Data(
            contentsOf: URL(fileURLWithPath: mgFile)
        ),
        let plist = try? PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        ) as? [String: Any],
        let cacheExtra = plist["CacheExtra"] as? [String: Any] {

            DispatchQueue.main.async {
                if let artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any],
                   let name = artwork["ArtworkDeviceProductDescription"] as? String {

                    self.currentModelName = name
                    self.newModelName = name
                }

                if let val = cacheExtra["SAGvsp6O6kAQ4fEfDJpC4Q"] as? Int {
                    self.liquidGlassMode = (val == 0) ? .full : .reduced
                } else {
                    self.liquidGlassMode = .system
                }

                var newState: [String: Bool] = [:]

                for preset in GestaltPreset.all {
                    if let key = preset.keys.first,
                       let val = cacheExtra[key] {

                        if preset.id == "parallax" {
                            newState[preset.id] = ((val as? Int) == 0)
                        } else {
                            newState[preset.id] = true
                        }

                    } else {
                        newState[preset.id] = false
                    }
                }

                self.activePresets = newState
            }
        }
    }

    // MARK: - Apply MobileGestalt

    func applyChanges() {
        isBusy = true

        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.mgDir)

            defer {
                if handle > 0 {
                    self.releaseExtension(handle)
                }

                DispatchQueue.main.async {
                    self.isBusy = false
                }
            }

            guard handle > 0 else {
                DispatchQueue.main.async {
                    self.message = "Failed to get sandbox access."
                }
                return
            }

            do {
                let data = try Data(
                    contentsOf: URL(fileURLWithPath: self.mgFile)
                )

                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"

                let backupName = "AutoBackup_\(formatter.string(from: Date())).plist"

                try data.write(
                    to: self.backupsDir.appendingPathComponent(backupName)
                )

                guard var plist = try PropertyListSerialization.propertyList(
                    from: data,
                    options: [],
                    format: nil
                ) as? [String: Any],
                var cacheExtra = plist["CacheExtra"] as? [String: Any] else {

                    DispatchQueue.main.async {
                        self.message = "Invalid MobileGestalt format."
                    }
                    return
                }

                let nameToApply = self.newModelName

                if !nameToApply.isEmpty {
                    var artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any] ?? [:]

                    artwork["ArtworkDeviceProductDescription"] = nameToApply

                    cacheExtra["oPeik/9e8lQWMszEjbPzng"] = artwork
                    cacheExtra["Z/dqyWS6OZTRy10UcmUAhw"] = nameToApply
                    cacheExtra["bbtR9jQx50Fv5Af/affNtA"] = nameToApply
                }

                switch self.liquidGlassMode {
                case .system:
                    cacheExtra.removeValue(
                        forKey: "SAGvsp6O6kAQ4fEfDJpC4Q"
                    )

                case .full:
                    cacheExtra["SAGvsp6O6kAQ4fEfDJpC4Q"] = NSNumber(value: 0)

                case .reduced:
                    cacheExtra["SAGvsp6O6kAQ4fEfDJpC4Q"] = NSNumber(value: 1)
                }

                for preset in GestaltPreset.all {
                    let isEnabled = self.activePresets[preset.id] ?? false

                    if isEnabled {
                        let value = preset.customValue ?? NSNumber(value: 1)

                        for key in preset.keys {
                            cacheExtra[key] = value
                        }
                    } else {
                        for key in preset.keys {
                            if preset.id == "parallax" {
                                cacheExtra[key] = NSNumber(value: 1)
                            } else {
                                cacheExtra.removeValue(forKey: key)
                            }
                        }
                    }
                }

                plist["CacheExtra"] = cacheExtra

                let newData = try PropertyListSerialization.data(
                    fromPropertyList: plist,
                    format: .binary,
                    options: 0
                )

                try newData.write(
                    to: URL(fileURLWithPath: self.mgFile)
                )

                DispatchQueue.main.async {
                    self.loadBackups()
                    self.currentModelName = nameToApply
                    self.message = "Changes applied. Please respring."
                }

            } catch {
                DispatchQueue.main.async {
                    self.message = "Failed: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Lock Screen Footnote

    func loadFootnote() {
        footnoteStatus = "Reading..."

        let handle = consumeExtension(footnoteDir)

        defer {
            if handle > 0 {
                releaseExtension(handle)
            }
        }

        guard handle > 0 else {
            DispatchQueue.main.async {
                self.footnoteStatus = "Access denied"
            }
            return
        }

        do {
            let data = try Data(
                contentsOf: URL(fileURLWithPath: footnoteFile)
            )

            guard let plist = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [String: Any] else {
                throw NSError(
                    domain: "SharkTweaks",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Invalid plist format."
                    ]
                )
            }

            let value = plist[footnoteKey] as? String ?? ""

            DispatchQueue.main.async {
                self.lockScreenFootnote = value
                self.footnoteStatus = "Loaded successfully"
            }

        } catch {
            DispatchQueue.main.async {
                self.footnoteStatus = "Read failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Footnote Backups

    func loadFootnoteBackups() {
        do {
            let files = try FileManager.default.contentsOfDirectory(
                at: footnoteBackupsDir,
                includingPropertiesForKeys: [.creationDateKey],
                options: .skipsHiddenFiles
            )

            footnoteBackups = files
                .filter { $0.pathExtension == "plist" }
                .sorted {
                    let first = (try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                    let second = (try? $1.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                    return first > second
                }

        } catch {
            print("Footnote backup error: \(error)")
        }
    }

    private func createFootnoteBackup(from data: Data) throws {
        createBackupsDirIfNeeded()

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"

        let filename = "Footnote_\(formatter.string(from: Date())).plist"

        let backupURL = footnoteBackupsDir.appendingPathComponent(filename)

        try data.write(to: backupURL)

        loadFootnoteBackups()
    }

    // MARK: - Apply Footnote

    func applyFootnote() {
        guard !isBusy else { return }

        let newText = lockScreenFootnote

        isBusy = true
        footnoteStatus = "Applying..."

        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.footnoteDir)

            defer {
                if handle > 0 {
                    self.releaseExtension(handle)
                }

                DispatchQueue.main.async {
                    self.isBusy = false
                }
            }

            guard handle > 0 else {
                DispatchQueue.main.async {
                    self.footnoteStatus = "Access denied"
                    self.message = "Could not access ConfigurationProfiles SystemGroup."
                }
                return
            }

            do {
                let fileURL = URL(fileURLWithPath: self.footnoteFile)

                guard FileManager.default.fileExists(atPath: fileURL.path) else {
                    throw NSError(
                        domain: "SharkTweaks",
                        code: 2,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "SharedDeviceConfiguration.plist does not exist."
                        ]
                    )
                }

                // Read existing plist.

                let originalData = try Data(contentsOf: fileURL)

                guard var plist = try PropertyListSerialization.propertyList(
                    from: originalData,
                    options: [],
                    format: nil
                ) as? [String: Any] else {
                    throw NSError(
                        domain: "SharkTweaks",
                        code: 3,
                        userInfo: [
                            NSLocalizedDescriptionKey: "Invalid plist format."
                        ]
                    )
                }

                // Save original file before changing anything.

                try self.createFootnoteBackup(from: originalData)

                // Change only LockScreenFootnote.

                plist[self.footnoteKey] = newText

                let newData = try PropertyListSerialization.data(
                    fromPropertyList: plist,
                    format: .xml,
                    options: 0
                )

                // Write updated plist.

                try newData.write(to: fileURL)

                // Verify the written value.

                let verificationData = try Data(contentsOf: fileURL)

                guard let verificationPlist = try PropertyListSerialization.propertyList(
                    from: verificationData,
                    options: [],
                    format: nil
                ) as? [String: Any],
                let savedText = verificationPlist[self.footnoteKey] as? String,
                savedText == newText else {
                    throw NSError(
                        domain: "SharkTweaks",
                        code: 4,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "Footnote verification failed."
                        ]
                    )
                }

                DispatchQueue.main.async {
                    self.footnoteStatus = "Saved and verified"
                    self.loadFootnoteBackups()
                    self.message = "Footnote saved. Respring may be required."
                }

            } catch {
                DispatchQueue.main.async {
                    self.footnoteStatus = "Failed"
                    self.message = "Footnote error: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Restore Last Footnote Backup

    func restoreLastFootnoteBackup() {
        guard !isBusy else { return }

        guard let backupURL = footnoteBackups.first else {
            message = "No Footnote backups found."
            return
        }

        isBusy = true

        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.footnoteDir)

            defer {
                if handle > 0 {
                    self.releaseExtension(handle)
                }

                DispatchQueue.main.async {
                    self.isBusy = false
                }
            }

            guard handle > 0 else {
                DispatchQueue.main.async {
                    self.message = "Cannot access ConfigurationProfiles."
                }
                return
            }

            do {
                let fileURL = URL(fileURLWithPath: self.footnoteFile)

                // Read backup and current file.

                let backupData = try Data(contentsOf: backupURL)
                let currentData = try Data(contentsOf: fileURL)

                guard let backupPlist = try PropertyListSerialization.propertyList(
                    from: backupData,
                    options: [],
                    format: nil
                ) as? [String: Any] else {
                    throw NSError(
                        domain: "SharkTweaks",
                        code: 5,
                        userInfo: [
                            NSLocalizedDescriptionKey: "Invalid backup."
                        ]
                    )
                }

                // Preserve current state as another backup.

                try self.createFootnoteBackup(from: currentData)

                // Restore original plist.

                try backupData.write(to: fileURL)

                let restoredData = try Data(contentsOf: fileURL)

                guard let restoredPlist = try PropertyListSerialization.propertyList(
                    from: restoredData,
                    options: [],
                    format: nil
                ) as? [String: Any] else {
                    throw NSError(
                        domain: "SharkTweaks",
                        code: 6,
                        userInfo: [
                            NSLocalizedDescriptionKey: "Restore verification failed."
                        ]
                    )
                }

                let restoredText = restoredPlist[self.footnoteKey] as? String ?? ""

                DispatchQueue.main.async {
                    self.lockScreenFootnote = restoredText
                    self.footnoteStatus = "Backup restored"
                    self.loadFootnoteBackups()
                    self.message = "Footnote backup restored."
                }

            } catch {
                DispatchQueue.main.async {
                    self.message = "Restore failed: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Existing SwiftUI Flag

    func forceDisableSwiftUISolarium() {
        let fm = FileManager.default

        let targetDir = "/Library/Preferences/FeatureFlags/Domain"
        let targetFile = "\(targetDir)/SwiftUI.plist"

        do {
            if !fm.fileExists(atPath: targetDir) {
                try fm.createDirectory(
                    atPath: targetDir,
                    withIntermediateDirectories: true,
                    attributes: nil
                )
            }

            let plistContent: [String: Any] = [
                "Solarium": [
                    "Enabled": false
                ]
            ]

            let data = try PropertyListSerialization.data(
                fromPropertyList: plistContent,
                format: .xml,
                options: 0
            )

            try data.write(to: URL(fileURLWithPath: targetFile))

            DispatchQueue.main.async {
                self.message = "SwiftUI Solarium flag disabled. Respring or reboot to see changes."
            }

        } catch {
            DispatchQueue.main.async {
                self.message = "Failed to write SwiftUI.plist: \(error.localizedDescription). You may need root access."
            }
        }
    }

    // MARK: - Existing Backup Restore

    func restoreBackup(_ backup: GestaltBackup) {
        isBusy = true

        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.mgDir)

            defer {
                if handle > 0 {
                    self.releaseExtension(handle)
                }

                DispatchQueue.main.async {
                    self.isBusy = false
                }
            }

            guard handle > 0 else { return }

            do {
                let data = try Data(contentsOf: backup.url)

                try data.write(
                    to: URL(fileURLWithPath: self.mgFile)
                )

                DispatchQueue.main.async {
                    self.loadBackups()
                    self.loadCurrentState()
                    self.message = "Backup restored. Please respring."
                }

            } catch {
                DispatchQueue.main.async {
                    self.message = "Restore failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func deleteBackup(_ backup: GestaltBackup) {
        try? FileManager.default.removeItem(at: backup.url)
        loadBackups()
    }

    func renameBackup(_ backup: GestaltBackup, to newName: String) {
        let newURL = backupsDir.appendingPathComponent("\(newName).plist")

        try? FileManager.default.moveItem(
            at: backup.url,
            to: newURL
        )

        loadBackups()
    }

    // MARK: - worse_query

    func consumeExtension(_ path: String) -> Int64 {
        let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion

        let isAppGroupPath = path.contains(
            "/var/mobile/Containers/Shared/AppGroup"
        )

        let useAltFlags = (majorVersion == 26) && isAppGroupPath

        var groupName = "group.io.kitik.worsequery"

        if let cStr = worse_query_get_app_group() {
            let fullPath = cStr as String

            groupName = fullPath.contains("/")
                ? (fullPath.components(separatedBy: "/").last ?? groupName)
                : fullPath
        }

        return worse_query(
            path,
            groupName,
            useAltFlags,
            false
        )
    }

    func releaseExtension(_ handle: Int64) {
        if handle > 0 {
            worse_query_release(handle)
        }
    }
}
