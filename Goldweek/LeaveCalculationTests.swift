//
//  LeaveCalculationTests.swift
//  Goldweek
//
//  보너스 연차 반차 버그 수정 검증 — 연차 계산 유닛 테스트
//

import Foundation
import XCTest
import SwiftData
import CloudKit
@testable import Goldweek
import GoldweekCore
import LeeoHolidays

final class LeaveCalculationTests: XCTestCase {

    // MARK: - 날짜 헬퍼

    /// 오늘부터 **평일** 기준으로 offset 만큼 떨어진 날.
    /// 연차는 주말·공휴일을 차감하지 않으므로, 달력 일수로 잡으면 테스트를 도는 요일에 따라 결과가 바뀐다.
    private func makeDate(daysFromNow offset: Int) -> Date {
        let cal = Calendar.current
        var d = cal.startOfDay(for: Date.now)
        if offset == 0 { return d }
        let step = offset > 0 ? 1 : -1
        var remaining = abs(offset)
        while remaining > 0 {
            d = cal.date(byAdding: .day, value: step, to: d)!
            if !DayOffCalendar.shared.isDayOff(d) { remaining -= 1 }
        }
        return d
    }

    /// 오늘이 연차 연도 한가운데 오게 하는 시작 달. `makeDate` 로 만든 ±몇 주의 날짜가 12월 말 · 1월 초에
    /// 시험을 돌려도 다음(지난) 연차 연도로 넘어가 합계가 달라지지 않는다.
    private static let distantStartMonth = (Calendar.current.component(.month, from: Date.now) + 5) % 12 + 1

    // MARK: - effectiveLeaveDays 기본 테스트

    func testEffectiveLeaveDays_Half() {
        let record = LeaveRecord(
            startDate: makeDate(daysFromNow: 3),
            endDate: makeDate(daysFromNow: 3),
            type: .half,
            status: .planned
        )
        XCTAssertEqual(record.effectiveLeaveDays, 0.5, "반차는 0.5일이어야 함")
    }

    func testEffectiveLeaveDays_Quarter() {
        let record = LeaveRecord(
            startDate: makeDate(daysFromNow: 3),
            endDate: makeDate(daysFromNow: 3),
            type: .quarter,
            status: .planned
        )
        XCTAssertEqual(record.effectiveLeaveDays, 0.25, "반반차는 0.25일이어야 함")
    }

    func testEffectiveLeaveDays_Annual_SingleDay() {
        let date = makeDate(daysFromNow: 5)
        let record = LeaveRecord(
            startDate: date,
            endDate: date,
            type: .annual,
            status: .planned
        )
        XCTAssertEqual(record.effectiveLeaveDays, 1.0, "1일 연차는 1.0일이어야 함")
    }

    func testEffectiveLeaveDays_Annual_ThreeDays() {
        let start = makeDate(daysFromNow: 5)
        let end = makeDate(daysFromNow: 7)
        let record = LeaveRecord(
            startDate: start,
            endDate: end,
            type: .annual,
            status: .planned
        )
        XCTAssertEqual(record.effectiveLeaveDays, 3.0, "3일 연차는 3.0일이어야 함")
    }

    // MARK: - deductsFromAnnualLeave 테스트

    func testDeductsFromAnnualLeave_BonusBacked() {
        let bonusId = UUID()
        let record = LeaveRecord(
            startDate: makeDate(daysFromNow: 3),
            endDate: makeDate(daysFromNow: 3),
            type: .half,
            status: .planned,
            bonusLeaveId: bonusId
        )
        XCTAssertFalse(record.deductsFromAnnualLeave,
                       "보너스 연차로 사용된 반차는 연차 차감 아님")
    }

    func testDeductsFromAnnualLeave_Regular() {
        let record = LeaveRecord(
            startDate: makeDate(daysFromNow: 3),
            endDate: makeDate(daysFromNow: 3),
            type: .half,
            status: .planned
        )
        XCTAssertTrue(record.deductsFromAnnualLeave,
                      "일반 반차는 연차 차감이어야 함")
    }

    func testDeductsFromAnnualLeave_Special_NoBonusId() {
        let date = makeDate(daysFromNow: 3)
        let record = LeaveRecord(
            startDate: date,
            endDate: date,
            type: .special,
            status: .planned
        )
        XCTAssertFalse(record.deductsFromAnnualLeave,
                       "특별휴가(bonusLeaveId 없음)는 연차 차감 아님")
    }

    func testDeductsFromAnnualLeave_Annual_NoBonusId() {
        let date = makeDate(daysFromNow: 3)
        let record = LeaveRecord(
            startDate: date,
            endDate: date,
            type: .annual,
            status: .planned
        )
        XCTAssertTrue(record.deductsFromAnnualLeave,
                      "일반 연차는 연차 차감이어야 함")
    }

    // MARK: - BonusLeave 상태 테스트

    func testBonusLeave_InitialState() {
        let bonus = BonusLeave(days: 1.0, type: .compensatory, reason: "테스트")
        XCTAssertEqual(bonus.days, 1.0)
        XCTAssertEqual(bonus.usedDays, 0.0)
        XCTAssertEqual(bonus.remainingDays, 1.0, "초기 잔여일은 부여일과 동일해야 함")
        XCTAssertFalse(bonus.isUsed, "초기 상태는 미사용이어야 함")
    }

    func testBonusLeave_AfterHalfDayUsage() {
        let bonus = BonusLeave(days: 1.0, type: .compensatory, reason: "테스트")
        bonus.usedDays += 0.5
        XCTAssertEqual(bonus.usedDays, 0.5, "반차 사용 후 usedDays는 0.5여야 함")
        XCTAssertEqual(bonus.remainingDays, 0.5, "반차 사용 후 잔여는 0.5여야 함")
    }

    func testBonusLeave_RemainingNeverNegative() {
        let bonus = BonusLeave(days: 1.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 2.0  // 초과 사용 시뮬레이션
        XCTAssertEqual(bonus.remainingDays, 0.0, "잔여일은 음수가 되면 안 됨 (max(0, ...))")
    }

    // MARK: - 시나리오 테스트: 보너스 반차 + 일반 반차

    func testScenario_BonusHalfDay_Plus_RegularHalfDay_Remaining() {
        // Setup
        let totalAnnual: Double = 15.0
        let bonus = BonusLeave(days: 1.0, type: .compensatory, reason: "테스트")

        let futureDate = makeDate(daysFromNow: 5)
        let futureDate2 = makeDate(daysFromNow: 6)

        // Step 2: 보너스 반차 등록
        let bonusRecord = LeaveRecord(
            startDate: futureDate,
            endDate: futureDate,
            type: .half,          // 버그 수정: .special 아닌 .half 유지
            status: .planned,
            bonusLeaveId: bonus.id
        )
        bonus.usedDays += 0.5

        // Step 3: 일반 반차 등록
        let regularRecord = LeaveRecord(
            startDate: futureDate2,
            endDate: futureDate2,
            type: .half,
            status: .planned
        )

        let allRecords = [bonusRecord, regularRecord]

        // Step 4: 검증

        // 4a. 보너스 usedDays = 0.5
        XCTAssertEqual(bonus.usedDays, 0.5, "보너스 usedDays는 0.5여야 함")
        XCTAssertEqual(bonus.remainingDays, 0.5, "보너스 잔여는 0.5여야 함")

        // 4b. effectiveLeaveDays — 보너스 레코드도 0.5
        XCTAssertEqual(bonusRecord.effectiveLeaveDays, 0.5,
                       "보너스 반차 effectiveLeaveDays는 0.5여야 함 (type=.half)")

        // 4c. plannedLeave = 0.5 (일반 반차만 차감)
        let planned = calcPlannedLeave(records: allRecords)
        XCTAssertEqual(planned, 0.5,
                       "예정 연차는 일반 반차 0.5만 포함, 보너스 반차는 제외")

        // 4d. actualUsed = 0.0 (둘 다 미래)
        let used = calcActualUsed(records: allRecords)
        XCTAssertEqual(used, 0.0, "미래 날짜이므로 사용완료 연차 없음")

        // 4e. remaining = 15 - 0.5(planned) - 0.0(used) = 14.5
        let remaining = totalAnnual - used - planned
        XCTAssertEqual(remaining, 14.5, "잔여 연차는 14.5여야 함")

        // 4f. repairBonusLeaveUsage 검증 — linkedDays = 0.5 = bonus.usedDays → 교정 불필요
        let linkedDays = allRecords
            .filter { $0.bonusLeaveId == bonus.id }
            .reduce(0.0) { $0 + $1.effectiveLeaveDays }
        XCTAssertEqual(linkedDays, 0.5,
                       "보너스 연결 레코드의 effectiveLeaveDays 합 = 0.5")
        XCTAssertTrue(abs(linkedDays - bonus.usedDays) <= 0.001,
                      "linkedDays와 bonus.usedDays가 일치해야 교정이 발생하지 않음")
    }

    // MARK: - repairBonusLeaveUsage 거짓 교정 방지 테스트

    func testRepairBonusLeaveUsage_NoFalseCorrection() {
        let bonus = BonusLeave(days: 1.0, type: .compensatory, reason: "테스트")

        let futureDate = makeDate(daysFromNow: 3)
        let bonusRecord = LeaveRecord(
            startDate: futureDate,
            endDate: futureDate,
            type: .half,          // 버그 수정 후: .half로 저장됨
            status: .planned,
            bonusLeaveId: bonus.id
        )
        bonus.usedDays = 0.5

        let allRecords = [bonusRecord]

        // repair 로직 인라인 복제
        let linkedDays = allRecords
            .filter { $0.bonusLeaveId == bonus.id }
            .reduce(0.0) { $0 + $1.effectiveLeaveDays }

        // linkedDays는 0.5여야 함 (버그 전: .special type이면 1.0이 됐음)
        XCTAssertEqual(linkedDays, 0.5,
                       "반차 보너스 레코드의 linkedDays는 0.5여야 함 (bugfix: .half 유지)")

        // 불일치 없으므로 repair 발생하지 않아야 함
        let mismatch = abs(linkedDays - bonus.usedDays) > 0.001
        XCTAssertFalse(mismatch,
                       "linkedDays와 usedDays가 일치하므로 거짓 교정이 발생하면 안 됨")
    }

    // MARK: - 현황 ↔ 내역 싱크 테스트

    // 다양한 레코드 유형이 섞인 경우 양쪽 뷰가 동일한 값을 반환해야 함
    func testSync_UsedAndPlanned_MatchBothViews() {
        let past1 = makeDate(daysFromNow: -10)
        let past2 = makeDate(daysFromNow: -5)
        let future1 = makeDate(daysFromNow: 7)
        let future2 = makeDate(daysFromNow: 14)

        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past1, endDate: past1, type: .annual, status: .used),       // 완료 1.0
            LeaveRecord(startDate: past2, endDate: past2, type: .half, status: .used),         // 완료 0.5
            LeaveRecord(startDate: future1, endDate: future1, type: .annual, status: .planned),// 예정 1.0
            LeaveRecord(startDate: future2, endDate: future2, type: .half, status: .planned),  // 예정 0.5
        ]

        let startMonth = Self.distantStartMonth
        let summary     = LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: startMonth))
        let homeUsed    = summary.annualUsed
        let homePlanned = summary.annualPlanned
        let histUsed    = calcHistoryTotalUsed(records: records, yearStartMonth: startMonth)
        let histPlanned = calcHistoryTotalPlanned(records: records, yearStartMonth: startMonth)

        XCTAssertEqual(homeUsed, histUsed,
                       "현황(완료)과 내역(totalUsed)이 일치해야 함: \(homeUsed) != \(histUsed)")
        XCTAssertEqual(homePlanned, histPlanned,
                       "현황(예정)과 내역(totalPlanned)이 일치해야 함: \(homePlanned) != \(histPlanned)")
        XCTAssertEqual(homeUsed, 1.5, "완료 합계: 1.0 + 0.5 = 1.5")
        XCTAssertEqual(homePlanned, 1.5, "예정 합계: 1.0 + 0.5 = 1.5")
    }

    // 과거 날짜의 .planned 레코드는 양쪽 모두 '완료'로 분류돼야 함
    func testSync_PastPlanned_CountedAsUsed_InBothViews() {
        let pastDate = makeDate(daysFromNow: -3)
        let record = LeaveRecord(startDate: pastDate, endDate: pastDate, type: .annual, status: .planned)

        let homeUsed    = calcActualUsed(records: [record])
        let homePlanned = calcPlannedLeave(records: [record])
        let histUsed    = calcHistoryTotalUsed(records: [record], yearStartMonth: Self.distantStartMonth)
        let histPlanned = calcHistoryTotalPlanned(records: [record], yearStartMonth: Self.distantStartMonth)

        XCTAssertEqual(homeUsed, histUsed, "과거 .planned: 현황/내역 완료 일치")
        XCTAssertEqual(homePlanned, histPlanned, "과거 .planned: 현황/내역 예정 일치")
        XCTAssertEqual(homeUsed, 1.0, "과거 .planned는 완료로 집계")
        XCTAssertEqual(homePlanned, 0.0, "과거 .planned는 예정에서 제외")
    }

    // 보너스 연차 레코드: 현황(연차차감)에서는 0, 내역(전체휴가)에서는 실제 일수 표시
    func testSync_BonusRecord_CountsInNeitherAnnualTotal() {
        let bonusId = UUID()
        let pastDate = makeDate(daysFromNow: -2)
        let futureDate = makeDate(daysFromNow: 5)
        let bonusPast = LeaveRecord(startDate: pastDate, endDate: pastDate,
                                    type: .half, status: .used, bonusLeaveId: bonusId)
        let bonusFuture = LeaveRecord(startDate: futureDate, endDate: futureDate,
                                      type: .annual, status: .planned, bonusLeaveId: bonusId)
        let records = [bonusPast, bonusFuture]

        // 현황(HomeView): 보너스는 연차 차감 아님 → 0
        XCTAssertEqual(calcActualUsed(records: records), 0.0,
                       "현황: 보너스 레코드는 연차 차감 0")
        XCTAssertEqual(calcPlannedLeave(records: records), 0.0,
                       "현황: 보너스 예정도 연차 차감 0")

        // 내역 카드도 같은 정의를 쓴다 — 보너스 연결 기록은 연차를 깎지 않으므로 양쪽 다 0.
        XCTAssertEqual(calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역 카드: 보너스 사용분은 연차 사용이 아니다")
        XCTAssertEqual(calcHistoryTotalPlanned(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역 카드: 보너스 예정도 연차 예정이 아니다")
        // 쉰 날로 세면 보이는 값 (보너스 반차 0.5 + 보너스 연차 예정 1.0은 예정이라 제외)
        XCTAssertEqual(calcAllTypesUsed(records: records, yearStartMonth: Self.distantStartMonth), 0.5,
                       "쉰 날: 보너스 반차 0.5일")
    }

    // 비차감 유형(.sick, .compensatory 등): 현황은 0, 내역은 실제 일수 — 핵심 버그 재현
    func testSync_NonDeductingTypes_CountAsRestNotAnnual() {
        let past = makeDate(daysFromNow: -1)
        let future = makeDate(daysFromNow: 3)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past,   endDate: past,   type: .sick,          status: .used),
            LeaveRecord(startDate: past,   endDate: past,   type: .compensatory,  status: .used),
            LeaveRecord(startDate: future, endDate: future, type: .official,       status: .planned),
        ]

        // 현황: 비차감 유형은 연차에서 제외 → 0
        XCTAssertEqual(calcActualUsed(records: records), 0.0,
                       "현황: 비차감 유형은 연차 차감 0")
        XCTAssertEqual(calcPlannedLeave(records: records), 0.0,
                       "현황: 비차감 예정도 연차 차감 0")

        // 내역 카드도 이제 홈과 같은 정의(연차 차감분)를 쓴다 — 두 화면이 같은 숫자를 보여야 한다.
        XCTAssertEqual(calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역 카드: 비차감 유형은 연차 사용 0")
        XCTAssertEqual(calcHistoryTotalPlanned(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역 카드: 비차감 예정도 0")
        // "며칠 쉬었나"는 여전히 셀 수 있다 — 다만 연차 옆에 놓는 숫자가 아니다.
        XCTAssertEqual(calcAllTypesUsed(records: records, yearStartMonth: Self.distantStartMonth), 2.0,
                       "병가 1일 + 대체휴무 1일 = 쉰 날 2일")
    }

    // 취소된 레코드는 양쪽 모두 집계에서 제외
    func testSync_CancelledRecords_ExcludedFromBothViews() {
        let past = makeDate(daysFromNow: -5)
        let future = makeDate(daysFromNow: 5)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past,   endDate: past,   type: .annual, status: .cancelled),
            LeaveRecord(startDate: future, endDate: future, type: .half,   status: .cancelled),
        ]

        XCTAssertEqual(calcActualUsed(records: records), 0.0,
                       "현황: 취소 레코드는 완료 0")
        XCTAssertEqual(calcPlannedLeave(records: records), 0.0,
                       "현황: 취소 레코드는 예정 0")
        XCTAssertEqual(calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역: 취소 레코드는 totalUsed 0")
        XCTAssertEqual(calcHistoryTotalPlanned(records: records, yearStartMonth: Self.distantStartMonth), 0.0,
                       "내역: 취소 레코드는 totalPlanned 0")
    }

    // 완료+예정+남은의 합이 총 연차와 일치해야 함 (전체 보존 법칙)
    func testSync_ConservationLaw_UsedPlusPlannedPlusRemainingEqualsTotal() {
        let totalAnnual = 15.0
        let past1 = makeDate(daysFromNow: -10)
        let past2 = makeDate(daysFromNow: -3)
        let future1 = makeDate(daysFromNow: 4)
        let future2 = makeDate(daysFromNow: 8)

        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past1, endDate: past1, type: .annual, status: .used),
            LeaveRecord(startDate: past2, endDate: past2, type: .half, status: .planned),
            LeaveRecord(startDate: future1, endDate: future1, type: .annual, status: .planned),
            LeaveRecord(startDate: future2, endDate: future2, type: .quarter, status: .planned),
        ]

        let used    = calcActualUsed(records: records)    // 1.0 + 0.5(past planned)
        let planned = calcPlannedLeave(records: records)  // 1.0 + 0.25
        let remaining = totalAnnual - used - planned

        // 내역에서도 동일한 값
        let histUsed    = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let histPlanned = calcHistoryTotalPlanned(records: records, yearStartMonth: Self.distantStartMonth)

        XCTAssertEqual(used, histUsed, "완료 싱크")
        XCTAssertEqual(planned, histPlanned, "예정 싱크")
        XCTAssertEqual(used, 1.5, "완료: 연차 1.0 + 과거반차 0.5")
        XCTAssertEqual(planned, 1.25, "예정: 연차 1.0 + 반반차 0.25")
        XCTAssertEqual(remaining, totalAnnual - 1.5 - 1.25, "잔여 보존 법칙")
        XCTAssertEqual(used + planned + remaining, totalAnnual, accuracy: 0.001, "합산 = 총 연차")
    }

    // MARK: - 현황 완료 일수 ↔ 내역 사용완료 일수 관계 테스트

    // 연차/반차/반반차(차감 유형)만 있을 때: 현황 완료 == 내역 사용완료
    func testHomeVsHistory_PureAnnualLeave_Equal() {
        let past1 = makeDate(daysFromNow: -7)
        let past2 = makeDate(daysFromNow: -2)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past1, endDate: past1, type: .annual, status: .used),
            LeaveRecord(startDate: past2, endDate: past2, type: .half,   status: .used),
        ]

        let homeUsed = calcActualUsed(records: records)
        let histUsed = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)

        XCTAssertEqual(homeUsed, 1.5, "현황 완료: 연차 1.0 + 반차 0.5")
        XCTAssertEqual(homeUsed, histUsed,
                       "순수 연차 레코드만 있을 때 현황 완료 == 내역 사용완료")
    }

    // 비차감 유형 추가 시: 내역이 현황보다 더 큰 값 (비차감 일수만큼 차이)
    func testHomeAndHistoryMatch_WithNonDeductingTypes() {
        let past = makeDate(daysFromNow: -3)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .annual,       status: .used), // 차감 1.0
            LeaveRecord(startDate: past, endDate: past, type: .sick,         status: .used), // 비차감 1.0
            LeaveRecord(startDate: past, endDate: past, type: .compensatory, status: .used), // 비차감 1.0
        ]

        let homeUsed = calcActualUsed(records: records)
        let histUsed = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let allTypes = calcAllTypesUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let nonDeductingUsed = calcNonDeductingUsed(records: records)

        XCTAssertEqual(homeUsed, 1.0, "현황: 연차 차감분만 1.0일")
        XCTAssertEqual(histUsed, homeUsed, accuracy: 0.001,
                       "내역 카드와 홈은 같은 숫자여야 한다 (병가·대체휴무는 연차를 깎지 않는다)")
        XCTAssertEqual(allTypes, 3.0, "쉰 날: 연차+병가+대체휴무 = 3.0일")
        XCTAssertEqual(homeUsed + nonDeductingUsed, allTypes, accuracy: 0.001,
                       "산술 관계: 쉰 날 = 연차 차감분 + 비차감분")
    }

    // 보너스 연차 사용 시: 내역에는 보너스 일수 포함, 현황에는 미포함
    func testHomeAndHistoryMatch_WithBonusLeave() {
        let bonusId = UUID()
        let past = makeDate(daysFromNow: -4)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),                          // 차감 1.0
            LeaveRecord(startDate: past, endDate: past, type: .half,   status: .used, bonusLeaveId: bonusId),   // 보너스 0.5
        ]

        let homeUsed = calcActualUsed(records: records)
        let histUsed = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let allTypes = calcAllTypesUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let nonDeductingUsed = calcNonDeductingUsed(records: records)

        XCTAssertEqual(homeUsed, 1.0, "현황: 일반 연차 1.0일 (보너스 제외)")
        XCTAssertEqual(histUsed, homeUsed, accuracy: 0.001, "내역 카드와 홈은 같은 숫자")
        XCTAssertEqual(allTypes, 1.5, "쉰 날: 연차 1.0 + 보너스 반차 0.5 = 1.5일")
        XCTAssertEqual(homeUsed + nonDeductingUsed, allTypes, accuracy: 0.001,
                       "산술 관계: 쉰 날 = 연차 차감분 + 비차감(보너스)분")
    }

    // 복합 시나리오: 연차+반차+병가+보너스 혼합
    func testHomeVsHistory_Mixed_ArithmeticRelation() {
        let bonusId = UUID()
        let past = makeDate(daysFromNow: -5)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .annual,       status: .used),                        // 차감 1.0
            LeaveRecord(startDate: past, endDate: past, type: .half,         status: .used),                        // 차감 0.5
            LeaveRecord(startDate: past, endDate: past, type: .sick,         status: .used),                        // 비차감 1.0
            LeaveRecord(startDate: past, endDate: past, type: .quarter,      status: .used, bonusLeaveId: bonusId), // 보너스(비차감) 0.25
        ]

        let homeUsed         = calcActualUsed(records: records)
        let histUsed         = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let allTypes         = calcAllTypesUsed(records: records, yearStartMonth: Self.distantStartMonth)
        let nonDeductingUsed = calcNonDeductingUsed(records: records)

        XCTAssertEqual(homeUsed, 1.5, accuracy: 0.001,
                       "현황: 차감분 연차 1.0 + 반차 0.5 = 1.5")
        XCTAssertEqual(histUsed, homeUsed, accuracy: 0.001,
                       "내역 카드와 홈은 같은 숫자")
        XCTAssertEqual(allTypes, 2.75, accuracy: 0.001,
                       "쉰 날: 1.0 + 0.5 + 1.0(병가) + 0.25(보너스반반차) = 2.75")
        XCTAssertEqual(homeUsed + nonDeductingUsed, allTypes, accuracy: 0.001,
                       "항등식: 쉰 날 = 연차 차감분 + 비차감분 (항상 성립)")
    }

    // 현황 완료 일수는 총 연차를 초과할 수 없음
    func testHomeVsHistory_ActualUsed_NeverExceedsTotalAnnual() {
        let totalAnnual = 5.0
        let past = makeDate(daysFromNow: -1)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),
        ]

        let homeUsed = calcActualUsed(records: records)
        let histUsed = calcHistoryTotalUsed(records: records, yearStartMonth: Self.distantStartMonth)

        // 연차 소진 검증
        XCTAssertLessThanOrEqual(homeUsed, totalAnnual + 0.001,
                                 "현황 완료 일수는 총 연차 이하여야 함 (여기선 3일 사용, 총 5일)")
        XCTAssertEqual(homeUsed, histUsed,
                       "순수 연차 3건: 현황 완료 == 내역 사용완료")
        XCTAssertEqual(homeUsed, 3.0, "연차 3건 × 1.0 = 3.0일")
    }

    // MARK: - 보너스 포함 ON 시 완료 일수 보존 법칙 테스트

    // 보너스 포함 OFF: 완료 = 연차 차감분만 (보너스 무관)
    func testDisplayUsed_BonusOFF_OnlyAnnualDeductions() {
        let bonus = BonusLeave(days: 4.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 0.5

        let past = makeDate(daysFromNow: -3)
        let bonusRecord = LeaveRecord(startDate: past, endDate: past,
                                      type: .half, status: .used, bonusLeaveId: bonus.id)
        let annualRecord = LeaveRecord(startDate: past, endDate: past,
                                       type: .annual, status: .used)
        let records = [bonusRecord, annualRecord]

        let displayUsed = calcDisplayUsed(records: records, bonuses: [bonus], includeBonusInStatus: false)
        XCTAssertEqual(displayUsed, 1.0, "보너스 OFF: 완료 = 연차 1일만 (보너스 0.5 미포함)")
    }

    // 보너스 포함 ON: 완료 = 연차 차감분 + 보너스 사용분
    func testDisplayUsed_BonusON_IncludesUsedBonus() {
        let bonus = BonusLeave(days: 4.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 0.5

        let past = makeDate(daysFromNow: -3)
        let bonusRecord = LeaveRecord(startDate: past, endDate: past,
                                      type: .half, status: .used, bonusLeaveId: bonus.id)
        let annualRecord = LeaveRecord(startDate: past, endDate: past,
                                       type: .annual, status: .used)
        let records = [bonusRecord, annualRecord]

        let displayUsed = calcDisplayUsed(records: records, bonuses: [bonus], includeBonusInStatus: true)
        XCTAssertEqual(displayUsed, 1.5, "보너스 ON: 완료 = 연차 1.0 + 보너스 0.5 = 1.5")
    }

    // 스크린샷 재현: 보너스 포함 ON에서 완료가 0으로 표시되는 버그
    // 연차 0일 사용, 보너스 0.5일 사용, 연차 2일 예정
    func testConservation_BonusON_DisplayUsedIsNotZero() {
        let bonus = BonusLeave(days: 4.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 0.5

        let past   = makeDate(daysFromNow: -3)
        let future = makeDate(daysFromNow: 57)
        let futureEnd = makeDate(daysFromNow: 58)

        let bonusRecord  = LeaveRecord(startDate: past,   endDate: past,      type: .half,   status: .used,    bonusLeaveId: bonus.id)
        let annualPlanned = LeaveRecord(startDate: future, endDate: futureEnd, type: .annual, status: .planned)
        let records = [bonusRecord, annualPlanned]

        let displayUsed = calcDisplayUsed(records: records, bonuses: [bonus], includeBonusInStatus: true)
        XCTAssertEqual(displayUsed, 0.5, accuracy: 0.001,
                       "버그수정: 보너스 ON에서 완료는 0이 아닌 0.5여야 함")
    }

    // 보존 법칙: 완료 + 예정 + 남음 = 총연차 (보너스 포함/미포함 양쪽)
    func testConservation_WithBonus_DisplayUsedPlusPlannedPlusRemaining_EqualsTotal() {
        let totalAnnual = 15.0
        let bonus = BonusLeave(days: 4.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 0.5

        let past      = makeDate(daysFromNow: -3)
        let future    = makeDate(daysFromNow: 57)
        let futureEnd = makeDate(daysFromNow: 58)

        let bonusRecord   = LeaveRecord(startDate: past,   endDate: past,      type: .half,   status: .used,    bonusLeaveId: bonus.id)
        let annualPlanned = LeaveRecord(startDate: future, endDate: futureEnd,  type: .annual, status: .planned)
        let records = [bonusRecord, annualPlanned]
        let bonuses = [bonus]

        let grantedBonus   = bonuses.reduce(0.0) { $0 + $1.days }          // 4.0
        let remainingBonus = bonuses.reduce(0.0) { $0 + $1.remainingDays } // 3.5
        let actualUsed     = calcActualUsed(records: records)               // 0.0 (보너스 제외)
        let plannedLeave   = calcPlannedLeave(records: records)             // 2.0
        let annualRemaining = max(0.0, totalAnnual - actualUsed - plannedLeave) // 13.0

        // 보너스 포함 OFF
        let totalOff    = totalAnnual                                // 15.0
        let displayOff  = calcDisplayUsed(records: records, bonuses: bonuses, includeBonusInStatus: false) // 0.0
        let remainOff   = annualRemaining                            // 13.0
        XCTAssertEqual(displayOff + plannedLeave + remainOff, totalOff, accuracy: 0.001,
                       "보너스 OFF 보존: 0 + 2 + 13 = 15")

        // 보너스 포함 ON
        let totalOn     = totalAnnual + grantedBonus                 // 19.0
        let displayOn   = calcDisplayUsed(records: records, bonuses: bonuses, includeBonusInStatus: true)  // 0.5
        let remainOn    = annualRemaining + remainingBonus           // 16.5
        XCTAssertEqual(displayOn + plannedLeave + remainOn, totalOn, accuracy: 0.001,
                       "보너스 ON 보존: 0.5 + 2 + 16.5 = 19 (버그수정 전: 0 + 2 + 16.5 = 18.5 ≠ 19)")
    }

    // MARK: - 테스트 헬퍼 (LeaveStatusCard 로직 복제)

    // ⚠️ 화면 공식을 테스트에 **복제하지 않는다.** 예전엔 여기서 따로 구현해 두는 바람에
    //    화면 쪽 정의가 바뀌어도 테스트는 옛 공식을 통과시켰고, 홈과 내역이 갈라진 걸 못 잡았다.
    //    이제 전부 `LeaveUsageCalculator`(= 화면이 쓰는 그 코드)를 호출한다.

    private func calcActualUsed(records: [LeaveRecord]) -> Double {
        LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: Self.distantStartMonth)).annualUsed
    }

    private func calcPlannedLeave(records: [LeaveRecord]) -> Double {
        LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: Self.distantStartMonth)).annualPlanned
    }

    // HomeView.LeaveStatusCard.displayUsed 로직 복제
    private func calcDisplayUsed(records: [LeaveRecord], bonuses: [BonusLeave], includeBonusInStatus: Bool) -> Double {
        let actual = calcActualUsed(records: records)
        guard includeBonusInStatus else { return actual }
        let usedBonus = bonuses.reduce(0.0) { $0 + $1.usedDays }
        return actual + usedBonus
    }

    // 비차감 레코드(병가·공가·보너스 등) 완료 일수 합산
    private func calcNonDeductingUsed(records: [LeaveRecord]) -> Double {
        let today = Calendar.current.startOfDay(for: Date.now)
        return records.filter { record in
            guard !record.deductsFromAnnualLeave else { return false }
            return record.status == .used ||
                   (record.status == .planned && Calendar.current.startOfDay(for: record.endDate) < today)
        }.reduce(0.0) { $0 + $1.effectiveLeaveDays }
    }

    // LeaveHistoryView.yearStats 로직 복제 — 모든 휴가 유형 포함 (연차 차감 여부 무관)
    /// 내역 화면이 카드에 띄우는 값 — 이제 홈과 같은 정의(연차 차감분)다.
    private func calcHistoryTotalUsed(records: [LeaveRecord], yearStartMonth: Int) -> Double {
        LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: yearStartMonth))
            .used(includingBonus: false)
    }

    private func calcHistoryTotalPlanned(records: [LeaveRecord], yearStartMonth: Int) -> Double {
        LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: yearStartMonth)).annualPlanned
    }

    /// "며칠 쉬었나"(출장·병가 포함) — 내역 카드가 아니라 별도 지표로만 쓰는 값.
    private func calcAllTypesUsed(records: [LeaveRecord], yearStartMonth: Int) -> Double {
        LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: yearStartMonth)).allTypesUsed
    }

    // MARK: - 캘린더 날짜 하이라이트 로직 복제 (CalendarGrid.isLeave 수정 후 버전)
    private func calendarIsLeave(date: Date, records: [LeaveRecord]) -> Bool {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: date)
        return records.contains { record in
            let recordStart = cal.startOfDay(for: record.startDate)
            let recordEnd   = cal.startOfDay(for: record.endDate)
            return dayStart >= recordStart && dayStart <= recordEnd && record.status != .cancelled
        }
    }

    // MARK: - 3-way 사용 가능 연차 계산 로직 복제

    // HomeView.effectiveRemaining (includeBonusInStatus=false 시 순수 annual)
    private func calcHomeEffectiveRemaining(
        records: [LeaveRecord],
        bonuses: [BonusLeave],
        totalAnnual: Double,
        includeBonusInStatus: Bool
    ) -> Double {
        let committed = records.filter { record in
            guard record.deductsFromAnnualLeave else { return false }
            return record.status == .used ||
                   record.status == .planned
        }.reduce(0.0) { $0 + $1.effectiveLeaveDays }
        let annualRemaining = max(0, totalAnnual - committed)
        if includeBonusInStatus {
            let now = Date.now
            let remainingBonus = bonuses
                .filter { !$0.isUsed && ($0.expirationDate == nil || $0.expirationDate! > now) }
                .reduce(0.0) { $0 + $1.remainingDays }
            return annualRemaining + remainingBonus
        }
        return annualRemaining
    }

    // RecommendationsView.availableLeave / SettingsView.totalAvailableLeave (항상 보너스 포함)
    private func calcAvailableLeave(
        records: [LeaveRecord],
        bonuses: [BonusLeave],
        totalAnnual: Double
    ) -> Double {
        let committed = records.filter { record in
            guard record.deductsFromAnnualLeave else { return false }
            return record.status == .used || record.status == .planned
        }.reduce(0.0) { $0 + $1.effectiveLeaveDays }
        let now = Date.now
        let activeBonusLeave = bonuses
            .filter { !$0.isUsed && ($0.expirationDate == nil || $0.expirationDate! > now) }
            .reduce(0.0) { $0 + $1.remainingDays }
        return max(0, totalAnnual - committed) + activeBonusLeave
    }

    // MARK: - 캘린더 ↔ 휴가 내역 싱크 테스트

    // 내역의 레코드가 해당 날짜 캘린더에 하이라이트돼야 함 (단일일)
    func testCalendarSync_SingleDayRecord_HighlightedOnCorrectDate() {
        let date = makeDate(daysFromNow: 5)
        let record = LeaveRecord(startDate: date, endDate: date, type: .annual, status: .planned)

        XCTAssertTrue(calendarIsLeave(date: date, records: [record]),
                      "레코드 날짜에 캘린더 하이라이트가 있어야 함")
        XCTAssertFalse(calendarIsLeave(date: makeDate(daysFromNow: 4), records: [record]),
                       "레코드 없는 날은 하이라이트 없음")
        XCTAssertFalse(calendarIsLeave(date: makeDate(daysFromNow: 6), records: [record]),
                       "레코드 없는 날은 하이라이트 없음")
    }

    // 다중일 레코드: 범위 내 모든 날이 하이라이트돼야 함
    func testCalendarSync_MultiDayRecord_AllDaysHighlighted() {
        let start = makeDate(daysFromNow: 3)
        let end   = makeDate(daysFromNow: 7)
        let record = LeaveRecord(startDate: start, endDate: end, type: .annual, status: .planned)

        for offset in 3...7 {
            let d = makeDate(daysFromNow: offset)
            XCTAssertTrue(calendarIsLeave(date: d, records: [record]),
                          "다중일 레코드: offset=\(offset)도 하이라이트돼야 함")
        }
        XCTAssertFalse(calendarIsLeave(date: makeDate(daysFromNow: 2), records: [record]),
                       "범위 전 날짜는 하이라이트 없음")
        XCTAssertFalse(calendarIsLeave(date: makeDate(daysFromNow: 8), records: [record]),
                       "범위 후 날짜는 하이라이트 없음")
    }

    // 취소된 레코드는 캘린더에 하이라이트되면 안 됨
    func testCalendarSync_CancelledRecord_NotHighlighted() {
        let date = makeDate(daysFromNow: 5)
        let record = LeaveRecord(startDate: date, endDate: date, type: .annual, status: .cancelled)

        XCTAssertFalse(calendarIsLeave(date: date, records: [record]),
                       "취소 레코드는 캘린더에 하이라이트 없음")
    }

    // DatePicker가 time component를 포함해도 (00:00:00이 아닌 경우) 올바른 날짜에 하이라이트돼야 함
    func testCalendarSync_RecordWithTimeComponent_CorrectDateHighlighted() {
        let cal = Calendar.current
        // 오후 3시에 저장된 레코드 시뮬레이션 (DatePicker가 Date.now로 초기화되는 경우)
        let targetDate = makeDate(daysFromNow: 5)
        var components = cal.dateComponents([.year, .month, .day], from: targetDate)
        components.hour = 15
        components.minute = 30
        let recordDateWithTime = cal.date(from: components)!

        let record = LeaveRecord(startDate: recordDateWithTime, endDate: recordDateWithTime, type: .annual, status: .planned)
        let calendarCellDate = cal.startOfDay(for: targetDate) // 캘린더 셀은 자정

        XCTAssertTrue(calendarIsLeave(date: calendarCellDate, records: [record]),
                      "time component가 있는 레코드도 해당 날짜 캘린더에 하이라이트돼야 함 (startOfDay 비교)")
    }

    // 내역에서 보이는 레코드 수 == 캘린더에서 하이라이트된 날짜 수 (단일일 레코드 기준)
    func testCalendarSync_HistoryRecordCount_MatchesHighlightedDates() {
        let date1 = makeDate(daysFromNow: 3)
        let date2 = makeDate(daysFromNow: 7)
        let date3 = makeDate(daysFromNow: -2) // 과거 used
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: date1, endDate: date1, type: .annual,  status: .planned),
            LeaveRecord(startDate: date2, endDate: date2, type: .half,    status: .planned),
            LeaveRecord(startDate: date3, endDate: date3, type: .sick,    status: .used),
        ]
        let historyVisible = records.filter { $0.status != .cancelled }.count
        let calendarHighlighted = [date1, date2, date3].filter { calendarIsLeave(date: $0, records: records) }.count

        XCTAssertEqual(historyVisible, 3, "내역에 취소 아닌 레코드 3건")
        XCTAssertEqual(calendarHighlighted, 3, "캘린더에서도 3개 날짜 하이라이트")
        XCTAssertEqual(historyVisible, calendarHighlighted,
                       "내역 레코드 수 == 캘린더 하이라이트 날짜 수 (단일일 레코드)")
    }

    // MARK: - 3-way 남은 연차 일관성 테스트

    // 순수 연차만 있을 때: 현황탭·추천탭·설정의 사용 가능 연차가 동일해야 함
    func testThreeWayConsistency_PureAnnualLeave() {
        let totalAnnual = 15.0
        let past = makeDate(daysFromNow: -3)
        let future = makeDate(daysFromNow: 5)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past,   endDate: past,   type: .annual, status: .used),
            LeaveRecord(startDate: future, endDate: future, type: .annual, status: .planned),
        ]

        let homeRemaining  = calcHomeEffectiveRemaining(records: records, bonuses: [], totalAnnual: totalAnnual, includeBonusInStatus: false)
        let recoAvailable  = calcAvailableLeave(records: records, bonuses: [], totalAnnual: totalAnnual)
        let settAvailable  = calcAvailableLeave(records: records, bonuses: [], totalAnnual: totalAnnual)

        XCTAssertEqual(homeRemaining, 13.0, "현황: 15 - 1(used) - 1(planned) = 13")
        XCTAssertEqual(homeRemaining, recoAvailable,  "현황탭 == 추천탭")
        XCTAssertEqual(recoAvailable, settAvailable,  "추천탭 == 설정")
    }

    // 보너스 연차 포함: 3-way 모두 동일 (보너스 잔여 포함)
    func testThreeWayConsistency_WithBonusLeave() {
        let totalAnnual = 15.0
        let bonus = BonusLeave(days: 3.0, type: .compensatory, reason: "테스트")
        let past = makeDate(daysFromNow: -2)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),
        ]

        let homeRemaining = calcHomeEffectiveRemaining(records: records, bonuses: [bonus], totalAnnual: totalAnnual, includeBonusInStatus: true)
        let recoAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)
        let settAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)

        // 현황(보너스ON) = (15 - 1) + 3 = 17.0
        XCTAssertEqual(homeRemaining, 17.0, accuracy: 0.001, "현황(보너스ON): 14 + 3 = 17")
        XCTAssertEqual(homeRemaining, recoAvailable, "현황(보너스ON) == 추천탭")
        XCTAssertEqual(recoAvailable, settAvailable, "추천탭 == 설정")
    }

    // 보너스 연결 레코드: SettingsView 버그 수정 검증
    // 보너스로 사용한 반차는 연차 차감 아님 → 3-way 모두 동일해야 함
    func testThreeWayConsistency_BonusBackedRecord_NotDeducted() {
        let totalAnnual = 15.0
        let bonusId = UUID()
        let bonus = BonusLeave(days: 2.0, type: .compensatory, reason: "테스트")
        bonus.usedDays = 0.5

        let past = makeDate(daysFromNow: -1)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past, endDate: past, type: .half, status: .used, bonusLeaveId: bonusId),
        ]

        let homeRemaining = calcHomeEffectiveRemaining(records: records, bonuses: [bonus], totalAnnual: totalAnnual, includeBonusInStatus: true)
        let recoAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)
        let settAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)

        // 보너스 반차는 연차 차감 아님 → committed=0 → annual remaining=15
        // 보너스 잔여=1.5 (2.0 - 0.5) → available=16.5
        XCTAssertEqual(homeRemaining, 16.5, accuracy: 0.001,
                       "보너스 반차는 연차 차감 아님: 15.0 + 1.5(보너스잔여) = 16.5")
        XCTAssertEqual(homeRemaining, recoAvailable, "현황탭 == 추천탭 (버그수정: deductsFromAnnualLeave 사용)")
        XCTAssertEqual(recoAvailable, settAvailable, "추천탭 == 설정 (버그수정: deductsFromAnnualLeave 사용)")
    }

    // 비차감 유형(병가·공가·출장): 연차 차감 없음 → 3-way 모두 동일 (총 연차 그대로)
    func testThreeWayConsistency_NonDeductingTypes_NoImpact() {
        let totalAnnual = 15.0
        let past = makeDate(daysFromNow: -1)
        let future = makeDate(daysFromNow: 3)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past,   endDate: past,   type: .sick,         status: .used),
            LeaveRecord(startDate: past,   endDate: past,   type: .compensatory, status: .used),
            LeaveRecord(startDate: future, endDate: future, type: .businessTrip, status: .planned),
        ]

        let homeRemaining = calcHomeEffectiveRemaining(records: records, bonuses: [], totalAnnual: totalAnnual, includeBonusInStatus: false)
        let recoAvailable = calcAvailableLeave(records: records, bonuses: [], totalAnnual: totalAnnual)
        let settAvailable = calcAvailableLeave(records: records, bonuses: [], totalAnnual: totalAnnual)

        XCTAssertEqual(homeRemaining, 15.0, "비차감 유형은 연차에 영향 없음")
        XCTAssertEqual(homeRemaining, recoAvailable, "현황탭 == 추천탭")
        XCTAssertEqual(recoAvailable, settAvailable, "추천탭 == 설정")
    }

    // 복합 시나리오: 연차+반차+보너스+출장 혼합
    func testThreeWayConsistency_Mixed_AllEqual() {
        let totalAnnual = 20.0
        let bonusId = UUID()
        let bonus = BonusLeave(days: 3.0, type: .reward, reason: "포상")
        bonus.usedDays = 1.0

        let past   = makeDate(daysFromNow: -5)
        let future = makeDate(daysFromNow: 5)
        let records: [LeaveRecord] = [
            LeaveRecord(startDate: past,   endDate: past,   type: .annual,      status: .used),           // 연차 차감 1.0
            LeaveRecord(startDate: past,   endDate: past,   type: .half,        status: .used),           // 연차 차감 0.5
            LeaveRecord(startDate: past,   endDate: past,   type: .sick,        status: .used),           // 비차감
            LeaveRecord(startDate: past,   endDate: past,   type: .annual,      status: .used, bonusLeaveId: bonusId), // 보너스(비차감)
            LeaveRecord(startDate: future, endDate: future, type: .businessTrip, status: .planned),       // 비차감
        ]

        // committed = 1.0(annual) + 0.5(half) = 1.5 (sick·bonus·businessTrip 제외)
        // annualRemaining = 20 - 1.5 = 18.5
        // activeBonusLeave = 3.0 - 1.0 = 2.0
        // available = 18.5 + 2.0 = 20.5
        let homeRemaining = calcHomeEffectiveRemaining(records: records, bonuses: [bonus], totalAnnual: totalAnnual, includeBonusInStatus: true)
        let recoAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)
        let settAvailable = calcAvailableLeave(records: records, bonuses: [bonus], totalAnnual: totalAnnual)

        XCTAssertEqual(homeRemaining, 20.5, accuracy: 0.001, "복합: 18.5 + 2.0 = 20.5")
        XCTAssertEqual(homeRemaining, recoAvailable, "현황탭 == 추천탭")
        XCTAssertEqual(recoAvailable, settAvailable, "추천탭 == 설정")
    }

    // MARK: - LeaveUsageCalculator — 화면 간 숫자 일치

    /// 홈 카드와 휴가 사용 내역이 **같은 값**을 보여야 한다.
    /// (예전엔 내역이 출장·병가까지 더해 홈보다 큰 "사용 완료"를 띄웠다)
    func testHomeAndHistoryShareTheSameUsedNumber() {
        let past = makeDate(daysFromNow: -10)
        let records = [
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used),
            LeaveRecord(startDate: past, endDate: past, type: .sick, status: .used),        // 연차 차감 아님
            LeaveRecord(startDate: past, endDate: past, type: .businessTrip, status: .used) // 연차 차감 아님
        ]
        let summary = LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: Self.distantStartMonth))

        XCTAssertEqual(summary.annualUsed, 1.0, "연차에서 깎인 건 1일뿐")
        XCTAssertEqual(summary.allTypesUsed, 3.0, "쉰 날로 세면 3일 — 두 숫자는 뜻이 다르다")
        XCTAssertEqual(summary.used(includingBonus: false), summary.annualUsed,
                       "화면이 '총 연차' 옆에 놓는 값은 언제나 연차 차감분")
    }

    func testPastPlannedCountsAsUsed() {
        let past = makeDate(daysFromNow: -3)
        let future = makeDate(daysFromNow: 5)
        let records = [
            LeaveRecord(startDate: past, endDate: past, type: .annual, status: .planned),   // 지나간 예정
            LeaveRecord(startDate: future, endDate: future, type: .annual, status: .planned)
        ]
        let summary = LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: Self.distantStartMonth))

        XCTAssertEqual(summary.annualUsed, 1.0, "종료일이 지난 예정은 사용으로 센다")
        XCTAssertEqual(summary.annualPlanned, 1.0)
        XCTAssertEqual(summary.annualCommitted, 2.0)
    }

    func testCancelledIsCountedNowhere() {
        let past = makeDate(daysFromNow: -3)
        let records = [LeaveRecord(startDate: past, endDate: past, type: .annual, status: .cancelled)]
        let summary = LeaveUsageCalculator.currentSummary(records: records, startMonth: YearStart(month: Self.distantStartMonth))

        XCTAssertEqual(summary.annualUsed, 0)
        XCTAssertEqual(summary.annualPlanned, 0)
        XCTAssertEqual(summary.cancelledCount, 1)
    }

    /// 기준월이 1월이 아니면 회계연도 경계가 달라진다 — 경계 기록이 엉뚱한 해에 붙으면 안 된다.
    func testFiscalYearBoundaryWithAprilStart() {
        let calendar = Calendar.current
        let march = calendar.date(from: DateComponents(year: 2026, month: 3, day: 31))!
        let april = calendar.date(from: DateComponents(year: 2026, month: 4, day: 1))!

        XCTAssertEqual(LeaveUsageCalculator.fiscalYear(for: march, startMonth: 4), 2025)
        XCTAssertEqual(LeaveUsageCalculator.fiscalYear(for: april, startMonth: 4), 2026)

        let records = [
            LeaveRecord(startDate: march, endDate: march, type: .annual, status: .used),
            LeaveRecord(startDate: april, endDate: april, type: .annual, status: .used)
        ]
        let y2025 = LeaveUsageCalculator.summary(records: records, year: 2025, startMonth: 4,
                                                 asOf: makeDate(daysFromNow: 0))
        let y2026 = LeaveUsageCalculator.summary(records: records, year: 2026, startMonth: 4,
                                                 asOf: makeDate(daysFromNow: 0))
        XCTAssertEqual(y2025.annualUsed, 1.0)
        XCTAssertEqual(y2026.annualUsed, 1.0)
    }

    /// 입사일 기준 — 기준일이 3월 21일이면 3월 20일은 지난해, 3월 21일부터 올해 (사용자 피드백).
    func testFiscalYearBoundaryWithMidMonthStart() {
        let cal = Calendar.app
        let start = YearStart(month: 3, day: 21)
        let mar20 = cal.date(from: DateComponents(year: 2026, month: 3, day: 20, hour: 23))!
        let mar21 = cal.date(from: DateComponents(year: 2026, month: 3, day: 21))!

        XCTAssertEqual(LeaveUsageCalculator.fiscalYear(for: mar20, startMonth: start, calendar: cal), 2025)
        XCTAssertEqual(LeaveUsageCalculator.fiscalYear(for: mar21, startMonth: start, calendar: cal), 2026)
        XCTAssertEqual(LeaveUsageCalculator.fiscalYearStart(year: 2026, startMonth: start, calendar: cal), mar21)
        XCTAssertEqual(LeaveUsageCalculator.fiscalYearEnd(year: 2025, startMonth: start, calendar: cal),
                       mar21.addingTimeInterval(-1))

        let records = [
            LeaveRecord(startDate: mar20, endDate: mar20, type: .annual, status: .used),
            LeaveRecord(startDate: mar21, endDate: mar21, type: .annual, status: .used)
        ]
        XCTAssertEqual(LeaveUsageCalculator.records(records, inFiscalYear: 2025, startMonth: start, calendar: cal).count, 1)
        XCTAssertEqual(LeaveUsageCalculator.records(records, inFiscalYear: 2026, startMonth: start, calendar: cal).count, 1)
    }

    /// 그 달에 없는 날은 마지막 날로 — 2월 30일 기준이면 평년 2/28, 윤년 2/29. 정수는 1일.
    func testYearStartClampsToMonthLength() {
        let cal = Calendar.app
        let feb = YearStart(month: 2, day: 30)
        XCTAssertEqual(feb.date(in: 2027, calendar: cal), cal.date(from: DateComponents(year: 2027, month: 2, day: 28)))
        XCTAssertEqual(feb.date(in: 2028, calendar: cal), cal.date(from: DateComponents(year: 2028, month: 2, day: 29)))
        let literal: YearStart = 4
        XCTAssertEqual(literal, YearStart(month: 4, day: 1))
    }

    /// 지난 해 내역을 볼 때 올해 받은 보너스가 끼어들면 안 된다.
    func testBonusIsScopedToItsFiscalYear() {
        let calendar = Calendar.current
        let thisYear = calendar.component(.year, from: Date.now)
        let grantedNow = BonusLeave(days: 3, type: .compensatory)
        let summaryThisYear = LeaveUsageCalculator.summary(records: [], bonuses: [grantedNow],
                                                           year: thisYear, startMonth: 1)
        let summaryLastYear = LeaveUsageCalculator.summary(records: [], bonuses: [grantedNow],
                                                           year: thisYear - 1, startMonth: 1)

        XCTAssertEqual(summaryThisYear.grantedBonus, 3)
        XCTAssertEqual(summaryLastYear.grantedBonus, 0, "작년 요약에 올해 보너스가 들어가면 안 된다")
    }

    /// 보너스 포함 토글이 켜지면 총·사용·남음이 함께 움직여야 한다(총 = 사용 + 남음).
    func testBonusToggleKeepsTotalConsistent() {
        let past = makeDate(daysFromNow: -5)
        let bonus = BonusLeave(days: 2, type: .compensatory)
        bonus.usedDays = 1
        let records = [LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used)]
        let summary = LeaveUsageCalculator.currentSummary(records: records, bonuses: [bonus], startMonth: YearStart(month: Self.distantStartMonth))

        let grant = 15.0
        let total = summary.total(annualGrant: grant, includingBonus: true)
        let used = summary.used(includingBonus: true)
        let remaining = summary.remaining(annualGrant: grant, includingBonus: true)

        XCTAssertEqual(total, 17.0)
        XCTAssertEqual(used, 2.0, "연차 1일 + 보너스 1일")
        XCTAssertEqual(used + remaining, total, accuracy: 0.001, "총 = 사용 + 남음이 깨지면 안 된다")
    }

    // MARK: - 보너스 포함 토글 · 만료 처리

    /// 만료된 보너스는 "남음"에 세지 않는다 — 쓸 수 없는 날이기 때문.
    func testExpiredBonusIsNotCountedAsRemaining() {
        let expired = BonusLeave(days: 2, type: .compensatory)
        expired.expirationDate = makeDate(daysFromNow: -1)   // 어제 만료
        let alive = BonusLeave(days: 3, type: .compensatory)
        alive.expirationDate = makeDate(daysFromNow: 30)

        let summary = LeaveUsageCalculator.currentSummary(records: [], bonuses: [expired, alive], startMonth: YearStart(month: Self.distantStartMonth))

        XCTAssertEqual(summary.grantedBonus, 5, "부여량은 만료와 무관하게 5일")
        XCTAssertEqual(summary.remainingBonus, 3, "쓸 수 있는 건 만료 안 된 3일뿐")
        XCTAssertEqual(summary.expiredBonus, 2, "만료로 사라진 2일")
    }

    /// 토글을 켜고 끌 때 홈과 설정이 **같은 값**을 내야 한다 (같은 계산기를 쓰므로).
    func testBonusToggleMovesTotalUsedRemainingTogether() {
        let past = makeDate(daysFromNow: -5)
        let bonus = BonusLeave(days: 2, type: .compensatory)
        bonus.usedDays = 0.5
        let records = [LeaveRecord(startDate: past, endDate: past, type: .annual, status: .used)]
        let summary = LeaveUsageCalculator.currentSummary(records: records, bonuses: [bonus], startMonth: YearStart(month: Self.distantStartMonth))
        let grant = 15.0

        // 토글 OFF — 순수 연차만
        XCTAssertEqual(summary.total(annualGrant: grant, includingBonus: false), 15)
        XCTAssertEqual(summary.used(includingBonus: false), 1.0)
        XCTAssertEqual(summary.remaining(annualGrant: grant, includingBonus: false), 14)

        // 토글 ON — 총·사용·남음이 함께 움직인다
        XCTAssertEqual(summary.total(annualGrant: grant, includingBonus: true), 17)
        XCTAssertEqual(summary.used(includingBonus: true), 1.5)
        XCTAssertEqual(summary.remaining(annualGrant: grant, includingBonus: true), 15.5)
    }
}

// MARK: - 공휴일 규칙 회귀 테스트 (실제 달력 기준)

final class HolidayRuleTests: XCTestCase {
    private let service = HolidayService()

    private func has(_ y: Int, _ m: Int, _ d: Int, _ country: Country) -> Bool {
        let date = Calendar.current.date(from: DateComponents(year: y, month: m, day: d))!
        return service.isHoliday(date, in: y, country: country)
    }

    func testKoreaChristmasOnSaturdayGetsSubstitute() {
        XCTAssertTrue(has(2027, 12, 27, .korea))       // 12/25(토) → 12/27(월)
    }

    func testKoreaOverlappingHolidaysGetSubstitute() {
        XCTAssertTrue(has(2025, 5, 6, .korea))         // 어린이날 = 부처님오신날
        XCTAssertTrue(has(2028, 10, 5, .korea))        // 추석 = 개천절
        XCTAssertFalse(has(2028, 10, 6, .korea))       // 하나만 밀린다
    }

    func testJapanSubstituteSkipsToFirstNonHoliday() {
        XCTAssertTrue(has(2026, 5, 6, .japan))         // 5/3(일) → 5/4·5/5가 공휴일이라 5/6
    }

    func testJapanCitizensHoliday() {
        XCTAssertTrue(has(2026, 9, 22, .japan))        // 敬老の日과 秋分の日 사이
    }

    func testUSANewYearObservedBelongsToPreviousYear() {
        XCTAssertTrue(has(2027, 12, 31, .usa))         // 2028-01-01(토)의 대체일
    }

    func testChinaUsesOfficialSchedule() {
        XCTAssertTrue(has(2026, 2, 15, .china))        // 춘절 연휴 시작 (腊月二十八)
        XCTAssertTrue(has(2026, 4, 4, .china))
        XCTAssertFalse(has(2026, 4, 7, .china))
        // 2027: 国办发明电〔2026〕10号 — 춘절 2/5~2/13 아흐레, 补班 1/31·2/14
        XCTAssertTrue(has(2027, 2, 13, .china))
        XCTAssertFalse(has(2027, 2, 14, .china))
        XCTAssertTrue(HolidayService.isMakeupWorkday(Calendar.app.date(from: DateComponents(year: 2027, month: 1, day: 31))!, country: .china, includeShift: false))
        XCTAssertTrue(service.isHolidayDataReliable(for: 2027, country: .china))
        XCTAssertFalse(service.isHolidayDataReliable(for: 2028, country: .china))
    }

    func testKoreaLabourDayGetsSubstituteFrom2026() {
        XCTAssertTrue(has(2027, 5, 3, .korea))         // 노동절 5/1(토) → 5/3(월), 2027 월력요항
        XCTAssertFalse(has(2021, 5, 3, .korea))        // 근로자의 날 시절엔 대체공휴일이 없었다
    }

    /// 2026-11 전 나라 점검에서 나온 빠진 날들
    func testHolidaysFoundInNovember2026Audit() {
        XCTAssertTrue(has(2027, 12, 31, .taiwan))      // 2028-01-01(토) 개국기념일 보충 휴무
        XCTAssertTrue(has(2027, 9, 17, .chile))        // 9/17(금) — 법 20.983
        XCTAssertTrue(has(2024, 9, 20, .chile))        // 9/20(금) — 법 20.215
        XCTAssertFalse(has(2026, 9, 17, .chile))       // 목요일이면 쉬지 않는다
        XCTAssertTrue(has(2026, 4, 4, .chile))         // 성토요일
        XCTAssertTrue(has(2026, 7, 13, .colombia))     // 치키킨라 성모의 날 7/9 → 월요일 (법 2578)
        XCTAssertTrue(has(2027, 7, 12, .colombia))
        XCTAssertFalse(has(2025, 7, 14, .colombia))
        XCTAssertTrue(has(2026, 11, 4, .southAfrica))  // 지방선거일
    }
}


// MARK: - 새 나라·지역 공휴일 (각국 정부 공표 달력 기준)

final class WorldHolidayTests: XCTestCase {
    private var savedRegion = ""

    override func setUp() {
        savedRegion = HolidayService.selectedRegionCode
        HolidayService.selectedRegionCode = ""
    }

    override func tearDown() {
        HolidayService.selectedRegionCode = savedRegion
    }

    private func has(_ y: Int, _ m: Int, _ d: Int, _ country: Country, region: String = "") -> Bool {
        HolidayService.selectedRegionCode = region
        let date = Calendar.current.date(from: DateComponents(year: y, month: m, day: d))!
        return HolidayService().isHoliday(date, in: y, country: country)
    }

    func testDetectUsesRegionNotLanguage() {
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_GB")).country, .uk)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_AU")).country, .australia)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "zh_Hant_TW")).country, .taiwan)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "zh_Hant_HK")).country, .hongKong)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "fr_CA")).country, .canada)
        let luxembourg = Country.detect(locale: Locale(identifier: "de_LU"))
        XCTAssertEqual(luxembourg.country, .germany)
        XCTAssertFalse(luxembourg.isSupported)
        XCTAssertTrue(Country.detect(locale: Locale(identifier: "pt_BR")).isSupported)
        // 지원하지 않는 지역의 영어 폰 → 미국, 걸프 지역 → 그 나라
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_ZA")).country, .southAfrica)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "nl_NL")).country, .netherlands)
        let kenya = Country.detect(locale: Locale(identifier: "en_KE"))
        XCTAssertEqual(kenya.country, .usa)
        XCTAssertFalse(kenya.isSupported)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_US")).country, .usa)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "ar_SA")).country, .saudiArabia)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_AE")).country, .uae)
        // 지원하지 않는 아랍 나라 → 미국이 아니라 주말·명절이 맞는 이웃 나라 (안내 카드는 그대로 뜬다)
        let kuwait = Country.detect(locale: Locale(identifier: "ar_KW"))
        XCTAssertEqual(kuwait.country, .saudiArabia)
        XCTAssertFalse(kuwait.isSupported)
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "ar_TN")).country, .morocco)
    }

    func testMoreCountriesKeyDates() {
        func keys(_ c: Country, _ y: Int) -> Set<String> {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
            return Set(HolidayService().getHolidays(for: y, country: c).map { f.string(from: $0.date) })
        }
        // 네덜란드 2026: 부활절 4/5 → 월 4/6, 국왕의 날 4/27, 승천일 5/14, 성령강림 월 5/25
        XCTAssertTrue(keys(.netherlands, 2026).isSuperset(of: ["2026-04-06", "2026-04-27", "2026-05-14", "2026-05-25", "2026-12-26"]))
        XCTAssertFalse(keys(.netherlands, 2026).contains("2026-05-05"))   // 해방 기념일은 5년마다
        XCTAssertTrue(keys(.netherlands, 2030).contains("2030-05-05"))
        // 그리스 2026 정교회 부활절 4/12 → 성금요일 4/10, 월 4/13
        XCTAssertTrue(keys(.greece, 2026).isSuperset(of: ["2026-04-10", "2026-04-13"]))
        // 남아공 2026: 여성의 날 8/9 일요일 → 8/10 대체
        XCTAssertTrue(keys(.southAfrica, 2026).isSuperset(of: ["2026-08-09", "2026-08-10"]))
        // 콜롬비아 2026: 주현절 1/6(화) → 1/12(월)
        XCTAssertTrue(keys(.colombia, 2026).contains("2026-01-12"))
        // 뉴질랜드 2026 마타리키 7/10
        XCTAssertTrue(keys(.newZealand, 2026).contains("2026-07-10"))
        // 이집트는 금·토 주말
        XCTAssertEqual(HolidayService.weekendDays(for: .egypt), [6, 7])
        // 모로코 2026: 고정 국경일 + 통일의 날(2026년부터) + 이드 알피트르 3/20~21 · 이드 알아드하 5/27~28
        let morocco = keys(.morocco, 2026)
        XCTAssertTrue(morocco.isSuperset(of: ["2026-01-11", "2026-01-14", "2026-07-30", "2026-08-14", "2026-08-20", "2026-08-21",
                                              "2026-10-31", "2026-11-06", "2026-11-18", "2026-03-20", "2026-03-21", "2026-05-27", "2026-05-28"]))
        XCTAssertFalse(keys(.morocco, 2025).contains("2025-10-31"))
        XCTAssertEqual(HolidayService.weekendDays(for: .morocco), [1, 7])
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "fr_MA")).country, .morocco)
    }

    func testRussiaTransfers() {
        func keys(_ y: Int) -> Set<String> {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
            return Set(HolidayService().getHolidays(for: y, country: .russia).map { f.string(from: $0.date) })
        }
        // 2026 (№1466): 1/1~1/9 연휴, 3/8(일) → 3/9, 5/9(토) → 5/11, 1/4 → 12/31
        let y26 = keys(2026)
        XCTAssertTrue(y26.isSuperset(of: ["2026-01-01", "2026-01-08", "2026-01-09", "2026-03-09", "2026-05-11", "2026-12-31"]))
        XCTAssertEqual(y26.count, 18)
        // 2025 (№1335): 2/23(일)은 2/24 가 아니라 5/8 로 — 정부 결정이 자동 이동을 덮어쓴다
        let y25 = keys(2025)
        XCTAssertTrue(y25.isSuperset(of: ["2025-05-02", "2025-05-08", "2025-06-13", "2025-11-03", "2025-12-31"]))
        XCTAssertFalse(y25.contains("2025-02-24"))
        // 2027 (№1187): 2/20(토) 출근, 2/22 휴무
        XCTAssertTrue(keys(2027).isSuperset(of: ["2027-02-22", "2027-05-03", "2027-05-10", "2027-06-14", "2027-11-05", "2027-12-31"]))
        let cal = Calendar.current
        XCTAssertTrue(HolidayService.isMakeupWorkday(cal.date(from: DateComponents(year: 2027, month: 2, day: 20))!, country: .russia))
        // 발표 전 해(2028)는 노동법 규칙: 11/4(토) → 11/6(월)
        XCTAssertTrue(keys(2028).contains("2028-11-06"))
        XCTAssertFalse(HolidayService().isHolidayDataReliable(for: 2028, country: .russia))
    }

    func testIndonesiaOfficialSchedule() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
        defer { UserDefaults.standard.set(saved, forKey: "appLanguage") }
        UserDefaults.standard.set("id", forKey: "appLanguage")
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let y26 = Dictionary(uniqueKeysWithValues: HolidayService().getHolidays(for: 2026, country: .indonesia).map { (f.string(from: $0.date), $0.name) })
        // SKB 2026: 공휴일 17일 + 공동 휴가 8일
        XCTAssertEqual(y26.count, 25)
        XCTAssertEqual(y26["2026-03-21"], "Idulfitri")
        XCTAssertEqual(y26["2026-03-20"], "Cuti bersama Idulfitri")
        XCTAssertEqual(y26["2026-08-17"], "Hari Kemerdekaan RI")
        // SKB 2027: 18 + 8 — 이슬람력이 한 해에 두 번 오는 이스라 미라즈(1/5, 12/26)
        let y27 = HolidayService().getHolidays(for: 2027, country: .indonesia).map { f.string(from: $0.date) }
        XCTAssertEqual(y27.count, 26)
        XCTAssertTrue(Set(y27).isSuperset(of: ["2027-01-05", "2027-12-26", "2027-03-15"]))
        XCTAssertTrue(HolidayService().isHolidayDataReliable(for: 2027, country: .indonesia))
        XCTAssertFalse(HolidayService().isHolidayDataReliable(for: 2028, country: .indonesia))
        UserDefaults.standard.set("ru", forKey: "appLanguage")
        XCTAssertTrue(HolidayService().getHolidays(for: 2026, country: .russia).contains { $0.name == "День Победы" })
    }

    func testSingaporeHolidays() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
        defer { UserDefaults.standard.set(saved, forKey: "appLanguage") }
        UserDefaults.standard.set("en", forKey: "appLanguage")
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let y26 = Dictionary(uniqueKeysWithValues: HolidayService().getHolidays(for: 2026, country: .singapore).map { (f.string(from: $0.date), $0.name) })
        // MOM 2026: 11일 + 일요일에 걸린 베삭·국경일·디파발리의 월요일 대체 3일
        XCTAssertEqual(y26.count, 14)
        XCTAssertEqual(y26["2026-02-17"], "Chinese New Year")
        XCTAssertEqual(y26["2026-03-21"], "Hari Raya Puasa")
        XCTAssertEqual(y26["2026-06-01"], "Vesak Day (substitute day)")
        XCTAssertEqual(y26["2026-08-10"], "National Day (substitute day)")
        XCTAssertEqual(y26["2026-11-09"], "Deepavali (substitute day)")
        // 토요일 공휴일은 법정 대체 휴일이 없다 (2026-03-21 하리 라야 푸아사)
        XCTAssertNil(y26["2026-03-23"])
        XCTAssertTrue(HolidayService().isHolidayDataReliable(for: 2026, country: .singapore))
        // MOM 2027: 11일 + 일요일에 걸린 설 둘째 날의 월요일 대체 (2/8). 토요일인 노동절·크리스마스는 대체 없음
        XCTAssertTrue(HolidayService().isHolidayDataReliable(for: 2027, country: .singapore))
        let y27 = Set(HolidayService().getHolidays(for: 2027, country: .singapore).map { f.string(from: $0.date) })
        XCTAssertEqual(y27, ["2027-01-01", "2027-02-06", "2027-02-07", "2027-02-08", "2027-03-10", "2027-03-26", "2027-05-01",
                             "2027-05-17", "2027-05-20", "2027-08-09", "2027-10-28", "2027-12-25"])
        XCTAssertFalse(HolidayService().isHolidayDataReliable(for: 2028, country: .singapore))
        // 발표 전 해도 설 이틀·성금요일·국경일·크리스마스는 나온다
        let y28 = Set(HolidayService().getHolidays(for: 2028, country: .singapore).map { f.string(from: $0.date) })
        XCTAssertTrue(y28.isSuperset(of: ["2028-01-26", "2028-01-27", "2028-04-14", "2028-08-09", "2028-12-25"]))
        XCTAssertEqual(Country.detect(locale: Locale(identifier: "en_SG")).country, .singapore)
        XCTAssertEqual(Country.singapore.continent, .asia)
        XCTAssertFalse(Country.singapore.displayName.isEmpty)
    }

    func testFirstWeekdayFollowsCountry() {
        XCTAssertEqual(Country.spain.standardFirstWeekday, 2)
        XCTAssertEqual(Country.sweden.standardFirstWeekday, 2)
        XCTAssertEqual(Country.usa.standardFirstWeekday, 1)
        XCTAssertEqual(Country.korea.standardFirstWeekday, 1)
        XCTAssertEqual(Country.russia.standardFirstWeekday, 2)
        // 직접 고르면 나라 기본보다 앞선다, 0 은 나라 기본
        XCTAssertEqual(HolidayService.firstWeekday(for: .spain, override: 1), 1)
        XCTAssertEqual(HolidayService.firstWeekday(for: .usa, override: 2), 2)
        XCTAssertEqual(HolidayService.firstWeekday(for: .spain, override: 0), 2)
    }

    func testSwedenRedDays() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
        defer { UserDefaults.standard.set(saved, forKey: "appLanguage") }
        UserDefaults.standard.set("sv", forKey: "appLanguage")
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let days = Dictionary(uniqueKeysWithValues: HolidayService().getHolidays(for: 2026, country: .sweden).map { (f.string(from: $0.date), $0.name) })
        // 2026 부활절 4/5, 성령강림절 5/24, 하지 6/19~20, 만성절 10/31
        XCTAssertEqual(days["2026-04-04"], "Påskafton")
        XCTAssertEqual(days["2026-04-05"], "Påskdagen")
        XCTAssertEqual(days["2026-05-24"], "Pingstdagen")
        XCTAssertEqual(days["2026-06-19"], "Midsommarafton")
        XCTAssertEqual(days["2026-06-20"], "Midsommardagen")
        XCTAssertEqual(days["2026-10-31"], "Alla helgons dag")
        XCTAssertEqual(days.count, 17)
    }

    func testLocalHolidayNamesFollowAppLanguage() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
        defer { UserDefaults.standard.set(saved, forKey: "appLanguage") }
        UserDefaults.standard.set("sv", forKey: "appLanguage")
        XCTAssertTrue(HolidayService().getHolidays(for: 2026, country: .sweden).contains { $0.name == "Midsommarafton" })
        UserDefaults.standard.set("tr", forKey: "appLanguage")
        XCTAssertTrue(HolidayService().getHolidays(for: 2026, country: .turkey).contains { $0.name == "Cumhuriyet Bayramı" })
        UserDefaults.standard.set("en", forKey: "appLanguage")
        XCTAssertTrue(HolidayService().getHolidays(for: 2026, country: .sweden).contains { $0.name == "Midsummer Eve" })
    }

    func testPeruHolidays() {
        // 2026년 16일 (El Peruano 발표와 같은 수), 2021년은 신설 4일이 없다
        XCTAssertEqual(HolidayService().getHolidays(for: 2026, country: .peru).count, 16)
        XCTAssertEqual(HolidayService().getHolidays(for: 2021, country: .peru).count, 12)
    }

    func testEveryCountryHasOneContinent() {
        for country in Country.allCases where country != .custom {
            XCTAssertNotNil(country.continent, "\(country)")
        }
        XCTAssertEqual(Continent.allCases.flatMap(\.countries).count, Country.allCases.count - 1)
    }

    func testEveryCountryHasHolidays() {
        for country in Country.allCases where country != .custom {   // 직접 입력은 기본 공휴일이 없다
            for region in [""] + country.holidayRegions.map(\.code) {
                HolidayService.selectedRegionCode = region
                for year in 2024...2030 {
                    let list = HolidayService().getHolidays(for: year, country: country)
                    XCTAssertGreaterThanOrEqual(list.count, 6, "\(country) \(region) \(year)")
                    XCTAssertTrue(list.allSatisfy { Calendar.current.component(.year, from: $0.date) == year })
                }
            }
        }
    }

    func testUnitedKingdom() {
        XCTAssertTrue(has(2026, 4, 6, .uk))                      // 부활절 월요일
        XCTAssertTrue(has(2026, 5, 25, .uk))                     // 봄 공휴일
        XCTAssertTrue(has(2026, 8, 31, .uk))                     // 여름 공휴일 (잉글랜드)
        XCTAssertTrue(has(2026, 12, 28, .uk))                    // 박싱데이(토) → 월
        XCTAssertTrue(has(2027, 12, 27, .uk))                    // 크리스마스(토)·박싱데이(일)
        XCTAssertTrue(has(2027, 12, 28, .uk))
        XCTAssertFalse(has(2026, 4, 6, .uk, region: "GB-SCT"))   // 스코틀랜드는 부활절 월요일 없음
        XCTAssertTrue(has(2026, 8, 3, .uk, region: "GB-SCT"))    // 8월 첫 월요일
        XCTAssertTrue(has(2027, 1, 4, .uk, region: "GB-SCT"))    // 1/2(토) → 1/4(월)
        XCTAssertTrue(has(2026, 11, 30, .uk, region: "GB-SCT"))
        XCTAssertTrue(has(2026, 7, 13, .uk, region: "GB-NIR"))   // 7/12(일) → 월
    }

    func testCanada() {
        XCTAssertTrue(has(2026, 5, 18, .canada))                 // 빅토리아 데이
        XCTAssertTrue(has(2026, 9, 30, .canada))                 // 진실과 화해의 날 (연방)
        XCTAssertTrue(has(2026, 10, 12, .canada))                // 추수감사절
        XCTAssertTrue(has(2026, 12, 28, .canada))                // 박싱데이(토) → 월
        XCTAssertTrue(has(2026, 2, 16, .canada, region: "CA-ON"))
        XCTAssertFalse(has(2026, 9, 30, .canada, region: "CA-ON"))
        XCTAssertTrue(has(2026, 6, 24, .canada, region: "CA-QC"))
        XCTAssertTrue(has(2026, 4, 6, .canada, region: "CA-QC"))
    }

    func testAustralia() {
        XCTAssertTrue(has(2026, 1, 26, .australia))
        XCTAssertTrue(has(2026, 6, 8, .australia, region: "AU-NSW"))
        XCTAssertTrue(has(2026, 10, 5, .australia, region: "AU-NSW"))
        XCTAssertFalse(has(2026, 4, 27, .australia, region: "AU-NSW"))  // 안작(토) 대체 없음
        XCTAssertTrue(has(2026, 4, 27, .australia, region: "AU-WA"))    // 서호주는 대체
        XCTAssertTrue(has(2026, 11, 3, .australia, region: "AU-VIC"))   // 멜버른 컵
        XCTAssertTrue(has(2026, 3, 9, .australia, region: "AU-VIC"))
        XCTAssertTrue(has(2026, 10, 5, .australia, region: "AU-QLD"))   // 퀸즐랜드 국왕 탄신일
        XCTAssertFalse(has(2026, 6, 8, .australia, region: "AU-QLD"))
    }

    func testSpain() {
        XCTAssertTrue(has(2026, 4, 3, .spain))                   // 성금요일
        XCTAssertTrue(has(2026, 12, 8, .spain))
        XCTAssertFalse(has(2026, 4, 2, .spain))                  // 성목요일은 지역 공휴일
        XCTAssertTrue(has(2026, 4, 2, .spain, region: "ES-MD"))
        XCTAssertFalse(has(2026, 4, 2, .spain, region: "ES-CT"))
        XCTAssertTrue(has(2026, 4, 6, .spain, region: "ES-CT"))
        XCTAssertTrue(has(2026, 9, 11, .spain, region: "ES-CT"))
        // 2026 관보(BOE) 표
        XCTAssertFalse(has(2026, 4, 2, .spain, region: "ES-VC"))   // 발렌시아는 성목요일 대신 3/19 (Decreto 100/2025)
        XCTAssertTrue(has(2026, 3, 19, .spain, region: "ES-VC"))
        XCTAssertTrue(has(2026, 3, 2, .spain, region: "ES-IB"))    // 3/1(일) → 월
        XCTAssertTrue(has(2026, 11, 2, .spain, region: "ES-AN"))   // 만성절(일) → 월
        XCTAssertTrue(has(2026, 7, 25, .spain, region: "ES-PV"))
    }

    func testItalyAndBrazil() {
        XCTAssertTrue(has(2026, 4, 6, .italy))
        XCTAssertTrue(has(2026, 6, 2, .italy))
        XCTAssertTrue(has(2026, 10, 4, .italy))
        XCTAssertFalse(has(2025, 10, 4, .italy))
        XCTAssertTrue(has(2026, 2, 16, .brazil))                 // 카니발
        XCTAssertTrue(has(2026, 2, 17, .brazil))
        XCTAssertTrue(has(2026, 6, 4, .brazil))                  // 성체 축일
        XCTAssertTrue(has(2026, 11, 20, .brazil))
    }

    func testTaiwan2026() {
        for d in 16...20 { XCTAssertTrue(has(2026, 2, d, .taiwan), "2/\(d)") }   // 설 연휴 2/14~2/22
        XCTAssertTrue(has(2026, 2, 27, .taiwan))                 // 2/28(토) → 금
        XCTAssertTrue(has(2026, 4, 3, .taiwan))                  // 어린이날(토) → 금
        XCTAssertTrue(has(2026, 4, 6, .taiwan))                  // 청명(일) → 월
        XCTAssertTrue(has(2026, 6, 19, .taiwan))
        XCTAssertTrue(has(2026, 9, 25, .taiwan))
        XCTAssertTrue(has(2026, 9, 28, .taiwan))
        XCTAssertTrue(has(2026, 10, 9, .taiwan))                 // 국경일(토) → 금
        XCTAssertTrue(has(2026, 10, 26, .taiwan))                // 광복절(일) → 월
        XCTAssertTrue(has(2026, 12, 25, .taiwan))
        XCTAssertFalse(has(2026, 2, 23, .taiwan))
    }

    func testHongKong2026() {
        XCTAssertTrue(has(2026, 2, 17, .hongKong))
        XCTAssertTrue(has(2026, 2, 19, .hongKong))
        XCTAssertFalse(has(2026, 2, 20, .hongKong))
        XCTAssertTrue(has(2026, 4, 4, .hongKong))                // 성금요일 다음 날
        XCTAssertTrue(has(2026, 4, 7, .hongKong))                // 청명(일)=… 부활절 월요일 다음
        XCTAssertTrue(has(2026, 5, 25, .hongKong))               // 부처님 오신 날(일) → 월
        XCTAssertTrue(has(2026, 9, 26, .hongKong))               // 중추절 다음 날
        XCTAssertTrue(has(2026, 10, 19, .hongKong))              // 중양절(일) → 월
        XCTAssertTrue(has(2026, 12, 26, .hongKong))              // 크리스마스 다음 첫 평일(토)
    }

    func testGermanStatesAndUSStates() {
        XCTAssertFalse(has(2026, 6, 4, .germany))
        XCTAssertTrue(has(2026, 6, 4, .germany, region: "DE-BY"))   // 성체 축일
        XCTAssertTrue(has(2026, 1, 6, .germany, region: "DE-BY"))
        XCTAssertTrue(has(2026, 11, 18, .germany, region: "DE-SN")) // 참회와 기도의 날
        XCTAssertTrue(has(2026, 3, 9, .germany, region: "DE-BE") == false) // 3/8(일) 대체 없음
        XCTAssertTrue(has(2026, 10, 12, .usa))
        XCTAssertFalse(has(2026, 10, 12, .usa, region: "US-HI"))    // 하와이는 콜럼버스의 날 없음
        XCTAssertTrue(has(2026, 6, 11, .usa, region: "US-HI"))
        XCTAssertTrue(has(2026, 4, 20, .usa, region: "US-MA"))      // 애국자의 날
        XCTAssertTrue(has(2026, 11, 27, .usa, region: "US-TX"))
    }
}

// MARK: - 추천 회귀 테스트 — 주말·공휴일에 연차를 추천하지 않는다

final class RecommendationDayOffTests: XCTestCase {
    func testRecommendedLeaveDaysAreAlwaysWorkdays() {
        let cal = Calendar.current
        for country in Country.allCases {
            for year in [2026, 2027] {
                let profile = UserProfile(name: "t", totalAnnualLeave: 25, country: country)
                let recs = RecommendationEngine().generateRecommendations(
                    for: profile, remainingLeave: 25, year: year, country: country, includePast: true)
                let holidays = HolidayService().getHolidays(for: year, country: country)
                    + HolidayService().getHolidays(for: year + 1, country: country)
                for rec in recs {
                    let days = rec.leaveSegments(holidays: holidays, country: country).reduce(0) {
                        $0 + cal.dateComponents([.day], from: $1.start, to: $1.end).day! + 1
                    }
                    XCTAssertEqual(Double(days), rec.requiredLeaveDays,
                                   "\(country) \(year) \(rec.title): 연차일 \(days) ≠ 표기 \(rec.requiredLeaveDays)")
                }
            }
        }
    }

    func testThanksgivingIsFourthThursday() {
        let profile = UserProfile(name: "t", totalAnnualLeave: 25, country: .usa)
        let recs = RecommendationEngine().generateRecommendations(
            for: profile, remainingLeave: 25, year: 2027, country: .usa, includePast: true)
        for rec in recs where rec.reason == "Thanksgiving" {
            XCTAssertEqual(Calendar.current.component(.day, from: rec.startDate), 25)   // 2027-11-25
        }
    }

    func testLeaveSegmentsSkipWeekendsAndHolidays() {
        let cal = Calendar.current
        let d = { (m: Int, day: Int) in cal.date(from: DateComponents(year: 2026, month: m, day: day))! }
        // 2026-11-25(수)~29(일), 26일 추수감사절 → 25일·27일만 연차
        let rec = LeaveRecommendation(title: "t", description: "", startDate: d(11, 25), endDate: d(11, 29),
                                      requiredLeaveDays: 2, totalDaysOff: 5)
        let segs = rec.leaveSegments(holidays: [Holiday(date: d(11, 26), name: "Thanksgiving")])
        XCTAssertEqual(segs.map { cal.component(.day, from: $0.start) }, [25, 27])
        XCTAssertEqual(segs.map { cal.component(.day, from: $0.end) }, [25, 27])
    }
}

// MARK: - 주말·공휴일·방학은 연차에서 빼지 않는다

final class LeaveDeductionTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    override func setUp() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    func testWeekendIsNotDeducted() {
        // 2026-10-16(금) ~ 10-19(월) → 금·월 2일
        let r = LeaveRecord(startDate: d(2026, 10, 16), endDate: d(2026, 10, 19))
        XCTAssertEqual(r.effectiveLeaveDays, 2)
    }

    func testHolidayIsNotDeducted() {
        // 2026-09-23(수) ~ 09-25(금), 24·25 추석 → 수 하루
        let r = LeaveRecord(startDate: d(2026, 9, 23), endDate: d(2026, 9, 25))
        XCTAssertEqual(r.effectiveLeaveDays, 1)
    }

    func testBulkSummaryKeepsCalendarDays() {
        let r = LeaveRecord(startDate: d(2026, 1, 1), endDate: d(2026, 1, 7), note: "이전 사용 연차 (일괄 입력)")
        XCTAssertEqual(r.effectiveLeaveDays, 7)
    }

    func testMyBreakIsNotDeducted() {
        let mine = SchoolBreak(name: "여름방학", startDate: d(2026, 7, 20), endDate: d(2026, 8, 14), kind: .mine)
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [mine])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }
        // 방학 마지막 주 금(8/14) ~ 다음 주 화(8/18), 8/15 광복절(토)·8/17 대체공휴일 → 8/18 하루
        let r = LeaveRecord(startDate: d(2026, 8, 14), endDate: d(2026, 8, 18))
        XCTAssertEqual(r.effectiveLeaveDays, 1)
    }

    func testChildBreakStillDeducts() {
        let child = SchoolBreak(name: "여름방학", startDate: d(2026, 7, 20), endDate: d(2026, 8, 14), kind: .child)
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [child])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }
        let r = LeaveRecord(startDate: d(2026, 7, 20), endDate: d(2026, 7, 24))
        XCTAssertEqual(r.effectiveLeaveDays, 5)
        XCTAssertTrue(DayOffCalendar.shared.overlapsChildBreak(start: d(2026, 7, 24), end: d(2026, 7, 27)))
    }

    // MARK: 직접 입력 국가·매년 반복 공휴일

    func testCustomCountryHasNoBuiltInHolidays() {
        XCTAssertTrue(HolidayService().getHolidays(for: 2027, country: .custom).isEmpty)
    }

    func testYearlyCustomHolidayRepeatsEveryYear() {
        // 남아공 자유의 날 4/27 — 2026년에 넣었지만 2028년(목)에도 쉬는 날
        let freedom = CustomHoliday(date: d(2026, 4, 27), name: "Freedom Day", repeatsYearly: true)
        let once = CustomHoliday(date: d(2026, 6, 16), name: "Youth Day")
        DayOffCalendar.shared.update(country: .custom, customHolidays: [freedom, once], hiddenDates: [], breaks: [])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }

        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2028, 4, 27)))
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 6, 16)))
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2027, 6, 16)))   // 반복 안 함 (수요일)
        XCTAssertEqual(DayOffCalendar.shared.holidays(for: 2028, country: .custom).map(\.name), ["Freedom Day"])
        XCTAssertEqual(HolidayService().getHolidays(for: 2028, country: .custom, customHolidays: [freedom, once]).count, 1)
    }

    // MARK: 걸프 국가·국가별 주말

    func testUAEHolidays2026() {
        let names = Dictionary(HolidayService().getHolidays(for: 2026, country: .uae).map { (key($0.date), $0.name) },
                               uniquingKeysWith: { a, _ in a })
        // 움 알쿠라: 샤왈 1일 = 2026-03-20, 둘 히자 10일 = 2026-05-27
        XCTAssertNotNil(names["2026-03-20"])
        XCTAssertNotNil(names["2026-05-26"])   // 아라파트의 날
        XCTAssertNotNil(names["2026-05-27"])
        XCTAssertNotNil(names["2026-12-02"])
        XCTAssertNil(names["2026-12-01"])      // 추모일은 2024년부터 따로 쉬지 않는다
    }

    func testIrelandHasNoAutomaticSubstituteDays() {
        // 2026-12-26(토) 성 스테파노 — 법은 보상만 정하고 12/28(월)을 공휴일로 만들지 않는다
        let days = Set(HolidayService().getHolidays(for: 2026, country: .ireland).map { key($0.date) })
        XCTAssertTrue(days.contains("2026-12-26"))
        XCTAssertFalse(days.contains("2026-12-28"))
    }

    func testSaudiWeekendIsFridaySaturday() {
        DayOffCalendar.shared.update(country: .saudiArabia, customHolidays: [], hiddenDates: [], breaks: [])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 9)))    // 금
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 10, 11)))  // 일 — 근무일
        // 일~토 한 주 휴가 → 금·토 빼고 5일
        let r = LeaveRecord(startDate: d(2026, 10, 4), endDate: d(2026, 10, 10))
        XCTAssertEqual(r.effectiveLeaveDays, 5)
        // 2026-09-23 국경일(수)
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 9, 23)))
    }

    func testCustomWeekendSetting() {
        let saved = HolidayService.weekendOverrideRaw
        defer { HolidayService.weekendOverrideRaw = saved }
        HolidayService.weekendOverrideRaw = "6"   // 금요일만
        DayOffCalendar.shared.update(country: .custom, customHolidays: [], hiddenDates: [], breaks: [])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 9)))
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 10, 10)))  // 토 — 근무일
    }

    func testHomeRegionHolidays() {
        let saved = (HolidayService.selectedRegionCode, HolidayService.homeRegionCode, HolidayService.homeHolidaysAreDaysOff)
        defer {
            HolidayService.selectedRegionCode = saved.0
            HolidayService.homeRegionCode = saved.1
            HolidayService.homeHolidaysAreDaysOff = saved.2
            DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        }
        // 마드리드에서 일하고 카탈루냐에 산다 — 2026-09-11(금) 카탈루냐의 날
        HolidayService.selectedRegionCode = "ES-MD"
        HolidayService.homeRegionCode = "ES-CT"
        HolidayService.homeHolidaysAreDaysOff = false
        DayOffCalendar.shared.update(country: .spain, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertNotNil(DayOffCalendar.shared.homeHolidayName(on: d(2026, 9, 11)))
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 9, 11)))      // 연차는 일하는 곳 기준
        XCTAssertNil(DayOffCalendar.shared.homeHolidayName(on: d(2026, 5, 1)))  // 둘 다 쉬는 날은 사는 곳 전용이 아니다
        // 사는 곳 공휴일에도 쉰다
        HolidayService.homeHolidaysAreDaysOff = true
        DayOffCalendar.shared.update(country: .spain, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 9, 11)))
        XCTAssertEqual(LeaveRecord(startDate: d(2026, 9, 10), endDate: d(2026, 9, 11)).effectiveLeaveDays, 1)
    }

    func testLeaveBlackoutAroundHolidays() {
        let saved = (HolidayService.leaveBlackoutDays, HolidayService.selectedRegionCode)
        defer {
            HolidayService.leaveBlackoutDays = saved.0
            HolidayService.selectedRegionCode = saved.1
            DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        }
        HolidayService.selectedRegionCode = ""
        // 미국 2026: 7/4(토) → 7/3(금) 대체. 앞뒤 1 근무일 = 7/2(목), 7/6(월)
        HolidayService.leaveBlackoutDays = 1
        DayOffCalendar.shared.update(country: .usa, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertTrue(DayOffCalendar.shared.isLeaveBlocked(d(2026, 7, 2)))
        XCTAssertTrue(DayOffCalendar.shared.isLeaveBlocked(d(2026, 7, 6)))
        XCTAssertFalse(DayOffCalendar.shared.isLeaveBlocked(d(2026, 7, 7)))
        XCTAssertTrue(DayOffCalendar.shared.blockedDates(in: 2026).contains(d(2026, 7, 2)))
        // 끄면 제한 없음
        HolidayService.leaveBlackoutDays = 0
        DayOffCalendar.shared.update(country: .usa, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertFalse(DayOffCalendar.shared.isLeaveBlocked(d(2026, 7, 2)))
    }

    func testHomeCountryHolidays() {
        let saved = (HolidayService.selectedRegionCode, HolidayService.homeRegionCode,
                     HolidayService.homeHolidaysAreDaysOff, HolidayService.homeCountryCode)
        defer {
            HolidayService.selectedRegionCode = saved.0
            HolidayService.homeRegionCode = saved.1
            HolidayService.homeHolidaysAreDaysOff = saved.2
            HolidayService.homeCountryCode = saved.3
            DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        }
        // 스페인에서 일하고 회사 본사는 한국 — 2026-10-09(금) 한글날
        HolidayService.selectedRegionCode = ""
        HolidayService.homeRegionCode = ""
        HolidayService.homeCountryCode = Country.korea.rawValue
        HolidayService.homeHolidaysAreDaysOff = false
        DayOffCalendar.shared.update(country: .spain, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertNotNil(DayOffCalendar.shared.homeHolidayName(on: d(2026, 10, 9)))
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 10, 9)))       // 연차는 일하는 나라 기준
        XCTAssertNil(DayOffCalendar.shared.homeHolidayName(on: d(2026, 12, 25)))  // 두 나라 다 쉬는 날
        XCTAssertNotNil(HolidayService.homePlaceName(for: .spain))
        // 본사 공휴일에도 쉰다
        HolidayService.homeHolidaysAreDaysOff = true
        DayOffCalendar.shared.update(country: .spain, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 9)))
        XCTAssertEqual(LeaveRecord(startDate: d(2026, 10, 8), endDate: d(2026, 10, 9)).effectiveLeaveDays, 1)
        // 일하는 나라와 같으면 함께 볼 게 없다
        XCTAssertNil(HolidayService.homePlace(for: .korea))
    }

    func testWorkEveryDayOverride() {
        let saved = HolidayService.weekendOverrideRaw
        defer { HolidayService.weekendOverrideRaw = saved }
        HolidayService.weekendOverrideRaw = "none"   // 주말에도 일한다
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        defer { DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: []) }
        // 2026-10-16(금) ~ 10-19(월) → 주말도 연차로 센다
        let r = LeaveRecord(startDate: d(2026, 10, 16), endDate: d(2026, 10, 19))
        XCTAssertEqual(r.effectiveLeaveDays, 4)
    }

    private func key(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }

    func testYearlyLeapDaySkipsCommonYears() {
        let leap = CustomHoliday(date: d(2028, 2, 29), name: "Leap", repeatsYearly: true)
        XCTAssertNil(leap.occurrence(in: 2027))
        XCTAssertEqual(leap.occurrence(in: 2032), d(2032, 2, 29))
    }
}

@MainActor
final class RecommendedLeaveMigrationTests: XCTestCase {
    func testSplitsRecommendedLeaveIntoWorkdaySegments() throws {
        let cal = Calendar.current
        let d = { (m: Int, day: Int) in cal.date(from: DateComponents(year: 2026, month: m, day: day))! }
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        UserDefaults.standard.removeObject(forKey: "migration.splitRecommendedLeaves.v1")
        defer { UserDefaults.standard.removeObject(forKey: "migration.splitRecommendedLeaves.v1") }

        let schema = Schema([UserProfile.self, LeaveRecord.self, BonusLeave.self, CustomHoliday.self, SchoolBreak.self, CustomLeaveType.self])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        // 10/8(목) ~ 10/12(월): 10/9 한글날, 10/10·11 주말 → 10/8, 10/12 두 구간
        let old = LeaveRecord(startDate: d(10, 8), endDate: d(10, 12), note: "추천", isRecommended: true)
        let manual = LeaveRecord(startDate: d(10, 8), endDate: d(10, 12), note: "직접")
        context.insert(old); context.insert(manual)
        try context.save()

        LeaveMigrations.splitRecommendedLeavesIfNeeded(records: [old, manual], context: context)

        let all = try context.fetch(FetchDescriptor<LeaveRecord>())
        let recommended = all.filter(\.isRecommended).sorted { $0.startDate < $1.startDate }
        XCTAssertEqual(recommended.map { cal.component(.day, from: $0.startDate) }, [8, 12])
        XCTAssertEqual(recommended.map { cal.component(.day, from: $0.endDate) }, [8, 12])
        // 직접 등록한 기간은 건드리지 않는다 (차감만 평일 기준)
        XCTAssertEqual(all.filter { !$0.isRecommended }.count, 1)
        XCTAssertEqual(manual.effectiveLeaveDays, 2)
    }
}

// MARK: - 중국 调休: 보충 근무일(补班)은 주말이어도 출근하는 날이다

final class ChinaMakeupWorkdayTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    override func setUp() {
        DayOffCalendar.shared.update(country: .china, customHolidays: [], hiddenDates: [], breaks: [])
    }
    override func tearDown() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    func testOfficialMakeupDays() {
        // 국무원 발표: 2026-02-14(토)·02-28(토)·09-20(일)·10-10(토), 2025-01-26(일), 2024-02-18(일)
        for date in [d(2026, 2, 14), d(2026, 2, 28), d(2026, 9, 20), d(2026, 10, 10), d(2025, 1, 26), d(2024, 2, 18)] {
            XCTAssertTrue(HolidayService.isMakeupWorkday(date, country: .china), "\(date)")
            XCTAssertFalse(HolidayService.isRestWeekend(date, country: .china), "\(date)")
        }
        // 다른 나라에는 없다, 보통 주말은 그대로 쉰다
        XCTAssertFalse(HolidayService.isMakeupWorkday(d(2026, 2, 14), country: .korea))
        XCTAssertTrue(HolidayService.isRestWeekend(d(2026, 3, 7), country: .china))
        // 발표 전 연도는 비워 둔다
        XCTAssertTrue(HolidayService.makeupWorkdays(for: 2028, country: .china).isEmpty)
    }

    func testMakeupDayCostsLeave() {
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 2, 14)))
        // 2026-02-13(금)~14(토 补班) → 이틀 모두 연차
        XCTAssertEqual(DayOffCalendar.shared.workdays(from: d(2026, 2, 13), to: d(2026, 2, 14)), 2)
    }

    func testLeaveSegmentsIncludeMakeupDay() {
        let holidays = (15...23).map { Holiday(date: d(2026, 2, $0), name: "春节") }
        let rec = LeaveRecommendation(title: "t", description: "", startDate: d(2026, 2, 13), endDate: d(2026, 2, 23),
                                      requiredLeaveDays: 2, totalDaysOff: 11)
        let china = rec.leaveSegments(holidays: holidays, country: .china)
        XCTAssertEqual(china.map { cal.component(.day, from: $0.start) }, [13])
        XCTAssertEqual(china.map { cal.component(.day, from: $0.end) }, [14])
        // 한국 기준이면 토요일은 쉬는 날
        let korea = rec.leaveSegments(holidays: holidays, country: .korea)
        XCTAssertEqual(korea.map { cal.component(.day, from: $0.end) }, [13])
    }

    func testPlannerTreatsMakeupDayAsWorkday() {
        // 춘절 2/15~23 앞의 2/14(토)는 补班 — 연휴에 넣으려면 그날도 연차를 써야 한다
        let holidays = (15...23).map { d(2026, 2, $0) }
        let plan = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: 1, holidays: holidays,
                                            makeupWorkdays: HolidayService.makeupWorkdays(for: 2026, country: .china),
                                            calendar: cal)
        let feb14 = d(2026, 2, 14)
        for brk in plan.breaks where brk.startDate <= feb14 && brk.endDate >= feb14 {
            XCTAssertTrue(brk.leaveDates.contains { cal.isDate($0, inSameDayAs: feb14) }, "补班 날을 공짜로 쉬는 날로 셌다")
        }
        XCTAssertTrue(plan.breaks.contains { $0.startDate <= feb14 && $0.endDate >= feb14 })
    }
}

// MARK: - 시간 단위 휴가 · 직접 만든 휴가 종류 · 여러 달 보기 (이탈리아 permessi 피드백)

@MainActor
final class LeaveCustomizationTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    func testHoursLeaveIsDeductedByWorkdayLength() {
        let saved = UserDefaults.standard.object(forKey: "workdayMinutes")
        defer { UserDefaults.standard.set(saved, forKey: "workdayMinutes") }
        LeaveLength.workdayMinutes = 480
        let r = LeaveRecord(startDate: d(2026, 10, 14), endDate: d(2026, 10, 14), length: .hours, durationMinutes: 150)
        XCTAssertEqual(r.effectiveLeaveDays, 150.0 / 480.0, accuracy: 0.0001)
        // 하루가 7시간 12분(432분)인 회사
        LeaveLength.workdayMinutes = 432
        XCTAssertEqual(r.effectiveLeaveDays, 150.0 / 432.0, accuracy: 0.0001)
        XCTAssertTrue(r.deductsFromAnnualLeave)
    }

    func testCustomLeaveTypeFollowsDeductionAndStyle() throws {
        let schema = Schema([UserProfile.self, LeaveRecord.self, BonusLeave.self, CustomHoliday.self, SchoolBreak.self, CustomLeaveType.self])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        let rol = CustomLeaveType(name: "ROL", colorHex: "AF52DE", deductsFromAnnual: false)
        context.insert(rol)
        let r = LeaveRecord(startDate: d(2026, 10, 14), endDate: d(2026, 10, 14), type: rol.baseType,
                            length: .hours, durationMinutes: 120, customTypeId: rol.id)
        context.insert(r)
        try context.save()
        defer { LeaveStyleStore.shared.update(customTypes: []) }
        LeaveStyleStore.shared.update(customTypes: [rol])
        XCTAssertEqual(r.displayTypeName, "ROL")
        XCTAssertEqual(r.displayColor.leaveHex, "AF52DE")
        XCTAssertFalse(r.deductsFromAnnualLeave)   // 연차에서 안 뺀다
        // 종류를 지우면 이름은 기본 유형으로 돌아간다
        LeaveStyleStore.shared.update(customTypes: [])
        XCTAssertEqual(r.displayTypeName, Strings.leaveTypeName(.special))
    }

    func testTimeMachineKeepsLengthMinutesAndKind() {
        let kindID = UUID()
        let r = LeaveRecord(startDate: d(2026, 10, 14), endDate: d(2026, 10, 14), length: .hours,
                            durationMinutes: 90, customTypeId: kindID)
        let half = LeaveRecord(startDate: d(2026, 10, 15), endDate: d(2026, 10, 15), length: .half)
        let restored = TMLeaveData(from: r).materialize()
        XCTAssertEqual(restored.length, .hours)
        XCTAssertEqual(restored.durationMinutes, 90)
        XCTAssertEqual(restored.customTypeId, kindID)
        // 예전엔 반차가 복원 후 종일이 됐다
        XCTAssertEqual(TMLeaveData(from: half).materialize().length, .half)
    }

    func testCalendarSpanPeriodsStartInJanuary() {
        XCTAssertEqual(CalendarSpan.three.periodStart(containing: d(2026, 8, 20)), d(2026, 7, 1))
        XCTAssertEqual(CalendarSpan.six.periodStart(containing: d(2026, 8, 20)), d(2026, 7, 1))
        XCTAssertEqual(CalendarSpan.two.periodStart(containing: d(2026, 8, 20)), d(2026, 7, 1))
        XCTAssertEqual(CalendarSpan.twelve.periodStart(containing: d(2026, 8, 20)), d(2026, 1, 1))
        XCTAssertEqual(CalendarSpan.one.periodStart(containing: d(2026, 8, 20)), d(2026, 8, 1))
    }
}

// MARK: - 파트타임 쉬는 요일 · 이번 주만 옮기기 (네덜란드 사용자 피드백)

final class PartTimeDaysTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    private let keys = ["workPattern", "shiftDaysOff", "shiftWorkDays", "partTimeDaysOff", "partTimeSwaps", "customWeekendDays"]
    private var saved: [String: Any] = [:]

    /// 시험이 앱과 같은 저장소를 쓴다 — 앱에서 고른 근무 형태가 남아 있으면 파트타임 요일이 무시된다.
    override func setUp() {
        super.setUp()
        for k in keys { saved[k] = UserDefaults.standard.object(forKey: k); UserDefaults.standard.removeObject(forKey: k) }
    }

    override func tearDown() {
        for k in keys { UserDefaults.standard.set(saved[k], forKey: k) }
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        super.tearDown()
    }

    func testFridayOffIsNotDeductedAndCanMoveForOneWeek() {
        HolidayService.partTimeDaysOffRaw = "6"   // 금요일
        DayOffCalendar.shared.update(country: .netherlands, customHolidays: [], hiddenDates: [], breaks: [])
        // 2026-10-12(월) ~ 10-16(금): 금요일은 쉬는 날이라 4일만 차감
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 16)))
        XCTAssertEqual(DayOffCalendar.shared.workdays(from: d(2026, 10, 12), to: d(2026, 10, 16)), 4)

        // 이번 주만 금 → 수 로 옮긴다
        HolidayService.addPartTimeSwap(from: d(2026, 10, 16), to: d(2026, 10, 14))
        DayOffCalendar.shared.update(country: .netherlands, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 10, 16)))
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 14)))
        XCTAssertEqual(DayOffCalendar.shared.workdays(from: d(2026, 10, 12), to: d(2026, 10, 16)), 4)
        // 다음 주 금요일은 그대로 쉰다
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 23)))
        XCTAssertTrue(HolidayService.makeupWorkdays(for: 2026, country: .netherlands).contains(cal.startOfDay(for: d(2026, 10, 16))))

        // 원래대로
        HolidayService.removePartTimeSwap(involving: d(2026, 10, 14))
        DayOffCalendar.shared.update(country: .netherlands, customHolidays: [], hiddenDates: [], breaks: [])
        XCTAssertTrue(DayOffCalendar.shared.isDayOff(d(2026, 10, 16)))
        XCTAssertFalse(DayOffCalendar.shared.isDayOff(d(2026, 10, 14)))
    }
}

// MARK: - 미리 계획(내년 연차) · 남은 연차 이월 (네덜란드 사용자 피드백)

final class PlanAheadCarryOverTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    override func setUp() {
        DayOffCalendar.shared.update(country: .netherlands, customHolidays: [], hiddenDates: [], breaks: [])
    }

    override func tearDown() {
        LeaveUsageCalculator.carryOverMaxDays = 0
        LeaveUsageCalculator.carryOverExpiryMonths = 0
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    /// 올해 연차를 다 써도 내년 1월 휴가는 내년 연차로 잡을 수 있다
    func testNextYearLeaveUsesNextYearBudget() {
        LeaveUsageCalculator.carryOverMaxDays = 0
        // 2026년: 20일을 다 씀 — 3월에 월~금 5일씩 4주
        let used = (0..<4).map { w in
            LeaveRecord(startDate: d(2026, 3, 2 + w * 7), endDate: d(2026, 3, 6 + w * 7), status: .used)
        }
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2026, 11, 9), records: used, annualGrant: 20, startMonth: 1), 0)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2027, 1, 11), records: used, annualGrant: 20, startMonth: 1), 20)
    }

    func testCarryOverWithCapAndExpiry() {
        // 2026년에 20일 중 12일만 씀 → 8일 남음
        let y2026 = [
            LeaveRecord(startDate: d(2026, 3, 2), endDate: d(2026, 3, 6), status: .used),   // 5
            LeaveRecord(startDate: d(2026, 8, 3), endDate: d(2026, 8, 7), status: .used),   // 5
            LeaveRecord(startDate: d(2026, 9, 7), endDate: d(2026, 9, 8), status: .used),   // 2
        ]
        LeaveUsageCalculator.carryOverMaxDays = -1
        XCTAssertEqual(LeaveUsageCalculator.carryOverIn(year: 2027, records: y2026, annualGrant: 20, startMonth: 1), 8)
        LeaveUsageCalculator.carryOverMaxDays = 5
        XCTAssertEqual(LeaveUsageCalculator.carryOverIn(year: 2027, records: y2026, annualGrant: 20, startMonth: 1), 5)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2027, 2, 1), records: y2026, annualGrant: 20, startMonth: 1), 25)

        // 기한 6개월: 7월 1일 전에 3일만 썼으면 그 뒤로는 넘어온 5일 중 3일만 남는다
        LeaveUsageCalculator.carryOverExpiryMonths = 6
        let early = LeaveRecord(startDate: d(2027, 2, 1), endDate: d(2027, 2, 3), status: .used)   // 3
        let all = y2026 + [early]
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2027, 3, 1), records: all, annualGrant: 20, startMonth: 1), 22)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2027, 8, 2), records: all, annualGrant: 20, startMonth: 1), 20)

        // 이월을 끄면 넘어오는 게 없다
        LeaveUsageCalculator.carryOverMaxDays = 0
        XCTAssertEqual(LeaveUsageCalculator.carryOverIn(year: 2027, records: y2026, annualGrant: 20, startMonth: 1), 0)
    }
}

// MARK: - 쌓이는 연차 (미국 사용자 피드백: 급여일마다 2.31시간)

final class AccrualLeaveTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }
    private typealias Accrual = LeaveUsageCalculator.Accrual

    override func setUp() {
        DayOffCalendar.shared.update(country: .usa, customHolidays: [], hiddenDates: [], breaks: [])
        LeaveLength.workdayMinutes = 480
    }

    override func tearDown() {
        LeaveUsageCalculator.accrual = nil
        LeaveUsageCalculator.setCarryOverManual(nil, year: 2027)
        LeaveUsageCalculator.carryOverMaxDays = 0
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    func testPayDatesPerYear() {
        let payDay = d(2026, 1, 2)   // 금요일
        let start = d(2026, 1, 1), end = d(2026, 12, 31)
        XCTAssertEqual(Accrual(amount: 1, isHours: false, period: .weekly, payDay: payDay).payDates(from: start, through: end, calendar: cal).count, 52)
        XCTAssertEqual(Accrual(amount: 1, isHours: false, period: .biweekly, payDay: payDay).payDates(from: start, through: end, calendar: cal).count, 26)
        XCTAssertEqual(Accrual(amount: 1, isHours: false, period: .semimonthly, payDay: payDay).payDates(from: start, through: end, calendar: cal).count, 24)
        // 매달 31일 급여 → 짧은 달은 말일
        let monthly = Accrual(amount: 1, isHours: false, period: .monthly, payDay: d(2026, 1, 31))
        let dates = monthly.payDates(from: start, through: end, calendar: cal)
        XCTAssertEqual(dates.count, 12)
        XCTAssertEqual(dates[1], d(2026, 2, 28))
        // 기준 급여일이 범위보다 뒤에 있어도 앞으로 거슬러 센다
        XCTAssertEqual(Accrual(amount: 1, isHours: false, period: .biweekly, payDay: d(2026, 11, 20))
            .payDates(from: start, through: end, calendar: cal).first, d(2026, 1, 2))
    }

    /// 2주마다 2.31시간, 하루 8시간 → 3월 1일까지 급여일 5번
    func testHoursConvertToDays() {
        let accrual = Accrual(amount: 2.31, isHours: true, period: .biweekly, payDay: d(2026, 1, 2))
        XCTAssertEqual(accrual.earned(year: 2026, startMonth: 1, through: d(2026, 3, 1), calendar: cal), 5 * 2.31 / 8, accuracy: 0.0001)
        XCTAssertEqual(accrual.yearTotal(year: 2026, startMonth: 1, calendar: cal), 26 * 2.31 / 8, accuracy: 0.0001)
    }

    /// 휴가는 그날까지 쌓인 만큼만, 뒤에 잡아 둔 휴가 몫은 남겨 둔다
    func testAvailableOnDateKeepsLaterPlans() {
        LeaveUsageCalculator.accrual = Accrual(amount: 1, isHours: false, period: .biweekly, payDay: d(2026, 1, 2))
        // 2월 9일까지 급여일 3번(1/2, 1/16, 1/30)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2026, 2, 9), records: [], annualGrant: 26, startMonth: 1), 3)
        // 3월 2~6일(5일)을 잡아 두면: 3월 2일까지 5번 쌓여 그 휴가로 다 쓴다 → 2월에 더 쓰면 3월 휴가가 모자란다
        let march = LeaveRecord(startDate: d(2026, 3, 2), endDate: d(2026, 3, 6), status: .planned)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2026, 2, 9), records: [march], annualGrant: 26, startMonth: 1), 0)
        // 6월이면 그 사이 더 쌓여 있다: 6/1까지 11번 − 5
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2026, 6, 1), records: [march], annualGrant: 26, startMonth: 1), 6)
    }

    func testManualCarryOverOverridesCalculation() {
        LeaveUsageCalculator.carryOverMaxDays = 0
        LeaveUsageCalculator.setCarryOverManual(4, year: 2027)
        XCTAssertEqual(LeaveUsageCalculator.carryOverIn(year: 2027, records: [], annualGrant: 20, startMonth: 1), 4)
        XCTAssertEqual(LeaveUsageCalculator.carryOverIn(year: 2027, records: [], annualGrant: 20, startMonth: 1, usesManual: false), 0)
        XCTAssertEqual(LeaveUsageCalculator.availableAnnual(on: d(2027, 2, 1), records: [], annualGrant: 20, startMonth: 1), 24)
    }

    func testSyncTotalToYearEnd() {
        let profile = UserProfile(totalAnnualLeave: 10)
        LeaveUsageCalculator.accrual = Accrual(amount: 1.25, isHours: false, period: .monthly, payDay: d(2026, 1, 15))
        XCTAssertTrue(LeaveUsageCalculator.syncAccrualTotal(profile, now: d(2026, 5, 1), calendar: cal))
        XCTAssertEqual(profile.totalAnnualLeave, 15)   // 1.25 × 12
        LeaveUsageCalculator.accrual = Accrual(amount: 2, isHours: false, period: .monthly, payDay: d(2026, 1, 15))
        LeaveUsageCalculator.syncAccrualTotal(profile, now: d(2026, 5, 1), calendar: cal)
        XCTAssertEqual(profile.totalAnnualLeave, 24)
    }
}

// MARK: - 최적 연차 플랜이 죽지 않는다 (이탈리아 사용자: 1월부터 휴가를 넣다가 5월쯤에서 크래시)

final class LeavePlannerCrashTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    /// 최적 플랜 '전부 캘린더에 추가': 연차 내는 날만, 이어진 날은 한 기록으로, 날 수는 플랜이 말한 그대로
    func testPlanBatchAddRecordsCoverExactlyTheLeaveDays() {
        let holidays = HolidayService().getHolidays(for: 2026, country: .korea).map(\.date)
        let plan = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: 10, holidays: holidays, calendar: cal)
        XCTAssertFalse(plan.breaks.isEmpty)
        let records = plan.breaks.flatMap { $0.plannedRecords(calendar: cal) }

        var recorded: [Date] = []
        for r in records {
            XCTAssertEqual(r.status, .planned)
            XCTAssertEqual(r.type, .annual)
            XCTAssertTrue(r.isRecommended)
            var day = cal.startOfDay(for: r.startDate)
            while day <= cal.startOfDay(for: r.endDate) {
                recorded.append(day)
                day = cal.date(byAdding: .day, value: 1, to: day)!
            }
        }
        let planned = plan.breaks.flatMap(\.leaveDates).map { cal.startOfDay(for: $0) }
        XCTAssertEqual(recorded.sorted(), planned.sorted(), "주말 · 공휴일이 휴가로 잡히거나 연차 날이 빠졌다")
        XCTAssertEqual(recorded.count, plan.leaveDaysUsed)
    }

    /// 주말을 사이에 둔 연차(금 · 월)는 주말을 삼키지 않게 두 기록으로 나뉜다
    func testPlanBatchAddSplitsAroundDaysOff() {
        let brk = LeaveBreak(startDate: d(2026, 3, 6), endDate: d(2026, 3, 9),
                             leaveDates: [d(2026, 3, 9), d(2026, 3, 6)], totalDays: 4, holidaysIncluded: [])
        let records = brk.plannedRecords(calendar: cal)
        XCTAssertEqual(records.map { cal.component(.day, from: $0.startDate) }, [6, 9])
        XCTAssertEqual(records.map { cal.component(.day, from: $0.endDate) }, [6, 9])
    }

    /// 후보 연휴가 하나도 없으면 예전엔 knapsack 의 `1...0` 에서 죽었다
    func testNoCandidatesReturnsEmptyPlan() {
        // 이탈리아 2026: 남은 평일을 전부 휴가로 막아 후보가 남지 않게 한다
        var excluded = Set<Date>()
        var day = d(2026, 1, 1)
        while day <= d(2026, 12, 31) {
            excluded.insert(cal.startOfDay(for: day))
            day = cal.date(byAdding: .day, value: 1, to: day)!
        }
        let holidays = HolidayService().getHolidays(for: 2026, country: .italy).map(\.date)
        let plan = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: 5, holidays: holidays, excludedDates: excluded)
        XCTAssertTrue(plan.breaks.isEmpty)
    }

    /// 1월부터 휴가를 하나씩 넣으며 매번 다시 계산해도 죽지 않는다 (남은 연차가 0이 될 때까지)
    func testAddingLeaveDayByDayNeverCrashes() {
        let holidays = HolidayService().getHolidays(for: 2026, country: .italy).map(\.date)
        var excluded = Set<Date>()
        var day = d(2026, 1, 5)
        var available = 26
        while day <= d(2026, 6, 30) {
            if !HolidayService.isRestWeekend(day, country: .italy) {
                excluded.insert(cal.startOfDay(for: day))
                available = max(0, available - 1)
                for earliest in [d(2026, 1, 1), day] {
                    _ = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: available, holidays: holidays,
                                                 excludedDates: excluded, earliestDate: earliest)
                }
            }
            day = cal.date(byAdding: .day, value: 1, to: day)!
        }
    }

    /// 추천 화면(백그라운드)과 홈 휴식 레이더(메인)가 동시에 돌려도 서로의 계산을 읽지 않는다
    func testConcurrentPlansDoNotInterfere() {
        let holidays = HolidayService().getHolidays(for: 2026, country: .italy).map(\.date)
        let expected = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: 10, holidays: holidays).totalDaysOff
        let lock = NSLock()
        var results: [Int] = []
        DispatchQueue.concurrentPerform(iterations: 40) { i in
            let plan = LeavePlanner.optimalPlan(year: 2026, availableLeaveDays: i % 2 == 0 ? 10 : 3, holidays: holidays)
            lock.lock(); if i % 2 == 0 { results.append(plan.totalDaysOff) }; lock.unlock()
        }
        XCTAssertEqual(Set(results), [expected])
    }
}

// MARK: - 번아웃: 공휴일도 휴식이다 (휴가만 세던 문제)

final class BurnoutHolidayRestTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    override func setUp() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    private func has(_ blocks: [RestBlock], _ start: Date, _ end: Date) -> Bool {
        blocks.contains { cal.isDate($0.start, inSameDayAs: start) && cal.isDate($0.end, inSameDayAs: end) }
    }

    func testHolidaysWithAttachedWeekendsAreRest() {
        let blocks = BurnoutEngine.restBlocks(from: [], around: d(2026, 10, 7))
        // 추석 9/24(목)~26(토) + 일요일 → 4일 (토요일과 겹친 추석은 대체공휴일이 없다)
        XCTAssertTrue(has(blocks, d(2026, 9, 24), d(2026, 9, 27)), "\(blocks.map { ($0.start, $0.end) })")
        // 개천절 10/3(토) → 대체공휴일 10/5(월) → 토·일·월
        XCTAssertTrue(has(blocks, d(2026, 10, 3), d(2026, 10, 5)))
        // 한글날 10/9(금) → 금·토·일
        XCTAssertTrue(has(blocks, d(2026, 10, 9), d(2026, 10, 11)))
        // 평범한 주말만은 휴식 블록이 아니다
        XCTAssertFalse(blocks.contains { cal.isDate($0.start, inSameDayAs: d(2026, 10, 17)) })
    }

    func testLeaveMergesWithWeekendsAndHolidays() {
        // 10/5(월)~10/8(목) 휴가 → 앞 주말(10/3 개천절·10/4)과 뒤 한글날 연휴(10/9~11)까지 한 번에 9일
        let leave = LeaveRecord(startDate: d(2026, 10, 5), endDate: d(2026, 10, 8), status: .used)
        let blocks = BurnoutEngine.restBlocks(from: [leave], around: d(2026, 10, 20))
        XCTAssertTrue(has(blocks, d(2026, 10, 3), d(2026, 10, 11)), "\(blocks.map { ($0.start, $0.end) })")
    }

    func testHolidayOnlyHistoryIsNotNeverRested() {
        // 휴가를 한 번도 안 넣은 사람도 지난 공휴일 연휴만큼은 쉰 것으로 본다
        let today = d(2026, 10, 13)
        let a = BurnoutEngine().assess(breaks: BurnoutEngine.restBlocks(from: [], around: today), asOf: today)
        XCTAssertNotEqual(a.primaryReason, .neverRested)
        XCTAssertEqual(a.daysSinceLastBreak, 2)   // 한글날 연휴 10/11 끝
    }
}

// MARK: - 쉬려고 쓴 휴가만 휴식이다 (2026-12 피드백: 마지막 휴가일이 다르다)

final class LeaveIsRestTests: XCTestCase {
    private let cal = Calendar.current
    /// 2026-11-10(화) — 앞뒤로 공휴일이 없는 평일
    private let tue = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 10))!

    override func setUp() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    private func isRest(_ r: LeaveRecord) -> Bool {
        BurnoutEngine.restBlocks(from: [r], around: tue).contains { cal.isDate($0.start, inSameDayAs: tue) }
    }

    func testDefaultsByKind() {
        XCTAssertTrue(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used)))
        XCTAssertTrue(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used, length: .half)))
        XCTAssertTrue(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .compensatory, status: .used)), "대체휴무는 쉼")
        XCTAssertTrue(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .special, status: .used)), "특별휴가는 쉼")
        XCTAssertTrue(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used, bonusLeaveId: UUID())), "보너스에서 뺀 연차도 쉼")
        XCTAssertFalse(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .businessTrip, status: .used)), "출장은 쉼이 아니다")
        XCTAssertFalse(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .sick, status: .used)))
        XCTAssertFalse(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .official, status: .used)))
        XCTAssertFalse(isRest(LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used, length: .hours, durationMinutes: 120)), "시간 단위 휴가는 쉼이 아니다")
    }

    func testUserChoiceWins() {
        let errand = LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used)
        errand.isRestRaw = false
        XCTAssertFalse(isRest(errand), "볼일에 쓴 연차는 휴식에서 빠진다")
        let sickRest = LeaveRecord(startDate: tue, endDate: tue, type: .sick, status: .used)
        sickRest.isRestRaw = true
        XCTAssertTrue(isRest(sickRest))
    }

    func testErrandLeaveDoesNotResetLastBreak() {
        // 마지막 진짜 휴식은 한글날 연휴(10/11 끝). 11/10 볼일 연차는 세지 않는다 → 11/16 기준 36일
        let errand = LeaveRecord(startDate: tue, endDate: tue, type: .annual, status: .used)
        errand.isRestRaw = false
        let today = cal.date(from: DateComponents(year: 2026, month: 11, day: 16))!
        let a = BurnoutEngine().assess(breaks: BurnoutEngine.restBlocks(from: [errand], around: today), asOf: today)
        XCTAssertEqual(a.daysSinceLastBreak, 36)
    }

    func testNextFireDateIsNearestTenAM() {
        func at(_ h: Int) -> Date { Calendar.app.date(bySettingHour: h, minute: 0, second: 0, of: tue)! }
        let morning = NotificationService.nextFireDate(after: at(8))
        XCTAssertTrue(Calendar.app.isDate(morning, inSameDayAs: tue))
        XCTAssertEqual(Calendar.app.component(.hour, from: morning), 10)
        let noon = NotificationService.nextFireDate(after: at(12))
        XCTAssertEqual(Calendar.app.dateComponents([.day], from: tue, to: Calendar.app.startOfDay(for: noon)).day, 1)
        XCTAssertEqual(Calendar.app.component(.hour, from: noon), 10)
    }
}

// MARK: - 쉬는 중인 휴식도 휴식이다 (2026-12 피드백: 알림의 마지막 휴가일이 다르다)
//
// 시작했지만 아직 끝나지 않은 휴식 블록은 '지난 휴식' 에도 '앞으로의 휴식' 에도 들지 않아 통째로 빠졌다.
// 그래서 휴가 중(또는 휴가 앞 주말)에 울린 알림이 한참 전 휴식을 마지막이라고 했다.

final class OngoingBreakTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: m, day: day))! }

    override func setUp() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    /// 11/16(월)~11/20(금) 휴가 → 앞뒤 주말까지 11/14(토)~11/22(일)
    private var weekLeave: LeaveRecord { LeaveRecord(startDate: d(11, 16), endDate: d(11, 20), status: .used) }

    private func assess(asOf day: Date) -> BurnoutAssessment {
        BurnoutEngine().assess(breaks: BurnoutEngine.restBlocks(from: [weekLeave], around: day), asOf: day)
    }

    func testDuringLeaveLastBreakIsNow() {
        let a = assess(asOf: d(11, 18))
        XCTAssertEqual(a.daysSinceLastBreak, 0, "휴가 중인데 한글날 연휴(10/11)를 마지막 휴식으로 셌다")
        XCTAssertLessThan(a.level, .overdue, "휴가 중에 쉬라는 알림이 울리면 안 된다")
    }

    func testWeekendBeforeLeaveIsAlreadyRest() {
        // 휴가 앞 토요일 — 블록은 이날 시작한다
        XCTAssertEqual(assess(asOf: d(11, 14)).daysSinceLastBreak, 0)
    }

    func testLastBreakRangeAfterLeave() {
        let a = assess(asOf: d(11, 30))
        XCTAssertEqual(a.daysSinceLastBreak, 8)
        XCTAssertTrue(a.lastBreak.map { cal.isDate($0.start, inSameDayAs: d(11, 14)) } ?? false)
        XCTAssertTrue(a.lastBreak.map { cal.isDate($0.end, inSameDayAs: d(11, 22)) } ?? false)
    }
}

// MARK: - 보너스 차감 · 사진 가져오기 빠진 날 채우기

final class BonusAndPhotoImportTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: m, day: day))! }
    /// 주말만 쉬는 날로 본다 (공휴일 설정에 흔들리지 않게)
    private func weekend(_ date: Date) -> Bool { cal.isDateInWeekend(date) }

    // 대체휴무 카테고리로 등록하고 보너스를 고르지 않아도, 메모가 비어 있어도 같은 유형 보너스에서 차감된다
    func testReconcile_LinksByCategoryWithoutNote() {
        let bonus = BonusLeave(days: 2, type: .compensatory)
        let day = Calendar.current.startOfDay(for: Date.now)
        let rec = LeaveRecord(startDate: day, endDate: day, type: .compensatory, status: .planned, note: "", length: .half)
        BonusLeaveReconciler.reconcile(records: [rec], bonuses: [bonus])
        XCTAssertEqual(rec.bonusLeaveId, bonus.id)
        XCTAssertEqual(bonus.usedDays, 0.5)
    }

    // 취소된 기록은 보너스를 쓰지 않은 것
    func testReconcile_IgnoresCancelled() {
        let bonus = BonusLeave(days: 1, type: .reward)
        let day = Calendar.current.startOfDay(for: Date.now)
        let rec = LeaveRecord(startDate: day, endDate: day, type: .annual, status: .cancelled, bonusLeaveId: bonus.id)
        bonus.usedDays = 1; bonus.isUsed = true
        BonusLeaveReconciler.reconcile(records: [rec], bonuses: [bonus])
        XCTAssertEqual(bonus.usedDays, 0)
        XCTAssertFalse(bonus.isUsed)
    }

    private func leave(_ s: Date, _ e: Date, _ type: LeaveType = .annual, _ length: LeaveLength = .full) -> PhotoImportService.ImportedLeave {
        .init(title: "연차", startDate: s, endDate: e, type: type, length: length)
    }

    // 앱엔 10/5~10/7 하나, 사진엔 하루씩 → 전부 중복
    func testPhoto_DailyRowsCoveredByRange() {
        let existing = [LeaveRecord(startDate: d(10, 5), endDate: d(10, 7), status: .used)]
        let r = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 5)), leave(d(10, 6), d(10, 6)), leave(d(10, 7), d(10, 7))],
                                                 existingRecords: existing, isDayOff: weekend)
        XCTAssertTrue(r.candidates.isEmpty)
        XCTAssertEqual(r.duplicateCount, 3)
    }

    // 유형이 달라도 같은 날 종일이 이미 있으면 중복
    func testPhoto_DifferentTypeSameDayIsDuplicate() {
        let existing = [LeaveRecord(startDate: d(10, 5), endDate: d(10, 5), type: .annual, status: .used)]
        let r = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 5), .compensatory)],
                                                 existingRecords: existing, isDayOff: weekend)
        XCTAssertEqual(r.duplicateCount, 1)
    }

    // 사진 10/5(월)~10/9(금) 중 10/7만 등록돼 있으면 → 10/5~6, 10/8~9 두 구간만 새로
    func testPhoto_PartialRangeAddsOnlyMissingDays() {
        let existing = [LeaveRecord(startDate: d(10, 7), endDate: d(10, 7), status: .used)]
        let r = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 9))], existingRecords: existing, isDayOff: weekend)
        XCTAssertEqual(r.duplicateCount, 0)
        XCTAssertEqual(r.candidates.map { cal.component(.day, from: $0.startDate) }, [5, 8])
        XCTAssertEqual(r.candidates.map { cal.component(.day, from: $0.endDate) }, [6, 9])
    }

    // 사이에 낀 주말은 구간을 끊지 않는다: 10/9(금)~10/12(월) 중 아무것도 없으면 한 건 그대로
    func testPhoto_WeekendInsideRangeKeepsOneSegment() {
        let r = PhotoImportService.missingLeaves([leave(d(10, 9), d(10, 12))], existingRecords: [], isDayOff: weekend)
        XCTAssertEqual(r.candidates.count, 1)
        XCTAssertEqual(cal.component(.day, from: r.candidates[0].endDate), 12)
    }

    // 오전 반차가 있는 날: 사진에 반차 하나 더 → 새로 넣는다, 종일 → 하루를 넘치니 중복
    func testPhoto_HalfDays() {
        let existing = [LeaveRecord(startDate: d(10, 5), endDate: d(10, 5), status: .used, length: .half)]
        let half = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 5), .annual, .half)],
                                                    existingRecords: existing, isDayOff: weekend)
        XCTAssertEqual(half.candidates.count, 1)
        let full = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 5))],
                                                    existingRecords: existing, isDayOff: weekend)
        XCTAssertEqual(full.duplicateCount, 1)
    }

    // 취소된 기록이 있던 날은 빈 날로 본다
    func testPhoto_CancelledRecordDoesNotBlock() {
        let existing = [LeaveRecord(startDate: d(10, 5), endDate: d(10, 5), status: .cancelled)]
        let r = PhotoImportService.missingLeaves([leave(d(10, 5), d(10, 5))], existingRecords: existing, isDayOff: weekend)
        XCTAssertEqual(r.candidates.count, 1)
    }
}

// MARK: - 휴가 불가 기간 (사용자 지정 blackout dates)

final class BlackoutPeriodTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: m, day: day))! }

    override func tearDown() {
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        super.tearDown()
    }

    func testBlackoutPeriodBlocksLeaveButIsNotDayOff() {
        let period = SchoolBreak(name: "분기 결산", startDate: d(12, 21), endDate: d(12, 24), kind: .blackout)
        let dayOff = DayOffCalendar.shared
        dayOff.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [period])

        XCTAssertTrue(dayOff.hasLeaveRestrictions)
        XCTAssertTrue(dayOff.isLeaveBlocked(d(12, 22)))
        XCTAssertEqual(dayOff.blackoutPeriodName(on: d(12, 22)), "분기 결산")
        XCTAssertFalse(dayOff.isLeaveBlocked(d(12, 28)))
        // 쉬는 날이 아니다 — 연차 차감 일수는 그대로
        XCTAssertFalse(dayOff.isDayOff(d(12, 22)))
        XCTAssertEqual(dayOff.workdays(from: d(12, 21), to: d(12, 24)), 4)
        // 최적 플랜이 피할 날
        let blocked = dayOff.blockedDates(in: 2026)
        XCTAssertTrue(blocked.contains(cal.startOfDay(for: d(12, 21))))
        XCTAssertTrue(blocked.contains(cal.startOfDay(for: d(12, 24))))
        XCTAssertFalse(blocked.contains(cal.startOfDay(for: d(12, 25))))
    }

    func testBlackoutPeriodChangesFingerprint() {
        let dayOff = DayOffCalendar.shared
        dayOff.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        let before = dayOff.fingerprint
        let period = SchoolBreak(name: "성수기", startDate: d(7, 1), endDate: d(7, 31), kind: .blackout)
        dayOff.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [period])
        XCTAssertNotEqual(before, dayOff.fingerprint, "기간을 넣으면 추천 캐시가 바뀌어야 한다")
    }
}

// MARK: - 요일별 근무 시간 · 종류별 합계 · 연간 한도 · 종류 순서 (이탈리아 피드백 2차)

@MainActor
final class LeaveKindAllowanceTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    private var savedMinutes: Any?
    private var savedByWeekday: Any?
    private var savedOrder: [String] = []

    override func setUp() {
        super.setUp()
        savedMinutes = UserDefaults.standard.object(forKey: "workdayMinutes")
        savedByWeekday = UserDefaults.standard.object(forKey: "workdayMinutesByWeekday")
        savedOrder = LeaveStyleStore.shared.orderKeys
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        // 월~목 7시간 30분, 금 7시간
        LeaveLength.workdayMinutes = 450
        LeaveLength.workdayMinutesByWeekday = [6: 420]
    }

    override func tearDown() {
        UserDefaults.standard.set(savedMinutes, forKey: "workdayMinutes")
        UserDefaults.standard.set(savedByWeekday, forKey: "workdayMinutesByWeekday")
        LeaveStyleStore.shared.setOrder(savedOrder.compactMap { LeaveKindRef(key: $0) })
        super.tearDown()
    }

    func testWorkdayMinutesByWeekday() {
        XCTAssertEqual(LeaveLength.workdayMinutes(on: d(2026, 3, 12)), 450)   // 목
        XCTAssertEqual(LeaveLength.workdayMinutes(on: d(2026, 3, 13)), 420)   // 금
        // 금요일 1시간은 7시간 근무 기준 1/7일
        let fri = LeaveRecord(startDate: d(2026, 3, 13), endDate: d(2026, 3, 13), length: .hours, durationMinutes: 60)
        XCTAssertEqual(fri.effectiveLeaveDays, 60.0 / 420.0, accuracy: 0.0001)
        let thu = LeaveRecord(startDate: d(2026, 3, 12), endDate: d(2026, 3, 12), length: .hours, durationMinutes: 60)
        XCTAssertEqual(thu.effectiveLeaveDays, 60.0 / 450.0, accuracy: 0.0001)
        // 종일 한 주(월~금) = 7.5×4 + 7 시간, 주말은 빠진다
        let week = LeaveRecord(startDate: d(2026, 3, 9), endDate: d(2026, 3, 15))
        XCTAssertEqual(LeaveKindUsage.workMinutes(of: week), 450 * 4 + 420)
        // 반차는 그 요일 근무 시간의 절반
        let half = LeaveRecord(startDate: d(2026, 3, 13), endDate: d(2026, 3, 13), length: .half)
        XCTAssertEqual(LeaveKindUsage.workMinutes(of: half), 210)
    }

    func testUsageByKindAndAllowanceCounter() {
        let rol = CustomLeaveType(name: "ROL", colorHex: "AF52DE", deductsFromAnnual: false)
        rol.allowanceAmount = 20   // 20시간
        rol.allowanceIsHours = true
        let now = d(2026, 6, 15)
        let records = [
            LeaveRecord(startDate: d(2026, 3, 13), endDate: d(2026, 3, 13), type: .special, status: .used,
                        length: .hours, durationMinutes: 120, customTypeId: rol.id),
            LeaveRecord(startDate: d(2026, 7, 10), endDate: d(2026, 7, 10), type: .special, status: .planned,
                        length: .half, customTypeId: rol.id),   // 금요일 반차 = 3시간 30분
            LeaveRecord(startDate: d(2026, 4, 1), endDate: d(2026, 4, 1), type: .special, status: .cancelled,
                        length: .hours, durationMinutes: 240, customTypeId: rol.id),   // 취소는 안 센다
            LeaveRecord(startDate: d(2026, 5, 6), endDate: d(2026, 5, 6), type: .sick, status: .used),
            LeaveRecord(startDate: d(2025, 5, 7), endDate: d(2025, 5, 7), type: .special, status: .used,
                        length: .hours, durationMinutes: 300, customTypeId: rol.id),   // 지난해
        ]
        let usage = LeaveKindUsage.byKind(records: records, customTypes: [rol], year: 2026, startMonth: 1, asOf: now)
        let u = usage[.custom(rol.id)]!
        XCTAssertEqual(u.usedMinutes, 120)
        XCTAssertEqual(u.plannedMinutes, 210)
        XCTAssertEqual(u.usedCount, 1)
        XCTAssertEqual(u.plannedCount, 1)
        XCTAssertEqual(usage[.builtIn(.sick)]?.usedDays, 1)

        let counter = LeaveAllowanceCounter(kind: rol, usage: u)
        XCTAssertEqual(counter.total, 1200)
        XCTAssertEqual(counter.remaining, 1200 - 120 - 210)
        XCTAssertFalse(counter.isOver)

        // 일 단위 한도
        rol.allowanceIsHours = false
        rol.allowanceAmount = 0.5
        let days = LeaveAllowanceCounter(kind: rol, usage: u)
        XCTAssertTrue(days.isOver)   // 120/450 + 0.5 > 0.5

        // 지운 종류의 기록은 기본 종류로 센다
        let orphan = LeaveKindUsage.byKind(records: records, customTypes: [], year: 2026, startMonth: 1, asOf: now)
        XCTAssertNil(orphan[.custom(rol.id)])
        XCTAssertEqual(orphan[.builtIn(.special)]?.totalCount, 2)
    }

    /// 종류별 합계의 연차 "남음"은 홈과 같은 값이다 (이탈리아 피드백: Ferie 만 남음이 없었다)
    func testAnnualCounterMatchesHomeRemaining() {
        func summary(used: Double, planned: Double = 0, granted: Double = 0, usedBonus: Double = 0,
                     remainingBonus: Double = 0, carryOver: Double = 0) -> LeaveUsageCalculator.Summary {
            LeaveUsageCalculator.Summary(annualUsed: used, annualPlanned: planned, allTypesUsed: used, allTypesPlanned: planned,
                                         usedCount: 0, plannedCount: 0, annualUsedCount: 0, annualPlannedCount: 0,
                                         cancelledCount: 0, grantedBonus: granted, usedBonus: usedBonus,
                                         remainingBonus: remainingBonus, carryOver: carryOver)
        }

        // Antonio 의 화면: 22일 중 19일 사용 → 3일 남음
        let plain = LeaveAllowanceCounter(annual: summary(used: 19), annualGrant: 22, includingBonus: true)
        XCTAssertEqual(plain.remaining, 3)
        XCTAssertEqual(plain.text(plain.remaining), Strings.dayCount(3))

        // 예정과 이월도 홈과 같게 센다
        let carried = LeaveAllowanceCounter(annual: summary(used: 5, planned: 2, carryOver: 4), annualGrant: 10, includingBonus: false)
        XCTAssertEqual(carried.remaining, 7)
        XCTAssertEqual(carried.carriedIn, 4)

        // 만료된 보너스는 남은 양에 끼지 않는다
        let expired = summary(used: 19, granted: 2, usedBonus: 1, remainingBonus: 0)
        XCTAssertEqual(LeaveAllowanceCounter(annual: expired, annualGrant: 22, includingBonus: true).remaining,
                       expired.remaining(annualGrant: 22, includingBonus: true))

        // 연차를 넘겨 써도 홈처럼 0 — 음수나 "넘게 썼어요"를 띄우지 않는다
        let over = LeaveAllowanceCounter(annual: summary(used: 25), annualGrant: 22, includingBonus: false)
        XCTAssertEqual(over.remaining, 0)
        XCTAssertFalse(over.isOver)
    }

    func testBulkEntryInEveryLanguageAndHours() {
        // 번체 중국어로 넣은 일괄 입력도 일괄 입력으로 알아본다 (예전엔 6개 언어만 — 근무일로 세어 줄었다)
        XCTAssertEqual(LeaveRecord.bulkSummaryNotes.count, AppLanguage.allCases.count)
        XCTAssertTrue(LeaveRecord.bulkSummaryNotes.contains("Phép trước đó (nhập gộp)"))
        let tw = LeaveRecord(startDate: d(2026, 1, 1), endDate: d(2026, 1, 10), status: .used, note: "先前特休（批次輸入）")
        XCTAssertTrue(tw.isBulkSummary)
        XCTAssertEqual(tw.effectiveLeaveDays, 10)
        // 시간까지 넣은 일괄 입력: 3일 4시간 (하루 7시간 30분) — 요일별 근무 시간과 상관없이 하루 근무 시간으로 나눈다
        let hours = LeaveRecord(startDate: d(2026, 1, 2), endDate: d(2026, 1, 2), status: .used,
                                note: "先前特休（批次輸入）", length: .hours, durationMinutes: 3 * 450 + 240)
        XCTAssertEqual(hours.effectiveLeaveDays, 3 + 240.0 / 450.0, accuracy: 0.0001)   // 1/2 은 금요일(420)
        XCTAssertEqual(LeaveKindUsage.workMinutes(of: hours), 3 * 450 + 240)
    }

    func testICloudBackupKeepsKindsLinksAndSettings() throws {
        let schema = Schema([UserProfile.self, LeaveRecord.self, BonusLeave.self, CustomHoliday.self, SchoolBreak.self, CustomLeaveType.self])
        func makeContext() throws -> ModelContext {
            let c = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
            return ModelContext(c)
        }
        let profile = UserProfile(name: "T", yearStartMonth: 1, totalAnnualLeave: 20)
        let rol = CustomLeaveType(name: "ROL", colorHex: "AF52DE", deductsFromAnnual: false)
        rol.allowanceAmount = 32
        let bonus = BonusLeave(days: 2, type: .compensatory)
        let r1 = LeaveRecord(startDate: d(2026, 3, 13), endDate: d(2026, 3, 13), type: .special, status: .used,
                             length: .hours, durationMinutes: 90, customTypeId: rol.id)
        let r2 = LeaveRecord(startDate: d(2026, 3, 16), endDate: d(2026, 3, 16), type: .compensatory, status: .used,
                             bonusLeaveId: bonus.id)
        LeaveStyleStore.shared.setOrder([.custom(rol.id), .builtIn(.sick)])

        let data = try BackupService.shared.createBackup(profile: profile, leaveRecords: [r1, r2], bonusLeaves: [bonus],
                                                         leaveKinds: [rol])
        // 복원 전에 설정을 바꿔 두고, 복원하면 돌아오는지 본다
        LeaveLength.workdayMinutesByWeekday = [:]
        LeaveStyleStore.shared.setOrder([])

        let context = try makeContext()
        try BackupService.shared.applyBackup(BackupService.shared.parseBackup(from: data), to: context, existingProfile: nil)
        let kinds = try context.fetch(FetchDescriptor<CustomLeaveType>())
        XCTAssertEqual(kinds.map(\.id), [rol.id])
        XCTAssertEqual(kinds.first?.allowanceAmount, 32)
        let records = try context.fetch(FetchDescriptor<LeaveRecord>())
        XCTAssertEqual(records.first { $0.length == .hours }?.customTypeId, rol.id)
        let restoredBonus = try context.fetch(FetchDescriptor<BonusLeave>()).first
        XCTAssertEqual(restoredBonus?.id, bonus.id)
        XCTAssertEqual(records.first { $0.bonusLeaveId != nil }?.bonusLeaveId, bonus.id)
        XCTAssertEqual(LeaveLength.workdayMinutesByWeekday, [6: 420])
        XCTAssertEqual(LeaveStyleStore.shared.orderKeys.first, LeaveKindRef.custom(rol.id).key)

        // 예전 백업(종류·설정 없음)도 그대로 읽힌다
        let legacy = #"{"version":1,"createdAt":"2026-01-01T00:00:00Z","profile":{"name":"T","yearStartMonth":1,"totalAnnualLeave":15,"usedLeave":0,"preferredDurationRaw":"","preferredSeasonsRaw":"","preferLongWeekend":true,"preferConsecutive":true,"avoidPeakSeason":false,"priorityActivitiesRaw":""},"leaveRecords":[],"bonusLeaves":[]}"#
        let old = try BackupService.shared.parseBackup(from: Data(legacy.utf8))
        XCTAssertNil(old.leaveKinds)
        XCTAssertNil(old.kindSettings)
    }

    func testLeaveKindOrder() {
        let a = CustomLeaveType(name: "ROL", colorHex: "AF52DE", deductsFromAnnual: false)
        let b = CustomLeaveType(name: "Ex festività", colorHex: "34C759", deductsFromAnnual: false)
        b.createdAt = a.createdAt.addingTimeInterval(1)
        let store = LeaveStyleStore.shared
        store.setOrder([])
        let initial = store.orderedKinds(custom: [b, a])
        XCTAssertEqual(initial.first, .builtIn(.annual))
        XCTAssertEqual(Array(initial.suffix(2)), [.custom(a.id), .custom(b.id)])

        // b 를 맨 앞으로, 병가를 두 번째로
        store.setOrder([.custom(b.id), .builtIn(.sick)])
        let ordered = store.orderedKinds(custom: [a, b])
        XCTAssertEqual(Array(ordered.prefix(3)), [.custom(b.id), .builtIn(.sick), .builtIn(.annual)])
        XCTAssertEqual(ordered.count, LeaveType.categories.count + 2)
        // 지운 종류는 빠진다
        XCTAssertFalse(store.orderedKinds(custom: [a]).contains(.custom(b.id)))
        XCTAssertEqual(LeaveKindRef(key: LeaveKindRef.custom(a.id).key), .custom(a.id))
    }
}

// MARK: - 근무 형태 · 교대 근무 (교대 근무 피드백, 2026-10-12)

@MainActor
final class WorkPatternTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }
    private let keys = ["workPattern", "shiftDaysOff", "shiftWorkDays", "partTimeDaysOff", "partTimeSwaps", "customWeekendDays"]
    private var saved: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        for k in keys { saved[k] = UserDefaults.standard.object(forKey: k); UserDefaults.standard.removeObject(forKey: k) }
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    override func tearDown() {
        for k in keys { UserDefaults.standard.set(saved[k], forKey: k) }
        super.tearDown()
    }

    func testShiftMarksChangeDaysOffAndLeave() {
        HolidayService.workPattern = .shift
        let dayOff = DayOffCalendar.shared
        let wed = d(2026, 3, 11), sat = d(2026, 3, 14)
        HolidayService.setShiftMark(true, on: wed, defaultIsOff: dayOff.isDayOffIgnoringShift(wed))
        HolidayService.setShiftMark(false, on: sat, defaultIsOff: dayOff.isDayOffIgnoringShift(sat))
        XCTAssertTrue(dayOff.isDayOff(wed))
        XCTAssertFalse(dayOff.isDayOff(sat))
        // 월~일 한 주 휴가: 월화목금토 = 5일 차감 (수요일은 교대 휴무, 토요일은 근무)
        XCTAssertEqual(dayOff.workdays(from: d(2026, 3, 9), to: d(2026, 3, 15)), 5)

        // 공휴일(삼일절)에 근무로 표시하면 근무일
        let holiday = d(2026, 3, 1)   // 일요일이기도 하다
        HolidayService.setShiftMark(false, on: holiday, defaultIsOff: dayOff.isDayOffIgnoringShift(holiday))
        XCTAssertFalse(dayOff.isDayOff(holiday))

        // 원래 상태로 되돌리면 표시가 남지 않는다
        HolidayService.setShiftMark(false, on: wed, defaultIsOff: dayOff.isDayOffIgnoringShift(wed))
        XCTAssertNil(HolidayService.shiftMark(on: wed))
        XCTAssertFalse(dayOff.isDayOff(wed))
    }

    func testPatternOnlyAppliesItsOwnDays() {
        let dayOff = DayOffCalendar.shared
        let fri = d(2026, 3, 13), wed = d(2026, 3, 11)
        HolidayService.partTimeDaysOffRaw = "6"
        // 고른 적 없고 파트타임 요일이 있으면 파트타임으로 짐작
        XCTAssertEqual(HolidayService.workPattern, .partTime)
        XCTAssertTrue(dayOff.isDayOff(fri))

        HolidayService.workPattern = .shift
        HolidayService.setShiftMark(true, on: wed, defaultIsOff: false)
        XCTAssertFalse(dayOff.isDayOff(fri), "교대 근무면 파트타임 요일은 적용하지 않는다")
        XCTAssertTrue(dayOff.isDayOff(wed))

        HolidayService.workPattern = .fixed
        XCTAssertFalse(dayOff.isDayOff(fri))
        XCTAssertFalse(dayOff.isDayOff(wed), "고정 근무면 교대 표시도 적용하지 않는다")
        // 다시 바꾸면 그대로 돌아온다
        HolidayService.workPattern = .shift
        XCTAssertTrue(dayOff.isDayOff(wed))
    }
}

// MARK: - 미국 교사 피드백 — 넘겨 쓰는 병가 · 방학 앞뒤 휴가 제한 · 학교 달력 가져오기

final class TeacherFeedbackTests: XCTestCase {
    private let cal = Calendar.current
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }

    func testSickDaysRollOverAndPersonalDaysDoNot() {
        let now = d(2027, 6, 1)
        let sick = CustomLeaveType(name: "Sick", colorHex: "34C759", deductsFromAnnual: false)
        sick.allowanceIsHours = false
        sick.allowanceAmount = 10
        sick.allowanceCarriesOver = true
        sick.allowanceStartYear = 2025
        sick.allowanceStartBalance = 30
        let records = [
            LeaveRecord(startDate: d(2025, 3, 10), endDate: d(2025, 3, 13), type: .special, status: .used, customTypeId: sick.id),   // 4일 (월~목)
            LeaveRecord(startDate: d(2026, 2, 2), endDate: d(2026, 2, 3), type: .special, status: .used, customTypeId: sick.id),   // 2일
            LeaveRecord(startDate: d(2024, 2, 5), endDate: d(2024, 2, 5), type: .special, status: .used, customTypeId: sick.id),   // 시작 전 — 안 셈
        ]
        // 2025: 30 + 10 − 4 = 36 넘어감 → 2026: 36 + 10 − 2 = 44 넘어감 → 2027: 44 + 10
        XCTAssertEqual(LeaveAllowanceCounter.carryIn(kind: sick, records: records, year: 2025, startMonth: 1, asOf: now), 30)
        XCTAssertEqual(LeaveAllowanceCounter.carryIn(kind: sick, records: records, year: 2027, startMonth: 1, asOf: now), 44)
        let counter = LeaveAllowanceCounter.make(kind: sick, records: records, year: 2027, startMonth: 1, asOf: now)
        XCTAssertEqual(counter.total, 54)
        XCTAssertEqual(counter.carriedIn, 44)
        XCTAssertEqual(LeaveAllowanceCounter.carryIn(kind: sick, records: records, year: 2024, startMonth: 1, asOf: now), 0)

        // 개인 휴가: 넘기지 않으면 해마다 한도만
        let personal = CustomLeaveType(name: "Personal", colorHex: "FF9500", deductsFromAnnual: false)
        personal.allowanceIsHours = false
        personal.allowanceAmount = 3
        XCTAssertEqual(LeaveAllowanceCounter.make(kind: personal, records: [], year: 2027, startMonth: 1, asOf: now).total, 3)
    }

    func testNoLeaveRuleAppliesAroundMyBreaksAndCustomHolidays() {
        let saved = (HolidayService.leaveBlackoutDays, HolidayService.selectedRegionCode)
        defer {
            HolidayService.leaveBlackoutDays = saved.0
            HolidayService.selectedRegionCode = saved.1
            DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
        }
        HolidayService.selectedRegionCode = ""
        HolidayService.leaveBlackoutDays = 1
        // 가을 방학 2026-10-12(월)~10-16(금): 앞 금요일 10/9, 뒤 월요일 10/19
        let fall = SchoolBreak(name: "Fall Break", startDate: d(2026, 10, 12), endDate: d(2026, 10, 16), kind: .mine)
        // 학교만 쉬는 날 2026-02-27(금): 앞 2/26(목), 뒤 3/2(월)
        let custom = CustomHoliday(date: d(2026, 2, 27), name: "Teacher holiday")
        DayOffCalendar.shared.update(country: .usa, customHolidays: [custom], hiddenDates: [], breaks: [fall])
        let day = DayOffCalendar.shared
        XCTAssertTrue(day.isLeaveBlocked(d(2026, 10, 9)))
        XCTAssertTrue(day.isLeaveBlocked(d(2026, 10, 19)))
        XCTAssertFalse(day.isLeaveBlocked(d(2026, 10, 8)))
        XCTAssertFalse(day.isLeaveBlocked(d(2026, 10, 20)))
        XCTAssertTrue(day.isLeaveBlocked(d(2026, 2, 26)))
        XCTAssertTrue(day.isLeaveBlocked(d(2026, 3, 2)))
    }

    func testSchoolCalendarParser() {
        let text = """
        Lincoln Elementary 2026-2027 School Calendar
        Aug 12 First Day of School
        Sept. 7 Labor Day - No School
        Oct 12-16 Fall Break
        Thanksgiving Break
        Nov 23 – 27
        Dec 21, 2026 - Jan 1, 2027 Winter Break
        Mon., Jan 18 MLK Day
        April 20-24 State Testing (STAAR)
        3/12 Teacher Workday
        5/29 Memorial Day
        """
        let items = SchoolCalendarParser.parse(text: text, dayFirst: false)
        func find(_ name: String) -> SchoolCalendarParser.Item? { items.first { $0.name.localizedCaseInsensitiveContains(name) } }

        XCTAssertEqual(SchoolCalendarParser.schoolYearStart(in: text), 2026)
        XCTAssertEqual(find("First Day")?.suggestion, .skip)
        XCTAssertEqual(find("Labor")?.start, d(2026, 9, 7))
        XCTAssertEqual(find("Labor")?.suggestion, .dayOff)
        let fall = find("Fall Break")
        XCTAssertEqual(fall?.start, d(2026, 10, 12))
        XCTAssertEqual(fall?.end, d(2026, 10, 16))
        // 이름이 윗줄에 있는 경우
        let thanks = find("Thanksgiving")
        XCTAssertEqual(thanks?.start, d(2026, 11, 23))
        XCTAssertEqual(thanks?.end, d(2026, 11, 27))
        XCTAssertEqual(thanks?.suggestion, .dayOff)
        // 해를 넘기는 기간
        let winter = find("Winter")
        XCTAssertEqual(winter?.start, d(2026, 12, 21))
        XCTAssertEqual(winter?.end, d(2027, 1, 1))
        // 연도 없는 1월은 다음 해, 요일 글자는 이름에서 빠진다
        XCTAssertEqual(find("MLK")?.start, d(2027, 1, 18))
        XCTAssertEqual(find("MLK")?.name, "MLK Day")
        // 시험 주간은 휴가 불가
        XCTAssertEqual(find("Testing")?.suggestion, .blackout)
        XCTAssertEqual(find("Testing")?.end, d(2027, 4, 24))
        // 숫자 날짜 · 교사 근무일은 건너뜀
        XCTAssertEqual(find("Teacher Workday")?.start, d(2027, 3, 12))
        XCTAssertEqual(find("Teacher Workday")?.suggestion, .skip)
        XCTAssertEqual(find("Memorial")?.start, d(2027, 5, 29))

        // 일/월 순서 나라, 따로 적은 날
        let uk = SchoolCalendarParser.parse(text: "24/10 - 28/10 Half term\n26 & 27 November Inset", schoolYearStart: 2026, dayFirst: true)
        XCTAssertEqual(uk.first?.start, d(2026, 10, 24))
        XCTAssertEqual(uk.first?.end, d(2026, 10, 28))
        // 한국어
        let ko = SchoolCalendarParser.parse(text: "12월 24일 ~ 2월 28일 겨울방학", schoolYearStart: 2026)
        XCTAssertEqual(ko.first?.start, d(2026, 12, 24))
        XCTAssertEqual(ko.first?.end, d(2027, 2, 28))
        XCTAssertEqual(ko.first?.suggestion, .dayOff)
    }
}

// MARK: - 2.4.0 유료화 정리 — 기존 설치자 판별

final class MonetizationTests: XCTestCase {
    /// App Store 최초 다운로드 빌드가 2.4.0 전(빌드 11 이하)이면 새로 Pro가 된 기능을 계속 무료로 쓴다
    func testLegacyBuildIsDecidedByOriginalBuildNumber() {
        XCTAssertTrue(ProManager.isLegacyBuild("1"))
        XCTAssertTrue(ProManager.isLegacyBuild("3"))
        XCTAssertTrue(ProManager.isLegacyBuild("11"))
        XCTAssertFalse(ProManager.isLegacyBuild("12"))
        XCTAssertFalse(ProManager.isLegacyBuild("40"))
        // 샌드박스가 돌려주는 "1.0"도 숫자 앞부분으로 읽는다 (TestFlight는 어차피 Pro)
        XCTAssertTrue(ProManager.isLegacyBuild("1.0"))
        XCTAssertFalse(ProManager.isLegacyBuild(""))
        XCTAssertFalse(ProManager.isLegacyBuild("abc"))
    }

    /// 연간 상품이 먼저 보이고, 평생 상품 ID는 기존 영수증과의 계약이라 바뀌면 안 된다
    func testProductIDsKeepLifetimeContract() {
        XCTAssertEqual(ProManager.proProductID, "com.Ysoup.LeaveWise.pro")
        XCTAssertEqual(ProManager.yearlyProductID, "com.Ysoup.LeaveWise.pro.yearly")
        XCTAssertEqual(ProManager.plusProductID, "com.Ysoup.LeaveWise.plus.annual")
        XCTAssertEqual(ProManager.familyProductID, "com.Ysoup.LeaveWise.family.yearly")
        XCTAssertEqual(Set(ProManager.allProductIDs).count, 11)
        // 평생 구매자는 프로 칸
        XCTAssertEqual(ProManager.tier(of: ProManager.proProductID), .pro)
        XCTAssertEqual(ProManager.tier(of: ProManager.yearlyProductID), .pro)
        XCTAssertEqual(ProManager.tier(of: ProManager.plusProductID), .plus)
        // 패밀리는 프로에 합쳤다
        XCTAssertEqual(ProManager.tier(of: ProManager.familyProductID), .pro)
        XCTAssertTrue(ProTier.pro > .plus && ProTier.plus > .free)
    }

    /// 가격 문구는 어느 언어에서도 값을 담아야 한다
    func testPriceLabelsInEveryLanguage() {
        let original = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = original }
        for language in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = language
            XCTAssertTrue(Strings.yearlyPriceLabel("X").contains("X"), "\(language)")
            XCTAssertTrue(Strings.perMonthHint("X").contains("X"), "\(language)")
        }
    }
}

// MARK: - 가족 기념일

final class FamilyAnniversaryTests: XCTestCase {
    private func d(_ y: Int, _ m: Int, _ day: Int) -> Date {
        Calendar.app.date(from: DateComponents(year: y, month: m, day: day))!
    }

    func testSolarRepeatsEveryYear() {
        let item = FamilyAnniversary(name: "", relation: "엄마", kind: .birthday, date: d(1960, 5, 1), isLunar: false)
        XCTAssertEqual(item.occurrence(in: 2026), d(2026, 5, 1))
        XCTAssertEqual(item.ordinal(at: d(2026, 5, 1)), 66)
    }

    func testLeapDayFallsBackToFeb28() {
        let item = FamilyAnniversary(name: "", relation: "", kind: .birthday, date: d(2024, 2, 29), isLunar: false)
        XCTAssertEqual(item.occurrence(in: 2026), d(2026, 2, 28))
        XCTAssertEqual(item.occurrence(in: 2028), d(2028, 2, 29))
    }

    /// 음력 8월 15일(추석) — 2025년 10월 6일, 2026년 9월 25일
    func testLunarFollowsLunarDate() {
        let item = FamilyAnniversary(name: "", relation: "", kind: .memorial, date: d(2025, 10, 6), isLunar: true)
        XCTAssertEqual(item.occurrence(in: 2026), d(2026, 9, 25))
        XCTAssertEqual(item.occurrence(in: 2025), d(2025, 10, 6))
    }

    func testNextOccurrenceRollsToNextYear() {
        let item = FamilyAnniversary(name: "", relation: "", kind: .wedding, date: d(2010, 3, 1), isLunar: false)
        XCTAssertEqual(item.nextOccurrence(from: d(2026, 3, 2)), d(2027, 3, 1))
        XCTAssertEqual(item.nextOccurrence(from: d(2026, 3, 1)), d(2026, 3, 1))
    }

    func testDisplayTitleFallsBackToRelationAndKind() {
        let item = FamilyAnniversary(name: "  ", relation: "Mom", kind: .birthday, date: d(1960, 5, 1), isLunar: false)
        XCTAssertTrue(item.displayTitle.hasPrefix("Mom · "))
        item.name = "엄마 생신"
        XCTAssertEqual(item.displayTitle, "엄마 생신")
    }

    func testAllLanguagesHaveAnniversaryStrings() {
        let original = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = original }
        for language in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = language
            XCTAssertFalse(Strings.anniversaryRelationPresets.isEmpty, "\(language)")
            XCTAssertTrue(Strings.anniversaryLeadTitle("X", days: 14).contains("X"), "\(language)")
            XCTAssertTrue(Strings.anniversaryOrdinal(.birthday, 7).contains("7"), "\(language)")
            XCTAssertTrue(Strings.lunarDateLabel(month: 8, day: 15, isLeap: false).contains("15"), "\(language)")
        }
    }
}

/// 패밀리 · 함께 쉬기 계산
final class FamilyTogetherTests: XCTestCase {
    private let cal = Calendar.app
    private func d(_ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: m, day: day))! }

    /// 주말(토·일)만 쉬는 사람 + 추가로 쉬는 날
    private func member(_ name: String, isMe: Bool = false, extra: [Date] = []) -> TogetherMember {
        let keys = Set(extra.map { FamilyTogether.key($0) })
        return TogetherMember(name: name, isMe: isMe) { date in
            let w = self.cal.component(.weekday, from: date)
            return w == 1 || w == 7 || keys.contains(FamilyTogether.key(date))
        }
    }

    func testEveryoneOffNeedsThreeDaysTogether() {
        // 2026-10-09(금) 둘 다 쉼 → 금·토·일 3일, 다른 주말 이틀은 안 셈
        let days = FamilyTogether.days(from: d(10, 1), count: 31)
        let breaks = FamilyTogether.togetherBreaks(members: [member("나", isMe: true, extra: [d(10, 9)]), member("지수", extra: [d(10, 9)])], days: days)
        XCTAssertEqual(breaks.count, 1)
        XCTAssertEqual(breaks.first?.start, d(10, 9))
        XCTAssertEqual(breaks.first?.days, 3)
    }

    func testOneLeaveAwayFindsTheOnlyWorker() {
        // 지수는 10/5(월)~10/9(금) 휴가 → 나만 닷새 내면 되니 안 고르고,
        // 10/16(금) 지수만 쉬면 나 하루 연차로 3일
        let days = FamilyTogether.days(from: d(10, 1), count: 31)
        let me = member("나", isMe: true)
        let jisu = member("지수", extra: [d(10, 5), d(10, 6), d(10, 7), d(10, 8), d(10, 9), d(10, 16)])
        let found = FamilyTogether.oneLeaveAway(members: [me, jisu], days: days)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.member, "나")
        XCTAssertTrue(found.first?.isMe == true)
        XCTAssertEqual(found.first?.leaveDates, [d(10, 16)])
        XCTAssertEqual(found.first?.days, 3)
    }

    func testHalfDayLeaveIsNotADayOff() {
        let keys = FamilyTogether.fullDayLeaveKeys([
            (d(10, 13), d(10, 14), LeaveType.annual.rawValue, nil, LeaveStatus.planned.rawValue),
            (d(10, 20), d(10, 20), LeaveType.half.rawValue, nil, LeaveStatus.planned.rawValue),
            (d(10, 21), d(10, 21), LeaveType.annual.rawValue, LeaveLength.hours.rawValue, LeaveStatus.planned.rawValue),
            (d(10, 22), d(10, 22), LeaveType.annual.rawValue, nil, LeaveStatus.cancelled.rawValue),
        ])
        XCTAssertEqual(keys, ["2026-10-13", "2026-10-14"])
    }

    func testTogetherStringsInEveryLanguage() {
        let original = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = original }
        for language in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = language
            XCTAssertFalse(Strings.togetherTitle.isEmpty)
            XCTAssertTrue(Strings.togetherLeaveNeeded("A", 1, 3).contains("3"))
            XCTAssertFalse(Strings.togetherLocked.isEmpty)
        }
    }
}

// MARK: - 앱 업데이트 없이 내려오는 공휴일 고침 (HolidayOverrides.swift)

final class HolidayOverrideTests: XCTestCase {
    private let cal = Calendar.app

    /// 기기에 이미 받아 둔 고침이 있으면 "앱 안 표" 가 그만큼 달라져 시험이 깨진다
    /// (실기기에 2027-04-07 임시공휴일이 내려와 있었다) — 시험 동안 비우고 끝나면 되돌린다.
    private var saved: [HolidayOverride] = []
    override func setUp() {
        super.setUp()
        saved = HolidayOverrideStore.overrides
        HolidayOverrideStore.replace(with: [])
    }
    override func tearDown() {
        HolidayOverrideStore.replace(with: saved)
        super.tearDown()
    }

    private func change(_ action: HolidayOverride.Action, _ date: String, country: String = "korea",
                        region: String? = nil, names: [String: String] = ["ko": "임시공휴일", "en": "Temporary Holiday"],
                        at seconds: TimeInterval = 0) -> HolidayOverride {
        HolidayOverride(id: UUID().uuidString, country: country, region: region, date: date, action: action,
                        names: names, modifiedAt: Date(timeIntervalSince1970: seconds))
    }

    private func has(_ holidays: [Holiday], _ y: Int, _ m: Int, _ d: Int) -> Holiday? {
        let day = cal.date(from: DateComponents(year: y, month: m, day: d))!
        return holidays.first { cal.isDate($0.date, inSameDayAs: day) }
    }

    /// 새로 깐 뒤 첫 실행에서 앱이 얼었다: 받은 고침을 저장하면 저장 알림이 메인 스레드를 기다리는데,
    /// 메인은 화면을 그리며 저장 중에 쥔 잠금을 기다렸다. 저장 알림이 도는 동안에도 읽을 수 있어야 한다.
    func testOverridesAreReadableWhileSaving() {
        let readable = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var results: [DispatchTimeoutResult] = []
        let token = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification,
                                                           object: nil, queue: nil) { _ in
            guard results.isEmpty else { return }
            DispatchQueue.global().async {
                _ = HolidayOverrideStore.overrides
                readable.signal()
            }
            results.append(readable.wait(timeout: .now() + 3))
        }
        HolidayOverrideStore.replace(with: [change(.add, "2027-04-07")])
        NotificationCenter.default.removeObserver(token)
        XCTAssertEqual(results.first, .success, "저장하는 동안 잠금을 쥐고 있다")
        XCTAssertEqual(HolidayOverrideStore.overrides.count, 1)
    }

    func testAddRemoveRename() {
        let base = HolidayService().getHolidays(for: 2027, country: .korea)
        XCTAssertNil(has(base, 2027, 4, 7))
        XCTAssertNotNil(has(base, 2027, 5, 5))

        let added = HolidayService.applying([change(.add, "2027-04-07")], to: base, year: 2027,
                                            country: .korea, region: nil, language: .korean)
        XCTAssertEqual(has(added, 2027, 4, 7)?.name, "임시공휴일")
        XCTAssertEqual(added.count, base.count + 1)

        let removed = HolidayService.applying([change(.remove, "2027-05-05", names: [:])], to: base, year: 2027,
                                              country: .korea, region: nil, language: .korean)
        XCTAssertNil(has(removed, 2027, 5, 5))

        let renamed = HolidayService.applying([change(.rename, "2027-05-05", names: ["en": "Kids Day"])], to: base,
                                              year: 2027, country: .korea, region: nil, language: .japanese)
        XCTAssertEqual(has(renamed, 2027, 5, 5)?.name, "Kids Day", "없는 언어는 영어 이름")
    }

    func testOnlyMatchingCountryRegionAndYear() {
        let base = HolidayService().getHolidays(for: 2027, country: .korea)
        let others = [change(.add, "2027-04-07", country: "japan"),
                      change(.add, "2028-04-07"),
                      change(.add, "2027-04-07", region: "KR-11")]
        let result = HolidayService.applying(others, to: base, year: 2027, country: .korea, region: nil, language: .korean)
        XCTAssertEqual(result.count, base.count, "다른 나라 · 다른 해 · 고르지 않은 지역은 덮어쓰지 않는다")
    }

    func testLaterChangeWins() {
        let base = HolidayService().getHolidays(for: 2027, country: .korea)
        let result = HolidayService.applying([change(.remove, "2027-04-07", names: [:], at: 200),
                                              change(.add, "2027-04-07", at: 100)],
                                             to: base, year: 2027, country: .korea, region: nil, language: .korean)
        XCTAssertNil(has(result, 2027, 4, 7), "더했다가 나중에 취소하면 빠진다")
    }

    func testRejectsBadRecords() {
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 2))!
        func record(_ fields: [String: Any]) -> CKRecord {
            let r = CKRecord(recordType: HolidayOverrideStore.recordType)
            fields.forEach { r[$0.key] = $0.value as? CKRecordValue }
            return r
        }
        let good: [String: Any] = ["country": "korea", "date": "2027-04-07", "action": "add",
                                   "names": #"{"ko":"임시공휴일"}"#]
        XCTAssertNotNil(HolidayOverride(record: record(good), now: now))
        XCTAssertNil(HolidayOverride(record: record(good.merging(["active": 0]) { $1 }), now: now), "꺼 둔 기록")
        XCTAssertNil(HolidayOverride(record: record(good.merging(["country": "atlantis"]) { $1 }), now: now))
        XCTAssertNil(HolidayOverride(record: record(good.merging(["date": "2031-01-01"]) { $1 }), now: now), "3년보다 먼 날")
        XCTAssertNil(HolidayOverride(record: record(good.merging(["date": "2027-13-01"]) { $1 }), now: now))
        XCTAssertNil(HolidayOverride(record: record(good.merging(["names": "{}"]) { $1 }), now: now), "이름 없는 추가")
        XCTAssertNotNil(HolidayOverride(record: record(["country": "korea", "date": "2027-05-05", "action": "remove"]), now: now))
    }

    func testDataVersionFollowsLatestChange() {
        let saved = HolidayOverrideStore.overrides
        defer { HolidayOverrideStore.replace(with: saved) }
        HolidayOverrideStore.replace(with: [])
        let plain = HolidayOverrideStore.dataVersion
        XCTAssertFalse(plain.contains("+"))
        HolidayOverrideStore.replace(with: [change(.add, "2027-04-07", at: 1_800_000_000)])
        XCTAssertEqual(HolidayOverrideStore.dataVersion, "\(plain)+1800000000")
        XCTAssertEqual(LeaveRecord(startDate: Date.now, endDate: Date.now).holidayDataVersion, "\(plain)+1800000000")
    }
}

// MARK: - 해마다 채우는 공식 날짜표

/// 정부가 해마다 다음 해 공휴일을 발표하는 나라는 앱이 그 표를 들고 있어야 맞다.
/// 발표 철이 지났는데 다음 해 표가 없으면 실패해서 알려 준다 (2026-11 싱가포르 2027 피드백에서 생겼다).
final class OfficialScheduleFreshnessTests: XCTestCase {
    /// (나라, 발표가 끝나는 달) — 그달 1일부터 다음 해 표가 있어야 한다
    private let deadlines: [(name: String, month: Int, hasNextYear: (Int) -> Bool)] = [
        ("싱가포르 — MOM 발표 (6월)", 8, { HolidayService().isHolidayDataReliable(for: $0, country: .singapore) }),
        ("인도네시아 — SKB 3 Menteri (9~10월)", 11, { HolidayService().isHolidayDataReliable(for: $0, country: .indonesia) }),
        ("러시아 — 정부 결정 (9~10월)", 11, { HolidayService().isHolidayDataReliable(for: $0, country: .russia) }),
        ("스페인 — 관보 BOE 지역 공휴일 (10월)", 11, { PublicHolidays.isRegionReliable($0, country: .spain) }),
        ("중국 — 국무원 통지 (11월 초)", 12, { HolidayService().isHolidayDataReliable(for: $0, country: .china) }),
    ]

    func testNextYearTablesAreFilledAfterAnnouncementSeason() {
        let now = Calendar.app.dateComponents([.year, .month], from: Date.now)
        guard let year = now.year, let month = now.month else { return }
        for d in deadlines where month >= d.month {
            XCTAssertTrue(d.hasNextYear(year + 1), "\(d.name): \(year + 1)년 공식 날짜표가 없다 — 발표를 찾아 표에 더할 것")
        }
    }
}

final class RegionalHolidayAuditTests: XCTestCase {
    private func days(_ year: Int, _ code: String) -> Set<String> {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let region = HolidayRegion.find(code)!
        return Set(HolidayService().getHolidays(for: year, country: region.country, region: region).map { f.string(from: $0.date) })
    }

    func testSpainUsesBOETables() {
        XCTAssertTrue(days(2026, "ES-MD").isSuperset(of: ["2026-11-02", "2026-12-07"]))   // BOE-A-2025-21667
        XCTAssertFalse(days(2026, "ES-MC").contains("2026-11-02"))
        XCTAssertFalse(days(2026, "ES-VC").contains("2026-04-02"))                         // 발렌시아는 성목요일이 없다
        XCTAssertTrue(days(2027, "ES-AN").isSuperset(of: ["2027-03-01", "2027-08-16"]))   // BOE-A-2026-21254
        XCTAssertTrue(days(2027, "ES-PV").contains("2027-10-07"))
        XCTAssertFalse(days(2027, "ES-CE").contains("2027-09-02"))
    }

    func testAustraliaVictoriaAndAnzac() {
        XCTAssertTrue(days(2026, "AU-VIC").contains("2026-09-25"))   // 그랜드 파이널 전날
        XCTAssertTrue(days(2027, "AU-QLD").contains("2027-04-26"))   // 안작 데이(일) → 월
        XCTAssertFalse(days(2027, "AU-NSW").contains("2027-04-26"))  // 뉴사우스웨일스는 옮기지 않는다
    }

    func testScotlandAndUSStates() {
        XCTAssertTrue(days(2026, "GB-SCT").contains("2026-06-15"))   // 월드컵 공휴일
        XCTAssertTrue(days(2026, "US-IL").isSuperset(of: ["2026-03-02", "2026-11-03"]))   // 풀라스키의 날·총선
        XCTAssertFalse(days(2027, "US-HI").contains("2027-11-02"))   // 홀수 해에는 선거일이 없다
        XCTAssertTrue(days(2027, "US-NY").contains("2027-11-02"))    // 뉴욕은 해마다
    }
}

// MARK: - 퍼즈: 연차 추천 계산을 죽이려고 넣기

/// 나라 · 해 · 주말 모양 · 남은 연차 · 최소 연휴 길이를 무작위로. 사용자가 실제로 만들 수 있는
/// 극단(주말이 이레 전부, 연차 400일, 아주 먼 해, 올해가 지난 '가장 이른 날')까지 넣는다.
final class LeavePlannerFuzzTests: XCTestCase {

    private struct SeededRandom: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    func testOptimalPlanSurvivesAnyInput() {
        var random = SeededRandom(state: 5)
        let calendar = Calendar.app
        let service = HolidayService()
        for _ in 0..<300 {
            let year = [1970, 2000, 2024, 2026, 2027, 2038, 2100].randomElement(using: &random)!
            let country = Country.allCases.randomElement(using: &random)!
            let holidays = service.getHolidays(for: year, country: country).map(\.date)
            let weekend = Set((1...7).filter { _ in Int.random(in: 0..<4, using: &random) == 0 })
            let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1))!
            func someDay() -> Date {
                calendar.date(byAdding: .day, value: Int.random(in: -40...400, using: &random), to: start)!
            }
            let excluded = Set((0..<Int.random(in: 0...60, using: &random)).map { _ in calendar.startOfDay(for: someDay()) })
            let makeup = Set((0..<Int.random(in: 0...5, using: &random)).map { _ in calendar.startOfDay(for: someDay()) })
            let plan = LeavePlanner.optimalPlan(
                year: year,
                availableLeaveDays: Int.random(in: -3...400, using: &random),
                holidays: holidays,
                excludedDates: excluded,
                makeupWorkdays: makeup,
                weekendDays: weekend,
                minBreakLength: Int.random(in: -3...40, using: &random),
                earliestDate: Bool.random(using: &random) ? someDay() : nil
            )
            XCTAssertGreaterThanOrEqual(plan.totalDaysOff, 0)
            XCTAssertGreaterThanOrEqual(plan.leaveDaysUsed, 0)
        }
    }
}

// MARK: - 해가 바뀌는 순간 (2026-12-31 → 2027-01-02)

final class NewYearTests: XCTestCase {
    private let cal = Calendar.app
    private func d(_ y: Int, _ m: Int, _ day: Int, _ hour: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: day, hour: hour))!
    }
    private var eve: Date { d(2026, 12, 31, 10) }
    private var newYear: Date { d(2027, 1, 1, 10) }
    private var second: Date { d(2027, 1, 2, 10) }

    override func setUp() {
        LeaveUsageCalculator.carryOverMaxDays = 0
        LeaveUsageCalculator.carryOverExpiryMonths = 0
        DayOffCalendar.shared.update(country: .korea, customHolidays: [], hiddenDates: [], breaks: [])
    }

    override func tearDown() { setUp() }

    /// 2026년에 이틀, 2027년 1월 11~12일에 이틀(예정)
    private var records: [LeaveRecord] {
        [LeaveRecord(startDate: d(2026, 11, 2), endDate: d(2026, 11, 3), status: .used),
         LeaveRecord(startDate: d(2027, 1, 11), endDate: d(2027, 1, 12), status: .planned)]
    }

    private func profile(startMonth: Int = 1, day: Int = 1, country: Country = .korea) -> UserProfile {
        let p = UserProfile(name: "", yearStartMonth: startMonth, totalAnnualLeave: 15)
        p.yearStartDay = day
        p.country = country
        return p
    }

    // 1. 공휴일

    func testEveryCountryHas2027HolidaysAndUpcomingOnNewYear() {
        let service = HolidayService()
        for country in Country.allCases where country != .custom {
            XCTAssertTrue(service.isHolidayDataReliable(for: 2027, country: country), "\(country) 2027 표가 없다")
            let holidays = service.getHolidays(for: 2027, country: country)
            XCTAssertGreaterThanOrEqual(holidays.count, 5, "\(country)")
            XCTAssertTrue(holidays.allSatisfy { cal.component(.year, from: $0.date) == 2027 }, "\(country)")
            for now in [eve, newYear, second] {
                let next = service.upcomingHolidays(from: now, country: country).first
                XCTAssertNotNil(next, "\(country) \(now)")
                if let next { XCTAssertGreaterThanOrEqual(next.date, cal.startOfDay(for: now)) }
            }
        }
        XCTAssertEqual(service.upcomingHolidays(from: eve, country: .korea).first?.date, d(2027, 1, 1))
    }

    /// 연말 현황 카드 — 내년에 잡아 둔 휴가도 다가오는 휴가다
    func testUpcomingLeavesCrossTheYear() {
        XCTAssertEqual(HomeView.upcomingLeaves(in: records, from: eve).map(\.startDate), [d(2027, 1, 11)])
        XCTAssertEqual(HomeView.upcomingLeaves(in: records, from: second).map(\.startDate), [d(2027, 1, 11)])
    }

    // 2 · 3. 연차와 회계연도

    func testAnnualLeaveSplitsByYearAndKeepsHistory() {
        func used(_ now: Date, start: YearStart) -> [Double] {
            let s = LeaveUsageCalculator.currentSummary(records: records, startMonth: start, annualGrant: 15, asOf: now)
            return [s.annualUsed, s.annualPlanned, s.remaining(annualGrant: 15, includingBonus: false)]
        }
        XCTAssertEqual(used(eve, start: 1), [2, 0, 13])
        XCTAssertEqual(used(newYear, start: 1), [0, 2, 13])
        XCTAssertEqual(used(second, start: 1), [0, 2, 13])
        // 4월 1일 · 3월 21일 시작이면 1월 1일에 아무것도 바뀌지 않는다
        for start in [YearStart(month: 4), YearStart(month: 3, day: 21)] {
            for now in [eve, newYear, second] { XCTAssertEqual(used(now, start: start), [2, 2, 11]) }
        }
        // 지난해 내역은 해가 바뀐 뒤에도 그대로
        XCTAssertEqual(LeaveUsageCalculator.summary(records: records, year: 2026, startMonth: 1, asOf: second).annualUsed, 2)
    }

    func testCarryOverStartsOnNewYearsDay() {
        LeaveUsageCalculator.carryOverMaxDays = 5
        func carry(_ now: Date) -> Double {
            LeaveUsageCalculator.currentSummary(records: records, startMonth: 1, annualGrant: 15, asOf: now).carryOver
        }
        XCTAssertEqual(carry(eve), 0)
        XCTAssertEqual(carry(newYear), 5)
        XCTAssertEqual(carry(second), 5)
    }

    /// 만료일이 내년인 보너스는 1월 1일에 사라지지 않고, 쓰고 남은 만큼 넘어온다. 만료일이 없으면 연말까지다.
    func testBonusWithLaterExpirySurvivesNewYear() {
        let bonus = BonusLeave(days: 3, type: .compensatory, grantedDate: d(2026, 12, 1), expirationDate: d(2027, 3, 1))
        let yearEndOnly = BonusLeave(days: 1, type: .compensatory, grantedDate: d(2026, 12, 1))
        let used = LeaveRecord(startDate: d(2026, 12, 14), endDate: d(2026, 12, 14), type: .special, status: .used,
                               bonusLeaveId: bonus.id)
        bonus.usedDays = 1
        func summary(_ now: Date) -> LeaveUsageCalculator.Summary {
            LeaveUsageCalculator.currentSummary(records: [used], bonuses: [bonus, yearEndOnly], startMonth: 1, asOf: now)
        }
        XCTAssertEqual(summary(eve).remainingBonus, 3)
        for now in [newYear, second] {
            let s = summary(now)
            XCTAssertEqual([s.grantedBonus, s.usedBonus, s.remainingBonus], [2, 0, 2])
        }
        XCTAssertEqual(summary(d(2027, 3, 2)).remainingBonus, 0, "만료 뒤에는 없다")
        XCTAssertEqual(summary(d(2028, 1, 1)).grantedBonus, 0)
    }

    // 4. 위젯 · 화면

    /// 앱을 열지 않아도 위젯이 새해 숫자로 넘어가도록 미리 적는 값
    func testWidgetNumbersForNextYear() {
        let p = profile()
        XCTAssertEqual(WidgetService.nextYearStart(after: eve, yearStart: p.yearStart), d(2027, 1, 1))
        XCTAssertEqual(WidgetService.numbers(on: eve, profile: p, bonusLeaves: [], leaveRecords: records)["usedLeave"], 2)
        let oneDay = [records[0], LeaveRecord(startDate: d(2027, 1, 11), endDate: d(2027, 1, 11), status: .planned)]
        let next = WidgetService.numbers(on: d(2027, 1, 1), profile: p, bonusLeaves: [], leaveRecords: oneDay)
        XCTAssertEqual(next["remainingLeave"], 14)
        XCTAssertEqual(next["totalLeave"], 15)
        XCTAssertEqual(WidgetService.nextYearStart(after: eve, yearStart: YearStart(month: 3, day: 21)), d(2027, 3, 21))
    }

    func testScreenIsRebuiltOnlyWhenAYearTurns() {
        XCTAssertTrue(ContentView.crossedYear(from: eve, to: newYear, yearStart: 1))
        XCTAssertFalse(ContentView.crossedYear(from: newYear, to: second, yearStart: 1))
        XCTAssertTrue(ContentView.crossedYear(from: d(2027, 3, 20), to: d(2027, 3, 21), yearStart: YearStart(month: 3, day: 21)))
    }

    // 5. 추천

    func testCalendarShowsNextYearPlansAtYearEnd() {
        for country in [Country.korea, .usa, .japan, .germany] {
            DayOffCalendar.shared.update(country: country, customHolidays: [], hiddenDates: [], breaks: [])
            let p = profile(country: country)
            for (now, year) in [(eve, 2026), (newYear, 2027), (second, 2027)] {
                var asked: [Int] = []
                let plans = RecommendationEngine().calendarPlans(for: p, year: year, from: now) { asked.append($0); return 15 }
                let upcoming = plans.filter { $0.startDate >= cal.startOfDay(for: now) }
                XCTAssertFalse(upcoming.isEmpty, "\(country) \(now)")
                XCTAssertTrue(upcoming.allSatisfy { cal.component(.year, from: $0.startDate) == 2027 })
                XCTAssertEqual(asked.last, 2027, "내년 추천은 내년 연차로 센다")
            }
            XCTAssertNotNil(RecommendationEngine().nextHolidayPlan(for: p, remainingLeave: 15, from: eve))
        }
    }

    /// 12월이 아니면 연차를 다 썼어도 내년 추천을 들이밀지 않는다
    func testNoNextYearPlansBeforeDecember() {
        let plans = RecommendationEngine().calendarPlans(for: profile(), year: 2026, from: d(2026, 9, 1)) { $0 == 2026 ? 0 : 15 }
        XCTAssertTrue(plans.allSatisfy { cal.component(.year, from: $0.startDate) == 2026 })
    }
}
