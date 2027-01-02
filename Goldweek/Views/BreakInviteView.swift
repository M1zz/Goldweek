//
//  BreakInviteView.swift
//  Goldweek · GoldweekClip
//
//  친구가 보낸 연휴 계획 — 달력 · 연차 내는 날 · 쉬는 날, 그리고 "나라면 연차가 며칠 들까?".
//  앱 클립의 첫 화면이고, 앱이 깔려 있으면 앱이 같은 화면을 시트로 띄운다 (→ ClipInvite.swift).
//  글귀는 `BreakInvite.xcstrings` (앱 · 앱 클립 둘 다 담는다). GoldweekCore 에 기대지 않는다 — 앱 클립을 작게.
//

import SwiftUI

struct BreakInviteView: View {
    let invite: ClipInvite
    @State private var workdays: Set<Int>

    init(invite: ClipInvite) {
        self.invite = invite
        _workdays = State(initialValue: invite.senderWorkdays)
    }

    private let calendar = ClipInvite.calendar
    static let gold = Color(red: 0xC9 / 255, green: 0x9A / 255, blue: 0x2E / 255)
    private static let navy = Color(red: 0x1B / 255, green: 0x2A / 255, blue: 0x49 / 255)

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                text("친구의 연휴 계획")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let title = invite.title {
                    Text(verbatim: title).font(.title2.bold())
                }
                Text(verbatim: dateRange).font(invite.title == nil ? .title2.bold() : .headline)
            }
            .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                stat(invite.leaveDays, "연차 내는 날", tint: Self.gold)
                Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityHidden(true)
                stat(invite.days, "쉬는 날", tint: .green)
            }

            calendarGrid
            legend

            friendCheck
        }
    }

    // MARK: 달력

    /// 연휴가 걸친 주들을 통째로 — 앞뒤의 평일도 흐리게 보여 '어디서 끊겼는지' 가 보인다.
    private var weeks: [[Date]] {
        let first = calendar.dateInterval(of: .weekOfYear, for: invite.start)?.start ?? invite.start
        let lastWeek = calendar.dateInterval(of: .weekOfYear, for: invite.end)?.end ?? invite.end
        var weeks: [[Date]] = []
        var day = first
        while day < lastWeek {
            weeks.append((0..<7).map { calendar.date(byAdding: .day, value: $0, to: day)! })
            day = calendar.date(byAdding: .day, value: 7, to: day)!
        }
        return weeks
    }

    private var weekdayOrder: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }

    private var calendarGrid: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(weekdayOrder, id: \.self) { weekday in
                    Text(verbatim: calendar.veryShortStandaloneWeekdaySymbols[weekday - 1])
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(weeks, id: \.first) { week in
                HStack(spacing: 6) {
                    ForEach(week, id: \.self) { cell($0) }
                }
            }
        }
        .padding(12)
        .background(.background.secondary, in: .rect(cornerRadius: 16))
    }

    private enum Kind { case leave, weekend, holiday, outside }

    private func kind(_ date: Date) -> Kind {
        guard let offset = calendar.dateComponents([.day], from: invite.start, to: date).day,
              (0..<invite.days).contains(offset) else { return .outside }
        if invite.weekends.contains(offset) { return .weekend }
        if invite.holidays.contains(offset) { return .holiday }
        return .leave
    }

    private func cell(_ date: Date) -> some View {
        let kind = kind(date)
        let day = calendar.component(.day, from: date)
        let fill: Color = switch kind {
        case .leave: Self.gold
        case .weekend: .blue.opacity(0.75)
        case .holiday: .red.opacity(0.75)
        case .outside: .clear
        }
        return Text(verbatim: "\(day)")
            .font(.body.weight(kind == .outside ? .regular : .bold))
            .monospacedDigit()
            .foregroundStyle(kind == .outside ? AnyShapeStyle(.tertiary) : AnyShapeStyle(kind == .leave ? Self.navy : .white))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(fill, in: .rect(cornerRadius: 8))
            .accessibilityLabel(Text(date.formatted(.dateTime.month().day().weekday(.wide))))
            .accessibilityValue(kindLabel(kind))
    }

    private func kindLabel(_ kind: Kind) -> Text {
        switch kind {
        case .leave: text("연차")
        case .weekend: text("주말")
        case .holiday: text("공휴일")
        case .outside: Text(verbatim: "")
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            dot(Self.gold, "연차")
            dot(.blue.opacity(0.75), "주말")
            dot(.red.opacity(0.75), "공휴일")
        }
        .font(.body)
        .foregroundStyle(.secondary)
    }

    private func dot(_ color: Color, _ key: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 10, height: 10).accessibilityHidden(true)
            text(key)
        }
    }

    // MARK: 나라면?

    private var friendCheck: some View {
        VStack(spacing: 14) {
            text("나라면 연차가 며칠 들까?").font(.headline)
            text("일하는 요일을 골라 주세요").font(.body).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(weekdayOrder, id: \.self) { weekday in
                    let isOn = workdays.contains(weekday)
                    Button {
                        if isOn { workdays.remove(weekday) } else { workdays.insert(weekday) }
                    } label: {
                        Text(verbatim: calendar.shortStandaloneWeekdaySymbols[weekday - 1])
                            .font(.body.weight(.semibold))
                            // 앱의 `weekdayLabel()` 과 같은 규칙 — 앱 클립에는 그 파일이 없어 여기 적는다
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .padding(.horizontal, 1)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .foregroundStyle(isOn ? Self.navy : .secondary)
                            .background(isOn ? Self.gold.opacity(0.85) : Color.secondary.opacity(0.12), in: .rect(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: calendar.standaloneWeekdaySymbols[weekday - 1]))
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            stat(invite.leaveDays(workdays: workdays), "내가 낼 연차", tint: Self.gold)
                .contentTransition(.numericText())
                .animation(.snappy, value: workdays)
            text("공휴일은 보낸 사람 나라 기준이에요.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(.background.secondary, in: .rect(cornerRadius: 16))
    }

    // MARK: 조각

    private func stat(_ value: Int, _ key: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(value)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
            text(key).font(.body).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var dateRange: String {
        let sameYear = calendar.component(.year, from: invite.start) == calendar.component(.year, from: .now)
        let style = sameYear ? Date.FormatStyle.dateTime.month().day().weekday(.abbreviated)
                             : Date.FormatStyle.dateTime.year().month().day().weekday(.abbreviated)
        return "\(invite.start.formatted(style)) – \(invite.end.formatted(style))"
    }

    private func text(_ key: String) -> Text {
        Text(LocalizedStringKey(key), tableName: "BreakInvite")
    }
}
