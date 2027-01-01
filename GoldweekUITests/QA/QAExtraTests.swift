//
//  QAExtraTests.swift
//  GoldweekUITests/QA
//
//  큰 글자에서도 날짜를 고를 수 있는가 · 고치기의 메모가 남는가 · 캘린더에서 휴가를 고칠 수 있는가.
//  영어 고정, 데모의 '오늘' 은 2026-06-17.
//

import XCTest
import UIKit

final class QAExtraTests: QATestCase {

    /// 가장 큰 글자에서도 휴가 넣기의 날짜 칸이 화면 안에 겹치지 않게 놓이고, 눌러서 저장까지 된다.
    /// (글자가 잘리는지는 남긴 그림으로 본다)
    @MainActor
    func testLargestText_addSheet_daysFitAndSave() throws {
        app = qaLaunchDemo(.en, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let add = app.buttons["Register Leave"]
        XCTAssertTrue(add.waitForExistence(timeout: 5) && scrollTo(add))
        add.tap()
        let days = ["Monday, June 22, 2026", "Tuesday, June 23, 2026", "Wednesday, June 24, 2026"].map { app.buttons[$0] }
        XCTAssertTrue(days[0].waitForExistence(timeout: 5))
        sleep(1)
        qaShot(app, "largest-text-add-sheet")
        let screen = app.windows.firstMatch.frame
        for d in days { XCTAssertTrue(screen.contains(d.frame), "날짜 칸이 화면 밖으로 나갔다: \(d.label) \(d.frame)") }
        XCTAssertFalse(days[0].frame.insetBy(dx: 1, dy: 1).intersects(days[1].frame.insetBy(dx: 1, dy: 1)), "날짜 칸이 겹친다")
        XCTAssertTrue(scrollTo(days[1], max: 4), "날짜를 누를 수 있어야 한다")
        days[1].tap()
        let save = app.buttons["Save"]
        XCTAssertTrue(scrollTo(save, max: 4), "저장을 누를 수 있어야 한다")
        save.tap()
        dismissInterruptions()
        relaunchKeepingData()
        openHistory()
        XCTAssertTrue(historyRow("6/23(Tue)").waitForExistence(timeout: 5), "큰 글자에서 넣은 휴가가 다시 켠 내역에 있어야 한다")
    }

    /// 휴가 고치기에서 적은 메모가 다시 켠 뒤에도 그대로다.
    @MainActor
    func testEditLeave_memo_survivesRelaunch() throws {
        app = qaLaunchDemo(.en)
        openHistory()
        XCTAssertTrue(historyRow("7/1(Wed)").waitForExistence(timeout: 5))
        historyRow("7/1(Wed)").tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForExistence(timeout: 5))
        let memo = app.descendants(matching: .any).matching(NSPredicate(format: "elementType == %d OR elementType == %d",
            XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue)).firstMatch
        XCTAssertTrue(scrollTo(memo, max: 5), "메모 칸이 있어야 한다")
        memo.tap()
        memo.typeText("QA trip memo")
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForNonExistence(timeout: 5), "저장하면 내역으로 돌아와야 한다")
        relaunchKeepingData()
        openHistory()
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        XCTAssertTrue(historyRow("7/1(Wed)").waitForExistence(timeout: 5))
        historyRow("7/1(Wed)").tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForExistence(timeout: 5))
        XCTAssertTrue(scrollTo(memo, max: 5))
        XCTAssertTrue((memo.value as? String ?? "").contains("QA trip memo"), "적은 메모가 남아야 한다: \(memo.value ?? "")")
    }

    /// 큰 글자에서도 휴가 넣기의 날짜가 읽힌다. 글자가 "…" 로 잘리면 23일과 24일 칸의 그림이 똑같아진다 — 그것으로 가린다.
    @MainActor
    func testLargeText_addSheet_datesAreReadable() throws {
        var bad: [String] = []
        for size in ["XXXL", "AccessibilityM", "AccessibilityXL", "AccessibilityXXL", "AccessibilityXXXL"] {
            app = qaLaunchDemo(.en, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
            let add = app.buttons["Register Leave"]
            XCTAssertTrue(add.waitForExistence(timeout: 5))
            add.tap()
            let a = app.buttons["Tuesday, June 23, 2026"], b = app.buttons["Wednesday, June 24, 2026"]
            XCTAssertTrue(a.waitForExistence(timeout: 5))
            let save = app.buttons["Save"]
            for _ in 0..<4 where a.frame.maxY > save.frame.minY - 20 { app.swipeUp(velocity: .slow) }
            sleep(1)
            qaShot(app, "add-sheet-\(size)")
            let d = difference(a.screenshot().image, b.screenshot().image)
            print("QA| \(size): 23일과 24일 칸이 다른 정도 \(d)")
            if d < 0.01 { bad.append(size) }
            app.terminate()
        }
        XCTAssertTrue(bad.isEmpty, "이 글자 크기에서 날짜가 … 로 잘려 읽을 수 없다: \(bad)")
    }

    /// 캘린더에서 휴가가 든 날을 눌러 고치고, 다시 켠 뒤에도 고친 그대로다.
    @MainActor
    func testCalendar_editLeaveFromDate_survivesRelaunch() throws {
        app = qaLaunchDemo(.en, tab: 1)
        XCTAssertTrue(app.buttons["Next month"].waitForExistence(timeout: 20))
        app.buttons["Next month"].tap()
        XCTAssertTrue(app.staticTexts["Jul 2026"].waitForExistence(timeout: 4))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1, Annual'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Wednesday, July 1, 2026"].waitForExistence(timeout: 4))
        app.buttons["Edit"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForExistence(timeout: 5), "누른 날의 휴가 고치기가 열려야 한다")
        app.buttons["Half day"].tap()
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Leave"].waitForNonExistence(timeout: 5))
        relaunchKeepingData()
        openHistory()
        if app.buttons["2026"].waitForExistence(timeout: 3) { app.buttons["2026"].tap() }
        XCTAssertTrue(historyRow("7/1(Wed)").waitForExistence(timeout: 5))
        XCTAssertTrue(historyRow("7/1(Wed)").label.contains("0.5 day"), "고친 반차로 남아야 한다: \(historyRow("7/1(Wed)").label)")
    }

    /// 두 그림에서 눈에 띄게 다른 점의 비율(0~1).
    private func difference(_ x: UIImage, _ y: UIImage) -> Double {
        let w = 60, h = 60
        func px(_ i: UIImage) -> [UInt8] {
            var p = [UInt8](repeating: 0, count: w * h)
            let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            c.draw(i.cgImage!, in: CGRect(x: 0, y: 0, width: w, height: h))
            return p
        }
        let a = px(x), b = px(y)
        return Double(zip(a, b).filter { abs(Int($0) - Int($1)) > 60 }.count) / Double(w * h)
    }
}
