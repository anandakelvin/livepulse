import SwiftUI

struct ContentView: View {
    @ObservedObject var monitor: PulseMonitor
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("redrawSeconds") private var redrawSeconds = 15
    @AppStorage("autoStopHours") private var autoStopHours = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(monitor.state == .running ? Color.red : Color.gray)
                        Text(bpmText)
                            .font(.system(size: 52, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("BPM")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let reading = monitor.reading {
                        Text("at \(reading.date.formatted(date: .omitted, time: .standard))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Button(buttonTitle) {
                        if monitor.state == .running {
                            monitor.stop()
                        } else {
                            monitor.start()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(monitor.state == .running ? Color.gray : Color.red)
                    .disabled(monitor.state == .starting)

                    if let note = monitor.note {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                    }

                    Picker("Update watch face", selection: $redrawSeconds) {
                        Text("Every 5 s").tag(5)
                        Text("Every 15 s").tag(15)
                        Text("Every 30 s").tag(30)
                        Text("Every 60 s").tag(60)
                    }
                    .pickerStyle(.navigationLink)

                    Picker("Stop by itself", selection: $autoStopHours) {
                        Text("Never").tag(0)
                        Text("After 1 h").tag(1)
                        Text("After 2 h").tag(2)
                        Text("After 4 h").tag(4)
                        Text("After 8 h").tag(8)
                    }
                    .pickerStyle(.navigationLink)
                }
            }
            .navigationTitle("LivePulse")
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            monitor.setOnScreen(phase != .background)
        }
    }

    private var bpmText: String {
        monitor.reading.map { String($0.bpm) } ?? "--"
    }

    private var buttonTitle: String {
        switch monitor.state {
        case .idle: return "Start"
        case .starting: return "Starting..."
        case .running: return "Stop"
        }
    }
}
