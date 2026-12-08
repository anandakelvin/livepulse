import Foundation

/// One heart rate measurement.
struct Reading: Equatable {
    let bpm: Int
    let date: Date
}

/// Data shared between the app and its complication, through the App Group.
enum Shared {
    static let widgetKind = "LivePulseComplication"

    /// Comes from LPAppGroup in Info.plist, so the ID is set in one place (LP_BASE_ID).
    private static let defaults: UserDefaults? = {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "LPAppGroup") as? String else { return nil }
        return UserDefaults(suiteName: group)
    }()

    static func save(_ reading: Reading) {
        defaults?.set(reading.bpm, forKey: "bpm")
        defaults?.set(reading.date.timeIntervalSince1970, forKey: "date")
    }

    static func load() -> Reading? {
        guard let defaults else { return nil }
        let bpm = defaults.integer(forKey: "bpm")
        let time = defaults.double(forKey: "date")
        guard bpm > 0, time > 0 else { return nil }
        return Reading(bpm: bpm, date: Date(timeIntervalSince1970: time))
    }
}
