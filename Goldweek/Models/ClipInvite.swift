//
//  ClipInvite.swift
//  Goldweek · GoldweekClip
//
//  친구에게 연휴 보내기 — 링크 하나로 앱 없이 내 연휴 계획을 달력으로 보고,
//  "나라면 연차가 며칠 들까?" 를 일하는 요일만 골라 바로 셈한다.
//  링크는 Apple 이 앱 클립마다 주는 기본 주소다. 앱이 깔려 있으면 앱이, 없으면 앱 클립이 열린다.
//
//  링크에 담는 것: 시작일 · 날 수 · 그 사이 공휴일 · 보낸 사람의 주말(며칠째인지) · 제목.
//  공휴일 데이터를 앱 클립에 싣지 않으려고 보낸 사람 쪽에서 셈한 날짜를 그대로 실어 보낸다.
//  ⚠️ 이 파일은 앱 클립에도 들어간다 — GoldweekCore · SwiftData 에 기대지 않는다.
//

import Foundation

struct ClipInvite: Equatable, Identifiable {
    /// 연휴 첫날 (그 날의 0시).
    var start: Date
    /// 연휴 날 수 (첫날 · 끝날 포함).
    var days: Int
    /// 공휴일인 날 — 첫날부터 며칠째인지(0부터). 주말과 겹친 공휴일도 넣는다(토요일에 일하는 친구에겐 쉬는 날이다).
    var holidays: Set<Int>
    /// 보낸 사람이 원래 쉬는 주말 — 첫날부터 며칠째인지.
    var weekends: Set<Int>
    /// 연휴 이름 (보낸 사람의 말로).
    var title: String?

    var id: String { url.absoluteString }

    static let maxDays = 60
    private static let base = "https://appclip.apple.com/id?p=com.Ysoup.LeaveWise.Clip"
    private static let group = "group.com.Ysoup.LeaveWise"
    private static let handoffKey = "clipInvite"

    /// 날짜 셈은 언제나 양력으로 (태국 불기 · 일본 연호 폰에서도 같은 날이 되게 — GoldweekCore 의 Calendar.app 과 같은 규칙).
    static var calendar: Calendar {
        let current = Calendar.current
        if current.identifier == .gregorian { return current }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = current.locale
        calendar.timeZone = current.timeZone
        calendar.firstWeekday = current.firstWeekday
        return calendar
    }

    init?(start: Date, days: Int, holidays: Set<Int> = [], weekends: Set<Int> = [], title: String? = nil) {
        guard (1...Self.maxDays).contains(days) else { return nil }
        self.start = Self.calendar.startOfDay(for: start)
        self.days = days
        self.holidays = holidays.filter { (0..<days).contains($0) }
        self.weekends = weekends.filter { (0..<days).contains($0) }
        self.title = title.flatMap(Self.cleanTitle)
    }

    /// 링크에서 꺼낸다. 남의 주소 · 날짜가 아닌 값 · 너무 긴 연휴는 버린다.
    init?(url: URL?) {
        guard let url, url.host == "appclip.apple.com",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let stamp = value("s"), stamp.count == 8, stamp.allSatisfy(\.isASCII), let number = Int(stamp),
              let start = Self.calendar.date(from: DateComponents(year: number / 10000, month: number / 100 % 100, day: number % 100)),
              Self.stamp(start) == stamp, (2000...2100).contains(number / 10000),
              let days = value("d").flatMap({ $0.count <= 2 ? Int($0) : nil }) else { return nil }
        func offsets(_ name: String) -> Set<Int>? {
            guard let text = value(name), !text.isEmpty else { return [] }
            let parts = text.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.count <= Self.maxDays else { return nil }
            let numbers = parts.compactMap { $0.count <= 2 ? Int($0) : nil }
            guard numbers.count == parts.count, numbers.allSatisfy({ (0..<days).contains($0) }) else { return nil }
            return Set(numbers)
        }
        guard let holidays = offsets("h"), let weekends = offsets("w") else { return nil }
        self.init(start: start, days: days, holidays: holidays, weekends: weekends, title: value("t"))
    }

    var url: URL {
        var parts = URLComponents(string: Self.base)!
        var items = parts.queryItems ?? []
        let list: (Set<Int>) -> String = { $0.sorted().map(String.init).joined(separator: ",") }
        items.append(URLQueryItem(name: "s", value: Self.stamp(start)))
        items.append(URLQueryItem(name: "d", value: String(days)))
        if !holidays.isEmpty { items.append(URLQueryItem(name: "h", value: list(holidays))) }
        if !weekends.isEmpty { items.append(URLQueryItem(name: "w", value: list(weekends))) }
        if let title { items.append(URLQueryItem(name: "t", value: title)) }
        parts.queryItems = items
        // URLComponents 는 `+` 를 그대로 두는데, 받는 쪽에 따라 띄어쓰기로 읽힌다 — 제목의 `+` 를 감싼다.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }

    // MARK: 셈

    var end: Date { date(at: days - 1) }

    func date(at offset: Int) -> Date {
        Self.calendar.date(byAdding: .day, value: offset, to: start)!
    }

    /// 보낸 사람이 낸 연차 — 주말 · 공휴일이 아닌 날.
    var leaveDays: Int { days - holidays.union(weekends).count }

    /// 보낸 사람이 일하는 요일(1 일요일 … 7 토요일) — 이 연휴 속 주말로 짐작한다. 주말이 하나도 없으면 월~금.
    var senderWorkdays: Set<Int> {
        let rest = Set(weekends.map { Self.calendar.component(.weekday, from: date(at: $0)) })
        return rest.isEmpty ? [2, 3, 4, 5, 6] : Set(1...7).subtracting(rest)
    }

    /// 같은 연휴를 쉬려면 내야 하는 연차 — 일하는 요일이면서 공휴일이 아닌 날.
    func leaveDays(workdays: Set<Int>) -> Int {
        (0..<days).filter { !holidays.contains($0) && workdays.contains(Self.calendar.component(.weekday, from: date(at: $0))) }.count
    }

    private static func stamp(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func cleanTitle(_ text: String) -> String? {
        let trimmed = String(text.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(40))
    }

    // MARK: 앱 클립 → 앱

    /// 앱 클립이 담아 둔다 — 앱을 받아 처음 열면 친구의 연휴가 그대로 뜬다.
    func keepForApp() {
        UserDefaults(suiteName: Self.group)?.set(url.absoluteString, forKey: Self.handoffKey)
    }

    /// 앱이 한 번 꺼내 간다.
    static func takeFromClip() -> ClipInvite? {
        guard let defaults = UserDefaults(suiteName: group), let text = defaults.string(forKey: handoffKey) else { return nil }
        defaults.removeObject(forKey: handoffKey)
        return ClipInvite(url: URL(string: text))
    }
}
