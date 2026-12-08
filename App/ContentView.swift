import SwiftUI

struct ContentView: View {
    @ObservedObject var monitor: PulseMonitor
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("redrawSeconds") private var redrawSeconds = 15
    @AppStorage("autoStopHours") private var autoStopHours = 0
    @AppStorage("alwaysLive") private var alwaysLive = false
    @AppStorage("liveMinutes") private var liveMinutes = 5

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

                    if let liveUntil = monitor.liveUntil {
                        Text("Live until \(liveUntil.formatted(date: .omitted, time: .shortened))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if let reading = monitor.reading {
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

                    if !alwaysLive {
                        Picker("Live for", selection: $liveMinutes) {
                            Text("1 min").tag(1)
                            Text("5 min").tag(5)
                            Text("15 min").tag(15)
                        }
                        .pickerStyle(.navigationLink)
                    }

                    Toggle(isOn: $alwaysLive) {
                        Text("Always live")
                        Text("Uses more battery")
                    }

                    if alwaysLive {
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

                    NavigationLink("Update log") { UpdateLog() }
                }
            }
            .navigationTitle("LivePulse")
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            monitor.setOnScreen(phase != .background)
            if phase == .background { BackgroundRefresh.schedule() }
        }
        .onChange(of: alwaysLive) { monitor.updateLiveUntil() }
        .onChange(of: liveMinutes) { monitor.updateLiveUntil() }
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

struct UpdateLog: View {
    @State private var lines: [String] = []

    var body: some View {
        List(lines.indices, id: \.self) { index in
            Text(lines[index]).font(.caption2)
        }
        .navigationTitle("Update log")
        .onAppear { lines = Shared.updateLog }
    }
}
