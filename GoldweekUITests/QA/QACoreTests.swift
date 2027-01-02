//
//  QACoreTests.swift
//  GoldweekUITests/QA
//
//  스토어 설명이 "할 수 있다" 고 한 일을 첫 화면부터 결과가 보일 때까지 따라간다.
//  만든 것 · 고친 것 · 지운 것은 앱을 강제로 끄고 다시 켠 뒤에도 그대로인지 본다.
//  문구로 찾으므로 언어는 영어로 고정한다. 데모 자료의 '오늘' 은 2026-06-17 이다.
//

import XCTest

class QATestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        if let run = testRun, run.failureCount > 0, let app {
            qaShot(app, "FAIL-\(name.replacingOccurrences(of: "-[GoldweekUITests.", with: "").replacingOccurrences(of: "]", with: "").replacingOccurrences(of: " ", with: "-"))")
            let dump = qaDump(app, "FAIL \(name)").components(separatedBy: "\n").prefix(90).joined(separator: "\n")
            print(dump)
        }
    }

    // MARK: 길 찾기

    func label(contains text: String) -> NSPredicate { NSPredicate(format: "label CONTAINS %@", text) }

    /// 끼어드는 것(후원 창 · 다른 앱 소개 띠)을 치운다.
    func dismissInterruptions() {
        // 저장 뒤 "며칠 연휴" 축하 화면의 OK
        let ok = app.buttons["OK"].firstMatch
        if ok.waitForExistence(timeout: 2) { ok.tap() }
        let notNow = app.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 1.5) { notNow.tap() }
    }

    /// 기능을 알려 주는 말풍선이 떠 있으면 닫는다(떠 있는 동안 첫 누름이 먹힌다).
    func dismissTip() {
        let close = app.otherElements["TipView"].buttons["Close"].firstMatch
        if close.waitForExistence(timeout: 2) { close.tap(); sleep(1) }
    }

    /// 앱이 스스로 띄우는 창(지침 설문 'Later' · 베타 초대 'Maybe Later' · 후원 'Not Now')을 닫는다. 닫았으면 true.
    @discardableResult
    func clearPopups() -> Bool {
        for name in ["Later", "Maybe Later", "Not Now"] {
            let b = app.buttons[name].firstMatch
            if b.exists && b.isHittable {
                qaShot(app, "popup-\(name)")
                b.tap()
                sleep(1)
                return true
            }
        }
        return false
    }

    /// 누르고 기대한 것이 뜨는지 본다. 그 사이 앱이 창을 끼워 넣었으면 닫고 한 번 더 누른다.
    func tap(_ el: XCUIElement, expecting next: XCUIElement) -> Bool {
        el.tap()
        if next.waitForExistence(timeout: 4) { return true }
        if clearPopups(), !next.exists, el.exists, el.isHittable { el.tap() }
        return next.waitForExistence(timeout: 5)
    }

    /// 0 현황 · 1 캘린더 · 2 설정. 휴가 종류를 만들면 현황 뒤에 '종류별 합계' 탭이 끼어들므로 캘린더 · 설정은 뒤에서부터 센다.
    func goTab(_ index: Int) {
        let tabs = app.tabBars.firstMatch.buttons
        if !tabs.firstMatch.waitForExistence(timeout: 15) { clearPopups() }
        let b = tabs.element(boundBy: index == 0 ? 0 : max(tabs.count, 3) - 3 + index)
        if !b.waitForExistence(timeout: 15) { clearPopups() }
        XCTAssertTrue(b.waitForExistence(timeout: 5), "탭 막대가 떠야 한다")
        if !b.isHittable { clearPopups() }
        b.tap()
        // 기능 말풍선이 떠 있으면 첫 누름은 말풍선을 닫는 데 쓰인다 — 탭이 안 바뀌었으면 한 번 더.
        sleep(1)
        if b.exists && !b.isSelected { b.tap() }
    }

    /// 목록이 게으르게 그려져 아래쪽 줄은 밀어야 생긴다.
    @discardableResult
    func scrollTo(_ el: XCUIElement, max: Int = 10) -> Bool {
        var n = 0
        while !(el.exists && el.isHittable) && n < max {
            app.swipeUp(velocity: .slow)
            n += 1
        }
        return el.exists && el.isHittable
    }

    /// 처음에는 꼭 필요한 것만 보인다 — 설정 맨 아래 '모든 기능 보기' 를 눌러 나머지를 꺼낸다(이미 꺼냈으면 지나간다).
    func showAllFeatures() {
        goTab(2)
        let all = app.buttons["Show All Features"]
        guard all.waitForExistence(timeout: 2) else { return }
        XCTAssertTrue(scrollTo(all, max: 4), "'모든 기능 보기' 를 누를 수 있어야 한다")
        all.tap()
        XCTAssertTrue(all.waitForNonExistence(timeout: 5), "'모든 기능 보기' 를 누르면 나머지 기능이 나오고 단추는 사라져야 한다")
        app.swipeDown(velocity: .fast)
    }

    func openSettingsRow(_ title: String) {
        goTab(2)
        if !app.buttons.matching(label(contains: title)).firstMatch.waitForExistence(timeout: 2) { showAllFeatures() }
        let row = app.buttons.matching(label(contains: title)).firstMatch
        XCTAssertTrue(scrollTo(row), "설정에 '\(title)' 줄이 있어야 한다")
        row.tap()
        // 누르는 사이 앱이 창(베타 초대 등)을 띄웠으면 닫고, 아직 설정 첫 화면이면 다시 누른다.
        sleep(1)
        if clearPopups(), row.exists, row.isHittable { row.tap() }
        // 앱이 띄운 창이 첫 누름을 먹고 그대로 닫히기도 한다 — 아직 설정 첫 화면이면 한 번 더 누른다.
        if app.navigationBars["Settings"].exists, row.exists, row.isHittable { sleep(1); row.tap() }
    }

    func openHistory() {
        goTab(0)
        let h = app.buttons.matching(label(contains: "Leave History")).firstMatch
        XCTAssertTrue(h.waitForExistence(timeout: 10), "현황에 휴가 내역 줄이 있어야 한다")
        // 저장 직후에는 알림 띠나 앱이 띄운 창이 첫 누름을 막을 때가 있다 — 치우고 한 번 더 누른다.
        if !tap(h, expecting: app.navigationBars["Leave History"]), h.exists { h.tap() }
        XCTAssertTrue(app.navigationBars["Leave History"].waitForExistence(timeout: 5), "휴가 내역 화면이 열려야 한다")
    }

    func historyRow(_ text: String) -> XCUIElement {
        app.buttons.matching(label(contains: text)).firstMatch
    }

    /// 강제로 끄고, 스크린샷 모드 없이(저장된 그대로) 다시 켠다.
    func relaunchKeepingData() {
        app.terminate()
        app = qaLaunchPlain(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "다시 켠 뒤 첫 화면이 떠야 한다")
        qaDismissSystemAlerts()
        // 켠 뒤 잠시 있다 뜨는 창(지침 설문 등)을 기다렸다 닫는다.
        if app.staticTexts["What’s New in Goldweek"].waitForExistence(timeout: 2) {
            dismissTip()   // 말풍선이 시트 위로 뜬다 — QAFirstRunTests 가 따로 본다
            app.buttons["Continue"].tap()
            sleep(1)
        }
        if app.buttons["Later"].firstMatch.waitForExistence(timeout: 2) { clearPopups() }
    }
}

final class QACoreTests: QATestCase {

    // MARK: 1. 연휴 추천

    /// 다가오는 공휴일마다 "연차 며칠 → 며칠 연휴" 가 보이고, 담으면 내 일정에 들어간다.
    @MainActor
    func testRecommendation_addToSchedule_appearsInHistory() throws {
        app = qaLaunchDemo(.en, tab: 1)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let cards = app.otherElements.matching(label(contains: "leave days needed"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 10), "캘린더에 추천 연휴 카드가 있어야 한다")
        XCTAssertGreaterThanOrEqual(cards.count, 1)
        let cardLabel = cards.firstMatch.label   // "Columbus Day Extended Leave, Oct 10, 2026 - Oct 14, 2026, 5-day break, leave days needed: 2"
        XCTAssertTrue(cardLabel.contains("-day break"), "추천에 며칠을 쉬는지 적혀 있어야 한다: \(cardLabel)")

        let add = app.buttons["Add to Schedule"].firstMatch
        XCTAssertTrue(scrollTo(add), "추천 카드에 일정에 담기 단추가 있어야 한다")
        add.tap()
        dismissInterruptions()

        openHistory()
        XCTAssertTrue(historyRow("Recommended break").waitForExistence(timeout: 5),
                      "담은 추천이 휴가 내역에 있어야 한다")

        relaunchKeepingData()
        openHistory()
        XCTAssertTrue(historyRow("Recommended break").waitForExistence(timeout: 5),
                      "다시 켠 뒤에도 담은 추천이 휴가 내역에 있어야 한다")
    }

    // MARK: 2. 연차 관리 — 넣기

    /// 현황의 + 로 하루를 넣으면 남은 연차가 줄고 내역에 보이며, 다시 켜도 남는다.
    @MainActor
    func testAddLeave_reducesRemaining_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["3 of 20 days used, 13 remaining"].waitForExistence(timeout: 5), "데모 시작 상태")

        app.buttons["Register Leave"].tap()
        let day = app.buttons["Tuesday, June 23, 2026"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "휴가 넣기 달력이 떠야 한다")
        day.tap()
        app.buttons["Save"].tap()
        dismissInterruptions()

        let summary = app.staticTexts.matching(label(contains: "of 20 days used")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 8), "저장하면 현황으로 돌아와야 한다")
        XCTAssertFalse(summary.label.contains("13 remaining"), "휴가를 넣었으면 남은 연차가 줄어야 한다: \(summary.label)")
        sleep(3)   // 저장 알림 띠가 지나가길 기다린다

        openHistory()
        XCTAssertTrue(historyRow("6/23(Tue)").waitForExistence(timeout: 5), "넣은 날이 휴가 내역에 있어야 한다")

        relaunchKeepingData()
        openHistory()
        XCTAssertTrue(historyRow("6/23(Tue)").waitForExistence(timeout: 5), "다시 켠 뒤에도 넣은 날이 내역에 있어야 한다")
    }

    /// 반차를 기록할 수 있다 — 0.5일로 내역에 남는다.
    @MainActor
    func testHalfDay_recordedAsHalf() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["Register Leave"].tap()
        let options = app.buttons["Half Day, Type, Note"]
        XCTAssertTrue(options.waitForExistence(timeout: 5), "휴가 넣기에 반차 · 종류 · 메모로 가는 길이 있어야 한다")
        options.tap()
        let half = app.buttons.matching(label(contains: "Half day")).firstMatch
        XCTAssertTrue(half.waitForExistence(timeout: 5), "길이에 반차가 있어야 한다")
        half.tap()
        qaShot(app, "half-picked")

        // 저장 단추는 긴 양식 맨 아래에 있다.
        let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Register Annual'")).firstMatch
        XCTAssertTrue(scrollTo(save, max: 8), "양식에 저장 단추가 있어야 한다")
        save.tap()
        dismissInterruptions()

        let summary = app.staticTexts.matching(label(contains: "of 20 days used")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 8), "저장하면 현황으로 돌아와야 한다")
        XCTAssertTrue(summary.label.contains("12.5 remaining"), "반차 하나면 남은 연차는 12.5일이어야 한다: \(summary.label)")

        // 데모의 '오늘' 은 2026년이지만 다시 켠 앱은 진짜 오늘의 해를 보여 준다 —
        // 해가 바뀌면 현황 숫자로는 견줄 수 없어, 내역의 0.5일로 남았는지 본다.
        relaunchKeepingData()
        openHistory()
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        let kept = app.buttons.matching(NSPredicate(format: "label CONTAINS '6/18(Thu)' AND label CONTAINS '0.5 day'")).firstMatch
        XCTAssertTrue(kept.waitForExistence(timeout: 5), "다시 켠 뒤에도 6/18 반차가 0.5일로 내역에 있어야 한다")
    }

    /// 진짜 오늘에서 반차를 넣으면 남은 연차가 0.5일 줄고, 다시 켠 뒤에도 그 숫자다.
    @MainActor
    func testHalfDay_today_remainingSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        relaunchKeepingData()
        func remaining() -> Double? {
            let t = app.staticTexts.matching(label(contains: "days used, ")).firstMatch
            guard t.waitForExistence(timeout: 8) else { return nil }
            return t.label.components(separatedBy: "used, ").last?.components(separatedBy: " ").first.flatMap(Double.init)
        }
        goTab(0)
        dismissTip()
        let before = try XCTUnwrap(remaining(), "현황에 남은 연차가 보여야 한다")
        let options = app.buttons["Half Day, Type, Note"]
        XCTAssertTrue(tap(app.buttons["Register Leave"], expecting: options) || tap(app.buttons["Register Leave"], expecting: options),
                      "+ 를 누르면 휴가 넣기가 떠야 한다")
        options.tap()
        let half = app.buttons.matching(label(contains: "Half day")).firstMatch
        XCTAssertTrue(half.waitForExistence(timeout: 5))
        half.tap()
        let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Register Annual'")).firstMatch
        XCTAssertTrue(scrollTo(save, max: 8), "양식에 저장 단추가 있어야 한다")
        save.tap()
        dismissInterruptions()
        sleep(2)
        XCTAssertEqual(remaining(), before - 0.5, "반차 하나면 남은 연차가 0.5일 줄어야 한다")
        relaunchKeepingData()
        goTab(0)
        XCTAssertEqual(remaining(), before - 0.5, "다시 켠 뒤에도 그대로여야 한다")
    }

    /// 캘린더에서 날짜를 눌러 바로 등록한다.
    @MainActor
    func testCalendar_tapDate_addsLeave() throws {
        app = qaLaunchDemo(.en, tab: 1)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let cell = app.buttons.matching(NSPredicate(format: "label == '24' OR label BEGINSWITH '24,'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "6월 달력에 24일 칸이 있어야 한다")
        XCTAssertFalse(cell.label.contains("Annual Leave"), "24일은 아직 휴가가 아니어야 한다")
        cell.tap()
        XCTAssertTrue(app.staticTexts["Wednesday, June 24, 2026"].waitForExistence(timeout: 5), "누른 날짜가 아래에 보여야 한다")
        app.buttons["Add leave on this date"].tap()
        XCTAssertTrue(app.buttons["Wednesday, June 24, 2026"].waitForExistence(timeout: 5), "휴가 넣기가 그 날짜로 열려야 한다")
        XCTAssertTrue(app.buttons["Wednesday, June 24, 2026"].isSelected, "누른 날짜가 골라져 있어야 한다")
        app.buttons["Save"].tap()
        dismissInterruptions()

        let after = app.buttons.matching(NSPredicate(format: "label == '24' OR label BEGINSWITH '24,'")).firstMatch
        XCTAssertTrue(after.waitForExistence(timeout: 8))
        XCTAssertTrue(after.label.contains("Annual Leave"), "저장하면 달력의 그 날이 휴가로 보여야 한다: \(after.label)")
    }

    // MARK: 2. 연차 관리 — 고치기 · 지우기

    /// 내역에서 휴가를 열어 길이를 반차로 고치면 날 수가 바뀌고, 다시 켜도 그대로다.
    @MainActor
    func testEditLeave_changeLength_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openHistory()
        let row = historyRow("7/1(Wed)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "데모의 7/1~7/2 휴가가 있어야 한다")
        XCTAssertTrue(row.label.contains("2 days"))
        row.tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForExistence(timeout: 5), "휴가 고치기가 열려야 한다")
        app.buttons["Half day"].tap()
        // 반차는 하루짜리다 — 이틀 휴가를 반차로 바꾸면 첫날 반차 하나(0.5일)가 된다.
        XCTAssertTrue(app.staticTexts["0.5 days"].waitForExistence(timeout: 3), "반차로 바꾸면 쓰는 날이 0.5일로 보여야 한다")
        app.buttons["Save"].tap()

        let edited = historyRow("7/1(Wed)")
        XCTAssertTrue(edited.waitForExistence(timeout: 5))
        XCTAssertFalse(edited.label.contains("2 days"), "고친 뒤 내역의 날 수가 바뀌어야 한다: \(edited.label)")
        let editedDays = edited.label.components(separatedBy: ", ").last ?? ""

        relaunchKeepingData()
        openHistory()
        let again = historyRow("7/1(Wed)")
        XCTAssertTrue(again.waitForExistence(timeout: 5), "다시 켠 뒤에도 그 휴가가 있어야 한다")
        XCTAssertTrue(again.label.hasSuffix(editedDays), "다시 켠 뒤에도 고친 날 수 그대로여야 한다: \(again.label) (고친 직후 \(editedDays))")
    }

    /// 내역에서 밀어서 지우면 사라지고 남은 연차가 돌아오며, 다시 켜도 없다.
    @MainActor
    func testDeleteLeave_staysDeletedAfterRelaunch() throws {
        app = qaLaunchDemo(.en)
        openHistory()
        let row = historyRow("9/8(Tue)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "데모의 9/8~9/9 휴가가 있어야 한다")
        row.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3), "밀면 지우기 단추가 나와야 한다")
        delete.tap()
        // 확인 창이 있으면 한 번 더
        let confirm = app.alerts.buttons["Delete"].firstMatch
        if confirm.waitForExistence(timeout: 1.5) { confirm.tap() }
        let sheetConfirm = app.sheets.buttons["Delete"].firstMatch
        if sheetConfirm.waitForExistence(timeout: 1) { sheetConfirm.tap() }

        XCTAssertTrue(historyRow("9/8(Tue)").waitForNonExistence(timeout: 5), "지운 휴가가 내역에서 사라져야 한다")
        XCTAssertTrue(historyRow("7/1(Wed)").exists, "다른 휴가는 그대로여야 한다")

        app.navigationBars.buttons.firstMatch.tap()
        let summary = app.staticTexts.matching(label(contains: "of 20 days used")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertTrue(summary.label.contains("15 remaining"), "계획 이틀을 지웠으니 남은 연차가 15일이어야 한다: \(summary.label)")

        relaunchKeepingData()
        openHistory()
        XCTAssertTrue(historyRow("7/1(Wed)").waitForExistence(timeout: 5))
        XCTAssertFalse(historyRow("9/8(Tue)").exists, "다시 켠 뒤에도 지운 휴가는 없어야 한다")
    }

    // MARK: 2. 연차 관리 — 총 연차 설정

    /// 총 연차를 바꾸면 현황에 반영되고, 다시 켜도 남는다.
    @MainActor
    func testTotalLeave_setting_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Annual Leave Settings")
        let inc = app.buttons["Increment"]
        XCTAssertTrue(inc.waitForExistence(timeout: 5), "총 연차를 올리는 단추가 있어야 한다")
        inc.tap()
        XCTAssertTrue(app.staticTexts["21 days"].waitForExistence(timeout: 3), "총 연차가 21일로 보여야 한다")
        app.navigationBars.buttons.firstMatch.tap()
        goTab(0)
        XCTAssertTrue(app.staticTexts.matching(label(contains: "of 21 days used")).firstMatch.waitForExistence(timeout: 5),
                      "현황의 총 연차가 21일이어야 한다")

        relaunchKeepingData()
        XCTAssertTrue(app.staticTexts.matching(label(contains: "of 21 days used")).firstMatch.waitForExistence(timeout: 8),
                      "다시 켠 뒤에도 총 연차가 21일이어야 한다")
    }

    // MARK: 3. 42개 나라 공휴일

    /// 나라를 바꾸면 공휴일 목록이 그 나라 것으로 바뀌고, 다시 켜도 그 나라다.
    @MainActor
    func testCountry_change_swapsHolidays_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        let country = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Country, '")).firstMatch
        XCTAssertTrue(country.waitForExistence(timeout: 5))
        let asia = app.buttons["Asia"]
        XCTAssertTrue(tap(country, expecting: asia), "대륙별 나라 목록이 떠야 한다")
        asia.tap()
        let japan = app.buttons.matching(label(contains: "Japan")).firstMatch
        XCTAssertTrue(scrollTo(japan, max: 6), "아시아에 일본이 있어야 한다")
        japan.tap()
        sleep(1)

        // 설정 첫 화면으로 돌아간다(몇 단계인지는 화면에 맡긴다).
        goTab(0); goTab(2)
        var guardCount = 0
        // 화면이 넘어가는 동안에는 사라질 뒤로 단추가 아직 잡힌다 — 넘어간 뒤에 보고, 설정 첫 화면이면 멈춘다.
        while !app.navigationBars["Settings"].exists && guardCount < 4 {
            let back = app.navigationBars.buttons["BackButton"]
            if back.exists && back.isHittable { back.tap() }
            sleep(1); guardCount += 1
        }
        let row = app.buttons.matching(label(contains: "Country & Language")).firstMatch
        XCTAssertTrue(scrollTo(row))
        XCTAssertTrue(row.label.contains("Japan"), "설정의 나라가 일본으로 보여야 한다: \(row.label)")

        showAllFeatures()
        let holidays = app.buttons.matching(label(contains: "Holidays & Breaks")).firstMatch
        XCTAssertTrue(scrollTo(holidays))
        holidays.tap()
        XCTAssertTrue(app.navigationBars["Holidays & Breaks"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Thanksgiving"].exists, "일본으로 바꿨으면 미국 공휴일(추수감사절)은 없어야 한다")
        XCTAssertFalse(app.staticTexts["Juneteenth"].exists, "일본으로 바꿨으면 미국 공휴일(준틴스)은 없어야 한다")
        XCTAssertGreaterThan(app.switches.count, 5, "일본 공휴일이 여러 개 보여야 한다")
        qaShot(app, "japan-holidays")

        relaunchKeepingData()
        goTab(2)
        let again = app.buttons.matching(label(contains: "Country & Language")).firstMatch
        XCTAssertTrue(scrollTo(again))
        XCTAssertTrue(again.label.contains("Japan"), "다시 켠 뒤에도 나라가 일본이어야 한다: \(again.label)")
    }

    /// 공휴일을 직접 넣을 수 있고, 다시 켜도 남는다.
    @MainActor
    func testCustomHoliday_add_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Holidays & Breaks")
        XCTAssertTrue(app.navigationBars["Holidays & Breaks"].waitForExistence(timeout: 5))
        let add = app.buttons["Add"]
        XCTAssertTrue(scrollTo(add, max: 12), "내 공휴일에 더하기 단추가 있어야 한다")
        add.tap()
        XCTAssertTrue(app.navigationBars["Add Holiday"].waitForExistence(timeout: 5), "공휴일 넣기 양식이 떠야 한다")
        app.buttons["Tuesday, January 13"].tap()
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 3), "이름 칸이 있어야 한다")
        name.tap()
        name.typeText("QA Founders Day")
        let confirm = app.navigationBars["Add Holiday"].buttons["Add"]
        XCTAssertTrue(confirm.isEnabled, "이름을 적으면 더하기가 켜져야 한다")
        confirm.tap()

        let added = app.staticTexts.matching(label(contains: "QA Founders Day")).firstMatch
        XCTAssertTrue(scrollTo(added, max: 6) || added.exists, "넣은 공휴일이 목록에 보여야 한다")

        relaunchKeepingData()
        openSettingsRow("Holidays & Breaks")
        // 다시 켠 앱은 진짜 오늘의 해를 보여 준다 — 넣은 해(2026)를 고른다.
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        let again = app.staticTexts.matching(label(contains: "QA Founders Day")).firstMatch
        _ = scrollTo(again, max: 12)
        XCTAssertTrue(again.exists, "다시 켠 뒤에도 넣은 공휴일이 있어야 한다")
    }

    /// 한 주의 시작 요일을 고르면 캘린더의 첫 칸이 그 요일이다.
    @MainActor
    func testWeekStart_monday_changesCalendar() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        // 근무 형태는 데모로 다시 켜도 남는다 — 파트타임이면 요일 단추가 겹치므로 고정 근무로 둔다.
        let fixed = app.buttons.matching(label(contains: "Fixed schedule")).firstMatch
        if fixed.waitForExistence(timeout: 5), !fixed.isSelected { fixed.tap() }
        let week = app.buttons.matching(label(contains: "Week starts on")).firstMatch
        XCTAssertTrue(scrollTo(week), "한 주의 시작 요일 줄이 있어야 한다")
        week.tap()
        let mon = app.buttons["Mon"]
        XCTAssertTrue(mon.waitForExistence(timeout: 3), "요일 고르기가 떠야 한다")
        mon.tap()
        sleep(1)
        goTab(1)
        XCTAssertTrue(app.buttons["Next month"].waitForExistence(timeout: 5))
        let names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let headers = names.compactMap { n -> (String, CGFloat)? in
            let t = app.staticTexts[n].firstMatch
            return t.exists ? (n, t.frame.minX) : nil
        }.sorted { $0.1 < $1.1 }
        XCTAssertEqual(headers.first?.0, "Mon", "월요일 시작으로 바꿨으면 캘린더 첫 칸이 월요일이어야 한다: \(headers.map { $0.0 })")

        relaunchKeepingData()
        openSettingsRow("Country & Language")
        let kept = app.buttons.matching(label(contains: "Week starts on")).firstMatch
        XCTAssertTrue(scrollTo(kept))
        XCTAssertTrue(kept.label.contains("Mon"), "다시 켠 뒤에도 월요일 시작이어야 한다: \(kept.label)")
    }

    // MARK: 4. 지난 휴가 사진으로 불러오기 · 공유 — 들어가는 길까지만

    /// 현황의 더 보기에 '사진에서 불러오기' 와 '휴가 계획 공유' 가 있다(사진 고르기 · 공유는 사람이 본다).
    @MainActor
    func testMoreMenu_hasImportAndShare() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["More"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Import from Photo"].waitForExistence(timeout: 3), "사진에서 불러오기로 가는 길이 있어야 한다")
        XCTAssertTrue(app.buttons["Share Leave Plan"].exists, "휴가 계획 공유로 가는 길이 있어야 한다")
    }
}
