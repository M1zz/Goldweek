//
//  PreferencesView.swift
//  Goldweek
//
//  휴가 선호도 설정 화면
//

import SwiftUI
import SwiftData
import GoldweekCore

/// 설정 ▸ 휴가 스타일 화면에 바로 놓이는 묶음들 — 고르는 즉시 프로필에 적힌다.
struct PreferencesSections: View {
    @Bindable var profile: UserProfile
    @Environment(\.modelContext) private var modelContext

    /// 고르자마자 저장한다 — 자동 저장을 기다리다 앱이 꺼지면 고른 것이 사라진다.
    private func choose(_ change: () -> Void) {
        change()
        do { try modelContext.save() } catch { print("휴가 스타일 저장 실패: \(error)") }
    }

    private func saved(_ key: ReferenceWritableKeyPath<UserProfile, Bool>) -> Binding<Bool> {
        Binding { profile[keyPath: key] } set: { on in choose { profile[keyPath: key] = on } }
    }

    var body: some View {
        Section {
            Toggle(Strings.useBridgeDays, isOn: saved(\.preferLongWeekend))
            Toggle(Strings.preferConsecutive, isOn: saved(\.preferConsecutive))
            Toggle(Strings.avoidPeakSeason, isOn: saved(\.avoidPeakSeason))
        }

        // 선호 휴가 길이
        Section(Strings.preferredDurationSection) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                ForEach(PreferredDuration.allCases) { duration in
                    DurationButton(
                        duration: duration,
                        isSelected: profile.preferredDuration == duration
                    ) {
                        choose { profile.preferredDuration = duration }
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .padding(.vertical, 8)
        }

        // 선호 계절
        Section(Strings.preferredSeasonSection) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                ForEach(Season.allCases) { season in
                    SeasonButton(
                        season: season,
                        isSelected: profile.preferredSeasons.contains(season)
                    ) {
                        toggleSeason(season)
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .padding(.vertical, 8)
        }
    }

    private func toggleSeason(_ season: Season) {
        var seasons = Set(profile.preferredSeasons)
        if seasons.contains(season) {
            seasons.remove(season)
        } else {
            seasons.insert(season)
        }
        choose { profile.preferredSeasons = Season.allCases.filter { seasons.contains($0) } }
    }
}

// MARK: - 버튼 컴포넌트들
struct DurationButton: View {
    let duration: PreferredDuration
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(duration.icon)
                    .font(.title)
                    .voDecorative()
                Text(Strings.durationName(duration))
                    .font(.body)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
            .foregroundStyle(isSelected ? AppTheme.Colors.onBrand : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .voButton(Strings.durationName(duration))
        .voSelected(isSelected)
    }
}

struct SeasonButton: View {
    let season: Season
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(season.icon)
                    .font(.title2)
                    .voDecorative()
                Text(Strings.seasonName(season))
                    .font(.body)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
            .foregroundStyle(isSelected ? AppTheme.Colors.onBrand : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .voButton(Strings.seasonName(season))
        .voSelected(isSelected)
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try! ModelContainer(for: UserProfile.self, configurations: config)

    let profile = UserProfile(name: "홍길동", yearStartMonth: 1, totalAnnualLeave: 15)
    container.mainContext.insert(profile)

    return Form { PreferencesSections(profile: profile) }
        .modelContainer(container)
}
