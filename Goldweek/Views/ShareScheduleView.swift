//
//  ShareScheduleView.swift
//  Goldweek
//
//  일정 공유 관리 화면
//  - 내 일정 공유 시작/중지, 초대 링크 보내기, 참여자 확인
//  - 공유받은 일정 목록 표시 및 나가기
//

import SwiftUI
import SwiftData
import CloudKit
import GoldweekCore

// MARK: - CKShare 공유 시트용 Transferable
struct ScheduleSharePayload: Transferable {
    let share: CKShare
    let container: CKContainer

    static var transferRepresentation: some TransferRepresentation {
        CKShareTransferRepresentation { payload in
            .existing(payload.share, container: payload.container)
        }
    }
}

struct ShareScheduleView: View {
    @Bindable var profile: UserProfile
    @Query(sort: \LeaveRecord.startDate) private var leaveRecords: [LeaveRecord]

    @State private var service = ShareSyncService.shared
    @State private var errorMessage = ""
    @State private var showingError = false
    @State private var showingStopConfirm = false
    @State private var leavingSchedule: SharedSchedule?

    var body: some View {
        Form {
            if !service.accountAvailable {
                Section {
                    Label(Strings.shareICloudRequired, systemImage: "exclamationmark.icloud")
                        .foregroundStyle(.orange)
                        .font(.body)
                }
            }

            // MARK: 내 일정 공유
            Section {
                if service.isSharingActive {
                    HStack {
                        Image(systemName: "checkmark.icloud.fill")
                            .foregroundStyle(.green)
                        Text(Strings.shareStatusActive)
                        Spacer()
                        Text(Strings.shareParticipants(service.participantNames.count))
                            .foregroundStyle(.secondary)
                            .font(.body)
                    }

                    if service.participantNames.isEmpty {
                        Text(Strings.shareNoParticipants)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(service.participantNames, id: \.self) { name in
                            Label(name, systemImage: "person.fill")
                                .font(.body)
                        }
                    }

                    if let share = service.myShare {
                        ShareLink(
                            item: ScheduleSharePayload(
                                share: share,
                                container: CKContainer(identifier: ShareSyncService.containerIdentifier)
                            ),
                            preview: SharePreview(Strings.shareCKTitle(profile.name))
                        ) {
                            Label(Strings.shareInviteLink, systemImage: "envelope")
                        }
                    }

                    Button {
                        Task {
                            await service.mirrorMySchedule(
                                profile: ProfileSnapshot(profile: profile),
                                leaves: leaveRecords.map(LeaveSnapshot.init)
                            )
                            await service.refreshMyShareState()
                        }
                    } label: {
                        HStack {
                            Label(Strings.shareSyncNow, systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if service.isWorking {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(service.isWorking)

                    Button(role: .destructive) {
                        showingStopConfirm = true
                    } label: {
                        Label(Strings.shareStop, systemImage: "xmark.icloud")
                    }
                    .disabled(service.isWorking)
                } else {
                    Button {
                        startSharing()
                    } label: {
                        HStack {
                            Label(Strings.shareStartButton, systemImage: "person.2.badge.plus")
                            Spacer()
                            if service.isWorking {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(service.isWorking || !service.accountAvailable)
                }
            } header: {
                Text(Strings.shareMySection)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Strings.shareFooterPrivacy)
                    if let last = service.lastSyncDate {
                        Text(Strings.shareLastSync(last.appFormatted(time: .short)))
                    }
                }
            }

            // MARK: 공유받은 일정
            Section(Strings.shareReceivedSection) {
                if service.sharedSchedules.isEmpty {
                    Text(Strings.shareReceivedEmpty)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(service.sharedSchedules) { schedule in
                        SharedScheduleRow(schedule: schedule)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    leavingSchedule = schedule
                                } label: {
                                    Label(Strings.shareLeaveButton, systemImage: "rectangle.portrait.and.arrow.forward")
                                }
                            }
                    }
                }
            }
        }
        .navigationTitle(Strings.shareScheduleTitle)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await service.updateAccountStatus()
            await service.refreshMyShareState()
            await service.refreshSharedSchedules()
        }
        .task {
            await service.onAppActive(
                profile: ProfileSnapshot(profile: profile),
                leaves: leaveRecords.map(LeaveSnapshot.init)
            )
        }
        .alert(Strings.shareStopConfirmTitle, isPresented: $showingStopConfirm) {
            Button(Strings.cancel, role: .cancel) { }
            Button(Strings.shareStop, role: .destructive) {
                Task {
                    do {
                        try await service.stopSharing()
                    } catch {
                        presentError(error)
                    }
                }
            }
        } message: {
            Text(Strings.shareStopConfirmMessage)
        }
        .alert(
            Strings.shareLeaveButton,
            isPresented: Binding(
                get: { leavingSchedule != nil },
                set: { if !$0 { leavingSchedule = nil } }
            )
        ) {
            Button(Strings.cancel, role: .cancel) { leavingSchedule = nil }
            Button(Strings.shareLeaveButton, role: .destructive) {
                if let schedule = leavingSchedule {
                    Task { await service.leaveSharedSchedule(schedule) }
                }
                leavingSchedule = nil
            }
        } message: {
            Text(Strings.shareLeaveConfirmMessage(leavingSchedule?.ownerName ?? ""))
        }
        .alert(Strings.shareErrorTitle, isPresented: $showingError) {
            Button(Strings.confirm, role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private func startSharing() {
        Task {
            do {
                _ = try await service.startSharing(
                    profile: ProfileSnapshot(profile: profile),
                    leaves: leaveRecords.map(LeaveSnapshot.init)
                )
            } catch {
                presentError(error)
            }
        }
    }

    private func presentError(_ error: Error) {
        errorMessage = Strings.shareErrorGeneric(error.localizedDescription)
        showingError = true
    }
}

// MARK: - 공유받은 일정 행 — 누구의 일정인지만. 휴가 목록은 가족 탭이 보여 준다
struct SharedScheduleRow: View {
    let schedule: SharedSchedule

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.fill")
                .font(.title2)
                .foregroundStyle(.blue)
                .voDecorative()
            Text(schedule.ownerName)
                .font(.body.weight(.medium))
        }
    }
}
