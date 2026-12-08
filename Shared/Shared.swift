import Foundation
import HealthKit

/// One heart rate measurement.
struct Reading: Equatable {
    let bpm: Int
    let date: Date
}

/// Data shared between the app and its complication, through the App Group.
enum Shared {
    static let widgetKind = "LivePulseComplication"
    /// Opened by tapping the complication.
    static let liveURL = URL(string: "livepulse://live")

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

    /// True while our own workout session is measuring.
    static var isLive: Bool {
        get { defaults?.bool(forKey: "isLive") ?? false }
        set { defaults?.set(newValue, forKey: "isLive") }
    }

    /// The last background updates, newest first, to see what wakes us and how often.
    static var updateLog: [String] { defaults?.stringArray(forKey: "updateLog") ?? [] }

    static func log(_ source: String, _ reading: Reading?) {
        let now = Date().formatted(date: .omitted, time: .shortened)
        let found = reading.map { "\($0.bpm) at \($0.date.formatted(date: .omitted, time: .shortened))" }
        let line = "\(now) \(source): \(found ?? "no reading")"
        defaults?.set(Array(([line] + updateLog).prefix(40)), forKey: "updateLog")
    }

    private static let store = HKHealthStore()

    /// The newest reading there is: ours, or one the watch took by itself.
    static func newest(completion: @escaping (Reading?) -> Void) {
        let ours = load()
        if isLive, let ours, Date().timeIntervalSince(ours.date) < 90 {
            completion(ours)
            return
        }
        guard HKHealthStore.isHealthDataAvailable() else {
            completion(ours)
            return
        }
        let newestFirst = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let query = HKSampleQuery(
            sampleType: HKQuantityType(.heartRate),
            predicate: nil,
            limit: 1,
            sortDescriptors: [newestFirst]
        ) { _, samples, _ in
            guard let sample = samples?.first as? HKQuantitySample else {
                completion(ours)
                return
            }
            let unit = HKUnit.count().unitDivided(by: .minute())
            let theirs = Reading(
                bpm: Int(sample.quantity.doubleValue(for: unit).rounded()),
                date: sample.endDate
            )
            if let ours, ours.date >= theirs.date {
                completion(ours)
            } else {
                completion(theirs)
            }
        }
        store.execute(query)
    }
}
