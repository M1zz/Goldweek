//
//  MaturityFeatureTests.swift
//  Goldweek
//
//  2.4.1 에 더한 것 — 내 혜택 셈 · 새로운 기능을 누구에게 띄우나 · 새 문구 23개 언어.
//  수익화 — 무료 한도 미리 알림 · 응원(팁) 부탁 순간 · 선물 · 팁 상품이 Pro 를 열지 않는가.
//

import Foundation
import XCTest
import LeeoKit
@testable import Goldweek
import GoldweekCore

final class MaturityFeatureTests: XCTestCase {

    private let cal = Calendar.app

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d))!
    }

    // MARK: - 내 혜택

    /// 한 추천은 쉬는 날을 사이에 두고 여러 기록으로 나뉘지만 제목이 같다 → 한 개로 센다.
    func testRecommendedPlansGroupBySplitSegments() {
        let entries = [
            ProBenefits.Entry(note: "Chuseok", startDate: day(2026, 9, 23), isRecommended: true, isCancelled: false),
            ProBenefits.Entry(note: "Chuseok", startDate: day(2026, 9, 28), isRecommended: true, isCancelled: false),
            ProBenefits.Entry(note: "Christmas", startDate: day(2026, 12, 24), isRecommended: true, isCancelled: false),
        ]
        XCTAssertEqual(ProBenefits.recommendedPlanCount(entries, year: 2026, calendar: cal), 2)
    }

    func testRecommendedPlansIgnoreOtherYearsManualAndCancelled() {
        let entries = [
            ProBenefits.Entry(note: "New Year", startDate: day(2025, 12, 30), isRecommended: true, isCancelled: false),
            ProBenefits.Entry(note: "Trip", startDate: day(2026, 5, 4), isRecommended: false, isCancelled: false),
            ProBenefits.Entry(note: "Spring", startDate: day(2026, 3, 2), isRecommended: true, isCancelled: true),
            ProBenefits.Entry(note: "Summer", startDate: day(2026, 8, 3), isRecommended: true, isCancelled: false),
        ]
        XCTAssertEqual(ProBenefits.recommendedPlanCount(entries, year: 2026, calendar: cal), 1)
    }

    /// 무료 한도는 게이트와 같은 값이다 — 추천 목록 앞 3개.
    func testFreeLimitMatchesGateAndExtraNeverNegative() {
        XCTAssertEqual(ProManager.freeRecommendationAddLimit, 3)
        XCTAssertEqual(ProBenefits.extra(used: 5, freeLimit: ProManager.freeRecommendationAddLimit), 2)
        XCTAssertEqual(ProBenefits.extra(used: 1, freeLimit: ProManager.freeRecommendationAddLimit), 0)
    }

    /// 패밀리를 프로에 합쳐 맨 위는 프로다.
    func testNextTierStopsAtPro() {
        XCTAssertEqual(ProBenefits.nextTier(after: .free), .plus)
        XCTAssertEqual(ProBenefits.nextTier(after: .plus), .pro)
        XCTAssertNil(ProBenefits.nextTier(after: .pro))
    }

    /// 위 등급에서 더 열리는 것은 페이월 비교표에서 가져온다 — 요약 줄을 빼도 비어 있으면 안 된다.
    /// 무료 칸도 지금 무료로 되는 것을 적는다.
    func testUpgradeListComesFromPaywallTable() {
        for tier in PaywallView.ladder {
            XCTAssertFalse(PaywallView.features(of: tier).filter { !$0.isSummary }.isEmpty, "\(tier)")
        }
    }

    // MARK: - 첫 화면 추천

    /// 첫 화면 추천은 앞으로의 날짜이고, 연차가 들고, 넣으면 쉬는 날이 아니라 일하는 날만 기록된다.
    func testFirstPlanIsUpcomingAndAddable() throws {
        let profile = UserProfile(name: "", yearStartMonth: 1, totalAnnualLeave: 15)
        profile.country = .korea
        let today = Calendar.app.startOfDay(for: Date.now)
        let plan = try XCTUnwrap(RecommendationEngine().nextHolidayPlan(for: profile, remainingLeave: 15, from: today))
        XCTAssertGreaterThanOrEqual(plan.startDate, today)
        XCTAssertGreaterThan(plan.requiredLeaveDays, 0)
        let records = plan.plannedRecords(country: .korea)
        XCTAssertFalse(records.isEmpty)
        XCTAssertTrue(records.allSatisfy { $0.status == .planned && $0.isRecommended })
    }

    /// 쓸 연차가 없으면 추천하지 않는다 — 첫 화면은 기존 빈 상태로 돌아간다.
    func testNoFirstPlanWithoutLeave() {
        let profile = UserProfile(name: "", yearStartMonth: 1, totalAnnualLeave: 0)
        profile.country = .korea
        XCTAssertNil(RecommendationEngine().nextHolidayPlan(for: profile, remainingLeave: 0))
    }

    // MARK: - 세 칸 권한 (무료 · 플러스 · 프로, 2.4.2)

    private func resolve(_ ids: [String], gifted: Bool = false, pass: Bool = false) -> ProManager.Entitlement {
        ProManager.resolve(owned: ids.map { (productID: $0, expires: nil) }, gifted: gifted, passActive: pass)
    }

    /// 새 상품: 플러스 평생 · 올리기 · 졸업. 연 구독은 같은 칸의 평생과 같은 권한이다.
    func testNewProductsOpenTheirTier() {
        XCTAssertEqual(resolve([ProManager.plusLifetimeProductID]).tier, .plus)
        XCTAssertEqual(resolve([ProManager.plusLifetimeProductID]).plan, .lifetime)
        XCTAssertEqual(resolve([ProManager.plusProductID]).tier, .plus)
        XCTAssertEqual(resolve([ProManager.plusProductID]).plan, .yearly(expires: nil))
        XCTAssertEqual(resolve([ProManager.yearlyProductID]).tier, .pro)
        XCTAssertEqual(resolve([ProManager.yearlyProductID]).plan, .yearly(expires: nil))
        XCTAssertEqual(resolve([ProManager.proProductID]).plan, .lifetime)
    }

    /// 졸업 상품 = 프로 평생. 구독이 아직 살아 있어도 평생이 앞선다.
    func testGraduateIsProLifetime() {
        let r = resolve([ProManager.yearlyProductID, ProManager.proGraduateProductID])
        XCTAssertEqual(r.tier, .pro)
        XCTAssertEqual(r.plan, .lifetime)
        XCTAssertTrue(r.ownsProLifetime)
        XCTAssertTrue(r.purchasedProTier)
    }

    /// 올리기 = 플러스 평생에서 프로 평생. 플러스 평생을 산 사람에게 프로 평생 버튼은 올리기 상품을 판다.
    func testUpgradeFromPlusLifetime() {
        let plusOnly = resolve([ProManager.plusLifetimeProductID])
        XCTAssertTrue(plusOnly.ownsPlusLifetime)
        XCTAssertFalse(plusOnly.ownsProLifetime)
        XCTAssertEqual(ProManager.lifetimeID(for: .pro, ownsPlusLifetime: true), ProManager.proUpgradeProductID)
        XCTAssertEqual(ProManager.lifetimeID(for: .pro, ownsPlusLifetime: false), ProManager.proProductID)
        XCTAssertEqual(ProManager.lifetimeID(for: .plus, ownsPlusLifetime: true), ProManager.plusLifetimeProductID)
        XCTAssertEqual(ProManager.yearlyID(for: .plus), ProManager.plusProductID)
        XCTAssertEqual(ProManager.yearlyID(for: .pro), ProManager.yearlyProductID)

        let upgraded = resolve([ProManager.plusLifetimeProductID, ProManager.proUpgradeProductID])
        XCTAssertEqual(upgraded.tier, .pro)
        XCTAssertEqual(upgraded.plan, .lifetime)
        XCTAssertTrue(upgraded.ownsProLifetime)
    }

    /// 예전 상품은 판매를 멈춰도 권한이 그대로다. 패밀리 구독자는 끝날 때까지 프로와 같다.
    func testLegacyProductsKeepAccess() {
        let expires = day(2027, 3, 1)
        let family = ProManager.resolve(owned: [(productID: ProManager.familyProductID, expires: expires)],
                                        gifted: false, passActive: false)
        XCTAssertEqual(family.tier, .pro)
        XCTAssertEqual(family.plan, .yearly(expires: expires))
        XCTAssertFalse(ProManager.saleProductIDs.contains(ProManager.familyProductID))
        XCTAssertTrue(ProManager.allProductIDs.contains(ProManager.familyProductID))
        // 2.4.0 전 평생 구매자
        XCTAssertEqual(resolve([ProManager.proProductID]).tier, .pro)
        // 2.4.0 전 설치자(빌드 11 이하)는 새로 유료가 된 기능을 계속 무료로 쓴다
        XCTAssertTrue(ProManager.isLegacyBuild("11"))
    }

    /// 선물은 프로 평생과 같고, 언제나 평생 패스는 이 앱의 가장 높은 칸(프로)을 연다. 둘 다 산 것은 아니다.
    func testGiftAndForeverPassOpenPro() {
        for r in [resolve([], gifted: true), resolve([], pass: true), resolve([ProManager.plusProductID], pass: true)] {
            XCTAssertEqual(r.tier, .pro)
            XCTAssertEqual(r.plan, .lifetime)
            XCTAssertFalse(r.purchasedProTier)
        }
        // 이미 산 프로 구독은 그대로 둔다(구독 관리 줄이 사라지지 않게)
        XCTAssertEqual(resolve([ProManager.yearlyProductID], pass: true).plan, .yearly(expires: nil))
        XCTAssertEqual(resolve([]).tier, .free)
        XCTAssertNil(resolve([]).plan)
    }

    /// 패스 상품은 앱의 권한 목록에 넣지 않는다. 패스가 따로 판정한다.
    func testForeverPassProductsAreNotEntitlements() {
        for id in LeeoForeverPassRule.productIDs(bundleID: "com.Ysoup.LeaveWise") {
            XCTAssertEqual(ProManager.tier(of: id), .free, id)
            XCTAssertFalse(ProManager.allProductIDs.contains(id), id)
        }
        XCTAssertTrue(LeeoForeverPassRule.family.contains("com.Ysoup.LeaveWise"))
    }

    /// 졸업은 자동 갱신 구독에게만 제안한다. 평생 상품은 대상이 아니다.
    func testGraduationTargetsSubscriptionsOnly() {
        XCTAssertEqual(ProManager.subscriptionProductIDs,
                       [ProManager.plusProductID, ProManager.yearlyProductID, ProManager.familyProductID])
        for id in [ProManager.proProductID, ProManager.plusLifetimeProductID, ProManager.proUpgradeProductID,
                   ProManager.proGraduateProductID] {
            XCTAssertTrue(ProManager.isLifetime(id), id)
        }
        for id in ProManager.subscriptionProductIDs {
            XCTAssertFalse(ProManager.isLifetime(id), id)
        }
        XCTAssertFalse(ProManager.isLifetime(ProManager.giftProductID))
    }

    /// 주 · 월 구독은 칸을 열지만 평생이 아니고, 졸업가 대상도 아니다.
    func testShortTermPlans() {
        for id in ProManager.shortTermProductIDs {
            XCTAssertFalse(ProManager.isLifetime(id), id)
            XCTAssertFalse(ProManager.subscriptionProductIDs.contains(id), id)
        }
        XCTAssertEqual(ProManager.tier(of: ProManager.plusWeeklyProductID), .plus)
        XCTAssertEqual(ProManager.tier(of: ProManager.proMonthlyProductID), .pro)
        XCTAssertEqual(resolve([ProManager.proWeeklyProductID]).plan, .shortTerm(expires: nil))
        XCTAssertEqual(resolve([ProManager.proWeeklyProductID, ProManager.proProductID]).plan, .lifetime)
    }

    // MARK: - 무료 한도 (freeGate)

    /// 추천 목록 앞 3칸이 무료 — 마지막 칸에 닿기 전에 미리 알리고, 넷째 칸에서 페이월.
    func testRecommendationGateWarnsBeforeTheWall() {
        XCTAssertEqual(RecommendationGate.decision(used: 0, hasPro: false), .allowed)
        XCTAssertEqual(RecommendationGate.decision(used: 1, hasPro: false), .allowedNearLimit(remaining: 1))
        XCTAssertEqual(RecommendationGate.decision(used: 2, hasPro: false), .allowedNearLimit(remaining: 0))
        XCTAssertTrue(RecommendationGate.decision(used: 3, hasPro: false).needsPaywall)
        XCTAssertTrue(RecommendationGate.decision(used: 9, hasPro: false).needsPaywall)
        XCTAssertEqual(RecommendationGate.decision(used: 9, hasPro: true), .allowed)
    }

    /// 게이트 정책의 한도는 '내 혜택' 이 비교하는 무료 한도와 같은 값이다.
    func testGatePolicyUsesTheSameFreeLimit() {
        XCTAssertEqual(RecommendationGate.policy.freeLimits[RecommendationGate.key], ProManager.freeRecommendationAddLimit)
        XCTAssertTrue(RecommendationGate.policy.hasAnyGate)
    }

    // MARK: - 페이월 값

    /// 연간 배지는 월간 열두 달보다 10% 넘게 쌀 때만, 평생은 연간 두 해치 이상일 때만 말한다.
    func testPaywallPricing() {
        // 프로: 월 6.49 × 12 = 77.88, 연 19.99 → 74% 절약
        XCTAssertEqual(PaywallPricing.yearlySaving(monthly: 6.49, yearly: 19.99), 74)
        XCTAssertEqual(PaywallPricing.yearlySaving(monthly: 10, yearly: 114), 5)     // 5% 부터 붙는다
        XCTAssertNil(PaywallPricing.yearlySaving(monthly: 10, yearly: 115))   // 4% 만 싸다
        XCTAssertNil(PaywallPricing.yearlySaving(monthly: nil, yearly: 19.99))
        XCTAssertNil(PaywallPricing.yearlySaving(monthly: 0, yearly: 19.99))
        // 평생 59.99 ÷ 연 19.99 = 3.0 → 3년, 29.99 ÷ 9.99 = 3.0 → 3년, 19.99 ÷ 9.99 = 2.0 → 2년
        XCTAssertEqual(PaywallPricing.lifetimeYears(yearly: 19.99, lifetime: 59.99), 3)
        XCTAssertEqual(PaywallPricing.lifetimeYears(yearly: 9.99, lifetime: 19.99), 2)
        XCTAssertNil(PaywallPricing.lifetimeYears(yearly: 19.99, lifetime: 29.99))   // 1.5년
        XCTAssertNil(PaywallPricing.lifetimeYears(yearly: 0, lifetime: 29.99))
    }

    // MARK: - 선물 · 팁

    /// 선물 · 팁 상품이 Pro 를 열면 작은 결제가 평생 Pro 가 된다(되돌릴 수 없다).
    func testGiftAndTipsNeverUnlockPro() throws {
        let paywall = try XCTUnwrap(GoldweekSpec.paywall)
        let gift = try XCTUnwrap(paywall.gift)
        let tips = try XCTUnwrap(paywall.tipJar)
        XCTAssertEqual(gift.productID, ProManager.giftProductID)
        XCTAssertEqual(tips.productIDs, ProManager.tipProductIDs)
        // Plus 선물은 플러스 평생을 연다. 묶음 열쇠가 Pro 선물(번들 ID)과 겹치면 두 등급의 코드가 섞인다.
        let plusGift = try XCTUnwrap(paywall.moreGifts.first)
        XCTAssertEqual(paywall.moreGifts.count, 5)
        // 구독 선물 넷: 같은 기간의 구독을 열고, 산 사람에게는 아무것도 열지 않는다.
        for sub in paywall.moreGifts.dropFirst() {
            XCTAssertNotEqual(sub.term, .lifetime, sub.productID)
            XCTAssertTrue(paywall.productIDs.contains(sub.grantsProductID), sub.productID)
            XCTAssertFalse(paywall.entitlementIDs.contains(sub.productID), sub.productID)
            XCTAssertEqual(ProManager.tier(of: sub.productID), .free, sub.productID)
        }
        XCTAssertEqual(plusGift.productID, ProManager.plusGiftProductID)
        XCTAssertEqual(plusGift.grantsProductID, ProManager.plusLifetimeProductID)
        XCTAssertEqual(ProManager.tier(of: plusGift.grantsProductID), .plus)
        XCTAssertNotEqual(plusGift.poolKey, gift.poolKey)
        XCTAssertEqual(Set(paywall.gifts.map(\.productID)), ProManager.giftProductIDs)
        // 두 선물 모두 판다
        XCTAssertTrue(gift.sellsGifts)
        XCTAssertTrue(plusGift.sellsGifts)
        for id in [gift.productID, plusGift.productID] + tips.productIDs {
            XCTAssertFalse(paywall.productIDs.contains(id), id)
            XCTAssertFalse(paywall.entitlementIDs.contains(id), id)
            XCTAssertEqual(ProManager.tier(of: id), .free, id)
        }
        // 받은 선물은 평생 Pro 를 산 것과 같다
        XCTAssertEqual(gift.grantsProductID, ProManager.proProductID)
        XCTAssertTrue(paywall.entitlementIDs.contains(gift.grantsProductID))
        XCTAssertEqual(gift.containerIdentifier, "iCloud.com.Ysoup.FeedbackHub")
        // 기존 상품 ID 는 그대로다. 패밀리는 팔지 않지만 권한 목록에는 남는다.
        XCTAssertEqual(paywall.productIDs, ["com.Ysoup.LeaveWise.plus.annual", "com.Ysoup.LeaveWise.plus",
                                            "com.Ysoup.LeaveWise.pro.yearly", "com.Ysoup.LeaveWise.pro",
                                            "com.Ysoup.LeaveWise.pro.upgrade", "com.Ysoup.LeaveWise.pro.graduate",
                                            "com.Ysoup.LeaveWise.plus.monthly", "com.Ysoup.LeaveWise.plus.weekly",
                                            "com.Ysoup.LeaveWise.pro.monthly", "com.Ysoup.LeaveWise.pro.weekly"])
        XCTAssertEqual(paywall.entitlementIDs, Set(paywall.productIDs + ["com.Ysoup.LeaveWise.family.yearly"]))
    }

    /// LeeoKit 사전 점검이 수익화 구성에서 잡는 것이 없다(선물이 아무것도 안 엶 · 팁이 Pro 를 엶 · 길 없는 페이월).
    func testPreflightFindsNoMonetizationError() {
        let codes = LeeoPreflight.audit(GoldweekSpec.self).filter { $0.severity == .error }.map(\.code)
        XCTAssertTrue(codes.filter { $0.hasPrefix("gift.") || $0.hasPrefix("tip.") || $0.hasPrefix("gate.") }.isEmpty, "\(codes)")
    }

    /// Siri · 단축어 — 단축어가 있고, 그 이름이 앱에 묶인 번역으로 모든 언어에 나온다.
    /// (번역 파일이 위젯에만 묶여 단축어 앱에 영어 키가 그대로 나왔던 일, 2.4.7)
    func testShortcutsAreLocalizedInApp() {
        let codes = LeeoPreflight.audit(GoldweekSpec.self).map(\.code).filter { $0.hasPrefix("shortcuts.") }
        XCTAssertTrue(codes.isEmpty, "\(codes)")
        XCTAssertFalse(LeeoShortcuts.load().isEmpty)
    }

    /// 부탁할 순간 — 넘어선 것만, 인상적인 것부터(추천으로 세운 계획이 앞).
    func testTipAskMomentsComeBiggestFirst() {
        XCTAssertTrue(TipAskMoments.reached(planCount: 2, leaveCount: 29, year: 2026).isEmpty)
        let ids = TipAskMoments.reached(planCount: 6, leaveCount: 40, year: 2026).map(\.id)
        XCTAssertEqual(ids, ["plans.2026.5", "plans.2026.3", "leaves.30"])
    }

    /// 순간 이름은 기기에 "이미 물었다" 로 남는다 — 해가 바뀌면 계획 수는 새로 센다.
    func testTipAskPlanMomentsAreScopedToYear() {
        let a = Set(TipAskMoments.reached(planCount: 3, leaveCount: 0, year: 2026).map(\.id))
        let b = Set(TipAskMoments.reached(planCount: 3, leaveCount: 0, year: 2027).map(\.id))
        XCTAssertTrue(a.isDisjoint(with: b))
    }

    // MARK: - 새로운 기능

    func testWhatsNewSkipsNewcomers() {
        XCTAssertEqual(WhatsNewGate.resolve(wasOnboardedAtLaunch: false, lastSeenVersion: nil), .newcomer)
    }

    func testWhatsNewShowsOnceToUpdaters() {
        XCTAssertEqual(WhatsNewGate.resolve(wasOnboardedAtLaunch: true, lastSeenVersion: nil), .show)
        XCTAssertEqual(WhatsNewGate.resolve(wasOnboardedAtLaunch: true, lastSeenVersion: "2.0.0"), .show)
        XCTAssertEqual(WhatsNewGate.resolve(wasOnboardedAtLaunch: true, lastSeenVersion: WhatsNewContent.version), .seen)
    }

    func testNewcomerIsMarkedSeenSoItNeverAppearsLater() {
        let defaults = UserDefaults(suiteName: "MaturityFeatureTests.\(UUID().uuidString)")!
        WhatsNewGate.wasOnboardedAtLaunch = false
        XCTAssertFalse(WhatsNewGate.shouldPresentNow(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: WhatsNewGate.lastSeenKey), WhatsNewContent.version)
        // 다음 실행 — 이제 온보딩을 마친 사람이지만 이미 본 것으로 적혀 있다
        WhatsNewGate.wasOnboardedAtLaunch = true
        XCTAssertFalse(WhatsNewGate.shouldPresentNow(defaults: defaults))
    }

    // MARK: - 처음 쓰는 사람의 화면

    private func nextFeature(_ unlocked: Set<SurfaceFeature> = [], records: Int = 0, upcoming: Int = 0,
                             otherKind: Bool = false, lastUnlock: Date? = nil) -> SurfaceFeature? {
        SurfaceFeature.next(unlocked: unlocked,
                            facts: SurfaceFacts(recordCount: records, upcomingCount: upcoming, usesOtherKind: otherKind),
                            lastUnlock: lastUnlock, now: day(2026, 11, 2), calendar: cal)
    }

    /// 필요해진 순간에만, 차례대로 하나씩 연다
    func testSurfaceOpensOneFeatureWhenItsMomentComes() {
        XCTAssertNil(nextFeature(records: 1))
        XCTAssertEqual(nextFeature(records: 2), .photoImport)
        // 잡아 둔 휴가가 생기면 첫 화면이 현황으로 — 같은 순간의 공유보다 먼저
        XCTAssertEqual(nextFeature(records: 1, upcoming: 1), .statusFirst)
        XCTAssertEqual(nextFeature([.statusFirst], records: 1, upcoming: 1), .sharePlan)
        XCTAssertEqual(nextFeature([.photoImport], records: 3), .restPace)
        XCTAssertEqual(nextFeature(records: 1, otherKind: true), .leaveKinds)
        XCTAssertEqual(nextFeature([.statusFirst, .sharePlan], records: 1, upcoming: 2), .longView)
        let allButLast = Set(SurfaceFeature.allCases).subtracting([.everything])
        XCTAssertNil(nextFeature(allButLast, records: 7))
        XCTAssertEqual(nextFeature(allButLast, records: 8), .everything)
        XCTAssertNil(nextFeature(Set(SurfaceFeature.allCases), records: 99, upcoming: 9, otherKind: true))
    }

    /// 조건이 한꺼번에 맞아도 하루에 하나만
    func testSurfaceOpensAtMostOneFeatureADay() {
        XCTAssertNil(nextFeature(records: 9, upcoming: 3, otherKind: true, lastUnlock: day(2026, 11, 2)))
        XCTAssertEqual(nextFeature(records: 9, upcoming: 3, otherKind: true, lastUnlock: day(2026, 11, 1)), .statusFirst)
    }

    func testSimpleSurfaceStringsCoverEveryLanguage() {
        let saved = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = saved }
        for lang in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = lang
            let texts = [Strings.showAllFeatures, Strings.showAllFeaturesFooter, Strings.surfaceUnlockHeader]
                + SurfaceFeature.allCases.flatMap { [Strings.surfaceFeatureTitle($0), Strings.surfaceFeatureDetail($0)] }
            for text in texts {
                XCTAssertFalse(text.isEmpty, lang.rawValue)
                if lang != .korean {
                    XCTAssertNil(text.range(of: "[가-힣]", options: .regularExpression), "\(lang.rawValue): \(text)")
                }
            }
        }
    }

    // MARK: - 보조 달력

    /// 각 달력의 새해·첫날로 알려진 양력 날짜 — 칸에는 1일이 나와야 한다
    func testSecondaryCalendarDays() {
        XCTAssertEqual(SecondaryCalendar.chinese.dayText(for: day(2026, 2, 17)), "1")   // 설날
        XCTAssertEqual(SecondaryCalendar.islamic.dayText(for: day(2026, 2, 18)), "1")   // 라마단 1일 (움알쿠라)
        XCTAssertEqual(SecondaryCalendar.hebrew.dayText(for: day(2026, 9, 12)), "1")    // 로시 하샤나
        XCTAssertEqual(SecondaryCalendar.persian.dayText(for: day(2026, 3, 21)), "1")   // 노루즈
        XCTAssertEqual(SecondaryCalendar.indian.dayText(for: day(2026, 3, 22)), "1")    // 차이트라 1일
        // 불기는 양력과 숫자가 같아 칸에 쓰지 않고, 카드에서 연도로 보여 준다
        XCTAssertNil(SecondaryCalendar.buddhist.dayText(for: day(2026, 2, 17)))

        let saved = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = saved }
        LanguageManager.shared.currentLanguage = .english
        XCTAssertTrue(SecondaryCalendar.buddhist.cardText(for: day(2026, 2, 17)).contains("2569"))
        XCTAssertTrue(SecondaryCalendar.hebrew.cardText(for: day(2026, 9, 12)).contains("5787"))
        XCTAssertEqual(SecondaryCalendar.chinese.cardText(for: day(2026, 2, 17)), "Lunar 1/1")
    }

    /// 고르지 않은 값(빈 문자열)은 보조 달력이 아니고, 모든 달력이 모든 언어에서 글로 나온다
    func testSecondaryCalendarCoversEveryLanguage() {
        XCTAssertNil(SecondaryCalendar(rawValue: ""))
        let saved = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = saved }
        for lang in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = lang
            let names = SecondaryCalendar.allCases.map(Strings.secondaryCalendarName)
            XCTAssertEqual(Set(names).count, SecondaryCalendar.allCases.count, lang.rawValue)
            for text in names + [Strings.secondaryCalendarTitle, Strings.secondaryCalendarNone, Strings.secondaryCalendarFooter] {
                XCTAssertFalse(text.isEmpty, lang.rawValue)
                if lang != .korean {
                    XCTAssertNil(text.range(of: "[가-힣]", options: .regularExpression), "\(lang.rawValue): \(text)")
                }
            }
            for calendar in SecondaryCalendar.allCases {
                XCTAssertFalse(calendar.cardText(for: day(2026, 11, 1)).isEmpty, lang.rawValue)
            }
        }
    }

    // MARK: - 새 문구

    /// 23개 언어 모두 빈칸 없이, 한국어가 아닌 언어에 한글이 섞이지 않게.
    /// (표에 언어가 빠지면 `pick` 의 assertionFailure 가 여기서 멈춘다.)
    func testNewStringsCoverEveryLanguage() {
        let saved = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = saved }
        for lang in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = lang
            let texts = [
                Strings.whatsNewTitle, Strings.whatsNewSubtitle, Strings.whatsNewBenefitsTitle,
                Strings.whatsNewBenefitsDetail, Strings.whatsNewCodeTitle, Strings.whatsNewCodeDetail,
                Strings.whatsNewRoadmapTitle, Strings.whatsNewRoadmapDetail, Strings.whatsNewA11yTitle,
                Strings.whatsNewA11yDetail, Strings.whatsNewContinue, Strings.whatsNewEntry,
                Strings.redeemOfferCode, Strings.stateOn, Strings.stateOff, Strings.stateAvailable,
                Strings.peopleCount(1), Strings.peopleCount(5), Strings.benefitsTitle,
                Strings.benefitsSummaryExtra(1), Strings.benefitsSummaryExtra(4),
                Strings.benefitsAllUnlocked(.pro), Strings.benefitsLimitsHeader,
                Strings.benefitsRecommendationsRow, Strings.benefitsFreeVsNow(free: 3, now: 5),
                Strings.benefitsBeyondFree(2), Strings.benefitsUnlockedHeader(.pro),
                Strings.benefitsFamilyMembers, Strings.benefitsMoreHeader(.pro), Strings.benefitsExplore(.plus),
                Strings.benefitsSeeAll, Strings.benefitsRowHint, Strings.a11yLeaveDeleted,
                Strings.a11yRecommendationAdded("X"),
                Strings.freeRecommendationNotice(remaining: 1), Strings.freeRecommendationNotice(remaining: 2),
                Strings.lifetimeDealNotice("X"), Strings.proLifetimeFamilySharing,
                Strings.homeOfferUpcoming, Strings.homeOfferHolidays, Strings.homeOfferYes, Strings.homeOfferNo,
                Strings.plannedPromptTitle, Strings.plannedPromptDesc, Strings.plannedPromptNone, Strings.plannedPromptAdd,
                Strings.plannedMoreTitle, Strings.plannedDone, Strings.plannedAddAnother,
                Strings.easyEntryTitle, Strings.easyEntryPhoto, Strings.easyEntryCalendar, Strings.photoStepOpen,
                Strings.photoStepCaptureFaceID, Strings.photoStepCaptureHome, Strings.photoStepPick, Strings.photoPrivacy,
                Strings.homeGotIt, Strings.homePaceAlways, Strings.homePaceAlwaysDescription, Strings.homeMoreActions,
                Strings.paceWarnSlow(year: 80, used: 30), Strings.paceWarnFast(year: 20, used: 60),
                Strings.compareTitle, Strings.compareRecommendations, Strings.compareUnlimited,
                Strings.shortPlansTitle, Strings.shortPlanWeekly("X"), Strings.shortPlanMonthly("X"),
                Strings.shortPlansDisclosure,
                Strings.tipAskPlans(5), Strings.tipAskLeaves(30), Strings.giftAndTipSection,
                Strings.tipEntry, Strings.tipEntrySubtitle, Strings.giftSendEntry, Strings.giftRedeemEntry,
                // 세 칸 페이월 (2.4.2)
                Strings.trimName(.free), Strings.trimName(.plus), Strings.trimName(.pro),
                Strings.trimTagline(.free), Strings.trimTagline(.plus), Strings.trimTagline(.pro),
                Strings.paywallLadderTitle, Strings.paywallLadderSubtitle, Strings.freeFeatTracking,
                Strings.freeFeatHolidays, Strings.freeFeatRecommendations(3), Strings.freeFeatRest,
                Strings.freeFeatBackupShare, Strings.switchToLifetimeEntry, Strings.togetherLocked, Strings.trimIncluded,
            ]
            for text in texts {
                XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang.rawValue) 빈 문구")
                if lang != .korean {
                    XCTAssertNil(text.range(of: "[가-힣]", options: .regularExpression),
                                 "\(lang.rawValue) 에 한글이 섞임: \(text)")
                }
            }
        }
    }
}

// MARK: - 문화별 명절

final class CulturalFestivalTests: XCTestCase {
    private var saved = ""

    override func setUp() {
        saved = UserDefaults.standard.string(forKey: CulturalFestival.storageKey) ?? ""
        UserDefaults.standard.set("en", forKey: "appLanguage")
    }

    override func tearDown() {
        UserDefaults.standard.set(saved, forKey: CulturalFestival.storageKey)
    }

    private func days(_ year: Int, _ country: Country, festivals: Set<CulturalFestival>) -> [String: Holiday] {
        UserDefaults.standard.set(CulturalFestival.raw(festivals), forKey: CulturalFestival.storageKey)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return Dictionary(HolidayService().getHolidays(for: year, country: country).map { (f.string(from: $0.date), $0) },
                          uniquingKeysWith: { a, _ in a })
    }

    func testFestivalsAreDaysOffOnlyWhenTurnedOn() {
        XCTAssertNil(days(2026, .uk, festivals: [])["2026-03-20"])
        let on = days(2026, .uk, festivals: [.islamic, .jewish, .hindu, .lunar])
        XCTAssertEqual(on["2026-03-20"]?.name, "Eid al-Fitr")        // 움 알쿠라 샤왈 1일
        XCTAssertEqual(on["2026-05-27"]?.name, "Eid al-Adha")
        XCTAssertEqual(on["2026-09-12"]?.name, "Rosh Hashanah")
        XCTAssertNotNil(on["2026-09-13"])                             // 이틀
        XCTAssertEqual(on["2026-09-21"]?.name, "Yom Kippur")
        XCTAssertEqual(on["2026-04-02"]?.name, "Passover")
        XCTAssertEqual(on["2026-11-08"]?.name, "Diwali")
        XCTAssertEqual(on["2026-03-04"]?.name, "Holi")
        XCTAssertEqual(on["2026-02-17"]?.name, "Lunar New Year")
        XCTAssertEqual(on["2026-09-25"]?.name, "Mid-Autumn Festival")
        XCTAssertTrue(on["2026-03-20"]?.isCultural == true)
    }

    func testNationalHolidayKeepsItsName() {
        // 한국 설날은 나라 공휴일 이름 그대로, 한 번만
        let korea = days(2026, .korea, festivals: [.lunar])
        XCTAssertEqual(korea["2026-02-17"]?.isCultural, false)
    }

    func testHiddenFestivalDayIsDropped() {
        UserDefaults.standard.set(CulturalFestival.raw([.islamic]), forKey: CulturalFestival.storageKey)
        let date = Calendar.app.date(from: DateComponents(year: 2026, month: 3, day: 20))!
        XCTAssertTrue(HolidayService().isHoliday(date, in: 2026, country: .uk))
        let hidden = HolidayService().getHolidays(for: 2026, country: .uk, hiddenDates: ["2026-03-20"])
        XCTAssertFalse(hidden.contains { Calendar.app.isDate($0.date, inSameDayAs: date) })
    }

    func testStringsCoverEveryLanguage() {
        let savedLang = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = savedLang }
        for lang in AppLanguage.allCases {
            LanguageManager.shared.currentLanguage = lang
            let texts = CulturalFestival.allCases.flatMap { [Strings.culturalFestivalName($0), Strings.culturalFestivalExamples($0)] }
                + [Strings.culturalFestivalsTitle, Strings.culturalFestivalsFooter]
            for text in texts {
                XCTAssertFalse(text.isEmpty, lang.rawValue)
                if lang != .korean {
                    XCTAssertNil(text.range(of: "[가-힣]", options: .regularExpression), "\(lang.rawValue): \(text)")
                }
            }
        }
    }

    // MARK: - Siri

    /// Siri 로 고르는 길이가 앱의 휴가 길이와 같은 뜻이고, 하루 비율도 같다.
    func testSiriLeaveLengthMapsToAppLength() {
        XCTAssertEqual(LeaveLengthAppEnum.full.length, .full)
        XCTAssertEqual(LeaveLengthAppEnum.half.length.fraction, 0.5)
        XCTAssertEqual(LeaveLengthAppEnum.quarter.length.fraction, 0.25)
    }

    /// Siri 가 읽는 일수 — 정수는 소수점 없이, 반차는 한 자리까지.
    func testSiriDayCountFormatting() {
        XCTAssertFalse(GoldweekLeaves.days(3).contains { !$0.isNumber })
        XCTAssertEqual(GoldweekLeaves.days(3), 3.formatted())
        XCTAssertEqual(GoldweekLeaves.days(2.5), 2.5.formatted(.number.precision(.fractionLength(1))))
    }

    // MARK: - 휴가 넣기 요약

    /// 하루짜리는 하루로 적는다 ("1 days off" 가 아니라 "1 day off").
    /// 주말에 열어 1월 15일을 한 번 누르면 15일 하루다 — 미리 골라져 있던 1월 3일부터 이어지지 않는다
    @MainActor
    func testQuickAddFirstTapStartsFresh() {
        let cal = Calendar.app
        func d(_ n: Int) -> Date { cal.date(from: DateComponents(year: 2027, month: 1, day: n))! }
        let first = QuickAddLeaveSheet.range(afterTapping: d(15), start: d(3), end: d(3), hasPicked: false, calendar: cal)
        XCTAssertEqual(first.0, d(15)); XCTAssertEqual(first.1, d(15))
        let second = QuickAddLeaveSheet.range(afterTapping: d(18), start: first.0, end: first.1, hasPicked: true, calendar: cal)
        XCTAssertEqual(second.0, d(15)); XCTAssertEqual(second.1, d(18))
        let third = QuickAddLeaveSheet.range(afterTapping: d(20), start: second.0, end: second.1, hasPicked: true, calendar: cal)
        XCTAssertEqual(third.0, d(20)); XCTAssertEqual(third.1, d(20))
    }

    func testQuickAddSummaryUsesSingularForOneDay() {
        let savedLang = LanguageManager.shared.currentLanguage
        defer { LanguageManager.shared.currentLanguage = savedLang }
        LanguageManager.shared.currentLanguage = .english
        XCTAssertEqual(Strings.quickAddSummary(leave: 1, rest: 1), "1 day of leave → 1 day off")
        XCTAssertEqual(Strings.quickAddSummary(leave: 2, rest: 5), "2 days of leave → 5 days off")
    }

    /// 응원 부탁은 참여도가 오르는 순간에 뜬다 — 추천을 담는 동안에는 오르지 않고, 다 담고 떠날 때 담은 만큼 오른다.
    @MainActor
    func testAddingRecommendationsCountsOnlyAfterLeaving() {
        UsageReportingService.finishAdding()
        let before = LeeoEngagement.shared.significantEventCount
        UsageReportingService.recordWhileAdding(event: "recommendation_added")
        UsageReportingService.recordWhileAdding(event: "recommendation_added")
        XCTAssertEqual(LeeoEngagement.shared.significantEventCount, before)
        XCTAssertTrue(UsageReportingService.finishAdding())
        XCTAssertEqual(LeeoEngagement.shared.significantEventCount, before + 2)
        XCTAssertFalse(UsageReportingService.finishAdding(), "한 번만 센다")
    }
}
