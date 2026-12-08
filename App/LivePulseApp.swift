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
        scheduleRefresh()
    }

    func handleActiveWorkoutRecovery() {
        PulseMonitor.shared.recover()
    }

    /// A fallback for when HealthKit doesn't wake the app. watchOS decides the real timing.
    private func scheduleRefresh() {
        WKApplication.shared().scheduleBackgroundRefresh(
            withPreferredDate: Date().addingTimeInterval(15 * 60),
            userInfo: nil
        ) { _ in }
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            if task is WKApplicationRefreshBackgroundTask {
                scheduleRefresh()
                PulseMonitor.shared.refreshFromHealth {
                    task.setTaskCompletedWithSnapshot(false)
                }
            } else {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }
}
