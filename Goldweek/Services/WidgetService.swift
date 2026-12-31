//
//  WidgetService.swift
//  Goldweek
//
//  위젯 데이터 동기화 서비스
//

import Foundation
import WidgetKit
import SwiftData
import GoldweekCore

class WidgetService {
    static let shared = WidgetService()

    private let suiteName = "group.com.Ysoup.LeaveWise"

    private init() {
        logDebug("WidgetService 초기화", category: .widget)
    }

    /// 위젯 데이터 업데이트
    func updateWidgetData(
        profile: UserProfile,
        bonusLeaves: [BonusLeave],
        leaveRecords: [LeaveRecord]
    ) {
        logDebug("위젯 데이터 업데이트 시작", category: .widget)

        guard let defaults = UserDefaults(suiteName: suiteName) else {
            logError("App Group UserDefaults 접근 실패: \(suiteName)", category: .widget)
            return
        }

        // 올해 숫자와, 해가 바뀌는 날부터 쓸 새해 숫자 — 앱을 열지 않아도 위젯이 그날 새해 연차로 넘어간다
        let now = Date()
        let numbers = Self.numbers(on: now, profile: profile, bonusLeaves: bonusLeaves, leaveRecords: leaveRecords)
        let nextStart = Self.nextYearStart(after: now, yearStart: profile.yearStart)
        let nextNumbers = Self.numbers(on: nextStart, profile: profile, bonusLeaves: bonusLeaves, leaveRecords: leaveRecords)
        for (key, value) in numbers { defaults.set(value, forKey: key) }
        defaults.set(nextNumbers.merging(["start": nextStart.timeIntervalSince1970]) { a, _ in a }, forKey: "nextYear")
        let remaining = numbers["remainingLeave"] ?? 0
        logDebug("연차 정보 저장: \(numbers)", category: .widget)

        // 사용자 이름
        defaults.set(profile.name, forKey: "userName")

        // 다가오는 휴가
        let calendar = Calendar.app
        let today = calendar.startOfDay(for: Date())
        let upcomingLeave = leaveRecords
            .filter { $0.status == .planned && $0.startDate >= today }
            .sorted { $0.startDate < $1.startDate }
            .first

        // 다가오는 휴가 목록 — 위젯이 앱을 열지 않아도 날마다 D-day를 다시 세고,
        // 다음 휴가가 지나가면 그 다음 휴가로 넘어간다 (이탈리아 피드백 3차: 앱을 열어야만 D-day가 바뀌었다)
        let upcomingList = leaveRecords
            .filter { $0.status == .planned && $0.endDate >= today }
            .sorted { $0.startDate < $1.startDate }
            .prefix(20)
            .map { ["start": $0.startDate.timeIntervalSince1970,
                    "end": $0.endDate.timeIntervalSince1970,
                    "type": $0.type.rawValue,
                    "note": $0.note] as [String: Any] }
        defaults.set(Array(upcomingList), forKey: "upcomingLeaves")

        if let nextLeave = upcomingLeave {
            defaults.set(nextLeave.startDate, forKey: "nextLeaveDate")
            defaults.set(nextLeave.type.rawValue, forKey: "nextLeaveType")
            defaults.set(nextLeave.note, forKey: "nextLeaveNote")

            let daysUntil = calendar.dateComponents([.day], from: today, to: nextLeave.startDate).day ?? 0
            defaults.set(daysUntil, forKey: "daysUntilNextLeave")

            // 휴가 기간 (일수)
            let duration = calendar.dateComponents([.day], from: nextLeave.startDate, to: nextLeave.endDate).day ?? 0
            defaults.set(duration + 1, forKey: "nextLeaveDuration")

            logDebug("다가오는 휴가 저장: D-\(daysUntil), 기간: \(duration + 1)일", category: .widget)
        } else {
            defaults.removeObject(forKey: "nextLeaveDate")
            defaults.removeObject(forKey: "nextLeaveType")
            defaults.removeObject(forKey: "nextLeaveNote")
            defaults.set(-1, forKey: "daysUntilNextLeave")
            defaults.set(0, forKey: "nextLeaveDuration")
            logDebug("다가오는 휴가 없음", category: .widget)
        }

        // 갱신까지 남은 날은 위젯이 그날 기준으로 다시 센다
        defaults.set(calendar.dateComponents([.day], from: today, to: nextStart).day ?? 0, forKey: "remainingDaysUntilReset")
        defaults.set(profile.yearStartMonth, forKey: "yearStartMonth")
        defaults.set(profile.yearStartDay, forKey: "yearStartDay")

        // 즉시 디스크에 동기화
        defaults.synchronize()

        // 위젯 리로드 (visionOS 2 에는 위젯이 없다 — 위젯 확장은 iOS · Mac 에만 묶여 있다)
        #if !os(visionOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        logInfo("위젯 타임라인 리로드 요청 완료 - 잔여: \(remaining)일", category: .widget)
    }

    /// 그 날 다음에 연차가 새로 생기는 날
    static func nextYearStart(after date: Date, yearStart: YearStart) -> Date {
        LeaveUsageCalculator.fiscalYearStart(
            year: LeaveUsageCalculator.fiscalYear(for: date, startMonth: yearStart) + 1, startMonth: yearStart)
    }

    /// 그 날 위젯에 보일 연차 숫자 (키는 위젯이 읽는 이름) — 현황 카드와 같은 계산기를 쓴다
    static func numbers(on date: Date, profile: UserProfile, bonusLeaves: [BonusLeave],
                        leaveRecords: [LeaveRecord]) -> [String: Double] {
        let calendar = Calendar.app
        let yearStart = profile.yearStart
        let year = LeaveUsageCalculator.fiscalYear(for: date, startMonth: yearStart)
        let grant = profile.userType == .employee
            ? LeaveUsageCalculator.grant(year: year, fallback: profile.totalAnnualLeave, startMonth: yearStart)
            : profile.totalAnnualLeave
        let usage = LeaveUsageCalculator.summary(records: leaveRecords, bonuses: bonusLeaves, year: year,
                                                 startMonth: yearStart, annualGrant: grant, asOf: date)
        let total = usage.total(annualGrant: grant, includingBonus: false)

        // 소진 속도 (1.0 = 적정, <1.0 = 느림, >1.0 = 빠름)
        let start = LeaveUsageCalculator.fiscalYearStart(year: year, startMonth: yearStart)
        let end = nextYearStart(after: date, yearStart: yearStart)
        let totalDays = calendar.dateComponents([.day], from: start, to: end).day ?? 365
        let elapsedDays = calendar.dateComponents([.day], from: start, to: date).day ?? 0
        let elapsedRatio = min(1.0, max(0, Double(elapsedDays) / Double(totalDays)))
        let actualUsedRatio = total > 0 ? usage.annualCommitted / total : 0
        let burnRate = elapsedRatio > 0 ? actualUsedRatio / elapsedRatio : (actualUsedRatio > 0 ? 2.0 : 1.0)

        return ["remainingLeave": usage.remaining(annualGrant: grant, includingBonus: false),
                "totalLeave": total,
                "usedLeave": usage.annualCommitted,
                "bonusLeave": usage.remainingBonus,
                "elapsedRatio": elapsedRatio,
                "idealUsedRatio": elapsedRatio,
                "actualUsedRatio": actualUsedRatio,
                "burnRate": burnRate]
    }
}
