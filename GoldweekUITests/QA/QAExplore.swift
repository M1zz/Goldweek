//
//  QAExplore.swift
//  GoldweekUITests/QA
//
//  화면을 알아보는 도구(단언 없음). 환경변수 QA_SCRIPT 에 적힌 명령을 차례로 따른다.
//  QA_SCRIPT 가 없으면 아무것도 하지 않고 건너뛴다 — 보통 실행에서는 돌지 않는다.
//
//  명령(";;" 로 나눔): demo ko|en [tab] · plain ko|en · terminate · home · tap <글/식별자> · tapc <글 일부> ·
//  fresh ko|en (언어 말고는 아무 인자 없이 켠다 — 첫 안내 보기) · auto <n> (맨 아래 단추를 눌러 가며 n 화면 적기) · tab <n> · up · down · left · right · dump [제목] · shot <이름> · type <글> · wait <초> · sys · back · at <x> <y>
//

import XCTest

final class QAExplore: XCTestCase {

    @MainActor
    func testExplore() throws {
        guard let script = ProcessInfo.processInfo.environment["QA_SCRIPT"], !script.isEmpty else {
            throw XCTSkip("QA_SCRIPT 없음")
        }
        continueAfterFailure = true
        var app = XCUIApplication()
        for raw in script.components(separatedBy: ";;") {
            let cmd = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cmd.isEmpty else { continue }
            let parts = cmd.split(separator: " ", maxSplits: 1).map(String.init)
            let op = parts[0]
            let arg = parts.count > 1 ? parts[1] : ""
            print("QA| >> \(cmd)")
            switch op {
            case "demo", "plain":
                let a = arg.split(separator: " ").map(String.init)
                let lang: QALang = (a.first == "ko") ? .ko : .en
                let extra = Array(a.dropFirst(op == "demo" ? 2 : 1))
                if op == "demo" {
                    app = qaLaunchDemo(lang, tab: Int(a.count > 1 ? a[1] : "0") ?? 0, extra: extra)
                } else {
                    app = qaLaunchPlain(lang, extra: extra)
                }
                sleep(3)
            case "fresh":
                app = XCUIApplication()
                app.launchArguments = (arg.hasPrefix("ko") ? QALang.ko : QALang.en).args
                app.launch()
                sleep(3)
            case "auto":
                for step in 0..<(Int(arg) ?? 10) {
                    qaDismissSystemAlerts()
                    print(qaDump(app, "auto \(step)"))
                    qaShot(app, "auto-\(step)")
                    if app.tabBars.firstMatch.exists && app.tabBars.firstMatch.isHittable { break }
                    let bottom = app.buttons.allElementsBoundByIndex
                        .filter { $0.isEnabled && $0.isHittable && $0.frame.width > 150 }
                        .max { $0.frame.maxY < $1.frame.maxY }
                    guard let bottom else { print("QA| !! 누를 단추 없음"); break }
                    print("QA| auto 누름: \(bottom.label)")
                    bottom.tap()
                    sleep(2)
                }
            case "home":
                XCUIDevice.shared.press(.home)
            case "terminate":
                app.terminate()
            case "tap":
                let el = find(app, NSPredicate(format: "label == %@ OR identifier == %@", arg, arg))
                tap(el, cmd)
            case "tapc":
                let el = find(app, NSPredicate(format: "label CONTAINS %@", arg))
                tap(el, cmd)
            case "tab":
                let b = app.tabBars.firstMatch.buttons.element(boundBy: Int(arg) ?? 0)
                tap(b.exists ? b : nil, cmd)
            case "up": app.swipeUp(velocity: .slow)
            case "down": app.swipeDown(velocity: .slow)
            case "drag":   // drag <x1> <y1> <x2> <y2> (0~1) — 민 자리를 정해서 천천히 끈다
                let a = arg.split(separator: " ").compactMap { Double($0) }
                if a.count == 4 {
                    app.coordinate(withNormalizedOffset: CGVector(dx: a[0], dy: a[1]))
                        .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: a[2], dy: a[3])))
                }
            case "left": app.swipeLeft()
            case "right": app.swipeRight()
            case "dump": print(qaDump(app, arg))
            case "shot": qaShot(app, arg)
            case "type": app.typeText(arg)
            case "wait": sleep(UInt32(arg) ?? 1)
            case "sys": qaDismissSystemAlerts()
            case "back":
                let b = app.navigationBars.buttons.firstMatch
                tap(b.exists ? b : nil, cmd)
            case "at":
                let a = arg.split(separator: " ").compactMap { Double($0) }
                if a.count == 2 {
                    app.coordinate(withNormalizedOffset: CGVector(dx: a[0], dy: a[1])).tap()
                }
            default:
                print("QA| ?? 모르는 명령 \(op)")
            }
            usleep(600_000)
        }
    }

    private func find(_ app: XCUIApplication, _ p: NSPredicate) -> XCUIElement? {
        for q in [app.buttons, app.switches, app.cells, app.staticTexts, app.links, app.textFields, app.images, app.otherElements] {
            let m = q.matching(p)
            let first = m.firstMatch
            if first.waitForExistence(timeout: 0.5) {
                // 눌리는 것을 먼저
                for el in m.allElementsBoundByIndex.prefix(6) where el.isHittable { return el }
                return first
            }
        }
        return nil
    }

    private func tap(_ el: XCUIElement?, _ cmd: String) {
        guard let el else { print("QA| !! 못 찾음: \(cmd)"); return }
        if el.isHittable {
            el.tap()
        } else {
            let app = XCUIApplication()
            var n = 0
            while !el.isHittable && n < 8 { app.swipeUp(velocity: .slow); n += 1 }
            if el.isHittable { el.tap() } else { print("QA| !! 안 눌림(가려짐): \(cmd)") }
        }
    }
}
