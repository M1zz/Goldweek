//
//  QADeepTests.swift
//  GoldweekUITests/QA
//
//  지난번에 결과까지 못 본 설정들: 이미 쓴 휴가 한 번에 넣기 · 명절 표시 · 휴가 못 쓰는 기간 · 새 휴가 종류 · 방학 · 교대 근무,
//  그리고 가장 큰 글자에서 휴가 넣기 달력의 요일 이름. 영어 고정, 데모의 '오늘' 은 2026-06-17.
//

import XCTest
import UIKit

final class QADeepTests: QATestCase {

    private func any(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(label(contains: text)).firstMatch
    }

    /// 단추 하나가 탭 막대에 가리면 조금 더 민다.
    private func reveal(_ el: XCUIElement) {
        XCTAssertTrue(scrollTo(el, max: 6), "화면에 있어야 한다: \(el)")
        let tab = app.tabBars.firstMatch
        if tab.exists && el.frame.maxY > tab.frame.minY { app.swipeUp(velocity: .slow) }
    }

    /// 가장 큰 글자에서 휴가 넣기 달력의 요일 이름이 읽힌다. "T…" 로 잘리면 화요일과 목요일의 글자 그림이 같아진다 — 그것으로 가린다.
    /// 잘리지 않는 보통 크기에서 잰 차이를 함께 적어 견준다.
    @MainActor
    func testLargestText_addSheet_weekdayNamesAreReadable() throws {
        func measure(_ size: String) -> Double {
            app = qaLaunchDemo(.en, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
            app.buttons["Register Leave"].tap()
            let tue = app.buttons["Tuesday, June 2, 2026"], thu = app.buttons["Thursday, June 4, 2026"]
            XCTAssertTrue(tue.waitForExistence(timeout: 5))
            sleep(1)
            qaShot(app, "weekday-names-\(size)")
            let shot = XCUIScreen.main.screenshot().image.cgImage!
            let scale = CGFloat(shot.width) / app.windows.firstMatch.frame.width
            // 요일 줄은 날짜 첫 줄 바로 위에 있다. 그 위의 달 이름이 섞이지 않게, 날짜 칸에서 가장 가까운 글자 줄 하나만 잘라 견준다.
            func header(_ day: XCUIElement) -> CGImage {
                let f = day.frame
                let above = shot.cropping(to: CGRect(x: f.minX * scale, y: (f.minY - 70) * scale, width: f.width * scale, height: 68 * scale))!
                let word = above.cropping(to: lowestLine(above, gap: Int(4 * scale)))!
                let cut = word.cropping(to: inkBounds(word))!
                let kept = XCTAttachment(image: UIImage(cgImage: cut))
                kept.name = "weekday-cut-\(size)-\(day.label.prefix(3))"
                kept.lifetime = .keepAlways
                add(kept)
                return cut
            }
            let d = difference(header(tue), header(thu))
            print("QA| \(size): 화 · 목 요일 이름이 다른 정도 \(d)")
            app.terminate()
            return d
        }
        let normal = measure("L")
        let largest = measure("AccessibilityXXXL")
        XCTAssertGreaterThan(normal, 0.15, "보통 크기에서는 Tue 와 Thu 가 달라 보여야 한다(재는 법 확인)")
        XCTAssertGreaterThan(largest, 0.15, "가장 큰 글자에서 화요일과 목요일이 똑같이 T… 로 보인다")
    }

    /// 가장 큰 글자에서도 캘린더 탭의 요일 이름이 잘리지 않고 구별된다(2027-01-02 에 "S… … T… … T… Fri S…" 로 나오던 것을 지킨다).
    /// ① 잘린 글은 자리의 가로세로 비가 보통 크기보다 훨씬 좁아진다 ② 화 · 목, 토 · 일은 잘리면 그림이 같아진다 — 둘 다 본다.
    @MainActor
    func testLargestText_calendarTab_weekdayNamesAreReadable() throws {
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        func measure(_ size: String) -> (ratio: [String: CGFloat], tueThu: Double, satSun: Double) {
            // 켠 뒤 몇 초 있으면 앱이 스스로 창(베타 초대)을 띄워 달력을 덮기도 한다 — 덮였으면 다시 켜서 잰다.
            for _ in 0..<3 {
                app = qaLaunchDemo(.en, tab: 1, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
                XCTAssertTrue(app.staticTexts["Jun 2026"].waitForExistence(timeout: 20), "캘린더가 떠야 한다")
                usleep(700_000)
                // 아래 추천 카드에도 요일이 있다 — 맨 위 달력 것은 가장 위에 있는 것이다.
                let texts = app.staticTexts.matching(NSPredicate(format: "label IN %@", days)).allElementsBoundByIndex.map { ($0.label, $0.frame) }
                let screen = XCUIScreen.main.screenshot()
                let covered = !app.tabBars.firstMatch.isHittable
                let top = texts.map(\.1.midY).min() ?? 0
                let row = Dictionary(texts.filter { $0.1.midY - top < 15 }, uniquingKeysWith: { a, _ in a })
                if covered { app.terminate(); continue }
                let kept = XCTAttachment(screenshot: screen)
                kept.name = "calendar-weekdays-\(size)"; kept.lifetime = .keepAlways
                add(kept)
                XCTAssertEqual(row.count, 7, "\(size): 요일 일곱 개가 한 줄에 있어야 한다: \(row)")
                let shot = screen.image.cgImage!
                let scale = CGFloat(shot.width) / app.windows.firstMatch.frame.width
                func word(_ d: String) -> CGImage {
                    let f = row[d]!
                    let c = shot.cropping(to: CGRect(x: f.minX * scale, y: f.minY * scale, width: f.width * scale, height: f.height * scale))!
                    return c.cropping(to: inkBounds(c))!
                }
                let r = (row.mapValues { $0.width / $0.height }, difference(word("Tue"), word("Thu")), difference(word("Sat"), word("Sun")))
                print("QA| 캘린더 요일 \(size): 비 \(days.map { String(format: "%@ %.2f", $0, r.0[$0]!) }) 화목 \(r.1) 토일 \(r.2)")
                app.terminate()
                return r
            }
            XCTFail("\(size): 세 번 켜도 다른 창이 달력을 덮는다")
            return ([:], 0, 0)
        }
        let normal = measure("L")
        XCTAssertGreaterThan(normal.tueThu, 0.15, "보통 크기에서는 Tue 와 Thu 가 달라 보여야 한다(재는 법 확인)")
        XCTAssertGreaterThan(normal.satSun, 0.15, "보통 크기에서는 Sat 와 Sun 이 달라 보여야 한다(재는 법 확인)")
        continueAfterFailure = true
        for size in ["AccessibilityXL", "AccessibilityXXL", "AccessibilityXXXL"] {
            let big = measure(size)
            for d in days {
                XCTAssertGreaterThan(big.ratio[d] ?? 0, (normal.ratio[d] ?? 9) * 0.85, "\(size): \(d) 가 잘렸다")
            }
            XCTAssertGreaterThan(big.tueThu, 0.15, "\(size): 화요일과 목요일이 똑같이 보인다")
            XCTAssertGreaterThan(big.satSun, 0.15, "\(size): 토요일과 일요일이 똑같이 보인다")
        }
    }

    /// 맨 아래 글자 줄 하나. 아래에서 위로 훑어 글자를 만난 뒤, 빈 줄이 gap 만큼 이어지면 거기서 끊는다.
    private func lowestLine(_ i: CGImage, gap: Int) -> CGRect {
        let w = i.width, h = i.height
        var p = [UInt8](repeating: 0, count: w * h)
        let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        var top: Int?, bottom: Int?
        for y in stride(from: h - 1, through: 0, by: -1) {
            if p[(y * w)..<((y + 1) * w)].contains(where: { $0 < 190 }) {
                if bottom == nil { bottom = y }
                top = y
            } else if let t = top, t - y >= gap { break }
        }
        guard let top, let bottom else { return CGRect(x: 0, y: 0, width: w, height: h) }
        return CGRect(x: 0, y: top, width: w, height: bottom - top + 1)
    }

    /// 글자(바탕보다 어두운 점)가 있는 네모.
    private func inkBounds(_ i: CGImage) -> CGRect {
        let w = i.width, h = i.height
        var p = [UInt8](repeating: 0, count: w * h)
        let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        var box = CGRect.null
        for y in 0..<h { for x in 0..<w where p[y * w + x] < 190 { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) } }
        return box.isNull ? CGRect(x: 0, y: 0, width: w, height: h) : box
    }

    /// '이미 쓴 휴가' 5일을 한 번에 넣으면 남은 연차가 5일 줄고, 다시 켠 내역에도 남는다.
    @MainActor
    func testPastLeave_addFiveDays_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Annual Leave Settings")
        let past = app.buttons["Add Past Leave"]
        XCTAssertTrue(past.waitForExistence(timeout: 5))
        past.tap()
        XCTAssertTrue(app.navigationBars["Add Past Leave"].waitForExistence(timeout: 5))
        app.buttons["5"].tap()
        XCTAssertTrue(app.staticTexts["5 days"].waitForExistence(timeout: 3), "고른 5일이 보여야 한다")
        app.navigationBars["Add Past Leave"].buttons["Confirm"].tap()
        dismissInterruptions()
        XCTAssertTrue(app.navigationBars["Add Past Leave"].waitForNonExistence(timeout: 5), "확인하면 닫혀야 한다")
        goTab(0)
        XCTAssertTrue(app.staticTexts["8 of 20 days used, 8 remaining"].waitForExistence(timeout: 5), "쓴 휴가 3일 → 8일, 남은 연차 13일 → 8일이어야 한다")
        openHistory()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Used, 8 days'")).firstMatch.waitForExistence(timeout: 5), "내역의 사용 합계가 8일이어야 한다")
        relaunchKeepingData()
        openHistory()
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Used, '")).firstMatch.waitForExistence(timeout: 5))
        let five = app.buttons.matching(NSPredicate(format: "label CONTAINS ', 5 days'")).firstMatch
        for _ in 0..<6 where !five.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(five.exists, "다시 켠 내역에도 한 번에 넣은 5일이 있어야 한다")
    }

    /// 명절(디왈리 · 홀리)을 켜면 다시 켠 뒤에도 켜져 있다.
    @MainActor
    func testCulturalFestival_on_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        showAllFeatures()   // 새로 깐 앱은 이 줄을 '모든 기능 보기' 뒤에 둔다 — 앞 시험이 꺼내 둔 것에 기대지 않는다
        openSettingsRow("Country & Language")
        let sw = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Hindu'")).firstMatch
        reveal(sw)
        if sw.value as? String == "1" { sw.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.5)).tap(); sleep(1) }
        sw.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.5)).tap()
        sleep(1)
        XCTAssertEqual(sw.value as? String, "1", "누르면 켜져야 한다")
        relaunchKeepingData()
        openSettingsRow("Country & Language")
        reveal(sw)
        XCTAssertEqual(sw.value as? String, "1", "다시 켠 뒤에도 켜져 있어야 한다")
        sw.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.5)).tap()   // 다음 시험이 물려받지 않게 끈다
    }

    /// 휴가 못 쓰는 기간을 넣으면 목록에 보이고, 다시 켜도 있다.
    @MainActor
    func testBlackoutDates_add_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        func open() {
            showAllFeatures()   // 새로 깐 앱은 이 줄을 '모든 기능 보기' 뒤에 둔다 — 앞 시험이 꺼내 둔 것에 기대지 않는다
            openSettingsRow("Annual Leave Settings")
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Blackout dates'")).firstMatch   // 넣고 나면 뒤에 개수가 붙는다
            XCTAssertTrue(app.navigationBars["Annual Leave Settings"].waitForExistence(timeout: 5))
            reveal(row)
            row.tap()
            XCTAssertTrue(app.navigationBars["Blackout dates"].waitForExistence(timeout: 5))
        }
        open()
        app.buttons["Add Blackout Dates"].tap()
        addNamed("QA Year-end closing", form: "Add Blackout Dates")
        XCTAssertTrue(any("QA Year-end closing").waitForExistence(timeout: 5), "넣은 기간이 목록에 보여야 한다")
        relaunchKeepingData()
        open()
        XCTAssertTrue(any("QA Year-end closing").waitForExistence(timeout: 5), "다시 켠 뒤에도 그 기간이 있어야 한다")
    }

    /// 새 휴가 종류를 만들면 다시 켠 뒤에도 있고, 휴가 넣기에서 고를 수 있다.
    @MainActor
    func testNewLeaveType_survivesRelaunch_andIsSelectable() throws {
        app = qaLaunchDemo(.en)
        showAllFeatures()   // 새로 깐 앱은 이 줄을 '모든 기능 보기' 뒤에 둔다 — 앞 시험이 꺼내 둔 것에 기대지 않는다
        openSettingsRow("Annual Leave Settings")
        let types = app.buttons["Leave Types & Colors"]
        XCTAssertTrue(app.navigationBars["Annual Leave Settings"].waitForExistence(timeout: 5))
        reveal(types)
        types.tap()
        XCTAssertTrue(app.buttons["New Type"].waitForExistence(timeout: 5))
        app.buttons["New Type"].tap()
        addNamed("QA Refresh", form: "New Type")
        XCTAssertTrue(any("QA Refresh").waitForExistence(timeout: 5), "만든 종류가 목록에 보여야 한다")
        relaunchKeepingData()
        goTab(0)
        app.buttons["Register Leave"].tap()
        XCTAssertTrue(app.buttons["Half Day, Type, Note"].waitForExistence(timeout: 5))
        app.buttons["Half Day, Type, Note"].tap()
        XCTAssertTrue(app.staticTexts["Leave type"].firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        qaShot(app, "new-type-form")
        if !any("QA Refresh").exists { app.buttons.matching(label(contains: "Annual")).firstMatch.tap(); sleep(1) }
        XCTAssertTrue(any("QA Refresh").waitForExistence(timeout: 5), "휴가 넣기에서 새 종류를 고를 수 있어야 한다")
        qaShot(app, "new-type-menu")
        // 만든 종류는 데모로 다시 켜도 남는다(탭도 하나 늘어난다) — 다음 시험이 물려받지 않게 지운다.
        app.terminate()
        app = qaLaunchPlain(.en)
        openSettingsRow("Annual Leave Settings")
        XCTAssertTrue(app.navigationBars["Annual Leave Settings"].waitForExistence(timeout: 5))
        reveal(types)
        types.tap()
        let made = app.buttons.matching(label(contains: "QA Refresh"))
        for _ in 0..<4 where made.firstMatch.waitForExistence(timeout: 3) {
            made.firstMatch.swipeLeft()
            if app.buttons["Delete"].firstMatch.waitForExistence(timeout: 2) { app.buttons["Delete"].firstMatch.tap(); sleep(1) }
            if app.alerts.buttons["Delete"].exists { app.alerts.buttons["Delete"].tap(); sleep(1) }
        }
        qaShot(app, "new-type-deleted")
        XCTAssertFalse(made.firstMatch.exists, "만든 종류를 밀어서 지울 수 있어야 한다")
    }

    /// 방학을 넣으면 목록에 보이고, 다시 켜도 있다.
    @MainActor
    func testSchoolBreak_add_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openSettingsRow("Holidays & Breaks")
        let add = app.buttons["Add Break"]
        XCTAssertTrue(app.navigationBars["Holidays & Breaks"].waitForExistence(timeout: 5))
        reveal(add)
        add.tap()
        addNamed("QA Summer Break", form: "Add Break")
        XCTAssertTrue(any("QA Summer Break").waitForExistence(timeout: 5), "넣은 방학이 목록에 보여야 한다")
        relaunchKeepingData()
        openSettingsRow("Holidays & Breaks")
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        for _ in 0..<8 where !any("QA Summer Break").exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(any("QA Summer Break").exists, "다시 켠 뒤에도 방학이 있어야 한다")
    }

    /// 남은 연차 이월을 5일까지로 바꾸면 다시 켠 뒤에도 그대로다.
    @MainActor
    func testCarryOver_setting_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        showAllFeatures()   // 새로 깐 앱은 이 줄을 '모든 기능 보기' 뒤에 둔다 — 앞 시험이 꺼내 둔 것에 기대지 않는다
        openSettingsRow("Annual Leave Settings")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Carry Over Unused Leave'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        reveal(row)
        row.tap()
        XCTAssertTrue(app.buttons["Up to 5 days"].waitForExistence(timeout: 4))
        app.buttons["Up to 5 days"].tap()
        XCTAssertTrue(app.buttons["Carry Over Unused Leave, Up to 5 days"].waitForExistence(timeout: 4), "고른 값이 보여야 한다")
        relaunchKeepingData()
        openSettingsRow("Annual Leave Settings")
        XCTAssertTrue(app.buttons["Carry Over Unused Leave, Up to 5 days"].waitForExistence(timeout: 5), "다시 켠 뒤에도 5일까지여야 한다")
        reveal(row)
        row.tap()
        app.buttons["Off"].firstMatch.tap()   // 다음 시험이 물려받지 않게 되돌린다
    }

    /// 교대 근무를 고르면 근무표로 가는 줄이 나오고 열리며, 다시 켠 뒤에도 교대 근무다.
    @MainActor
    func testShiftWork_opensSchedule_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        func row(_ t: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t)).firstMatch }
        openSettingsRow("Country & Language")
        XCTAssertTrue(row("Shift work").waitForExistence(timeout: 5))
        row("Shift work").tap()
        let schedule = app.buttons["Shift schedule"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 4), "교대 근무면 근무표 줄이 나와야 한다")
        reveal(schedule)
        schedule.tap()
        XCTAssertTrue(app.navigationBars["Country & Language"].waitForNonExistence(timeout: 5), "근무표 화면이 열려야 한다")
        sleep(1)
        qaShot(app, "shift-schedule")
        print(qaDump(app, "shift-schedule"))
        relaunchKeepingData()
        openSettingsRow("Country & Language")
        XCTAssertTrue(row("Shift work").waitForExistence(timeout: 5))
        XCTAssertTrue(row("Shift work").isSelected, "다시 켠 뒤에도 교대 근무여야 한다")
        row("Fixed schedule").tap()   // 다음 시험이 물려받지 않게 되돌린다
        XCTAssertTrue(row("Fixed schedule").isSelected)
    }

    private func openTimeMachine() {
        openSettingsRow("Data Management")
        XCTAssertTrue(app.buttons["Time Machine"].waitForExistence(timeout: 5))
        app.buttons["Time Machine"].tap()
        XCTAssertTrue(app.navigationBars["Time Machine"].waitForExistence(timeout: 5))
        sleep(1)
    }

    private func points() -> [String] {
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Leave: '")).allElementsBoundByIndex.map(\.label)
    }

    /// 보통으로 켠 앱에서 2027-01-15 하루를 넣는다.
    private func addJanuary15() {
        goTab(0)
        app.buttons["Register Leave"].tap()
        let day = app.buttons["Friday, January 15, 2027"]
        XCTAssertTrue(day.waitForExistence(timeout: 5))
        day.tap()
        sleep(1)
        // 첫 누름이 늘 새 시작일이다 — 한 번 누르면 그 날 하루만 골라져야 한다.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 day of leave'")).firstMatch.waitForExistence(timeout: 3), "한 번 누르면 하루만 골라져야 한다")
        app.buttons["Save"].tap()
        dismissInterruptions()
        XCTAssertTrue(app.staticTexts["0 of 20 days used, 19 remaining"].waitForExistence(timeout: 5), "하루를 넣었으면 19일이 남아야 한다")
    }

    /// 타임머신의 '지금 지점 만들기' 를 누르면 목록에 지점이 하나 생긴다(데모가 아닌 보통 앱에서).
    @MainActor
    func testTimeMachine_createNow_addsPoint() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        relaunchKeepingData()
        addJanuary15()
        openTimeMachine()
        let before = points()
        app.buttons["Create Snapshot Now"].tap()
        sleep(3)
        qaShot(app, "time-machine-after-create")
        print("QA| 앞 \(before.prefix(3)) 뒤 \(points().prefix(3)) 알림 \(app.alerts.count)")
        XCTAssertNotEqual(points(), before, "누르면 새 지점이 목록에 보여야 한다")
    }

    /// 타임머신: 휴가를 하나 더 넣은 뒤 그 앞 지점으로 되돌리면, 넣은 휴가가 사라지고 다시 켜도 그대로다.
    @MainActor
    func testTimeMachine_restoresEarlierPoint() throws {
        app = qaLaunchDemo(.en)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        relaunchKeepingData()
        addJanuary15()
        openTimeMachine()
        let earlier = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Leave: 4'")).firstMatch
        XCTAssertTrue(earlier.waitForExistence(timeout: 5), "휴가 4건이던 지점이 있어야 한다")
        earlier.tap()
        XCTAssertTrue(app.alerts.buttons["Restore"].waitForExistence(timeout: 4), "되돌리기 전에 물어야 한다")
        app.alerts.buttons["Restore"].tap()
        sleep(2)
        if app.alerts.firstMatch.exists { app.alerts.buttons.firstMatch.tap() }
        goTab(0)
        XCTAssertTrue(app.staticTexts["0 of 20 days used, 20 remaining"].waitForExistence(timeout: 6), "되돌리면 넣은 휴가가 사라져 20일이어야 한다")
        relaunchKeepingData()
        XCTAssertTrue(app.staticTexts["0 of 20 days used, 20 remaining"].waitForExistence(timeout: 6), "다시 켠 뒤에도 되돌린 그대로여야 한다")
    }

    /// 이름 칸을 채우고 더하기(저장)를 누른다.
    private func addNamed(_ text: String, form: String) {
        let bar = app.navigationBars[form]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "'\(form)' 양식이 떠야 한다")
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 3), "이름 칸이 있어야 한다")
        name.tap()
        name.typeText(text)
        let ok = bar.buttons.matching(NSPredicate(format: "label == 'Add' OR label == 'Save'")).firstMatch
        XCTAssertTrue(ok.isEnabled, "이름을 적으면 저장할 수 있어야 한다")
        ok.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "저장하면 양식이 닫혀야 한다")
    }

    private func difference(_ x: CGImage, _ y: CGImage) -> Double {
        let w = 60, h = 60
        func px(_ i: CGImage) -> [UInt8] {
            var p = [UInt8](repeating: 0, count: w * h)
            let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            return p
        }
        let a = px(x), b = px(y)
        return Double(zip(a, b).filter { abs(Int($0) - Int($1)) > 60 }.count) / Double(w * h)
    }
}
