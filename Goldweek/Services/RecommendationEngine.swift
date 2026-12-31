//
//  RecommendationEngine.swift
//  Goldweek
//
//  휴가 추천 엔진 (다국가 지원)
//

import Foundation
import GoldweekCore

class RecommendationEngine {

    private let calendar = Calendar.app

    // 캐싱
    private var cachedRecommendations: [LeaveRecommendation] = []
    private var cacheKey: String = ""
    private var cacheTimestamp: Date?
    private let cacheValidDuration: TimeInterval = 3600 // 1시간
    /// 지금 계산 중인 나라 — 주말 판정(중국 보충 근무일)에 쓴다
    private var country: Country = .korea

    // MARK: - 공휴일에 붙는 추천

    /// 연차가 들고, 기간 안에 공휴일이 하나라도 있는 추천만 남긴다.
    static func holidayPlans(_ recommendations: [LeaveRecommendation], holidays: [Holiday], calendar: Calendar = .app) -> [LeaveRecommendation] {
        let holidaySet = Set(holidays.map { calendar.startOfDay(for: $0.date) })
        return recommendations.filter { rec in
            guard rec.requiredLeaveDays > 0 else { return false }
            var d = calendar.startOfDay(for: rec.startDate)
            let end = calendar.startOfDay(for: rec.endDate)
            while d <= end {
                if holidaySet.contains(d) { return true }
                guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
                d = next
            }
            return false
        }
    }

    /// 지금부터 잡을 수 있는 가장 가까운 연휴 — 올해 남은 게 없으면 내년에서 찾는다.
    func nextHolidayPlan(for profile: UserProfile, remainingLeave: Double, from today: Date = Date()) -> LeaveRecommendation? {
        guard remainingLeave > 0 else { return nil }
        let start = calendar.startOfDay(for: today)
        let year = calendar.component(.year, from: start)
        for target in [year, year + 1] {
            let recs = generateRecommendations(for: profile, remainingLeave: remainingLeave, year: target,
                                               country: profile.country, now: start)
            let holidays = DayOffCalendar.shared.holidays(for: target, country: profile.country)
            let plan = Self.holidayPlans(recs, holidays: holidays, calendar: calendar)
                .filter { $0.startDate >= start }
                .min { $0.startDate < $1.startDate }
            if let plan { return plan }
        }
        return nil
    }

    /// 캘린더에 띄울 추천 — 보고 있는 해의 것. 12월에 올해 것이 다 지났으면 내년 것을 보인다.
    /// - Parameter leave: 그 해에 쓸 수 있는 연차 (내년 추천은 내년 연차로 센다)
    func calendarPlans(for profile: UserProfile, year: Int, from now: Date = Date(),
                       existingLeaveDates: [Date] = [], leave: (Int) -> Double) -> [LeaveRecommendation] {
        let today = calendar.startOfDay(for: now)
        func plans(in target: Int) -> [LeaveRecommendation] {
            let recs = generateRecommendations(for: profile, remainingLeave: leave(target), year: target,
                                               country: profile.country, existingLeaveDates: existingLeaveDates, now: now)
            return Self.holidayPlans(recs, holidays: DayOffCalendar.shared.holidays(for: target, country: profile.country),
                                     calendar: calendar)
        }
        let current = plans(in: year)
        let isYearEnd = calendar.component(.year, from: today) == year && calendar.component(.month, from: today) == 12
        guard isYearEnd, !current.contains(where: { $0.startDate >= today }) else { return current }
        return plans(in: year + 1)
    }

    // MARK: - 추천 생성

    func generateRecommendations(
        for profile: UserProfile,
        remainingLeave: Double,
        year: Int,
        country: Country? = nil,
        includePast: Bool = false,  // true면 현재 날짜 이전 황금연휴도 함께 노출 (한 해 전체 보기)
        existingLeaveDates: [Date] = [],  // 번아웃 텀 고려용 — 이미 잡힌 휴가/휴식일
        now: Date = Date()  // 이 뒤의 것만 남긴다 — 날짜를 넣어 시험하려고 받는다
    ) -> [LeaveRecommendation] {
        let targetCountry = country ?? profile.country
        self.country = targetCountry
        // 성능 측정 — Instruments 의 Points of Interest 에 "Recommendations" 구간으로 보인다
        let signpost = AppSignpost.signposter.beginInterval("Recommendations", id: AppSignpost.signposter.makeSignpostID())
        defer { AppSignpost.signposter.endInterval("Recommendations", signpost) }
        logDebug("추천 생성 시작 - 연도: \(year), 잔여연차: \(remainingLeave), 국가: \(targetCountry.rawValue), includePast: \(includePast)", category: .recommendation)

        // 캐시 키 생성 — includePast·기존휴가도 키에 포함 (변경 시 캐시 무효화)
        let leaveKey = "\(existingLeaveDates.count):\(existingLeaveDates.map { Int($0.timeIntervalSince1970 / 86400) }.max() ?? 0)"
        let newCacheKey = "\(year)-\(remainingLeave)-\(profile.preferredDurationRaw)-\(profile.preferredSeasonsRaw)-\(profile.preferLongWeekend)-\(profile.preferConsecutive)-\(profile.avoidPeakSeason)-\(targetCountry.rawValue)-past:\(includePast)-day:\(calendar.startOfDay(for: now).timeIntervalSince1970)-leave:\(leaveKey)-dayoff:\(DayOffCalendar.shared.fingerprint.hashValue)"

        // 캐시 유효성 확인
        if let timestamp = cacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheValidDuration,
           cacheKey == newCacheKey,
           !cachedRecommendations.isEmpty {
            logDebug("캐시 히트 - \(cachedRecommendations.count)개 추천 반환", category: .recommendation)
            return cachedRecommendations
        }

        logDebug("캐시 미스 - 새로운 추천 생성", category: .recommendation)

        var recommendations: [LeaveRecommendation] = []
        // 국가 공휴일 + 내 공휴일 + 내 방학(숨긴 공휴일 제외) — 연차 차감과 같은 쉬는 날 기준
        let dayOff = DayOffCalendar.shared
        let holidays = dayOff.holidays(for: year, country: targetCountry)
        logDebug("\(year)년 공휴일 \(holidays.count)개 로드", category: .recommendation)

        // 1. 연차 없이 쉴 수 있는 황금연휴 자동 감지
        let goldenWeeksNoLeave = findGoldenWeeksWithoutLeave(holidays: holidays, year: year)
        recommendations.append(contentsOf: goldenWeeksNoLeave)

        // 2. 황금연휴 기회 탐색 (연차 활용)
        let goldenWeeks = findGoldenWeekOpportunities(holidays: holidays, year: year, country: targetCountry)
        recommendations.append(contentsOf: goldenWeeks)

        // 3. 징검다리 휴일 찾기
        let bridgeDays = findBridgeDayOpportunities(holidays: holidays, year: year)
        recommendations.append(contentsOf: bridgeDays)

        // 4. 연속 휴가 기회
        let consecutiveDays = findConsecutiveOpportunities(holidays: holidays, year: year)
        recommendations.append(contentsOf: consecutiveDays)

        // 4-1. 선호 기간 기반 — 공휴일에 연차를 며칠 붙여 선호 길이만큼 만드는 추천
        let preferredLength = findPreferredLengthOpportunities(holidays: holidays, year: year, profile: profile)
        recommendations.append(contentsOf: preferredLength)

        // 4-3. 가족 기념일 — 평일이면 가까운 주말까지 이어 그날을 가족과 보낼 연휴를 만든다
        let anniversaryLeaves = findAnniversaryOpportunities(holidays: holidays, year: year)
        recommendations.append(contentsOf: anniversaryLeaves)

        // 4-2. 실제 달력으로 검증 — 규칙들이 "다리 놓는 날은 평일"이라고 가정해서,
        //      중국 춘절처럼 공휴일이 이어지는 기간엔 주말·공휴일에 연차를 추천하는 일이 있었다.
        //      연차 낼 날(주말·공휴일 제외)을 다시 세어 적힌 일수와 다르면 버린다.
        let rangeHolidays = holidays + dayOff.holidays(for: year + 1, country: targetCountry)
        recommendations = recommendations.filter { rec in
            let leaveDays = rec.leaveSegments(holidays: rangeHolidays, country: targetCountry, calendar: calendar).reduce(0) {
                $0 + (calendar.dateComponents([.day], from: $1.start, to: $1.end).day ?? 0) + 1
            }
            if Double(leaveDays) != rec.requiredLeaveDays {
                logDebug("추천 제외(연차 일수 불일치): \(rec.title) 적힘 \(rec.requiredLeaveDays) / 실제 \(leaveDays)", category: .recommendation)
                return false
            }
            return true
        }

        // 5. 선호도 기반 필터링 및 점수 계산
        var scoredRecommendations = recommendations.map { recommendation in
            var scored = recommendation
            scored.matchScore = calculateMatchScore(
                recommendation: recommendation,
                profile: profile
            )
            // 자녀 방학과 겹치면 가족이 함께 쉴 수 있는 기회 — 크게 앞세운다
            if dayOff.overlapsChildBreak(start: recommendation.startDate, end: recommendation.endDate) {
                scored.matchScore += 1.0
                if !scored.tags.contains(Strings.childBreakTag) {
                    scored.tags.insert(Strings.childBreakTag, at: 0)
                }
            }
            // 가족 기념일이 든 연휴 — 그날을 가족과 보낼 수 있다. 자녀 방학보다는 덜 앞세운다(하루짜리라서)
            let anniversaries = dayOff.anniversaryNames(from: recommendation.startDate, to: recommendation.endDate)
            if let first = anniversaries.first {
                scored.matchScore += 0.6
                if !scored.tags.contains(first) {
                    scored.tags.insert(first, at: 0)
                }
            }
            return scored
        }

        // 6. 남은 연차 기준 필터링
        scoredRecommendations = scoredRecommendations.filter { $0.requiredLeaveDays <= remainingLeave }

        // 6-1. 이미 등록된 휴가와 겹치는 추천 제거 (중복 제안 방지)
        if !existingLeaveDates.isEmpty {
            let existingDays = Set(existingLeaveDates.map { calendar.startOfDay(for: $0) })
            scoredRecommendations = scoredRecommendations.filter { rec in
                !rangeContainsAnyDay(start: rec.startDate, end: rec.endDate, days: existingDays)
            }
        }

        // 6-2. 휴가 제한(공휴일 앞뒤·휴가 불가 기간) — 연차를 내야 하는 날 중 하나라도 제한일이면 뺀다
        if dayOff.hasLeaveRestrictions {
            scoredRecommendations = scoredRecommendations.filter { rec in
                !rec.leaveSegments(holidays: rangeHolidays, country: targetCountry, calendar: calendar).contains { seg in
                    var d = seg.start
                    while d <= seg.end {
                        if dayOff.isLeaveBlocked(d) { return true }
                        guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
                        d = next
                    }
                    return false
                }
            }
        }

        // 7. 현재 날짜 이후만 (includePast가 false일 때) — true면 한 해 전체 노출
        if !includePast {
            scoredRecommendations = scoredRecommendations.filter { $0.startDate > now }
        }

        // 8. 성수기 회피 필터링 (선호도 설정 반영)
        if profile.avoidPeakSeason {
            scoredRecommendations = scoredRecommendations.filter { recommendation in
                let month = calendar.component(.month, from: recommendation.startDate)
                let peakMonths = [7, 8]
                return !peakMonths.contains(month)
            }
        }

        // 9. 의미없는 추천 제거 (정교한 필터링)
        scoredRecommendations = scoredRecommendations.filter { recommendation in
            if recommendation.requiredLeaveDays == 0 && recommendation.totalDaysOff >= 3 {
                let recommendationYear = calendar.component(.year, from: recommendation.startDate)
                return recommendationYear == year
            }

            guard recommendation.efficiency >= 1.5 else { return false }
            guard recommendation.totalDaysOff >= 3 else { return false }

            // 5일 이상 연차를 쓰는 경우는 효율 기준을 더 엄격하게 (긴 연차는 진짜 가치 있을 때만)
            if recommendation.requiredLeaveDays >= 5 && recommendation.efficiency < 1.6 {
                return false
            }

            let recommendationYear = calendar.component(.year, from: recommendation.startDate)
            if recommendationYear != year {
                return false
            }

            return true
        }

        // 10. 중복 제거
        scoredRecommendations = removeDuplicateRecommendations(scoredRecommendations)

        // 10-1. 번아웃 텀 반영 — 직전 휴식 이후 공백이 길수록 가산, 너무 붙으면 감산
        scoredRecommendations = applyBurnoutSpacing(scoredRecommendations, existingLeaveDates: existingLeaveDates)

        // 11. 효율성 + 매칭점수로 정렬 (각 월 내부 우선순위)
        scoredRecommendations.sort { ($0.efficiency + $0.matchScore) > ($1.efficiency + $1.matchScore) }

        // 12. 월별 라운드 로빈으로 시기 다양성 확보
        // 가까운 미래의 월부터 1개씩 돌아가며 배치 → 5월·6월·9월·10월 등 골고루 보임
        scoredRecommendations = diversifyByMonth(scoredRecommendations)

        // 캐시 저장
        cachedRecommendations = scoredRecommendations
        cacheKey = newCacheKey
        cacheTimestamp = Date()

        logInfo("추천 생성 완료 - \(scoredRecommendations.count)개 추천", category: .recommendation)
        return scoredRecommendations
    }

    /// 월별 라운드 로빈으로 추천 재배치 (시기 다양성)
    /// - 입력: 효율성 순으로 정렬된 추천 리스트
    /// - 출력: 가까운 미래의 월부터 1개씩 돌아가며 배치된 리스트
    /// - 각 월 내부에서는 효율성 높은 순서가 유지됨
    private func diversifyByMonth(_ sorted: [LeaveRecommendation]) -> [LeaveRecommendation] {
        guard sorted.count > 3 else { return sorted }

        let byMonth = Dictionary(grouping: sorted) { rec in
            calendar.component(.month, from: rec.startDate)
        }

        // 가까운 미래의 월 우선 (오늘 월부터 1년 후까지의 거리 순)
        let currentMonth = calendar.component(.month, from: Date())
        let monthsAvailable = byMonth.keys.sorted { a, b in
            let aDist = (a - currentMonth + 12) % 12
            let bDist = (b - currentMonth + 12) % 12
            return aDist < bDist
        }

        var result: [LeaveRecommendation] = []
        var indices: [Int: Int] = [:]
        let totalCount = sorted.count

        // 라운드 로빈: 각 월에서 1개씩 돌아가면서 추가
        while result.count < totalCount {
            var addedThisRound = false
            for month in monthsAvailable {
                let i = indices[month, default: 0]
                if let monthRecs = byMonth[month], i < monthRecs.count {
                    result.append(monthRecs[i])
                    indices[month] = i + 1
                    addedThisRound = true
                }
            }
            if !addedThisRound { break }
        }
        return result
    }

    // MARK: - 중복 제거

    private func removeDuplicateRecommendations(_ recommendations: [LeaveRecommendation]) -> [LeaveRecommendation] {
        var result: [LeaveRecommendation] = []

        let sorted = recommendations.sorted {
            ($0.efficiency + $0.matchScore) > ($1.efficiency + $1.matchScore)
        }

        for recommendation in sorted {
            // 같은 카테고리(둘 다 무료 또는 둘 다 연차필요) 안에서만 날짜 중복 체크.
            // 추석 5일 무료 추천과 추석 9일 연차활용 추천은 서로 다른 가치 제안이므로 둘 다 노출.
            let isFree = recommendation.requiredLeaveDays == 0
            let hasSignificantOverlap = result.contains { existing in
                let existingIsFree = existing.requiredLeaveDays == 0
                guard isFree == existingIsFree else { return false }
                return datesOverlapSignificantly(
                    start1: existing.startDate, end1: existing.endDate,
                    start2: recommendation.startDate, end2: recommendation.endDate,
                    threshold: 0.5
                )
            }

            if hasSignificantOverlap {
                continue
            }

            let month = calendar.component(.month, from: recommendation.startDate)
            let sameMonthCount = result.filter {
                calendar.component(.month, from: $0.startDate) == month
            }.count

            // 한 달에 최대 5개까지 허용 (3 → 5로 완화: 10월처럼 공휴일 많은 달에 선택지 다양화)
            if sameMonthCount >= 5 {
                continue
            }

            result.append(recommendation)
        }

        return result
    }

    private func datesOverlapSignificantly(start1: Date, end1: Date, start2: Date, end2: Date, threshold: Double) -> Bool {
        let overlapStart = max(start1, start2)
        let overlapEnd = min(end1, end2)

        if overlapStart > overlapEnd {
            return false
        }

        let overlapDays = calendar.dateComponents([.day], from: overlapStart, to: overlapEnd).day ?? 0
        let period1Days = calendar.dateComponents([.day], from: start1, to: end1).day ?? 0
        let period2Days = calendar.dateComponents([.day], from: start2, to: end2).day ?? 0

        let minPeriod = min(period1Days, period2Days)

        return minPeriod > 0 && Double(overlapDays) / Double(minPeriod) >= threshold
    }

    /// 캐시 무효화
    func invalidateCache() {
        logDebug("추천 캐시 무효화", category: .recommendation)
        cachedRecommendations = []
        cacheKey = ""
        cacheTimestamp = nil
    }

    // MARK: - 연차 없이 쉴 수 있는 황금연휴 자동 감지

    private func findGoldenWeeksWithoutLeave(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        var recommendations: [LeaveRecommendation] = []

        var components = DateComponents()
        components.year = year
        components.month = 1
        components.day = 1

        guard let yearStart = calendar.date(from: components) else { return [] }

        components.month = 12
        components.day = 31
        guard let yearEnd = calendar.date(from: components) else { return [] }

        var currentDate = yearStart
        var consecutiveStart: Date?
        var consecutiveDays: [Date] = []
        var includedHolidays: [String] = []

        while currentDate <= yearEnd {
            let isOff = isNonWorkingDay(currentDate, holidays: holidays)

            if isOff {
                if consecutiveStart == nil {
                    consecutiveStart = currentDate
                }
                consecutiveDays.append(currentDate)

                if let holiday = holidays.first(where: { calendar.isDate($0.date, inSameDayAs: currentDate) }) {
                    if !includedHolidays.contains(holiday.name) && !holiday.name.contains(Strings.substituteHoliday) {
                        includedHolidays.append(holiday.name)
                    }
                }
            } else {
                if consecutiveDays.count >= 3, let start = consecutiveStart {
                    let end = consecutiveDays.last!
                    let recommendation = createGoldenWeekRecommendation(
                        start: start,
                        end: end,
                        totalDays: consecutiveDays.count,
                        holidayNames: includedHolidays,
                        year: year
                    )
                    recommendations.append(recommendation)
                }

                consecutiveStart = nil
                consecutiveDays = []
                includedHolidays = []
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        if consecutiveDays.count >= 3, let start = consecutiveStart {
            let end = consecutiveDays.last!
            let recommendation = createGoldenWeekRecommendation(
                start: start,
                end: end,
                totalDays: consecutiveDays.count,
                holidayNames: includedHolidays,
                year: year
            )
            recommendations.append(recommendation)
        }

        return recommendations
    }

    private func isNonWorkingDay(_ date: Date, holidays: [Holiday]) -> Bool {
        let isWeekend = HolidayService.isRestWeekend(date, country: country, calendar: calendar)
        let isHoliday = holidays.contains { calendar.isDate($0.date, inSameDayAs: date) }
        return isWeekend || isHoliday
    }

    private func createGoldenWeekRecommendation(
        start: Date,
        end: Date,
        totalDays: Int,
        holidayNames: [String],
        year: Int
    ) -> LeaveRecommendation {
        let title = generateGoldenWeekTitle(holidayNames: holidayNames, totalDays: totalDays)

        let description = generateGoldenWeekDescription(
            start: start,
            end: end,
            totalDays: totalDays,
            holidayNames: holidayNames
        )

        var tags = [Strings.goldenWeek, Strings.noLeaveRequired]
        tags.append(contentsOf: holidayNames.prefix(2))
        tags.append(Strings.seasonTag(for: calendar.component(.month, from: start)))

        return LeaveRecommendation(
            title: title,
            description: description,
            startDate: start,
            endDate: end,
            requiredLeaveDays: 0,
            totalDaysOff: totalDays,
            tags: tags,
            reason: holidayNames.isEmpty ? Strings.weekendHoliday : holidayNames.joined(separator: " + ")
        )
    }

    private func generateGoldenWeekTitle(holidayNames: [String], totalDays: Int) -> String {
        if holidayNames.isEmpty {
            return Strings.daysHoliday(totalDays)
        }

        let mainHoliday = holidayNames.first?.replacingOccurrences(of: " 연휴", with: "")
            .replacingOccurrences(of: " Holiday", with: "")
            .replacingOccurrences(of: "連休", with: "")
            .replacingOccurrences(of: "假期", with: "") ?? ""

        if totalDays >= 4 {
            return Strings.goldenWeekTitle(holidayName: mainHoliday)
        } else {
            return Strings.holidayBreak(name: mainHoliday)
        }
    }

    private func generateGoldenWeekDescription(
        start: Date,
        end: Date,
        totalDays: Int,
        holidayNames: [String]
    ) -> String {
        let startWeekday = getWeekdayName(for: start)
        let endWeekday = getWeekdayName(for: end)

        let holidayDesc = holidayNames.isEmpty ? Strings.weekendHoliday : holidayNames.joined(separator: " + ")

        var desc = Strings.noLeaveDaysOff(
            weekdayStart: startWeekday,
            weekdayEnd: endWeekday,
            holidayDesc: holidayDesc,
            totalDays: totalDays
        )

        let month = calendar.component(.month, from: start)
        let advice = Strings.seasonalAdvice(month: month)
        if !advice.isEmpty {
            desc += " " + advice
        }

        return desc
    }

    private func getWeekdayName(for date: Date) -> String {
        let weekday = calendar.component(.weekday, from: date)
        let names = Strings.weekdays
        return names[weekday - 1]
    }

    // MARK: - 황금연휴 찾기 (연차 활용)

    private func findGoldenWeekOpportunities(holidays: [Holiday], year: Int, country: Country) -> [LeaveRecommendation] {
        var opportunities: [LeaveRecommendation] = []

        switch country {
        case .korea:
            if let mayOpportunity = findMayGoldenWeek(holidays: holidays, year: year) {
                opportunities.append(mayOpportunity)
            }
            opportunities.append(contentsOf: findMajorHolidayExtensions(holidays: holidays, year: year, country: country))

        case .japan:
            // Japan: Golden Week (4/29 - 5/5)
            if let gwOpportunity = findJapanGoldenWeek(holidays: holidays, year: year) {
                opportunities.append(gwOpportunity)
            }
            // Obon, Year-end
            opportunities.append(contentsOf: findJapanSeasonalOpportunities(holidays: holidays, year: year))

        case .china:
            // Spring Festival, National Day extensions
            opportunities.append(contentsOf: findMajorHolidayExtensions(holidays: holidays, year: year, country: country))

        case .usa:
            // Thanksgiving weekend, 4th of July, Memorial/Labor Day
            opportunities.append(contentsOf: findUSAOpportunities(holidays: holidays, year: year))

        case .germany, .france, .uk, .canada, .australia, .spain, .italy, .brazil, .taiwan, .hongKong, .uae, .saudiArabia, .qatar, .peru,
             .netherlands, .belgium, .austria, .switzerland, .ireland, .portugal, .sweden, .norway, .denmark, .finland, .poland, .czechia, .greece, .turkey, .egypt, .southAfrica, .morocco, .mexico, .argentina, .chile, .colombia, .newZealand, .russia, .indonesia, .singapore, .custom:
            // 알고리즘 기반 OptimalLeavePlannerCard가 자동 처리 (Brückentag / pont / puente / ponte)
            // 여기서는 일반적인 공휴일 연장만 제공
            opportunities.append(contentsOf: findMajorHolidayExtensions(holidays: holidays, year: year, country: country))
        }

        return opportunities
    }

    private func findMayGoldenWeek(holidays: [Holiday], year: Int) -> LeaveRecommendation? {
        let mayHolidays = holidays.filter {
            calendar.component(.month, from: $0.date) == 5
        }
        guard !mayHolidays.isEmpty,
              var startDate = calendar.date(from: DateComponents(year: year, month: 5, day: 1)),
              var endDate = calendar.date(from: DateComponents(year: year, month: 5, day: 5)) else { return nil }

        // 5/1~5/5 앞뒤로 붙은 주말·공휴일까지 늘려 실제로 쉬는 구간을 만든다
        while let prev = calendar.date(byAdding: .day, value: -1, to: startDate), isNonWorkingDay(prev, holidays: holidays) {
            startDate = prev
        }
        while let next = calendar.date(byAdding: .day, value: 1, to: endDate), isNonWorkingDay(next, holidays: holidays) {
            endDate = next
        }

        var requiredLeave = 0.0
        var totalDays = 0
        var currentDate = startDate
        while currentDate <= endDate {
            if !isNonWorkingDay(currentDate, holidays: holidays) { requiredLeave += 1 }
            totalDays += 1
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        return LeaveRecommendation(
            title: Strings.mayGoldenWeekTitle,
            description: Strings.mayGoldenWeekDesc(leaveDays: Int(requiredLeave), totalDays: totalDays),
            startDate: startDate,
            endDate: endDate,
            requiredLeaveDays: requiredLeave,
            totalDaysOff: totalDays,
            tags: [Strings.goldenWeek, Strings.monthShort(5), Strings.familyTrip],
            reason: "5월 연계"
        )
    }

    private func findJapanGoldenWeek(holidays: [Holiday], year: Int) -> LeaveRecommendation? {
        var components = DateComponents()
        components.year = year; components.month = 4; components.day = 29
        guard let start = calendar.date(from: components) else { return nil }
        components.month = 5; components.day = 5
        guard let end = calendar.date(from: components) else { return nil }

        var requiredLeave = 0.0
        var currentDate = start
        while currentDate <= end {
            let weekday = calendar.component(.weekday, from: currentDate)
            let isWeekend = weekday == 1 || weekday == 7
            let isHoliday = holidays.contains { calendar.isDate($0.date, inSameDayAs: currentDate) }
            if !isWeekend && !isHoliday { requiredLeave += 1 }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        let totalDays = calendar.dateComponents([.day], from: start, to: end).day! + 1

        let lang = AppLanguage.current
        let title: String
        let desc: String
        switch lang {
        case .korean:
            title = "골든위크"
            desc = "일본 골든위크! 연차 \(Int(requiredLeave))일로 \(totalDays)일 연휴."
        case .english:
            title = "Golden Week"
            desc = "Japan's Golden Week! \(Int(requiredLeave)) leave \(oneOther(Int(requiredLeave), "day", "days")) for \(totalDays) days off."
        case .swedish:
            title = "Golden Week"
            desc = "Japans Golden Week! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "semesterdag", "semesterdagar")) ger \(totalDays) lediga dagar."
        case .norwegian:
            title = "Golden Week"
            desc = "Japans Golden Week! \(Int(requiredLeave)) \(oneOther(requiredLeave, "feriedag", "feriedager")) gir \(totalDays) dager fri."
        case .danish:
            title = "Golden Week"
            desc = "Japans Golden Week! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "feriedag", "feriedage")) giver \(totalDays) dage fri."
        case .finnish:
            title = "Golden Week"
            desc = "Japanin Golden Week! \(Int(requiredLeave)) lomapäivällä \(totalDays) vapaapäivää."
        case .polish:
            title = "Golden Week"
            desc = "Golden Week w Japonii! \(Int(requiredLeave)) \(plPlural(Int(requiredLeave), "dzień", "dni", "dni")) urlopu na \(totalDays) dni wolnego."
        case .czech:
            title = "Golden Week"
            desc = "Japonský Golden Week! Za \(Int(requiredLeave)) \(csPlural(Int(requiredLeave), "den", "dny", "dní")) dovolené máš \(totalDays) \(csPlural(totalDays, "den", "dny", "dní")) volna v kuse."
        case .greek:
            title = "Golden Week"
            desc = "Η Golden Week της Ιαπωνίας! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "ημέρα άδειας", "ημέρες άδειας")) για \(totalDays) ημέρες ρεπό."
        case .turkish:
            title = "Golden Week"
            desc = "Japonya'nın Golden Week'i! \(Int(requiredLeave)) izin günüyle \(totalDays) gün tatil."
        case .russian:
            title = "Золотая неделя"
            desc = "Золотая неделя в Японии! \(Int(requiredLeave)) \(ruPlural(Int(requiredLeave), "день", "дня", "дней")) отпуска, и \(totalDays) \(ruPlural(totalDays, "день", "дня", "дней")) отдыха."
        case .indonesian:
            title = "Golden Week"
            desc = "Golden Week Jepang! Cuti \(Int(requiredLeave)) hari, libur \(totalDays) hari."
        case .thai:
            title = "โกลเดนวีค"
            desc = "โกลเดนวีคของญี่ปุ่น! ลา \(Int(requiredLeave)) วัน หยุดได้ \(totalDays) วัน"
        case .vietnamese:
            title = "Golden Week"
            desc = "Golden Week Nhật Bản! Nghỉ phép \(Int(requiredLeave)) ngày, được nghỉ \(totalDays) ngày."
        case .arabic:
            title = "الأسبوع الذهبي"
            desc = "الأسبوع الذهبي في اليابان! \(arDays(Int(requiredLeave))) من الإجازة مقابل عطلة مدتها \(arDays(totalDays, true))."
        case .dutch:
            title = "Golden Week"
            desc = "Japans Golden Week! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "verlofdag", "verlofdagen")) voor \(totalDays) dagen vrij."
        case .japanese:
            title = "ゴールデンウィーク"
            desc = "ゴールデンウィーク！有給\(Int(requiredLeave))日で\(totalDays)連休。"
        case .chinese:
            title = "黄金周"
            desc = "日本黄金周！请\(Int(requiredLeave))天年假，连休\(totalDays)天。"
        case .german:
            title = "Golden Week"
            desc = "Japans Golden Week! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "Urlaubstag", "Urlaubstage")) für \(totalDays) freie Tage."
        case .french:
            title = "Golden Week"
            desc = "La Golden Week japonaise ! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "jour", "jours")) de congé pour \(totalDays) jours de repos."
        case .spanish:
            title = "Golden Week"
            desc = "¡La Golden Week de Japón! \(Int(requiredLeave) == 1 ? "1 día" : "\(Int(requiredLeave)) días") de vacaciones para \(totalDays) días libres seguidos."
        case .italian:
            title = "Golden Week"
            desc = "La Golden Week giapponese! \(Int(requiredLeave) == 1 ? "1 giorno" : "\(Int(requiredLeave)) giorni") di ferie per \(totalDays) giorni di fila."
        case .portuguese:
            title = "Golden Week"
            desc = "Golden Week no Japão! \(Int(requiredLeave) == 1 ? "1 dia" : "\(Int(requiredLeave)) dias") de férias para um feriadão de \(totalDays) dias."
        case .chineseTraditional:
            title = "黃金週"
            desc = "日本黃金週！請 \(Int(requiredLeave)) 天特休，連休 \(totalDays) 天。"
        }

        return LeaveRecommendation(
            title: title,
            description: desc,
            startDate: start,
            endDate: end,
            requiredLeaveDays: requiredLeave,
            totalDaysOff: totalDays,
            tags: [Strings.goldenWeek, Strings.familyTrip],
            reason: "Golden Week"
        )
    }

    private func findJapanSeasonalOpportunities(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        var opportunities: [LeaveRecommendation] = []
        let lang = AppLanguage.current

        // Obon (Aug 11-16 typical)
        var comp = DateComponents(); comp.year = year; comp.month = 8; comp.day = 11
        if let obonStart = calendar.date(from: comp) {
            comp.day = 16
            if let obonEnd = calendar.date(from: comp) {
                var requiredLeave = 0.0
                var cur = obonStart
                while cur <= obonEnd {
                    let wd = calendar.component(.weekday, from: cur)
                    let isWE = wd == 1 || wd == 7
                    let isH = holidays.contains { calendar.isDate($0.date, inSameDayAs: cur) }
                    if !isWE && !isH { requiredLeave += 1 }
                    cur = calendar.date(byAdding: .day, value: 1, to: cur)!
                }
                let totalDays = calendar.dateComponents([.day], from: obonStart, to: obonEnd).day! + 1

                let title: String
                let desc: String
                switch lang {
                case .korean: title = "오봉 연휴"; desc = "일본 오봉 기간! 연차 \(Int(requiredLeave))일로 \(totalDays)일 연휴."
                case .english: title = "Obon Break"; desc = "Obon season! \(Int(requiredLeave)) leave \(oneOther(Int(requiredLeave), "day", "days")) for \(totalDays) days off."
                case .swedish: title = "Obon-ledighet"; desc = "Obon-säsongen! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "semesterdag", "semesterdagar")) ger \(totalDays) lediga dagar."
                case .norwegian: title = "Obon-ferie"; desc = "Obon-sesongen! \(Int(requiredLeave)) \(oneOther(requiredLeave, "feriedag", "feriedager")) gir \(totalDays) dager fri."
                case .danish: title = "Obon-ferie"; desc = "Obon-sæsonen! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "feriedag", "feriedage")) giver \(totalDays) dage fri."
                case .finnish: title = "Obon-vapaa"; desc = "Obon-aika! \(Int(requiredLeave)) lomapäivällä \(totalDays) vapaapäivää."
                case .polish: title = "Przerwa Obon"; desc = "Sezon Obon! \(Int(requiredLeave)) \(plPlural(Int(requiredLeave), "dzień", "dni", "dni")) urlopu na \(totalDays) dni wolnego."
                case .czech: title = "Volno Obon"; desc = "Období svátku Obon! Za \(Int(requiredLeave)) \(csPlural(Int(requiredLeave), "den", "dny", "dní")) dovolené máš \(totalDays) \(csPlural(totalDays, "den", "dny", "dní")) volna v kuse."
                case .greek: title = "Διάλειμμα Ομπόν"; desc = "Εποχή του Ομπόν! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "ημέρα άδειας", "ημέρες άδειας")) για \(totalDays) ημέρες ρεπό."
                case .turkish: title = "Obon Tatili"; desc = "Obon sezonu! \(Int(requiredLeave)) izin günüyle \(totalDays) gün tatil."
                case .russian: title = "Каникулы Обон"; desc = "Сезон Обон! \(Int(requiredLeave)) \(ruPlural(Int(requiredLeave), "день", "дня", "дней")) отпуска, и \(totalDays) \(ruPlural(totalDays, "день", "дня", "дней")) отдыха."
                case .indonesian: title = "Libur Obon"; desc = "Musim Obon! Cuti \(Int(requiredLeave)) hari, libur \(totalDays) hari."
                case .thai: title = "หยุดเทศกาลโอบ้ง"; desc = "ช่วงเทศกาลโอบ้ง! ลา \(Int(requiredLeave)) วัน หยุดได้ \(totalDays) วัน"
                case .vietnamese: title = "Nghỉ lễ Obon"; desc = "Mùa lễ Obon! Nghỉ phép \(Int(requiredLeave)) ngày, được nghỉ \(totalDays) ngày."
                case .arabic: title = "عطلة أوبون"; desc = "موسم أوبون في اليابان! \(arDays(Int(requiredLeave))) من الإجازة مقابل عطلة مدتها \(arDays(totalDays, true))."
                case .dutch: title = "Obon-vakantie"; desc = "Obon-seizoen! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "verlofdag", "verlofdagen")) voor \(totalDays) dagen vrij."
                case .japanese: title = "お盆休み"; desc = "お盆休み！有給\(Int(requiredLeave))日で\(totalDays)連休。"
                case .chinese: title = "盂兰盆节假期"; desc = "日本盂兰盆节！请\(Int(requiredLeave))天年假，连休\(totalDays)天。"
                case .german: title = "Obon-Auszeit"; desc = "Obon-Zeit! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "Urlaubstag", "Urlaubstage")) für \(totalDays) freie Tage."
                case .french: title = "Pause d’Obon"; desc = "C’est la saison d’Obon ! \(Int(requiredLeave)) \(oneOther(Int(requiredLeave), "jour", "jours")) de congé pour \(totalDays) jours de repos."
                case .spanish: title = "Puente de Obon"; desc = "¡Temporada de Obon! \(Int(requiredLeave) == 1 ? "1 día" : "\(Int(requiredLeave)) días") de vacaciones para \(totalDays) días libres seguidos."
                case .italian: title = "Ponte di Obon"; desc = "È la stagione dell’Obon! \(Int(requiredLeave) == 1 ? "1 giorno" : "\(Int(requiredLeave)) giorni") di ferie per \(totalDays) giorni di fila."
                case .portuguese: title = "Feriadão de Obon"; desc = "Temporada de Obon! \(Int(requiredLeave) == 1 ? "1 dia" : "\(Int(requiredLeave)) dias") de férias para um feriadão de \(totalDays) dias."
                case .chineseTraditional: title = "盂蘭盆連假"; desc = "日本盂蘭盆節！請 \(Int(requiredLeave)) 天特休，連休 \(totalDays) 天。"
                }

                opportunities.append(LeaveRecommendation(
                    title: title, description: desc,
                    startDate: obonStart, endDate: obonEnd,
                    requiredLeaveDays: requiredLeave, totalDaysOff: totalDays,
                    tags: [Strings.seasonTag(for: 8), Strings.family],
                    reason: "Obon"
                ))
            }
        }

        return opportunities
    }

    private func findUSAOpportunities(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        var opportunities: [LeaveRecommendation] = []
        let lang = AppLanguage.current

        // Find Thanksgiving and create long weekend
        let thanksgivingHolidays = holidays.filter { h in
            let c = calendar.dateComponents([.month, .day, .weekday], from: h.date)
            // 11월 넷째 목요일(22~28일) — 그냥 "11월 목요일"이면 목요일에 걸린 재향군인의 날(11/11)이 잡힌다
            return c.month == 11 && c.weekday == 5 && (22...28).contains(c.day ?? 0)
        }

        if let thanksgiving = thanksgivingHolidays.first {
            // Thu(추수감사절) ~ Sun = 금요일 연차 1일로 4일 연휴
            if let sun = calendar.date(byAdding: .day, value: 3, to: thanksgiving.date) {
                let title: String
                let desc: String
                switch lang {
                case .korean: title = "추수감사절 연휴"; desc = "금요일 연차 1일로 4일 연휴!"
                case .english: title = "Thanksgiving Break"; desc = "1 leave day (Friday) for a 4-day weekend!"
                case .swedish: title = "Thanksgiving-ledighet"; desc = "1 semesterdag (fredag) ger en långhelg på 4 dagar!"
                case .norwegian: title = "Thanksgiving-ferie"; desc = "1 feriedag (fredag) gir 4 dagers langhelg!"
                case .danish: title = "Thanksgiving-ferie"; desc = "1 feriedag (fredag) giver en 4-dages weekend!"
                case .finnish: title = "Kiitospäivän pitkä viikonloppu"; desc = "1 lomapäivä (perjantai) ja saat 4 päivän viikonlopun!"
                case .polish: title = "Przerwa na Święto Dziękczynienia"; desc = "1 dzień urlopu (piątek) na 4-dniowy weekend!"
                case .czech: title = "Volno na Díkůvzdání"; desc = "1 den dovolené (pátek) a máš 4denní víkend!"
                case .greek: title = "Διάλειμμα Ημέρας των Ευχαριστιών"; desc = "1 ημέρα άδειας (Παρασκευή) για τετραήμερο!"
                case .turkish: title = "Şükran Günü Tatili"; desc = "1 izin günüyle (Cuma) 4 günlük uzun hafta sonu!"
                case .russian: title = "Выходные на День благодарения"; desc = "1 день отпуска (пятница), и 4 дня отдыха!"
                case .indonesian: title = "Libur Thanksgiving"; desc = "Cuti 1 hari (Jumat), libur panjang 4 hari!"
                case .thai: title = "หยุดยาววันขอบคุณพระเจ้า"; desc = "ลา 1 วัน (วันศุกร์) ได้หยุดยาว 4 วัน!"
                case .vietnamese: title = "Nghỉ lễ Tạ ơn"; desc = "Nghỉ phép 1 ngày (thứ Sáu), được nghỉ liền 4 ngày!"
                case .arabic: title = "عطلة عيد الشكر"; desc = "يوم إجازة واحد (الجمعة) مقابل عطلة من 4 أيام!"
                case .dutch: title = "Thanksgiving-vakantie"; desc = "1 verlofdag (vrijdag) voor een weekend van 4 dagen!"
                case .japanese: title = "感謝祭連休"; desc = "金曜に有給1日で4連休！"
                case .chinese: title = "感恩节假期"; desc = "周五请1天年假，连休4天！"
                case .german: title = "Thanksgiving-Auszeit"; desc = "1 Urlaubstag (Freitag) für 4 freie Tage!"
                case .french: title = "Pont de Thanksgiving"; desc = "1 jour de congé (vendredi) pour 4 jours de repos !"
                case .spanish: title = "Puente de Acción de Gracias"; desc = "¡1 día de vacaciones (viernes) para 4 días libres!"
                case .italian: title = "Ponte del Ringraziamento"; desc = "1 giorno di ferie (venerdì) per 4 giorni di fila!"
                case .portuguese: title = "Feriadão de Ação de Graças"; desc = "1 dia de férias (sexta) para 4 dias de folga!"
                case .chineseTraditional: title = "感恩節連假"; desc = "週五請 1 天特休，連休 4 天！"
                }

                opportunities.append(LeaveRecommendation(
                    title: title, description: desc,
                    startDate: thanksgiving.date, endDate: sun,
                    requiredLeaveDays: 1, totalDaysOff: 4,
                    tags: [Strings.bridgeDay, Strings.family, Strings.topEfficiency],
                    reason: "Thanksgiving"
                ))
            }
        }

        // 4th of July extension
        let julyHolidays = holidays.filter { h in
            let comp = calendar.dateComponents([.month, .day], from: h.date)
            return comp.month == 7 && comp.day == 4
        }

        if let july4 = julyHolidays.first {
            let wd = calendar.component(.weekday, from: july4.date)
            // If Tue or Thu, bridge day opportunity
            if wd == 3 { // Tuesday
                if let _ = calendar.date(byAdding: .day, value: -1, to: july4.date),
                   let prevSat = calendar.date(byAdding: .day, value: -3, to: july4.date) {
                    let title: String
                    let desc: String
                    switch lang {
                    case .korean: title = "독립기념일 연휴"; desc = "월요일 연차 1일로 4일 연휴!"
                    case .english: title = "July 4th Long Weekend"; desc = "1 leave day (Monday) for 4-day weekend!"
                    case .swedish: title = "Långhelg runt 4 juli"; desc = "1 semesterdag (måndag) ger en långhelg på 4 dagar!"
                    case .norwegian: title = "Langhelg 4. juli"; desc = "1 feriedag (mandag) gir 4 dagers langhelg!"
                    case .danish: title = "Forlænget weekend omkring 4. juli"; desc = "1 feriedag (mandag) giver en 4-dages weekend!"
                    case .finnish: title = "Heinäkuun 4. päivän pitkä viikonloppu"; desc = "1 lomapäivä (maanantai) ja saat 4 päivän viikonlopun!"
                    case .polish: title = "Długi weekend 4 lipca"; desc = "1 dzień urlopu (poniedziałek) na 4-dniowy weekend!"
                    case .czech: title = "Prodloužený víkend 4. července"; desc = "1 den dovolené (pondělí) a máš 4denní víkend!"
                    case .greek: title = "Τετραήμερο 4ης Ιουλίου"; desc = "1 ημέρα άδειας (Δευτέρα) για τετραήμερο!"
                    case .turkish: title = "4 Temmuz Uzun Hafta Sonu"; desc = "1 izin günüyle (Pazartesi) 4 günlük uzun hafta sonu!"
                    case .russian: title = "Длинные выходные 4 июля"; desc = "1 день отпуска (понедельник), и 4 дня отдыха!"
                    case .indonesian: title = "Libur Panjang 4 Juli"; desc = "Cuti 1 hari (Senin), libur panjang 4 hari!"
                    case .thai: title = "หยุดยาววันชาติสหรัฐฯ 4 ก.ค."; desc = "ลา 1 วัน (วันจันทร์) ได้หยุดยาว 4 วัน!"
                    case .vietnamese: title = "Kỳ nghỉ dài 4/7"; desc = "Nghỉ phép 1 ngày (thứ Hai), được nghỉ liền 4 ngày!"
                    case .arabic: title = "عطلة عيد الاستقلال"; desc = "يوم إجازة واحد (الاثنين) مقابل عطلة من 4 أيام!"
                    case .dutch: title = "Lang weekend 4 juli"; desc = "1 verlofdag (maandag) voor een weekend van 4 dagen!"
                    case .japanese: title = "独立記念日連休"; desc = "月曜に有給1日で4連休！"
                    case .chinese: title = "独立日假期"; desc = "周一请1天年假，连休4天！"
                    case .german: title = "Langes Wochenende am 4. Juli"; desc = "1 Urlaubstag (Montag) für 4 freie Tage!"
                    case .french: title = "Long week-end du 4 juillet"; desc = "1 jour de congé (lundi) pour 4 jours de repos !"
                    case .spanish: title = "Puente del 4 de julio"; desc = "¡1 día de vacaciones (lunes) para 4 días libres!"
                    case .italian: title = "Ponte del 4 luglio"; desc = "1 giorno di ferie (lunedì) per 4 giorni di fila!"
                    case .portuguese: title = "Feriadão de 4 de julho"; desc = "1 dia de férias (segunda) para 4 dias de folga!"
                    case .chineseTraditional: title = "美國獨立紀念日連假"; desc = "週一請 1 天特休，連休 4 天！"
                    }
                    opportunities.append(LeaveRecommendation(
                        title: title, description: desc,
                        startDate: prevSat, endDate: july4.date,
                        requiredLeaveDays: 1, totalDaysOff: 4,
                        tags: [Strings.bridgeDay, Strings.topEfficiency],
                        reason: "July 4th"
                    ))
                }
            } else if wd == 5 { // Thursday
                if let fri = calendar.date(byAdding: .day, value: 1, to: july4.date),
                   let sun = calendar.date(byAdding: .day, value: 2, to: fri) {
                    let title: String
                    let desc: String
                    switch lang {
                    case .korean: title = "독립기념일 연휴"; desc = "금요일 연차 1일로 4일 연휴!"
                    case .english: title = "July 4th Long Weekend"; desc = "1 leave day (Friday) for 4-day weekend!"
                    case .swedish: title = "Långhelg runt 4 juli"; desc = "1 semesterdag (fredag) ger en långhelg på 4 dagar!"
                    case .norwegian: title = "Langhelg 4. juli"; desc = "1 feriedag (fredag) gir 4 dagers langhelg!"
                    case .danish: title = "Forlænget weekend omkring 4. juli"; desc = "1 feriedag (fredag) giver en 4-dages weekend!"
                    case .finnish: title = "Heinäkuun 4. päivän pitkä viikonloppu"; desc = "1 lomapäivä (perjantai) ja saat 4 päivän viikonlopun!"
                    case .polish: title = "Długi weekend 4 lipca"; desc = "1 dzień urlopu (piątek) na 4-dniowy weekend!"
                    case .czech: title = "Prodloužený víkend 4. července"; desc = "1 den dovolené (pátek) a máš 4denní víkend!"
                    case .greek: title = "Τετραήμερο 4ης Ιουλίου"; desc = "1 ημέρα άδειας (Παρασκευή) για τετραήμερο!"
                    case .turkish: title = "4 Temmuz Uzun Hafta Sonu"; desc = "1 izin günüyle (Cuma) 4 günlük uzun hafta sonu!"
                    case .russian: title = "Длинные выходные 4 июля"; desc = "1 день отпуска (пятница), и 4 дня отдыха!"
                    case .indonesian: title = "Libur Panjang 4 Juli"; desc = "Cuti 1 hari (Jumat), libur panjang 4 hari!"
                    case .thai: title = "หยุดยาววันชาติสหรัฐฯ 4 ก.ค."; desc = "ลา 1 วัน (วันศุกร์) ได้หยุดยาว 4 วัน!"
                    case .vietnamese: title = "Kỳ nghỉ dài 4/7"; desc = "Nghỉ phép 1 ngày (thứ Sáu), được nghỉ liền 4 ngày!"
                    case .arabic: title = "عطلة عيد الاستقلال"; desc = "يوم إجازة واحد (الجمعة) مقابل عطلة من 4 أيام!"
                    case .dutch: title = "Lang weekend 4 juli"; desc = "1 verlofdag (vrijdag) voor een weekend van 4 dagen!"
                    case .japanese: title = "独立記念日連休"; desc = "金曜に有給1日で4連休！"
                    case .chinese: title = "独立日假期"; desc = "周五请1天年假，连休4天！"
                    case .german: title = "Langes Wochenende am 4. Juli"; desc = "1 Urlaubstag (Freitag) für 4 freie Tage!"
                    case .french: title = "Long week-end du 4 juillet"; desc = "1 jour de congé (vendredi) pour 4 jours de repos !"
                    case .spanish: title = "Puente del 4 de julio"; desc = "¡1 día de vacaciones (viernes) para 4 días libres!"
                    case .italian: title = "Ponte del 4 luglio"; desc = "1 giorno di ferie (venerdì) per 4 giorni di fila!"
                    case .portuguese: title = "Feriadão de 4 de julho"; desc = "1 dia de férias (sexta) para 4 dias de folga!"
                    case .chineseTraditional: title = "美國獨立紀念日連假"; desc = "週五請 1 天特休，連休 4 天！"
                    }
                    opportunities.append(LeaveRecommendation(
                        title: title, description: desc,
                        startDate: july4.date, endDate: sun,
                        requiredLeaveDays: 1, totalDaysOff: 4,
                        tags: [Strings.bridgeDay, Strings.topEfficiency],
                        reason: "July 4th"
                    ))
                }
            }
        }

        return opportunities
    }

    private func findMajorHolidayExtensions(holidays: [Holiday], year: Int, country: Country) -> [LeaveRecommendation] {
        var recommendations: [LeaveRecommendation] = []

        // Find major multi-day holidays to extend
        let majorHolidays: [Holiday]
        switch country {
        case .korea:
            majorHolidays = holidays.filter {
                $0.name.contains("설날") || $0.name.contains("추석") ||
                $0.name.contains("Seollal") || $0.name.contains("Chuseok") ||
                $0.name.contains("ソルラル") || $0.name.contains("秋夕") ||
                $0.name.contains("春节") || $0.name.contains("中秋")
            }
        case .china:
            majorHolidays = holidays.filter {
                $0.name.contains("春节") || $0.name.contains("Spring Festival") ||
                $0.name.contains("国庆") || $0.name.contains("National Day") ||
                $0.name.contains("春節") || $0.name.contains("国慶")
            }
        case .taiwan, .hongKong, .singapore:
            // 설 연휴 — 이름은 앱 언어에 따라 달라서 여러 표기를 본다
            majorHolidays = holidays.filter {
                $0.name.contains("春節") || $0.name.contains("春节") || $0.name.contains("農曆") || $0.name.contains("农历") ||
                $0.name.contains("旧正月") || $0.name.contains("Lunar New Year") || $0.name.contains("춘절") || $0.name.contains("음력 설") ||
                $0.name.contains("Año Nuevo Lunar") || $0.name.contains("Capodanno lunare") || $0.name.contains("Ano Novo Lunar") ||
                $0.name.contains("Chinesisches Neujahr") || $0.name.contains("Nouvel An") ||
                // 싱가포르는 "Chinese New Year"
                $0.name.contains("Chinese New Year") || $0.name.contains("Año Nuevo chino") || $0.name.contains("Capodanno cinese") ||
                $0.name.contains("Ano-Novo Chinês")
            }.filter { !$0.isSubstitute }
        default:
            majorHolidays = []
        }

        for holiday in majorHolidays {
            if let recommendation = analyzeHolidayExtension(holiday: holiday, holidays: holidays) {
                recommendations.append(recommendation)
            }
        }

        return recommendations
    }

    private func analyzeHolidayExtension(holiday: Holiday, holidays: [Holiday]) -> LeaveRecommendation? {
        let relatedHolidays = holidays.filter {
            abs(calendar.dateComponents([.day], from: holiday.date, to: $0.date).day ?? 100) <= 3
        }

        guard let firstDay = relatedHolidays.map({ $0.date }).min(),
              let lastDay = relatedHolidays.map({ $0.date }).max() else {
            return nil
        }

        var extendedStart = firstDay
        var extendedEnd = lastDay

        while true {
            let prevDay = calendar.date(byAdding: .day, value: -1, to: extendedStart)!
            let weekday = calendar.component(.weekday, from: prevDay)
            if weekday == 1 || weekday == 7 {
                extendedStart = prevDay
            } else {
                break
            }
        }

        while true {
            let nextDay = calendar.date(byAdding: .day, value: 1, to: extendedEnd)!
            let weekday = calendar.component(.weekday, from: nextDay)
            if weekday == 1 || weekday == 7 {
                extendedEnd = nextDay
            } else {
                break
            }
        }

        var requiredLeave = 0.0
        var currentDate = extendedStart

        while currentDate <= extendedEnd {
            let isWeekend = HolidayService.isRestWeekend(currentDate, country: country, calendar: calendar)
            let isHoliday = holidays.contains { calendar.isDate($0.date, inSameDayAs: currentDate) }

            if !isWeekend && !isHoliday {
                requiredLeave += 1
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        let totalDays = calendar.dateComponents([.day], from: extendedStart, to: extendedEnd).day! + 1
        let holidayName = holiday.name

        return LeaveRecommendation(
            title: Strings.connectedLeaveTitle(holidayName: holidayName),
            description: Strings.connectedLeaveDesc(holidayName: holidayName, leaveDays: Int(requiredLeave), totalDays: totalDays),
            startDate: extendedStart,
            endDate: extendedEnd,
            requiredLeaveDays: requiredLeave,
            totalDaysOff: totalDays,
            tags: [holidayName, Strings.majorHoliday, Strings.family],
            reason: "\(holidayName) 연계"
        )
    }

    // MARK: - 징검다리 휴일 찾기

    private func findBridgeDayOpportunities(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        var opportunities: [LeaveRecommendation] = []

        for holiday in holidays {
            let weekday = calendar.component(.weekday, from: holiday.date)

            // 화요일인 공휴일 → 월요일 연차로 4일 연휴
            if weekday == 3 {
                if let bridgeDay = calendar.date(byAdding: .day, value: -1, to: holiday.date) {
                    let weekendStart = calendar.date(byAdding: .day, value: -2, to: bridgeDay)!
                    // 월요일이 이미 쉬는 날(이동 휴일)이거나 토·일이 쉬는 주말이 아니면(출근 토요일, 금·토 주말) 징검다리가 아니다
                    guard !isNonWorkingDay(bridgeDay, holidays: holidays),
                          isNonWorkingDay(weekendStart, holidays: holidays),
                          isNonWorkingDay(calendar.date(byAdding: .day, value: 1, to: weekendStart)!, holidays: holidays) else { continue }

                    opportunities.append(LeaveRecommendation(
                        title: Strings.bridgeDayTitle(holidayName: holiday.name),
                        description: Strings.bridgeDayDescMonday(holidayName: holiday.name),
                        startDate: weekendStart,
                        endDate: holiday.date,
                        requiredLeaveDays: 1,
                        totalDaysOff: 4,
                        tags: [Strings.bridgeDay, Strings.topEfficiency, holiday.name],
                        reason: "화요일 공휴일 활용"
                    ))
                }
            }

            // 목요일인 공휴일 → 금요일 연차로 4일 연휴
            if weekday == 5 {
                if let bridgeDay = calendar.date(byAdding: .day, value: 1, to: holiday.date) {
                    let weekendEnd = calendar.date(byAdding: .day, value: 2, to: bridgeDay)!
                    guard !isNonWorkingDay(bridgeDay, holidays: holidays),
                          isNonWorkingDay(weekendEnd, holidays: holidays),
                          isNonWorkingDay(calendar.date(byAdding: .day, value: -1, to: weekendEnd)!, holidays: holidays) else { continue }

                    opportunities.append(LeaveRecommendation(
                        title: Strings.bridgeDayTitle(holidayName: holiday.name),
                        description: Strings.bridgeDayDescFriday(holidayName: holiday.name),
                        startDate: holiday.date,
                        endDate: weekendEnd,
                        requiredLeaveDays: 1,
                        totalDaysOff: 4,
                        tags: [Strings.bridgeDay, Strings.topEfficiency, holiday.name],
                        reason: "목요일 공휴일 활용"
                    ))
                }
            }
        }

        return opportunities
    }

    // MARK: - 연속 휴가 기회 (공휴일 연계)

    private func findConsecutiveOpportunities(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        var opportunities: [LeaveRecommendation] = []

        for holiday in holidays {
            let weekday = calendar.component(.weekday, from: holiday.date)

            guard weekday >= 2 && weekday <= 6 else { continue }

            let daysToMonday = -(weekday - 2)
            guard let monday = calendar.date(byAdding: .day, value: daysToMonday, to: holiday.date),
                  let friday = calendar.date(byAdding: .day, value: 4, to: monday),
                  let prevSaturday = calendar.date(byAdding: .day, value: -2, to: monday),
                  let nextSunday = calendar.date(byAdding: .day, value: 6, to: monday) else {
                continue
            }

            var holidaysInWeek = 0
            var currentDate = monday
            while currentDate <= friday {
                if holidays.contains(where: { calendar.isDate($0.date, inSameDayAs: currentDate) }) {
                    holidaysInWeek += 1
                }
                currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
            }

            let requiredLeave = Double(5 - holidaysInWeek)

            guard requiredLeave > 0 else { continue }

            let efficiency = 9.0 / requiredLeave

            guard efficiency >= 2.5 else { continue }

            let month = calendar.component(.month, from: holiday.date)

            opportunities.append(LeaveRecommendation(
                title: Strings.weeklyLeaveTitle(holidayName: holiday.name),
                description: Strings.weeklyLeaveDesc(holidayName: holiday.name, leaveDays: Int(requiredLeave)),
                startDate: prevSaturday,
                endDate: nextSunday,
                requiredLeaveDays: requiredLeave,
                totalDaysOff: 9,
                tags: [Strings.consecutiveLeave, Strings.seasonTag(for: month), Strings.efficient],
                reason: "\(holiday.name) 연계"
            ))
        }

        return opportunities
    }

    // MARK: - 선호 기간 기반 추천 (공휴일 + 연차 N일 → 선호 길이)

    /// 선호 휴가 길이(일) 목표값
    private func idealLength(_ pref: PreferredDuration) -> Int {
        switch pref {
        case .short:  return 3
        case .medium: return 5
        case .long:   return 7
        case .mixed:  return 5
        }
    }

    /// 각 공휴일을 중심으로, 선호 길이에 도달하도록 연차를 며칠 붙이는 추천을 만든다.
    /// (가까운 주말·공휴일 쪽으로 먼저 다리를 놓아 효율을 높임 = 일반화된 징검다리)
    private func findPreferredLengthOpportunities(holidays: [Holiday], year: Int, profile: UserProfile) -> [LeaveRecommendation] {
        let target = idealLength(profile.preferredDuration)
        let maxLeave = 5
        var result: [LeaveRecommendation] = []
        var seenBlocks: Set<Date> = []

        for holiday in holidays {
            // 1) 공휴일이 속한 최대 연속 휴무 블록
            var bStart = calendar.startOfDay(for: holiday.date)
            var bEnd = bStart
            while let p = calendar.date(byAdding: .day, value: -1, to: bStart), isNonWorkingDay(p, holidays: holidays) { bStart = p }
            while let n = calendar.date(byAdding: .day, value: 1, to: bEnd), isNonWorkingDay(n, holidays: holidays) { bEnd = n }

            // 같은 블록은 한 번만
            if seenBlocks.contains(bStart) { continue }
            seenBlocks.insert(bStart)

            // 2) 선호 길이까지 연차를 붙여 확장 (가까운 쪽 우선)
            var start = bStart, end = bEnd
            var total = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
            var leaveUsed = 0
            var guardCount = 0
            while total < target && leaveUsed < maxLeave && guardCount < 60 {
                guardCount += 1
                let leftGap = workdayGap(before: start, holidays: holidays)
                let rightGap = workdayGap(after: end, holidays: holidays)
                let goRight = rightGap <= leftGap
                if goRight, let n = calendar.date(byAdding: .day, value: 1, to: end) {
                    end = n; leaveUsed += 1; total += 1
                    while let nn = calendar.date(byAdding: .day, value: 1, to: end), isNonWorkingDay(nn, holidays: holidays) { end = nn; total += 1 }
                } else if let p = calendar.date(byAdding: .day, value: -1, to: start) {
                    start = p; leaveUsed += 1; total += 1
                    while let pp = calendar.date(byAdding: .day, value: -1, to: start), isNonWorkingDay(pp, holidays: holidays) { start = pp; total += 1 }
                } else { break }
            }

            // 3) 연차를 써야 의미 있는 추천만 (연차 0이면 무료 황금연휴 generator가 담당)
            guard leaveUsed >= 1, total >= 3 else { continue }
            let efficiency = Double(total) / Double(leaveUsed)
            guard efficiency >= 1.4 else { continue }

            let names = holidayNamesInRange(start: start, end: end, holidays: holidays)
            let primaryName = names.first ?? holiday.name
            let month = calendar.component(.month, from: start)
            var tags = [leaveUsed <= 1 ? Strings.bridgeDay : Strings.consecutiveLeave, Strings.seasonTag(for: month)]
            tags.append(contentsOf: names.prefix(1))

            result.append(LeaveRecommendation(
                title: Strings.connectedLeaveTitle(holidayName: primaryName),
                description: Strings.connectedLeaveDesc(holidayName: primaryName, leaveDays: leaveUsed, totalDays: total),
                startDate: start,
                endDate: end,
                requiredLeaveDays: Double(leaveUsed),
                totalDaysOff: total,
                tags: tags,
                reason: "선호 길이 \(target)일 맞춤"
            ))
        }

        return result
    }

    /// 평일에 오는 가족 기념일마다, 연차 1~2일로 주말과 이어지는 가장 짧은 연휴 (3일 이상)
    private func findAnniversaryOpportunities(holidays: [Holiday], year: Int) -> [LeaveRecommendation] {
        let dayOff = DayOffCalendar.shared
        var result: [LeaveRecommendation] = []
        var seen = Set<Date>()
        for item in dayOff.anniversaries {
            guard let day = FamilyAnniversary.occurrence(of: item.date, isLunar: item.isLunar, in: year, calendar: calendar),
                  !isNonWorkingDay(day, holidays: holidays), seen.insert(day).inserted else { continue }
            var start = day, end = day, leaveUsed = 1
            func absorb() {
                while let p = calendar.date(byAdding: .day, value: -1, to: start), isNonWorkingDay(p, holidays: holidays) { start = p }
                while let n = calendar.date(byAdding: .day, value: 1, to: end), isNonWorkingDay(n, holidays: holidays) { end = n }
            }
            absorb()
            var total: Int { (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1 }
            // 화·목처럼 주말과 하루 떨어져 있으면 하루를 더 붙인다 (가까운 쪽)
            if total < 3 {
                let goRight = workdayGap(after: end, holidays: holidays) <= workdayGap(before: start, holidays: holidays)
                if goRight, let n = calendar.date(byAdding: .day, value: 1, to: end) { end = n } else if let p = calendar.date(byAdding: .day, value: -1, to: start) { start = p }
                leaveUsed += 1
                absorb()
            }
            guard total >= 3 else { continue }
            let names = dayOff.anniversaryNames(on: day)
            let name = names.first ?? item.title
            result.append(LeaveRecommendation(
                title: Strings.anniversaryLeaveTitle(name),
                description: Strings.anniversaryLeaveDesc(name, leaveDays: leaveUsed, totalDays: total),
                startDate: start,
                endDate: end,
                requiredLeaveDays: Double(leaveUsed),
                totalDaysOff: total,
                tags: [Strings.familyAnniversaryTag, Strings.seasonTag(for: calendar.component(.month, from: day))],
                reason: "가족 기념일"
            ))
        }
        return result
    }

    /// `from` 바로 다음(after)/이전(before) 평일이 몇 개 연속인지 (다음 휴무일까지의 거리)
    private func workdayGap(after end: Date, holidays: [Holiday]) -> Int {
        var gap = 0
        var d = end
        while gap < 14 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            if isNonWorkingDay(next, holidays: holidays) { break }
            gap += 1; d = next
        }
        return max(gap, 1)
    }
    private func workdayGap(before start: Date, holidays: [Holiday]) -> Int {
        var gap = 0
        var d = start
        while gap < 14 {
            guard let prev = calendar.date(byAdding: .day, value: -1, to: d) else { break }
            if isNonWorkingDay(prev, holidays: holidays) { break }
            gap += 1; d = prev
        }
        return max(gap, 1)
    }

    /// 범위 내 공휴일 이름들 (대체공휴일 라벨 제외, 중복 제거)
    private func holidayNamesInRange(start: Date, end: Date, holidays: [Holiday]) -> [String] {
        // 대체·이동 휴일과 공동 휴가는 이름 뒤로 — 연휴 이름은 진짜 공휴일을 따른다
        var names: [String] = [], secondary: [String] = []
        for h in holidays where h.date >= start && h.date <= end {
            if h.name.contains(Strings.substituteHoliday) { continue }
            if h.isSubstitute || h.isCollective {
                if !secondary.contains(h.name) { secondary.append(h.name) }
            } else if !names.contains(h.name) { names.append(h.name) }
        }
        return names + secondary.filter { !names.contains($0) }
    }

    private func rangeContainsAnyDay(start: Date, end: Date, days: Set<Date>) -> Bool {
        var d = calendar.startOfDay(for: start)
        let e = calendar.startOfDay(for: end)
        while d <= e {
            if days.contains(d) { return true }
            guard let n = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = n
        }
        return false
    }

    // MARK: - 번아웃 텀 점수

    /// 직전/직후 휴식과의 간격을 보고 추천 점수를 조정한다.
    /// 오래 못 쉬었으면(공백이 길면) 가산, 기존 휴가와 너무 붙으면 감산.
    private func applyBurnoutSpacing(_ recs: [LeaveRecommendation], existingLeaveDates: [Date]) -> [LeaveRecommendation] {
        guard !recs.isEmpty else { return recs }
        let restDays = existingLeaveDates.map { calendar.startOfDay(for: $0) }.sorted()

        return recs.map { rec in
            var r = rec
            let recStart = calendar.startOfDay(for: rec.startDate)

            if let prev = restDays.last(where: { $0 < recStart }) {
                let gap = calendar.dateComponents([.day], from: prev, to: recStart).day ?? 0
                if gap >= 60 { r.matchScore += 0.3 }
                else if gap >= 40 { r.matchScore += 0.15 }
                else if gap < 21 { r.matchScore -= 0.25 }
            } else {
                r.matchScore += 0.1  // 직전 휴식 기록 없음 — 가볍게 가산
            }

            if let next = restDays.first(where: { $0 > recStart }) {
                let gap = calendar.dateComponents([.day], from: recStart, to: next).day ?? 0
                if gap < 21 { r.matchScore -= 0.15 }
            }

            r.matchScore = max(0, min(r.matchScore, 1.3))
            return r
        }
    }

    // MARK: - 선호도 매칭 점수 계산

    private func calculateMatchScore(recommendation: LeaveRecommendation, profile: UserProfile) -> Double {
        var score = 0.0

        let month = calendar.component(.month, from: recommendation.startDate)
        if !profile.preferredSeasons.isEmpty {
            for season in profile.preferredSeasons {
                if season.months.contains(month) {
                    score += 0.3
                    break
                }
            }
        } else {
            score += 0.1
        }

        // 선호 길이 일치 — 추천이 선호 기간에 맞을수록 강하게 가산
        switch profile.preferredDuration {
        case .short:
            if recommendation.totalDaysOff <= 3 { score += 0.45 }
            else if recommendation.totalDaysOff <= 4 { score += 0.2 }
            else { score -= 0.1 }   // 너무 길면 선호와 어긋남
        case .medium:
            if recommendation.totalDaysOff >= 4 && recommendation.totalDaysOff <= 5 { score += 0.45 }
            else if recommendation.totalDaysOff >= 3 && recommendation.totalDaysOff <= 6 { score += 0.2 }
        case .long:
            if recommendation.totalDaysOff >= 7 { score += 0.45 }
            else if recommendation.totalDaysOff >= 5 { score += 0.25 }
            else { score -= 0.1 }   // 짧으면 선호와 어긋남
        case .mixed:
            score += 0.15
        }

        if profile.preferLongWeekend && recommendation.tags.contains(Strings.bridgeDay) {
            score += 0.3
        }

        if profile.preferConsecutive && recommendation.totalDaysOff >= 5 {
            score += 0.2
        }

        if recommendation.efficiency >= 4 {
            score += 0.25
        } else if recommendation.efficiency >= 3 {
            score += 0.15
        } else if recommendation.efficiency >= 2 {
            score += 0.1
        }

        return min(score, 1.0)
    }
}
