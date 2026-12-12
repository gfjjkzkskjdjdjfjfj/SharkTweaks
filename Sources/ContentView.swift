//
//  ContentView.swift
//  SharkTweaks
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appMgr: AppManager
    @StateObject private var manager = GestaltManager.shared
    @StateObject private var console = Console()
    
    @State private var showRenameAlert = false
    @State private var backupToRename: GestaltBackup?
    @State private var newBackupName = ""
    
    @State private var showDeleteAlert = false
    @State private var backupToDelete: GestaltBackup?
    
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
                console.start()
                manager.loadCurrentState()
            }
        }
    }
}
