//
//  UsageCost.swift
//  DeepSeek for Apple Watch
//
//  Created by 张海滨 on 23/4/2026.
//
//  基于 DeepSeek 官方中文定价（https://api-docs.deepseek.com/zh-cn/quick_start/pricing/）
//  的本次请求费用估算（人民币/元）。
//  高峰时段：北京时间周一至周五 9:00–12:00、14:00–18:00，不含中国法定节假日。
//

import Foundation

/// DeepSeek V4 定价（元 / 百万 token，空闲时段）。
/// 高峰时段价格翻倍：北京时间周一至周五 9:00–12:00、14:00–18:00（不含中国法定节假日）。
enum CostEstimator {
    private struct Price {
        let inputCacheHit: Double   // 输入（缓存命中）
        let inputCacheMiss: Double  // 输入（缓存未命中）
        let output: Double
    }

    private struct HolidayPeriod {
        let year: Int
        let month: Int
        let startDay: Int
        let endDay: Int
    }

    /// 国务院办公厅公布的放假日（含调休）。
    /// 来源：
    /// - 2026 年：https://www.gov.cn/zhengce/zhengceku/202511/content_7047091.htm
    /// - 2027 年：https://www.gov.cn/zhengce/content/202611/content_7085101.htm
    /// 后续年份的放假安排公布后需继续补充；未收录的年份暂按普通周一至周五处理。
    private static let chineseHolidayPeriods: [HolidayPeriod] = [
        // 2026 年
        .init(year: 2026, month: 1, startDay: 1, endDay: 3),     // 元旦
        .init(year: 2026, month: 2, startDay: 15, endDay: 23),  // 春节
        .init(year: 2026, month: 4, startDay: 4, endDay: 6),    // 清明节
        .init(year: 2026, month: 5, startDay: 1, endDay: 5),    // 劳动节
        .init(year: 2026, month: 6, startDay: 19, endDay: 21),  // 端午节
        .init(year: 2026, month: 9, startDay: 25, endDay: 27),  // 中秋节
        .init(year: 2026, month: 10, startDay: 1, endDay: 7),   // 国庆节
        // 2027 年
        .init(year: 2027, month: 1, startDay: 1, endDay: 3),     // 元旦
        .init(year: 2027, month: 2, startDay: 5, endDay: 13),   // 春节
        .init(year: 2027, month: 4, startDay: 3, endDay: 5),    // 清明节
        .init(year: 2027, month: 5, startDay: 1, endDay: 5),    // 劳动节
        .init(year: 2027, month: 6, startDay: 9, endDay: 9),    // 端午节
        .init(year: 2027, month: 9, startDay: 15, endDay: 15),  // 中秋节
        .init(year: 2027, month: 10, startDay: 1, endDay: 7),   // 国庆节
    ]

    private static let shanghaiCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .gmt
        return calendar
    }()

    private static func price(for model: String) -> Price {
        if model.contains("flash") {
            // deepseek-flash（DeepSeek-V4.1-Flash）
            return Price(inputCacheHit: 0.02, inputCacheMiss: 1.0, output: 4.0)
        }
        // deepseek-v4-pro
        return Price(inputCacheHit: 0.15, inputCacheMiss: 4.5, output: 13.5)
    }

    /// 是否为高峰计费时段。
    /// 官方规则：北京时间周一至周五 9:00–12:00、14:00–18:00，不含中国法定节假日；
    /// 周末（包括调休上班的周末）和法定节假日全天按空闲时段计。
    static func isPeakHour(at date: Date = Date()) -> Bool {
        let calendar = shanghaiCalendar
        let components = calendar.dateComponents([.year, .month, .day, .hour, .weekday], from: date)
        guard let weekday = components.weekday,
              (2...6).contains(weekday),
              !isChineseHoliday(components) else {
            return false
        }
        let hour = components.hour ?? 0
        return (hour >= 9 && hour < 12) || (hour >= 14 && hour < 18)
    }

    private static func isChineseHoliday(_ components: DateComponents) -> Bool {
        guard let year = components.year,
              let month = components.month,
              let day = components.day else {
            return false
        }
        return chineseHolidayPeriods.contains { period in
            period.year == year
                && period.month == month
                && day >= period.startDay
                && day <= period.endDay
        }
    }

    /// 估算本次请求费用（人民币/元）。
    /// - Parameter date: 计费判断所用的日期；默认当前时间，便于测试。
    static func estimateCost(model: String, usage: TokenUsage, at date: Date = Date()) -> Double? {
        let p = price(for: model)
        let multiplier = isPeakHour(at: date) ? 2.0 : 1.0
        let cached = usage.input_tokens_details?.cached_tokens ?? 0
        let miss = max(0, usage.input_tokens - cached)
        let cost = (Double(miss) * p.inputCacheMiss
                    + Double(cached) * p.inputCacheHit
                    + Double(usage.output_tokens) * p.output) / 1_000_000 * multiplier
        return cost
    }
}
