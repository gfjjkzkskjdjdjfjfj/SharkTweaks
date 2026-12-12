//
//  ContentView.swift
//  worse_query
//
//  Created by Taj C on 8/20/26.
//

import SwiftUI
import WebKit
import Combine

// ============================================================================
// MARK: - Рабочий метод Respring (из WorkTweaks/mond)
// ============================================================================

let respringDocument = """
<!DOCTYPE html>
<html>
    <body>
        <iframe id="frame" srcdoc="" sandbox="allow-forms allow-modals allow-orientation-lock allow-pointer-lock allow-popups allow-presentation allow-scripts"></iframe>
        <script>
            const frame = document.getElementById('frame');
            const respringScript = `
                <html>
                <body>
                    <script>
                        const container = document.createElement('div');
                        container.style.cssText = 'perspective: 1px; perspective-origin: 9999999% 9999999%;';
                        document.body.appendChild(container);

                        for (let i = 0; i < 500; i++) {
                            let d = document.createElement('div');
                            d.style.cssText = 'position: absolute; width: 100vw; height: 100vh; backdrop-filter: blur(100px); -webkit-backdrop-filter: blur(100px); transform: translate3d(100000px, 100000px, ' + i + 'px) rotateY(90deg);';
                            container.appendChild(d);
                        }

                        setInterval(() => {
                            navigator.share({ title: 'R', text: 'R'.repeat(100000) }).catch(() => {});
                            let x = new Uint8Array(1024 * 1024 * 10);
                            crypto.getRandomValues(x);
                        }, 0);
                    <\\/script>
                </body>
                </html>
            `;

            frame.srcdoc = respringScript;
        </script>
    </body>
</html>
"""

struct RespringView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        WKWebpagePreferences().allowsContentJavaScript = true
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(respringDocument, baseURL: nil)
    }
}

@MainActor
final class RespringCenter: ObservableObject {
    static let shared = RespringCenter()

    @Published var show = false
    @Published var canDismiss = false

    func trigger() {
        guard !show else { return }
        print("(respring) respringing now...")
        show = true
        canDismiss = false
        // Если респринг не удался за 10 секунд, даем кнопку закрытия, чтобы не залипнуть
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.canDismiss = true
        }
    }

    func dismiss() {
        show = false
        canDismiss = false
    }
}

// ============================================================================
// MARK: - Main ContentView
// ============================================================================

struct ContentView: View {
    @EnvironmentObject var mgr: AppManager // <--- Добавь это
    @StateObject private var console = Console()
    @State private var sandboxHandle: Int64?
    @State private var path = "/private/var/mobile/Containers/Shared/AppGroup/"
    
    // Состояние для работы с моделью
    @State private var modelNameInput = ""
    @State private var currentModelName = ""
    
    // Состояние для Respring
    @StateObject private var respringCenter = RespringCenter.shared
    
    // Путь к MobileGestalt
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
            // Оверлей для респринга
            .overlay {
                if respringCenter.show {
                    ZStack {
                        Color.black.ignoresSafeArea()
                        RespringView()
                            .frame(width: 1, height: 1)
                            .opacity(0.01)
                        
                        if respringCenter.canDismiss {
                            VStack {
                                Spacer()
                                Button("Dismiss (Respring failed)") {
                                    respringCenter.dismiss()
                                }
                                .padding()
                                .background(Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                                .padding(.bottom, 50)
                            }
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - MobileGestalt Logic
    
    func fetchCurrentModelName() {
        if let data = try? Data(contentsOf: URL(fileURLWithPath: mobileGestaltPath)),
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
           let cacheExtra = plist["CacheExtra"] as? [String: Any],
           let artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any],
           let name = artwork["ArtworkDeviceProductDescription"] as? String {
            currentModelName = name
            modelNameInput = name
            print("[*] Current model from Gestalt: \(name)")
            return
        }
        
        let fallbackName = UIDevice.current.model
        currentModelName = fallbackName
        modelNameInput = fallbackName
        print("[!] Fallback to UIDevice: \(fallbackName) (MobileGestalt not accessible)")
    }
    
    func applyModelName(_ newName: String) {
        print("[*] Attempting to apply model name: \(newName)")
        
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: mobileGestaltPath)),
              var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            print("[-] Failed to read MobileGestalt")
            return
        }
        
        guard var cacheExtra = plist["CacheExtra"] as? [String: Any],
              var artwork = cacheExtra["oPeik/9e8lQWMszEjbPzng"] as? [String: Any] else {
            print("[-] Failed to find Artwork dictionary")
            return
        }
        
        artwork["ArtworkDeviceProductDescription"] = newName
        cacheExtra["oPeik/9e8lQWMszEjbPzng"] = artwork
        cacheExtra["Z/dqyWS6OZTRy10UcmUAhw"] = newName
        cacheExtra["bbtR9jQx50Fv5Af/affNtA"] = newName
        
        plist["CacheExtra"] = cacheExtra
        
        guard let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) else {
            print("[-] Failed to serialize plist")
            return
        }
        
        do {
            try newData.write(to: URL(fileURLWithPath: mobileGestaltPath))
            print("[+] Successfully wrote new model name to MobileGestalt")
            currentModelName = newName
            print("[!] Note: You may need to Respring or Reboot for changes to take effect.")
        } catch {
            print("[-] Failed to write file: \(error.localizedDescription)")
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
            
            if stat(baselinePath, &baselineInfo) == 0 {
                baselineInode = baselineInfo.st_ino
                print("baseline: \(baselineInode)")
            } else {
                print("Failed to get baseline inode!")
            }
            
            try files.removeItem(at: baselineURL)
        } catch {
            print("Failed to get baseline inode: \(error)")
            return
        }
        
        print("This is gonna take a while...")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            let paths = pathleak(filter, baselineInode) ?? []
            print(paths.count)
            for path in paths {
                let handle = consumeExtension(path)
                if handle > 0 {
                    var buf = [CChar](repeating: 0, count: 512)
                    let len = getxattr(path, "com.apple.containermanager.identifier", &buf, 511, 0, 0)
                    if len > 0 {
                        let bundleID = String(cString: buf)
                        print()
                        print(bundleID + ": " + path)
                        print()
                    }
                    releaseExtension(handle)
                }
            }
            print("Done!")
        }
    }
    
    func listPaths(_ path: String) {
        let handle = consumeExtension(path)
        if handle < 0 {
            print("Failed to get parent directory extension!")
            return
        }
        
        let files = FileManager.default
        let root = URL(filePath: path)
        
        var collected: [String] = []
        
        do {
            let enumerated = try files.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
            
            for fileURL in enumerated {
                let resourceValues = try fileURL.resourceValues(forKeys: [.isDirectoryKey])
                if resourceValues.isDirectory == true {
                    collected.append(fileURL.path)
                }
            }
        } catch {
            print("Failed to load enumerate directories!")
        }
        
        for path in collected {
            print(path)
            var buf = [CChar](repeating: 0, count: 512)
            let len = getxattr(path, "com.apple.containermanager.identifier", &buf, 511, 0, 0)
            if len > 0 {
                let bundleID = String(cString: buf)
                print()
                print(bundleID + ": " + path)
                print()
            }
        }
        
        releaseExtension(handle)
    }
    
    func consumeExtension(_ path: String) -> Int64 {
        if sandboxHandle ?? -255 > 0 {
            print("already consumed sandbox token!")
            return sandboxHandle ?? -255
        }
        
        let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let isAppGroupPath = path.contains("/var/mobile/Containers/Shared/AppGroup")
        
        let useAltFlags: Bool
        if majorVersion == 26 {
            useAltFlags = isAppGroupPath
        } else {
            useAltFlags = false
        }
        
        var groupName = "group.io.kitik.worsequery" // fallback
        if let cStr = worse_query_get_app_group() {
            let fullPath = cStr as String
            if fullPath.contains("/") {
                groupName = fullPath.components(separatedBy: "/").last ?? "group.io.kitik.worsequery"
            } else {
                groupName = fullPath
            }
        }
        
        print("iOS \(majorVersion), AppGroup: \(isAppGroupPath), alt_flags: \(useAltFlags)")
        print("Using Group ID: \(groupName)")
        
        let handle = worse_query(path, groupName, useAltFlags, false)
        
        switch handle {
        case -1: print("failed to access group!")
        case -2: print("failed to resolve functions!")
        case -3: print("failed to create query!")
        case -4: print("failed to create symlink!")
        case -5: print("query rejected! (флаг не соответствует версии ОС или путь недопустим)")
        case -6: print("kernel refused extension issue!")
        case -255: print("target doesn't exist!")
        default: print("handle: \(handle)")
        }
        return handle
    }

    func releaseExtension(_ handle: Int64) {
        if handle < 0 {
            print("sandbox extension hasn't been consumed!")
            return
        }
        worse_query_release(handle)
        print("released sandbox extension!")
    }
}
