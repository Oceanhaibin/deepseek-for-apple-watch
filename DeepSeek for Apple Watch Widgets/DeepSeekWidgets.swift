//
//  DeepSeekWidgets.swift
//  DeepSeek for Apple Watch Widgets
//
//  Created by 张海滨 on 23/4/2026.
//
//  表盘复杂功能：静态入口，点按即打开 DeepSeek 对话。
//

import WidgetKit
import SwiftUI

/// 时间线条目（静态复杂功能，无需刷新）
struct DeepSeekEntry: TimelineEntry {
    let date: Date
}

struct DeepSeekTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DeepSeekEntry {
        DeepSeekEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (DeepSeekEntry) -> Void) {
        completion(DeepSeekEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DeepSeekEntry>) -> Void) {
        completion(Timeline(entries: [DeepSeekEntry(date: Date())], policy: .never))
    }
}

struct DeepSeekWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DeepSeekEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            VStack(spacing: 1) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 14))
                Text("DS")
                    .font(.system(size: 9, weight: .bold))
            }
        case .accessoryCorner:
            Image(systemName: "brain.head.profile")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    Image(systemName: "brain.head.profile")
                        .font(.caption2)
                    Text("DeepSeek")
                        .font(.headline)
                }
                Text("点按开始提问")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        default:
            // accessoryInline
            HStack(spacing: 3) {
                Image(systemName: "brain.head.profile")
                Text("DeepSeek 提问")
            }
        }
    }
}

@main
struct DeepSeekWidgets: Widget {
    let kind: String = "DeepSeekComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DeepSeekTimelineProvider()) { entry in
            DeepSeekWidgetEntryView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("DeepSeek")
        .description("从表盘快速打开 DeepSeek 对话")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}
