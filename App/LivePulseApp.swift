import SwiftUI
import WatchKit

@main
struct LivePulseApp: App {
    @WKApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: PulseMonitor.shared)
                .onOpenURL { url in
                    if url == Shared.liveURL { PulseMonitor.shared.complicationTapped() }
                }
        }
    }
}

final class AppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        PulseMonitor.shared.startBackgroundUpdates()
        BackgroundRefresh.schedule()
    }

    func handleActiveWorkoutRecovery() {
        PulseMonitor.shared.recover()
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            if task is WKApplicationRefreshBackgroundTask {
                BackgroundRefresh.schedule()
                PulseMonitor.shared.refreshFromHealth(source: "App") {
                    task.setTaskCompletedWithSnapshot(false)
                }
            } else {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }
}

/// On the watch, HealthKit wakes an app about once an hour at most. Background refresh can
/// come up to four times an hour with our complication on the face, so this is the main way
/// to get new readings while not live. watchOS decides the real timing. Scheduling again
/// replaces the last request, so it's safe to call often.
@MainActor
enum BackgroundRefresh {
    static func schedule() {
        WKApplication.shared().scheduleBackgroundRefresh(
            withPreferredDate: Date().addingTimeInterval(15 * 60),
            userInfo: nil
        ) { error in
            if error != nil { Shared.log("Refresh refused", nil) }
        }
    }
}
