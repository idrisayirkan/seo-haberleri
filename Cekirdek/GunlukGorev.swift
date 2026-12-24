import Foundation

/// Günde bir kez uygulamayı pencere açmadan çalıştıran macOS görevi (launchd). Kapatılınca dosyası silinir.
enum GunlukGorev {
    private static let ad = "com.tuli.seohaberleri.gunluk"
    private static let dosya = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(ad).plist")

    static var acik: Bool { FileManager.default.fileExists(atPath: dosya.path) }
    static var saat: Date {
        let d = UserDefaults.standard.object(forKey: "gunlukDakika") as? Int ?? 9 * 60
        return Calendar.current.date(bySettingHour: d / 60, minute: d % 60, second: 0, of: Date()) ?? Date()
    }

    static func ayarla(acik: Bool, saat: Date) throws {
        let p = Calendar.current.dateComponents([.hour, .minute], from: saat)
        UserDefaults.standard.set((p.hour ?? 9) * 60 + (p.minute ?? 0), forKey: "gunlukDakika")
        launchctl(["bootout", "gui/\(getuid())/\(ad)"])
        guard acik else {
            if FileManager.default.fileExists(atPath: dosya.path) { try FileManager.default.removeItem(at: dosya) }
            return
        }
        let plist: [String: Any] = [
            "Label": ad,
            "ProgramArguments": [Bundle.main.executablePath ?? "", "--yenile"],
            "StartCalendarInterval": ["Hour": p.hour ?? 9, "Minute": p.minute ?? 0],
            "ProcessType": "Background",
            "AssociatedBundleIdentifiers": Bundle.main.bundleIdentifier ?? "",
        ]
        try FileManager.default.createDirectory(at: dosya.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: dosya, options: .atomic)
        guard launchctl(["bootstrap", "gui/\(getuid())", dosya.path]) == 0 else {
            try? FileManager.default.removeItem(at: dosya)
            throw NSError(domain: "GunlukGorev", code: 1, userInfo: [NSLocalizedDescriptionKey: "macOS görevi kabul etmedi"])
        }
    }

    @discardableResult
    private static func launchctl(_ a: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = a
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }
}
