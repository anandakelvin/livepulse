import Combine
import Foundation
import HealthKit
import WatchKit
import WidgetKit

/// Going live means keeping a workout session running in the background. That does two things:
/// 1. the watch measures heart rate about every 5 seconds;
/// 2. this app may redraw its complication without using up its daily budget.
/// The workout is thrown away at the end, so it never shows up in Fitness.
///
/// The sensor uses a lot of battery while live, so there are two modes:
/// - Smart (default): go live for a few minutes. The rest of the time, show the
///   readings the watch takes by itself.
/// - Always live: stay live until stopped.
final class PulseMonitor: NSObject, ObservableObject {
    static let shared = PulseMonitor()

    enum State: Equatable {
        case idle, starting, running
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var reading: Reading? = Shared.load()
    @Published private(set) var note: String?
    /// When Smart mode stops by itself. Nil in Always live mode.
    @Published private(set) var liveUntil: Date?

    private let store = HKHealthStore()
    private let heartRate = HKQuantityType(.heartRate)
    private let bpmUnit = HKUnit.count().unitDivided(by: .minute())
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var lastRedraw = Date.distantPast
    private var lastDrawnBPM = 0
    private var latest: Reading? = Shared.load()
    private var isOnScreen = true
    private var startedAt = Date()
    private var lastReadingAt = Date()
    private var housekeepingTimer: DispatchSourceTimer?
    private var observer: HKObserverQuery?

    private var alwaysLive: Bool { UserDefaults.standard.bool(forKey: "alwaysLive") }

    /// Stop by ourselves at this battery level.
    private let lowBattery: Float = 0.10

    // MARK: - Start and stop

    /// Tapping the complication goes live in Smart mode, or stays live longer.
    func complicationTapped() {
        guard !alwaysLive else { return }
        if session != nil {
            updateLiveUntil()
        } else {
            start()
        }
    }

    /// Only ever called after a tap. Starting a session ends any other workout on the
    /// watch, so the app never starts one by itself.
    func start() {
        guard session == nil, state == .idle else { return }
        guard HKHealthStore.isHealthDataAvailable() else {
            note = "Health isn't available."
            return
        }
        state = .starting
        note = nil
        store.requestAuthorization(toShare: [.workoutType()], read: [heartRate]) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.fail(error.localizedDescription)
                } else {
                    self.startBackgroundUpdates()
                    self.beginSessionWhenAllowed(checksLeft: 6)
                }
            }
        }
    }

    /// Right after the permission screen closes, HealthKit can still report the old
    /// answer for a moment, so check for up to 3 seconds before giving up.
    private func beginSessionWhenAllowed(checksLeft: Int) {
        if store.authorizationStatus(for: .workoutType()) == .sharingAuthorized {
            beginSession()
        } else if checksLeft > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.beginSessionWhenAllowed(checksLeft: checksLeft - 1)
            }
        } else {
            fail("Allow Workouts: Settings > Privacy > Health > LivePulse.")
        }
    }

    func stop(note: String? = nil) {
        guard let session else { return }
        self.note = note
        session.end()
    }

    /// watchOS relaunches the app with this if it crashed during a session.
    func recover() {
        store.recoverActiveWorkoutSession { [weak self] recovered, _ in
            DispatchQueue.main.async {
                guard let self, let recovered, self.session == nil else { return }
                self.attach(recovered)
                self.startedAt = recovered.startDate ?? Date()
                self.state = .running
            }
        }
    }

    private func beginSession() {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .mindAndBody
        configuration.locationType = .indoor
        do {
            let newSession = try HKWorkoutSession(healthStore: store, configuration: configuration)
            attach(newSession)
            let now = Date()
            newSession.startActivity(with: now)
            builder?.beginCollection(withStart: now) { [weak self] success, error in
                guard !success else { return }
                DispatchQueue.main.async {
                    self?.stop(note: error?.localizedDescription ?? "Couldn't read the sensor.")
                }
            }
        } catch {
            fail(error.localizedDescription)
        }
    }

    private func attach(_ newSession: HKWorkoutSession) {
        let newBuilder = newSession.associatedWorkoutBuilder()
        let source = HKLiveWorkoutDataSource(
            healthStore: store,
            workoutConfiguration: newSession.workoutConfiguration
        )
        // Heart rate only: no calories, no distance.
        for type in source.typesToCollect where type != heartRate {
            source.disableCollection(for: type)
        }
        source.enableCollection(for: heartRate, predicate: nil)
        newBuilder.dataSource = source
        newSession.delegate = self
        newBuilder.delegate = self
        session = newSession
        builder = newBuilder
        Shared.isLive = true
        updateLiveUntil()
        startHousekeeping()
    }

    /// Also called when the mode or the Live for setting changes.
    func updateLiveUntil() {
        guard session != nil, !alwaysLive else {
            liveUntil = nil
            return
        }
        let saved = UserDefaults.standard.integer(forKey: "liveMinutes")
        liveUntil = Date().addingTimeInterval(Double(saved > 0 ? saved : 5) * 60)
    }

    private func fail(_ message: String) {
        note = message
        liveUntil = nil
        Shared.isLive = false
        stopHousekeeping()
        session = nil
        builder = nil
        state = .idle
    }

    private func finish() {
        let ended = builder
        ended?.endCollection(withEnd: Date()) { _, _ in
            ended?.discardWorkout()
        }
        stopHousekeeping()
        liveUntil = nil
        Shared.isLive = false
        if let latest {
            reading = latest
            redraw(latest)
        }
        session = nil
        builder = nil
        state = .idle
        Task { @MainActor in BackgroundRefresh.schedule() }
    }

    // MARK: - New readings

    private func publish(_ new: Reading) {
        guard session != nil else { return }
        if let latest, new.date < latest.date { return }
        latest = new
        lastReadingAt = Date()
        if isOnScreen { reading = new }
        redrawIfNeeded(new)
        if let liveUntil, Date() >= liveUntil { stop() }
    }

    /// While the app is off screen, new readings don't touch its views at all.
    func setOnScreen(_ visible: Bool) {
        isOnScreen = visible
        guard visible else { return }
        if reading != latest { reading = latest }
        refreshFromHealth()
    }

    // MARK: - While not live: use the watch's own readings

    func startBackgroundUpdates() {
        if session == nil { Shared.isLive = false }
        if let observer { store.stop(observer) }
        let query = HKObserverQuery(sampleType: heartRate, predicate: nil) { [weak self] _, done, error in
            guard error == nil, !Shared.isLive, let self else {
                done()
                return
            }
            self.refreshFromHealth(source: "Health", completion: done)
        }
        observer = query
        store.execute(query)
        store.enableBackgroundDelivery(for: heartRate, frequency: .immediate) { _, _ in }
    }

    func refreshFromHealth(source: String? = nil, completion: @escaping () -> Void = {}) {
        Shared.newest { [weak self] newest in
            DispatchQueue.main.async {
                if let source { Shared.log(source, newest) }
                if let self, let newest, self.session == nil, newest != self.latest {
                    self.latest = newest
                    if self.isOnScreen { self.reading = newest }
                    self.redraw(newest)
                }
                completion()
            }
        }
    }

    // MARK: - Redrawing the complication

    /// Smart mode is only live for minutes, so it redraws on any change, up to every 5 seconds.
    /// Always live redraws when the number moved by 2 or more. Both redraw at least once a
    /// minute, so the number never looks old.
    private func redrawIfNeeded(_ new: Reading) {
        let saved = UserDefaults.standard.integer(forKey: "redrawSeconds")
        let minimum: TimeInterval = !alwaysLive ? 5 : saved > 0 ? TimeInterval(saved) : 15
        let elapsed = Date().timeIntervalSince(lastRedraw)
        let moved = abs(new.bpm - lastDrawnBPM) >= (alwaysLive ? 2 : 1)
        // Half a second of slack, so a reading at 14.9 s isn't skipped until 19.9 s.
        guard (moved && elapsed >= minimum - 0.5) || elapsed >= max(minimum, 60) - 0.5 else { return }
        redraw(new)
    }

    private func redraw(_ new: Reading) {
        Shared.save(new)
        lastRedraw = Date()
        lastDrawnBPM = new.bpm
        WidgetCenter.shared.reloadTimelines(ofKind: Shared.widgetKind)
    }

    // MARK: - Once a minute: should we still be running?

    private func startHousekeeping() {
        startedAt = Date()
        lastReadingAt = Date()
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 60, repeating: 60, leeway: .seconds(15))
        timer.setEventHandler { [weak self] in self?.housekeeping() }
        timer.resume()
        housekeepingTimer = timer
    }

    private func stopHousekeeping() {
        housekeepingTimer?.cancel()
        housekeepingTimer = nil
    }

    private func housekeeping() {
        let now = Date()
        let battery = WKInterfaceDevice.current().batteryLevel
        let hours = UserDefaults.standard.integer(forKey: "autoStopHours")
        if battery >= 0, battery <= lowBattery {
            stop(note: "Stopped: low battery.")
        } else if now.timeIntervalSince(lastReadingAt) > 600 {
            stop(note: "Stopped: no reading for 10 minutes.")
        } else if let liveUntil, now >= liveUntil {
            stop()
        } else if alwaysLive, hours > 0, now.timeIntervalSince(startedAt) >= Double(hours) * 3600 {
            stop(note: "Stopped after \(hours) h.")
        }
    }
}

// MARK: - HealthKit callbacks (these arrive on a background queue)

extension PulseMonitor: HKWorkoutSessionDelegate {
    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        DispatchQueue.main.async {
            guard workoutSession === self.session else { return }
            switch toState {
            case .running:
                self.state = .running
            case .ended:
                self.finish()
            default:
                break
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard workoutSession === self.session else { return }
            self.note = error.localizedDescription
            self.finish()
        }
    }
}

extension PulseMonitor: HKLiveWorkoutBuilderDelegate {
    func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        guard collectedTypes.contains(heartRate),
              let statistics = workoutBuilder.statistics(for: heartRate),
              let quantity = statistics.mostRecentQuantity() else { return }
        let new = Reading(
            bpm: Int(quantity.doubleValue(for: bpmUnit).rounded()),
            date: statistics.mostRecentQuantityDateInterval()?.end ?? Date()
        )
        DispatchQueue.main.async { self.publish(new) }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
