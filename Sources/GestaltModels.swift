import Foundation

struct GestaltPreset: Identifiable {
    let id: String
    let title: String
    let description: String
    let keys: [String]
    let customValue: Any?
    let isInverted: Bool // Если true, то выключение твика возвращает 1, а включение ставит 0 (как в Parallax)
    
    static let all: [GestaltPreset] = [
        GestaltPreset(id: "parallax", title: "Disable Wallpaper Parallax", description: "Stop the wallpaper from moving with device motion.", keys: ["UIParallaxCapability"], customValue: NSNumber(value: 0), isInverted: true),
        
        // Liquid Glass: Включение = 0 (Full Effects), Выключение = удалить ключ (система решает сама) или 1 (Low Power).
        // Для простоты: Включено = Full Effects (0), Выключено = Low Power (1).
        GestaltPreset(id: "liquidglass", title: "Full Liquid Glass Effects", description: "Force high-fidelity rendering (disable low-power mode).", keys: ["SAGvsp6O6kAQ4fEfDJpC4Q"], customValue: NSNumber(value: 0), isInverted: false),
        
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
