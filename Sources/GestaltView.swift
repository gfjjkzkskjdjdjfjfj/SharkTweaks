import SwiftUI

struct GestaltView: View {
    @StateObject private var manager = GestaltManager.shared
    @EnvironmentObject var appMgr: AppManager
    
    @State private var showRenameAlert = false
    @State private var backupToRename: GestaltBackup?
    @State private var newBackupName = ""
    
    @State private var showDeleteAlert = false
    @State private var backupToDelete: GestaltBackup?
    
    var body: some View {
        Form {
            Section {
                ForEach(GestaltPreset.all) { preset in
                    Toggle(isOn: Binding(
                        get: { manager.activePresets[preset.id] ?? false },
                        set: { manager.activePresets[preset.id] = $0 }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                            Text(preset.description)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            } header: {
                Text("Presets")
            } footer: {
                Text("Toggling these modifies MobileGestalt. A backup is created automatically when you press Apply.")
            }
            
            Section {
                Button("Apply Presets & Backup") {
                    manager.applyPresets(selections: manager.activePresets) { success in
                        if success {
                            // Автоматический респринг после успешного применения
                            // appMgr.shouldRespring = true 
                        }
                    }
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
                        Text(backup.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        HStack(spacing: 12) {
                            Button("Restore") { manager.restoreBackup(backup) }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(.blue)
                            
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
                
                Button("Create Manual Backup") {
                    manager.createBackup()
                }
                .disabled(manager.isBusy)
            } header: {
                Text("Backups")
            }
        }
        .navigationTitle("MobileGestalt")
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
                if let backup = backupToDelete {
                    manager.deleteBackup(backup)
                }
            }
        }
        .alert("Gestalt", isPresented: Binding(get: { manager.message != nil }, set: { if !$0 { manager.message = nil } })) {
            Button("OK", role: .cancel) { manager.message = nil }
        } message: {
            Text(manager.message ?? "")
        }
        .onAppear {
            manager.loadCurrentState()
        }
    }
}
