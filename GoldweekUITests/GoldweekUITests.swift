//
//  GoldweekUITests.swift
//  GoldweekUITests
//
//  실제 앱을 띄워 핵심 흐름을 한 바퀴 돈다 — 현황 → 캘린더 → 설정 → 새로운 기능.
//  데모 데이터는 스크린샷 모드(-screenshotMode, DEBUG 전용)가 채운다: 저장소를 비우고 언어에 맞는 기록을 넣는다.
//

import XCTest

final class GoldweekUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func launchApp(tab: Int = 0) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotMode", "YES", "-screenshotTab", "\(tab)",
                               "-appLanguage", "en", "-AppleLanguages", "(en)", "-uiTesting",
                               "-LeeoSaleOff", "YES"]   // 할인 전면 배너가 화면을 덮어 단추를 가린다
        app.launch()
        return app
    }

    /// 탭을 오가고, 설정에서 "새로운 기능" 을 열었다 닫는다.
    @MainActor
    func testCoreFlow() throws {
        let app = launchApp()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 15), "탭 막대가 떠야 한다")

        tabBar.buttons["Calendar"].tap()
        XCTAssertTrue(app.buttons["Next month"].waitForExistence(timeout: 5), "캘린더에 다음 달 단추가 있어야 한다")
        app.buttons["Next month"].tap()

        tabBar.buttons["Settings"].tap()
        // 설정은 묶음 줄만 보인다 — 새로운 기능은 '도움말 · 지원' 안쪽
        let supportLink = app.buttons["Help · Support"]
        var linkSwipes = 0
        while !supportLink.isHittable && linkSwipes < 10 {
            app.swipeUp()
            linkSwipes += 1
        }
        XCTAssertTrue(supportLink.isHittable, "설정에 도움말 · 지원 줄이 있어야 한다")
        supportLink.tap()

        let whatsNew = app.buttons["What’s New"]
        var swipes = 0
        while !whatsNew.isHittable && swipes < 15 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(whatsNew.isHittable, "설정 > 도움말 · 지원에 새로운 기능이 있어야 한다")
        whatsNew.tap()

        let continueButton = app.buttons["Continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5), "새로운 기능 시트가 열려야 한다")
        continueButton.tap()
        XCTAssertTrue(whatsNew.waitForExistence(timeout: 5), "닫으면 도움말 · 지원으로 돌아와야 한다")
    }

    /// 휴가 넣기 > 지난 휴가: 여러 날을 골라 한 번에 넣는다.
    @MainActor
    func testAddPastLeaveInOneGo() throws {
        let app = launchApp()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        let add = app.buttons["Register Leave"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "현황에 휴가 추가 단추가 있어야 한다")
        add.tap()

        let past = app.buttons["Already taken"]
        XCTAssertTrue(past.waitForExistence(timeout: 5), "휴가 넣기 위에 '지난 휴가'가 있어야 한다")
        past.tap()
        app.buttons["Previous month"].tap()
        attachScreenshot(app, "past-empty")

        // 지난달의 고를 수 있는 날 두 개를 누른다 (날짜 칸의 이름은 "Friday, May 1, 2026").
        // 스크린샷 모드는 앱의 '오늘' 을 2026-06-17 로 고정한다(ScreenshotMode.fixedNow) — 지난달은 늘 5월이다.
        let monthName = "May"
        let days = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", " \(monthName) "))
            .allElementsBoundByIndex.filter { $0.isEnabled }
        XCTAssertGreaterThanOrEqual(days.count, 2, "지난달에 고를 수 있는 날이 있어야 한다")
        days[0].tap()
        days[days.count - 1].tap()
        XCTAssertTrue(app.staticTexts["2 days taken"].waitForExistence(timeout: 3), "고른 날 수가 보여야 한다")
        attachScreenshot(app, "past-picked")

        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Added 2 days you took off"].waitForExistence(timeout: 5), "한 번에 저장돼야 한다")
        attachScreenshot(app, "past-saved")
    }

    /// 휴가 넣기 > 자세히: "쉬려고 쓴 휴가" 토글이 있고, 출장을 고르면 꺼진다 (휴식 알림의 마지막 휴식)
    @MainActor
    func testLeaveIsRestToggle() throws {
        let app = launchApp()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        app.buttons["Register Leave"].tap()
        let more = app.buttons["Half Day, Type, Note"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "빠른 추가에 자세히 단추가 있어야 한다")
        more.tap()

        let toggle = app.switches["Taken to rest"]
        var swipes = 0
        while !toggle.isHittable && swipes < 8 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(toggle.isHittable, "휴가 양식에 쉬려고 쓴 휴가 토글이 있어야 한다")
        XCTAssertEqual(toggle.value as? String, "1", "연차는 기본으로 쉼")
        attachScreenshot(app, "rest-toggle")
    }

    private func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// 첫 화면(현황)의 접근성 자동 점검.
    @MainActor
    func testAccessibilityAuditOnHome() throws {
        let app = launchApp()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        let tabBarFrame = app.tabBars.firstMatch.frame
        try app.performAccessibilityAudit { issue in
            // 탭 막대(반투명 유리) 뒤로 비쳐 보이는 목록 글자는 막대 색과 섞여 대비가 낮게 잰다.
            // 스크롤하면 막대 위로 올라오는 글자라, 막대와 겹친 것의 대비만 거른다.
            if issue.auditType == .contrast, let element = issue.element,
               element.frame.intersects(tabBarFrame) {
                return true
            }
            // ViewThatFits 안의 글자 — 현황 카드 범례("Used 8 days" · "Planned 4 days" · "Left 8 days")와
            // 다음 휴가("in 19 days · Dec 23") — 는 글자 스타일(.footnote · .title3)이라 크기를 따라 커지지만,
            // ViewThatFits 가 가로 · 세로 두 벌을 재는 탓에 점검이 "크기가 안 바뀐다" 로 잘못 본다.
            // "현황에 모아 볼까요?" 카드의 두 단추(Show · No thanks, HomeOfferCard)도 같은 ViewThatFits 안의 .body 글자다.
            // 이 글자들은 낱말 사이가 줄바꿈 없는 공백(U+00A0)이라 보통 공백으로 바꿔 견준다.
            if issue.auditType == .dynamicType,
               let label = issue.element?.label.replacingOccurrences(of: "\u{00A0}", with: " "),
               ["Used ", "Planned ", "Left ", "in ", "Today", "Show", "No thanks"].contains(where: label.hasPrefix) {
                return true
            }
            // 그 밖에 걸러내는 것은 '거의 통과(nearly passed)' 한 대비 하나뿐이다.
            // 시스템 보조 글자색(.secondary · secondaryLabel)이 흰 카드 위에서 4.5:1 에 살짝 못 미친다고
            // 나오는 것으로, 애플 기본 색이고 '대비 증가' 를 켜면 시스템이 진하게 바꾼다.
            // 진짜로 대비가 모자란 것(그냥 'Contrast failed')·잘린 글자·라벨 없는 단추는 그대로 실패로 둔다.
            return issue.auditType == .contrast && issue.compactDescription.localizedCaseInsensitiveContains("nearly passed")
        }
    }
}
