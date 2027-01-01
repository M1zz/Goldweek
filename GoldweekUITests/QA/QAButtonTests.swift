//
//  QAButtonTests.swift
//  GoldweekUITests/QA
//
//  주요 화면의 단추를 하나씩 눌러 반응 없는 것 · 죽는 것 · 막다른 화면을 잡는다.
//  결제 확정 · 전체 삭제 · 바깥 링크는 누르기 전까지만 본다. (설정의 줄 전부는 QALocaleTests 가 돈다)
//

import XCTest

final class QAButtonTests: QATestCase {

    /// 요금제 화면: 가격이 보이고, 사지 않고 돌아올 수 있다.
    @MainActor
    func testPaywall_showsPrices_andCanLeave() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Upgrade")
        let buy = app.buttons["Get Pro"]
        XCTAssertTrue(buy.waitForExistence(timeout: 8), "요금제 화면에 구매 단추가 있어야 한다")
        let priced = app.buttons.matching(NSPredicate(format: "label CONTAINS '$' OR label CONTAINS '₩'"))
        XCTAssertGreaterThanOrEqual(priced.count, 2, "요금제마다 가격이 보여야 한다(가격을 못 받아 오면 비어 있다)")
        XCTAssertTrue(app.buttons["Restore Purchases"].exists, "구매 복원이 있어야 한다")
        XCTAssertTrue(app.links["Terms of Service"].exists && app.links["Privacy Policy"].exists, "약관 · 개인정보 링크가 있어야 한다")
        // Plus 로 바꿔 본다
        app.buttons["Plus"].tap()
        XCTAssertTrue(app.buttons.matching(label(contains: "Get Plus")).firstMatch.waitForExistence(timeout: 3),
                      "Plus 를 고르면 구매 단추가 Plus 로 바뀌어야 한다")
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(app.buttons.matching(label(contains: "Upgrade")).firstMatch.waitForExistence(timeout: 5), "사지 않고 설정으로 돌아와야 한다")
    }

    /// 캘린더: 보기 범위(1 · 2 · 3 · 6개월 · 1년)와 달 넘기기가 모두 반응한다.
    @MainActor
    func testCalendar_rangeAndMonthButtons() throws {
        app = qaLaunchDemo(.en)
        showAllFeatures()   // 보기 범위는 '모든 기능 보기' 뒤에 나온다
        goTab(1)
        XCTAssertTrue(app.buttons["Next month"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Jun 2026"].exists)
        app.buttons["Next month"].tap()
        XCTAssertTrue(app.staticTexts["Jul 2026"].waitForExistence(timeout: 3), "다음 달로 넘어가야 한다")
        app.buttons["Previous month"].tap()
        app.buttons["Previous month"].tap()
        XCTAssertTrue(app.staticTexts["May 2026"].waitForExistence(timeout: 3), "지난달로 넘어가야 한다")

        for range in ["2 mths", "3 mths", "6 mths", "1 yr", "1 mth"] {
            let b = app.buttons[range]
            XCTAssertTrue(b.exists, "\(range) 단추가 있어야 한다")
            b.tap()
            XCTAssertTrue(b.isSelected, "\(range) 를 누르면 그것이 골라져야 한다")
            XCTAssertEqual(app.state, .runningForeground, "\(range) 를 눌러도 앱이 살아 있어야 한다")
            if range == "1 yr" { qaShot(app, "calendar-1yr") }
        }
    }

    /// 휴가 넣기: 다가올 · 지난 휴가를 오가고, 닫으면 아무것도 안 들어간다.
    @MainActor
    func testAddSheet_toggleAndClose_addsNothing() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["Register Leave"].tap()
        let past = app.buttons["Already taken"]
        XCTAssertTrue(past.waitForExistence(timeout: 5))
        past.tap()
        XCTAssertTrue(past.isSelected, "지난 휴가로 바뀌어야 한다")
        app.buttons["Upcoming"].tap()
        XCTAssertTrue(app.buttons["Upcoming"].isSelected)
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["3 of 20 days used, 13 remaining"].waitForExistence(timeout: 5),
                      "닫기만 했으면 연차가 그대로여야 한다")
    }

    /// 현황의 제안 카드("…현황에 보일까요?"): 답하면 그 물음이 사라진다.
    /// 답한 제안은 데모로 다시 켜도 기억되므로 어떤 물음이 떠 있는지는 정하지 않는다.
    @MainActor
    func testHomeOfferCard_buttonsRespond() throws {
        app = qaLaunchDemo(.en)
        // 카드에 따라 단추가 'Show'(보일까요?) 이거나 'OK'(새로 열렸어요) 다.
        let answer = app.buttons.matching(NSPredicate(format: "label == 'Show' OR label == 'OK'")).firstMatch
        guard answer.waitForExistence(timeout: 20) else {
            throw XCTSkip("제안 카드가 없다(이 기기에서 이미 다 답했다)")
        }
        let asked = answer.label == "OK"
            ? app.staticTexts["Now available"]
            : app.staticTexts[app.staticTexts.matching(NSPredicate(format: "label ENDSWITH '?'")).firstMatch.label]
        XCTAssertTrue(asked.exists, "제안 카드에 무엇에 대한 것인지 적혀 있어야 한다")
        answer.tap()
        XCTAssertTrue(asked.waitForNonExistence(timeout: 3), "답하면 그 제안이 사라져야 한다")
        qaShot(app, "home-after-show")
    }

    /// 내역: 연도 · 필터 · 종류별 합계 단추가 반응한다.
    @MainActor
    func testHistory_filtersRespond() throws {
        app = qaLaunchDemo(.en)
        openHistory()
        app.buttons["2025"].tap()
        XCTAssertTrue(app.buttons["2025"].isSelected, "2025 를 누르면 골라져야 한다")
        XCTAssertFalse(historyRow("7/1(Wed)").exists, "2025 를 고르면 2026 휴가는 안 보여야 한다")
        app.buttons["2026"].tap()
        XCTAssertTrue(historyRow("7/1(Wed)").waitForExistence(timeout: 3))

        let filters = app.buttons["Filters"]
        filters.tap()
        XCTAssertEqual(filters.value as? String, "Expanded", "필터를 누르면 펼쳐져야 한다")
        qaShot(app, "history-filters")
        filters.tap()

        let totals = app.buttons["Totals by leave type"]
        let before = app.staticTexts.count
        totals.tap()
        sleep(1)
        XCTAssertNotEqual(app.staticTexts.count, before, "종류별 합계를 누르면 무언가 펼쳐지거나 열려야 한다")
        qaShot(app, "history-totals")
    }

    /// 데이터 관리: 전체 삭제는 바로 지우지 않고 먼저 묻는다(확인 전까지만 본다).
    @MainActor
    func testResetData_asksBeforeDeleting() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Data Management")
        let reset = app.buttons["Reset Leave Data"]
        XCTAssertTrue(scrollTo(reset), "데이터 관리에 휴가 자료 초기화가 있어야 한다")
        reset.tap()
        let asked = app.alerts.firstMatch.waitForExistence(timeout: 3) || app.sheets.firstMatch.waitForExistence(timeout: 2)
        qaShot(app, "reset-confirm")
        XCTAssertTrue(asked, "초기화는 지우기 전에 확인 창으로 물어야 한다")
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.exists, "확인 창에 취소가 있어야 한다")
        cancel.tap()
        goTab(0)
        XCTAssertTrue(app.staticTexts["3 of 20 days used, 13 remaining"].waitForExistence(timeout: 5), "취소했으면 자료가 그대로여야 한다")
    }
}
