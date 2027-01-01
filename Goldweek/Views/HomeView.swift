//
//  HomeView.swift
//  Goldweek
//
//  홈 대시보드 화면
//

import SwiftUI
import SwiftData
import TipKit
import LeeoKit
import GoldweekCore

struct HomeView: View {
    @Bindable var profile: UserProfile
    /// 넓은 화면(iPad·Mac)에서는 탭바가 없어 설정·가족 일정을 여기 상단 버튼으로 연다
    var onOpenSettings: (() -> Void)? = nil
    var onOpenFamily: (() -> Void)? = nil
    var onOpenTotals: (() -> Void)? = nil
    @Query(sort: \LeaveRecord.startDate) private var leaveRecords: [LeaveRecord]
    @Environment(\.modelContext) private var modelContext

    @Query private var customHolidays: [CustomHoliday]
    @AppStorage("hiddenHolidayDates") private var hiddenHolidayDatesRaw: String = ""
    /// 미리 써 보기(설정 ▸ 앞으로 만들 기능 ▸ 새 디자인). 꺼져 있으면 지금 화면 짜임 그대로.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false
    @State private var showingHistory = false
    @State private var showingPastLeaveEntry = false
    @State private var showingFatigueCheckIn = false
    @State private var showingAddLeave = false
    @State private var showingHolidayManagement = false
    /// 다음 휴가 카드를 누르면 여는 휴가 페이스 화면
    @State private var showingPace = ScreenshotMode.scrollTarget == "pace"
    /// 오른쪽 위 '더 보기' 안의 일 — 화면은 현황 카드가 띄운다(나갈 그림을 그 카드의 숫자로 그린다)
    @State private var showingShareSheet = false
    @State private var showingPhotoImport = false
    /// 기록이 없을 때 첫 화면에 보여줄 연휴 추천
    @State private var firstPlan: LeaveRecommendation?
    @State private var didLookForFirstPlan = false
    /// 지난 연차를 넣은 직후에는 이어서 연휴 추천을 보여준다 (기록이 생겨도)
    @AppStorage("offersPlanAfterPastEntry") private var offersPlanAfterPastEntry = false
    @AppStorage("hasSeenPastLeavePrompt") private var hasSeenPastLeavePrompt = false
    /// 닫은 공휴일 안내 — "unsupported:AT" 또는 "region:germany" 형태로 쌓는다
    @AppStorage("dismissedHolidayNotices") private var dismissedHolidayNoticesRaw = ""
    @AppStorage("lastProBannerShownAt") private var lastProBannerShownAt: Double = 0

    // 응원(팁) 부탁 — 프로 트림 이상에게만, 숫자로 도움이 보이는 순간에만(`TipAskMoments`)
    @ObservedObject private var extras = ProExtras.shared
    @State private var tipMoment: LeeoTipMoment?
    /// 물을 거리를 정할 때 닿아 있던 순간들 — 카드가 실제로 섰을 때 모두 물은 것으로 적는다
    @State private var tipReached: [LeeoTipMoment] = []
    @State private var showingTipJar = false

    /// 현황에 무엇을 둘지 — 사용자가 고른 것만 선다. 처음 필요해지는 순간에 한 번 묻는다(`HomeLayout`)
    @AppStorage(HomeLayout.upcomingKey) private var upcomingChoice = HomeLayout.undecided
    @AppStorage(HomeLayout.holidaysKey) private var holidaysChoice = HomeLayout.undecided
    /// 이번 실행에서 띄운 Pro 배너 — 띄우는 순간 쿨다운이 걸려 조건이 사라져도 배너는 그대로 둔다
    @State private var shownProBanner: (icon: String, message: String)?

    // 캘린더 자동 감지 (Pro)
    @AppStorage("autoDetectLeavesEnabled") private var autoDetectEnabled = true
    @AppStorage("autoDetectSeenKeys") private var autoDetectSeenKeysRaw = ""
    @State private var autoDetectedCandidates: [DetectedLeaveCandidate] = []
    @State private var showingCalendarImport = false

    private let holidayService = HolidayService()

    private var hiddenDates: Set<String> {
        Set(hiddenHolidayDatesRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    // MARK: - Pro 배너 트리거

    /// 7일 쿨다운 이후, 의미 있는 상황일 때만 배너 표시
    var proBannerContext: (icon: String, message: String)? {
        guard !ProManager.shared.isPro else { return nil }
        let cooldown: Double = 7 * 24 * 3600
        guard Date().timeIntervalSince1970 - lastProBannerShownAt >= cooldown else { return nil }

        // 0. 캘린더 자동 감지 프로모 — 캘린더 권한이 있고 기록이 있는(활성) 사용자에게 최우선 노출
        if CalendarService.shared.isAuthorized, !leaveRecords.isEmpty {
            return ("📅", Strings.proBannerAutoDetect)
        }

        let cal = Calendar.app
        let now = Date()
        let month = cal.component(.month, from: now)
        let year = cal.component(.year, from: now)
        let remaining = LeaveUsageCalculator.currentSummary(records: Array(leaveRecords), startMonth: profile.yearStart,
                                                            annualGrant: profile.totalAnnualLeave)
            .remaining(annualGrant: profile.totalAnnualLeave, includingBonus: false)
        let hasPlanned = leaveRecords.contains { $0.status == .planned }

        // 1. 14일 이내 공휴일 임박
        let holidays = holidayService.getHolidays(for: year, country: profile.country,
                                                    customHolidays: customHolidays,
                                                    hiddenDates: hiddenDates)
        if let nextHoliday = holidays.first(where: {
            let d = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: $0.date).day ?? 999
            return d >= 1 && d <= 14
        }) {
            let d = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: nextHoliday.date).day ?? 0
            return ("🎌", Strings.proBannerHolidayUpcoming(nextHoliday.name, days: d))
        }

        // 2. 연말 연차 소멸 위험 (11~12월, 잔여 > 2일)
        if month >= 11, remaining > 2 {
            return ("⏳", Strings.proBannerYearEndExpiry(formatLeave(remaining)))
        }

        // 3. 황금연휴 시즌 (4월 20일~5월, 9월 20일~10월) + 예정 없음
        let day = cal.component(.day, from: now)
        // 가을 배너는 추석(중추절)이 공휴일인 나라에서만
        let hasMidAutumn = [.korea, .china, .taiwan, .hongKong].contains(profile.country)
        let isGoldenSeason = (month == 4 && day >= 20) || month == 5
            || (hasMidAutumn && ((month == 9 && day >= 20) || month == 10))
        if isGoldenSeason, !hasPlanned, remaining >= 1 {
            let seasonName = month <= 5 ? Strings.goldenSeasonName : Strings.chuseokSeasonName
            return ("🌸", Strings.proBannerSeasonOpportunity(seasonName))
        }

        // 4. 잔여 연차 부족 (3일 미만, 상반기)
        if remaining < 3, month <= 6 {
            return ("⚠️", Strings.proBannerLowRemaining(formatLeave(remaining)))
        }

        // 5. 연차 많은데 예정 없음 (7일 초과, 3월 이후)
        if remaining > 7, !hasPlanned, month >= 3 {
            return ("📅", Strings.proBannerEmptyPlan(formatLeave(remaining)))
        }

        return nil
    }

    var upcomingLeaves: [LeaveRecord] { Self.upcomingLeaves(in: leaveRecords) }

    /// 오늘부터 잡아 둔 휴가. 해로 자르지 않는다 — 12월에 잡아 둔 1월 휴가도 다가오는 휴가다.
    static func upcomingLeaves(in records: [LeaveRecord], from now: Date = Date()) -> [LeaveRecord] {
        let today = Calendar.app.startOfDay(for: now)
        return records
            .filter { $0.startDate >= today && $0.status == .planned }
            .sorted { $0.startDate < $1.startDate }
    }

    /// 카드에 띄울 공휴일 개수 — 남은 공휴일을 다 늘어놓으면 내 휴가가 그 사이에 묻힌다.
    /// 주인공은 내가 등록한 휴가이고, 공휴일은 "곧 뭐가 있나" 정도의 곁눈질이면 충분하다.
    private static let upcomingHolidayLimit = 3

    /// 앞으로의 공휴일 중 가까운 몇 개 (연말엔 내년 것까지) — **붙어 있는 날은 한 줄로 묶는다**(추석 3일이 세 줄로 늘어나지 않게).
    /// 숨긴 공휴일(설정 > 공휴일 관리)은 캘린더와 마찬가지로 여기서도 빠진다.
    private var upcomingHolidayBlocks: [UpcomingItem] {
        let calendar = Calendar.app
        let holidays = holidayService.upcomingHolidays(country: profile.country, customHolidays: customHolidays,
                                                       hiddenDates: hiddenDates)

        var blocks: [UpcomingItem] = []
        var run: [Holiday] = []

        func flush() {
            guard let first = run.first, let last = run.last else { return }
            // 이름은 연휴의 주인공(대체공휴일·"연휴"가 아닌 것)을 우선 — "추석 연휴"보다 "추석"
            let title = run.first(where: { !$0.isSubstitute })?.name ?? first.name
            blocks.append(UpcomingItem(kind: .holiday, title: title,
                                       startDate: first.date, endDate: last.date))
            run = []
        }

        for holiday in holidays {
            if let previous = run.last,
               let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: previous.date)),
               calendar.isDate(holiday.date, inSameDayAs: nextDay) {
                run.append(holiday)
            } else {
                flush()
                // 필요한 개수를 채웠으면 나머지는 볼 것도 없다(연휴 묶음이 끊긴 지점에서만 센다)
                if blocks.count >= Self.upcomingHolidayLimit { return blocks }
                run = [holiday]
            }
        }
        flush()
        return Array(blocks.prefix(Self.upcomingHolidayLimit))
    }

    /// 카드에 그릴 최종 목록 — 내 휴가와 공휴일을 날짜순으로 섞는다.
    var upcomingItems: [UpcomingItem] {
        let leaves = upcomingChoice == HomeLayout.shown ? upcomingLeaves.map(UpcomingItem.init(leave:)) : []
        let holidays = holidaysChoice == HomeLayout.shown ? upcomingHolidayBlocks : []
        return (leaves + holidays).sorted { $0.startDate < $1.startDate }
    }

    /// 2주 안에 공휴일이 있다 — 공휴일도 함께 볼지 물을 때
    private var holidaySoon: Bool {
        guard let first = upcomingHolidayBlocks.first else { return false }
        let today = Calendar.app.startOfDay(for: Date())
        return (Calendar.app.dateComponents([.day], from: today, to: first.startDate).day ?? .max) <= 14
    }

    // MARK: - 한 번에 하나만 띄우는 안내

    private enum HomePrompt {
        case holidayNotice(HolidayRegionNoticeCard.Notice)
        case pastLeave
        case firstPlan(LeaveRecommendation)
        case emptyHome
        case autoDetect
        case offerUpcoming
        case offerHolidays
        case pro(icon: String, message: String)
        case tip(LeeoTipMoment)
        case featureTip
    }

    /// 안내 · 제안은 한 번에 하나만 선다. 순서가 우선순위다 — 하나를 닫으면 다음 것이 선다.
    private var prompt: HomePrompt? {
        if let notice = holidayNotice { return .holidayNotice(notice) }
        if shouldShowPastLeavePrompt { return .pastLeave }
        if offersFirstPlan, didLookForFirstPlan {
            if let firstPlan { return .firstPlan(firstPlan) }
            if leaveRecords.isEmpty { return .emptyHome }
        }
        if AppSurface.shared.shows(.everything), !autoDetectedCandidates.isEmpty { return .autoDetect }
        if upcomingChoice == HomeLayout.undecided, !upcomingLeaves.isEmpty { return .offerUpcoming }
        if holidaysChoice == HomeLayout.undecided, holidaySoon { return .offerHolidays }
        // 파는 말 · 기능 팁은 앱이 다 열린 뒤에만 (AppSurface)
        guard AppSurface.shared.shows(.everything) else { return nil }
        if let banner = shownProBanner ?? proBannerContext { return .pro(icon: banner.icon, message: banner.message) }
        if let moment = tipMoment, extras.tipJar != nil { return .tip(moment) }
        if !leaveRecords.isEmpty { return .featureTip }
        return nil
    }

    @ViewBuilder
    private var promptView: some View {
        switch prompt {
        case .holidayNotice(let notice):
            HolidayRegionNoticeCard(
                profile: profile,
                notice: notice,
                onDismiss: { dismissHolidayNotice(notice) },
                onOpenHolidays: { showingHolidayManagement = true }
            )
        case .pastLeave:
            PastLeavePromptBanner(
                onQuickEntry: { showingPastLeaveEntry = true },
                onNoneYet: { withAnimation(.spring) { hasSeenPastLeavePrompt = true } }
            )
        case .firstPlan(let plan):
            FirstPlanCard(
                plan: plan,
                country: profile.country,
                onAdd: { addFirstPlan(plan) },
                onPickOther: { showingAddLeave = true },
                onDismiss: leaveRecords.isEmpty ? nil : { withAnimation(.spring) { offersPlanAfterPastEntry = false } }
            )
        case .emptyHome:
            EmptyHomeCard(onAddLeave: { showingAddLeave = true })
        case .autoDetect:
            AutoDetectBanner(
                count: autoDetectedCandidates.count,
                onReview: { showingCalendarImport = true },
                onDismiss: { dismissAutoDetectBanner() }
            )
        case .offerUpcoming:
            HomeOfferCard(icon: "calendar.badge.clock", title: Strings.homeOfferUpcoming) { show in
                withAnimation { upcomingChoice = show ? HomeLayout.shown : HomeLayout.hidden }
            }
        case .offerHolidays:
            HomeOfferCard(icon: "flag.fill", title: Strings.homeOfferHolidays) { show in
                withAnimation { holidaysChoice = show ? HomeLayout.shown : HomeLayout.hidden }
            }
        case .pro(let icon, let message):
            ProBannerView(
                triggerIcon: icon,
                triggerMessage: message,
                onShow: {
                    shownProBanner = (icon, message)
                    lastProBannerShownAt = Date().timeIntervalSince1970
                }
            )
        case .tip(let moment):
            // 응원 부탁 — 프로 이상에게만(`evaluateTipAsk`). 무료 사용자의 Pro 배너가 앞서므로 둘이 겹치지 않는다.
            if let tipJar = extras.tipJar {
                LeeoTipAskCard(tipJar: tipJar, moment: moment,
                               onSupport: {
                                   showingTipJar = true
                                   tipMoment = nil
                               },
                               onLater: { tipMoment = nil })
                    .onAppear { tipJar.markAsked(covering: tipReached) }
            }
        case .featureTip:
            // 기능 팁도 하나씩 — 가족 공유를 알리고, 닫으면 내역 팁
            if AppTips.familyShare.shouldDisplay {
                TipView(AppTips.familyShare)
            } else {
                TipView(AppTips.leaveHistory)
            }
        case nil:
            EmptyView()
        }
    }

    var usedLeavesCount: Int {
        leaveRecords.filter { $0.status == .used || $0.status == .planned }.count
    }

    var shouldShowPastLeavePrompt: Bool {
        !hasSeenPastLeavePrompt && PastLeavePromptBanner.isDue(profile: profile, hasRecords: !leaveRecords.isEmpty)
    }

    /// 아직 잡아 둔 휴가가 없는 첫 단계 — 기록이 없거나, 지난 연차만 막 넣은 참
    private var offersFirstPlan: Bool {
        leaveRecords.isEmpty || (offersPlanAfterPastEntry && !leaveRecords.contains { $0.status == .planned })
    }

    /// 추천에 쓸 연차 — 현황 카드의 남음과 같은 계산
    private var firstPlanLeave: Double {
        LeaveUsageCalculator.currentSummary(records: leaveRecords, startMonth: profile.yearStart,
                                            annualGrant: profile.totalAnnualLeave)
            .remaining(annualGrant: profile.totalAnnualLeave, includingBonus: false)
    }

    private func findFirstPlan() {
        firstPlan = offersFirstPlan
            ? RecommendationEngine().nextHolidayPlan(for: profile, remainingLeave: firstPlanLeave)
            : nil
        didLookForFirstPlan = true
    }

    private func addFirstPlan(_ plan: LeaveRecommendation) {
        let records = plan.plannedRecords(country: profile.country)
        guard !records.isEmpty else { return }
        records.forEach { modelContext.insert($0) }
        do {
            try modelContext.save()
            UsageReportingService.record(event: "recommendation_added")
            A11yAnnounce.post(Strings.a11yRecommendationAdded(plan.title))
            AppTips.recommendation.invalidate(reason: .actionPerformed)
            HapticFeedback.success()
        } catch {
            records.forEach { modelContext.delete($0) }
            HapticFeedback.error()
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 주인공 — 남은 연차 숫자 하나
                    LeaveStatusCard(profile: profile,
                                    showingShareSheet: $showingShareSheet,
                                    showingPhotoImport: $showingPhotoImport)

                    if let feature = AppSurface.shared.pending {
                        SurfaceUnlockCard(feature: feature)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // 다음 휴가 — 누르면 휴가 페이스 화면. 쉬지 못했거나 연차가 남을 것 같으면 그 아래 경고가 선다.
                    if showsPace {
                        BurnoutPaceCard(profile: profile, allLeaveRecords: leaveRecords,
                                        mode: newDesign ? .home : .legacy,
                                        onOpen: { showingPace = true })
                    }

                    // 안내 · 제안 · 팁은 한 번에 하나만 — 처음 온 사람에게는 남은 연차 → 첫 연휴 순서
                    promptView

                    // 다가오는 휴가 · 공휴일 — 보겠다고 고른 것만
                    if !upcomingItems.isEmpty {
                        UpcomingLeavesSection(items: upcomingItems)
                    }

                    // 45일 안의 가족 기념일 — 평일이면 그날 바로 휴가를 낼 수 있게
                    if AppSurface.shared.shows(.everything) {
                        UpcomingAnniversariesCard(profile: profile)

                    }

                    // 휴가 사용 내역 버튼 (맨 아래) — 내역이 생기기 전에는 열어 볼 것이 없다
                    if !leaveRecords.isEmpty {
                        LeaveHistoryButton(
                            usedCount: usedLeavesCount,
                            action: { showingHistory = true }
                        )
                    }

                }
                .padding()
            }
            // 카드(`cardSurface`)가 바탕에서 떠 보이도록 한 단계 옅은 바탕
            .background(AppTheme.Colors.paper)
            // 피사계 심도: 시트가 뜬 동안 현황이 뒤로 물러난다
            .leeoDepth(showingAddLeave || showingPastLeaveEntry || showingFatigueCheckIn
                       || showingCalendarImport || showingShareSheet || showingPhotoImport)
            // 주요 단추는 이것 하나 — 엄지가 닿는 아래쪽에, 탭 막대 바로 위
            .safeAreaInset(edge: .bottom) { if newDesign { addLeaveButton } }
            .task(id: "\(offersFirstPlan)-\(firstPlanLeave)-\(profile.country.rawValue)") {
                findFirstPlan()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // 자주 안 쓰는 일은 '더 보기' 안에. 처음에는 닫혀 있다가 필요해지면 하나씩 열린다(AppSurface).
                if newDesign, AppSurface.shared.shows(.sharePlan) || AppSurface.shared.shows(.photoImport) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            if AppSurface.shared.shows(.sharePlan) {
                                Button {
                                    showingShareSheet = true
                                } label: {
                                    Label(Strings.sharePlan, systemImage: "square.and.arrow.up")
                                }
                            }
                            if AppSurface.shared.shows(.photoImport) {
                                Button {
                                    AppTips.photoImport.invalidate(reason: .actionPerformed)
                                    showingPhotoImport = true
                                } label: {
                                    Label(Strings.importFromPhoto, systemImage: "doc.text.viewfinder")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                        .popoverTip(AppTips.photoImport)
                        .accessibilityLabel(Text(Strings.homeMoreActions))
                    }
                }
                if let onOpenTotals {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: onOpenTotals) {
                            Image(systemName: LeaveKindTotalsTab.symbol)
                        }
                        .accessibilityLabel(Text(Strings.statsByKindTitle))
                    }
                }
                if let onOpenFamily {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: onOpenFamily) {
                            Image(systemName: "person.2.fill")
                        }
                        .accessibilityLabel(Text(Strings.tabFamily))
                    }
                }
                if let onOpenSettings {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: onOpenSettings) {
                            Image(systemName: "gearshape.fill")
                        }
                        .accessibilityLabel(Text(Strings.tabSettings))
                        .keyboardShortcut(",", modifiers: .command)
                    }
                }
            }
            .navigationDestination(isPresented: $showingHolidayManagement) {
                HolidayManagementView(country: profile.country)
            }
            // 모달이 아니라 상세 페이지로 — 뒤로 가기로 돌아온다
            .navigationDestination(isPresented: $showingHistory) {
                LeaveHistoryView(yearStart: profile.yearStart)
            }
            .navigationDestination(isPresented: $showingPace) {
                ScrollView {
                    BurnoutPaceCard(profile: profile, allLeaveRecords: leaveRecords, mode: .full)
                        .padding()
                }
                .background(AppTheme.Colors.paper)
                .navigationTitle(Strings.paceCardTitle)
                .navigationBarTitleDisplayMode(.inline)
            }
            .sheet(isPresented: $showingPastLeaveEntry) {
                PastLeaveQuickEntrySheet(profile: profile)
                    .onDisappear {
                        // 취소했으면 질문을 그대로 둔다 — 넣었을 때만 다음 단계로
                        guard !leaveRecords.isEmpty else { return }
                        hasSeenPastLeavePrompt = true
                        offersPlanAfterPastEntry = true
                    }
            }
            .sheet(isPresented: $showingFatigueCheckIn) {
                FatigueCheckInView()
            }
            .sheet(isPresented: $showingAddLeave) {
                QuickAddLeaveSheet(profile: profile,
                                   initialDate: Calendar.app.date(byAdding: .day, value: 1, to: Calendar.app.startOfDay(for: Date())) ?? Date())
            }
            .sheet(isPresented: $showingCalendarImport, onDismiss: { dismissAutoDetectBanner() }) {
                CalendarImportSheet(existingRecords: Array(leaveRecords))
            }
            .sheet(isPresented: $showingTipJar) {
                if let tipJar = extras.tipJar {
                    NavigationStack {
                        LeeoTipJarView<GoldweekSpec>(tipJar: tipJar)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button(Strings.close) { showingTipJar = false }
                                }
                            }
                    }
                }
            }
            // 팁 상품은 앱이 뜬 뒤에 온다. 오면 다시 본다.
            .onReceive(extras.tipAvailability) { _ in evaluateTipAsk() }
            .onAppear {
                HomeLayout.migrateIfNeeded(hasRecords: !leaveRecords.isEmpty)
                // 가끔(쿨다운 후) 단일문항 피로 체크인 — 모델을 주관 상태로 보정
                if AppSurface.shared.shows(.restPace), profile.userType == .employee, !leaveRecords.isEmpty, !ScreenshotMode.isActive,
                   FatigueCheckIn.isDue(hasHistory: true) {
                    showingFatigueCheckIn = true
                }
            }
            .task {
                guard AppSurface.shared.shows(.everything) else { return }
                await autoScanCalendar()
            }
        }
    }

    /// 휴가 페이스를 볼 사람 — 연차를 받는 직장인이고 기록이 있을 때
    private var showsPace: Bool {
        AppSurface.shared.shows(.restPace) && profile.userType == .employee
            && profile.totalAnnualLeave > 0 && !leaveRecords.isEmpty
    }

    /// 화면의 주요 단추 하나. 글자가 커지면 단추가 따라 커진다(높이는 최소 52).
    private var addLeaveButton: some View {
        Button {
            showingAddLeave = true
        } label: {
            Label(Strings.registerLeave, systemImage: "plus")
                .font(.headline)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(AppTheme.Colors.onPrimaryButton)
                .background(AppTheme.Colors.primaryButton, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .padding(.top, 16)
        .padding(.bottom, 8)
        // 단추 뒤로 지나가는 글이 단추 글자와 섞여 보이지 않게, 바탕색으로 서서히 덮는다
        .background {
            LinearGradient(colors: [AppTheme.Colors.paper.opacity(0), AppTheme.Colors.paper],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
        .accessibilityInputLabels([Text(Strings.registerLeave), Text(Strings.addLeave)])
    }

    // MARK: - 응원(팁) 부탁

    /// 물을 때인지 본다. 이미 카드가 서 있으면 그대로 둔다.
    /// ⚠️ 여기서 물은 것으로 적지 않는다 — 카드가 실제로 섰을 때(`onAppear`) 적는다.
    private func evaluateTipAsk() {
        guard tipMoment == nil, ProManager.shared.hasProTier, !ScreenshotMode.isActive,
              let tipJar = extras.tipJar else { return }
        let year = Calendar.app.component(.year, from: Date())
        let reached = TipAskMoments.reached(
            planCount: ProBenefits.recommendedPlanCount(leaveRecords.map(ProBenefits.Entry.init), year: year),
            leaveCount: leaveRecords.filter { $0.status != .cancelled }.count,
            year: year
        )
        guard let next = tipJar.momentToAsk(from: reached) else { return }
        tipReached = reached
        tipMoment = next
    }

    // MARK: - 캘린더 자동 감지 (Pro)

    /// Pro 사용자 대상 자동 스캔 — 권한을 새로 요청하지는 않고, 이미 허용된 경우에만 조용히 탐색
    private func autoScanCalendar() async {
        guard ProManager.shared.hasProTier, autoDetectEnabled else { return }
        guard CalendarService.shared.isAuthorized else { return }

        do {
            let found = try await CalendarService.shared.scanForLeaveCandidates(
                existingRecords: Array(leaveRecords)
            )
            let seen = Set(autoDetectSeenKeysRaw.split(separator: ",").map(String.init))
            let fresh = found.filter { !seen.contains($0.dedupKey) }
            if !fresh.isEmpty {
                autoDetectedCandidates = fresh
            }
        } catch {
            // 자동 스캔 실패는 사용자를 방해하지 않는다 — 수동 가져오기 경로가 별도로 존재
            logDebug("캘린더 자동 스캔 실패: \(error.localizedDescription)", category: .app)
        }
    }

    /// 배너를 닫거나 가져오기를 마치면 현재 후보들을 "본 것"으로 기록해 재노출을 막는다
    /// 보여 줄 공휴일 안내. 지원하지 않는 나라 안내가 먼저다.
    private var holidayNotice: HolidayRegionNoticeCard.Notice? {
        guard !ScreenshotMode.isActive else { return nil }
        let dismissed = Set(dismissedHolidayNoticesRaw.split(separator: ",").map(String.init))
        if profile.country == .custom {
            // 직접 입력을 골랐으면 미지원 안내는 끝났다 — 공휴일이 하나도 없을 때만 넣으라고 알린다
            if customHolidays.isEmpty, !dismissed.contains("custom-empty") { return .addCustomHolidays }
            return nil
        }
        if let region = Country.unsupportedDeviceRegion, !dismissed.contains("unsupported:\(region)") {
            return .unsupported(regionCode: region)
        }
        if !profile.country.holidayRegions.isEmpty, profile.holidayRegion == nil,
           !dismissed.contains("region:\(profile.countryRaw)") {
            return .chooseRegion
        }
        return nil
    }

    private func dismissHolidayNotice(_ notice: HolidayRegionNoticeCard.Notice) {
        let key: String
        switch notice {
        case .unsupported(let region): key = "unsupported:\(region)"
        case .chooseRegion: key = "region:\(profile.countryRaw)"
        case .addCustomHolidays: key = "custom-empty"
        }
        var keys = dismissedHolidayNoticesRaw.split(separator: ",").map(String.init)
        keys.append(key)
        withAnimation { dismissedHolidayNoticesRaw = keys.joined(separator: ",") }
    }

    private func dismissAutoDetectBanner() {
        guard !autoDetectedCandidates.isEmpty else { return }
        var seen = Set(autoDetectSeenKeysRaw.split(separator: ",").map(String.init))
        autoDetectedCandidates.forEach { seen.insert($0.dedupKey) }
        // 무한히 자라지 않도록 상한 유지 (오래된 키가 밀려나도 스캔 범위 밖이라 무해)
        autoDetectSeenKeysRaw = Array(seen).suffix(300).joined(separator: ",")
        autoDetectedCandidates = []
    }

}

// MARK: - 현황 구성

/// 현황에 무엇을 둘지. 사용자가 고른 것만 서고, 처음 필요해지는 순간에 한 번 묻는다.
/// 값: 0 아직 안 물음 · 1 보기 · 2 안 보기. 설정 > 현황에 보일 것에서 바꾼다.
enum HomeLayout {
    static let undecided = 0
    static let shown = 1
    static let hidden = 2

    static let upcomingKey = "homeUpcomingChoice"
    static let holidaysKey = "homeHolidaysChoice"
    /// 휴가 페이스를 경고가 없어도 늘 보일지 — 지금 화면(새 디자인을 켜지 않았을 때)에서만 쓴다
    static let paceAlwaysKey = "homePaceAlways"
    private static let migratedKey = "homeLayoutMigrated"

    /// 이 구성이 생기기 전부터 쓰던 사람은 보던 것을 그대로 본다. 새로 깐 사람은 하나씩 묻는다.
    static func migrateIfNeeded(hasRecords: Bool) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: migratedKey) else { return }
        defaults.set(true, forKey: migratedKey)
        guard hasRecords || ScreenshotMode.isActive else { return }
        defaults.set(shown, forKey: upcomingKey)
        let showedHolidays = defaults.object(forKey: "showHolidaysInUpcoming") as? Bool ?? true
        defaults.set(showedHolidays ? shown : hidden, forKey: holidaysKey)
    }
}

/// "이걸 현황에 둘까요?" 한 줄 — 볼게요 / 괜찮아요
struct HomeOfferCard: View {
    let icon: String
    let title: String
    let onChoose: (Bool) -> Void

    @ViewBuilder
    private var offerButtons: some View {
        Button(Strings.homeOfferYes) { onChoose(true) }
            .buttonStyle(.borderedProminent)
            .onBrandLabel()
        Button(Strings.homeOfferNo) { onChoose(false) }
            .buttonStyle(.bordered)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(.blue)
                    .voDecorative()
            }
            .font(.body.weight(.semibold))

            // 두 단추가 한 줄에 안 들어가면(큰 글자) 위아래로 — 단추 글이 한 자씩 꺾이지 않게
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { offerButtons.fixedSize() }
                VStack(alignment: .leading, spacing: 10) { offerButtons }
            }
            .font(.body)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

// MARK: - 캘린더 자동 감지 배너
/// 방금 열린 기능 하나 — 언제 왜 필요한지 말하고, 확인하면 물러난다
struct SurfaceUnlockCard: View {
    let feature: SurfaceFeature

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(Strings.surfaceUnlockHeader, systemImage: "sparkles")
                .font(.body.weight(.semibold))
                .foregroundStyle(AppTheme.Colors.brand)
            Text(Strings.surfaceFeatureTitle(feature))
                .font(.headline)
            Text(Strings.surfaceFeatureDetail(feature))
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button(Strings.confirm) {
                withAnimation(.spring) { AppSurface.shared.confirmPending() }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.Colors.brand)
            .onBrandLabel()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardSurface(accent: AppTheme.Colors.brand)
    }
}

struct AutoDetectBanner: View {
    let count: Int
    let onReview: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.plus")
                        .foregroundStyle(AppTheme.Colors.leaf)
                        .voDecorative()
                    Text(Strings.autoDetectBannerTitle)
                        .font(.body)
                        .fontWeight(.semibold)
                        .voHeader()
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(Strings.close))
            }

            Text(Strings.autoDetectBannerMessage(count))
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onReview) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .voDecorative()
                    Text(Strings.autoDetectReview)
                        .fontWeight(.semibold)
                }
                .font(.body)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(AppTheme.Colors.leaf)
                .foregroundStyle(AppTheme.Colors.onLeaf)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
        }
        .padding()
        .cardSurface(accent: AppTheme.Colors.leaf)
    }
}

// MARK: - 공휴일 안내 카드

/// 기기 지역을 지원하지 않거나(다른 나라 공휴일을 보여 주는 중), 지역마다 공휴일이 다른 나라에서
/// 지역을 아직 안 골랐을 때. 카드 안에서 바로 고를 수 있게 메뉴를 둔다.
/// 지원하지 않는 나라 — 피드백(기능 제안)으로 그 나라 지원을 요청한다. 지역 코드는 자동으로 붙는다.
struct CountrySupportRequestButton<Label: View>: View {
    let regionCode: String
    @ViewBuilder let label: () -> Label
    @State private var showingFeedback = false

    /// 지역 코드 → 앱 언어의 나라 이름 (예: "KE" → "케냐")
    static func regionName(_ code: String) -> String {
        Locale(identifier: AppLanguage.current.bundleLanguageCode).localizedString(forRegionCode: code) ?? code
    }

    var body: some View {
        Button {
            UsageReportingService.record(event: "country_request_open:\(regionCode)")
            showingFeedback = true
        } label: {
            label()
        }
        .sheet(isPresented: $showingFeedback) {
            NavigationStack {
                LeeoFeedbackView<GoldweekSpec>(
                    initialType: .feature,
                    extraInfo: ["Country request: \(regionCode) (\(Locale(identifier: "en").localizedString(forRegionCode: regionCode) ?? regionCode))"]
                )
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Strings.close) { showingFeedback = false }
                    }
                }
            }
        }
    }
}

struct HolidayRegionNoticeCard: View {
    enum Notice: Equatable {
        case unsupported(regionCode: String)
        case chooseRegion
        /// 나라를 직접 입력으로 골랐는데 공휴일이 하나도 없다
        case addCustomHolidays
    }

    @Bindable var profile: UserProfile
    let notice: Notice
    let onDismiss: () -> Void
    /// 공휴일 관리 화면 열기
    let onOpenHolidays: () -> Void
    @Environment(\.modelContext) private var modelContext

    /// 공휴일 계산의 근거라 바로 디스크에 쓴다 (자동 저장은 시점을 보장하지 않는다)
    private func save() {
        do { try modelContext.save() } catch {
            logError("공휴일 지역 저장 실패: \(error.localizedDescription)", category: .data)
        }
    }

    private var message: String {
        switch notice {
        case .unsupported(let code):
            // 지원하지 않는 나라 — 피드백으로 지원을 요청하게 한다 (요청이 모이면 그 나라부터 넣는다)
            return Strings.unsupportedCountryRequest(region: CountrySupportRequestButton<EmptyView>.regionName(code))
        case .chooseRegion:
            return Strings.chooseRegionMessage(profile.country.displayName)
        case .addCustomHolidays:
            return Strings.customHolidayNoticeMessage
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: notice == .chooseRegion ? "map" : notice == .addCustomHolidays ? "calendar.badge.plus" : "globe")
                        .foregroundStyle(AppTheme.Colors.ember)
                        .voDecorative()
                    Text(message)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(Strings.close))
            }

            switch notice {
            case .unsupported(let code):
                CountrySupportRequestButton(regionCode: code) {
                    actionLabel(icon: "paperplane", text: Strings.requestCountrySupport, filled: true)
                }
                // 지원될 때까지는 가까운 나라를 고르거나 공휴일을 직접 넣어 쓴다
                Menu {
                    CountryMenuItems(includeCustom: false) { country in
                        profile.country = country
                        save()
                        onDismiss()
                    }
                } label: {
                    actionLabel(icon: "arrow.left.arrow.right", text: Strings.changeCountry, filled: false)
                }
                Button {
                    // 나라가 바뀌면 이 카드는 '공휴일 추가' 안내로 바뀐다
                    profile.country = .custom
                    save()
                    onOpenHolidays()
                } label: {
                    actionLabel(icon: "square.and.pencil", text: Strings.customHolidayModeButton, filled: false)
                }
            case .chooseRegion:
                Menu {
                    ForEach(profile.country.holidayRegions) { region in
                        Button(region.displayName) {
                            profile.holidayRegion = region
                            save()
                        }
                    }
                } label: {
                    actionLabel(icon: "mappin.and.ellipse", text: Strings.chooseRegion, filled: true)
                }
            case .addCustomHolidays:
                Button(action: onOpenHolidays) {
                    actionLabel(icon: "plus.circle", text: Strings.customHolidayNoticeButton, filled: true)
                }
            }
        }
        .padding()
        .cardSurface(accent: AppTheme.Colors.brand)
    }

    private func actionLabel(icon: String, text: String, filled: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .voDecorative()
            Text(text)
                .fontWeight(.semibold)
        }
        .font(.body)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(filled ? AppTheme.Colors.brand : AppTheme.Colors.brand.opacity(0.15))
        .foregroundStyle(filled ? AppTheme.Colors.onBrand : AppTheme.Colors.brand)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - 신규 사용자 빈 상태 카드
/// 처음 온 사람에게 건네는 할 일 하나 — 가장 가까운 연휴를 한 번에 일정으로 넣는다.
struct FirstPlanCard: View {
    let plan: LeaveRecommendation
    let country: Country
    let onAdd: () -> Void
    let onPickOther: () -> Void
    /// 지난 연차만 넣은 사람은 추천을 치워 둘 수 있다
    let onDismiss: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Strings.emptyHomeTitle)
                    .font(.headline)
                    .voHeader()
                Spacer()
                if let onDismiss {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                    .accessibilityLabel(Text(Strings.cancel))
                }
            }

            Text(plan.title)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)

            RecommendationDatePreview(startDate: plan.startDate, endDate: plan.endDate, country: country)

            HStack(spacing: 8) {
                Label(Strings.leaveRequired(Int(plan.requiredLeaveDays)), systemImage: "briefcase.fill")
                    .foregroundStyle(.blue)
                Text(Strings.flowArrow)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .voDecorative()
                Label(Strings.daysOff(plan.totalDaysOff), systemImage: "sun.max.fill")
                    .foregroundStyle(AppTheme.Colors.leaf)
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)

            Button(action: onAdd) {
                Label(Strings.addToScheduleAction, systemImage: "plus.circle.fill")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppTheme.Colors.brand)
                    .foregroundStyle(AppTheme.Colors.onBrand)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)

            Button(Strings.emptyHomeCTA, action: onPickOther)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .cardSurface()
    }
}

struct EmptyHomeCard: View {
    let onAddLeave: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.Colors.crown)
                .voDecorative()

            Text(Strings.emptyHomeTitle)
                .font(.headline)
                .voHeader()

            Button(action: onAddLeave) {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .voDecorative()
                    Text(Strings.emptyHomeCTA)
                        .fontWeight(.semibold)
                }
                .font(.body)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(AppTheme.Colors.brand)
                .foregroundStyle(AppTheme.Colors.onBrand)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .cardSurface()
    }
}

// MARK: - 단일문항 피로 체크인 (SIB 0~10)
struct FatigueCheckInView: View {
    @Environment(\.dismiss) private var dismiss
    /// 큰 숫자·그림 — 글자 크기 설정을 따라 커진다
    @ScaledMetric(relativeTo: .largeTitle) var heroSize: CGFloat = 40
    /// 얼굴 다섯 — 저장 값은 예전 0~10 눈금 그대로(가운데 5, 7 이상이면 '많이 지침'으로 읽힌다)
    private static let faces: [(emoji: String, value: Int)] = [("😀", 0), ("🙂", 3), ("😐", 5), ("😣", 8), ("😫", 10)]
    /// 미리 써 보기(설정 ▸ 앞으로 만들 기능 ▸ 새 디자인). 꺼져 있으면 지금 화면 짜임 그대로.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false
    @State var value = 5
    /// 콘텐츠 실제 높이 — 시트를 콘텐츠에 딱 맞춰 여백을 균형 있게 (버튼이 아래로 뜨지 않게)
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: heroSize))
                    .foregroundStyle(AppTheme.Colors.brand)
                    .voDecorative()

                VStack(spacing: 8) {
                    Text(Strings.fatigueCheckInTitle)
                        .font(.title3.weight(.bold))
                        .multilineTextAlignment(.center)

                    Text(Strings.fatigueCheckInSubtitle)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .multilineTextAlignment(.center)
                }

                if newDesign {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(Array(Self.faces.enumerated()), id: \.offset) { index, face in
                            let selected = value == face.value
                            Button {
                                value = face.value
                                HapticFeedback.selection()
                            } label: {
                                Text(verbatim: face.emoji)
                                    .font(.system(size: heroSize * 0.8))
                                    .frame(maxWidth: .infinity, minHeight: 56)
                                    .background(selected ? AppTheme.Colors.ink.opacity(0.12) : AppTheme.Colors.paper,
                                                in: RoundedRectangle(cornerRadius: AppRadius.inner, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: AppRadius.inner, style: .continuous)
                                            .strokeBorder(selected ? AppTheme.Colors.ink : .clear, lineWidth: 2)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: index == 0 ? Strings.fatigueLow
                                                     : index == Self.faces.count - 1 ? Strings.fatigueHigh
                                                     : "\(index + 1) / \(Self.faces.count)"))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    HStack(alignment: .top) {
                        Text(Strings.fatigueLow)
                        Spacer(minLength: 12)
                        Text(Strings.fatigueHigh).multilineTextAlignment(.trailing)
                    }
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .voDecorative()
                }
                .padding(.top, 4)
                } else {
                    legacyScale
                }

                VStack(spacing: 4) {
                    Button {
                        FatigueCheckIn.record(value)
                        dismiss()
                    } label: {
                        Text(Strings.fatigueSubmit)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(AppTheme.Colors.brand)
                            .foregroundStyle(AppTheme.Colors.onBrand)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    Button {
                        FatigueCheckIn.skip()
                        dismiss()
                    } label: {
                        Text(Strings.fatigueSkip)
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                            .padding(.vertical, 10)
                    }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)   // 드래그 인디케이터와 간격
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(contentHeight > 0 ? [.height(contentHeight)] : [.medium])
        .presentationDragIndicator(.visible)
    }
}

// 지금 화면 (새 디자인을 켜지 않았을 때) — 새 디자인을 모두에게 내는 배포에서 지운다
extension FatigueCheckInView {
    /// 0~10 눈금
    var legacyScale: some View {
        let scale = Binding<Double>(get: { Double(value) }, set: { value = Int($0) })
        return VStack(spacing: 8) {
            Text("\(value)")
                .font(.system(size: heroSize, weight: .bold, design: .rounded))
                .contentTransition(.numericText(value: Double(value)))
                .foregroundStyle(AppTheme.Colors.brand)
                .monospacedDigit()
            Slider(value: scale, in: 0...10, step: 1)
                .tint(AppTheme.Colors.brand)
                .accessibilityLabel(Strings.fatigueCheckInTitle)
                .accessibilityValue("\(value)")
            HStack {
                Text(Strings.fatigueLow).font(.body).foregroundStyle(AppTheme.Colors.inkSoft)
                Spacer()
                Text(Strings.fatigueHigh).font(.body).foregroundStyle(AppTheme.Colors.inkSoft)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }
}

// MARK: - 연차 현황 카드
struct LeaveStatusCard: View {
    @Bindable var profile: UserProfile
    /// 주인공 숫자 크기 — 글자 크기 설정을 따라 커진다
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 52
    /// 화면은 여기서 띄우고, 여는 단추는 현황 오른쪽 위 '더 보기'에 있다(HomeView)
    @Binding var showingShareSheet: Bool
    @Binding var showingPhotoImport: Bool
    /// 미리 써 보기(설정 ▸ 앞으로 만들 기능 ▸ 새 디자인). 꺼져 있으면 지금 화면 짜임 그대로.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false
    // 지금 화면 (새 디자인을 켜지 않았을 때) — 새 디자인을 모두에게 내는 배포에서 아래 묶음과 legacyHeader · legacyStats 를 지운다
    /// 숫자 색 — 밝은 바탕에서 시안·초록은 글자로 쓰기엔 옅다(대비 4.5:1 미만, 접근성 자동 점검).
    /// 밝은 모드에서는 같은 색 계열의 짙은 쪽을, 어두운 모드에서는 원래 밝은 색을 쓴다.
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 통계 3열 배치 — 아주 큰 글씨에서는 세 칸이 좁아 글자가 잘리므로 세로로 쌓는다
    private var statsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout())
    }
    private var plannedNumberColor: Color {
        colorScheme == .dark ? .cyan : Color(red: 0.0, green: 0.45, blue: 0.58)
    }
    private var remainingNumberColor: Color {
        AppTheme.Colors.leaf
    }
    @State private var showingAddLeave = false
    @Query private var allBonusLeaves: [BonusLeave]
    @Query private var allLeaveRecords: [LeaveRecord]
    @Environment(\.modelContext) private var modelContext
    @AppStorage("includeBonusInStatus") private var includeBonusInStatus: Bool = true
    /// 쌓이는 연차를 켜고 끄면 아래 줄이 바로 바뀌게 — 값은 LeaveUsageCalculator.accrual 이 읽는다
    @AppStorage("accrualPeriod") private var accrualPeriodRaw = ""

    /// 이 화면이 쓰는 모든 숫자의 출처 — 계산은 `LeaveUsageCalculator`가 한다.
    /// 화면에서 직접 세면 다른 화면(휴가 사용 내역)과 숫자가 어긋난다.
    var usage: LeaveUsageCalculator.Summary {
        LeaveUsageCalculator.currentSummary(records: allLeaveRecords,
                                            bonuses: allBonusLeaves,
                                            startMonth: profile.yearStart,
                                            annualGrant: profile.totalAnnualLeave)
    }

    /// 잔여 보너스 (미만료 기준) — 설정 화면과 같은 값을 쓰려고 계산기를 거친다
    var remainingBonusLeave: Double { usage.remainingBonus }

    /// 최초 부여된 보너스 전체
    var grantedBonusLeave: Double { usage.grantedBonus }

    /// 사용된 보너스
    var usedBonusLeave: Double { usage.usedBonus }

    /// 사용완료 연차 (연차에서 차감되는 것만)
    var actualUsed: Double { usage.annualUsed }

    /// 예정 연차
    var plannedLeave: Double { usage.annualPlanned }

    /// "총" — 보너스 포함 시 부여량 기준
    var totalLeave: Double {
        usage.total(annualGrant: profile.totalAnnualLeave, includingBonus: includeBonusInStatus)
    }

    /// "완료" 표시값 — 보너스 포함 ON 시 사용된 보너스도 합산 (보존 법칙 유지)
    var displayUsed: Double {
        usage.used(includingBonus: includeBonusInStatus)
    }

    /// "남은" — 남은 annual + 잔여 보너스
    var effectiveRemaining: Double {
        usage.remaining(annualGrant: profile.totalAnnualLeave, includingBonus: includeBonusInStatus)
    }

    private var isLeisure: Bool { profile.userType == .leisure }
    private var hasGoal: Bool { profile.totalAnnualLeave > 0 }

    /// 아이폰 듀오를 펴고 캘린더에서 고른 추천의 연차 일수. 고른 것이 없으면 0.
    /// 고르는 일은 펼친 화면에서만 생기고, 접으면 거둔다(→ FoldPanes.swift `foldHomeTabRedirect`).
    private var previewDays: Double {
        guard !isLeisure || hasGoal else { return 0 }
        let preview = FoldLeavePreview.shared
        return preview.isShowing ? preview.leaveDays : 0
    }

    /// 무제한 자유 계획 — 남은 날이 없으니 잡아 둔 날을 주인공으로 세운다
    private var showsPlannedTotal: Bool { isLeisure && !hasGoal }

    private var heroLabel: String {
        if isLeisure { return hasGoal ? Strings.statRemainingGoal : Strings.statPlanned }
        return Strings.homeRemainingLeave
    }

    /// 막대의 남은 칸 색 — 아래 작은 글씨의 점과 같은 색. 남은 연차는 금박(빛이 한 번 지나간다).
    private var remainingBarColors: [Color] {
        if isLeisure { return [.purple, .pink] }
        return [AppTheme.Colors.barRemaining, AppTheme.Colors.goldLeafShine, AppTheme.Colors.barRemaining]
    }

    private var legacyRemainingBarColors: [Color] {
        isLeisure
            ? [.purple, .pink]
            : (includeBonusInStatus && remainingBonusLeave > 0 ? [AppTheme.Colors.bonus, AppTheme.Colors.crown] : [AppTheme.Colors.leaf, AppTheme.Colors.leaf.opacity(0.7)])
    }

    private var heroNumber: some View {
        Text(formatLeave(showsPlannedTotal ? actualUsed + plannedLeave : effectiveRemaining))
            .font(.system(size: heroSize, weight: .heavy, design: .rounded))
            .leeoRolling(showsPlannedTotal ? actualUsed + plannedLeave : effectiveRemaining)
            .foregroundStyle(isLeisure ? Color.purple : AppTheme.Colors.heroNumber)
            .fixedSize()
    }

    /// "/ 20일" — 숫자와 단위가 갈리지 않게 한 덩어리로
    private var heroTotal: some View {
        Text(verbatim: showsPlannedTotal ? Strings.dayUnit(actualUsed + plannedLeave) : "/ \(Strings.dayCount(totalLeave))".unbroken)
            .font(.title3.weight(.semibold))
            .foregroundStyle(AppTheme.Colors.inkSoft)
            .fixedSize()
    }

    /// 작은 글씨 한 칸 — 막대와 같은 색 점 + "예정 4일". 칸 안에서는 줄이 바뀌지 않는다.
    private func legendItem(_ label: String, _ days: Double, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8).voDecorative()
            Text(verbatim: "\(label) \(Strings.dayCount(days))".unbroken)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
        }
        .fixedSize()
    }

    @ViewBuilder
    private var legendItems: some View {
        legendItem(Strings.statUsed, displayUsed, color: AppTheme.Colors.barUsed)
        legendItem(Strings.statPlanned, plannedLeave, color: AppTheme.Colors.barPlanned)
        if !showsPlannedTotal {
            legendItem(isLeisure ? Strings.statRemainingGoal : Strings.remaining, effectiveRemaining,
                       color: remainingBarColors[0])
        }
    }

    // MARK: 지금 화면 (새 디자인을 켜지 않았을 때)

    @ViewBuilder
    private var legacyHeader: some View {
        // 헤더 — 보너스 포함 여부는 설정 화면에서 제어한다.
        HStack {
            Text(isLeisure ? Strings.leisureVacationPlanTitle : Strings.annualLeaveStatusTitle)
                .font(.headline)
            Spacer()
            // 자주 안 쓰는 일은 '더 보기' 안에 — 머리에는 휴가 추가만 늘 보인다.
            // 처음에는 둘 다 닫혀 있다가 필요해지면 하나씩 열린다(AppSurface).
            if AppSurface.shared.shows(.sharePlan) || AppSurface.shared.shows(.photoImport) {
            Menu {
                if AppSurface.shared.shows(.sharePlan) {
                Button {
                    // 렌더는 시트 안에서 한다 — 여기서 실패하면 버튼이 죽은 것처럼 보인다.
                    showingShareSheet = true
                } label: {
                    Label(Strings.sharePlan, systemImage: "square.and.arrow.up")
                }
                }
                if AppSurface.shared.shows(.photoImport) {
                Button {
                    AppTips.photoImport.invalidate(reason: .actionPerformed)
                    showingPhotoImport = true
                } label: {
                    Label(Strings.importFromPhoto, systemImage: "doc.text.viewfinder")
                }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)  // 동그라미 크기가 정해져 있어 더 크면 그림이 잘린다
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 32, height: 32)
                    .background(Color.accentColor.opacity(0.1))
                    .clipShape(Circle())
            }
            .popoverTip(AppTips.photoImport)
            .accessibilityLabel(Text(Strings.homeMoreActions))
            }

            Button {
                showingAddLeave = true
            } label: {
                Image(systemName: "plus")
                    .font(.headline.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)  // 동그라미 크기가 정해져 있어 더 크면 그림이 잘린다
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 32, height: 32)
                    .background(Color.accentColor.opacity(0.1))
                    .clipShape(Circle())
            }
            .accessibilityLabel(Text(Strings.registerLeave))
            .accessibilityInputLabels([Text(Strings.registerLeave), Text(Strings.addLeave)])
        }
    }

    @ViewBuilder
    private var legacyStats: some View {
        // 통계 3열 — 아주 큰 글씨에서는 세로로 쌓는다
        statsLayout {
            VStack(alignment: .leading) {
                Text(Strings.statUsed)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .cellLabel(minScale: 0.75)
                Text("\(Strings.dayCount(displayUsed))")
                    .font(.title2.bold())
                    .foregroundStyle(.blue)
            }

            Spacer()

            VStack {
                Text(Strings.statPlanned)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .cellLabel(minScale: 0.75)
                Text("\(Strings.dayCount(plannedLeave))")
                    .font(.title2.bold())
                    .foregroundStyle(plannedNumberColor)
            }

            Spacer()

            VStack(alignment: .trailing) {
                Text(isLeisure ? (hasGoal ? Strings.statRemainingGoal : Strings.statPlanned) : Strings.remaining)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .cellLabel(minScale: 0.75)
                if isLeisure && !hasGoal {
                    // 무제한 모드: 총 계획/완료일 표시
                    Text("\(Strings.dayCount(actualUsed + plannedLeave))")
                        .font(.title2.bold())
                        .foregroundStyle(.purple)
                } else {
                    Text("\(Strings.dayCount(effectiveRemaining))")
                        .font(.title2.bold())
                        .foregroundStyle(
                            isLeisure ? .purple
                            : includeBonusInStatus && remainingBonusLeave > 0 ? AppTheme.Colors.bonus : remainingNumberColor
                        )
                }
            }
        }
        .voCard(VoiceOverLabel.leaveBalance(total: totalLeave, used: displayUsed, remaining: effectiveRemaining))
    }

    var body: some View {
        VStack(alignment: newDesign ? .leading : .center, spacing: newDesign ? 14 : 16) {
            if newDesign {
            // 주인공 — 남은 연차 숫자 하나. 보너스 포함 여부는 설정 화면에서 제어한다.
            VStack(alignment: .leading, spacing: 2) {
                Text(heroLabel)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                // 한 줄에 못 들어가면(아주 큰 글자) 숫자 아래로 내린다 — 글자를 줄이지 않는다
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { heroNumber; heroTotal }
                    VStack(alignment: .leading, spacing: 0) { heroNumber; heroTotal }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .voCard(VoiceOverLabel.leaveBalance(total: totalLeave, used: displayUsed, remaining: effectiveRemaining))
            } else {
                legacyHeader
            }

            // 프로그레스 바 — 완료(파랑) / 예정(시안) / 남은(초록) 3분할
            if !isLeisure || hasGoal {
                GeometryReader { geometry in
                    let total = max(totalLeave, 0.001)
                    let usedFrac   = min(max(displayUsed  / total, 0), 1)
                    let plannedFrac = min(max(plannedLeave / total, 0), 1 - usedFrac)
                    let remFrac    = max(1 - usedFrac - plannedFrac, 0)
                    let previewFrac = min(max(previewDays / total, 0), remFrac)
                    let w = geometry.size.width

                    ZStack(alignment: .leading) {
                        // 트랙
                        Capsule().fill(Color.gray.opacity(0.15))

                        // 세그먼트 (Capsule clip으로 양 끝 둥글게)
                        HStack(spacing: 2) {
                            if usedFrac > 0 {
                                (newDesign ? AppTheme.Colors.barUsed : Color.blue)
                                    .frame(width: max(w * usedFrac - 1, 0))
                            }
                            if plannedFrac > 0 {
                                (newDesign ? AppTheme.Colors.barPlanned : Color.cyan.opacity(0.85))
                                    .frame(width: max(w * plannedFrac - 1, 0))
                            }
                            // 아이폰 듀오: 왼쪽에서 고른 추천을 넣으면 줄어들 자리 (→ FoldPanes.swift)
                            if previewFrac > 0 {
                                FoldPreviewStripes()
                                    .frame(width: max(w * previewFrac - 1, 0))
                            }
                            if remFrac - previewFrac > 0 {
                                LinearGradient(colors: newDesign ? remainingBarColors : legacyRemainingBarColors, startPoint: .leading, endPoint: .trailing)
                                    .frame(width: max(w * (remFrac - previewFrac), 0))
                            }
                        }
                        .clipShape(Capsule())
                    }
                }
                .frame(height: newDesign ? 14 : 20)
                .voDecorative()
            }

            // 쓴 · 잡아 둔 · 남은 날은 작은 글씨 한 줄로. 한 줄에 못 들어가면 한 칸씩 아래로 쌓는다.
            if newDesign {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { legendItems }
                VStack(alignment: .leading, spacing: 4) { legendItems }
            }
            .accessibilityElement(children: .combine)
            } else {
                legacyStats
            }

            // 쌓이는 연차: 위 숫자는 연말 기준이라, 오늘 실제로 쓸 수 있는 양을 따로 보여 준다
            if !isLeisure, !accrualPeriodRaw.isEmpty, let accrual = LeaveUsageCalculator.accrual {
                let now = Date()
                let year = LeaveUsageCalculator.fiscalYear(for: now, startMonth: profile.yearStart)
                let available = LeaveUsageCalculator.availableAnnual(on: now, records: allLeaveRecords,
                                                                     annualGrant: profile.totalAnnualLeave,
                                                                     startMonth: profile.yearStart)
                let earned = accrual.earned(year: year, startMonth: profile.yearStart, through: now)
                Label(Strings.accrualHomeLine(available: Strings.dayCount(available), earned: Strings.dayCount(earned)),
                      systemImage: "chart.line.uptrend.xyaxis")
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if previewDays > 0 {
                HStack(spacing: 8) {
                    FoldPreviewStripes()
                        .frame(width: 22, height: 14)
                        .clipShape(Capsule())
                    Text(Strings.foldAddPreview(Strings.dayCount(max(effectiveRemaining - previewDays, 0))))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.blue)
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }

            // 보너스 연차 사용 현황 — 부여받은 보너스가 있으면 항상 표시
            if !isLeisure, grantedBonusLeave > 0 {
                Divider()
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "gift.fill")
                            .foregroundStyle(AppTheme.Colors.bonus)
                            .font(.body)
                            .voDecorative()
                        Text(Strings.bonus)
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                        Spacer()
                        // "3일 중 1.5일 사용 +1.5일"은 같은 사실을 두 번 말한다.
                        // 아래 진행률 바가 이미 비율을 보여주므로 분수 하나면 충분하다.
                        Text(Strings.bonusUsedFraction(
                            used: formatLeave(usedBonusLeave),
                            granted: formatLeave(grantedBonusLeave)
                        ))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.Colors.bonus)
                        .leeoRolling(usedBonusLeave)
                    }
                    // 사용 진행률 바
                    ProgressView(value: min(usedBonusLeave, grantedBonusLeave), total: grantedBonusLeave)
                        .tint(AppTheme.Colors.bonus)
                        .voDecorative()
                }
                .voCard(Strings.bonusUsedOfGranted(
                    used: formatLeave(usedBonusLeave),
                    granted: formatLeave(grantedBonusLeave)
                ) + ", " + VoiceOverLabel.bonus(days: remainingBonusLeave))
            }

            // 자유 계획 무제한 안내
            if isLeisure && !hasGoal {
                Divider()
                HStack(spacing: 6) {
                    Image(systemName: "infinity")
                        .foregroundStyle(.purple)
                        .font(.body)
                        .voDecorative()
                    Text(Strings.goalNotSetDesc)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .onAppear {
            // 1) 과거 기록 길이 보정 (자녀돌봄(1/2) 등이 1일로 저장된 데이터 → 0.5일)
            var changed = LeaveRecordMaintenance.backfillLengths(records: allLeaveRecords)
            // 2) 휴가 사용 내역 기준으로 보너스 사용량 재산정 (미연결 특별휴가 자동 연결)
            if BonusLeaveReconciler.reconcile(records: allLeaveRecords, bonuses: allBonusLeaves) { changed = true }
            if changed { try? modelContext.save() }
        }
        .sheet(isPresented: $showingAddLeave) {
            // 지금 화면의 머리 + 단추가 연다. 다른 '휴가 추가'와 같은 화면 — 반차 · 메모는 '더 많은 옵션'
            QuickAddLeaveSheet(profile: profile,
                               initialDate: Calendar.app.date(byAdding: .day, value: 1, to: Calendar.app.startOfDay(for: Date())) ?? Date())
        }
        .sheet(isPresented: $showingPhotoImport) {
            PhotoImportSheet()
        }
        // 바로 공유 시트를 띄우지 않는다 — 무엇이 나가는지 먼저 보여주고,
        // 받는 사람은 그 다음에 고르게 한다.
        .sheet(isPresented: $showingShareSheet) {
            SharePlanPreviewSheet(render: renderShareImage)
        }

    }

    /// 연차 현황 + 다가오는 휴가를 담은 공유용 이미지 렌더링
    @MainActor
    private func renderShareImage() -> UIImage? {
        let today = Calendar.app.startOfDay(for: Date())
        let upcoming = allLeaveRecords
            .filter { $0.status == .planned && $0.startDate >= today }
            .sorted { $0.startDate < $1.startDate }
            .prefix(3)

        // 공유 카드 틀 — 아래 띠에 앱 아이콘 · 이름 · App Store에서 받기 · QR. 늘 밝게.
        return LeeoShareCard(spec: GoldweekSpec.self, shape: .fit, colorScheme: .light) {
            ShareableLeavePlanView(
                remaining: effectiveRemaining,
                used: displayUsed,
                total: totalLeave,
                upcoming: Array(upcoming)
            )
        }
        .uiImage()
    }

}

// MARK: - 공유 미리보기 시트

/// 공유 전에 **나갈 이미지를 그대로** 보여주고, 받는 사람은 그 다음에 고르게 한다.
/// 곧바로 공유 시트를 띄우면 무엇이 나가는지 모른 채 상대를 고르게 되고,
/// 이미지가 마음에 안 들어도 되돌릴 방법이 없다.
struct SharePlanPreviewSheet: View {
    /// 시트가 뜬 뒤에 그린다 — 버튼을 누른 즉시 그리면 실패했을 때 아무 일도 안 일어난 것처럼 보인다.
    let render: () -> UIImage?

    @State private var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ScrollView {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                            .padding(.horizontal)
                            .padding(.top, 8)
                            .accessibilityLabel(Text(Strings.sharePreviewHint))
                            .transition(.leeoBlur)
                    } else {
                        ProgressView()
                            .padding(.top, 60)
                    }
                }
                .animation(.easeOut(duration: 0.45), value: image != nil)

                if let image {
                    LeeoShareCardLink(image: Image(uiImage: image), title: Strings.shareCardTitle,
                                      appName: GoldweekSpec.displayName, appStoreID: GoldweekSpec.appStoreID) {
                        Text(Strings.shareNow)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(AppTheme.Colors.onBrand)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(AppTheme.Colors.brand)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }
            }
            .task {
                // 이미 그렸으면 다시 그리지 않는다(시트 재구성 시 깜빡임 방지)
                if image == nil { image = render() }
            }
            .background(AppTheme.Colors.paper)
            .navigationTitle(Strings.sharePreviewTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(Strings.close) { dismiss() }
                }
            }
        }
    }
}

// MARK: - 공유용 연차 플랜 카드 (ImageRenderer 전용 — 화면에 직접 표시되지 않음)
struct ShareableLeavePlanView: View {
    let remaining: Double
    let used: Double
    let total: Double
    let upcoming: [LeaveRecord]

    // 이미지로 렌더링되므로 다크모드와 무관하게 색을 고정한다
    private let cardBackground = Color.white
    private let primaryText = Color(red: 0.1, green: 0.12, blue: 0.15)
    private let secondaryText = Color(red: 0.45, green: 0.48, blue: 0.52)

    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: Strings.localeIdentifier)
        f.dateFormat = Strings.dateRangeFormat
        return f
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 헤더
            HStack(spacing: 8) {
                Text("🏖")
                    .font(.title2)
                Text(Strings.shareCardTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(primaryText)
                Spacer()
            }

            // 남은 연차 강조
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(formatLeave(remaining))
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.Colors.heroNumber)
                Text(Strings.dayUnit(remaining))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(secondaryText)
                Text(Strings.remaining)
                    .font(.body)
                    .foregroundStyle(secondaryText)
                Spacer()
            }

            // 사용/총 요약
            HStack(spacing: 16) {
                Text("\(Strings.statUsed) \(Strings.dayCount(used))")
                Text("\(Strings.total) \(Strings.dayCount(total))")
            }
            .font(.body.weight(.medium))
            .foregroundStyle(secondaryText)

            // 다가오는 휴가
            if !upcoming.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Strings.upcomingLeaves)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(secondaryText)
                    ForEach(upcoming) { leave in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(AppTheme.Colors.brand)
                                .frame(width: 6, height: 6)
                            Text(leave.startDate == leave.endDate
                                 ? dateFormatter.string(from: leave.startDate)
                                 : "\(dateFormatter.string(from: leave.startDate)) ~ \(dateFormatter.string(from: leave.endDate))")
                                .font(.body.weight(.medium))
                                .foregroundStyle(primaryText)
                            if !leave.note.isEmpty {
                                Text(leave.note)
                                    .font(.body)
                                    .foregroundStyle(secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.Colors.brand.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            // 앱 이름은 공유 카드 틀의 띠가 단다(renderShareImage)
        }
        .padding(24)
        .frame(width: 360)
        .background(cardBackground)
    }
}

// MARK: - 다가오는 일정 (내 휴가 + 공휴일)

/// 다가오는 휴가 카드의 한 줄 — 내가 등록한 휴가이거나 공휴일.
/// 둘을 한 줄 타입으로 합치는 이유: 카드가 **날짜순 한 흐름**으로 읽혀야 하기 때문이다.
struct UpcomingItem: Identifiable {
    enum Kind { case leave, holiday }

    let id = UUID()
    let kind: Kind
    let title: String
    let startDate: Date
    let endDate: Date
    /// 휴가일 때만 — 유형 이름과 차감 일수 표시에 쓴다.
    var typeLabel: String?
    var days: Double?

    init(kind: Kind, title: String, startDate: Date, endDate: Date,
         typeLabel: String? = nil, days: Double? = nil) {
        self.kind = kind
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.typeLabel = typeLabel
        self.days = days
    }

    init(leave: LeaveRecord) {
        // 노트가 비어 있으면 연차 계열은 "휴가", 그 외(출장·병가 등)는 유형명을 제목으로 쓴다.
        let fallbackTitle: String
        switch leave.type {
        case .annual, .half, .quarter: fallbackTitle = Strings.vacation
        default: fallbackTitle = Strings.leaveTypeName(leave.type)
        }
        self.init(kind: .leave,
                  title: leave.note.isEmpty ? fallbackTitle : leave.note,
                  startDate: leave.startDate,
                  endDate: leave.endDate,
                  typeLabel: Strings.leaveTypeName(leave.type),
                  days: leave.effectiveLeaveDays)
    }
}

struct UpcomingLeavesSection: View {
    let items: [UpcomingItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(Strings.upcomingLeaves)
                    .font(.headline)
                    .voHeader()
                Spacer()
            }

            // 한 카드 안에 줄로 — 줄마다 카드를 따로 두면 상자 속 상자가 된다
            VStack(spacing: 0) {
                ForEach(items) { item in
                    if item.id != items.first?.id { Divider() }
                    UpcomingLeaveRow(item: item)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardSurface()
    }
}

struct UpcomingLeaveRow: View {
    let item: UpcomingItem
    @Environment(\.dynamicTypeSize) private var typeSize

    var daysUntil: Int {
        let calendar = Calendar.app
        return calendar.dateComponents([.day],
                                       from: calendar.startOfDay(for: Date()),
                                       to: calendar.startOfDay(for: item.startDate)).day ?? 0
    }

    /// 올해 일정이면 연도를 뺀다 — "Sep 24, 2026 - Sep 26, 2026"은 한 줄에 안 들어가 두 줄로 접힌다.
    private var dateRangeText: String {
        let calendar = Calendar.app
        let thisYear = calendar.component(.year, from: Date())
        let sameYear = calendar.component(.year, from: item.startDate) == thisYear
            && calendar.component(.year, from: item.endDate) == thisYear

        // 날짜 하나는 한 덩어리 — 줄이 바뀌어야 하면 "-" 뒤에서만 바뀐다("12월" 과 "23일" 이 갈리지 않는다)
        let start = (sameYear ? item.startDate.appMonthDay : item.startDate.appFormatted()).unbroken
        if calendar.isDate(item.startDate, inSameDayAs: item.endDate) { return start }
        let end = (sameYear ? item.endDate.appMonthDay : item.endDate.appFormatted()).unbroken
        return "\(start)\u{00A0}- \(end)"
    }

    /// 공휴일은 며칠짜리 연휴인지가 정보다 — 휴가는 차감 일수, 공휴일은 달력 일수.
    private var trailingText: String {
        switch item.kind {
        case .leave:
            let days = item.days.map { Strings.dayCount($0) } ?? ""
            return [item.typeLabel, days.unbroken].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        case .holiday:
            let count = (Calendar.app.dateComponents([.day],
                                                         from: Calendar.app.startOfDay(for: item.startDate),
                                                         to: Calendar.app.startOfDay(for: item.endDate)).day ?? 0) + 1
            return Strings.dayCount(Double(count)).unbroken
        }
    }

    var body: some View {
        // 글자를 아주 크게 쓰면 나란히 둘 폭이 없어 날짜가 잘린다 — 위아래로 쌓는다
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // 공휴일은 내가 만든 일정이 아니라는 걸 아이콘 하나로 구분한다.
                    if item.kind == .holiday {
                        Image(systemName: "flag.fill")
                            .font(.body)
                            .foregroundStyle(.red)
                            .voDecorative()
                    }
                    Text(item.title)
                        .font(.body.bold())
                }

                // 회색 카드 위의 시스템 보조색은 대비가 모자라다(접근성 자동 점검) — 본문색을 조금 덜어 쓴다
                Text(dateRangeText)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !stacked { Spacer(minLength: 0) }

            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) {
                // 빨강·파랑 글자는 회색 바탕에서 큰 글자(3:1)일 때만 대비를 넘는다 — 그래서 굵게 키운다
                Text(verbatim: "D-\(daysUntil)")
                    .font(.title3.bold().monospacedDigit())
                    // 내 휴가는 금박 글자(쉼), 공휴일은 빨강
                    .foregroundStyle(item.kind == .holiday ? Color.red : AppTheme.Colors.goldText)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)
                    .innerSurface()

                Text(trailingText)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .multilineTextAlignment(stacked ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // 왼쪽 글이 길어도 D-day 와 일수는 제 폭을 지킨다
            .layoutPriority(1)
        }
        .padding(.vertical, 12)
        // 공휴일이라는 건 눈으로는 깃발과 빨간 D-day 가, VoiceOver 로는 이 말이 알린다
        .voCard("\(item.title), \(dateRangeText), \(item.kind == .holiday ? "\(Strings.holiday) " : "")\(trailingText), D-\(daysUntil)")
    }
}

// MARK: - 휴가 사용 내역 버튼
struct LeaveHistoryButton: View {
    let usedCount: Int
    let action: () -> Void

    var body: some View {
        Button {
            AppTips.leaveHistory.invalidate(reason: .actionPerformed)
            action()
        } label: {
            HStack {
                Text(Strings.leaveHistory)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .voDecorative()
            }
            .padding()
            .cardSurface()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(Strings.leaveHistory))
        .accessibilityValue(usedCount > 0 ? Text(Strings.itemCount(usedCount)) : Text(""))
    }
}

// MARK: - 이전 연차 입력 배너
struct PastLeavePromptBanner: View {
    let onQuickEntry: () -> Void
    let onNoneYet: () -> Void
    /// 처음 쓰는 사람의 몇 번째 단계인지 (캘린더) — nil 이면 표시하지 않는다
    var step: FirstStepIndex? = nil
    /// 캡처 · 캘린더로 한 번에 넣기 (캘린더 첫 단계) — 없으면 줄을 띄우지 않는다
    var easyEntry: EasyEntryActions? = nil

    /// 물을 때인가 — 연차 기준월 이후 1개월 이상 지났고 아직 아무 기록도 없다 (직장인만).
    /// 이미 답했는지(`hasSeenPastLeavePrompt`)는 부르는 쪽이 본다.
    static func isDue(profile: UserProfile, hasRecords: Bool, now: Date = Date()) -> Bool {
        guard !hasRecords, profile.userType == .employee else { return false }
        let cal = Calendar.app
        let year = LeaveUsageCalculator.fiscalYear(for: now, startMonth: profile.yearStart, calendar: cal)
        let start = LeaveUsageCalculator.fiscalYearStart(year: year, startMonth: profile.yearStart, calendar: cal)
        guard let monthLater = cal.date(byAdding: .month, value: 1, to: start) else { return false }
        return now >= monthLater
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let step { FirstStepLabel(step: step) }

            Text(Strings.pastLeavePromptTitle)
                .font(.headline)
                .voHeader()

            Text(Strings.pastLeavePromptDesc)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { answers }
                VStack(spacing: 10) { answers }
            }

            if let easyEntry { EasyEntryRow(actions: easyEntry) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder private var answers: some View {
        Button(action: onNoneYet) {
            Text(Strings.pastLeaveNoneYet)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(.secondarySystemBackground))
                .foregroundStyle(.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)

        Button(action: onQuickEntry) {
            Text(Strings.pastLeaveQuickAdd)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(AppTheme.Colors.brand)
                .foregroundStyle(AppTheme.Colors.onBrand)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 처음 쓰는 사람의 첫 단계 (캘린더)
/// 처음 쓰는 사람에게 하나씩 묻는다 — 올해 쓴 연차 → 앞으로 잡아 둔 휴가. 답하면 다음 질문으로 바뀌고, 다 답하면 사라진다.
struct FirstStepIndex: Equatable {
    let current: Int
    let total: Int
}

struct FirstStepLabel: View {
    let step: FirstStepIndex

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...step.total, id: \.self) { i in
                Capsule()
                    .fill(i <= step.current ? AppTheme.Colors.brand : Color(.systemGray4))
                    .frame(width: i == step.current ? 18 : 8, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("\(step.current) / \(step.total)"))
    }
}

/// 앞으로 잡아 둔 휴가 넣기. 하나 넣으면 넣은 날을 보여 주고 "더 있나요?"로 바뀐다.
struct PlannedLeavePromptCard: View {
    /// 오늘 이후 잡아 둔 휴가 (가까운 순)
    let planned: [LeaveRecord]
    var step: FirstStepIndex? = nil
    var easyEntry: EasyEntryActions? = nil
    let onAdd: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let step { FirstStepLabel(step: step) }

            Text(planned.isEmpty ? Strings.plannedPromptTitle : Strings.plannedMoreTitle)
                .font(.headline)
                .voHeader()

            if planned.isEmpty {
                Text(Strings.plannedPromptDesc)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(planned.prefix(3)) { record in
                        Label(rangeText(record), systemImage: "checkmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.primary)
                            .labelStyle(PlannedRowLabelStyle(color: record.displayColor))
                    }
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { answers }
                VStack(spacing: 10) { answers }
            }

            // 넣기 시작했으면 "하나 더"가 길이다 — 한 번에 넣는 길은 아직 하나도 없을 때만
            if planned.isEmpty, let easyEntry { EasyEntryRow(actions: easyEntry) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func rangeText(_ record: LeaveRecord) -> String {
        Calendar.app.isDate(record.startDate, inSameDayAs: record.endDate)
            ? record.startDate.appMonthDay
            : "\(record.startDate.appMonthDay) \(Strings.flowArrow) \(record.endDate.appMonthDay)"
    }

    @ViewBuilder private var answers: some View {
        Button(action: onDone) {
            Text(planned.isEmpty ? Strings.plannedPromptNone : Strings.plannedDone)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(.secondarySystemBackground))
                .foregroundStyle(.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)

        Button(action: onAdd) {
            Text(planned.isEmpty ? Strings.plannedPromptAdd : Strings.plannedAddAnother)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(AppTheme.Colors.brand)
                .foregroundStyle(AppTheme.Colors.onBrand)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

/// 한 번에 넣는 길 — 회사 휴가 화면 캡처, 아이폰 캘린더
struct EasyEntryActions {
    let onPhoto: () -> Void
    let onCalendar: () -> Void
}

struct EasyEntryRow: View {
    let actions: EasyEntryActions

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text(Strings.easyEntryTitle)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { buttons }
                VStack(alignment: .leading, spacing: 8) { buttons }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        pill(Strings.easyEntryPhoto, icon: "camera.viewfinder", action: actions.onPhoto)
        pill(Strings.easyEntryCalendar, icon: "calendar", action: actions.onCalendar)
    }

    private func pill(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.body.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(AppTheme.Colors.brand.opacity(0.12))
                .foregroundStyle(AppTheme.Colors.brand)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct PlannedRowLabelStyle: LabelStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.foregroundStyle(color)
            configuration.title
        }
    }
}

// MARK: - 이전 연차 빠른 입력 시트
/// 앱을 연도 중간에 시작한 사람이 그동안 쓴 연차를 한 번에 넣는다.
/// 쓴 만큼 또는 지금 남은 만큼으로, 일 + 시간까지 (대만 피드백: 특휴를 시간 단위로 관리).
struct PastLeaveQuickEntrySheet: View {
    @Bindable var profile: UserProfile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allRecords: [LeaveRecord]

    @State private var entersRemaining = false
    @State private var days = 1
    /// 일 외에 더하는 시간(분)
    @State private var extraMinutes = 0
    @State private var isSaving = false
    @State private var showingSaveError = false

    private let calendar = Calendar.app
    private var workday: Int { LeaveLength.workdayMinutes }

    /// 지금 속한 연차 해의 시작일 (기준월이 지금 달보다 뒤면 작년)
    private var yearStartDate: Date {
        let year = LeaveUsageCalculator.fiscalYear(for: Date(), startMonth: profile.yearStart, calendar: calendar)
        return LeaveUsageCalculator.fiscalYearStart(year: year, startMonth: profile.yearStart, calendar: calendar)
    }

    private var yesterday: Date {
        calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: Date())) ?? Date()
    }

    /// 올해 이미 넣은 일괄 입력 — 새 값으로 바꾼다
    private var existingBulk: [LeaveRecord] {
        let start = yearStartDate
        let end = LeaveUsageCalculator.fiscalYearEnd(year: calendar.component(.year, from: start),
                                                     startMonth: profile.yearStart, calendar: calendar)
        return allRecords.filter { $0.isBulkSummary && $0.startDate >= start && $0.startDate <= end }
    }

    private var enteredMinutes: Int { days * workday + extraMinutes }

    /// 기록할 사용 시간(분) — 남은 만큼으로 넣었으면 지금 쓸 수 있는 연차에서 뺀다. nil 이면 받은 연차보다 많이 남은 것.
    private var usedMinutes: Int? {
        guard entersRemaining else { return enteredMinutes }
        let bulkIDs = Set(existingBulk.map(\.id))
        let available = LeaveUsageCalculator.availableAnnual(on: Date(), records: allRecords.filter { !bulkIDs.contains($0.id) },
                                                             annualGrant: profile.totalAnnualLeave, startMonth: profile.yearStart)
        let used = Int((available * Double(workday)).rounded()) - enteredMinutes
        return used >= 0 ? used : nil
    }

    /// "3일 4시간" — 하루 근무 시간 기준
    private func daysAndHours(_ minutes: Int) -> String {
        let d = minutes / workday, rest = minutes % workday
        if rest == 0 { return Strings.dayCount(Double(d)) }
        if d == 0 { return Strings.durationText(minutes: rest) }
        return "\(Strings.dayCount(Double(d))) \(Strings.durationText(minutes: rest))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(Strings.pastLeaveSheetDesc)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .listRowBackground(Color.clear)
                }

                Section {
                    Picker(Strings.pastLeaveTotalUsed, selection: $entersRemaining) {
                        Text(Strings.pastLeaveModeUsed).tag(false)
                        Text(Strings.pastLeaveModeRemaining).tag(true)
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text(daysAndHours(enteredMinutes))
                            .font(.title2.bold())
                            .foregroundStyle(AppTheme.Colors.ember)
                            .contentTransition(.numericText())
                        Spacer()
                    }

                    Stepper(value: $days, in: 0...365) {
                        HStack {
                            Text(Strings.allowanceUnitDays)
                            Spacer()
                            Text("\(days)").monospacedDigit().foregroundStyle(AppTheme.Colors.inkSoft)
                        }
                    }
                    if LeaveLength.usesHourlyLeave {
                    Stepper(value: $extraMinutes, in: 0...max(0, workday - 30), step: 30) {
                        HStack {
                            Text(Strings.leaveHoursLabel)
                            Spacer()
                            Text(Strings.durationText(minutes: extraMinutes)).monospacedDigit().foregroundStyle(AppTheme.Colors.inkSoft)
                        }
                    }
                    }

                    HStack(spacing: 8) {
                        ForEach([1, 2, 3, 5, 7, 10], id: \.self) { n in
                            Button {
                                days = n
                                extraMinutes = 0
                            } label: {
                                Text("\(n)")
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(days == n && extraMinutes == 0 ? Color.accentColor : Color(.systemGray5))
                                    .foregroundStyle(days == n && extraMinutes == 0 ? AppTheme.Colors.onBrand : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if entersRemaining {
                        if let used = usedMinutes {
                            Text(Strings.pastLeaveWillRecordUsed(daysAndHours(used)))
                                .font(.body)
                                .foregroundStyle(AppTheme.Colors.inkSoft)
                        } else {
                            Text(Strings.pastLeaveRemainingTooMuch)
                                .font(.body)
                                .foregroundStyle(.red)
                        }
                    }
                } footer: {
                    Text(Strings.hoursLeaveFooter(workday: Strings.durationText(minutes: workday)))
                }

                Section {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.blue)
                        Text("\(yearStartDate.appMonthDay)  \(Strings.flowArrow)  \(yesterday.appMonthDay)")
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                    }
                    if !existingBulk.isEmpty {
                        Text(Strings.pastLeaveReplacesExisting)
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.ember)
                    }
                }
            }
            .navigationTitle(Strings.pastLeaveSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: saveEntry) {
                        if isSaving {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text(Strings.pastLeaveConfirm).fontWeight(.semibold)
                        }
                    }
                    .disabled(isSaving || usedMinutes == nil || (!entersRemaining && enteredMinutes == 0))
                }
            }
        }
        .presentationDetents([.large])
        .alert(Strings.alert, isPresented: $showingSaveError) {
            Button(Strings.confirm, role: .cancel) { }
        } message: {
            Text(Strings.saveFailed)
        }
        .onAppear {
            // 이미 넣은 값이 있으면 그 값에서 시작
            if let old = existingBulk.first {
                let minutes = old.length == .hours ? (old.durationMinutes ?? 0) : old.daysCount * workday
                days = minutes / workday
                extraMinutes = (minutes % workday) / 30 * 30
            }
        }
    }

    /// 연차 해 첫날 하루짜리 시간 기록으로 남긴다 — 달력에 여러 날로 퍼지지 않고, 반나절·시간도 그대로 남는다
    private func saveEntry() {
        guard let minutes = usedMinutes else { return }
        isSaving = true
        let old = existingBulk
        old.forEach { modelContext.delete($0) }
        if minutes > 0 {
            let record = LeaveRecord(
                startDate: yearStartDate,
                endDate: yearStartDate,
                type: .annual,
                status: .used,
                note: Strings.pastLeaveSummaryNote,
                length: .hours,
                durationMinutes: minutes
            )
            modelContext.insert(record)
        }

        do {
            try modelContext.save()
            UsageReportingService.record(event: entersRemaining ? "past_leave_entered_remaining" : "past_leave_entered_used")
            HapticFeedback.success()
            dismiss()
        } catch {
            modelContext.rollback()
            HapticFeedback.error()
            showingSaveError = true
        }
        isSaving = false
    }
}

// MARK: - 휴가 페이스 카드 (소진 속도 + 번아웃 신호)
struct BurnoutPaceCard: View {
    @Bindable var profile: UserProfile
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let allLeaveRecords: [LeaveRecord]
    /// 현황에는 '다음 휴가' 한 장(+ 경고)만 서고, 그래프는 그 카드를 누르면 열리는 화면에 있다
    /// `.legacy` 는 지금 화면(새 디자인을 켜지 않았을 때) — 경고일 때만, 또는 설정에서 늘 보기로 켰을 때 그래프째 선다
    enum Mode { case home, full, legacy }
    let mode: Mode
    let onOpen: () -> Void

    /// 번아웃 평가 — 렌더당 1회만 계산 (예측 루프 중복 방지)
    private let assessment: BurnoutAssessment
    /// 휴식 블록 (휴가·공휴일 + 붙은 주말) — 평가와 "마지막/다음 휴식" 표시가 같은 기준을 쓴다
    private let restBlocks: [RestBlock]

    init(profile: UserProfile, allLeaveRecords: [LeaveRecord], mode: Mode = .home, onOpen: @escaping () -> Void = {}) {
        self._profile = Bindable(wrappedValue: profile)
        self.allLeaveRecords = allLeaveRecords
        self.mode = mode
        self.onOpen = onOpen
        let blocks = BurnoutEngine.restBlocks(from: allLeaveRecords)
        self.restBlocks = blocks
        self.assessment = BurnoutEngine().assess(
            breaks: blocks,
            asOf: Date(),
            subjectiveFatigue: FatigueCheckIn.recentValue
        )
    }

    private let cal = Calendar.app

    // MARK: 회계연도 범위
    private var annualYear: Int {
        LeaveUsageCalculator.fiscalYear(for: Date(), startMonth: profile.yearStart, calendar: cal)
    }
    private var annualYearStart: Date {
        LeaveUsageCalculator.fiscalYearStart(year: annualYear, startMonth: profile.yearStart, calendar: cal)
    }
    private var annualYearEnd: Date {
        LeaveUsageCalculator.fiscalYearEnd(year: annualYear, startMonth: profile.yearStart, calendar: cal)
    }

    // MARK: 사용/예정 일수
    private var actualUsed: Double {
        let today = cal.startOfDay(for: Date())
        return allLeaveRecords.filter { record in
            guard record.deductsFromAnnualLeave else { return false }
            guard record.startDate >= annualYearStart && record.startDate <= annualYearEnd else { return false }
            return record.status == .used ||
                   (record.status == .planned && cal.startOfDay(for: record.endDate) < today)
        }.reduce(0.0) { $0 + $1.effectiveLeaveDays }
    }
    private var plannedLeave: Double {
        let today = cal.startOfDay(for: Date())
        return allLeaveRecords.filter { record in
            guard record.deductsFromAnnualLeave else { return false }
            guard record.startDate >= annualYearStart && record.startDate <= annualYearEnd else { return false }
            return record.status == .planned && cal.startOfDay(for: record.endDate) >= today
        }.reduce(0.0) { $0 + $1.effectiveLeaveDays }
    }

    // MARK: 진행률 (0.0 ~ 1.0)
    private var yearProgress: Double {
        let now = Date()
        let total = annualYearEnd.timeIntervalSince(annualYearStart)
        guard total > 0 else { return 0 }
        let elapsed = now.timeIntervalSince(annualYearStart)
        return max(0, min(1, elapsed / total))
    }
    private var usageProgress: Double {
        guard profile.totalAnnualLeave > 0 else { return 0 }
        return min(1, (actualUsed + plannedLeave) / profile.totalAnnualLeave)
    }

    // MARK: 페이스 (1.0 = 적정)
    private var pace: Double {
        guard yearProgress > 0.05 else { return 1.0 }
        return usageProgress / yearProgress
    }

    private enum PaceCategory { case slow, healthy, fast, veryFast }
    private var paceCategory: PaceCategory {
        if pace < 0.7 { return .slow }
        if pace <= 1.3 { return .healthy }
        if pace <= 1.7 { return .fast }
        return .veryFast
    }
    private var paceColor: Color {
        switch paceCategory {
        case .slow: return AppTheme.Colors.ink  // 경고에 금색을 쓰지 않는다 — 금색은 쉼
        case .healthy: return AppTheme.Colors.success
        case .fast: return AppTheme.Colors.warning
        case .veryFast: return AppTheme.Colors.error
        }
    }

    // MARK: 휴가 텀 (번아웃 지표)
    /// 쉬어가는 흐름에서 "사무실에서 벗어난 시간"으로 카운트할 레코드.
    /// 일이긴 하지만 일상 루틴에서 벗어나는 출장도 리프레시 효과가 있어 포함.
    /// 마지막으로 쉰 날 — 휴가뿐 아니라 공휴일 연휴도 휴식이다 (BurnoutEngine.restBlocks)
    private var lastLeaveDate: Date? {
        let today = cal.startOfDay(for: Date())
        return restBlocks.map(\.end).filter { cal.startOfDay(for: $0) <= today }.max()
    }
    /// 다음에 쉬는 날 — 잡아 둔 휴가나 다가오는 공휴일 연휴
    private var nextPlannedLeave: Date? {
        let today = cal.startOfDay(for: Date())
        return restBlocks.map(\.start).filter { cal.startOfDay(for: $0) > today }.min()
    }
    private var daysSinceLastLeave: Int? {
        guard let last = lastLeaveDate else { return nil }
        return cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: Date())).day
    }
    private var daysUntilNextLeave: Int? {
        guard let next = nextPlannedLeave else { return nil }
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: next)).day
    }

    private enum BurnoutRisk { case healthy, warning, risky, plannedAhead }
    /// 엔진 레벨 → 기존 표시 enum 매핑 (타임라인/메시지 호환 유지)
    private var burnoutRisk: BurnoutRisk {
        if assessment.primaryReason == .planAhead { return .plannedAhead }
        switch assessment.level {
        case .ok:       return .healthy
        case .mindful:  return .warning
        case .overdue:  return .warning
        case .critical: return .risky
        }
    }
    private var burnoutColor: Color {
        switch burnoutRisk {
        case .healthy, .plannedAhead: return AppTheme.Colors.success
        case .warning: return AppTheme.Colors.warning
        case .risky: return AppTheme.Colors.error
        }
    }

    // MARK: 경고는 필요할 때만 선다
    /// 설정 > 현황에 보일 것 > 휴가 페이스 늘 보기 (지금 화면에서만)
    @AppStorage(HomeLayout.paceAlwaysKey) private var alwaysShow = false
    /// '알겠어요'로 접은 경고와 다시 보일 때. 더 나빠지면(종류 · 단계가 바뀌면) 바로 다시 선다.
    @AppStorage("homeWarningSnoozeKey") private var snoozeKey = ""
    @AppStorage("homeWarningSnoozeUntil") private var snoozeUntil: Double = 0

    private enum Warning: String { case burnout, slow, fast }

    private var warning: Warning? {
        if assessment.level >= .overdue, assessment.primaryReason != .planAhead { return .burnout }
        guard yearProgress >= 0.1 else { return nil }
        if paceCategory == .slow, yearProgress >= 0.5 { return .slow }
        if paceCategory == .fast || paceCategory == .veryFast { return .fast }
        return nil
    }

    private var warningKey: String {
        guard let warning else { return "" }
        let step = warning == .burnout ? assessment.level.rawValue : (paceCategory == .veryFast ? 1 : 0)
        return "\(warning.rawValue)-\(step)"
    }

    private var isSnoozed: Bool {
        snoozeKey == warningKey && Date().timeIntervalSince1970 < snoozeUntil
    }

    var body: some View {
        switch mode {
        case .home:
            VStack(spacing: 20) {
                nextLeaveCard
                if let warning, !isSnoozed {
                    warningCard(warning)
                }
            }
        case .full:
            VStack(spacing: 20) {
                // 화면 제목이 '휴가 페이스'라 카드에 같은 말을 또 적지 않는다
                paceSection()
                    .padding()
                    .cardSurface()
                burnoutSection
                    .padding()
                    .cardSurface()
            }
        case .legacy:
            if alwaysShow {
                fullCard
            } else if let warning, !isSnoozed {
                warningCard(warning)
            }
        }
    }

    // MARK: - 다음 휴가 (현황)

    /// 내가 잡아 둔 가장 가까운 휴가 — 공휴일은 아래 '다가오는 휴가' 목록이 말한다
    private var nextOwnLeave: Date? {
        let today = cal.startOfDay(for: Date())
        return allLeaveRecords
            .filter { $0.status == .planned && cal.startOfDay(for: $0.startDate) >= today }
            .map(\.startDate).min()
    }

    private var nextLeaveCard: some View {
        let next = nextOwnLeave
        let days = next.map { cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: $0)).day ?? 0 }
        let when = days.map { $0 <= 0 ? Strings.burnoutToday : Strings.burnoutDaysAhead($0) }?.unbroken
        let date = next?.appMonthDay.unbroken
        return Button(action: onOpen) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Strings.homeNextLeave)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                    Group {
                        if let when, let date {
                            // "78일 뒤 · 12월 23일" — 한 줄에 못 들어가면 날짜를 통째로 아래 줄로 내린다
                            ViewThatFits(in: .horizontal) {
                                Text(verbatim: "\(when) · \(date)").fixedSize()
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: when)
                                    Text(verbatim: date)
                                }
                            }
                        } else {
                            Text(Strings.burnoutNoNext)
                        }
                    }
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    if assessment.cycleIsPersonalized {
                        Text(Strings.homeUsualRestEvery(assessment.personalCycleDays))
                            .font(.body)
                            .foregroundStyle(AppTheme.Colors.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                    .voDecorative()
            }
            .multilineTextAlignment(.leading)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(Strings.paceCardTitle))
    }

    /// 경고 한 장 — 무슨 일인지 말로만. 그래프는 '다음 휴가'를 누르면 열리는 화면에 있다.
    private func warningCard(_ warning: Warning) -> some View {
        let color = warning == .burnout ? burnoutColor : paceColor
        let year = Int(yearProgress * 100)
        let used = Int(usageProgress * 100)
        return VStack(alignment: .leading, spacing: 14) {
            Label {
                Text(warning == .burnout ? Strings.burnoutSectionTitle : Strings.paceCardTitle)
            } icon: {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(color)
                    .voDecorative()
            }
            .font(.headline)

            Group {
                switch warning {
                case .burnout:
                    Text(assessment.level == .critical ? Strings.burnoutMsgRisky : Strings.burnoutMsgWarning)
                case .slow:
                    Text(Strings.paceWarnSlow(year: year, used: used))
                case .fast:
                    Text(Strings.paceWarnFast(year: year, used: used))
                }
            }
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)

            // 지금 화면에서는 경고 안에 그래프가 함께 선다
            if mode == .legacy {
                if warning == .burnout {
                    timelineRow
                } else {
                    // 두 숫자는 위 문장이 이미 말한다 — 범례는 이름표만
                    paceSection(showsValues: false)
                }
            }

            Button(Strings.homeGotIt) {
                withAnimation {
                    snoozeKey = warningKey
                    snoozeUntil = Date().addingTimeInterval(7 * 24 * 3600).timeIntervalSince1970
                }
            }
            .font(.body.weight(.semibold))
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(accent: color)
        .transition(.opacity)
    }

    /// 지금 화면(새 디자인을 켜지 않았을 때)의 휴가 페이스 카드 — 새 디자인을 모두에게 내는 배포에서 지운다
    private var fullCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 헤더
            HStack(spacing: 8) {
                Text(Strings.paceCardTitle)
                    .font(.headline)
                Spacer()
            }

            // Section 1: 진행률 vs 사용률 비교
            paceSection()

            Divider()

            // Section 2: 번아웃 신호 (휴가 텀 타임라인)
            burnoutSection
        }
        .padding()
        .cardSurface()
    }

    // MARK: - 페이스 섹션 (하나의 축 + 두 개의 핀)
    private func paceSection(showsValues: Bool = true) -> some View {
        let yearLegend = paceLegend(label: Strings.paceYearProgressLabel,
                                    value: showsValues ? "\(Int(yearProgress * 100))%" : nil,
                                    color: Color(.systemGray),
                                    usesNowMarker: true)
        let usageLegend = paceLegend(label: Strings.paceUsageLabel,
                                     value: showsValues ? "\(Int(usageProgress * 100))%" : nil,
                                     color: paceColor)
        return VStack(alignment: .leading, spacing: 10) {
            // 범례 — 라벨/값은 트랙에서 분리해 좌·우로 배치(겹침 방지)
            // 한 줄에 둘이 안 들어가면(큰 글자) 위아래로 세운다 — 글자가 한 자씩 꺾이지 않게
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) {
                    yearLegend
                    Spacer(minLength: 12)
                    usageLegend
                }
                VStack(alignment: .leading, spacing: 6) {
                    yearLegend
                    usageLegend
                }
            }

            // 단일 연간 축 + 두 핀 (텍스트 없이 마커만)
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let trackY: CGFloat = 11
                let yearX = min(max(w * CGFloat(yearProgress), 0), w)
                let usageX = min(max(w * CGFloat(usageProgress), 0), w)
                let ahead = usageProgress >= yearProgress  // 사용이 진행보다 앞서면 빠른 페이스

                ZStack(alignment: .topLeading) {
                    // 연간 축 트랙 (아직 오지 않은 시간)
                    Capsule()
                        .fill(Color(.systemGray6))
                        .frame(width: w, height: 8)
                        .position(x: w / 2, y: trackY)

                    // 올해 진행: 지나온 시간을 회색으로 채운다.
                    // 마커만 있으면 왼쪽이 빈 채로 남아 "그래프가 잘렸나" 싶게 보인다.
                    // 색은 트랙보다 진하되 연차 사용(컬러)보다는 물러서게 — 시간은 배경, 내 사용이 주인공.
                    Capsule()
                        .fill(Color(.systemGray3))
                        .frame(width: yearX, height: 8)
                        .position(x: yearX / 2, y: trackY)

                    // 두 핀 사이 구간 강조 (페이스 갭)
                    Capsule()
                        .fill(paceColor.opacity(ahead ? 0.35 : 0.18))
                        .frame(width: abs(usageX - yearX), height: 8)
                        .position(x: (usageX + yearX) / 2, y: trackY)

                    // 올해 진행: '지금'을 가리키는 세로선 마커 (시간의 흐름 — 의지와 무관)
                    nowMarker.position(x: yearX, y: trackY)
                    // 연차 사용: 내 행동을 나타내는 핀 헤드
                    pinHead(color: paceColor).position(x: usageX, y: trackY)
                }
            }
            .frame(height: 22)
        }
    }

    /// `value` 가 nil 이면 이름표만 그린다
    private func paceLegend(label: String, value: String?, color: Color, usesNowMarker: Bool = false) -> some View {
        HStack(spacing: 6) {
            if usesNowMarker {
                Capsule()
                    .fill(color)
                    .frame(width: 3, height: 12)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 9, height: 9)
            }
            // 칸이 좁으면 줄을 바꿔서라도 다 보여 준다 (말줄임표로 자르지 않는다)
            Text(label)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if let value {
                Text(value)
                    .font(.body.weight(.bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .fixedSize()
            }
        }
    }

    /// '지금'을 가리키는 세로선 — 트랙을 가로지르는 재생 헤드 느낌
    private var nowMarker: some View {
        Capsule()
            .fill(Color(.systemGray))
            .frame(width: 3, height: 20)
            .overlay(Capsule().stroke(AppTheme.Colors.card, lineWidth: 1.5))
    }

    private func pinHead(color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 13, height: 13)
            .overlay(Circle().stroke(AppTheme.Colors.card, lineWidth: 2))
    }

    // MARK: - 번아웃 섹션
    private var burnoutTitle: some View {
        Text(Strings.burnoutSectionTitle)
            .font(.body.weight(.semibold))
    }

    @ViewBuilder
    private var personalCycle: some View {
        if assessment.cycleIsPersonalized {
            Text(Strings.personalCycleLabel(assessment.personalCycleDays))
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
        }
    }

    private var burnoutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 제목과 평소 주기가 한 줄에 안 들어가면(큰 글자) 위아래로 — 둘 다 낱말 중간에서 꺾이지 않게
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    burnoutTitle
                    Spacer()
                    personalCycle
                }
                VStack(alignment: .leading, spacing: 4) {
                    burnoutTitle
                    personalCycle
                }
            }

            // 아주 큰 글자에서는 가로 선 위에 글을 얹을 자리가 없다(오늘 표식이 위 글과 겹친다) — 두 줄 목록으로
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    timelineListRow(
                        title: Strings.burnoutLast,
                        value: daysSinceLastLeave.map { Strings.burnoutDaysAgo($0) } ?? Strings.burnoutNoLast,
                        hasData: daysSinceLastLeave != nil,
                        color: lastLeaveColor
                    )
                    timelineListRow(
                        title: Strings.burnoutNext,
                        value: daysUntilNextLeave.map { Strings.burnoutDaysAhead($0) } ?? Strings.burnoutNoNext,
                        hasData: daysUntilNextLeave != nil,
                        color: AppTheme.Colors.goldLeaf
                    )
                }
            } else {
                timelineRow
            }
        }
    }

    private func timelineListRow(title: String, value: String, hasData: Bool, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle()
                .fill(hasData ? color : Color(.systemGray4))
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.inkSoft)
                Text(value)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(hasData ? .primary : .secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// 오늘의 가로 위치 비율 (0 = 지난 휴가 쪽 끝, 1 = 다음 휴가 쪽 끝)
    /// 실제 일수 비율을 그대로 쓰면 한쪽이 찌그러지므로 0.5 기준으로 완화하고
    /// [0.25, 0.75] 범위로 클램프해 "어느 쪽이 더 가까운지"만 직관적으로 드러낸다.
    private var todayFraction: CGFloat {
        guard let since = daysSinceLastLeave, let until = daysUntilNextLeave else { return 0.5 }
        let s = Double(max(since, 0))
        let u = Double(max(until, 0))
        let total = s + u
        guard total > 0 else { return 0.5 }
        let raw = s / total                  // since가 클수록(지난 휴가가 멀수록) 오늘은 오른쪽
        let soft = 0.5 + (raw - 0.5) * 0.6   // 비율 완화
        return CGFloat(min(max(soft, 0.25), 0.75))
    }

    private var todayNode: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(burnoutColor)
                    .frame(width: 14, height: 14)
                Circle()
                    .stroke(burnoutColor.opacity(0.3), lineWidth: 4)
                    .frame(width: 22, height: 22)
            }
            Text(Strings.burnoutToday)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                // 한 줄로 묶어 줄이던 것을 풀고, 대신 칸 폭을 글자 크기에 맞춰 키운다(todayNodeWidth)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var timelineRow: some View {
        GeometryReader { geo in
            let w = geo.size.width
            // 양 끝 칸은 본문 크기 글자를 담아야 하지만, **선이 들어갈 자리를 먼저 확보한다.**
            // (칸을 고정으로 넓히면 화면이 좁을 때 연결선이 몇 pt로 줄어 사라져 버린다)
            let cellW = min(104, max(72, (w - minTrackWidth) / 2))
            let trackW = max(w - cellW * 2, minTrackWidth)
            let frac = todayFraction
            // '오늘' 표식이 트랙 밖으로 밀려나지 않게 가장자리에서 멈춘다
            let nodeX = min(max(trackW * frac, todayNodeWidth / 2), trackW - todayNodeWidth / 2)
            // 선이 트랙 밖으로 나가 양 끝 칸의 점(지름 10)까지 닿는다
            let reach = cellW / 2 - 5

            // 위로 맞춰야 양 끝 칸의 점이 선과 같은 높이(trackDotY)에 온다
            HStack(alignment: .top, spacing: 0) {
                // 지난 휴가
                timelineCell(
                    title: Strings.burnoutLast,
                    value: daysSinceLastLeave.map { Strings.burnoutDaysAgo($0) } ?? Strings.burnoutNoLast,
                    hasData: daysSinceLastLeave != nil,
                    color: lastLeaveColor
                )
                .frame(width: cellW)

                // 연결선은 **끊기지 않는 하나의 트랙**이고, '오늘'이 그 위를 타고 움직인다.
                // 예전처럼 선을 좌/우 두 칸으로 나눠 넣으면 한쪽 폭이 0에 수렴해 선이 사라진다.
                ZStack(alignment: .topLeading) {
                    connectorLine(filled: daysSinceLastLeave != nil, color: lastLeaveColor)
                        .frame(width: nodeX + reach, height: 2)
                        .position(x: (nodeX - reach) / 2, y: trackDotY)

                    connectorLine(filled: nextPlannedLeave != nil, color: AppTheme.Colors.goldLeaf)
                        .frame(width: max(trackW - nodeX, 0) + reach, height: 2)
                        .position(x: nodeX + (trackW - nodeX + reach) / 2, y: trackDotY)

                    todayNode
                        .frame(width: todayNodeWidth)
                        // 동그라미 중심을 선과 같은 높이에 — 노드는 원(22) + 간격(4) + 글자라 중심이 아래로 치우친다
                        .position(x: nodeX, y: trackDotY + 12)
                }
                .frame(width: trackW)

                // 다음 휴가
                timelineCell(
                    title: Strings.burnoutNext,
                    value: daysUntilNextLeave.map { Strings.burnoutDaysAhead($0) } ?? Strings.burnoutNoNext,
                    hasData: daysUntilNextLeave != nil,
                    color: AppTheme.Colors.goldLeaf
                )
                .frame(width: cellW)
            }
            .frame(width: w)
        }
        // 높이를 글자 크기에 맞춰 키운다 — 68 로 묶어 두면 칸 제목이 두 줄이 될 때(좁은 폭·큰 글씨) 값이 잘렸다
        .frame(height: timelineHeight)
    }

    /// 점 + 제목 두 줄 + 값 한 줄이 들어가는 높이 (본문 크기 기준 88)
    @ScaledMetric(relativeTo: .body) private var timelineHeight: CGFloat = 88

    /// 연결선이 선으로 보이려면 최소 이만큼은 있어야 한다 — 이보다 좁아지면 양 끝 칸을 줄인다.
    private var minTrackWidth: CGFloat { 120 }
    /// '오늘' 표식(동그라미 + 글자)의 폭 — 트랙 가장자리에서 멈추는 기준.
    /// "Сегодня" 가 본문 크기에서 한 줄에 들어가는 폭, 글자 크기 설정을 따라 커진다.
    @ScaledMetric(relativeTo: .body) private var todayNodeWidth: CGFloat = 76
    /// 양 끝 칸의 점 중심 높이 — 선을 그 점들과 같은 높이에 맞춘다.
    private var trackDotY: CGFloat { 5 }

    private var lastLeaveColor: Color {
        guard let since = daysSinceLastLeave else { return .secondary }
        if since < 60 { return AppTheme.Colors.success }
        if since < 90 { return AppTheme.Colors.warning }
        return AppTheme.Colors.error
    }

    private func timelineCell(title: String, value: String, hasData: Bool, color: Color) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(hasData ? color : Color(.systemGray4))
                .frame(width: 10, height: 10)
            // 줄 수를 묶지 않는다 — 큰 글씨에서 제목이 "Next br…" 로 잘렸다(접근성 자동 점검)
            Text(title)
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.body.weight(.semibold))
                .foregroundStyle(hasData ? .primary : .secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    /// 트랙 위 선 한 도막 — 길이·위치는 부르는 쪽이 정한다(점과 같은 높이에 놓기 위해).
    private func connectorLine(filled: Bool, color: Color) -> some View {
        Capsule()
            .fill(filled ? color.opacity(0.55) : Color(.systemGray5))
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try! ModelContainer(for: UserProfile.self, LeaveRecord.self, configurations: config)

    let profile = UserProfile(name: "홍길동", yearStartMonth: 1, totalAnnualLeave: 15, usedLeave: 5)
    container.mainContext.insert(profile)

    return HomeView(profile: profile)
        .modelContainer(container)
}
