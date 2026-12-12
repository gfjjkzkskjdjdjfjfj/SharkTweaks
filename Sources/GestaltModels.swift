import Foundation

struct GestaltPreset: Identifiable {
    let id: String
    let title: String
    let description: String
    let keys: [String]
    let customValue: Any? // Если nil, то пишется 1 (включено)
    
    static let all: [GestaltPreset] = [
        GestaltPreset(id: "parallax", title: "Disable Wallpaper Parallax", description: "Stop the wallpaper from moving with device motion.", keys: ["UIParallaxCapability"], customValue: NSNumber(value: 0)),
        GestaltPreset(id: "liquidglass", title: "Liquid Glass Low-Power", description: "Use low-power rendering on iOS 26+.", keys: ["SAGvsp6O6kAQ4fEfDJpC4Q"], customValue: nil),
        GestaltPreset(id: "aod", title: "Always-On Display (AOD)", description: "Enable AOD capability (requires compatible hardware).", keys: ["2OOJf1VhaM7NxfRok3HbWQ", "j8/Omm6s1lsmTDFsXjsBfA"], customValue: nil),
        GestaltPreset(id: "aodVibrancy", title: "AOD Vibrancy", description: "Adjust Always-On rendering capabilities.", keys: ["ykpu7qyhqFweVMKtxNylWA"], customValue: nil),
        GestaltPreset(id: "dynamicIsland", title: "Dynamic Island", description: "Enable the Dynamic Island capability.", keys: ["YlEtTtHlNesRBMal1CqRaA"], customValue: nil),
        GestaltPreset(id: "ai", title: "Apple Intelligence", description: "Enable generative AI models capability.", keys: ["A62OafQ85EJAiiqKn4agtg"], customValue: nil),
        GestaltPreset(id: "bootchime", title: "Boot & Shutdown Chime", description: "Enable startup and shutdown sounds.", keys: ["QHxt+hGLaBPbQJbXiUJX3w"], customValue: nil),
        GestaltPreset(id: "chargeLimit", title: "Charge Limit", description: "Show charging limit settings.", keys: ["37NVydb//GP/GrhuTN+exg"], customValue: nil),
        GestaltPreset(id: "tapToWake", title: "Tap to Wake", description: "Expose tap-to-wake on devices where it is hidden.", keys: ["yZf3GTRMGTuwSV/lD7Cagw"], customValue: nil),
        GestaltPreset(id: "stageManager", title: "Stage Manager", description: "Expose Stage Manager support.", keys: ["qeaj75wk3HF4DwQ8qbIi7g"], customValue: nil)
    ]
}

struct GestaltBackup: Identifiable, Hashable {
    let url: URL
    var id: String { url.path }
    var name: String { url.deletingPathExtension().lastPathComponent }
    var date: Date {
        (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
    }
}
