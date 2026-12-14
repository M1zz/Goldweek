//
//  QASupport.swift
//  GoldweekUITests/QA
//
//  분리된 QA 세션이 쓰는 공통 도구. 앱 소스를 보지 않고 화면만으로 확인한다.
//

import XCTest

enum QALang {
    case ko, en

    var args: [String] {
        switch self {
        case .ko: return ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-appLanguage", "ko"]
        case .en: return ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-appLanguage", "en"]
        }
    }
}

extension XCTestCase {

    /// 데모 자료가 든 깨끗한 상태로 켠다(스크린샷 모드: 저장소를 비우고 예시 기록을 넣는다. 오늘은 2026-06-17 로 고정).
    func qaLaunchDemo(_ lang: QALang = .en, tab: Int = 0, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotMode", "YES", "-screenshotTab", "\(tab)", "-uiTesting", "-LeeoSaleOff", "YES"]
            + lang.args + extra
        app.launch()
        return app
    }

    /// 스크린샷 모드 없이 — 저장된 것을 그대로 두고 켠다(다시 켜도 남는지 볼 때).
    func qaLaunchPlain(_ lang: QALang = .en, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-LeeoSaleOff", "YES"] + lang.args + extra
        app.launch()
        return app
    }

    func qaShot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// 화면 계층을 짧게 적는다(글 · 식별자 · 값이 있는 것만).
    func qaDump(_ app: XCUIApplication, _ title: String = "") -> String {
        guard let snap = try? app.snapshot() else { return "QA| (snapshot 실패)" }
        var lines: [String] = ["QA| ==== dump \(title)"]
        func walk(_ e: XCUIElementSnapshot, _ depth: Int) {
            let label = e.label
            let id = e.identifier
            let value = (e.value as? String) ?? (e.value.map { "\($0)" } ?? "")
            if !label.isEmpty || !id.isEmpty || !value.isEmpty {
                let f = e.frame
                lines.append("QA| \(String(repeating: " ", count: min(depth, 12)))[\(qaTypeName(e.elementType))] '\(label)' id=\(id) v=\(value) en=\(e.isEnabled ? 1 : 0) sel=\(e.isSelected ? 1 : 0) (\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height)))")
            }
            for c in e.children { walk(c, depth + 1) }
        }
        walk(snap, 0)
        return lines.joined(separator: "\n")
    }

    /// 보일 때까지 위로 민다.
    @discardableResult
    func qaScrollTo(_ element: XCUIElement, in app: XCUIApplication, max: Int = 12) -> Bool {
        var n = 0
        while !(element.exists && element.isHittable) && n < max {
            app.swipeUp(velocity: .slow)
            n += 1
        }
        return element.exists && element.isHittable
    }

    /// 시스템 알림창(알림 허용 등)이 떠 있으면 닫는다.
    func qaDismissSystemAlerts() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<3 {
            let alert = sb.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1) else { return }
            let buttons = alert.buttons
            // 마지막 단추가 보통 '허용' — 앱이 권한을 받은 상태로 본다.
            buttons.element(boundBy: buttons.count - 1).tap()
        }
    }
}

func qaTypeName(_ t: XCUIElement.ElementType) -> String {
    switch t {
    case .application: return "app"
    case .window: return "win"
    case .button: return "btn"
    case .staticText: return "txt"
    case .textField: return "field"
    case .secureTextField: return "secure"
    case .textView: return "textview"
    case .image: return "img"
    case .cell: return "cell"
    case .switch: return "switch"
    case .toggle: return "toggle"
    case .slider: return "slider"
    case .stepper: return "stepper"
    case .picker: return "picker"
    case .pickerWheel: return "wheel"
    case .segmentedControl: return "seg"
    case .navigationBar: return "nav"
    case .tabBar: return "tabbar"
    case .alert: return "alert"
    case .sheet: return "sheet"
    case .link: return "link"
    case .scrollView: return "scroll"
    case .table: return "table"
    case .collectionView: return "coll"
    case .datePicker: return "datepicker"
    case .menu: return "menu"
    case .menuItem: return "menuitem"
    case .other: return "other"
    case .keyboard: return "kbd"
    case .key: return "key"
    case .popover: return "popover"
    default: return "t\(t.rawValue)"
    }
}
