//
//  ContentView.swift
//  SharkTweaks
//

import SwiftUI
import Darwin // Нужен для exit(0)

struct ContentView: View {
    @EnvironmentObject var appMgr: AppManager
    @StateObject private var manager = GestaltManager.shared
    @StateObject private var console = Console()
    
    @State private var showRenameAlert = false
    @State private var backupToRename: GestaltBackup?
    @State private var newBackupName = ""
    
    @State private var showDeleteAlert = false
    @State private var backupToDelete: GestaltBackup?
    
    // Состояния для алертов при старте
    @State private var showStartupAlert = false
    @State private var startupAlertTitle = ""
    @State private var startupAlertMessage = ""
    @State private var didPerformStartupCheck = false
    
    var body: some View {
        NavigationStack {
            Form {
                // СЕКЦИЯ 1: ИНФОРМАЦИЯ И МОДЕЛЬ
                Section {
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

                // СЕКЦИЯ 2: ТВИКИ
                Section {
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
                
                // СЕКЦИЯ 3: ДЕЙСТВИЯ
                Section {
                    Button("Apply Changes") {
                        manager.applyChanges()
                    }
                    .disabled(manager.isBusy)
                    
                    Button("Respring") {
                        appMgr.shouldRespring = true
                    }
                }
                
                // СЕКЦИЯ 4: БЭКАПЫ
                Section {
                    ForEach(manager.backups) { backup in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(backup.name).font(.headline)
                            Text(backup.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundColor(.secondary)
                            
                            HStack(spacing: 12) {
                                Button("Restore") { manager.restoreBackup(backup) }
                                    .buttonStyle(.bordered).controlSize(.small)
                                Button("Rename") {
                                    backupToRename = backup
                                    newBackupName = backup.name
                                    showRenameAlert = true
                                }.buttonStyle(.bordered).controlSize(.small)
                                Button("Delete") {
                                    backupToDelete = backup
                                    showDeleteAlert = true
                                }.buttonStyle(.bordered).controlSize(.small).tint(.red)
                            }
                        }.padding(.vertical, 4)
                    }
                } header: {
                    Text("Backups")
                }
                
                // СЕКЦИЯ 5: ЛОГИ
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
                            withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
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
            // Алерт для проверки при запуске
            .alert(startupAlertTitle, isPresented: $showStartupAlert) {
                Button("OK") {
                    exit(0) // Закрываем приложение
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
                    if let backup = backupToDelete { manager.deleteBackup(backup) }
                }
            }
            .alert("SharkTweaks", isPresented: Binding(get: { manager.message != nil }, set: { if !$0 { manager.message = nil } })) {
                Button("OK", role: .cancel) { manager.message = nil }
            } message: {
                Text(manager.message ?? "")
            }
            .onAppear {
                if !didPerformStartupCheck {
                    didPerformStartupCheck = true
                    performStartupCheck()
                }
            }
        }
    }
    
    // MARK: - Startup Logic
    
    private func performStartupCheck() {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        
        // 1. Проверка версии iOS (27.3 и выше не поддерживаются)
        if version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3) {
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
        
        // 2. Попытка запуска worse_query
        let handle = consumeExtension(manager.mgDir)
        
        if handle > 0 {
            // Успешно получили доступ. Освобождаем и запускаем UI
            releaseExtension(handle)
            console.start()
            manager.loadCurrentState()
            print("[*] Sandbox escape successful on startup.")
        } else {
            // Не удалось получить доступ
            startupAlertTitle = "Sandbox Escape Failed"
            startupAlertMessage = """
            Failed to get access to the SystemGroup.
            Error code: \(handle)
            
            Possible reasons:
            - You are not using LiveContainer or SideStore.
            - The App Group entitlement was stripped during installation.
            - The target path is invalid.
            """
            showStartupAlert = true
        }
    }
    
    // MARK: - Helpers (Access & Sandbox)
    
    func consumeExtension(_ path: String) -> Int64 {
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
