import Foundation
import SwiftUI

class GestaltManager: ObservableObject {
    static let shared = GestaltManager()
    
    @Published var isBusy = false
    @Published var message: String?
    @Published var backups: [GestaltBackup] = []
    @Published var activePresets: [String: Bool] = [:]
    
    // Пути к MobileGestalt
    let mgDir = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/"
    let mgFile = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"
    
    private let backupsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("GestaltBackups")
    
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
            
            var newState: [String: Bool] = [:]
            for preset in GestaltPreset.all {
                if let key = preset.keys.first, cacheExtra[key] != nil {
                    if preset.id == "parallax" {
                        let val = cacheExtra[key] as? Int
                        newState[preset.id] = (val == 0) // 0 значит включено (параллакс выключен)
                    } else {
                        newState[preset.id] = true
                    }
                } else {
                    newState[preset.id] = false
                }
            }
            DispatchQueue.main.async { self.activePresets = newState }
        }
    }
    
    func applyPresets(selections: [String: Bool], completion: @escaping (Bool) -> Void) {
        isBusy = true
        
        DispatchQueue.global(qos: .userInitiated).async {
            let handle = self.consumeExtension(self.mgDir)
            defer {
                if handle > 0 { self.releaseExtension(handle) }
                DispatchQueue.main.async { self.isBusy = false }
            }
            
            guard handle > 0 else {
                DispatchQueue.main.async { self.message = "Failed to get sandbox access for writing." }
                completion(false)
                return
            }
            
            do {
                let data = try Data(contentsOf: URL(fileURLWithPath: self.mgFile))
                
                // 1. АВТОБЭКАП ПЕРЕД ПРИМЕНЕНИЕМ
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
                let backupName = "AutoBackup_\(formatter.string(from: Date())).plist"
                try data.write(to: self.backupsDir.appendingPathComponent(backupName))
                
                // 2. ЧТЕНИЕ И ИЗМЕНЕНИЕ
                guard var plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                      var cacheExtra = plist["CacheExtra"] as? [String: Any] else {
                    DispatchQueue.main.async { self.message = "Invalid MobileGestalt format." }
                    completion(false)
                    return
                }
                
                for preset in GestaltPreset.all {
                    let isEnabled = selections[preset.id] ?? false
                    if isEnabled {
                        let value = preset.customValue ?? NSNumber(value: 1)
                        for key in preset.keys { cacheExtra[key] = value }
                    } else {
                        for key in preset.keys {
                            if preset.id == "parallax" {
                                cacheExtra[key] = NSNumber(value: 1) // Возвращаем параллакс
                            } else {
                                cacheExtra.removeValue(forKey: key) // Удаляем добавленный ключ
                            }
                        }
                    }
                }
                
                // 3. СОХРАНЕНИЕ
                plist["CacheExtra"] = cacheExtra
                let newData = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
                try newData.write(to: URL(fileURLWithPath: self.mgFile))
                
                DispatchQueue.main.async {
                    self.loadBackups()
                    self.message = "Presets applied successfully. Please respring."
                }
                completion(true)
            } catch {
                DispatchQueue.main.async { self.message = "Failed to apply: \(error.localizedDescription)" }
                completion(false)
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
            
            guard handle > 0 else {
                DispatchQueue.main.async { self.message = "Failed to get sandbox access for restore." }
                return
            }
            
            do {
                let data = try Data(contentsOf: backup.url)
                // Создаем бэкап текущего состояния перед восстановлением
                let currentData = try Data(contentsOf: URL(fileURLWithPath: self.mgFile))
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
                let backupName = "PreRestore_\(formatter.string(from: Date())).plist"
                try currentData.write(to: self.backupsDir.appendingPathComponent(backupName))
                
                // Восстанавливаем
                try data.write(to: URL(fileURLWithPath: self.mgFile))
                
                DispatchQueue.main.async {
                    self.loadBackups()
                    self.message = "Backup restored successfully. Please respring."
                }
            } catch {
                DispatchQueue.main.async { self.message = "Restore failed: \(error.localizedDescription)" }
            }
        }
    }
    
    func createBackup(name: String? = nil) {
        let handle = consumeExtension(mgDir)
        defer { if handle > 0 { releaseExtension(handle) } }
        guard handle > 0 else { return }
        
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: mgFile))
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
            let finalName = name ?? "Backup_\(formatter.string(from: Date()))"
            try data.write(to: backupsDir.appendingPathComponent("\(finalName).plist"))
            loadBackups()
        } catch {
            message = "Backup failed: \(error.localizedDescription)"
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
    
    // Хелперы для получения доступа
    private func consumeExtension(_ path: String) -> Int64 {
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
    
    private func releaseExtension(_ handle: Int64) {
        if handle > 0 { worse_query_release(handle) }
    }
}
