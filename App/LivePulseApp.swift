import SwiftUI
import WatchKit

@main
struct LivePulseApp: App {
    @WKApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: PulseMonitor.shared)
        }
    }
}

final class AppDelegate: NSObject, WKApplicationDelegate {
    func handleActiveWorkoutRecovery() {
        PulseMonitor.shared.recover()
    }
}
