//
//  QAFirstRunTests.swift
//  GoldweekUITests/QA
//
//  앱을 새로 깐 직후: 첫 안내를 끝까지 지나 첫 화면에 닿는가, 거기서 정한 것이 남는가.
//  시험 앞에 앱을 지워 두어야 한다(simctl uninstall) — 이미 첫 안내를 지난 기기에서는 건너뛴다.
//

import XCTest

final class QAFirstRunTests: QATestCase {

    /// 언어 말고는 아무 인자 없이 켠다 — 사용자가 처음 여는 것과 같게.
    private func launchFresh(_ lang: QALang, firstButton: String) throws {
        app = XCUIApplication()
        app.launchArguments = lang.args
        app.launch()
        guard app.buttons[firstButton].waitForExistence(timeout: 20) else {
            throw XCTSkip("첫 안내가 안 떴다 — 이미 지난 기기(앱을 지우고 다시 돌린다)")
        }
    }

    /// 첫 안내에서 총 연차를 16일로 바꾸면 현황이 16일로 시작하고, 다시 켜면 안내 없이 그대로다.
    @MainActor
    func testOnboarding_en_setsTotalLeave_andDoesNotRepeat() throws {
        try launchFresh(.en, firstButton: "Get Started")
        app.buttons["Get Started"].tap()
        for _ in 0..<2 {
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
            app.buttons["Next"].tap()
            sleep(1)
        }
        XCTAssertTrue(app.staticTexts["Leave Setup"].waitForExistence(timeout: 5), "연차 정보 화면이 나와야 한다")
        XCTAssertTrue(app.buttons.matching(label(contains: "USA")).firstMatch.exists, "미국 지역이면 나라가 미국으로 골라져 있어야 한다")
        app.buttons["Increment"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["16"].waitForExistence(timeout: 3), "올리면 16일이 되어야 한다")
        app.buttons["Next"].tap()
        sleep(1)
        app.buttons["Get Started"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "첫 안내가 끝나면 첫 화면이 떠야 한다")
        qaDismissSystemAlerts()
        goTab(0)
        XCTAssertTrue(app.staticTexts.matching(label(contains: "of 16 days used")).firstMatch.waitForExistence(timeout: 8),
                      "첫 안내에서 정한 16일이 현황에 보여야 한다")

        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "다시 켜면 첫 안내 없이 바로 첫 화면이어야 한다")
        goTab(0)
        XCTAssertTrue(app.staticTexts.matching(label(contains: "of 16 days used")).firstMatch.waitForExistence(timeout: 8),
                      "다시 켠 뒤에도 총 연차가 16일이어야 한다")
    }

    /// 한국어 첫 안내: 나라가 한국으로 골라지고, 달력 그림의 요일까지 한국어이며, 끝까지 지나 첫 화면에 닿는다.
    @MainActor
    func testOnboarding_ko_isFullyKorean() throws {
        continueAfterFailure = true
        try launchFresh(.ko, firstButton: "시작하기")
        app.buttons["시작하기"].tap()
        var untranslated: [String] = []
        for page in 1...4 {
            sleep(1)
            qaShot(app, "ko-onboarding-\(page)")
            for t in app.staticTexts.allElementsBoundByIndex.map(\.label) {
                let hangul = t.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
                let latin = t.unicodeScalars.contains { (65...90).contains($0.value) || (97...122).contains($0.value) }
                if latin && !hangul { untranslated.append("\(page)쪽: \(t)") }
            }
            if page == 3 { XCTAssertTrue(app.buttons.matching(label(contains: "한국")).firstMatch.exists, "나라가 한국으로 골라져 있어야 한다") }
            app.buttons[page < 4 ? "다음" : "시작하기"].tap()
        }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "첫 안내가 끝나면 첫 화면이 떠야 한다")
        XCTAssertTrue(untranslated.isEmpty, "한국어 첫 안내에 번역 안 된 글: \(untranslated)")
    }

    /// 새로 깔아 첫 안내를 지난 앱에서 휴가 스타일(선호하는 휴가 길이)을 고르면, 끄고 다시 켠 뒤에도 그대로다.
    /// 데모 자료를 한 번도 거치지 않는다 — 사용자가 겪는 것과 같게.
    @MainActor
    func testVacationStyle_freshInstall_survivesRelaunch() throws {
        try launchFresh(.en, firstButton: "Get Started")
        app.buttons["Get Started"].tap()
        for _ in 0..<3 {
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
            app.buttons["Next"].tap()
            sleep(1)
        }
        app.buttons["Get Started"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        qaDismissSystemAlerts()
        openSettingsRow("Vacation Style")
        let short = app.buttons["1-2 days"]
        XCTAssertTrue(short.waitForExistence(timeout: 5))
        XCTAssertFalse(short.isSelected, "처음에는 1-2 days 가 아니어야 한다")
        short.tap()
        sleep(1)
        XCTAssertTrue(short.isSelected, "누르면 골라져야 한다")
        app.navigationBars.buttons["BackButton"].tap()
        sleep(3)
        XCUIDevice.shared.press(.home)
        sleep(3)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        sleep(4)
        clearPopups()
        openSettingsRow("Vacation Style")
        XCTAssertTrue(short.waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(short.isSelected, "다시 켠 뒤에도 고른 휴가 길이가 그대로여야 한다")
    }

    /// '새로운 기능' 시트가 떠 있는 동안 다른 말풍선이 그 글을 가리지 않는다.
    /// 앱을 지운 뒤 처음 도는 것이라야 시트가 뜬다.
    @MainActor
    func testWhatsNew_isNotCoveredByTip() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.terminate()
        app = qaLaunchPlain(.en)
        // 시트는 첫 번째가 아니라 그다음에 켤 때 뜨기도 한다 — 세 번까지 다시 켜 본다.
        var shown = app.staticTexts["What’s New in Goldweek"].waitForExistence(timeout: 12)
        for _ in 0..<3 where !shown {
            app.terminate()
            app = qaLaunchPlain(.en)
            shown = app.staticTexts["What’s New in Goldweek"].waitForExistence(timeout: 10)
        }
        guard shown else {
            throw XCTSkip("'새로운 기능' 시트가 안 떴다(이미 본 기기)")
        }
        let tip = app.otherElements["TipView"]
        sleep(3)
        qaShot(app, "whats-new")
        XCTAssertFalse(tip.waitForExistence(timeout: 6), "'새로운 기능' 위로 말풍선이 떠서 글을 가린다")
    }

    /// 첫 안내 바로 뒤 "앞으로 잡아 둔 휴가가 있나요?" 에서 날짜를 골라 저장하면, 다시 켠 내역에 그 날이 있다.
    @MainActor
    func testFirstCard_pickDates_survivesRelaunch() throws {
        try launchFresh(.ko, firstButton: "시작하기")
        app.buttons["시작하기"].tap()
        for _ in 0..<3 {
            XCTAssertTrue(app.buttons["다음"].waitForExistence(timeout: 5))
            app.buttons["다음"].tap()
            sleep(1)
        }
        app.buttons["시작하기"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        qaDismissSystemAlerts()
        let pick = app.buttons["날짜 고르기"]
        XCTAssertTrue(pick.waitForExistence(timeout: 8), "첫 화면에 날짜 고르기가 있어야 한다")
        pick.tap()
        let save = app.buttons["저장"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5), "휴가 넣기가 떠야 한다")
        app.buttons["다음 달"].firstMatch.tap()
        sleep(1)
        let day = app.buttons.matching(label(contains: "2월 23일")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5), "다음 달 날짜가 보여야 한다")
        day.tap()
        sleep(1)
        // 첫 누름이 늘 새 시작일이다 — 한 번 누르면 그 날 하루만 골라져야 한다.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '연차 1일'")).firstMatch.waitForExistence(timeout: 3), "한 번 누르면 하루만 골라져야 한다")
        XCTAssertTrue(save.isEnabled, "하루를 골랐으면 저장할 수 있어야 한다")
        qaShot(app, "first-card-picked")
        save.tap()
        sleep(3)
        qaShot(app, "first-card-saved")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        sleep(4)
        goTab(0)
        let history = app.buttons.matching(label(contains: "휴가 사용 내역")).firstMatch
        XCTAssertTrue(history.waitForExistence(timeout: 8) && scrollTo(history), "현황에 휴가 내역 줄이 있어야 한다")
        history.tap()
        XCTAssertTrue(historyRow("2/23(화)").waitForExistence(timeout: 5), "고른 날이 다시 켠 내역에 있어야 한다")
    }
}
