//
//  MarkdownTable.swift
//  DeepSeek for Apple Watch
//
//  Created by 张海滨 on 23/4/2026.
//
//  轻量 Markdown 表格解析：把源码按"普通文本 / 表格块"切分，
//  表格块用 SwiftUI Grid 渲染（AttributedString 不支持表格）。
//

import Foundation

/// 一个 Markdown 表格块
struct MarkdownTable: Identifiable {
    let id = UUID()
    let header: [String]
    let rows: [[String]]
}

/// Markdown 内容切分后的片段
enum MarkdownSegment {
    case text(String)
    case table(MarkdownTable)
}

/// 把 Markdown 源码切分为文本/表格片段。
/// 表格识别规则：以 `|` 开头的行，且下一行是分隔行（由 - 和 : 组成）。
func parseMarkdownSegments(_ source: String) -> [MarkdownSegment] {
    var segments: [MarkdownSegment] = []
    var textBuffer: [String] = []
    let lines = source.components(separatedBy: "\n")

    func flushText() {
        if !textBuffer.isEmpty {
            segments.append(.text(textBuffer.joined(separator: "\n")))
            textBuffer.removeAll()
        }
    }

    var i = 0
    while i < lines.count {
        let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|"), i + 1 < lines.count, isTableSeparatorLine(lines[i + 1]) {
            flushText()
            var block: [String] = []
            while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                block.append(lines[i])
                i += 1
            }
            if let table = makeTable(from: block) {
                segments.append(.table(table))
            }
        } else {
            textBuffer.append(lines[i])
            i += 1
        }
    }
    flushText()
    return segments
}

/// 是否为表格分隔行（如 |---|---| 或 |:--:|--:|）
private func isTableSeparatorLine(_ line: String) -> Bool {
    let trimmed = line.trimmingCharacters(in: .whitespaces)
    guard trimmed.contains("|") else { return false }
    let cells = trimmed.split(separator: "|", omittingEmptySubsequences: false)
    let meaningful = cells.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    guard !meaningful.isEmpty else { return false }
    return meaningful.allSatisfy { cell in
        let content = cell.trimmingCharacters(in: .whitespaces)
        return !content.isEmpty && content.allSatisfy { $0 == "-" || $0 == ":" }
    }
}

/// 从表格块构造表格（跳过分隔行，要求至少一行数据）
private func makeTable(from block: [String]) -> MarkdownTable? {
    guard block.count >= 2 else { return nil }
    let header = parseTableRow(block[0])
    guard !header.isEmpty else { return nil }
    var rows: [[String]] = []
    for line in block.dropFirst() {
        if isTableSeparatorLine(line) { continue }
        let row = parseTableRow(line)
        if !row.isEmpty {
            rows.append(row)
        }
    }
    guard !rows.isEmpty else { return nil }
    return MarkdownTable(header: header, rows: rows)
}

/// 解析一行表格单元格
private func parseTableRow(_ line: String) -> [String] {
    var cells = line.split(separator: "|", omittingEmptySubsequences: false)
        .map { String($0).trimmingCharacters(in: .whitespaces) }
    if cells.first?.isEmpty == true { cells.removeFirst() }
    if cells.last?.isEmpty == true { cells.removeLast() }
    return cells
}
