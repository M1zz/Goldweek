//
//  QASettingsTests.swift
//  GoldweekUITests/QA
//
//  바꾼 설정이 결과로 나타나고 다시 켠 뒤에도 남는가 · 연휴를 링크로 보낼 수 있는가.
//  영어 고정, 데모의 '오늘' 은 2026-06-17.
//

import XCTest

final class QASettingsTests: QATestCase {

    /// 지역(주)을 고르면 그 주의 공휴일이 더해지고, 다시 켜도 그 지역이다.
    @MainActor
    func testRegion_california_addsLocalHoliday_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        let region = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Region, '")).firstMatch
        XCTAssertTrue(region.waitForExistence(timeout: 5), "나라가 미국이면 지역 고르기가 있어야 한다")
        region.tap()
        app.buttons["California"].tap()
        XCTAssertTrue(app.buttons["Region, California"].waitForExistence(timeout: 5), "고른 지역이 보여야 한다")
        app.navigationBars.buttons["BackButton"].tap()
        openSettingsRow("Holidays & Breaks")
        XCTAssertTrue(app.switches["Juneteenth"].waitForExistence(timeout: 5))
        let cesar = app.switches.matching(NSPredicate(format: "label CONTAINS 'Chávez' OR label CONTAINS 'Chavez'")).firstMatch
        XCTAssertTrue(cesar.exists, "캘리포니아의 세자르 차베스의 날이 공휴일 목록에 있어야 한다")
        relaunchKeepingData()
        openSettingsRow("Country & Language")
        XCTAssertTrue(app.buttons["Region, California"].waitForExistence(timeout: 5), "다시 켠 뒤에도 캘리포니아여야 한다")
    }

    /// 공휴일을 끄면 캘린더에서 사라지고, 다시 켜도 꺼져 있다.
    @MainActor
    func testHolidayOff_hidesFromCalendar_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        goTab(1)
        XCTAssertTrue(app.buttons["19, Holiday"].waitForExistence(timeout: 10), "처음에는 6월 19일이 공휴일이어야 한다")
        openSettingsRow("Holidays & Breaks")
        let sw = app.switches["Juneteenth"]
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        sw.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(sw.value as? String, "0", "누르면 꺼져야 한다")
        goTab(1)
        XCTAssertTrue(app.buttons["19"].waitForExistence(timeout: 5), "끈 공휴일은 캘린더에서 보통 날이어야 한다")
        XCTAssertFalse(app.buttons["19, Holiday"].exists)
        relaunchKeepingData()
        openSettingsRow("Holidays & Breaks")
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        XCTAssertTrue(app.switches["Juneteenth"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["Juneteenth"].value as? String, "0", "다시 켠 뒤에도 꺼져 있어야 한다")
    }

    /// 파트타임으로 금요일을 쉬는 날로 두면 그 날은 연차에서 빠지고, 다시 켜도 남는다.
    @MainActor
    func testPartTime_fridayOff_notDeducted_andSurvivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        // 주말은 데모로 다시 켜도 남는다 — 앞 시험이 금 · 토로 두었으면 금요일 단추가 없으므로 토 · 일로 되돌린다.
        let weekend = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Weekend, '")).firstMatch
        XCTAssertTrue(weekend.waitForExistence(timeout: 5))
        if !weekend.label.contains("Sun") {
            weekend.tap()
            app.buttons["Sat · Sun"].tap()
            XCTAssertTrue(app.buttons["Weekend, Sat · Sun"].waitForExistence(timeout: 4))
        }
        app.buttons.matching(label(contains: "Part-time")).firstMatch.tap()
        let fri = app.buttons["Fri"]
        XCTAssertTrue(fri.waitForExistence(timeout: 5) && scrollTo(fri), "정해진 쉬는 요일을 고를 수 있어야 한다")
        if fri.frame.maxY > app.tabBars.firstMatch.frame.minY { app.swipeUp(velocity: .slow) }
        fri.tap()
        XCTAssertTrue(fri.isSelected, "금요일이 골라져야 한다")
        goTab(0)
        app.buttons["Register Leave"].tap()
        let end = app.buttons["Friday, June 26, 2026"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        app.buttons["Thursday, June 18, 2026"].tap()   // 첫 누름은 늘 새 시작일, 한 번 더 누르면 그날까지
        end.tap()
        // 6/18(목)~6/26(금): 19 공휴일 · 20~21 주말 · 26 금요일을 빼면 18, 22, 23, 24, 25 = 5일
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '5 days of leave'")).firstMatch.waitForExistence(timeout: 4),
                      "쉬는 금요일은 연차에서 빠져 5일이어야 한다")
        app.buttons["Close"].tap()
        relaunchKeepingData()
        openSettingsRow("Country & Language")
        XCTAssertTrue(app.buttons["Fri"].waitForExistence(timeout: 5), "다시 켠 뒤에도 파트타임이어야 한다")
        XCTAssertTrue(app.buttons["Fri"].isSelected, "다시 켠 뒤에도 금요일이 쉬는 날이어야 한다")
    }

    /// 반반차는 0.25일로 빠진다 — 현황 화면의 숫자.
    @MainActor
    func testQuarterDay_recordedAsQuarter() throws {
        try addQuarterDay()
        XCTAssertTrue(app.staticTexts["12.75 days"].waitForExistence(timeout: 5), "반반차 하나면 남은 연차가 12.75일로 보여야 한다")
    }

    /// 반반차를 넣은 뒤 VoiceOver 가 읽는 남은 연차도 화면과 같은 12.75일이다.
    @MainActor
    func testQuarterDay_voiceOverReadsSameNumber() throws {
        try addQuarterDay()
        let summary = app.staticTexts.matching(label(contains: "of 20 days used")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 8))
        XCTAssertTrue(summary.label.contains("12.75 remaining"), "화면은 12.75일인데 VoiceOver 는 다르게 읽는다: \(summary.label)")
    }

    private func addQuarterDay() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["Register Leave"].tap()
        let options = app.buttons["Half Day, Type, Note"]
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        options.tap()
        let quarter = app.buttons.matching(label(contains: "Quarter day")).firstMatch
        XCTAssertTrue(quarter.waitForExistence(timeout: 5))
        quarter.tap()
        let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Register Annual'")).firstMatch
        XCTAssertTrue(scrollTo(save, max: 8))
        save.tap()
        dismissInterruptions()
    }

    /// 추천 연휴를 친구에게 링크로 보내는 공유 창이 뜨고, 닫으면 캘린더로 돌아온다(받는 쪽은 사람이 본다).
    @MainActor
    func testSendBreakAsLink_opensShareSheet() throws {
        app = qaLaunchDemo(.en, tab: 1)
        let send = app.buttons["Send to a friend as a link"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 20) && scrollTo(send), "추천 카드에 링크로 보내기가 있어야 한다")
        send.tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 10), "공유 창이 떠야 한다")
        XCTAssertTrue(app.cells["Copy"].waitForExistence(timeout: 5), "링크를 복사할 수 있어야 한다")
        app.cells["Copy"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForNonExistence(timeout: 5), "복사하면 공유 창이 닫혀야 한다")
        XCTAssertTrue(app.tabBars.firstMatch.isHittable)
    }
}
