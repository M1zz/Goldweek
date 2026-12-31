//
//  CalendarView.swift
//  Goldweek
//
//  캘린더 뷰
//

import SwiftUI
import SwiftData
import TipKit
import LeeoKit
import GoldweekCore

struct CalendarView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Bindable var profile: UserProfile
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LeaveRecord.startDate) private var leaveRecords: [LeaveRecord]

    @State private var selectedDate = ScreenshotMode.calendarStartMonth
    @State private var currentMonth = ScreenshotMode.calendarStartMonth
    @State private var showingAddLeave = false
    /// 보기 범위 — 1개월(기본) · 2개월 · 분기 · 반기 · 1년
    @AppStorage("calendarSpanMonths") private var spanRaw = 1
    private var span: CalendarSpan { CalendarSpan(rawValue: spanRaw) ?? .one }
    /// 선택한 날짜 카드에서 바로 고치거나 지우기
    @State private var recordToEdit: LeaveRecord?
    @State private var recordToDelete: LeaveRecord?
    @State private var showingDeleteAlert = false
    @State private var showingDeleteError = false
    /// 처음 쓰는 사람은 캘린더로 열린다 — 추천이 남은 연차를 바로 세도록 올해 쓴 연차를 여기서 묻는다 (현황과 같은 질문 · 같은 값)
    @AppStorage("hasSeenPastLeavePrompt") private var hasSeenPastLeavePrompt = false
    @AppStorage("offersPlanAfterPastEntry") private var offersPlanAfterPastEntry = false
    @State private var showingPastLeaveEntry = false
    /// 첫 단계 두 번째 질문 — 앞으로 잡아 둔 휴가를 다 넣었다고 답했는지
    @AppStorage("hasAnsweredPlannedPrompt") private var hasAnsweredPlannedPrompt = false
    /// 첫 단계에서 휴가를 고르러 갈 때 — 달력에서 고른 날 대신 내일부터
    @State private var addLeaveDate: Date?
    @State private var showingPhotoImport = false
    @State private var showingCalendarImport = false

    @Query private var customHolidays: [CustomHoliday]
    @Query private var allBonusLeaves: [BonusLeave]
    @AppStorage("hiddenHolidayDates") private var hiddenHolidayDatesRaw: String = ""

    /// 추천 탭과 동일한 추천 일정(공휴일 포함, 연차 필요) — 캘린더 노란색 표시 + 상세정보용
    @State private var recommendations: [LeaveRecommendation] = []
    /// 이 화면에서 방금 등록한 추천 — 버튼을 "추가됨"으로 바꿔 두 번 누르지 않게 한다
    @State private var addedRecommendationIDs: Set<UUID> = []
    @State private var showingAddError = false

    /// 목록에 띄울 추천 — 오늘 이후 것만, 가까운 순으로 몇 개.
    /// 다 늘어놓으면 캘린더 탭이 추천 목록이 되어 버린다.
    private var upcomingRecommendations: [LeaveRecommendation] {
        let today = calendar.startOfDay(for: Date())
        return recommendations
            .filter { $0.startDate >= today }
            .sorted { $0.startDate < $1.startDate }
            .prefix(Self.recommendationListLimit)
            .map { $0 }
    }

    private static let recommendationListLimit = 3

    private let holidayService = HolidayService()
    private let recommendationEngine = RecommendationEngine()
    private let calendar = Calendar.app

    var holidays: [Holiday] {
        let year = calendar.component(.year, from: currentMonth)
        // 국가 공휴일 − 숨김 + 내 공휴일 + 내 방학 (연차 차감과 같은 기준)
        return DayOffCalendar.shared.holidays(for: year, country: profile.country)
    }

    // MARK: 추천 일정 계산 입력값
    /// 홈·설정과 **같은 계산기**를 쓴다 — 추천이 쓸 수 있다고 본 연차가 현황과 다르면
    /// "남은 연차 3일"인데 5일짜리 추천이 뜨는 식으로 어긋난다.
    private var usage: LeaveUsageCalculator.Summary {
        LeaveUsageCalculator.currentSummary(records: leaveRecords,
                                            bonuses: allBonusLeaves,
                                            startMonth: profile.yearStart,
                                            annualGrant: profile.totalAnnualLeave)
    }
    /// 보고 있는 달이 내년(다음 연차 해)이면 내년 연차로 추천한다 — 해가 바뀌기 전에도 미리 계획할 수 있게
    private var availableLeave: Double { availableLeave(viewing: currentMonth) }

    private func availableLeave(viewing date: Date) -> Double {
        let cal = Calendar.app
        let viewing = LeaveUsageCalculator.fiscalYear(for: date, startMonth: profile.yearStart, calendar: cal)
        let now = LeaveUsageCalculator.fiscalYear(for: Date(), startMonth: profile.yearStart, calendar: cal)
        guard viewing > now else { return usage.remaining(annualGrant: profile.totalAnnualLeave, includingBonus: true) }
        let start = LeaveUsageCalculator.fiscalYearStart(year: viewing, startMonth: profile.yearStart, calendar: cal)
        return LeaveUsageCalculator.availableAnnual(on: start, records: leaveRecords, annualGrant: profile.totalAnnualLeave,
                                                    startMonth: profile.yearStart) + usage.remainingBonus
    }

    /// MRT 여행 큐레이션 노출 조건: 한국어 + 한국 거주 + 직장인 (마이리얼트립은 한국 시장 위주)
    private var showsMRTSuggestions: Bool {
        LanguageManager.shared.currentLanguage == .korean
            && profile.country == .korea
            && profile.userType == .employee
    }

    /// 추천 일정 중 노란색으로 표시할 "연차일" — 범위 내 평일(주말·공휴일 제외)
    /// 이 달 휴가의 종류별 이름·색 — 색이 하나뿐이고 기본색이면 범례는 예전처럼 "연차" 하나로 둔다
    private var monthLeaveKinds: [(name: String, color: Color)] {
        guard let interval = calendar.dateInterval(of: .month, for: currentMonth) else { return [] }
        let store = LeaveStyleStore.shared
        var seen = Set<String>()
        var kinds: [(name: String, color: Color)] = []
        var anyStyled = false
        for r in leaveRecords where r.status != .cancelled && r.startDate < interval.end && r.endDate >= interval.start {
            anyStyled = anyStyled || r.customTypeId != nil || store.hasCustomColor(for: r.category)
            let name = r.displayTypeName
            guard seen.insert(name).inserted else { continue }
            kinds.append((name, r.displayColor))
        }
        return anyStyled ? kinds : []
    }

    /// 이 달에 사는 곳 공휴일이 있는지 — 있을 때만 범례에 넣는다
    private var monthHasHomeHoliday: Bool {
        guard let interval = calendar.dateInterval(of: .month, for: currentMonth) else { return false }
        var d = interval.start
        while d < interval.end {
            if DayOffCalendar.shared.homeHolidayName(on: d) != nil { return true }
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        return false
    }

    private var monthHasChildBreak: Bool {
        guard let interval = calendar.dateInterval(of: .month, for: currentMonth) else { return false }
        let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        return DayOffCalendar.shared.overlapsChildBreak(start: interval.start, end: lastDay)
    }

    private var recommendedDates: Set<Date> {
        let holidaySet = Set(holidays.map { calendar.startOfDay(for: $0.date) })
        var set: Set<Date> = []
        for rec in recommendations {
            var d = calendar.startOfDay(for: rec.startDate)
            let end = calendar.startOfDay(for: rec.endDate)
            while d <= end {
                if !HolidayService.isWeekendDay(d, country: DayOffCalendar.shared.country, calendar: calendar)
                    && !holidaySet.contains(d) {
                    set.insert(d)
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
                d = next
            }
        }
        return set
    }

    /// 이미 잡힌 휴가/휴식 날짜 (번아웃 텀 계산용)
    private var existingLeaveDates: [Date] {
        var dates: [Date] = []
        for record in leaveRecords where record.status != .cancelled {
            var d = calendar.startOfDay(for: record.startDate)
            let end = calendar.startOfDay(for: record.endDate)
            while d <= end {
                dates.append(d)
                guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
                d = next
            }
        }
        return dates
    }

    // MARK: 번아웃 주의 구간 (홈에서 이동) — 손으로 못 푸는 예측을 캘린더에 시각화
    private var burnoutAssessment: BurnoutAssessment {
        BurnoutEngine().assess(
            breaks: BurnoutEngine.restBlocks(from: leaveRecords),
            asOf: Date(),
            subjectiveFatigue: FatigueCheckIn.recentValue
        )
    }

    /// 캘린더에 주황 점선 링으로 표시할 "번아웃 주의 구간" (예측일부터 1주). 없으면 빈 셋.
    ///
    /// 주말·공휴일은 뺀다 — 링은 "이때 쉬어 두면 좋다"는 뜻이라, 원래 쉬는 날에 그리면
    /// 토·일·공휴일에 연차를 내라는 추천처럼 보인다.
    private var burnoutWarningDates: Set<Date> {
        let a = burnoutAssessment
        let anchor: Date?
        if a.level == .critical {
            anchor = calendar.startOfDay(for: Date())   // 이미 위험 → 지금부터
        } else {
            anchor = a.predictedRiskDate                  // 예측 진입일부터
        }
        guard let start = anchor else { return [] }
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: start)) }
        let years = Set(days.map { calendar.component(.year, from: $0) })
        let dayOff = Set(years.flatMap {
            DayOffCalendar.shared.holidays(for: $0, country: profile.country)
        }.map { calendar.startOfDay(for: $0.date) })
        return Set(days.filter { d in
            !HolidayService.isWeekendDay(d, country: profile.country, calendar: calendar) && !dayOff.contains(d)
        })
    }

    /// 추천 탭과 동일한 엔진으로 추천을 만들고, 공휴일이 포함되고 연차가 필요한 일정만 남긴다.
    private func computeRecommendations(year: Int) {
        recommendations = recommendationEngine.calendarPlans(for: profile, year: year,
                                                             existingLeaveDates: existingLeaveDates) { target in
            // 보고 있는 해는 보고 있는 달 기준, 연말에 이어 보이는 내년은 내년 1월 기준
            guard target != year, let january = calendar.date(from: DateComponents(year: target, month: 1, day: 1))
            else { return availableLeave }
            return availableLeave(viewing: january)
        }
    }

    /// 휴가 삭제 — 휴가 사용 내역과 같은 규칙을 쓴다.
    /// ⚠️ 화면마다 다르게 지우면 보너스 사용량이 화면에 따라 어긋난다.
    private func deleteRecord(_ record: LeaveRecord) {
        // 보너스에서 쓴 휴가였다면 그만큼 되돌린다
        // 취소된 기록은 보너스를 쓰지 않았으니 되돌릴 것도 없다
        if record.status != .cancelled, let bonusId = record.bonusLeaveId,
           let bonus = allBonusLeaves.first(where: { $0.id == bonusId }) {
            bonus.usedDays = max(0, bonus.usedDays - record.effectiveLeaveDays)
            if bonus.isUsed && bonus.remainingDays > 0 { bonus.isUsed = false }
        }

        UsageReportingService.record(event: "leave_deleted:\(record.type.rawValue)")
        modelContext.delete(record)
        do {
            try modelContext.save()
            HapticFeedback.success()
            A11yAnnounce.post(Strings.a11yLeaveDeleted)
        } catch {
            logError("휴가 삭제 실패: \(error.localizedDescription)", category: .data)
            HapticFeedback.error()
            showingDeleteError = true
        }
    }

    /// 추천을 등록한다 — 주말·공휴일을 뺀 **연차 내는 날만** 휴가로 잡는다.
    private func addLeave(from recommendation: LeaveRecommendation) {
        let records = recommendation.plannedRecords(country: profile.country, calendar: calendar)
        guard !records.isEmpty else { return }
        records.forEach { modelContext.insert($0) }
        addedRecommendationIDs.insert(recommendation.id)

        do {
            try modelContext.save()
            UsageReportingService.recordWhileAdding(event: "recommendation_added")
            A11yAnnounce.post(Strings.a11yRecommendationAdded(recommendation.title))
            AppTips.recommendation.invalidate(reason: .actionPerformed)
            HapticFeedback.success()
        } catch {
            addedRecommendationIDs.remove(recommendation.id)
            records.forEach { modelContext.delete($0) }
            HapticFeedback.error()
            showingAddError = true
        }
    }

    /// 추천을 다 담고 캘린더를 떠날 때 — 응원 · 리뷰 부탁은 이때부터. 하나씩 담는 도중에는 끼어들지 않는다.
    private func finishAddingRecommendations() {
        guard UsageReportingService.finishAdding() else { return }
        ReviewMoments.shared.trigger(.recommendationAdded)
    }

    // MARK: 첫 단계

    /// 처음 쓰는 사람(`AppSurface.isSimple`)에게만. 예전부터 쓰던 사람은 이미 기록이 있어 묻지 않는다.
    private var showsFirstSteps: Bool {
        AppSurface.shared.isSimple && !ScreenshotMode.isActive
    }

    private var pastLeaveDue: Bool {
        !hasSeenPastLeavePrompt && PastLeavePromptBanner.isDue(profile: profile, hasRecords: !leaveRecords.isEmpty)
    }

    /// 오늘 이후 잡아 둔 휴가 — 가까운 순
    private var upcomingPlanned: [LeaveRecord] {
        let today = calendar.startOfDay(for: Date())
        return leaveRecords.filter { $0.status == .planned && $0.endDate >= today }
    }

    /// 지난 연차를 물었거나 물을 차례면 두 단계, 아니면 한 단계 (한 단계면 점을 띄우지 않는다)
    private var firstStepTotal: Int { hasSeenPastLeavePrompt || pastLeaveDue ? 2 : 1 }

    private var easyEntry: EasyEntryActions {
        EasyEntryActions(onPhoto: { showingPhotoImport = true },
                         onCalendar: { showingCalendarImport = true })
    }

    /// 한 번에 넣고 왔으면 지난 연차 질문은 답한 것으로 본다 (넣은 게 없으면 그대로)
    private func finishEasyEntry() {
        guard !leaveRecords.isEmpty else { return }
        hasSeenPastLeavePrompt = true
    }

    @ViewBuilder
    private var firstStepCard: some View {
        if showsFirstSteps {
            if pastLeaveDue {
                PastLeavePromptBanner(
                    onQuickEntry: { showingPastLeaveEntry = true },
                    onNoneYet: { withAnimation(.spring) { hasSeenPastLeavePrompt = true } },
                    step: FirstStepIndex(current: 1, total: 2),
                    easyEntry: easyEntry
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else if !hasAnsweredPlannedPrompt {
                PlannedLeavePromptCard(
                    planned: upcomingPlanned,
                    step: firstStepTotal > 1 ? FirstStepIndex(current: 2, total: 2) : nil,
                    easyEntry: easyEntry,
                    onAdd: {
                        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
                        addLeaveDate = selectedDate > tomorrow ? selectedDate : tomorrow
                        showingAddLeave = true
                    },
                    onDone: { withAnimation(.spring) { hasAnsweredPlannedPrompt = true } }
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 20) {
                    // 처음 쓰는 사람에게 맨 위에서 하나씩 — 쓴 연차와 잡아 둔 휴가를 알아야 남은 연차 · 추천이 맞는다
                    firstStepCard

                    // 보기 범위 — 한 달 / 여러 달
                    if AppSurface.shared.shows(.longView) {
                    Picker(Strings.calendarSpanLabel, selection: $spanRaw) {
                        ForEach(CalendarSpan.allCases) { s in
                            Text(Strings.calendarSpanName(months: s.rawValue)).tag(s.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: spanRaw) { _, new in
                        if new > 1 { UsageReportingService.record(event: "calendar_span:\(new)") }
                    }
                    }

                    // 옆으로 돌리기: 보기 범위를 바꾸면 달력이 그 차례 쪽에서 들어온다
                    VStack(spacing: 20) {
                    if span != .one {
                        PeriodNavigator(currentMonth: $currentMonth, span: span)
                        CalendarOverviewGrid(currentMonth: currentMonth, span: span, country: profile.country,
                                             leaveRecords: leaveRecords) { month in
                            withAnimation {
                                currentMonth = month
                                spanRaw = CalendarSpan.one.rawValue
                            }
                        }
                    } else {
                    // 월 네비게이션
                    MonthNavigator(currentMonth: $currentMonth)

                    // 날짜 탭 등록 팁
                    if AppSurface.shared.shows(.everything) {
                        TipView(AppTips.calendarTap)
                    }

                    // 공휴일 데이터 신뢰 범위를 벗어난 연도 안내
                    // (스크린샷 모드는 일부러 내년을 띄우므로 빼 둔다)
                    if !ScreenshotMode.isActive,
                       !holidayService.isHolidayDataReliable(for: calendar.component(.year, from: currentMonth), country: profile.country) {
                        HolidayDataNoticeBanner(year: calendar.component(.year, from: currentMonth))
                    }

                    // 캘린더 그리드
                    CalendarGrid(
                        currentMonth: currentMonth,
                        selectedDate: $selectedDate,
                        holidays: holidays,
                        leaveRecords: leaveRecords,
                        recommendedDates: recommendedDates,
                        warningDates: AppSurface.shared.shows(.restPace) ? burnoutWarningDates : []
                    )

                    // 범례
                    LegendView(showsRecommendation: !recommendedDates.isEmpty,
                               showsWarning: AppSurface.shared.shows(.restPace) && !burnoutWarningDates.isEmpty,
                               showsMyBreak: holidays.contains { $0.isBreak && calendar.isDate($0.date, equalTo: currentMonth, toGranularity: .month) },
                               showsChildBreak: monthHasChildBreak,
                               showsHomeHoliday: monthHasHomeHoliday,
                               leaveKinds: monthLeaveKinds)

                    // 추천이 실제로 있을 때만 안내한다 — 없는 기능을 설명하면 소음이다
                    if AppSurface.shared.shows(.everything), !recommendedDates.isEmpty {
                        TipView(AppTips.recommendation)
                    }

                    // 선택된 날짜 정보
                    SelectedDateInfo(
                        date: selectedDate,
                        holidays: holidays,
                        leaveRecords: leaveRecords,
                        recommendations: recommendations,
                        originCountry: profile.country,
                        onAddLeave: {
                            AppTips.calendarTap.invalidate(reason: .actionPerformed)
                            showingAddLeave = true
                        },
                        onEditLeave: { record in
                            recordToEdit = record
                        },
                        onDeleteLeave: { record in
                            recordToDelete = record
                            showingDeleteAlert = true
                        }
                    )
                    }
                    }
                    .leeoPan(spanRaw)

                    // 추천 휴가 — 캘린더의 노란 표시를 목록으로 풀어 준다.
                    //
                    // 예전엔 여기에 "나의 연차 일정"이 있었는데, 현황 탭의 "다가오는 휴가"와
                    // 같은 내용이라 두 탭이 겹쳤다. 캘린더에서 더 쓸모 있는 건 **아직 안 정한 날**이다.
                    if !upcomingRecommendations.isEmpty {
                        CalendarRecommendationSection(
                            recommendations: upcomingRecommendations,
                            country: profile.country,
                            addedIDs: addedRecommendationIDs,
                            leaveRecords: leaveRecords,
                            showsTravelSuggestions: AppSurface.shared.shows(.everything) && showsMRTSuggestions,
                            onAdd: addLeave(from:)
                        )
                        .id("recommendations")
                    }

                    // 한 해 최적 휴가 플랜(플러스부터) — 가까운 추천 몇 개 아래에 한 해 전체를 둔다.
                    // 무료는 잠긴 소개 카드. 처음 쓰는 화면(`AppSurface.isSimple`)에서는 여행 카드처럼 나중에 보인다.
                    if AppSurface.shared.shows(.everything) {
                        OptimalLeavePlannerCard(
                            profile: profile,
                            year: calendar.component(.year, from: currentMonth),
                            availableLeaveDays: Int(availableLeave),
                            existingLeaveRecords: leaveRecords
                        )
                        .id("planner")
                    }
                }
                .padding()
            }
            // 카드(`cardSurface`)가 바탕에서 떠 보이도록 한 단계 옅은 바탕
            .background(AppTheme.Colors.paper)
            // 스크린샷 모드: 추천 목록이 화면 위로 오게 내려 둔다
            .task(id: upcomingRecommendations.count) {
                guard ScreenshotMode.scrollTarget == "recommendations", !upcomingRecommendations.isEmpty else { return }
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo("recommendations", anchor: .top)
            }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .task(id: "\(calendar.component(.year, from: currentMonth))-\(Int(availableLeave))-\(leaveRecords.count)-\(profile.preferredDurationRaw)-\(profile.preferLongWeekend)-\(profile.preferConsecutive)-\(profile.avoidPeakSeason)") {
                computeRecommendations(year: calendar.component(.year, from: currentMonth))
            }
            .onDisappear(perform: finishAddingRecommendations)
            // 넓은 화면(Mac)은 캘린더가 늘 떠 있다 — 앱을 떠날 때가 다 담은 때다
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { finishAddingRecommendations() }
            }
            .alert(Strings.alert, isPresented: $showingAddError) {
                Button(Strings.confirm, role: .cancel) { }
            } message: {
                Text(Strings.saveFailed)
            }
            .sheet(isPresented: $showingAddLeave) {
                // 달력에서 바로 고르고 저장 — 반차 · 종류 · 메모는 그 안에서 원래 양식으로
                QuickAddLeaveSheet(profile: profile, initialDate: addLeaveDate ?? selectedDate)
                    .onDisappear { addLeaveDate = nil }
            }
            .sheet(isPresented: $showingPhotoImport, onDismiss: finishEasyEntry) {
                PhotoImportSheet()
            }
            .sheet(isPresented: $showingCalendarImport, onDismiss: finishEasyEntry) {
                CalendarImportSheet(existingRecords: Array(leaveRecords))
            }
            .sheet(isPresented: $showingPastLeaveEntry) {
                PastLeaveQuickEntrySheet(profile: profile)
                    .onDisappear {
                        // 현황과 같다 — 취소했으면 질문을 그대로 두고, 넣었을 때만 다음 단계(연휴 제안)로
                        guard !leaveRecords.isEmpty else { return }
                        hasSeenPastLeavePrompt = true
                        offersPlanAfterPastEntry = true
                    }
            }
            .sheet(item: $recordToEdit) { record in
                EditLeaveSheet(record: record, profile: profile) {
                    recordToEdit = nil
                }
            }
            .alert(Strings.deleteLeave, isPresented: $showingDeleteAlert) {
                Button(Strings.cancel, role: .cancel) { }
                Button(Strings.delete, role: .destructive) {
                    if let record = recordToDelete { deleteRecord(record) }
                }
            } message: {
                Text(Strings.deleteLeaveConfirm)
            }
            .alert(Strings.alert, isPresented: $showingDeleteError) {
                Button(Strings.confirm, role: .cancel) { }
            } message: {
                Text(Strings.deleteFailed)
            }
        }
    }

}

// MARK: - 공휴일 데이터 만료 안내 배너
struct HolidayDataNoticeBanner: View {
    let year: Int

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppTheme.Colors.ember)
                .voDecorative()
            Text(Strings.holidayDataMayBeInaccurate(year))
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.Colors.ember.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 월 네비게이터
struct MonthNavigator: View {
    @Binding var currentMonth: Date

    private let calendar = Calendar.app

    var monthYearString: String {
        let year = calendar.component(.year, from: currentMonth)
        let month = calendar.component(.month, from: currentMonth)
        return Strings.monthYearFormat(year: year, month: month)
    }

    var body: some View {
        HStack {
            Button(action: previousMonth) {
                Image(systemName: "chevron.backward")
                    .font(.title2)
                    .foregroundStyle(AppTheme.Colors.ink)
            }
            .accessibilityLabel(Text(Strings.previousMonth))
            // 음성 제어: "이전 달" 말고 그 달 이름으로도 부를 수 있게
            .accessibilityInputLabels([Text(Strings.previousMonth), Text(monthLabel(offset: -1))])

            Spacer()

            Text(monthYearString)
                .font(.title2.bold())
                .voHeader()

            Spacer()

            Button(action: nextMonth) {
                Image(systemName: "chevron.forward")
                    .font(.title2)
                    .foregroundStyle(AppTheme.Colors.ink)
            }
            .accessibilityLabel(Text(Strings.nextMonth))
            .accessibilityInputLabels([Text(Strings.nextMonth), Text(monthLabel(offset: 1))])
        }
        .padding(.horizontal)
        .accessibilityAction(named: Text(Strings.previousMonth), previousMonth)
        .accessibilityAction(named: Text(Strings.nextMonth), nextMonth)
    }

    /// 앞뒤 달의 이름 ("2026년 11월") — 음성 제어로 부르는 이름
    private func monthLabel(offset: Int) -> String {
        let target = calendar.date(byAdding: .month, value: offset, to: currentMonth) ?? currentMonth
        return Strings.monthYearFormat(year: calendar.component(.year, from: target),
                                       month: calendar.component(.month, from: target))
    }

    private func previousMonth() {
        if let newMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) {
            currentMonth = newMonth
        }
    }

    private func nextMonth() {
        if let newMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) {
            currentMonth = newMonth
        }
    }
}

// MARK: - 캘린더 그리드
struct CalendarGrid: View {
    let currentMonth: Date
    @Binding var selectedDate: Date
    var recommendedDates: Set<Date> = []
    var warningDates: Set<Date> = []
    /// 날(0시)마다 그 날의 휴가 (취소 제외, 대표부터) — 칸 하나를 그릴 때 막대 · 색 · 이음을 묻느라
    /// 열 번 넘게 찾는다. 그때마다 모든 기록을 훑지 않게 한 번만 만든다.
    private let leaveByDay: [Date: [LeaveRecord]]
    /// 공휴일이 있는 날 · 그중 내 방학인 날 (0시)
    private let holidayDays: Set<Date>
    private let breakDays: Set<Date>

    private let calendar = Calendar.app

    init(currentMonth: Date, selectedDate: Binding<Date>, holidays: [Holiday], leaveRecords: [LeaveRecord],
         recommendedDates: Set<Date> = [], warningDates: Set<Date> = []) {
        self.currentMonth = currentMonth
        self._selectedDate = selectedDate
        self.recommendedDates = recommendedDates
        self.warningDates = warningDates
        let cal = Calendar.app
        // 보이는 달 앞뒤 한 주까지만 — 주말을 이을 때 이웃 날을 본다
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: currentMonth)) ?? currentMonth
        let from = cal.date(byAdding: .day, value: -8, to: monthStart) ?? monthStart
        let to = cal.date(byAdding: .day, value: 40, to: monthStart) ?? monthStart
        var byDay: [Date: [LeaveRecord]] = [:]
        for record in leaveRecords where record.status != .cancelled {
            var d = max(cal.startOfDay(for: record.startDate), from)
            let last = min(cal.startOfDay(for: record.endDate), to)
            while d <= last {
                byDay[d, default: []].append(record)
                guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
                d = next
            }
        }
        self.leaveByDay = byDay.mapValues(Self.representativeFirst)
        self.holidayDays = Set(holidays.map { cal.startOfDay(for: $0.date) })
        self.breakDays = Set(holidays.filter(\.isBreak).map { cal.startOfDay(for: $0.date) })
    }

    /// 종일 휴가가 반차 · 시간 단위보다 먼저, 그다음 긴 휴가 — 며칠짜리 연차 중 하루에 몇 시간을 넣어도 선 색이 끊기지 않는다.
    private static func representativeFirst(_ records: [LeaveRecord]) -> [LeaveRecord] {
        records.sorted { a, b in
            if (a.length == .full) != (b.length == .full) { return a.length == .full }
            let spanA = a.endDate.timeIntervalSince(a.startDate)
            let spanB = b.endDate.timeIntervalSince(b.startDate)
            if spanA != spanB { return spanA > spanB }
            return a.startDate < b.startDate
        }
    }
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.foldLayout) private var fold
    @AppStorage("firstWeekday") private var firstWeekdayRaw = 0

    /// 달력 첫 칸의 요일 (1=일, 2=월, 7=토)
    private var firstWeekday: Int {
        HolidayService.firstWeekday(for: DayOffCalendar.shared.country, override: firstWeekdayRaw)
    }

    /// 첫 요일부터 차례로 늘어선 7개 요일
    private var orderedWeekdays: [Int] {
        (0..<7).map { (firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// 내 방학 날 — 쉬는 날이지만 공휴일(빨강)과 구분해 남색으로 그린다
    private func isMyBreak(_ date: Date) -> Bool {
        breakDays.contains(calendar.startOfDay(for: date))
    }

    var daysInMonth: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: currentMonth),
              let firstDay = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth)) else {
            return []
        }

        let leadingBlanks = (calendar.component(.weekday, from: firstDay) - firstWeekday + 7) % 7
        var days: [Date?] = Array(repeating: nil, count: leadingBlanks)

        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                days.append(date)
            }
        }

        while days.count % 7 != 0 {
            days.append(nil)
        }

        return days
    }

    var body: some View {
        VStack(spacing: 8) {
            // 요일 헤더
            HStack {
                ForEach(orderedWeekdays, id: \.self) { weekday in
                    Text(Strings.weekdays[weekday - 1])
                        .font(.body.bold())
                        // 아랍어 요일(أربعاء · خميس)은 한 칸에 두 줄로 꺾였다 — 한 줄에 맞춰 줄인다
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(weekdayHeaderColor(weekday))
                        .frame(maxWidth: .infinity)
                }
            }

            // 날짜 그리드
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                ForEach(Array(daysInMonth.enumerated()), id: \.offset) { _, date in
                    if let date = date {
                        Button {
                            selectedDate = date
                        } label: {
                            DayCell(
                                date: date,
                                isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                                isHoliday: isHoliday(date) && !isMyBreak(date),
                                isLeave: isLeave(date),
                                leaveCount: leaveRecordsOn(date).count,
                                isMakeupWorkday: HolidayService.isMakeupWorkday(date, country: DayOffCalendar.shared.country),
                                isShiftOff: HolidayService.shiftOffKeys.contains(HolidayService.partTimeKey(date)),
                                isChildBreak: DayOffCalendar.shared.childBreakName(on: date) != nil,
                                isAnniversary: !DayOffCalendar.shared.anniversaryNames(on: date).isEmpty,
                                isHomeHoliday: DayOffCalendar.shared.homeHolidayName(on: date) != nil,
                                isGoldLeave: isGoldLeave(date),
                                barVisible: showsRestBar(date),
                                barColor: restBarColor(date),
                                leaveConnectsLeft: restConnectsLeft(date),
                                leaveConnectsRight: restConnectsRight(date),
                                isRecommended: recommendedDates.contains(calendar.startOfDay(for: date)),
                                isBurnoutWarning: warningDates.contains(calendar.startOfDay(for: date)),
                                isToday: calendar.isDateInToday(date)
                            )
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear
                            .frame(height: LayoutMode.isLargeScreen(horizontalSizeClass) || fold.isUnfolded ? 64 : 40)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .padding()
        .cardSurface()
    }

    private func isHoliday(_ date: Date) -> Bool {
        holidayDays.contains(calendar.startOfDay(for: date))
    }

    private func isLeave(_ date: Date) -> Bool {
        leaveRecord(on: date) != nil
    }

    /// 금박을 입힐 날 — 내 휴가이고 색을 따로 고르지 않은 종류일 때 (고른 색이 있으면 그 색 막대만 선다)
    private func isGoldLeave(_ date: Date) -> Bool {
        guard let record = leaveRecord(on: date) else { return false }
        return record.customTypeId == nil && !LeaveStyleStore.shared.hasCustomColor(for: record.category)
    }

    /// 그 날의 대표 휴가 — 막대를 이 휴가 종류의 색으로 칠한다
    private func leaveRecord(on date: Date) -> LeaveRecord? {
        leaveRecordsOn(date).first
    }

    /// 그 날의 휴가 기록 (취소 제외), 대표부터
    private func leaveRecordsOn(_ date: Date) -> [LeaveRecord] {
        leaveByDay[calendar.startOfDay(for: date)] ?? []
    }

    /// 요일 헤더 색 — 그 나라 주말만 칠한다 (토요일 파랑, 다른 주말 빨강)
    private func weekdayHeaderColor(_ weekday: Int) -> Color {
        guard HolidayService.weekendDays(for: DayOffCalendar.shared.country).contains(weekday) else { return AppTheme.Colors.ink }
        return weekday == 7 ? .blue : .red
    }

    private func isWeekendDate(_ date: Date) -> Bool {
        HolidayService.isRestWeekend(date, country: DayOffCalendar.shared.country, calendar: calendar)
    }

    /// 평일 쉬는 날(휴가·공휴일) — 주말 브릿지의 앵커
    private func isRestAnchor(_ date: Date) -> Bool {
        isLeave(date) || isHoliday(date)
    }

    /// 주말 블록의 앞(금) 또는 뒤(월) 평일이 쉬는 날이면 그 주말도 선으로 이어준다.
    /// 한쪽만 휴가/공휴일이어도 적용 → 금(휴/공)요일이면 토·일, 월(휴/공)요일이면 토·일이 이어짐.
    private func isBridgedWeekend(_ date: Date) -> Bool {
        guard isWeekendDate(date) else { return false }
        var start = date
        while let p = calendar.date(byAdding: .day, value: -1, to: start), isWeekendDate(p) {
            start = p
        }
        var end = date
        while let n = calendar.date(byAdding: .day, value: 1, to: end), isWeekendDate(n) {
            end = n
        }
        let before = calendar.date(byAdding: .day, value: -1, to: start)
        let after = calendar.date(byAdding: .day, value: 1, to: end)
        return (before.map(isRestAnchor) ?? false) || (after.map(isRestAnchor) ?? false)
    }

    /// 선(막대) 후보 — 휴가·공휴일·브릿지 주말
    private func baseCovered(_ date: Date) -> Bool {
        isLeave(date) || isHoliday(date) || isBridgedWeekend(date)
    }

    /// 실제로 막대를 그릴지 — 휴가는 단독도 표시, 공휴일·주말은 인접한 쉬는 날과 이어질 때만.
    /// (외톨이 공휴일은 기존처럼 점으로 표시)
    private func showsRestBar(_ date: Date) -> Bool {
        if isLeave(date) { return true }
        guard baseCovered(date) else { return false }
        let prev = calendar.date(byAdding: .day, value: -1, to: date)
        let next = calendar.date(byAdding: .day, value: 1, to: date)
        return (prev.map(baseCovered) ?? false) || (next.map(baseCovered) ?? false)
    }

    /// 막대 색 — 휴가색/공휴일색, 브릿지 주말은 인접 앵커 기준(휴가 우선)
    private func restBarColor(_ date: Date) -> Color {
        if let record = leaveRecord(on: date) { return record.displayColor }
        if isMyBreak(date) { return .indigo }
        if isHoliday(date) { return AppTheme.Colors.holiday }
        var start = date
        while let p = calendar.date(byAdding: .day, value: -1, to: start), isWeekendDate(p) { start = p }
        var end = date
        while let n = calendar.date(byAdding: .day, value: 1, to: end), isWeekendDate(n) { end = n }
        let before = calendar.date(byAdding: .day, value: -1, to: start)
        let after = calendar.date(byAdding: .day, value: 1, to: end)
        // 휴가에 붙은 주말은 그 휴가 색으로 잇는다 (앞쪽 휴가 우선)
        if let near = before.flatMap(leaveRecord(on:)) ?? after.flatMap(leaveRecord(on:)) { return near.displayColor }
        // 내 방학에 붙은 주말은 방학 색으로 잇는다
        let nearBreak = (before.map(isMyBreak) ?? false) || (after.map(isMyBreak) ?? false)
        return nearBreak ? .indigo : AppTheme.Colors.holiday
    }

    /// 전날도 막대이고 같은 주 안에서 이어지는 경우 (첫 열은 좌측 연결 없음)
    private func restConnectsLeft(_ date: Date) -> Bool {
        guard showsRestBar(date) else { return false }
        if calendar.component(.weekday, from: date) == firstWeekday { return false }
        guard let prev = calendar.date(byAdding: .day, value: -1, to: date) else { return false }
        return showsRestBar(prev)
    }

    /// 다음날도 막대이고 같은 주 안에서 이어지는 경우 (마지막 열은 우측 연결 없음)
    private func restConnectsRight(_ date: Date) -> Bool {
        guard showsRestBar(date) else { return false }
        if calendar.component(.weekday, from: date) == orderedWeekdays[6] { return false }
        guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return false }
        return showsRestBar(next)
    }
}

// MARK: - 날짜 셀
struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isHoliday: Bool
    let isLeave: Bool
    /// 그 날 휴가 수 — 둘 이상이면 막대 끝에 점을 찍는다 (막대 색은 대표 휴가 하나, 나머지는 날짜 상세에서)
    var leaveCount: Int = 0
    /// 중국 调休 보충 근무일 — 토·일이지만 평일처럼 그리고 '班' 표시를 단다
    var isMakeupWorkday: Bool = false
    /// 교대 근무로 쉬는 평일 — 주말처럼 칠하고 '휴무' 표시를 단다
    var isShiftOff: Bool = false
    /// 자녀 방학 — 날짜 위쪽에 청록 선 (참고 표시라 배경은 건드리지 않는다)
    var isChildBreak: Bool = false
    /// 가족 기념일 — 왼쪽 위 작은 하트 (쉬는 날 표시와 겹치지 않게)
    var isAnniversary: Bool = false
    /// 사는 곳에만 있는 공휴일 — 쉬는 날로 치지 않으면 빈 링으로, 치면 일반 공휴일처럼 보인다
    var isHomeHoliday: Bool = false
    /// 내 휴가 날 — 칸에 금박을 입힌다. 금색이 보이면 쉬는 날이다.
    var isGoldLeave: Bool = false
    var barVisible: Bool = false
    var barColor: Color = AppTheme.Colors.leave
    var leaveConnectsLeft: Bool = false
    var leaveConnectsRight: Bool = false
    var isRecommended: Bool = false
    var isBurnoutWarning: Bool = false
    let isToday: Bool

    private let calendar = Calendar.app

    // iPad·Mac 처럼 넓으면 칸을 키운다 — 폰 크기 그대로면 넓은 화면에서 달력이 작고 허전하다
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// 아이폰 듀오를 펴면 판 한 장도 폰보다 넓다(가로 약 463pt, 세로 669pt) — 칸을 키운다.
    @Environment(\.foldLayout) private var fold
    private var isWide: Bool { LayoutMode.isLargeScreen(sizeClass) || fold.isUnfolded }
    /// '색 없이 구별' — 공휴일은 날짜에 밑줄, 추천일은 작은 별을 더한다(색만으로 구분하지 않게)
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    /// '대비 증가' — 오늘 링을 굵게, 흐린 보조 표시를 진하게
    @Environment(\.colorSchemeContrast) private var contrast
    /// 칸 모서리의 작은 표시(하트·班·휴무) — 글자 크기 설정을 따라 커진다
    @ScaledMetric(relativeTo: .caption2) private var markFontSize: CGFloat = 9
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(SecondaryCalendar.storageKey) private var secondaryCalendarRaw = ""
    /// 보조 달력의 날짜 — 아주 큰 글자에서는 칸에 들어가지 않아 날짜 카드에서만 보여 준다
    private var secondaryDay: String? {
        guard dynamicTypeSize < .accessibility1 else { return nil }
        return SecondaryCalendar(rawValue: secondaryCalendarRaw)?.dayText(for: date)
    }
    /// 폰에서는 보조 날짜가 들어갈 자리만큼 칸을 키우고 막대·점을 그 아래로 내린다
    private var cellHeight: CGFloat { isWide ? 64 : (secondaryDay == nil ? 40 : 50) }
    private var circleSize: CGFloat { isWide ? 46 : 34 }
    private var markOffset: CGFloat { isWide ? 22 : 14 }
    private var restMarkOffset: CGFloat { !isWide && secondaryDay != nil ? 20 : markOffset }

    var dayNumber: Int {
        calendar.component(.day, from: date)
    }

    var isWeekend: Bool {
        HolidayService.isWeekendDay(date, country: DayOffCalendar.shared.country, calendar: calendar)
    }

    /// 주말 중 토요일은 파랑, 나머지 주말(일요일·중동의 금요일)은 공휴일 색
    var textColor: Color {
        if isSelected {
            return AppTheme.Colors.paper
        } else if isGoldLeave {
            return AppTheme.Colors.onGoldLeaf
        } else if isMakeupWorkday && !isHoliday {
            return AppTheme.Colors.ink
        } else if isHoliday || (isWeekend && calendar.component(.weekday, from: date) != 7) {
            return AppTheme.Colors.holiday
        } else if isWeekend || isShiftOff {
            return AppTheme.Colors.weekend
        }
        return AppTheme.Colors.ink
    }

    var body: some View {
        ZStack {
            // 자녀 방학 — 옅은 청록 띠를 칸 사이까지 이어 깐다 (참고 표시라 다른 표식보다 뒤에)
            if isChildBreak {
                Rectangle()
                    .fill(Color.teal.opacity(0.15))
                    .frame(height: cellHeight - 4)
                    .padding(.horizontal, -4)
            }

            // 휴가·공휴일: 연속된 쉬는 날(+인접 주말)은 칸 사이를 메워 하나의 선으로 표현.
            // 선택 원보다 먼저(뒤에) 깔아 원이 막대에 잘리지 않게 한다 — 막대는 원 양옆으로만 보인다.
            if barVisible {
                leaveBar
            }

            // 금박 — 쉬는 날. 고른 날 · 오늘 표시는 먹남색이라 금박과 섞이지 않는다.
            if isGoldLeave && !isSelected {
                RoundedRectangle(cornerRadius: AppRadius.inner, style: .continuous)
                    .fill(AppTheme.Colors.goldFoil)
                    .frame(width: circleSize, height: circleSize)
            }

            if isSelected {
                Circle()
                    .fill(AppTheme.Colors.ink)
                    .frame(width: circleSize, height: circleSize)
            } else if isToday {
                Circle()
                    .stroke(AppTheme.Colors.ink, lineWidth: contrast == .increased ? 3 : 2)
                    .frame(width: circleSize, height: circleSize)
            }

            // 같은 날 휴가가 여럿 — 막대 오른쪽 끝에 점. 선택 원 위에 그려 가려지지 않게 한다
            if leaveCount > 1 {
                Circle()
                    .fill(Color.primary)
                    .frame(width: 5, height: 5)
                    .overlay(Circle().stroke(AppTheme.Colors.card, lineWidth: 1.5))
                    .offset(x: markOffset, y: restMarkOffset)
            }

            // 추천: 최적 플랜이 제안하는 연차일 — 노란 배경으로 강조
            if isRecommended && !isSelected {
                Circle()
                    .fill(AppTheme.Colors.crown.opacity(0.3))
                    .frame(width: circleSize, height: circleSize)
            }

            // 번아웃 주의 구간 — 주황 점선 링으로 "구간" 강조 (배경 칠 X, 다른 표식과 겹쳐도 구분)
            if isBurnoutWarning && !isSelected {
                Circle()
                    .stroke(AppTheme.Colors.warning.opacity(0.7),
                            style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    .frame(width: circleSize - 4, height: circleSize - 4)
            }

            // 외톨이 공휴일은 점으로 표시
            if isHoliday && !isSelected && !barVisible {
                Circle()
                    .fill(AppTheme.Colors.holiday)
                    .frame(width: 6, height: 6)
                    .offset(y: restMarkOffset)
            } else if isHomeHoliday && !isHoliday && !isSelected && !barVisible {
                // 사는 곳 공휴일(참고) — 빈 링
                Circle()
                    .stroke(AppTheme.Colors.holiday, lineWidth: 1.5)
                    .frame(width: 7, height: 7)
                    .offset(y: restMarkOffset)
            }

            Text("\(dayNumber)")
                .font(.system(isWide ? .title3 : .body, weight: (isToday || isRecommended || isGoldLeave) ? .bold : .regular))
                .foregroundStyle(textColor)
                .underline(differentiateWithoutColor && (isHoliday || isHomeHoliday) && !isSelected)
                // 일곱 칸 격자라 칸 너비는 늘릴 수 없다. 아주 큰 글자에서는 '…'로 자르지 않고
                // 칸에 들어갈 만큼만 줄여 날짜를 끝까지 읽히게 한다.
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .offset(y: secondaryDay == nil ? 0 : (isWide ? -7 : -5))

            if let secondaryDay {
                Text(verbatim: secondaryDay)
                    .font(.system(size: markFontSize * (isWide ? 1.2 : 1)))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? AppTheme.Colors.paper : isGoldLeave ? AppTheme.Colors.onGoldLeaf : (contrast == .increased ? AppTheme.Colors.ink : AppTheme.Colors.inkSoft))
                    .offset(y: isWide ? 11 : 8)
            }

            if isAnniversary && !isSelected {
                Image(systemName: "heart.fill")
                    .font(.system(size: markFontSize * (isWide ? 1.1 : 0.8)))
                    .foregroundStyle(.pink)
                    .offset(x: -markOffset, y: -markOffset)
            }

            // 색 없이 구별: 노란 칠만으로는 추천일을 알아볼 수 없다
            if differentiateWithoutColor && isRecommended && !isSelected {
                Image(systemName: "star.fill")
                    .font(.system(size: markFontSize * (isWide ? 1.1 : 0.8)))
                    .foregroundStyle(AppTheme.Colors.ember)
                    .offset(x: -markOffset, y: markOffset)
            }

            if (isMakeupWorkday || isShiftOff) && !isSelected {
                Text(isShiftOff ? Strings.shiftOff : Strings.makeupWorkdayMark)
                    .font(.system(size: markFontSize * (isWide ? 1.2 : 1), weight: .semibold))
                    .foregroundStyle(contrast == .increased ? .primary : .secondary)
                    .offset(x: markOffset, y: -markOffset)
            }
        }
        .frame(height: cellHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Strings.accessibilityDayLabel(day: dayNumber, isToday: isToday, isHoliday: isHoliday, isLeave: isLeave, leaveCount: leaveCount, isSelected: isSelected))
        .accessibilityHint(isRecommended ? Text(Strings.recommendedSchedule) : Text(""))
        .accessibilityValue(isAnniversary ? Text(Strings.familyAnniversaryTag) : Text(""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// 휴가·공휴일 막대 — 양 끝(고립/시작/끝)은 둥글게, 이어지는 쪽은 칸 사이 간격(8pt)을
    /// 음수 패딩으로 메워 옆 칸 막대와 하나의 선처럼 연결된다.
    private var leaveBar: some View {
        let r: CGFloat = 3
        // 막대는 선택 원 뒤에 깔리므로 항상 본래 색을 써서 양옆 칸과 하나의 선으로 이어진다.
        let fill = barColor
        return fill
            .frame(maxWidth: .infinity, minHeight: 6, maxHeight: 6)
            .clipShape(
                .rect(
                    topLeadingRadius: leaveConnectsLeft ? 0 : r,
                    bottomLeadingRadius: leaveConnectsLeft ? 0 : r,
                    bottomTrailingRadius: leaveConnectsRight ? 0 : r,
                    topTrailingRadius: leaveConnectsRight ? 0 : r
                )
            )
            .padding(.leading, leaveConnectsLeft ? -5 : 0)
            .padding(.trailing, leaveConnectsRight ? -5 : 0)
            .offset(y: restMarkOffset)
    }
}

// MARK: - 범례
struct LegendView: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    var showsRecommendation: Bool = false
    var showsWarning: Bool = false
    var showsMyBreak: Bool = false
    var showsChildBreak: Bool = false
    var showsHomeHoliday: Bool = false
    /// 이 달에 보이는 휴가 종류(이름·색) — 비면 기본 "연차" 하나만
    var leaveKinds: [(name: String, color: Color)] = []

    var body: some View {
        // 본문 크기 글자로는 5개가 한 줄에 안 들어간다 — 한 줄을 고집하면 "Holid/ay"처럼
        // 단어가 잘린다. 자리가 모자라면 다음 줄로 흐르게 둔다.
        LeaveFlowLayout(spacing: 16, lineSpacing: 6) {
            LegendItem(color: AppTheme.Colors.holiday, text: Strings.holiday)
            if leaveKinds.isEmpty {
                LegendItem(color: AppTheme.Colors.leave, text: Strings.annualLeave)
            } else {
                ForEach(leaveKinds.indices, id: \.self) { i in
                    LegendItem(color: leaveKinds[i].color, text: leaveKinds[i].name)
                }
            }
            LegendItem(color: AppTheme.Colors.weekend, text: Strings.weekend)
            if showsRecommendation {
                LegendItem(color: AppTheme.Colors.crown, text: Strings.tabRecommendations,
                           symbol: differentiateWithoutColor ? "star.fill" : nil)
            }
            if showsWarning {
                LegendItem(color: AppTheme.Colors.warning, text: Strings.burnoutWarningLegend, dashed: true)
            }
            if showsMyBreak {
                LegendItem(color: .indigo, text: Strings.myBreakLabel)
            }
            if showsChildBreak {
                LegendItem(color: .teal.opacity(0.35), text: Strings.childBreakTag)
            }
            if showsHomeHoliday {
                LegendItem(color: AppTheme.Colors.holiday,
                           text: HolidayService.homePlaceName(for: DayOffCalendar.shared.country) ?? "", hollow: true)
            }
        }
        .font(.body)
        .accessibilityElement(children: .combine)
    }
}

struct LegendItem: View {
    let color: Color
    let text: String
    /// 달력의 번아웃 주의 표시처럼 점선 링으로 그린다 — 범례가 점이면 링과 연결이 안 된다
    var dashed = false
    /// 사는 곳 공휴일처럼 빈 링으로 그린다
    var hollow = false
    /// '색 없이 구별' 일 때 점 대신 그리는 기호 — 달력 칸에 붙는 기호와 같다
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.Colors.ember)
                    .voDecorative()
            } else if hollow {
                Circle()
                    .stroke(color, lineWidth: 1.5)
                    .frame(width: 8, height: 8)
            } else if dashed {
                Circle()
                    .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    .frame(width: 12, height: 12)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
            }
            Text(text)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .lineLimit(1)   // 항목 안에서는 줄을 바꾸지 않는다 — 줄바꿈은 레이아웃이 항목 단위로 한다
                .fixedSize()
        }
    }
}

/// 가로로 채우다 자리가 모자라면 다음 줄로 넘기는 단순 흐름 레이아웃.
///
/// 글자를 본문 크기 이상으로 키우면서 한 줄 HStack을 유지하면 단어가 잘린다.
/// SwiftUI 기본 스택에는 "넘치면 줄바꿈"이 없어서 최소한으로 직접 만든다.
struct LeaveFlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var lineWidth: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if lineWidth > 0, lineWidth + spacing + size.width > maxWidth {
                totalHeight += lineHeight + lineSpacing
                maxLineWidth = max(maxLineWidth, lineWidth)
                lineWidth = size.width
                lineHeight = size.height
            } else {
                lineWidth += (lineWidth > 0 ? spacing : 0) + size.width
                lineHeight = max(lineHeight, size.height)
            }
        }
        maxLineWidth = max(maxLineWidth, lineWidth)
        // 줄이 넘어가면 제안 폭을 그대로 쓴다 — 가장 긴 줄 폭으로 줄이면 배치 때 그 좁은 폭으로
        // 다시 줄바꿈해 한 줄이 더 생기고, 계산한 높이를 넘쳐 아래 카드와 겹친다.
        let wrapped = totalHeight > 0
        totalHeight += lineHeight
        return CGSize(width: wrapped && maxWidth.isFinite ? maxWidth : min(maxLineWidth, maxWidth), height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // 줄을 먼저 나눈 뒤 줄마다 가운데로 놓는다
        var lines: [[(Subviews.Element, CGSize)]] = [[]]
        var lineWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if lineWidth > 0, lineWidth + spacing + size.width > bounds.width {
                lines.append([])
                lineWidth = 0
            }
            lineWidth += (lineWidth > 0 ? spacing : 0) + size.width
            lines[lines.count - 1].append((subview, size))
        }
        var y = bounds.minY
        for line in lines where !line.isEmpty {
            let width = line.map(\.1.width).reduce(0, +) + spacing * CGFloat(line.count - 1)
            var x = bounds.minX + max(0, (bounds.width - width) / 2)
            let lineHeight = line.map(\.1.height).max() ?? 0
            for (subview, size) in line {
                subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += lineHeight + lineSpacing
        }
    }
}

// MARK: - 선택된 날짜 정보
struct SelectedDateInfo: View {
    let date: Date
    let holidays: [Holiday]
    let leaveRecords: [LeaveRecord]
    var recommendations: [LeaveRecommendation] = []
    var originCountry: Country = .korea
    /// 선택한 날짜로 바로 휴가를 등록하는 액션 (종일 휴가가 없는 날짜에만 노출)
    var onAddLeave: (() -> Void)? = nil
    /// 그 날 등록된 휴가를 바로 고치거나 지우는 액션 (휴가가 있는 날짜에만 노출)
    var onEditLeave: ((LeaveRecord) -> Void)? = nil
    var onDeleteLeave: ((LeaveRecord) -> Void)? = nil

    @AppStorage(SecondaryCalendar.storageKey) private var secondaryCalendarRaw = ""

    private let calendar = Calendar.app

    var holidayOnDate: Holiday? {
        holidays.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// 그 날의 휴가 전부 — 같은 날 연차 2시간 + 특별휴가 1시간처럼 여러 개일 수 있다 (이탈리아 피드백 3차)
    var leavesOnDate: [LeaveRecord] {
        let dayStart = calendar.startOfDay(for: date)
        return leaveRecords.filter { record in
            let recordStart = calendar.startOfDay(for: record.startDate)
            let recordEnd = calendar.startOfDay(for: record.endDate)
            return dayStart >= recordStart && dayStart <= recordEnd && record.status != .cancelled
        }
        .sorted { $0.startDate < $1.startDate }
    }

    /// 선택일이 포함된 추천 일정 — 상세는 아래 '추천 휴가 일정' 목록이 보여 준다
    var recommendationOnDate: LeaveRecommendation? {
        let dayStart = calendar.startOfDay(for: date)
        return recommendations.first { rec in
            let s = calendar.startOfDay(for: rec.startDate)
            let e = calendar.startOfDay(for: rec.endDate)
            return dayStart >= s && dayStart <= e
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(date.appFormatted(date: .full))
                .font(.headline)
                .voHeader()

            if let secondary = SecondaryCalendar(rawValue: secondaryCalendarRaw) {
                Text(verbatim: secondary.cardText(for: date))
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
            }

            if let holiday = holidayOnDate {
                HStack {
                    Image(systemName: holiday.isBreak ? "graduationcap.fill" : "flag.fill")
                        .foregroundStyle(holiday.isBreak ? .indigo : .red)
                        .voDecorative()
                    Text(holiday.name)
                    if holiday.isSubstitute {
                        Text("(\(Strings.substituteHoliday))")
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    } else if holiday.isBreak {
                        Text("(\(Strings.myBreakLabel))")
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            // 교대 근무일은 아래 교대 줄이 따로 알린다
            if HolidayService.isMakeupWorkday(date, country: DayOffCalendar.shared.country, includeShift: false) {
                HStack {
                    Image(systemName: "briefcase.fill")
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .voDecorative()
                    Text(Strings.makeupWorkday)
                }
                .accessibilityElement(children: .combine)
            }

            if DayOffCalendar.shared.isLeaveBlocked(date) {
                HStack {
                    Image(systemName: "nosign")
                        .foregroundStyle(AppTheme.Colors.ember)
                        .voDecorative()
                    if let period = DayOffCalendar.shared.blackoutPeriodName(on: date) {
                        Text(Strings.blackoutPeriodDayLabel(period))
                    } else {
                        Text(Strings.blackoutDayLabel)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            // 함께 보는 곳(사는 곳·본사 나라) 공휴일 — 쉬는 날로 치면 위 공휴일 줄에 이미 이름이 있으니 표시만 덧붙인다
            if let homeHoliday = DayOffCalendar.shared.homeHolidayName(on: date) {
                HStack {
                    Image(systemName: "mappin.circle.fill")
                        .foregroundStyle(AppTheme.Colors.holiday)
                        .voDecorative()
                    if holidayOnDate?.name != homeHoliday {
                        Text(homeHoliday)
                    }
                    if let place = HolidayService.homePlaceName(for: DayOffCalendar.shared.country) {
                        Text("(\(place))")
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            // 파트타임 쉬는 요일 — 이번 주만 다른 날로 옮기기 / 원래대로
            PartTimeDayRow(date: date, country: originCountry)
            // 교대 근무 — 이 날을 휴무/근무로
            ShiftDayRow(date: date)

            ForEach(DayOffCalendar.shared.anniversaryNames(on: date), id: \.self) { name in
                HStack {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.pink)
                        .voDecorative()
                    Text(name)
                    Text("(\(Strings.familyAnniversaryTag))")
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                }
                .accessibilityElement(children: .combine)
            }

            if let childBreak = DayOffCalendar.shared.childBreakName(on: date) {
                HStack {
                    Image(systemName: "figure.and.child.holdinghands")
                        .foregroundStyle(.teal)
                        .voDecorative()
                    Text(childBreak)
                    Text("(\(Strings.childBreakTag))")
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                }
                .accessibilityElement(children: .combine)
            }

            ForEach(Array(leavesOnDate.enumerated()), id: \.element.id) { index, leave in
                if index > 0 { Divider() }
                HStack {
                    Image(systemName: "calendar.badge.checkmark")
                        .foregroundStyle(leave.displayColor)
                        .voDecorative()
                    Text(leave.displayTypeName)
                    if leave.length != .full {
                        Text(leave.lengthLabel)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                    if !leave.note.isEmpty {
                        Text("- \(leave.note)")
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                }
                .accessibilityElement(children: .combine)

                // 날짜를 눌러 확인한 김에 바로 고칠 수 있게 — 예전엔 휴가 사용 내역까지 들어가야 했다
                if onEditLeave != nil || onDeleteLeave != nil {
                    HStack(spacing: 8) {
                        if let onEditLeave {
                            Button { onEditLeave(leave) } label: {
                                Label(Strings.edit, systemImage: "pencil")
                                    .font(.body)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        if let onDeleteLeave {
                            Button(role: .destructive) { onDeleteLeave(leave) } label: {
                                Label(Strings.delete, systemImage: "trash")
                                    .font(.body)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                        }
                    }
                }
            }

            if holidayOnDate == nil && leavesOnDate.isEmpty && recommendationOnDate == nil {
                Text(Strings.noSchedule)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
            }

            // 선택한 날짜로 바로 등록 — 종일 휴가가 있는 날만 숨긴다.
            // 반차·시간 단위 휴가가 있는 날은 다른 종류를 더 넣을 수 있다 (연차 2시간 + 특별휴가 1시간)
            if !leavesOnDate.contains(where: { $0.length == .full }), let onAddLeave {
                Button(action: onAddLeave) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .voDecorative()
                        Text(leavesOnDate.isEmpty ? Strings.addLeaveOnThisDate : Strings.addAnotherLeaveOnThisDate)
                            .fontWeight(.semibold)
                    }
                    .font(.body)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(AppTheme.Colors.brand.opacity(0.12))
                    .foregroundStyle(AppTheme.Colors.brand)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardSurface()
    }
}

// MARK: - 나의 연차 일정 리스트
/// 캘린더 탭의 추천 휴가 목록 — 카드는 추천 화면과 같은 것을 쓴다(모양이 갈리면 다른 기능처럼 보인다).
struct CalendarRecommendationSection: View {
    let recommendations: [LeaveRecommendation]
    let country: Country
    let addedIDs: Set<UUID>
    let leaveRecords: [LeaveRecord]
    /// MRT 여행 큐레이션 카드 노출 여부 (한국어 + 한국 거주 + 직장인일 때만)
    var showsTravelSuggestions: Bool = false
    let onAdd: (LeaveRecommendation) -> Void

    @State private var showingPaywall = false
    private let proManager = ProManager.shared

    var body: some View {
        let decision = RecommendationGate.decision(
            used: RecommendationGate.used(records: leaveRecords, recommendations: recommendations),
            hasPro: proManager.isPro)
        VStack(alignment: .leading, spacing: 12) {
            Text(Strings.recommendedSchedule)
                .font(.headline)
                .voHeader()

            // 날짜 미리보기 범례 — 카드마다 되풀이하지 않고 여기 한 번만
            RecommendationDateLegend()

            // 무료 칸이 거의 끝났다 — 추천 화면과 같은 미리 알림
            if case .allowedNearLimit(let remaining) = decision {
                FreeLimitNotice(remaining: remaining + 1)
            }
            // 무료 칸을 다 썼다 — 돈을 내지 않고 계속 쓰는 길(넣은 것을 지우면 칸이 돌아온다)을 먼저 말한다
            if decision.needsPaywall {
                Label(Strings.proUnlockHint, systemImage: "info.circle")
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }

            ForEach(recommendations) { recommendation in
                let requiresPro = !addedIDs.contains(recommendation.id) && decision.needsPaywall
                VStack(spacing: 12) {
                    DetailedRecommendationCard(
                        recommendation: recommendation,
                        country: country,
                        isAdded: addedIDs.contains(recommendation.id),
                        requiresPro: requiresPro,
                        onAdd: {
                            if requiresPro {
                                showingPaywall = true
                            } else {
                                FoldLeavePreview.shared.clear()
                                onAdd(recommendation)
                            }
                        }
                    )
                    // 아이폰 듀오를 펴면 눌러서 고를 수 있다 — 오른쪽 현황에 넣은 뒤 숫자가 미리 그려진다.
                    .foldPreviewSelectable(recommendation, isAdded: addedIDs.contains(recommendation.id))

                    // 추천 일정에 맞춘 마이리얼트립 여행 큐레이션 (한국 직장인 한정) — 추천 화면과 같은 자리
                    if showsTravelSuggestions {
                        MyRealTripPromoCard(
                            recommendation: recommendation,
                            originCountry: country,
                            allLeaveRecords: leaveRecords
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(initialProductID: ProManager.plusProductID, reason: "recommendationLimitCalendar")
        }
    }
}

// MARK: - 연차 리스트 행 (인터랙티브)
struct LeaveListRowInteractive: View {
    let leave: LeaveRecord
    let isUpcoming: Bool
    var onEdit: ((LeaveRecord) -> Void)?
    var onDelete: ((LeaveRecord) -> Void)?

    @State private var offset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            // 삭제 버튼: 스와이프 시 우측에서 노출
            if onDelete != nil {
                Button {
                    if let onDelete { onDelete(leave) }
                    withAnimation { offset = 0 }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "trash.fill")
                        Text(Strings.delete)
                            .font(.body)
                    }
                    .foregroundStyle(.white)
                    .frame(width: 70)
                    .frame(maxHeight: .infinity)
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .opacity(offset < 0 ? 1 : 0)
                .accessibilityLabel(Text(Strings.delete))
                // VoiceOver 는 밀어서 여는 대신 행의 '삭제' 동작을 쓴다
                .accessibilityHidden(true)
            }

            LeaveListRow(leave: leave, isUpcoming: isUpcoming)
                .offset(x: offset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if value.translation.width < 0 {
                                offset = max(value.translation.width, -70.0)
                            }
                        }
                        .onEnded { value in
                            withAnimation(.spring(response: 0.3)) {
                                if value.translation.width < -30 {
                                    offset = -70.0
                                } else {
                                    offset = 0
                                }
                            }
                        }
                )
                .onTapGesture {
                    if offset != 0 {
                        withAnimation { offset = 0 }
                    } else {
                        onEdit?(leave)
                        HapticFeedback.selection()
                    }
                }
                // 밀어서 지우기는 VoiceOver·음성 제어로 할 수 없으므로 행 동작으로도 둔다
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(onEdit != nil ? .isButton : [])
                .accessibilityHint(onEdit != nil ? Text(Strings.editLeaveHint) : Text(""))
                .accessibilityActions {
                    if let onDelete {
                        Button(Strings.delete) { onDelete(leave) }
                    }
                }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 연차 리스트 행
struct LeaveListRow: View {
    let leave: LeaveRecord
    let isUpcoming: Bool

    private let calendar = Calendar.app

    var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Strings.localeIdentifier)
        formatter.dateFormat = Strings.dateFormat(style: "monthDay")

        if calendar.isDate(leave.startDate, inSameDayAs: leave.endDate) {
            return formatter.string(from: leave.startDate)
        } else {
            let endFormatter = DateFormatter()
            endFormatter.locale = Locale(identifier: Strings.localeIdentifier)
            endFormatter.dateFormat = Strings.dateFormat(style: "monthDayOnly")
            return "\(formatter.string(from: leave.startDate)) ~ \(endFormatter.string(from: leave.endDate))"
        }
    }

    var daysCount: Int {
        let days = calendar.dateComponents([.day], from: leave.startDate, to: leave.endDate).day ?? 0
        return days + 1
    }

    var dDayText: String? {
        guard isUpcoming else { return nil }
        let today = calendar.startOfDay(for: Date())
        let startDay = calendar.startOfDay(for: leave.startDate)
        let days = calendar.dateComponents([.day], from: today, to: startDay).day ?? 0

        if days == 0 {
            return Strings.today
        } else if days > 0 {
            return "D-\(days)"
        }
        return nil
    }

    var typeColor: Color {
        leave.type.themeColor
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: leave.type.icon)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(typeColor)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(leave.displayTypeName)
                        .font(.body)
                        .fontWeight(.semibold)

                    if leave.type == .annual && daysCount > 1 {
                        Text(Strings.dayUnit(daysCount))
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                }

                Text(dateText)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)

                if !leave.note.isEmpty {
                    Text(leave.note)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)

            if let dDay = dDayText {
                Text(dDay)
                    .font(.body)
                    .fontWeight(.bold)
                    .foregroundStyle(dDay == Strings.today ? AppTheme.Colors.onBrand : AppTheme.Colors.brand)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(dDay == Strings.today ? AppTheme.Colors.brand : AppTheme.Colors.brand.opacity(0.1))
                    .clipShape(Capsule())
            } else if !isUpcoming {
                Text(Strings.leaveStatusName(leave.status))
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .opacity(isUpcoming ? 1 : 0.7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(leave.displayTypeName), \(dateText)\(dDayText != nil ? ", \(dDayText!)" : "")")
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try! ModelContainer(for: UserProfile.self, LeaveRecord.self, configurations: config)

    let profile = UserProfile(name: "홍길동", yearStartMonth: 1, totalAnnualLeave: 15, usedLeave: 5)
    container.mainContext.insert(profile)

    return CalendarView(profile: profile)
        .modelContainer(container)
}
