//
//  ContentView.swift
//  worse_query
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var mgr: AppManager
    @StateObject private var console = Console()
    
    @State private var sandboxHandle: Int64?
    @State private var path = "/private/var/mobile/Containers/Shared/AppGroup/"
    
    @State private var modelNameInput = ""
    @State private var currentModelName = ""
    
    // Папка, где лежит MobileGestalt
    let mgDirectoryPath = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/"
    let mobileGestaltPath = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Target Path") {
                    TextField("Target", text: $path)
                }
                .disabled(sandboxHandle ?? -255 > 0)
                .disableAutocorrection(true)
                .textInputAutocapitalization(.never)
                
                Section("Escape") {
                    Button("Consume Sandbox Extension") {
                        sandboxHandle = consumeExtension(path)
                    }
                    .disabled(path.isEmpty)
                    .disabled(sandboxHandle ?? -255 > 0)
                    
                    Button("Release Sandbox Extension") {
                        releaseExtension(sandboxHandle ?? -255)
                        sandboxHandle = -255
                    }
                    .disabled(sandboxHandle ?? -255 < 0)
                }
                
                // НОВАЯ СЕКЦИЯ ДЛЯ ПРЕСЕТОВ И БЭКАПОВ
                Section("Tools") {
                    NavigationLink("Gestalt Presets & Backups") {
                        GestaltView()
                    }
                }
                
                Section("Spoof Model Name") {
                    HStack {
                        Text("Current:")
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(currentModelName.isEmpty ? "Unknown" : currentModelName)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    
                    TextField("New Model Name", text: $modelNameInput)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    
                    Button("Apply Model Name") {
                        applyModelName(modelNameInput)
                    }
                    .disabled(modelNameInput.isEmpty)
                    
                    Button("Respring") {
                        mgr.shouldRespring = true 
                    }
                }
                
                Section("Utilities") {
                    ShareLink(item: URL(fileURLWithPath: path)) {
                        Text("Share Contents")
                    }
                }
                .disabled(path.isEmpty)
                
                Section("Enumeration") {
                    Button("Get Paths (pathleak)") {
                        leakPaths(path)
                    }
                    Button("Get Paths (parentdir)") {
                        listPaths(path)
                    }
                 }
                .disabled(path.isEmpty)
                
                Section("Log") {
                    ScrollViewReader { proxy in
                        ScrollView {
                            Text(console.output)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id("bottom")
                        }
                        .frame(height: 240)
                        .onChange(of: console.output) { _, _ in
                            withAnimation {
                                proxy.scrollTo("bottom", anchor: .bottom)
                            }
                        }
                    }
                    Button("Clear") {
                        console.output = ""
                        print("hello (again)")
                    }
                }
            }
            .navigationTitle("worse_query")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear() {
                console.start()
                fetchCurrentModelName()
            }
        }
    }
    
    // MARK: - MobileGestalt Logic (С ДОСТУПОМ)
    
    func fetchCurrentModelName() {
        // Запрашиваем доступ к папке SystemGroup
        let handle = consumeExtension(mgDirectoryPath)
        
        if handle > 0 {
            if let data = try? Data(contentsOf: URL(fileURLWithPath: mobileGestaltPath)),
               let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
               let cacheExtra = plist["CacheExtra"] as? [String: Any],
               let artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any],
               let name = artwork["ArtworkDeviceProductDescription"] as? String {
                currentModelName = name
                modelNameInput = name
                print("[*] Current model from Gestalt: \(name)")
            } else {
                print("[-] Failed to read MobileGestalt even with access")
            }
            releaseExtension(handle) // Сразу освобождаем
        } else {
            print("[-] Failed to get sandbox access to SystemGroup for reading")
            currentModelName = "No Access"
        }
    }
    
    func applyModelName(_ newName: String) {
        print("[*] Attempting to apply model name: \(newName)")
        
        // Запрашиваем доступ к папке SystemGroup
        let handle = consumeExtension(mgDirectoryPath)
        
        if handle > 0 {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: mobileGestaltPath)),
                  var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                print("[-] Failed to read MobileGestalt")
                releaseExtension(handle)
                return
            }
            
            guard var cacheExtra = plist["CacheExtra"] as? [String: Any],
                  var artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any] else {
                print("[-] Failed to find Artwork dictionary")
                releaseExtension(handle)
                return
            }
            
            artwork["ArtworkDeviceProductDescription"] = newName
            cacheExtra["oPeik/9e8lQWMszEjbPzng"] = artwork
            cacheExtra["Z/dqyWS6OZTRy10UcmUAhw"] = newName
            cacheExtra["bbtR9jQx50Fv5Af/affNtA"] = newName
            
            plist["CacheExtra"] = cacheExtra
            
            guard let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) else {
                print("[-] Failed to serialize plist")
                releaseExtension(handle)
                return
            }
            
            do {
                try newData.write(to: URL(fileURLWithPath: mobileGestaltPath))
                print("[+] Successfully wrote new model name to MobileGestalt")
                currentModelName = newName
                print("[!] Note: You MUST respring now.")
            } catch {
                print("[-] Failed to write file: \(error.localizedDescription)")
            }
            
            releaseExtension(handle) // Освобождаем доступ
        } else {
            print("[-] Failed to get sandbox access to SystemGroup for writing")
        }
    }
    
    // MARK: - Existing Functions
    
    func leakPaths(_ filter: String) {
        let files = FileManager.default
        let baselineURL = files.temporaryDirectory.appendingPathComponent(".baseline_\(UUID().uuidString)")
        var baselineInode: UInt64 = 0
        do {
            try "helloworld".write(to: baselineURL, atomically: true, encoding: .utf8)
            var baselineInfo = stat()
            let baselinePath = baselineURL.path
            if stat(baselinePath, &baselineInfo) == 0 { baselineInode = baselineInfo.st_ino }
            try files.removeItem(at: baselineURL)
        } catch { return }
        
        print("This is gonna take a while...")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            let paths = pathleak(filter, baselineInode) ?? []
            print(paths.count)
            for path in paths {
                let handle = consumeExtension(path)
                if handle > 0 {
                    var buf = [CChar](repeating: 0, count: 512)
                    let len = getxattr(path, "com.apple.containermanager.identifier", &buf, 511, 0, 0)
                    if len > 0 { print("\(String(cString: buf)): \(path)") }
                    releaseExtension(handle)
                }
            }
            print("Done!")
        }
    }
    
    func listPaths(_ path: String) {
        let handle = consumeExtension(path)
        if handle < 0 { return }
        let files = FileManager.default
        let root = URL(filePath: path)
        var collected: [String] = []
        do {
            let enumerated = try files.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
            for fileURL in enumerated {
                let resourceValues = try fileURL.resourceValues(forKeys: [.isDirectoryKey])
                if resourceValues.isDirectory == true { collected.append(fileURL.path) }
            }
        } catch {}
        for path in collected { print(path) }
        releaseExtension(handle)
    }
    
    func consumeExtension(_ path: String) -> Int64 {
        if sandboxHandle ?? -255 > 0 { return sandboxHandle ?? -255 }
        let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let isAppGroupPath = path.contains("/var/mobile/Containers/Shared/AppGroup")
        let useAltFlags = (majorVersion == 26) && isAppGroupPath
        
        var groupName = "group.io.kitik.worsequery"
        if let cStr = worse_query_get_app_group() {
            let fullPath = cStr as String
            groupName = fullPath.contains("/") ? (fullPath.components(separatedBy: "/").last ?? groupName) : fullPath
        }
        
        print("Attempting access to: \(path)")
        let handle = worse_query(path, groupName, useAltFlags, false)
        
        if handle > 0 { print("handle: \(handle)") }
        else { print("failed with code \(handle)") }
        return handle
    }

    func releaseExtension(_ handle: Int64) {
        if handle > 0 { worse_query_release(handle) }
    }
}
