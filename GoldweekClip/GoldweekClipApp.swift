//
//  GoldweekClipApp.swift
//  GoldweekClip
//
//  친구가 보낸 링크를 누르면 앱 없이 열린다 — 친구의 연휴를 달력으로 보고,
//  일하는 요일만 골라 "나라면 연차가 며칠 들까?" 를 바로 셈한다 (→ BreakInviteView.swift · ClipInvite.swift).
//  받은 연휴는 담아 두었다가 앱을 받으면 그대로 뜬다.
//

import StoreKit
import SwiftUI

@main
struct GoldweekClipApp: App {
    @State private var invite: ClipInvite?

    var body: some Scene {
        WindowGroup {
            ClipView(invite: invite)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { open($0.webpageURL) }
                .onOpenURL { open($0) }
                #if DEBUG
                // 시뮬레이터에서 `simctl launch` 로 띄울 때는 링크가 실행 환경 변수로만 온다 (Xcode 의 _XCAppClipURL 과 같은 이름)
                .onAppear { if invite == nil { open(ProcessInfo.processInfo.environment["_XCAppClipURL"].flatMap(URL.init(string:))) } }
                #endif
        }
    }

    private func open(_ url: URL?) {
        guard let found = ClipInvite(url: url) else { return }
        invite = found
        found.keepForApp()
    }
}

struct ClipView: View {
    let invite: ClipInvite?
    @State private var showsStore = false

    var body: some View {
        ScrollView {
            Group {
                if let invite {
                    BreakInviteView(invite: invite).id(invite.url)
                } else {
                    ContentUnavailableView {
                        Label { Text("받은 연휴가 없어요", tableName: "BreakInvite") } icon: { Image(systemName: "calendar") }
                    } description: {
                        Text("친구가 보낸 링크를 다시 열어 주세요.", tableName: "BreakInvite")
                    }
                    .padding(.top, 80)
                }
            }
            .frame(maxWidth: 520)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Button { showsStore = true } label: {
                Label { Text("앱 받기", tableName: "BreakInvite") } icon: { Image(systemName: "arrow.down.circle.fill") }
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(BreakInviteView.gold)
            .frame(maxWidth: 520)
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
        .appStoreOverlay(isPresented: $showsStore) { SKOverlay.AppClipConfiguration(position: .bottom) }
    }
}
