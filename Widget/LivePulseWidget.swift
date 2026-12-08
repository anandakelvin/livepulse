import SwiftUI
import WidgetKit

@main
struct LivePulseWidgetBundle: WidgetBundle {
    var body: some Widget {
        PulseComplication()
    }
}

struct PulseEntry: TimelineEntry {
    let date: Date
    let reading: Reading?

    var minutesOld: Int {
        guard let reading else { return 0 }
        return max(0, Int(date.timeIntervalSince(reading.date) / 60))
    }

    var isFresh: Bool { reading != nil && minutesOld < 2 }
    var bpmText: String { reading.map { String($0.bpm) } ?? "--" }

    /// Empty while fresh, then "2m+" or "1h+", so an old number never looks live.
    var ageText: String {
        guard reading != nil, !isFresh else { return "" }
        return minutesOld < 60 ? "\(minutesOld)m+" : "\(minutesOld / 60)h+"
    }
}

struct PulseProvider: TimelineProvider {
    func placeholder(in context: Context) -> PulseEntry {
        PulseEntry(date: Date(), reading: Reading(bpm: 72, date: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (PulseEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            Shared.newest { completion(PulseEntry(date: Date(), reading: $0)) }
        }
    }

    /// The first entry is the current number. The rest only play if no newer reading
    /// replaces this timeline: they mark the number as old. Every entry is drawn on every
    /// redraw, so keep the list short while live.
    func getTimeline(in context: Context, completion: @escaping (Timeline<PulseEntry>) -> Void) {
        Shared.newest { reading in
            if !Shared.isLive { Shared.log("Face", reading) }
            let now = Date()
            var entries = [PulseEntry(date: now, reading: reading)]
            if let reading {
                let marks = Shared.isLive ? [2, 15, 60] : [2, 5, 10, 15, 20, 30, 45, 60, 120]
                for minutes in marks {
                    let date = reading.date.addingTimeInterval(Double(minutes) * 60 + 1)
                    if date > now {
                        entries.append(PulseEntry(date: date, reading: reading))
                    }
                }
            }
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(10 * 60))))
        }
    }
}

struct PulseComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Shared.widgetKind, provider: PulseProvider()) { entry in
            PulseView(entry: entry)
                .widgetURL(Shared.liveURL)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Heart Rate")
        .description("Your live heart rate.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
    }
}

struct PulseView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PulseEntry

    private var heartColor: Color { entry.isFresh ? .red : .gray }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(inlineText, systemImage: "heart.fill")
        case .accessoryCorner:
            Text(entry.bpmText)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundStyle(entry.isFresh ? Color.primary : Color.gray)
                .widgetLabel(entry.isFresh ? "BPM" : "BPM \(entry.ageText)")
        case .accessoryRectangular:
            HStack(spacing: 6) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(heartColor)
                    .widgetAccentable()
                Text(entry.bpmText)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                VStack(alignment: .leading) {
                    Text("BPM").font(.caption2)
                    Text(entry.ageText).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        default:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -1) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(heartColor)
                        .widgetAccentable()
                    Text(entry.bpmText)
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    if !entry.ageText.isEmpty {
                        Text(entry.ageText)
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var inlineText: String {
        entry.isFresh ? "\(entry.bpmText) BPM" : "\(entry.bpmText) BPM \(entry.ageText)"
    }
}
