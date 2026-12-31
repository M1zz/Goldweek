//
//  HolidayService.swift
//  Goldweek
//
//  공휴일 서비스 (다국가 지원)
//

import Foundation
import GoldweekCore
import LeeoHolidays

class HolidayService {

    let calendar = Calendar.app

    /// 해당 연도의 공휴일 데이터가 정확한 테이블 범위 안에 있는지
    func isHolidayDataReliable(for year: Int, country: Country = .korea) -> Bool {
        guard let country = country.shared else { return true }   // 직접 입력 — 기본 공휴일이 없으니 틀릴 것도 없다
        return PublicHolidays.isReliable(year, country: country)
    }

    // MARK: - 공휴일 데이터 (국가별)

    private let holidayDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// (year, country) → 공휴일 기본 세트 캐시.
    /// 추천 탭에서 카드마다 같은 연도·국가로 6+회 호출되어 스크롤 버벅임의 주요 원인이었음.
    private var baseHolidaysCache: [String: [Holiday]] = [:]

    func dateKey(_ date: Date) -> String {
        holidayDateFormatter.string(from: date)
    }

    /// 사용자가 고른 공휴일 지역 (ISO 3166-2, 예: "DE-BY"). 원본은 `UserProfile.holidayRegionRaw` 이고,
    /// 프로필을 모르는 곳(여기저기서 `HolidayService()`를 새로 만든다)에서도 같은 값을 쓰도록 거울처럼 둔다.
    static var selectedRegionCode: String {
        get { UserDefaults.standard.string(forKey: "holidayRegion") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "holidayRegion") }
    }

    /// 사는 곳 지역 (원본은 `UserProfile.homeRegionRaw`) — 일하는 곳과 다르면 그 지역에만 있는 공휴일을 따로 보여 준다
    static var homeRegionCode: String {
        get { UserDefaults.standard.string(forKey: "homeHolidayRegion") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "homeHolidayRegion") }
    }

    /// 함께 볼 공휴일의 나라 (원본은 `UserProfile.homeCountryRaw`) — 비면 일하는 나라 안의 다른 지역(`homeRegionCode`)
    static var homeCountryCode: String {
        get { UserDefaults.standard.string(forKey: "homeHolidayCountry") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "homeHolidayCountry") }
    }

    /// 사는 곳 공휴일에도 쉬는지 — 기본은 아니다(연차는 일하는 곳 기준)
    static var homeHolidaysAreDaysOff: Bool {
        get { UserDefaults.standard.bool(forKey: "homeHolidaysDaysOff") }
        set { UserDefaults.standard.set(newValue, forKey: "homeHolidaysDaysOff") }
    }

    /// 공휴일 앞뒤로 휴가를 낼 수 없는 근무일 수 (0 = 제한 없음) — 공무원 등 직장 규정
    static var leaveBlackoutDays: Int {
        get { UserDefaults.standard.integer(forKey: "holidayBlackoutDays") }
        set { UserDefaults.standard.set(newValue, forKey: "holidayBlackoutDays") }
    }

    /// 함께 볼 공휴일의 나라·지역 — 사는 곳(같은 나라 다른 지역) 또는 회사 본사가 있는 다른 나라.
    /// 일하는 곳과 같거나 고른 게 없으면 nil.
    static func homePlace(for country: Country) -> (country: Country, region: HolidayRegion?)? {
        if let other = Country(rawValue: homeCountryCode), other != country, other != .custom {
            let region = HolidayRegion.find(homeRegionCode).flatMap { $0.country == other ? $0 : nil }
            return (other, region)
        }
        guard let home = HolidayRegion.find(homeRegionCode), home.country == country,
              home.code != activeRegion(for: country)?.code else { return nil }
        return (country, home)
    }

    /// 달력 범례·날짜 상세에 쓸 함께 보는 곳 이름 (예: "카탈루냐", "🇩🇪 독일")
    static func homePlaceName(for country: Country) -> String? {
        guard let place = homePlace(for: country) else { return nil }
        if place.country == country { return place.region?.displayName }
        let name = place.region.map { "\(place.country.displayName) \($0.displayName)" } ?? place.country.displayName
        return "\(place.country.flag) \(name)"
    }

    /// 함께 보는 곳에만 있는 공휴일 — 일하는 곳 공휴일과 날짜가 겹치지 않는 것
    func homeOnlyHolidays(for year: Int, country: Country) -> [Holiday] {
        guard let place = Self.homePlace(for: country) else { return [] }
        let work = Set(getHolidays(for: year, country: country).map { dateKey($0.date) })
        // 다른 나라에 지역을 안 골랐으면 전국 공휴일 — 일하는 곳 지역은 그 나라 것이 아니라 끼어들지 않는다
        return getHolidays(for: year, country: place.country, region: place.region)
            .filter { !work.contains(dateKey($0.date)) }
    }

    /// 그 나라에 적용할 지역 — 고른 지역이 다른 나라 것이면 없다
    static func activeRegion(for country: Country) -> HolidayRegion? {
        guard let region = HolidayRegion.find(selectedRegionCode), region.country == country else { return nil }
        return region
    }

    /// 해당 연도의 공휴일 목록 반환 (국가별, 커스텀 포함)
    /// `region` 을 주면 고른 지역 대신 그 지역으로 계산한다 (사는 곳 공휴일용)
    func getHolidays(for year: Int, country: Country = .korea,
                     customHolidays: [CustomHoliday] = [],
                     hiddenDates: Set<String> = [],
                     region regionOverride: HolidayRegion? = nil) -> [Holiday] {
        let region = regionOverride?.code ?? Self.activeRegion(for: country)?.code
        // 이름이 앱 언어를 따르므로 언어도 키에 넣는다 — 실행 중 언어를 바꿔도 예전 이름이 남지 않게
        let baseKey = "\(year)-\(country.rawValue)-\(region ?? "")-\(AppLanguage.current.rawValue)"
        var result: [Holiday]
        if let cached = baseHolidaysCache[baseKey] {
            result = cached
        } else {
            result = Self.publicHolidays(for: year, country: country, region: region, calendar: calendar)
            baseHolidaysCache[baseKey] = result
        }

        // 앱 업데이트 없이 내려온 고침(임시공휴일 등) — 받으면 바로 쓰도록 캐시 밖에서 덮어쓴다 (HolidayOverrides.swift)
        result = Self.applying(HolidayOverrideStore.overrides, to: result, year: year, country: country,
                               region: region, language: AppLanguage.current, calendar: calendar)

        // 내가 켠 문화별 명절 — 나라 공휴일과 겹치는 날은 나라 이름을 그대로 둔다. 숨긴 날은 아래에서 빠진다
        let festivals = CulturalFestival.enabled
        if !festivals.isEmpty {
            let taken = Set(result.map { dateKey($0.date) })
            result += culturalFestivalHolidays(for: year, festivals).filter { !taken.contains(dateKey($0.date)) }
            result.sort { $0.date < $1.date }
        }

        // hiddenDates·customHolidays는 매번 동적이므로 캐시 후 적용
        if !hiddenDates.isEmpty {
            result = result.filter { !hiddenDates.contains(dateKey($0.date)) }
        }
        if !customHolidays.isEmpty {
            result.append(contentsOf: customHolidays.compactMap { custom in
                custom.occurrence(in: year, calendar: calendar).map {
                    Holiday(date: $0, name: custom.name, isCustom: true)
                }
            })
            result.sort { $0.date < $1.date }
        }
        return result
    }

    /// 오늘부터의 공휴일 — 올해 것이 끝나면 내년 것이 이어진다 (12월 26일에도 신정이 보이게)
    func upcomingHolidays(from date: Date = Date(), country: Country,
                          customHolidays: [CustomHoliday] = [], hiddenDates: Set<String> = []) -> [Holiday] {
        let today = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: today)
        return [year, year + 1]
            .flatMap { getHolidays(for: $0, country: country, customHolidays: customHolidays, hiddenDates: hiddenDates) }
            .filter { calendar.startOfDay(for: $0.date) >= today }
            .sorted { $0.date < $1.date }
    }

    /// 나라마다의 표와 셈은 여러 앱이 함께 쓰는 `LeeoHolidays` 에 있다. 날짜를 고치려면 그쪽을 고친다.
    private static func publicHolidays(for year: Int, country: Country, region: String?, calendar: Calendar) -> [Holiday] {
        guard let country = country.shared else { return [] }   // 직접 입력 — 전부 사용자가 넣는다
        return PublicHolidays.all(in: year, country: country, region: region,
                                  language: AppLanguage.current.shared, calendar: calendar).map {
            var holiday = Holiday(date: $0.date, name: $0.name, isSubstitute: $0.isSubstitute)
            holiday.isCollective = $0.isCollective
            return holiday
        }
    }

    /// 켠 문화별 명절의 그해 날짜. 이름은 앱 언어를 따른다.
    private func culturalFestivalHolidays(for year: Int, _ festivals: Set<CulturalFestival>) -> [Holiday] {
        PublicHolidays.festivals(Set(festivals.compactMap { HolidayFestival(rawValue: $0.rawValue) }), in: year,
                                 language: AppLanguage.current.shared, calendar: calendar).map {
            var holiday = Holiday(date: $0.date, name: $0.name)
            holiday.isCultural = true
            return holiday
        }
    }

    /// 정부 발표로 주말에 일하는 날 (중국 · 러시아)
    private static func officialMakeupWorkdays(_ year: Int, _ country: Country) -> [(month: Int, day: Int)] {
        country.shared.map { PublicHolidays.makeupWorkdays(in: year, country: $0) } ?? []
    }

    /// 주말이지만 출근하는 날인지 (중국 调休 补班 · 러시아 рабочая суббота · 파트타임 쉬는 날을 옮겨 일하는 날)
    static func isMakeupWorkday(_ date: Date, country: Country, calendar: Calendar = .app, includeShift: Bool = true) -> Bool {
        let k = partTimeKey(date)
        if partTimeSwapWorkKeys.contains(k) || (includeShift && shiftWorkKeys.contains(k)) { return true }
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = c.year else { return false }
        return officialMakeupWorkdays(year, country).contains { $0.month == c.month && $0.day == c.day }
    }

    /// 내가 고른 주말 — "" 이면 나라 기본, "none" 이면 주말 없이 매일 근무, 아니면 "7,1" 같은 요일 목록.
    /// 원본은 UserDefaults — 프로필을 모르는 곳에서도 같은 값을 쓴다. (키 이름은 직접 입력 국가 전용이던 때 그대로)
    static var weekendOverrideRaw: String {
        get { UserDefaults.standard.string(forKey: "customWeekendDays") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "customWeekendDays") }
    }

    /// 내가 고른 주 시작 요일 — 0 이면 나라 기본, 아니면 Calendar weekday(1=일, 2=월, 7=토)
    static var firstWeekdayOverride: Int {
        UserDefaults.standard.integer(forKey: "firstWeekday")
    }

    /// 달력 첫 칸의 요일. 내가 고른 값이 있으면 그것, 없으면 나라 기본.
    static func firstWeekday(for country: Country, override: Int = firstWeekdayOverride) -> Int {
        (1...7).contains(override) ? override : country.standardFirstWeekday
    }

    /// 저장값 → 주말 요일. 나라 기본을 따르면 nil.
    static func parseWeekend(_ raw: String) -> Set<Int>? {
        if raw == "none" { return [] }
        let days = Set(raw.split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) })
        return days.isEmpty ? nil : days
    }

    /// 그 나라에서 쉬는 주말 요일 (Calendar weekday: 1=일 … 7=토). 내가 고른 값이 있으면 그것.
    /// 파트타임으로 매주 쉬는 요일도 여기 더한다 — 연차 차감·추천·달력이 주말과 똑같이 다룬다.
    static func weekendDays(for country: Country) -> Set<Int> {
        (parseWeekend(weekendOverrideRaw) ?? country.standardWeekendDays).union(partTimeDaysOff)
    }

    // MARK: - 파트타임 쉬는 요일 (네덜란드 사용자 피드백: 금요일마다 쉬고, 가끔 다른 날로 바꾼다)

    /// 매주 일하지 않는 요일 ("6" = 금요일, "4,6" 처럼 여럿). 주말과 따로 둔다 — 주말 설정은 나라 기본을 따를 수 있다.
    static var partTimeDaysOffRaw: String {
        get { UserDefaults.standard.string(forKey: "partTimeDaysOff") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "partTimeDaysOff") }
    }

    static var partTimeDaysOff: Set<Int> {
        // 근무 형태가 파트타임일 때만 — 다른 형태로 바꿔도 고른 요일은 남겨 둔다
        guard workPattern == .partTime else { return [] }
        return Set(partTimeDaysOffRaw.split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) })
    }

    /// 이번 주만 쉬는 날을 옮긴 기록 — "원래 쉬는 날>대신 쉬는 날" (yyyy-MM-dd) 쌍을 쉼표로
    static var partTimeSwapsRaw: String {
        get { UserDefaults.standard.string(forKey: "partTimeSwaps") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "partTimeSwaps") }
    }

    /// (원래 쉬는 날 → 대신 쉬는 날)
    static var partTimeSwaps: [(from: String, to: String)] {
        guard workPattern == .partTime else { return [] }
        return partTimeSwapsRaw.split(separator: ",").compactMap { pair in
            let parts = pair.split(separator: ">").map(String.init)
            return parts.count == 2 ? (parts[0], parts[1]) : nil
        }
    }

    /// 옮겨서 일하게 된 날 (원래는 쉬는 요일)
    static var partTimeSwapWorkKeys: Set<String> { Set(partTimeSwaps.map(\.from)) }
    /// 옮겨서 쉬게 된 날
    static var partTimeSwapOffKeys: Set<String> { Set(partTimeSwaps.map(\.to)) }

    static func addPartTimeSwap(from: Date, to: Date) {
        let f = partTimeKey(from), t = partTimeKey(to)
        // 같은 날을 두 번 옮기면 앞의 것을 지운다
        let kept = partTimeSwaps.filter { $0.from != f && $0.to != t }
        partTimeSwapsRaw = (kept + [(f, t)]).map { "\($0.from)>\($0.to)" }.joined(separator: ",")
    }

    /// 그 날이 낀 옮김을 되돌린다 (원래 쉬는 날이든 대신 쉬는 날이든)
    static func removePartTimeSwap(involving date: Date) {
        let k = partTimeKey(date)
        partTimeSwapsRaw = partTimeSwaps.filter { $0.from != k && $0.to != k }
            .map { "\($0.from)>\($0.to)" }.joined(separator: ",")
    }

    private static let partTimeKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func partTimeKey(_ date: Date) -> String { partTimeKeyFormatter.string(from: date) }

    /// 요일만 보고 주말인지 — 보충 근무일은 따지지 않는다 (달력 색칠용)
    static func isWeekendDay(_ date: Date, country: Country, calendar: Calendar = .app) -> Bool {
        weekendDays(for: country).contains(calendar.component(.weekday, from: date))
    }

    /// 쉬는 주말인지 — 그 나라 주말 중 보충 근무일이 아닌 날. 파트타임 쉬는 날을 옮겨 쉬는 날도 여기 든다.
    /// 교대 근무 표시(휴무·근무)가 가장 먼저다 — includeShift 를 끄면 원래 상태
    static func isRestWeekend(_ date: Date, country: Country, calendar: Calendar = .app, includeShift: Bool = true) -> Bool {
        let k = partTimeKey(date)
        if includeShift {
            if shiftOffKeys.contains(k) { return true }
            if shiftWorkKeys.contains(k) { return false }
        }
        if partTimeSwapOffKeys.contains(k) { return true }
        return isWeekendDay(date, country: country, calendar: calendar)
            && !isMakeupWorkday(date, country: country, calendar: calendar, includeShift: includeShift)
    }

    /// 한 해의 보충 근무일 (startOfDay) — 연휴 플래너용. 파트타임 쉬는 날을 옮겨 일하는 날도 포함.
    static func makeupWorkdays(for year: Int, country: Country, calendar: Calendar = .app) -> Set<Date> {
        let swapped = (partTimeSwaps.map(\.from) + Array(shiftWorkKeys)).compactMap { partTimeKeyFormatter.date(from: $0) }
            .filter { calendar.component(.year, from: $0) == year }
            .map { calendar.startOfDay(for: $0) }
        return Set(officialMakeupWorkdays(year, country).compactMap { calendar.date(from: DateComponents(year: year, month: $0.month, day: $0.day)) }).union(swapped)
    }

    // MARK: - 유틸리티

    /// 특정 날짜가 공휴일인지 확인
    func isHoliday(_ date: Date, in year: Int, country: Country = .korea) -> Bool {
        let holidays = getHolidays(for: year, country: country)
        return holidays.contains { calendar.isDate($0.date, inSameDayAs: date) }
    }
}

// MARK: - 근무 형태 · 교대 근무


extension HolidayService {
    static let workPatternKey = "workPattern"

    /// 고른 근무 형태. 고른 적 없으면 예전 설정으로 짐작한다 (파트타임 요일을 정해 뒀으면 파트타임).
    static var workPattern: WorkPattern {
        get {
            if let raw = UserDefaults.standard.string(forKey: workPatternKey), let p = WorkPattern(rawValue: raw) { return p }
            return partTimeDaysOffRaw.isEmpty ? .fixed : .partTime
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: workPatternKey) }
    }

    /// 교대 근무로 쉬는 날 / 원래 쉬는 날인데 근무하는 날 ("yyyy-MM-dd" 쉼표로)
    static var shiftDaysOffRaw: String {
        get { UserDefaults.standard.string(forKey: "shiftDaysOff") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "shiftDaysOff") }
    }

    static var shiftWorkDaysRaw: String {
        get { UserDefaults.standard.string(forKey: "shiftWorkDays") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "shiftWorkDays") }
    }

    /// 교대 근무일 때만 적용된다
    static var shiftOffKeys: Set<String> { workPattern == .shift ? ShiftKeyCache.keys(shiftDaysOffRaw) : [] }
    static var shiftWorkKeys: Set<String> { workPattern == .shift ? ShiftKeyCache.keys(shiftWorkDaysRaw) : [] }

    /// 그 날의 교대 표시 — true 휴무 · false 근무 · nil 원래대로
    static func shiftMark(on date: Date) -> Bool? {
        let k = partTimeKey(date)
        if ShiftKeyCache.keys(shiftDaysOffRaw).contains(k) { return true }
        if ShiftKeyCache.keys(shiftWorkDaysRaw).contains(k) { return false }
        return nil
    }

    /// 날짜를 휴무(true) / 근무(false) / 원래대로(nil)로. 원래 상태와 같으면 표시를 남기지 않는다.
    static func setShiftMark(_ off: Bool?, on date: Date, defaultIsOff: Bool) {
        let k = partTimeKey(date)
        var offs = ShiftKeyCache.keys(shiftDaysOffRaw)
        var works = ShiftKeyCache.keys(shiftWorkDaysRaw)
        offs.remove(k); works.remove(k)
        if let off, off != defaultIsOff {
            if off { offs.insert(k) } else { works.insert(k) }
        }
        shiftDaysOffRaw = offs.sorted().joined(separator: ",")
        shiftWorkDaysRaw = works.sorted().joined(separator: ",")
    }
}

/// 교대 기록 문자열 → 집합. 쉬는 날 판정이 날마다 불리므로 같은 문자열이면 다시 나누지 않는다.
private enum ShiftKeyCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: Set<String>] = [:]

    static func keys(_ raw: String) -> Set<String> {
        guard !raw.isEmpty else { return [] }
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[raw] { return hit }
        let set = Set(raw.split(separator: ",").map(String.init))
        if cache.count > 8 { cache = [:] }
        cache[raw] = set
        return set
    }
}

// MARK: - 공휴일 라이브러리와 잇기

extension Country {
    /// 라이브러리의 같은 나라. 직접 입력(`custom`)은 없다.
    var shared: HolidayCountry? { HolidayCountry(rawValue: rawValue) }
}

extension AppLanguage {
    var shared: HolidayLanguage { HolidayLanguage(rawValue: rawValue) ?? .english }
}
