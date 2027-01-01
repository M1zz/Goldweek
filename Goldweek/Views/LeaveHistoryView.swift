//
//  LeaveHistoryView.swift
//  Goldweek
//
//  과거 휴가 사용 내역 리스트
//

import SwiftUI
import LeeoKit
import SwiftData
import GoldweekCore

struct LeaveHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LeaveRecord.startDate, order: .reverse) private var allRecords: [LeaveRecord]
    @Query private var profiles: [UserProfile]
    @Query private var allBonusLeaves: [BonusLeave]
    /// 홈 카드와 같은 설정을 본다 — 이 값이 다르면 같은 "사용 완료"가 화면마다 달라진다.
    @AppStorage("includeBonusInStatus") private var includeBonusInStatus: Bool = true

    @State private var selectedYear: Int
    @State private var selectedStatus: LeaveStatus?
    @State private var selectedType: LeaveType?
    /// 상태 · 종류 필터를 펼쳤는지 — 기본은 접어서 기록이 먼저 보이게
    @State private var showingFilters = false
    @State private var showingDeleteAlert = false
    @State private var recordToDelete: LeaveRecord?
    @State private var recordToEdit: LeaveRecord?
    @State private var showingDeleteError = false

    private let calendar = Calendar.app
    private let initYearStart: YearStart

    private var profile: UserProfile? { profiles.first }

    private var yearStartMonth: YearStart { profile?.yearStart ?? initYearStart }

    init(yearStart: YearStart = 1) {
        self.initYearStart = yearStart
        _selectedYear = State(initialValue: LeaveUsageCalculator.fiscalYear(for: Date(), startMonth: yearStart))
    }

    // 회계연도 시작일 (연차 기준일)
    private func fiscalYearStart(for year: Int) -> Date {
        LeaveUsageCalculator.fiscalYearStart(year: year, startMonth: yearStartMonth, calendar: calendar)
    }

    // 회계연도 종료일
    private func fiscalYearEnd(for year: Int) -> Date {
        LeaveUsageCalculator.fiscalYearEnd(year: year, startMonth: yearStartMonth, calendar: calendar)
    }

    // 날짜가 속한 회계연도
    private func fiscalYear(for date: Date) -> Int {
        LeaveUsageCalculator.fiscalYear(for: date, startMonth: yearStartMonth, calendar: calendar)
    }

    // 필터링된 기록 (회계연도 기준)
    var filteredRecords: [LeaveRecord] {
        let start = fiscalYearStart(for: selectedYear)
        let end = fiscalYearEnd(for: selectedYear)
        return allRecords.filter { record in
            let inYear = record.startDate >= start && record.startDate <= end

            let statusMatch: Bool
            if let status = selectedStatus {
                statusMatch = record.status == status
            } else {
                statusMatch = true
            }

            let typeMatch: Bool
            if let type = selectedType {
                typeMatch = record.type == type
            } else {
                typeMatch = true
            }

            return inYear && statusMatch && typeMatch
        }
    }

    /// 연도별 통계 — 계산은 `LeaveUsageCalculator` 한 곳에서만 한다.
    /// (예전엔 여기서 따로 세느라 홈 카드와 "사용 완료" 숫자가 어긋났다)
    var yearStats: LeaveUsageCalculator.Summary {
        LeaveUsageCalculator.summary(records: allRecords,
                                     bonuses: allBonusLeaves,
                                     year: selectedYear,
                                     startMonth: yearStartMonth,
                                     calendar: calendar)
    }

    // 월별 그룹화
    var groupedRecords: [(month: Int, records: [LeaveRecord])] {
        let grouped = Dictionary(grouping: filteredRecords) { record in
            calendar.component(.month, from: record.startDate)
        }
        return grouped.map { (month: $0.key, records: $0.value) }
            .sorted { $0.month > $1.month }
    }

    // 사용 가능한 연도 목록 (회계연도 기준)
    var availableYears: [Int] {
        let years = Set(allRecords.map { fiscalYear(for: $0.startDate) })
        let currentFiscal = fiscalYear(for: Date())
        return Array(years.union([currentFiscal, currentFiscal - 1])).sorted(by: >)
    }

    var body: some View {
        // 현황의 NavigationStack 에 올라오는 상세 페이지 — 자체 스택 · 닫기 버튼 없음
        VStack(spacing: 0) {
            // 연도 및 필터 선택
            filterSection

            // 연간 통계 요약
            statsSection

            // 기록 리스트
            if filteredRecords.isEmpty {
                emptyView
            } else {
                recordsList
            }
        }
        // 피사계 심도: 기록을 고치는 시트가 뜬 동안 목록이 뒤로 물러난다
        .leeoDepth(recordToEdit != nil)
        .navigationTitle(Strings.navTitleLeaveHistory)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // 진입 시 현재 회계연도에 기록이 없고 다른 연도엔 있으면 자동 전환
            if filteredRecords.isEmpty && !allRecords.isEmpty {
                if let mostRecentYearWithData = allRecords
                    .map({ fiscalYear(for: $0.startDate) })
                    .max(), mostRecentYearWithData != selectedYear {
                    selectedYear = mostRecentYearWithData
                }
            }
        }
        .alert(Strings.deleteLeave, isPresented: $showingDeleteAlert) {
            Button(Strings.cancel, role: .cancel) { }
            Button(Strings.delete, role: .destructive) {
                if let record = recordToDelete {
                    deleteRecord(record)
                }
            }
        } message: {
            Text(Strings.deleteLeaveConfirm)
        }
        .alert(Strings.alert, isPresented: $showingDeleteError) {
            Button(Strings.confirm, role: .cancel) { }
        } message: {
            Text(Strings.deleteFailed)
        }
        .onAppear {
            repairBonusLeaveUsage()
        }
    }

    // MARK: - 필터 섹션
    /// 고른 상태 · 종류 필터 수
    private var activeFilterCount: Int {
        (selectedStatus == nil ? 0 : 1) + (selectedType == nil ? 0 : 1)
    }

    private var filterSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                // 연도 선택
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(availableYears, id: \.self) { year in
                            Button {
                                withAnimation { selectedYear = year }
                            } label: {
                                Text(verbatim: Strings.yearLabel(year))
                                    .font(.body.weight(selectedYear == year ? .semibold : .regular))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(selectedYear == year ? Color.accentColor : Color(.systemGray6))
                                    .foregroundStyle(selectedYear == year ? AppTheme.Colors.onBrand : .primary)
                                    .clipShape(Capsule())
                            }
                            .voButton(Strings.yearLabel(year))
                            .voSelected(selectedYear == year)
                        }
                    }
                    .padding(.horizontal)
                }

                // 상태 · 종류 필터 펼치기 — 고른 게 있으면 채운 아이콘에 개수
                Button {
                    withAnimation(.snappy) { showingFilters.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: activeFilterCount > 0
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease.circle")
                        if activeFilterCount > 0 {
                            Text(verbatim: "\(activeFilterCount)")
                                .font(.body.weight(.semibold))
                        }
                        Image(systemName: "chevron.down")
                            .font(.body.weight(.semibold))
                            .rotationEffect(.degrees(showingFilters ? 180 : 0))
                    }
                    .font(.title3)
                    .foregroundStyle(activeFilterCount > 0 ? Color.accentColor : .secondary)
                    .padding(.vertical, 6)
                    .padding(.trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .voButton(Strings.historyFilter)
                .accessibilityValue(Text(showingFilters ? Strings.historyFilterExpanded : Strings.historyFilterCollapsed))
            }

            if showingFilters {
                // 상태 필터
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: Strings.all,
                            isSelected: selectedStatus == nil,
                            color: .gray
                        ) {
                            withAnimation { selectedStatus = nil }
                        }

                        ForEach(LeaveStatus.allCases) { status in
                            FilterChip(
                                title: Strings.leaveStatusName(status),
                                isSelected: selectedStatus == status,
                                color: statusColor(status)
                            ) {
                                withAnimation {
                                    selectedStatus = selectedStatus == status ? nil : status
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                // 유형 필터
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: Strings.allTypes,
                            isSelected: selectedType == nil,
                            color: .gray
                        ) {
                            withAnimation { selectedType = nil }
                        }

                        ForEach(LeaveType.allCases) { type in
                            FilterChip(
                                title: Strings.leaveTypeName(type),
                                isSelected: selectedType == type,
                                color: typeColor(type)
                            ) {
                                withAnimation {
                                    selectedType = selectedType == type ? nil : type
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            } else if activeFilterCount > 0 {
                // 접혀 있을 땐 고른 것만 — 눌러서 풀기
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let status = selectedStatus {
                            activeFilterChip(Strings.leaveStatusName(status), color: statusColor(status)) {
                                withAnimation { selectedStatus = nil }
                            }
                        }
                        if let type = selectedType {
                            activeFilterChip(Strings.leaveTypeName(type), color: typeColor(type)) {
                                withAnimation { selectedType = nil }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }

    /// 접힌 상태에서 보이는 고른 필터 — 누르면 푼다
    private func activeFilterChip(_ title: String, color: Color, clear: @escaping () -> Void) -> some View {
        Button(action: clear) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "xmark")
                    .voDecorative()
            }
            .font(.body.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .voButton(Strings.historyFilterClear(title))
    }

    // MARK: - 통계 섹션
    private var statsSection: some View {
        VStack(spacing: 12) {
        HStack(spacing: 16) {
            StatCard(
                title: Strings.statUsed,
                value: Strings.dayCount(yearStats.used(includingBonus: includeBonusInStatus)),
                count: yearStats.annualUsedCount,
                color: AppTheme.Colors.leaf
            )

            StatCard(
                title: Strings.statPlanned,
                value: Strings.dayCount(yearStats.annualPlanned),
                count: yearStats.annualPlannedCount,
                color: .blue
            )
        }

        // 종류별 합계 — 휴가 종류마다 쓴 날·시간, 연간 한도가 있으면 남은 양
        NavigationLink {
            LeaveKindStatsView(year: selectedYear, startMonth: yearStartMonth)
        } label: {
            HStack {
                Label(Strings.statsByKindTitle, systemImage: "chart.bar.doc.horizontal")
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.body)
                    .foregroundStyle(.tertiary)
                    .voDecorative()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - 기록 리스트
    private var recordsList: some View {
        List {
            ForEach(groupedRecords, id: \.month) { group in
                Section {
                    ForEach(group.records) { record in
                        HistoryRecordRow(record: record)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                recordToEdit = record
                                HapticFeedback.selection()
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityHint(Text(Strings.editLeaveHint))
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    recordToDelete = record
                                    showingDeleteAlert = true
                                } label: {
                                    Label(Strings.delete, systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    Text(Strings.monthLabel(group.month))
                        .font(.headline)
                }
            }
        }
        .listStyle(.insetGrouped)
        .sheet(item: $recordToEdit) { record in
            EditLeaveSheet(record: record, profile: profile, onSave: {
                recordToEdit = nil
            })
        }
    }

    // MARK: - 빈 상태 뷰
    private var emptyView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(.largeTitle))
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .voDecorative()

            Text(Strings.noLeaveForYear(selectedYear))
                .font(.headline)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .padding()
    }

    // MARK: - Actions
    private func deleteRecord(_ record: LeaveRecord) {
        logInfo("Leave record deleted - \(record.startDate) ~ \(record.endDate)", category: .data)

        // 보너스 연차 레코드 삭제 시 usedDays 복원
        // 취소된 기록은 보너스를 쓰지 않았으니 되돌릴 것도 없다
        if record.status != .cancelled, let bonusId = record.bonusLeaveId,
           let bonus = allBonusLeaves.first(where: { $0.id == bonusId }) {
            let days = record.effectiveLeaveDays
            bonus.usedDays = max(0, bonus.usedDays - days)
            if bonus.isUsed && bonus.remainingDays > 0 {
                bonus.isUsed = false
            }
        }

        UsageReportingService.record(event: "leave_deleted:\(record.type.rawValue)")
        modelContext.delete(record)
        do {
            try modelContext.save()
            HapticFeedback.success()
            A11yAnnounce.post(Strings.a11yLeaveDeleted)
        } catch {
            logError("Failed to delete leave record: \(error.localizedDescription)", category: .data)
            HapticFeedback.error()
            showingDeleteError = true
        }
    }

    /// 과거 기록 길이 보정 + 휴가 사용 내역 기준 보너스 사용량 재산정 (미연결 특별휴가 자동 연결 포함)
    private func repairBonusLeaveUsage() {
        var changed = LeaveRecordMaintenance.backfillLengths(records: allRecords)
        if BonusLeaveReconciler.reconcile(records: allRecords, bonuses: allBonusLeaves) { changed = true }
        if changed { try? modelContext.save() }
    }

    // MARK: - Helpers
    private func statusColor(_ status: LeaveStatus) -> Color {
        switch status {
        case .planned: return .blue
        case .used: return AppTheme.Colors.leaf
        case .cancelled: return .gray
        }
    }

    private func typeColor(_ type: LeaveType) -> Color {
        switch type {
        case .annual: return .blue
        case .half: return .cyan
        case .quarter: return .teal
        case .compensatory: return AppTheme.Colors.ember
        case .official: return .purple
        case .sick: return .red
        case .special: return AppTheme.Colors.crown
        case .businessTrip: return .brown
        }
    }
}

// MARK: - 연간 통계 구조체
// MARK: - 필터 칩
struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? color.opacity(0.2) : Color(.systemGray6))
                .foregroundStyle(isSelected ? color : .secondary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(isSelected ? color : Color.clear, lineWidth: 1)
                )
        }
        .voButton(title)
        .voSelected(isSelected)
    }
}

// MARK: - 통계 카드
struct StatCard: View {
    let title: String
    let value: String
    let count: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.body)
                .lineLimit(1)
                .minimumScaleFactor(0.5)  // 가장 큰 글자에서 '사용…' 으로 잘리지 않게
                .foregroundStyle(AppTheme.Colors.inkSoft)

            Text(value)
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(color)
                .leeoRolling(value)

            Text(Strings.casesCount(count))
                .font(.body)
                .foregroundStyle(AppTheme.Colors.inkSoft)
                .leeoRolling(count)
        }
        .fixedSize(horizontal: false, vertical: true)  // 높이에 눌려 글자가 더 줄지 않게, 폭이 모자랄 때만 줄인다
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .voCard("\(title), \(value), \(Strings.casesCount(count))")
    }
}

// MARK: - 휴가 기록 행
struct HistoryRecordRow: View {
    let record: LeaveRecord

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = Strings.dateRangeFormat
        formatter.locale = Locale(identifier: Strings.localeIdentifier)
        return formatter
    }

    var body: some View {
        HStack(spacing: 12) {
            // 상태 아이콘
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 44, height: 44)

                Image(systemName: record.type.icon)
                    .font(.system(.body))
                    .foregroundStyle(statusColor)
                    .voDecorative()
            }

            // 정보
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if record.customTypeId != nil {
                        Circle()
                            .fill(record.displayColor)
                            .frame(width: 10, height: 10)
                            .voDecorative()
                    }
                    Text(record.displayTypeName)
                        .font(.body.weight(.semibold))

                    if record.length != .full {
                        Text(record.lengthLabel)
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppTheme.Colors.brand.opacity(0.15))
                            .foregroundStyle(AppTheme.Colors.brand)
                            .clipShape(Capsule())
                    }

                    Spacer()

                    StatusBadge(status: record.status)
                }

                HStack {
                    Text(dateString)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)

                    Text("\(Strings.dayCount(record.effectiveLeaveDays))")
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                }

                if !record.note.isEmpty {
                    // 메모는 길게 쓸 수 있다 — 목록에서는 세 줄까지, 전체는 편집 화면에서
                    Text(record.note)
                        .font(.body)
                        .foregroundStyle(AppTheme.Colors.inkSoft)
                        .lineLimit(3)
                        .truncationMode(.tail)
                }
            }

            // 추천 배지
            if record.isRecommended {
                Image(systemName: "sparkles")
                    .font(.body)
                    .foregroundStyle(AppTheme.Colors.ember)
                    .voDecorative()
            }
        }
        .padding(.vertical, 4)
        .voCard(accessibilityText, hint: Strings.editLeaveHint)
    }

    private var accessibilityText: String {
        var parts = [
            record.length != .full
                ? "\(record.displayTypeName) \(record.lengthLabel)"
                : record.displayTypeName,
            Strings.leaveStatusName(record.status),
            dateString,
            "\(Strings.dayCount(record.effectiveLeaveDays))"
        ]
        if record.isRecommended { parts.append(Strings.recommendedMark) }
        if !record.note.isEmpty { parts.append(record.note) }
        return parts.joined(separator: ", ")
    }

    private var dateString: String {
        if record.daysCount == 1 {
            return dateFormatter.string(from: record.startDate)
        } else {
            return "\(dateFormatter.string(from: record.startDate)) ~ \(dateFormatter.string(from: record.endDate))"
        }
    }

    private var statusColor: Color {
        switch record.status {
        case .planned: return .blue
        case .used: return AppTheme.Colors.leaf
        case .cancelled: return .gray
        }
    }
}

// MARK: - 상태 배지
struct StatusBadge: View {
    let status: LeaveStatus

    var body: some View {
        Text(Strings.leaveStatusName(status))
            .font(.body.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.5)  // 'Plann-ed' 로 꺾이지 않게
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    private var color: Color {
        switch status {
        case .planned: return .blue
        case .used: return AppTheme.Colors.leaf
        case .cancelled: return .gray
        }
    }
}

// MARK: - 연차 수정 시트
struct EditLeaveSheet: View {
    @Bindable var record: LeaveRecord
    var profile: UserProfile?
    let onSave: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allLeaveRecords: [LeaveRecord]
    @Query private var allBonusLeaves: [BonusLeave]

    @State private var startDate: Date
    @State private var endDate: Date
    @State private var leaveType: LeaveType
    /// 고른 종류 — 직접 만든 종류(ROL 등)도 고를 수 있다. leaveType 은 그 종류의 차감 기준.
    @State private var kindRef: LeaveKindRef
    @Query(sort: \CustomLeaveType.createdAt) private var customLeaveTypes: [CustomLeaveType]
    @State private var length: LeaveLength
    /// 시간 단위 휴가의 길이(분)
    @State private var durationMinutes: Int
    @State private var leaveStatus: LeaveStatus
    @State private var note: String
    /// 쉬려고 쓴 휴가인지 — 직접 고른 값만 (nil 이면 종류·길이의 기본값)
    @State private var isRestChoice: Bool?
    @State private var showingAlert = false
    @State private var alertMessage = ""

    private let calendar = Calendar.app

    init(record: LeaveRecord, profile: UserProfile?, onSave: @escaping () -> Void) {
        self.record = record
        self.profile = profile
        self.onSave = onSave
        _startDate = State(initialValue: record.startDate)
        _endDate = State(initialValue: record.endDate)
        _leaveType = State(initialValue: record.category)
        _kindRef = State(initialValue: record.customTypeId.map { LeaveKindRef.custom($0) } ?? .builtIn(record.category))
        _length = State(initialValue: record.length)
        _durationMinutes = State(initialValue: record.durationMinutes ?? 120)
        _leaveStatus = State(initialValue: record.status)
        _note = State(initialValue: record.note)
        _isRestChoice = State(initialValue: record.isRestRaw)
    }

    var originalLeaveDays: Double {
        record.effectiveLeaveDays
    }

    var newLeaveDays: Double {
        if length == .hours { return LeaveLength.days(forMinutes: durationMinutes, on: startDate) }
        if length != .full { return length.fraction }
        // 일괄 입력 요약 기록은 달력 일수, 그 외엔 쉬는 날을 뺀 평일 수 (effectiveLeaveDays 와 같은 기준)
        if record.isBulkSummary {
            let days = calendar.dateComponents([.day], from: startDate, to: endDate).day ?? 0
            return Double(max(days + 1, 1))
        }
        return Double(DayOffCalendar.shared.workdays(from: startDate, to: endDate))
    }

    var leaveDaysDifference: Double {
        let originalDeductsFromAnnual = record.deductsFromAnnualLeave
        let newDeductsFromAnnual = leaveType.deductsFromAnnual && record.bonusLeaveId == nil
        if !newDeductsFromAnnual && !originalDeductsFromAnnual {
            return 0
        }
        let originalDeduction = originalDeductsFromAnnual ? originalLeaveDays : 0
        let newDeduction = newDeductsFromAnnual ? newLeaveDays : 0
        return newDeduction - originalDeduction
    }

    /// 고친 시작일이 속한 해의 연차 기준 (내년 휴가는 내년 연차, 넘어온 연차 포함)
    var availableForEdit: Double {
        guard let profile = profile else { return 0 }
        return LeaveUsageCalculator.availableAnnual(on: startDate, records: allLeaveRecords,
                                                    annualGrant: profile.totalAnnualLeave,
                                                    startMonth: profile.yearStart, excluding: record.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                // 휴가 종류 (카테고리)
                Section {
                    Picker(Strings.leaveCategorySectionHeader, selection: $kindRef) {
                        ForEach(LeaveStyleStore.shared.orderedKinds(custom: customLeaveTypes)) { ref in
                            switch ref {
                            case .builtIn(let type):
                                Label(Strings.leaveTypeName(type), systemImage: type.icon)
                                    .tag(ref)
                            case .custom(let id):
                                if let kind = customLeaveTypes.first(where: { $0.id == id }) {
                                    Label {
                                        Text(kind.name)
                                    } icon: {
                                        Image(systemName: "circle.fill").foregroundStyle(kind.color)
                                    }
                                    .tag(ref)
                                }
                            }
                        }
                    }
                    .onChange(of: kindRef) { _, ref in
                        switch ref {
                        case .builtIn(let type): leaveType = type
                        case .custom(let id): leaveType = customLeaveTypes.first { $0.id == id }?.baseType ?? leaveType
                        }
                    }
                }

                // 사용 길이
                Section(Strings.leaveLengthSectionHeader) {
                    Picker(Strings.leaveLengthSectionHeader, selection: $length) {
                        // 시간 단위를 안 쓰면 숨긴다 — 이미 시간으로 넣은 기록은 그대로 보인다
                        ForEach(LeaveLength.allCases.filter { $0 != .hours || LeaveLength.usesHourlyLeave || record.length == .hours }) { len in
                            Text(Strings.leaveLengthName(len)).tag(len)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // 상태
                Section(Strings.statusSection) {
                    Picker(Strings.statusSection, selection: $leaveStatus) {
                        ForEach(LeaveStatus.allCases) { status in
                            Text(Strings.leaveStatusName(status)).tag(status)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // 날짜 선택
                Section {
                    DatePicker(Strings.startDate, selection: $startDate, displayedComponents: .date)

                    if length == .full {
                        DatePicker(Strings.endDate, selection: $endDate, in: startDate..., displayedComponents: .date)
                    }

                    if length == .hours {
                        Stepper(value: Binding(get: { durationMinutes / 60 },
                                               set: { durationMinutes = max(5, $0 * 60 + durationMinutes % 60) }),
                                in: 0...(record.isBulkSummary ? 3000 : 12)) {
                            HStack {
                                Text(Strings.leaveHoursLabel)
                                Spacer()
                                Text("\(durationMinutes / 60)").monospacedDigit().foregroundStyle(AppTheme.Colors.inkSoft)
                            }
                        }
                        Stepper(value: Binding(get: { durationMinutes % 60 },
                                               set: { durationMinutes = max(5, (durationMinutes / 60) * 60 + $0) }),
                                in: 0...55, step: 5) {
                            HStack {
                                Text(Strings.leaveMinutesLabel)
                                Spacer()
                                Text("\(durationMinutes % 60)").monospacedDigit().foregroundStyle(AppTheme.Colors.inkSoft)
                            }
                        }
                    }

                    HStack {
                        Text(Strings.daysUsed)
                        Spacer()
                        Text("\(formatLeave(newLeaveDays))\(Strings.dayUnit(newLeaveDays))")
                            .foregroundStyle(.blue)
                            .fontWeight(.semibold)
                    }

                    if leaveDaysDifference != 0 {
                        HStack {
                            Image(systemName: leaveDaysDifference > 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                                .foregroundStyle(leaveDaysDifference > 0 ? .red : AppTheme.Colors.leaf)
                            Text(leaveDaysDifference > 0
                                 ? Strings.additionalLeaveUsed(formatLeave(leaveDaysDifference))
                                 : Strings.leaveRestored(formatLeave(abs(leaveDaysDifference))))
                                .font(.body)
                                .foregroundStyle(leaveDaysDifference > 0 ? .red : AppTheme.Colors.leaf)
                        }
                    }
                }

                // 쉬려고 쓴 휴가인지 — 휴식 알림의 "마지막 휴식" 에 쓰인다
                Section {
                    Toggle(Strings.leaveIsRestToggle, isOn: Binding(
                        get: { isRestChoice ?? LeaveRecord.defaultIsRest(category: leaveType, length: length) },
                        set: { isRestChoice = $0 }))
                } footer: {
                    Text(Strings.leaveIsRestFooter)
                }

                // 메모
                Section(Strings.memo) {
                    TextField(Strings.leavePurpose, text: $note)
                }

                // 일정 미리보기
                Section(Strings.schedulePreview) {
                    RecommendationDatePreview(
                        startDate: startDate,
                        endDate: length != .full ? startDate : endDate,
                        country: profile?.country ?? .korea
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                // 휴가 일정에 맞는 액티비티/여행 추천
                // .used 상태(과거)면 의미 없으므로 숨김, 보너스/병가/공가 등 비차감 유형도 숨김
                if leaveStatus == .planned, leaveType.deductsFromAnnual, let profile = profile {
                    Section {
                        LeaveActivityRecommendations(
                            leave: record,
                            originCountry: profile.country
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .onAppear {
                // 지운 종류에 연결된 기록은 기본 종류로 보여 준다
                if case .custom(let id) = kindRef, !customLeaveTypes.contains(where: { $0.id == id }) {
                    kindRef = .builtIn(record.category)
                }
            }
            .navigationTitle(Strings.navTitleEditLeave)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.save) { saveChanges() }
                }
            }
            .onChange(of: length) { _, newValue in
                if newValue != .full {
                    endDate = startDate
                }
            }
            .alert(Strings.alert, isPresented: $showingAlert) {
                Button(Strings.confirm, role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
        }
    }

    private func saveChanges() {
        // 잔여 연차 검증 (레코드 기반, leisure 모드는 검증 없음, 보너스 연차는 제외)
        let isLeisure = profile?.userType == .leisure
        let newDeductsFromAnnual = leaveType.deductsFromAnnual && record.bonusLeaveId == nil
        if !isLeisure, newDeductsFromAnnual {
            let needed = newLeaveDays
            if needed > availableForEdit {
                alertMessage = Strings.insufficientLeave
                showingAlert = true
                HapticFeedback.error()
                return
            }
        }

        // 기록 업데이트 (records가 source of truth이므로 profile.usedLeave 조정 불필요)
        record.startDate = startDate
        record.endDate = length != .full ? startDate : endDate
        // 직접 만든 종류를 고르면 연결하고, 기본 종류를 고르면 연결을 끊는다 (보너스 차감 기록은 종류 연결 없이)
        switch kindRef {
        case .builtIn: record.customTypeId = nil
        case .custom(let id): record.customTypeId = record.bonusLeaveId == nil ? id : nil
        }
        record.type = leaveType
        record.length = length
        record.durationMinutes = length == .hours ? durationMinutes : nil
        record.status = leaveStatus
        record.note = note
        record.isRestRaw = isRestChoice

        // 보너스 사용량은 기록 기준으로 다시 센다 — 일수 변경뿐 아니라 취소↔예정 전환도 반영된다
        BonusLeaveReconciler.reconcile(records: allLeaveRecords, bonuses: allBonusLeaves)

        do {
            try modelContext.save()
            HapticFeedback.success()
            onSave()
            dismiss()
        } catch {
            alertMessage = Strings.saveFailed
            showingAlert = true
            HapticFeedback.error()
        }
    }
}

#Preview {
    NavigationStack { LeaveHistoryView() }
        .modelContainer(for: [LeaveRecord.self, UserProfile.self], inMemory: true)
}
