//
//  QAMoreTests.swift
//  GoldweekUITests/QA
//
//  주말 요일 · 휴가 스타일처럼 고른 것이 결과로 나타나고 남는가, 도움말 안쪽 줄이 모두 열리고 돌아오는가.
//  영어 고정, 데모의 '오늘' 은 2026-06-17.
//

import XCTest

final class QAMoreTests: QATestCase {

    private func row(_ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// 주말을 금 · 토로 바꾸면 일요일이 일하는 날로 세어지고, 다시 켜도 금 · 토다.
    @MainActor
    func testWeekend_friSat_changesLeaveCount_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        let fixed = row("Fixed schedule")   // 근무 형태는 데모로 다시 켜도 남는다
        if fixed.waitForExistence(timeout: 5), !fixed.isSelected { fixed.tap() }
        XCTAssertTrue(row("Weekend, ").waitForExistence(timeout: 5), "주말 요일을 고르는 줄이 있어야 한다")
        row("Weekend, ").tap()
        XCTAssertTrue(app.buttons["Fri · Sat"].waitForExistence(timeout: 4))
        app.buttons["Fri · Sat"].tap()
        XCTAssertTrue(app.buttons["Weekend, Fri · Sat"].waitForExistence(timeout: 4), "고른 주말이 보여야 한다")
        goTab(0)
        app.buttons["Register Leave"].tap()
        let end = app.buttons["Tuesday, June 23, 2026"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        app.buttons["Thursday, June 18, 2026"].tap()   // 첫 누름은 늘 새 시작일, 한 번 더 누르면 그날까지
        end.tap()
        // 6/18(목)~6/23(화): 19 공휴일(금) · 20 토요일을 빼면 18, 21(일), 22, 23 = 4일
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '4 days of leave'")).firstMatch.waitForExistence(timeout: 4),
                      "주말이 금 · 토면 일요일도 연차라 4일이어야 한다")
        app.buttons["Close"].tap()
        relaunchKeepingData()
        openSettingsRow("Country & Language")
        XCTAssertTrue(app.buttons["Weekend, Fri · Sat"].waitForExistence(timeout: 5), "다시 켠 뒤에도 금 · 토여야 한다")
        // 다음 시험이 물려받지 않게 토 · 일로 되돌린다.
        row("Weekend, ").tap()
        app.buttons["Sat · Sun"].tap()
        XCTAssertTrue(app.buttons["Weekend, Sat · Sun"].waitForExistence(timeout: 4), "토 · 일로 되돌아가야 한다")
    }

    /// 휴가 스타일의 스위치를 바꾸면 다시 켠 뒤에도 그대로다.
    @MainActor
    func testVacationStyle_switch_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Vacation Style")
        let sw = app.switches["Avoid Peak Season"].firstMatch
        XCTAssertTrue(sw.waitForExistence(timeout: 5), "성수기 피하기 스위치가 있어야 한다")
        let before = sw.value as? String
        sw.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        sleep(1)
        let after = sw.value as? String
        XCTAssertNotEqual(before, after, "누르면 바뀌어야 한다")
        // 사용자처럼 화면을 나가 잠시 둔 뒤 끈다.
        app.navigationBars.buttons["BackButton"].tap()
        sleep(4)
        openSettingsRow("Vacation Style")
        XCTAssertEqual(app.switches["Avoid Peak Season"].firstMatch.value as? String, after, "나갔다 들어와도 바꾼 그대로여야 한다")
        relaunchKeepingData()
        openSettingsRow("Vacation Style")
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["Avoid Peak Season"].firstMatch.value as? String, after, "다시 켠 뒤에도 바꾼 그대로여야 한다")
    }

    /// 데모를 거치지 않고: 보통으로 켠 앱에서 바꾸고 다시 켜도 그대로다.
    @MainActor
    func testVacationStyle_plainLaunch_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        relaunchKeepingData()
        openSettingsRow("Vacation Style")
        let before = app.switches["Avoid Peak Season"].firstMatch.value as? String
        app.switches["Avoid Peak Season"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        sleep(1)
        let after = app.switches["Avoid Peak Season"].firstMatch.value as? String
        XCTAssertNotEqual(before, after, "누르면 바뀌어야 한다")
        app.navigationBars.buttons["BackButton"].tap()
        sleep(4)
        relaunchKeepingData()
        openSettingsRow("Vacation Style")
        XCTAssertEqual(app.switches["Avoid Peak Season"].firstMatch.value as? String, after, "다시 켠 뒤에도 바꾼 그대로여야 한다")
    }

    /// 가족 기념일을 넣으면 목록에 보이고, 다시 켜도 남는다.
    @MainActor
    func testFamilyOccasion_add_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Holidays & Breaks")   // 줄이 탭 막대에 가리지 않게 숨은 줄까지 꺼낸다
        app.navigationBars.buttons["BackButton"].tap()
        goTab(2)
        app.swipeUp(velocity: .slow)
        let family = row("Family Occasions")
        XCTAssertTrue(family.waitForExistence(timeout: 5))
        family.tap()
        let add = app.buttons["Add Occasion"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "기념일 추가가 있어야 한다")
        add.tap()
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "이름 칸이 있어야 한다")
        name.tap()
        name.typeText("QA Mom Birthday")
        qaShot(app, "family-form")
        let confirm = app.navigationBars.buttons.matching(NSPredicate(format: "label == 'Add' OR label == 'Save' OR label == 'Done'")).firstMatch
        XCTAssertTrue(confirm.exists && confirm.isEnabled, "이름을 적으면 저장할 수 있어야 한다")
        confirm.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(label(contains: "QA Mom Birthday")).firstMatch.waitForExistence(timeout: 5), "넣은 기념일이 목록에 보여야 한다")
        relaunchKeepingData()
        goTab(2)
        app.swipeUp(velocity: .slow)
        XCTAssertTrue(family.waitForExistence(timeout: 5))
        row("Family Occasions").tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(label(contains: "QA Mom Birthday")).firstMatch.waitForExistence(timeout: 5), "다시 켠 뒤에도 기념일이 있어야 한다")
    }

    /// 도움말 · 지원 안쪽의 앱 안 화면들이 열리고 돌아올 수 있다(바깥 링크 · 평가 · 공유는 누르지 않는다).
    @MainActor
    func testHelpRows_openAndReturn() throws {
        continueAfterFailure = true
        for title in ["How to Use Goldweek", "Replay Intro", "What’s New", "Siri & Shortcuts", "Send Feedback",
                      "Become a Beta Tester", "What’s Coming Next", "Where My Data Lives"] {
            app = qaLaunchDemo(.en)
            openSettingsRow("Help · Support")
            XCTAssertTrue(app.navigationBars["Help · Support"].waitForExistence(timeout: 5))
            let r = row(title)
            guard r.waitForExistence(timeout: 3), scrollTo(r, max: 4) else { XCTFail("'\(title)' 줄이 없다"); continue }
            r.tap()
            sleep(2)
            qaShot(app, "help-\(title.replacingOccurrences(of: " ", with: "-"))")
            XCTAssertEqual(app.state, .runningForeground, "'\(title)' 를 눌러도 앱이 살아 있어야 한다")
            XCTAssertFalse(r.exists && r.isHittable, "'\(title)' 를 누르면 화면이 열려야 한다")
            print(qaDump(app, "help \(title)").components(separatedBy: "\n").prefix(45).joined(separator: "\n"))
            app.terminate()
        }
    }
}
