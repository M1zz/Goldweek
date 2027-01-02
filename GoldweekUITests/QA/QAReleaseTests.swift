//
//  QAReleaseTests.swift
//  GoldweekUITests/QA
//
//  릴리즈 노트 2026.53.1 과 스토어 설명이 한 말, 그리고 화면에 적힌 안내가 실제와 맞는가.
//

import XCTest

final class QAReleaseTests: QATestCase {

    /// 새해에도 다가오는 연휴가 이어진다: 진짜 오늘로 켜면 현황에 앞으로 올 공휴일이 보인다.
    @MainActor
    func testUpcomingHolidays_shownForRealToday() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        relaunchKeepingData()
        goTab(0)
        XCTAssertTrue(app.staticTexts["Upcoming Leave"].waitForExistence(timeout: 8))
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ', Holiday ' AND label CONTAINS 'D-'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "앞으로 올 공휴일이 현황에 보여야 한다")
        goTab(1)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "MMM yyyy"
        XCTAssertTrue(app.staticTexts[f.string(from: Date())].waitForExistence(timeout: 5), "캘린더가 이번 달로 열려야 한다")
        XCTAssertTrue(app.otherElements.matching(label(contains: "leave days needed")).firstMatch.waitForExistence(timeout: 5),
                      "앞으로의 추천 연휴가 있어야 한다")
    }

    /// 한 해 휴가 플랜이 캘린더 탭에 있고, 무료에서는 누르면 요금제 화면이 뜬다(사지 않는다).
    @MainActor
    func testYearPlan_isInCalendarTab() throws {
        app = qaLaunchDemo(.en, tab: 1)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let plan = app.buttons.matching(label(contains: "Plan your year in one tap")).firstMatch
        XCTAssertTrue(scrollTo(plan, max: 12), "캘린더 탭에 한 해 휴가 플랜이 있어야 한다")
        plan.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Get P'")).firstMatch.waitForExistence(timeout: 8),
                      "누르면 요금제 화면이 떠야 한다")
        qaShot(app, "year-plan-paywall")
    }

    /// 스토어 설명의 "42개 나라": 대륙마다 열어 나라를 센다.
    @MainActor
    func testCountryList_has42Countries() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Country & Language")
        let country = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Country, '")).firstMatch
        XCTAssertTrue(country.waitForExistence(timeout: 5))
        XCTAssertTrue(tap(country, expecting: app.buttons["Asia"]))
        var all = Set<String>()
        for c in ["Asia", "Middle East", "Europe", "Africa", "North America", "South America", "Oceania"] {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", c)).firstMatch.tap()
            XCTAssertTrue(app.navigationBars[c].waitForExistence(timeout: 5), "\(c) 목록이 열려야 한다")
            for _ in 0..<4 {
                let before = all.count
                for l in app.buttons.allElementsBoundByIndex.map(\.label)
                where l.unicodeScalars.contains(where: { (0x1F1E6...0x1F1FF).contains($0.value) }) { all.insert(l) }
                if all.count == before { break }
                app.swipeUp()
            }
            app.navigationBars.buttons["BackButton"].tap()
            XCTAssertTrue(app.buttons["Asia"].waitForExistence(timeout: 5))
        }
        print("QA| 나라 \(all.count): \(all.sorted())")
        XCTAssertGreaterThanOrEqual(all.count, 42, "스토어에 적은 42개 나라가 모두 있어야 한다(홍콩 · 대만까지 세면 43): \(all.sorted())")
    }

    /// 하루만 쉬면 "1 day off" 로 적힌다(1 days 가 아니라).
    @MainActor
    func testSingleDay_usesSingular() throws {
        app = qaLaunchDemo(.en, tab: 1)
        let cell = app.buttons.matching(NSPredicate(format: "label == '24' OR label BEGINSWITH '24,'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.tap()
        app.buttons["Add leave on this date"].tap()
        let sum = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 day of leave'")).firstMatch
        XCTAssertTrue(sum.waitForExistence(timeout: 5))
        XCTAssertTrue(sum.label.contains("→ 1 day off"), "하루는 단수로 적혀야 한다: \(sum.label)")
    }

    /// 휴가 넣기의 안내가 "금색 날" 이라고 하면, 표시된 날이 정말 금색(붉은빛이 푸른빛보다 강함)이어야 한다.
    /// 6월 22일(월)은 연차 하루로 주말과 이어지는 날이라 표시가 붙는다.
    @MainActor
    func testAddSheet_goldDaysAreGold() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["Register Leave"].tap()
        // 안내는 시작일을 누른 뒤에 나온다("Tap an end date to make a range. Gold days …").
        let start = app.buttons["Tuesday, June 23, 2026"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(app.staticTexts.matching(label(contains: "Gold days")).firstMatch.waitForExistence(timeout: 5), "안내가 금색 날을 말한다")
        sleep(2)
        let day = app.buttons["Monday, June 22, 2026"]
        XCTAssertTrue(day.exists)
        let (r, g, b) = averageColor(day.screenshot().image)
        qaShot(app, "gold-days")
        print("QA| 22일 칸 평균색 \(r) \(g) \(b)")
        XCTAssertGreaterThan(r, b + 15, "안내는 금색이라는데 표시된 날은 금색이 아니다 (R \(r) G \(g) B \(b))")
    }

    /// 자세히 넣는 양식의 길이와 종류 사이에 아무것도 없는 줄이 없다. 뒤에 깔린 화면의 글은 세지 않는다(눌리는 자리에 있는 것만).
    @MainActor
    func testLeaveForm_hasNoEmptyRow() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        app.buttons["Register Leave"].tap()
        app.buttons["Half Day, Type, Note"].tap()
        let half = app.buttons.matching(label(contains: "Half day")).firstMatch
        XCTAssertTrue(half.waitForExistence(timeout: 5))
        func gap() -> CGFloat { app.staticTexts["Leave type"].firstMatch.frame.minY - half.frame.maxY }
        let full = gap()
        qaShot(app, "full-day-form")
        half.tap()
        sleep(3)
        let top = half.frame.maxY, bottom = app.staticTexts["Leave type"].firstMatch.frame.minY
        qaShot(app, "half-day-form")
        print(qaDump(app, "half"))
        let between = (app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
                       + app.textFields.allElementsBoundByIndex + app.switches.allElementsBoundByIndex)
            .filter { $0.frame.minY >= top && $0.frame.maxY <= bottom && $0.isHittable }
            .map { "\($0.label) \($0.frame)" }
        print("QA| 사이에 있는 것: \(between)")
        XCTAssertTrue(!between.isEmpty || bottom - top < 45, "길이와 종류 사이가 \(Int(bottom - top))pt 비어 있다(종일일 때 \(Int(full))pt)")
    }

    private func averageColor(_ image: UIImage) -> (Int, Int, Int) {
        var px = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.interpolationQuality = .medium
        c.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Int(px[0]), Int(px[1]), Int(px[2]))
    }
}
