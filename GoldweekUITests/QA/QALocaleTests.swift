//
//  QALocaleTests.swift
//  GoldweekUITests/QA
//
//  언어마다 주요 화면을 돌며 ① 번역 안 된 글 ② 열리지 않는 화면 · 반응 없는 줄 · 막다른 화면을 잡는다.
//  문구로 찾지 않는다 — 탭은 순서로, 줄은 그림 식별자(chevron.forward 등)로 찾는다.
//  화면마다 스크린샷을 남겨 잘림 · 겹침은 사람이 그림으로 본다.
//

import XCTest

final class QALocaleTests: QATestCase {

    private var findings: [String] = []
    private var lang: QALang = .en
    private var tag: String { lang == .ko ? "ko" : "en" }

    /// 한국어 화면에 그대로 있어도 되는 로마자(상표 · 고유명사 · 단위).
    private let latinAllowed = ["Goldweek", "Pro", "Plus", "iCloud", "MyRealTrip", "App Store", "Apple", "iPhone", "iPad", "Mac",
                                "EULA", "Siri", "USA", "QA", "OK", "Time Machine", "Rainbow of Desire", "Time Blocks",
                                "Tab Bar", "Toolbar", "BackButton", "ID"]

    @MainActor
    func testKorean_mainScreens() throws {
        lang = .ko
        try walk()
    }

    @MainActor
    func testEnglishUS_mainScreens() throws {
        lang = .en
        try walk()
    }

    // MARK: 돌기

    private func walk() throws {
        continueAfterFailure = true
        app = qaLaunchDemo(lang)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "[\(tag)] 첫 화면이 떠야 한다")
        XCTAssertEqual(app.tabBars.firstMatch.buttons.count, 3, "[\(tag)] 탭이 셋이어야 한다")
        settle()
        check("home")

        // 휴가 넣기 (식별자 plus)
        let plus = app.buttons["plus"].firstMatch
        if plus.waitForExistence(timeout: 5) {
            plus.tap()
            sleep(1)
            check("add-sheet")
            closeTopSheet("add-sheet")
        } else {
            findings.append("[\(tag)] 현황에 휴가 넣기(+) 단추가 없다")
        }

        settle()
        // 휴가 내역 (현황에서 > 가 달린 줄)
        let historyRow = app.buttons.containing(.image, identifier: "chevron.forward").firstMatch
        if historyRow.waitForExistence(timeout: 5) {
            historyRow.tap()
            sleep(1)
            check("history")
            // 첫 휴가를 열어 고치기 화면
            let firstLeave = app.buttons.matching(NSPredicate(format: "label CONTAINS '/' AND label CONTAINS '('")).firstMatch
            if firstLeave.exists {
                firstLeave.tap()
                sleep(1)
                check("edit-leave")
                closeTopSheet("edit-leave")
            } else {
                findings.append("[\(tag)] 휴가 내역에 데모 휴가 줄이 없다")
            }
            backToRoot("history")
        } else {
            findings.append("[\(tag)] 현황에 휴가 내역 줄이 없다")
        }

        // 캘린더
        goTab(1)
        sleep(1)
        check("calendar")
        app.swipeUp()
        check("calendar-recs")

        // 설정과 그 아래 화면 전부
        goTab(2)
        sleep(1)
        check("settings")
        revealAll()
        var visited = Set<String>()
        for page in 0..<4 {
            if page > 0 { app.swipeUp(velocity: .slow); sleep(1); check("settings-p\(page + 1)") }
            var i = 0
            while true {
                let rows = app.buttons.containing(.image, identifier: "chevron.forward")
                guard i < rows.count else { break }
                let row = rows.element(boundBy: i)
                i += 1
                guard row.exists, row.isHittable else { continue }
                let title = row.label
                guard !visited.contains(title) else { continue }
                visited.insert(title)
                let before = signature()
                row.tap()
                sleep(1)
                let after = signature()
                let screen = "settings-\(visited.count)"
                if before == after {
                    findings.append("[\(tag)] 설정의 '\(title)' 줄을 눌러도 화면이 바뀌지 않는다")
                    qaShot(app, "\(tag)-BUG-noreaction-\(visited.count)")
                    continue
                }
                check(screen, note: title)
                backToRoot(screen + " '\(title)'")
            }
        }
        XCTAssertGreaterThanOrEqual(visited.count, 8, "[\(tag)] 설정에서 연 줄이 너무 적다: \(visited.sorted())")

        for f in findings { print("QA| FINDING \(f)") }
        XCTAssertTrue(findings.isEmpty, "\(findings.count)건:\n" + findings.joined(separator: "\n"))
    }

    /// 켠 뒤 잠시 있다 스스로 뜨는 창(지침 설문 · 베타 초대)은 맨 아래 단추가 '나중에' 다 — 그것으로 닫는다.
    private func settle() {
        sleep(4)
        let tab = app.tabBars.firstMatch
        for _ in 0..<2 where !(tab.exists && tab.isHittable) {
            qaShot(app, "\(tag)-popup")
            app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.maxY < $1.frame.maxY }?.tap()
            sleep(1)
        }
    }

    /// 설정 맨 아래의 '모든 기능 보기'(> 가 없는 마지막 줄)를 눌러 숨은 줄까지 꺼낸다.
    private func revealAll() {
        app.swipeUp(velocity: .slow)
        let tabTop = app.tabBars.firstMatch.frame.minY
        let chevrons = Set(app.buttons.containing(.image, identifier: "chevron.forward").allElementsBoundByIndex.map { $0.label })
        let last = app.buttons.allElementsBoundByIndex
            .filter { $0.frame.width > 300 && $0.frame.maxY < tabTop }
            .max { $0.frame.maxY < $1.frame.maxY }
        if let last, !chevrons.contains(last.label) {
            last.tap()
            sleep(1)
            check("settings-all")
            let after = Set(app.buttons.containing(.image, identifier: "chevron.forward").allElementsBoundByIndex.map { $0.label })
            if after.subtracting(chevrons).isEmpty { findings.append("[\(tag)] '모든 기능 보기' 를 눌러도 새 줄이 안 나온다") }
        }
        app.swipeDown(velocity: .fast)
        sleep(1)
    }

    // MARK: 한 화면 보기

    /// 스크린샷을 남기고, 화면의 글에서 번역 안 된 것 · 키가 그대로 보이는 것을 찾는다.
    private func check(_ screen: String, note: String = "") {
        qaShot(app, "\(tag)-\(screen)")
        guard let snap = try? app.snapshot() else {
            findings.append("[\(tag)] \(screen): 화면을 읽지 못했다(앱이 죽었을 수 있다)")
            return
        }
        if app.state != .runningForeground {
            findings.append("[\(tag)] \(screen): 앱이 앞에 떠 있지 않다(죽었을 수 있다)")
        }
        var seen = Set<String>()
        var count = 0
        func visit(_ e: XCUIElementSnapshot) {
            let t = e.elementType
            if t == .keyboard || t == .tabBar && false { return }
            if t != .image, !e.label.isEmpty, !seen.contains(e.label) {
                seen.insert(e.label)
                count += 1
                if let why = suspicious(e.label) {
                    let line = "[\(tag)] \(screen)\(note.isEmpty ? "" : "(\(note))"): \(why) — \"\(e.label.prefix(80))\""
                    if !findings.contains(line) { findings.append(line) }
                }
            }
            for c in e.children { visit(c) }
        }
        visit(snap)
        if count < 3 {
            findings.append("[\(tag)] \(screen): 화면에 글이 거의 없다(빈 화면?)")
        }
    }

    private func suspicious(_ label: String) -> String? {
        // 키가 그대로 보임: some.key_name
        if label.range(of: #"^[a-z][A-Za-z0-9]*([._][A-Za-z0-9]+)+$"#, options: .regularExpression) != nil,
           !label.contains(" ") {
            return "키가 그대로 보인다"
        }
        let hasHangul = label.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) }
        switch lang {
        case .en:
            if hasHangul { return "영어 화면에 한글" }
        case .ko:
            if hasHangul { return nil }
            var stripped = label
            for a in latinAllowed { stripped = stripped.replacingOccurrences(of: a, with: "") }
            let letters = stripped.unicodeScalars.filter { ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) }.count
            if letters >= 4 { return "한국어 화면에 영어" }
        }
        return nil
    }

    // MARK: 돌아가기

    private func signature() -> String {
        let nav = app.navigationBars.firstMatch
        let navId = nav.exists ? nav.identifier : "-"
        return "\(navId)|\(app.staticTexts.count)|\(app.buttons.count)|\(app.staticTexts.firstMatch.exists ? app.staticTexts.firstMatch.label : "")"
    }

    private var atRoot: Bool {
        let tab = app.tabBars.firstMatch
        return tab.exists && tab.isHittable && !app.navigationBars.buttons["BackButton"].exists
    }

    /// 시트를 닫는다: 내비게이션 막대의 첫 단추(닫기 · 취소), 안 되면 아래로 민다.
    private func closeTopSheet(_ screen: String) {
        let first = app.navigationBars.buttons.firstMatch
        if first.exists && first.isHittable { first.tap() } else {
            app.swipeDown(velocity: .fast)
        }
        sleep(1)
        // 고친 것을 버릴지 묻는 창이 뜨면 첫 단추
        let alertButton = app.alerts.buttons.firstMatch
        if alertButton.exists { alertButton.tap() }
        let sheetButton = app.sheets.buttons.firstMatch
        if sheetButton.exists && app.sheets.firstMatch.buttons.count <= 3 { sheetButton.tap() }
    }

    /// 뒤로 가서 탭 첫 화면까지. 못 돌아오면 막다른 화면으로 적는다.
    private func backToRoot(_ screen: String) {
        for _ in 0..<5 {
            if atRoot { return }
            let back = app.navigationBars.buttons["BackButton"]
            if back.exists && back.isHittable {
                back.tap()
            } else {
                let first = app.navigationBars.buttons.firstMatch
                if first.exists && first.isHittable { first.tap() } else { app.swipeDown(velocity: .fast) }
            }
            sleep(1)
        }
        if !atRoot {
            findings.append("[\(tag)] \(screen): 돌아갈 길을 못 찾았다(막다른 화면?)")
            qaShot(app, "\(tag)-BUG-deadend")
            // 다음 화면을 계속 보려고 다시 켠다.
            app.terminate()
            app = qaLaunchDemo(lang)
            _ = app.tabBars.firstMatch.waitForExistence(timeout: 20)
            goTab(2)
        }
    }
}
