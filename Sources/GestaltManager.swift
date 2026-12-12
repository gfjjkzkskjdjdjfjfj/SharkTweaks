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
    
    let mgDir = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/"
    let mgFile = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"
    
    private let backupsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("SharkTweaksBackups")
    
    init() {
        createBackupsDirIfNeeded()
        loadBackups()
    }
    
    private func createBackupsDirIfNeeded() {
        if !FileManager.default.fileExists(atPath: backupsDir.path) {
            try? FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)
        }
    }
    
    func loadBackups() {
        do {
            let files = try FileManager.default.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles)
            let plists = files.filter { $0.pathExtension == "plist" }
            backups = plists.map { GestaltBackup(url: $0) }.sorted(by: { $0.date > $1.date })
        } catch {
            print("Failed to load backups: \(error)")
        }
    }
    
    func loadCurrentState() {
        let handle = consumeExtension(mgDir)
        defer { if handle > 0 { releaseExtension(handle) } }
        guard handle > 0 else { return }
        
        if let data = try? Data(contentsOf: URL(fileURLWithPath: mgFile)),
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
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
                    if let key = preset.keys.first, let val = cacheExtra[key] {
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
    
    func applyChanges() {
        isBusy = true
        
        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.mgDir)
            defer {
                if handle > 0 { self.releaseExtension(handle) }
                DispatchQueue.main.async { self.isBusy = false }
            }
            
            guard handle > 0 else {
                DispatchQueue.main.async { self.message = "Failed to get sandbox access." }
                return
            }
            
            do {
                let data = try Data(contentsOf: URL(fileURLWithPath: self.mgFile))
                
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
                let backupName = "AutoBackup_\(formatter.string(from: Date())).plist"
                try data.write(to: self.backupsDir.appendingPathComponent(backupName))
                
                guard var plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                      var cacheExtra = plist["CacheExtra"] as? [String: Any] else {
                    DispatchQueue.main.async { self.message = "Invalid MobileGestalt format." }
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
                    cacheExtra.removeValue(forKey: "SAGvsp6O6kAQ4fEfDJpC4Q")
                case .full:
                    cacheExtra["SAGvsp6O6kAQ4fEfDJpC4Q"] = NSNumber(value: 0)
                case .reduced:
                    cacheExtra["SAGvsp6O6kAQ4fEfDJpC4Q"] = NSNumber(value: 1)
                }
                
                for preset in GestaltPreset.all {
                    let isEnabled = self.activePresets[preset.id] ?? false
                    
                    if isEnabled {
                        let value = preset.customValue ?? NSNumber(value: 1)
                        for key in preset.keys { cacheExtra[key] = value }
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
                let newData = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
                try newData.write(to: URL(fileURLWithPath: self.mgFile))
                
                DispatchQueue.main.async {
                    self.loadBackups()
                    self.currentModelName = nameToApply
                    self.message = "Changes applied. Please respring."
                }
            } catch {
                DispatchQueue.main.async { self.message = "Failed: \(error.localizedDescription)" }
            }
        }
    }
    
    func forceDisableSwiftUISolarium() {
        let fm = FileManager.default
        let targetDir = "/Library/Preferences/FeatureFlags/Domain"
        let targetFile = "\(targetDir)/SwiftUI.plist"
        
        do {
            if !fm.fileExists(atPath: targetDir) {
                try fm.createDirectory(atPath: targetDir, withIntermediateDirectories: true, attributes: nil)
            }
            
            let plistContent: [String: Any] = [
                "Solarium": [
                    "Enabled": false
                ]
            ]
            
            let data = try PropertyListSerialization.data(fromPropertyList: plistContent, format: .xml, options: 0)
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
    
    func restoreBackup(_ backup: GestaltBackup) {
        isBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.mgDir)
            defer {
                if handle > 0 { self.releaseExtension(handle) }
                DispatchQueue.main.async { self.isBusy = false }
            }
            guard handle > 0 else { return }
            
            do {
                let data = try Data(contentsOf: backup.url)
                try data.write(to: URL(fileURLWithPath: self.mgFile))
                DispatchQueue.main.async {
                    self.loadBackups()
                    self.loadCurrentState()
                    self.message = "Backup restored. Please respring."
                }
            } catch {
                DispatchQueue.main.async { self.message = "Restore failed: \(error.localizedDescription)" }
            }
        }
    }
    
    func deleteBackup(_ backup: GestaltBackup) {
        try? FileManager.default.removeItem(at: backup.url)
        loadBackups()
    }
    
    func renameBackup(_ backup: GestaltBackup, to newName: String) {
        let newURL = backupsDir.appendingPathComponent("\(newName).plist")
        try? FileManager.default.moveItem(at: backup.url, to: newURL)
        loadBackups()
    }
    
    // УБРАНО private, чтобы ContentView мог вызывать эти функции при старте
    func consumeExtension(_ path: String) -> Int64 {
        let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let isAppGroupPath = path.contains("/var/mobile/Containers/Shared/AppGroup")
        let useAltFlags = (majorVersion == 26) && isAppGroupPath
        
        var groupName = "group.io.kitik.worsequery"
        if let cStr = worse_query_get_app_group() {
            let fullPath = cStr as String
            groupName = fullPath.contains("/") ? (fullPath.components(separatedBy: "/").last ?? groupName) : fullPath
        }
        return worse_query(path, groupName, useAltFlags, false)
    }
    
    // УБРАНО private
    func releaseExtension(_ handle: Int64) {
        if handle > 0 { worse_query_release(handle) }
    }
}
