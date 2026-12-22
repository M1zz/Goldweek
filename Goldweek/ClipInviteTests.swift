//
//  ClipInviteTests.swift
//  Goldweek
//
//  친구에게 보내는 앱 클립 링크 — 연휴가 그대로 돌아오고, 친구의 연차 셈이 맞고, 이상한 링크는 버린다.
//

import XCTest
@testable import Goldweek

final class ClipInviteTests: XCTestCase {
    private let calendar = ClipInvite.calendar
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d))! }
    private let base = "https://appclip.apple.com/id?p=com.Ysoup.LeaveWise.Clip"

    /// 2027-05-01(토) ~ 05-09(일), 5일 어린이날 · 7일 쉬는 날 — 주말 4일 · 공휴일 2일 · 연차 3일.
    private var may: ClipInvite {
        ClipInvite(start: day(2027, 5, 1), days: 9, holidays: [4, 6], weekends: [0, 1, 7, 8], title: "어린이날 + 연휴")!
    }

    func testLinkRoundTripsTheBreak() throws {
        let url = may.url
        XCTAssertEqual(url.host, "appclip.apple.com")
        XCTAssertTrue(url.absoluteString.hasPrefix(base + "&s=20270501&d=9"))
        let back = try XCTUnwrap(ClipInvite(url: url))
        XCTAssertEqual(back, may)
        XCTAssertEqual(back.title, "어린이날 + 연휴")
        XCTAssertEqual(back.end, day(2027, 5, 9))
    }

    func testLeaveCounts() {
        XCTAssertEqual(may.leaveDays, 3)
        XCTAssertEqual(may.senderWorkdays, [2, 3, 4, 5, 6])
        XCTAssertEqual(may.leaveDays(workdays: [2, 3, 4, 5, 6]), 3)
        // 토요일에도 일하는 친구: 토요일 두 번이 더 든다
        XCTAssertEqual(may.leaveDays(workdays: [2, 3, 4, 5, 6, 7]), 5)
        // 월 · 화만 일하는 친구: 3일(월) · 4일(화)
        XCTAssertEqual(may.leaveDays(workdays: [2, 3]), 2)
    }

    func testRejectsOddLinks() {
        XCTAssertNil(ClipInvite(url: URL(string: "https://example.com/id?s=20270501&d=9")))
        XCTAssertNil(ClipInvite(url: URL(string: base)))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=20270231&d=3")))      // 없는 날
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=2027051&d=3")))       // 자릿수
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=20270501&d=0")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=20270501&d=61")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=20270501&d=3&h=5")))  // 연휴 밖 날
        XCTAssertNil(ClipInvite(url: URL(string: base + "&s=20270501&d=3&w=a")))
        // 제목은 40자로 자르고, 제어 글자는 걷어 낸다
        let long = ClipInvite(url: URL(string: base + "&s=20270501&d=3&t=" + String(repeating: "a", count: 90) + "%0A"))
        XCTAssertEqual(long?.title?.count, 40)
    }
}
