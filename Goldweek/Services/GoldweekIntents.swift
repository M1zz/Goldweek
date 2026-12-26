//
//  GoldweekIntents.swift
//  Goldweek
//
//  Siri · 단축어로 묻는다.
//   - "골드위크 연차 몇 개 남았어?": 홈 화면과 같은 계산으로 올해 남은 연차를 알려 준다.
//   - "골드위크 다음 공휴일": 내 나라의 다음 공휴일과 며칠 남았는지 알려 준다.
//   - Spotlight: 휴가 기록마다 종류 · 날짜 · 메모를 싣는다. 누르면 그 휴가의 수정 화면이 열린다.
//

import AppIntents
import CoreSpotlight
import Foundation
import SwiftData
import SwiftUI
import GoldweekCore

// MARK: - 앱 화면으로 넘기는 요청

@MainActor @Observable
final class GoldweekRouter {
    static let shared = GoldweekRouter()
    /// 열어 달라는 휴가. `OpenLeaveSheet` 가 수정 시트로 열고 비운다.
    var leaveID: UUID?
}

// MARK: - 휴가 기록

struct LeaveEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("휴가", comment: "Siri/Spotlight: one leave record (a day off the user planned or took)")
    )
    static let defaultQuery = LeaveQuery()

    let id: String
    let kind: String
    let dates: String
    let note: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(kind)", subtitle: "\(dates)")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.contentDescription = note.isEmpty ? nil : note
        return set
    }

    @MainActor
    init(_ record: LeaveRecord) {
        let formatter = DateFormatter()
        formatter.dateFormat = Strings.dateRangeFormat
        formatter.locale = Locale(identifier: Strings.localeIdentifier)
        let start = formatter.string(from: record.startDate)
        let range = record.daysCount == 1 ? start : "\(start) ~ \(formatter.string(from: record.endDate))"
        id = record.id.uuidString
        kind = record.displayTypeName
        dates = "\(range) · \(Strings.dayCount(record.effectiveLeaveDays))"
        note = record.note
    }
}

struct LeaveQuery: EntityStringQuery {
    @Dependency private var container: ModelContainer

    @MainActor
    func entities(for identifiers: [String]) async throws -> [LeaveEntity] {
        let wanted = Set(identifiers)
        return GoldweekLeaves.records(in: container).filter { wanted.contains($0.id.uuidString) }.map(LeaveEntity.init)
    }

    /// 종류 이름 · 메모에서 찾는다.
    @MainActor
    func entities(matching string: String) async throws -> [LeaveEntity] {
        GoldweekLeaves.records(in: container).map(LeaveEntity.init).filter {
            $0.kind.localizedCaseInsensitiveContains(string) || $0.note.localizedCaseInsensitiveContains(string)
        }
    }

    @MainActor
    func suggestedEntities() async throws -> [LeaveEntity] {
        GoldweekLeaves.records(in: container).prefix(20).map(LeaveEntity.init)
    }
}

/// 휴가를 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenLeaveIntent: OpenIntent {
    static let title = LocalizedStringResource("휴가 열기", comment: "Siri/Spotlight: open a leave record")
    static let description = IntentDescription(
        LocalizedStringResource("휴가 기록을 앱에서 열어 고칩니다.", comment: "Siri: open leave record description")
    )

    @Parameter(title: LocalizedStringResource("휴가", comment: "Siri: leave record parameter"),
               description: LocalizedStringResource("열어 볼 휴가 기록", comment: "Siri: leave record parameter description"))
    var target: LeaveEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        GoldweekRouter.shared.leaveID = UUID(uuidString: target.id)
        return .result()
    }
}

enum GoldweekLeaves {
    /// 최근 휴가부터. 취소한 휴가는 뺀다.
    @MainActor
    static func records(in container: ModelContainer) -> [LeaveRecord] {
        let descriptor = FetchDescriptor<LeaveRecord>(sortBy: [SortDescriptor(\.startDate, order: .reverse)])
        return ((try? container.mainContext.fetch(descriptor)) ?? []).filter { $0.status != .cancelled }
    }

    /// Spotlight 에 싣는 휴가를 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    @MainActor
    static func reindex(_ container: ModelContainer) async {
        let entities = records(in: container).map(LeaveEntity.init)
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: LeaveEntity.self)
        try? await index.indexAppEntities(entities)
    }
}

/// Spotlight 에서 고른 휴가를 수정 시트로 연다. 앱을 열 때 · 뒤로 보낼 때 색인도 맞춘다.
struct OpenLeaveSheet: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [UserProfile]
    @State private var record: LeaveRecord?

    func body(content: Content) -> some View {
        content
            .onChange(of: GoldweekRouter.shared.leaveID, initial: true) { _, id in
                guard let id else { return }
                GoldweekRouter.shared.leaveID = nil
                record = try? modelContext.fetch(FetchDescriptor<LeaveRecord>(predicate: #Predicate { $0.id == id })).first
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase != .inactive else { return }
                let container = modelContext.container
                Task { await GoldweekLeaves.reindex(container) }
            }
            .sheet(item: $record) { record in
                EditLeaveSheet(record: record, profile: profiles.first, onSave: { self.record = nil })
            }
    }
}

// MARK: - Siri 가 묻고 답하는 일

/// Siri 가 읽어 주는 실패 이유
enum GoldweekIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noProfile
    case noPlan
    case noHoliday
    case nextYearLocked
    case notEnoughLeave(String)
    case dayOff

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noProfile:
            LocalizedStringResource("먼저 앱에서 연차를 설정해 주세요.", comment: "Siri: no profile yet")
        case .noPlan:
            LocalizedStringResource("남은 연차로 잡을 수 있는 연휴를 찾지 못했어요.", comment: "Siri: no holiday plan found")
        case .noHoliday:
            LocalizedStringResource("다가오는 공휴일을 찾지 못했어요.", comment: "Siri: no upcoming holiday")
        case .nextYearLocked:
            LocalizedStringResource("내년 연휴 추천은 유료 버전에서 볼 수 있어요.", comment: "Siri: next-year recommendations need the paid version")
        case .notEnoughLeave(let days):
            LocalizedStringResource("연차가 \(days)일밖에 남지 않아 기록하지 못했어요.", comment: "Siri: not enough leave to log. Argument is the remaining days")
        case .dayOff:
            LocalizedStringResource("그날은 쉬는 날이라 연차를 쓰지 않아도 돼요.", comment: "Siri: the chosen date is already a day off")
        }
    }
}

extension GoldweekLeaves {
    /// 홈 화면 현황 카드와 같은 계산 (HomeView)
    static func remaining(_ records: [LeaveRecord], _ profile: UserProfile) -> Double {
        LeaveUsageCalculator
            .currentSummary(records: records, startMonth: profile.yearStart, annualGrant: profile.totalAnnualLeave)
            .remaining(annualGrant: profile.totalAnnualLeave, includingBonus: false)
    }

    static func days(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}

struct RemainingLeaveIntent: AppIntent {
    static let title = LocalizedStringResource("남은 연차", comment: "Siri: how many annual leave days are left")
    static let description = IntentDescription(
        LocalizedStringResource("올해 남은 연차를 알려 줍니다.", comment: "Siri: remaining leave description")
    )
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication

    @Dependency private var container: ModelContainer

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let context = container.mainContext
        guard let profile = try? context.fetch(FetchDescriptor<UserProfile>()).first else {
            throw GoldweekIntentError.noProfile
        }
        let remaining = GoldweekLeaves.remaining((try? context.fetch(FetchDescriptor<LeaveRecord>())) ?? [], profile)
        let days = GoldweekLeaves.days(remaining)
        return .result(value: remaining,
                       dialog: IntentDialog(LocalizedStringResource("올해 연차가 \(days)일 남았어요.", comment: "Siri: remaining leave. Argument is the number of days")))
    }
}

struct NextHolidayIntent: AppIntent {
    static let title = LocalizedStringResource("다음 공휴일", comment: "Siri: the next public holiday")
    static let description = IntentDescription(
        LocalizedStringResource("다음 공휴일과 며칠 남았는지 알려 줍니다.", comment: "Siri: next holiday description")
    )

    @Dependency private var container: ModelContainer

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let country = (try? container.mainContext.fetch(FetchDescriptor<UserProfile>()).first)?.country ?? .korea
        let calendar = Calendar.app
        let today = calendar.startOfDay(for: .now)
        let year = calendar.component(.year, from: today)
        let service = HolidayService()
        let upcoming = (service.getHolidays(for: year, country: country) + service.getHolidays(for: year + 1, country: country))
            .filter { $0.date >= today }
            .sorted { $0.date < $1.date }
        guard let next = upcoming.first else {
            throw GoldweekIntentError.noHoliday
        }
        let days = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: next.date)).day ?? 0
        let date = next.date.formatted(.dateTime.month().day().weekday())
        if days == 0 {
            return .result(value: next.date,
                           dialog: IntentDialog(LocalizedStringResource("오늘이 \(next.name)이에요.", comment: "Siri: today is the holiday. Argument is the holiday name")))
        }
        return .result(value: next.date,
                       dialog: IntentDialog(LocalizedStringResource("다음 공휴일은 \(date) \(next.name), \(days)일 남았어요.", comment: "Siri: next holiday. Arguments: date, name, days left")))
    }
}

/// "다음 연휴에 연차 며칠 쓰면 며칠 쉬어?" — 홈 화면 첫 추천과 같은 계산(`nextHolidayPlan`).
/// 돌려주는 값은 연휴 첫날이라, 단축어에서 캘린더 일정 만들기로 바로 넘길 수 있다.
struct NextBreakPlanIntent: AppIntent {
    static let title = LocalizedStringResource("다음 연휴 계획", comment: "Siri: how much leave to take for the next long break")
    static let description = IntentDescription(
        LocalizedStringResource("남은 연차로 잡을 수 있는 가장 가까운 연휴와, 연차 며칠로 며칠 쉬는지 알려 줍니다.", comment: "Siri: next break plan description")
    )
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication

    @Parameter(title: LocalizedStringResource("기준 날짜", comment: "Siri: look for breaks starting from this date"),
               description: LocalizedStringResource("이 날짜 뒤의 연휴를 찾습니다. 비우면 오늘부터 찾습니다.", comment: "Siri: from-date parameter description"))
    var from: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$from) 뒤의 다음 연휴")
    }

    @Dependency private var container: ModelContainer

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let context = container.mainContext
        guard let profile = try? context.fetch(FetchDescriptor<UserProfile>()).first else {
            throw GoldweekIntentError.noProfile
        }
        let records = (try? context.fetch(FetchDescriptor<LeaveRecord>())) ?? []
        let start = max(from ?? .now, .now)
        guard let plan = RecommendationEngine().nextHolidayPlan(
            for: profile, remainingLeave: GoldweekLeaves.remaining(records, profile), from: start) else {
            throw GoldweekIntentError.noPlan
        }
        // 추천 화면에서 내년 추천은 유료다 — Siri 도 같은 선을 지킨다
        let calendar = Calendar.app
        if !ProManager.shared.isPro,
           calendar.component(.year, from: plan.startDate) > calendar.component(.year, from: .now) {
            throw GoldweekIntentError.nextYearLocked
        }
        let leave = GoldweekLeaves.days(plan.requiredLeaveDays)
        let range = "\(plan.startDate.formatted(.dateTime.month().day())) ~ \(plan.endDate.formatted(.dateTime.month().day()))"
        let total = plan.totalDaysOff
        return .result(value: plan.startDate,
                       dialog: IntentDialog(LocalizedStringResource("\(range)에 연차 \(leave)일을 쓰면 \(total)일 쉴 수 있어요.", comment: "Siri: next break plan. Arguments: date range, leave days to use, total days off")))
    }
}

/// 연차를 쓰는 길이 — 앱의 `LeaveLength` 중 Siri 로 말하기 쉬운 셋
enum LeaveLengthAppEnum: String, AppEnum {
    case full, half, quarter

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("휴가 길이", comment: "Siri: how long the leave is (full day, half day, quarter day)")
    )
    static let caseDisplayRepresentations: [LeaveLengthAppEnum: DisplayRepresentation] = [
        .full: DisplayRepresentation(title: LocalizedStringResource("연차", comment: "Siri: a full day of annual leave")),
        .half: DisplayRepresentation(title: LocalizedStringResource("반차", comment: "Siri: a half day of leave")),
        .quarter: DisplayRepresentation(title: LocalizedStringResource("반반차", comment: "Siri: a quarter day of leave")),
    ]

    var length: LeaveLength {
        switch self {
        case .full: .full
        case .half: .half
        case .quarter: .quarter
        }
    }
}

/// 연차 하루(또는 반차 · 반반차)를 기록한다. 앱의 등록 화면과 같은 규칙으로 남은 연차를 넘지 않게 막는다.
struct LogLeaveIntent: AppIntent {
    static let title = LocalizedStringResource("연차 기록", comment: "Siri: log a day of annual leave")
    static let description = IntentDescription(
        LocalizedStringResource("하루 연차나 반차를 기록하고 남은 연차를 알려 줍니다.", comment: "Siri: log leave description")
    )
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication

    @Parameter(title: LocalizedStringResource("날짜", comment: "Siri: the day of leave"),
               requestValueDialog: IntentDialog(LocalizedStringResource("언제 쉬시나요?", comment: "Siri: ask which day to log")))
    var date: Date

    @Parameter(title: LocalizedStringResource("휴가 길이", comment: "Siri: how long the leave is (full day, half day, quarter day)"),
               default: .full)
    var length: LeaveLengthAppEnum

    @Parameter(title: LocalizedStringResource("메모", comment: "Siri: optional note for the leave"))
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$date)에 \(\.$length) 기록") {
            \.$note
        }
    }

    @Dependency private var container: ModelContainer

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<LeaveEntity> & ProvidesDialog {
        let context = container.mainContext
        guard let profile = try? context.fetch(FetchDescriptor<UserProfile>()).first else {
            throw GoldweekIntentError.noProfile
        }
        let calendar = Calendar.app
        let day = calendar.startOfDay(for: date)
        let records = (try? context.fetch(FetchDescriptor<LeaveRecord>())) ?? []
        let record = LeaveRecord(startDate: day, endDate: day, type: .annual,
                                 status: day < calendar.startOfDay(for: .now) ? .used : .planned,
                                 note: note ?? "", length: length.length)
        let used = record.effectiveLeaveDays
        guard used > 0 else { throw GoldweekIntentError.dayOff }
        // 등록 화면(AddLeaveView.addDisabledReason)과 같은 한도 — 그 해의 연차를 넘지 않는다
        if profile.userType != .leisure {
            let available = LeaveUsageCalculator.availableAnnual(on: day, records: records,
                                                                 annualGrant: profile.totalAnnualLeave,
                                                                 startMonth: profile.yearStart)
            guard available >= used else { throw GoldweekIntentError.notEnoughLeave(GoldweekLeaves.days(available)) }
        }
        context.insert(record)
        do {
            try context.save()
        } catch {
            context.delete(record)
            throw error
        }
        let bonuses = ((try? context.fetch(FetchDescriptor<BonusLeave>())) ?? []).filter { !$0.isUsed }
        if BonusLeaveReconciler.reconcile(records: records + [record], bonuses: bonuses) {
            try? context.save()
        }
        UsageReportingService.record(event: "leave_added_siri")
        let remaining = GoldweekLeaves.days(GoldweekLeaves.remaining(records + [record], profile))
        let when = day.formatted(.dateTime.month().day().weekday())
        return .result(value: LeaveEntity(record),
                       dialog: IntentDialog(LocalizedStringResource("\(when) 휴가를 기록했어요. 올해 연차가 \(remaining)일 남았어요.", comment: "Siri: leave logged. Arguments: date, remaining days")))
    }
}

struct GoldweekShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NextBreakPlanIntent(),
            phrases: [
                "Help me plan my next break with \(.applicationName)",
                "Plan my next long weekend in \(.applicationName)",
                "How much leave for the next break in \(.applicationName)",
                "Next long break in \(.applicationName)"
            ],
            shortTitle: "Next Break Plan",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: LogLeaveIntent(),
            phrases: [
                "Add a day of leave to \(.applicationName)",
                "Log \(\.$length) in \(.applicationName)",
                "Log a day off in \(.applicationName)",
                "Take a day off in \(.applicationName)"
            ],
            shortTitle: "Log Leave",
            systemImageName: "calendar.badge.plus"
        )
        AppShortcut(
            intent: RemainingLeaveIntent(),
            phrases: [
                "How many days of leave are left in \(.applicationName)",
                "How much leave do I have left in \(.applicationName)",
                "\(.applicationName) remaining leave"
            ],
            shortTitle: "Remaining Leave",
            systemImageName: "calendar.badge.clock"
        )
        AppShortcut(
            intent: NextHolidayIntent(),
            phrases: [
                "What’s the next holiday in \(.applicationName)",
                "Next holiday in \(.applicationName)",
                "When is the next holiday with \(.applicationName)"
            ],
            shortTitle: "Next Holiday",
            systemImageName: "sun.max"
        )
    }
}
