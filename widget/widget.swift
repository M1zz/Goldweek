//
//  widget.swift
//  휴가캘린더 위젯
//

import WidgetKit
import SwiftUI

// MARK: - 위젯 데이터

struct LeaveWidgetData {
    let remainingLeave: Double
    let totalLeave: Double
    let bonusLeave: Double
    let nextLeaveDate: Date?
    let nextLeaveType: String?
    let nextLeaveNote: String?
    let nextLeaveDuration: Int       // 다음 휴가 기간 (일)
    let daysUntilNextLeave: Int      // -1 = 예정 없음, 0 = 오늘, N = N일 후
    let remainingPercentage: Double
    let userName: String

    // 소진 속도 관련
    let elapsedRatio: Double
    let actualUsedRatio: Double
    let burnRate: Double
    let remainingDays: Int

    var totalAvailable: Double { remainingLeave + bonusLeave }

    var hasUpcomingLeave: Bool { daysUntilNextLeave >= 0 }

    /// 설레는 D-day 문구
    var ddayLabel: String {
        switch daysUntilNextLeave {
        case 0:  return "D-DAY"
        case 1:  return "D-1"
        default: return "D-\(daysUntilNextLeave)"
        }
    }

    static let placeholder = LeaveWidgetData(
        remainingLeave: 10.0,
        totalLeave: 15.0,
        bonusLeave: 2.0,
        nextLeaveDate: Calendar.current.date(byAdding: .day, value: 5, to: Date()),
        nextLeaveType: "annual",
        nextLeaveNote: String(localized: "제주도 여행", comment: "위젯 갤러리 미리보기에 보이는 예시 휴가 메모"),
        nextLeaveDuration: 3,
        daysUntilNextLeave: 5,
        remainingPercentage: 0.67,
        userName: "",
        elapsedRatio: 0.5,
        actualUsedRatio: 0.33,
        burnRate: 0.66,
        remainingDays: 180
    )

    /// `date` 날 기준으로 읽는다 — 저장된 D-day 숫자는 앱을 연 날 기준이라 다음 날이면 틀린다
    static func load(on date: Date = Date()) -> LeaveWidgetData {
        guard let defaults = UserDefaults(suiteName: "group.com.Ysoup.LeaveWise") else {
            return .placeholder
        }
        let hasData = defaults.object(forKey: "totalLeave") != nil
        guard hasData else { return .placeholder }

        // 연차가 새로 생기는 날부터는 앱이 미리 적어 둔 새해 숫자를 쓴다 — 앱을 안 열어도 지난해 연차에 머물지 않게
        let nextYear = (defaults.dictionary(forKey: "nextYear") as? [String: Double])
            .flatMap { $0["start"].map { date.timeIntervalSince1970 >= $0 } == true ? $0 : nil }
        func number(_ key: String) -> Double { nextYear?[key] ?? defaults.double(forKey: key) }

        let remaining  = number("remainingLeave")
        let total      = number("totalLeave")
        let bonus      = number("bonusLeave")
        let percentage = total > 0 ? remaining / total : 0
        var nextDate   = defaults.object(forKey: "nextLeaveDate") as? Date
        var nextType   = defaults.string(forKey: "nextLeaveType")
        var nextNote   = defaults.string(forKey: "nextLeaveNote")
        var duration   = defaults.integer(forKey: "nextLeaveDuration")
        var daysUntil  = defaults.object(forKey: "daysUntilNextLeave") != nil
                         ? defaults.integer(forKey: "daysUntilNextLeave") : -1

        // 다가오는 휴가 목록이 있으면 그 날 기준으로 다음 휴가와 D-day를 다시 센다
        let cal = Calendar.current
        let today = cal.startOfDay(for: date)
        if let list = defaults.array(forKey: "upcomingLeaves") as? [[String: Any]] {
            let next = list.first { item in
                guard let start = item["start"] as? Double else { return false }
                return cal.startOfDay(for: Date(timeIntervalSince1970: start)) >= today
            }
            if let next, let start = next["start"] as? Double {
                let startDate = Date(timeIntervalSince1970: start)
                let endDate = (next["end"] as? Double).map { Date(timeIntervalSince1970: $0) } ?? startDate
                nextDate = startDate
                nextType = next["type"] as? String
                nextNote = next["note"] as? String
                duration = (cal.dateComponents([.day], from: cal.startOfDay(for: startDate),
                                               to: cal.startOfDay(for: endDate)).day ?? 0) + 1
                daysUntil = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: startDate)).day ?? 0
            } else {
                nextDate = nil
                nextType = nil
                nextNote = nil
                duration = 0
                daysUntil = -1
            }
        } else if let stored = nextDate {
            // 예전 버전 앱이 저장한 값 — 날짜로 다시 센다
            let d = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: stored)).day ?? 0
            daysUntil = d >= 0 ? d : -1
        }
        let userName   = defaults.string(forKey: "userName") ?? ""

        let elapsedRatio    = number("elapsedRatio")
        let actualUsedRatio = number("actualUsedRatio")
        let burnRate        = number("burnRate")
        var remainingDays   = defaults.integer(forKey: "remainingDaysUntilReset")
        // 갱신까지 남은 날도 그 날 기준으로 — 연차 시작 월이 저장돼 있으면 다시 센다
        // 기준일이 월 중간일 수 있다 (입사일 기준 — 3월 21일). 예전 앱은 일을 안 남겨 1일로 본다.
        let startMonth = defaults.integer(forKey: "yearStartMonth")
        let startDay = max(1, defaults.integer(forKey: "yearStartDay"))
        if (1...12).contains(startMonth) {
            func reset(in year: Int) -> Date? {
                guard let first = cal.date(from: DateComponents(year: year, month: startMonth, day: 1)) else { return nil }
                let length = cal.range(of: .day, in: .month, for: first)?.count ?? 28
                return cal.date(byAdding: .day, value: min(startDay, length) - 1, to: first)
            }
            let year = cal.component(.year, from: today)
            if let thisYear = reset(in: year), let next = today >= thisYear ? reset(in: year + 1) : thisYear {
                remainingDays = max(0, cal.dateComponents([.day], from: today, to: next).day ?? remainingDays)
            }
        }

        return LeaveWidgetData(
            remainingLeave: remaining,
            totalLeave: total,
            bonusLeave: bonus,
            nextLeaveDate: nextDate,
            nextLeaveType: nextType,
            nextLeaveNote: nextNote,
            nextLeaveDuration: duration,
            daysUntilNextLeave: daysUntil,
            remainingPercentage: percentage,
            userName: userName,
            elapsedRatio: elapsedRatio,
            actualUsedRatio: actualUsedRatio,
            burnRate: burnRate > 0 ? burnRate : 1.0,
            remainingDays: remainingDays
        )
    }
}

// MARK: - Timeline Provider

struct LeaveWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> LeaveWidgetEntry {
        LeaveWidgetEntry(date: Date(), data: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (LeaveWidgetEntry) -> Void) {
        completion(LeaveWidgetEntry(date: Date(), data: LeaveWidgetData.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LeaveWidgetEntry>) -> Void) {
        // 앞으로 7일 자정마다 항목을 미리 만든다 — 시스템이 위젯을 다시 불러 주지 않아도
        // 날이 바뀌면 D-day가 줄어든다 (예전엔 앱을 열어야만 바뀌었다)
        let cal = Calendar.current
        let now = Date()
        var entries = [LeaveWidgetEntry(date: now, data: LeaveWidgetData.load(on: now))]
        let today = cal.startOfDay(for: now)
        for offset in 1...7 {
            guard let midnight = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            entries.append(LeaveWidgetEntry(date: midnight, data: LeaveWidgetData.load(on: midnight)))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct LeaveWidgetEntry: TimelineEntry {
    let date: Date
    let data: LeaveWidgetData
}

// MARK: - 공통 색상

private let greenColor  = Color(red: 0.15, green: 0.68, blue: 0.38)
private let blueColor   = Color(red: 0.0,  green: 0.4,  blue: 0.9)
private let orangeColor = Color(red: 0.95, green: 0.5,  blue: 0.0)
private let redColor    = Color(red: 0.9,  green: 0.2,  blue: 0.2)
private let goldColor   = Color(red: 1.0,  green: 0.75, blue: 0.0)

// MARK: - 글자 크기
// 위젯의 모든 글은 본문 크기(17pt) 이상이다. 자리가 정해져 있어 글자 크기 설정을 따라 더 커지면 잘리므로
// 기본 크기에 묶어 두고, 다 들어가지 않는 정보는 줄이지 않고 뺀다.

private extension View {
    func widgetText() -> some View { dynamicTypeSize(.large) }
}

private func ddayColor(_ days: Int) -> Color {
    switch days {
    case 0:     return goldColor
    case 1...3: return blueColor
    default:    return greenColor
    }
}

// MARK: - D-Day 위젯 (Small)

struct DDaySmallView: View {
    var entry: LeaveWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("다음 휴가")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if entry.data.hasUpcomingLeave {
                // D-day 숫자가 주인공
                Text(entry.data.ddayLabel)
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(ddayColor(entry.data.daysUntilNextLeave))
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let nextDate = entry.data.nextLeaveDate {
                    // 기간은 자리가 남을 때만 (머리말이 두 줄로 접히는 언어에서는 뺀다)
                    ViewThatFits(in: .vertical) {
                        if entry.data.nextLeaveDuration > 1 {
                            VStack(alignment: .leading, spacing: 0) {
                                dateLine(nextDate)
                                Text("\(entry.data.nextLeaveDuration)일간")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        dateLine(nextDate)
                    }
                }
            } else {
                Spacer(minLength: 0)
                Image(systemName: "moon.zzz.fill")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
                Text("휴가 미정")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }

    private func dateLine(_ date: Date) -> some View {
        Text(date, format: .dateTime.month().day().weekday())
            .font(.body)
            .lineLimit(1)
    }
}

// MARK: - D-Day 위젯 (Medium)

struct DDayMediumView: View {
    var entry: LeaveWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "airplane.departure")
                    .font(.body)
                    .foregroundStyle(blueColor)
                Text("다음 휴가")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if entry.data.hasUpcomingLeave {
                HStack(alignment: .center, spacing: 16) {
                    Text(entry.data.ddayLabel)
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(ddayColor(entry.data.daysUntilNextLeave))
                        .lineLimit(1)
                        .fixedSize()

                    if let nextDate = entry.data.nextLeaveDate {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(nextDate, format: .dateTime.month().day().weekday())
                                .font(.body.weight(.semibold))
                                .lineLimit(1)
                            if let note = entry.data.nextLeaveNote, !note.isEmpty {
                                Text(note)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            if entry.data.nextLeaveDuration > 1 {
                                Text("\(entry.data.nextLeaveDuration)일간")
                                    .font(.body)
                                    .foregroundStyle(blueColor)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            } else {
                Text("휴가 미정")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }
}

// MARK: - D-Day 위젯 정의

struct DDayWidget: Widget {
    let kind: String = "DDayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LeaveWidgetProvider()) { entry in
            DDayWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("휴가 D-Day")
        .description("다음 휴가까지 남은 날을 카운트다운으로 확인하세요")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DDayWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: LeaveWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:  DDaySmallView(entry: entry)
        case .systemMedium: DDayMediumView(entry: entry)
        default:            DDaySmallView(entry: entry)
        }
    }
}

// MARK: - 기존 연차 위젯 (Small)

/// 남은 연차 숫자와 덤. 작은 위젯과 중간 위젯 왼쪽이 같이 쓴다
private struct RemainingLeaveBlock: View {
    let data: LeaveWidgetData

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("남은 연차")
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(formatDays(data.totalAvailable))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(greenColor)
                    .lineLimit(1)
                Text("일")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            if data.bonusLeave > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "gift.fill")
                        .font(.body)
                    Text("+\(formatDays(data.bonusLeave))일")
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                }
                .foregroundStyle(orangeColor)
            }
        }
    }
}

struct LeaveWidgetSmallView: View {
    var entry: LeaveWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RemainingLeaveBlock(data: entry.data)

            Spacer(minLength: 4)

            ProgressView(value: min(max(entry.data.remainingPercentage, 0), 1))
                .progressViewStyle(.linear)
                .tint(greenColor)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }
}

// MARK: - 기존 연차 위젯 (Medium)

struct LeaveWidgetMediumView: View {
    var entry: LeaveWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                RemainingLeaveBlock(data: entry.data)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(Color(.separator).opacity(0.3))
                    .frame(width: 1)
                    .padding(.vertical, 6)

                // 다가오는 휴가
                VStack(alignment: .leading, spacing: 2) {
                    if entry.data.hasUpcomingLeave, let nextDate = entry.data.nextLeaveDate {
                        HStack(spacing: 6) {
                            Image(systemName: "airplane.departure")
                                .font(.body)
                            Text(entry.data.ddayLabel)
                                .font(.system(.title2, design: .rounded).weight(.black))
                                .lineLimit(1)
                        }
                        .foregroundStyle(blueColor)
                        Text(nextDate, format: .dateTime.month().day().weekday())
                            .font(.body)
                            .lineLimit(1)
                        if entry.data.nextLeaveDuration > 1 {
                            Text("\(entry.data.nextLeaveDuration)일간")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    } else {
                        Image(systemName: "moon.zzz")
                            .font(.title3)
                            .foregroundStyle(.tertiary)
                        Text("휴가 없음")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 4)

            ProgressView(value: min(max(entry.data.remainingPercentage, 0), 1))
                .progressViewStyle(.linear)
                .tint(greenColor)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }
}

// MARK: - 연차 현황 위젯 (Large)

struct LeaveWidgetLargeView: View {
    var entry: LeaveWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 헤더
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .foregroundStyle(blueColor)
                Text("Goldweek")
                    .font(.headline)
            }
            .padding(.bottom, 8)

            // D-Day 섹션
            if entry.data.hasUpcomingLeave {
                HStack(alignment: .center, spacing: 12) {
                    Text(entry.data.ddayLabel)
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(ddayColor(entry.data.daysUntilNextLeave))
                        .lineLimit(1)
                        .fixedSize()
                    Spacer(minLength: 0)
                    if let nextDate = entry.data.nextLeaveDate {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(nextDate, format: .dateTime.month().day().weekday())
                                .font(.body.weight(.semibold))
                                .lineLimit(1)
                            if let note = entry.data.nextLeaveNote, !note.isEmpty {
                                Text(note)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            if entry.data.nextLeaveDuration > 1 {
                                Text("\(entry.data.nextLeaveDuration)일간")
                                    .font(.body)
                                    .foregroundStyle(blueColor)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(ddayColor(entry.data.daysUntilNextLeave).opacity(0.08))
                )
            } else {
                HStack(alignment: .top) {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(blueColor)
                    Text("앱에서 휴가 계획을 추가해보세요")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 8)
            }

            Spacer(minLength: 6)

            // 연차 현황
            HStack {
                Text("연차 현황")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text("\(Int(entry.data.remainingPercentage * 100))%")
                    .font(.headline)
                    .foregroundStyle(greenColor)
            }

            ProgressView(value: min(max(entry.data.remainingPercentage, 0), 1))
                .progressViewStyle(.linear)
                .tint(progressColor)
                .scaleEffect(x: 1, y: 1.5, anchor: .center)
                .padding(.vertical, 6)

            statRow("총 연차", value: Text("\(Int(entry.data.totalLeave))일"), color: .primary)
            statRow("남은 연차", value: Text("\(formatDays(entry.data.remainingLeave))일"), color: greenColor)
            if entry.data.bonusLeave > 0 {
                statRow("보너스", value: Text("+\(formatDays(entry.data.bonusLeave))일"), color: orangeColor)
            }

            Spacer(minLength: 6)

            // 소진 속도
            HStack(spacing: 6) {
                Image(systemName: burnRateIcon)
                    .font(.body)
                Text("소진 속도: \(burnRateText)")
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(burnRateColor)

            Text("갱신까지 \(entry.data.remainingDays)일")
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }

    private func statRow(_ title: LocalizedStringKey, value: Text, color: Color) -> some View {
        HStack {
            Text(title)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            value
                .font(.body.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
        }
    }

    private var progressColor: Color {
        let pct = entry.data.remainingPercentage
        if pct > 0.5 { return greenColor }
        if pct > 0.25 { return orangeColor }
        return redColor
    }

    private var burnRateText: String {
        let r = entry.data.burnRate
        if r < 0.7 { return String(localized: "느림") }
        if r < 0.9 { return String(localized: "조금 느림") }
        if r <= 1.1 { return String(localized: "적정 ✓") }
        if r <= 1.3 { return String(localized: "조금 빠름") }
        return String(localized: "빠름")
    }
    private var burnRateIcon: String {
        let r = entry.data.burnRate
        if r < 0.9 { return "tortoise.fill" }
        if r <= 1.1 { return "checkmark.circle.fill" }
        return "flame.fill"
    }
    private var burnRateColor: Color {
        let r = entry.data.burnRate
        if r < 0.9 { return orangeColor }
        if r <= 1.1 { return greenColor }
        return redColor
    }
}

// MARK: - 기존 연차 위젯 정의

struct LeaveWidget: Widget {
    let kind: String = "LeaveWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LeaveWidgetProvider()) { entry in
            LeaveWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("연차 현황")
        .description("남은 연차와 다가오는 휴가를 확인하세요")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct LeaveWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: LeaveWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:  LeaveWidgetSmallView(entry: entry)
        case .systemMedium: LeaveWidgetMediumView(entry: entry)
        case .systemLarge:  LeaveWidgetLargeView(entry: entry)
        default:            LeaveWidgetSmallView(entry: entry)
        }
    }
}

// MARK: - 잠금화면 위젯 (강화)

struct LeaveAccessoryWidget: Widget {
    let kind: String = "LeaveAccessoryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LeaveWidgetProvider()) { entry in
            LeaveAccessoryView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("남은 연차")
        .description("잠금화면에서 D-day와 남은 연차를 확인하세요")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LeaveAccessoryView: View {
    @Environment(\.widgetFamily) var family
    var entry: LeaveWidgetEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            accessoryCircularView

        case .accessoryRectangular:
            accessoryRectangularView

        case .accessoryInline:
            accessoryInlineView

        default:
            Text(String(format: "%.0f", entry.data.totalAvailable))
        }
    }

    // 원형: D-day 숫자가 주인공. 휴가 없으면 남은 연차 일수.
    // 글자 크기는 시스템이 정하는 자리라 글꼴 종류만 고르고, 동그라미에 들어가는 가장 큰 것을 쓴다
    private var accessoryCircularView: some View {
        let label = entry.data.hasUpcomingLeave ? Text(verbatim: "D-") : Text("연차")
        let value = entry.data.hasUpcomingLeave
            ? (entry.data.daysUntilNextLeave == 0 ? "DAY" : "\(entry.data.daysUntilNextLeave)")
            : formatDays(entry.data.totalAvailable)
        return VStack(spacing: -2) {
            label
                .foregroundStyle(.secondary)
                .lineLimit(1)
            ViewThatFits(in: .horizontal) {
                ForEach([Font.TextStyle.title, .title2, .title3, .headline], id: \.self) { style in
                    Text(value)
                        .font(.system(style, design: .rounded).weight(.black))
                        .lineLimit(1)
                }
            }
        }
    }

    // 직사각형: D-day가 주인공. 날짜와 남은 연차는 옆에 옅게. 좁으면 남은 연차부터 뺀다
    private var accessoryRectangularView: some View {
        Group {
            if entry.data.hasUpcomingLeave {
                ViewThatFits(in: .horizontal) {
                    rectangularDDay(showsLeave: true)
                    rectangularDDay(showsLeave: false)
                    rectangularHero(Text(verbatim: entry.data.ddayLabel))
                }
            } else {
                // 휴가 없을 때: 남은 연차를 크게
                VStack(alignment: .leading, spacing: 0) {
                    Text("남은 연차")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    rectangularHero(Text("\(formatDays(entry.data.totalAvailable))일"))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetText()
    }

    private func rectangularHero(_ text: Text) -> some View {
        text
            .font(.system(.title, design: .rounded).weight(.black))
            .lineLimit(1)
            .fixedSize()
    }

    private func rectangularDDay(showsLeave: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            rectangularHero(Text(verbatim: entry.data.ddayLabel))
            VStack(alignment: .leading, spacing: 0) {
                if let nextDate = entry.data.nextLeaveDate {
                    Text(nextDate, format: .dateTime.month().day())
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                }
                if showsLeave {
                    Text("연차 \(formatDays(entry.data.totalAvailable))일")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
    }

    // 인라인: 가장 중요한 한 줄 (Label만 허용)
    private var accessoryInlineView: some View {
        Label {
            Text(entry.data.hasUpcomingLeave
                 ? "\(entry.data.ddayLabel) · 연차 \(formatDays(entry.data.totalAvailable))일"
                 : "연차 \(formatDays(entry.data.totalAvailable))일 남음")
        } icon: {
            Image(systemName: entry.data.hasUpcomingLeave ? "airplane.departure" : "calendar")
        }
    }
}

// MARK: - 소진 속도 위젯

struct BurnRateWidget: Widget {
    let kind: String = "BurnRateWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LeaveWidgetProvider()) { entry in
            BurnRateWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("연차 소진 속도")
        .description("연차 갱신일까지 소진 속도를 확인하세요")
        .supportedFamilies([.systemSmall])
    }
}

struct BurnRateWidgetView: View {
    var entry: LeaveWidgetEntry

    var burnRateStatus: (color: Color, icon: String, text: String) {
        let rate = entry.data.burnRate
        if rate < 0.7        { return (redColor,    "tortoise.fill",              String(localized: "느림")) }
        else if rate < 0.9   { return (orangeColor, "hare.fill",                  String(localized: "조금 느림")) }
        else if rate <= 1.1  { return (greenColor,  "checkmark.circle.fill",      String(localized: "적정")) }
        else if rate <= 1.3  { return (orangeColor, "exclamationmark.triangle.fill", String(localized: "조금 빠름")) }
        else                 { return (redColor,    "flame.fill",                 String(localized: "빠름")) }
    }

    var body: some View {
        // 상태 한마디가 긴 언어에서는 두 줄로 접는다. 가장 작은 위젯처럼 두 줄이 들어가지 않으면 한 줄로
        ViewThatFits(in: .vertical) {
            content(statusLines: 2)
            content(statusLines: 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetText()
    }

    private func content(statusLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("소진 속도")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            // 상태 한마디가 주인공. 긴 말은 아이콘을 빼고, 그래도 길면 본문 크기로 쓴다
            ViewThatFits(in: .horizontal) {
                statusLabel(font: .title3.weight(.bold), showsIcon: true)
                statusLabel(font: .title3.weight(.bold), showsIcon: false)
                statusLabel(font: .body.weight(.bold), showsIcon: false, lines: statusLines)
            }
            .foregroundStyle(burnRateStatus.color)

            Spacer(minLength: 2)

            // 이름과 숫자가 한 줄에 다 들어가지 않는 언어에서는 숫자를 뺀다(막대가 말한다)
            ViewThatFits(in: .horizontal) {
                ratioRows(showsPercent: true)
                ratioRows(showsPercent: false)
            }
        }
    }

    private func statusLabel(font: Font, showsIcon: Bool, lines: Int = 1) -> some View {
        HStack(spacing: 4) {
            if showsIcon {
                Image(systemName: burnRateStatus.icon)
            }
            Text(burnRateStatus.text)
                .lineLimit(lines)
                .fixedSize(horizontal: false, vertical: lines > 1)
        }
        .font(font)
    }

    private func ratioRows(showsPercent: Bool) -> some View {
        VStack(spacing: 0) {
            ratioRow("기준", ratio: entry.data.elapsedRatio, color: Color.gray.opacity(0.5), showsPercent: showsPercent)
            ratioRow("실제", ratio: entry.data.actualUsedRatio, color: burnRateStatus.color, showsPercent: showsPercent)
        }
    }

    private func ratioRow(_ title: LocalizedStringKey, ratio: Double, color: Color, showsPercent: Bool) -> some View {
        VStack(spacing: 1) {
            HStack {
                Text(title)
                    .lineLimit(1)
                    .fixedSize(horizontal: showsPercent, vertical: false)
                Spacer(minLength: 4)
                if showsPercent {
                    Text("\(Int(ratio * 100))%")
                        .fixedSize()
                }
            }
            .font(.body)
            .foregroundStyle(.secondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.2))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color)
                        .frame(width: geo.size.width * min(max(ratio, 0), 1))
                }
            }
            .frame(height: 5)
        }
    }
}

// MARK: - 헬퍼

private func formatDays(_ days: Double) -> String {
    days == Double(Int(days)) ? "\(Int(days))" : String(format: "%.1f", days)
}

// MARK: - 프리뷰

#Preview(as: .systemSmall) {
    DDayWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .systemMedium) {
    DDayWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .systemSmall) {
    LeaveWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .systemMedium) {
    LeaveWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .systemLarge) {
    LeaveWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .accessoryCircular) {
    LeaveAccessoryWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .accessoryRectangular) {
    LeaveAccessoryWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}

#Preview(as: .systemSmall) {
    BurnRateWidget()
} timeline: {
    LeaveWidgetEntry(date: .now, data: .placeholder)
}
