// Extensión WidgetKit & ActivityKit (iOS 16.1–18+) lista para añadir en un target Widget Extension de Xcode
// Lee el mismo snapshot JSON generado por EWFLiveStatusManager.

import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
struct EWFTransferAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var fileName: String
        var progress: Double
        var txRate: String
        var rxRate: String
        var serverUrl: String
    }
    var deviceName: String
}

@available(iOS 16.1, *)
struct EWFTransferLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EWFTransferAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "arrow.up.arrow.down.circle.fill")
                    .font(.title2)
                    .foregroundColor(.cyan)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.fileName.isEmpty ? context.state.serverUrl : context.state.fileName)
                        .font(.headline)
                    ProgressView(value: context.state.progress)
                        .tint(.cyan)
                }
                Text("\(context.state.txRate)")
                    .font(.caption.monospacedDigit())
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.txRate, systemImage: "arrow.down.circle.fill")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Label(context.state.rxRate, systemImage: "arrow.up.circle.fill")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.progress)
                    Text(context.state.serverUrl).font(.caption2.monospaced())
                }
            } compactLeading: {
                Image(systemName: "wifi").foregroundColor(.cyan)
            } compactTrailing: {
                Text("\(Int(context.state.progress * 100))%").font(.caption2.monospacedDigit())
            } minimal: {
                Image(systemName: "wifi")
            }
        }
    }
}
#endif

struct EWFWidgetEntry: TimelineEntry {
    let date: Date
    let running: Bool
    let url: String
    let freeText: String
    let txRate: String
}

struct EWFProvider: TimelineProvider {
    func placeholder(in context: Context) -> EWFWidgetEntry {
        EWFWidgetEntry(date: Date(), running: true, url: "http://iphone.files.local:8080", freeText: "18 GB", txRate: "12 MB/s")
    }
    func getSnapshot(in context: Context, completion: @escaping (EWFWidgetEntry) -> Void) {
        completion(loadEntry())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<EWFWidgetEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
        completion(Timeline(entries: [loadEntry()], policy: .after(next)))
    }
    private func loadEntry() -> EWFWidgetEntry {
        if let data = UserDefaults(suiteName: "group.com.fotospixel.transfer.ios")?.data(forKey: "ewf_widget_snapshot_json"),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return EWFWidgetEntry(
                date: Date(),
                running: (json["running"] as? Bool) ?? false,
                url: (json["url"] as? String) ?? "http://iphone.files.local:8080",
                freeText: (json["freeText"] as? String) ?? "--",
                txRate: (json["txRate"] as? String) ?? "0 B/s"
            )
        }
        return placeholder(in: .init())
    }
}

struct EWFStatusWidgetView: View {
    var entry: EWFWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Circle().fill(entry.running ? Color.green : Color.red).frame(width: 8, height: 8)
                Text("Expressive Web Files").font(.caption.bold())
            }
            Text(entry.url).font(.caption2.monospaced()).lineLimit(1)
            Spacer()
            Text("Libre: \(entry.freeText) · \(entry.txRate)").font(.caption2).foregroundColor(.secondary)
        }
        .padding()
    }
}
