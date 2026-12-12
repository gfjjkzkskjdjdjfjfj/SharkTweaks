import Foundation

// НОВЫЙ ENUM ДЛЯ LIQUID GLASS
enum LiquidGlassMode: String, CaseIterable, Identifiable {
    case system = "Default"
    case full = "Full Effects"
    case reduced = "Reduced"
    var id: String { rawValue }
}

struct GestaltPreset: Identifiable {
    let id: String
    let title: String
    let description: String
    let keys: [String]
    let customValue: Any?
    let isInverted: Bool
    
    static let all: [GestaltPreset] = [
        GestaltPreset(id: "parallax", title: "Disable Wallpaper Parallax", description: "Stop the wallpaper from moving with device motion.", keys: ["UIParallaxCapability"], customValue: NSNumber(value: 0), isInverted: true),
        // Прессет liquidglass убран отсюда, так как мы сделаем для него отдельный Picker
        
        GestaltPreset(id: "aod", title: "Always-On Display (AOD)", description: "Enable AOD capability (requires compatible hardware).", keys: ["2OOJf1VhaM7NxfRok3HbWQ", "j8/Omm6s1lsmTDFsXjsBfA"], customValue: nil, isInverted: false),
        GestaltPreset(id: "aodVibrancy", title: "AOD Vibrancy", description: "Adjust Always-On rendering capabilities.", keys: ["ykpu7qyhqFweVMKtxNylWA"], customValue: nil, isInverted: false),
        GestaltPreset(id: "chargeLimit", title: "Charge Limit", description: "Show charging limit settings.", keys: ["37NVydb//GP/GrhuTN+exg"], customValue: nil, isInverted: false),
        GestaltPreset(id: "tapToWake", title: "Tap to Wake", description: "Expose tap-to-wake on devices where it is hidden.", keys: ["yZf3GTRMGTuwSV/lD7Cagw"], customValue: nil, isInverted: false)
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
