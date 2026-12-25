//
//  ProManager.swift
//  Goldweek
//
//  StoreKit 2 Pro 구매 관리
//

import Foundation
import StoreKit
import UIKit
import SwiftUI
import Combine
import LeeoKit
import GoldweekCore


/// 프로 트림 기능 중 **2.4.0에서 새로 유료가 된 것** — 그 전에 설치한 사람에게는 계속 무료다.
/// 원래부터 유료였던 기능은 여기 넣지 않고 `isPro`·`hasProTier`로 본다.
enum ProFeature: String, CaseIterable {
    /// 학교 달력 가져오기 (사진·PDF·붙여 넣은 글에서 방학·시험 기간 읽기)
    case schoolCalendarImport
    /// 직접 만든 휴가 종류의 연간 한도·남은 양 넘겨 쓰기
    case leaveKindAllowance
}

@Observable
class ProManager {
    static let shared = ProManager()

    private(set) var products: [Product] = []
    private(set) var purchaseState: PurchaseState = .notPurchased
    private(set) var isLoading = false
    /// 상품 로드 실패 여부 — Paywall에서 재시도 UI 노출에 사용
    private(set) var productLoadFailed = false
    /// 지금 Pro를 열어 주는 상품. TestFlight·DEBUG로 열린 Pro면 nil.
    private(set) var activePlan: ActivePlan?
    /// 2.4.0 전에 설치한 사람 — `ProFeature`를 계속 무료로 쓴다. 한 번 true면 내려가지 않는다.
    private(set) var isLegacyUser: Bool

    /// App Store Connect·기존 사용자 영수증과의 계약 — 변경 금지.
    /// GoldweekSpec(LeeoKit 계약)도 이 값을 참조한다.
    /// 프로 평생(비소모성). 2.4.0 전에는 이것 하나만 팔았다.
    static let proProductID = "com.Ysoup.LeaveWise.pro"
    /// 연 구독들. App Store Connect 구독 그룹 "Goldweek" 하나에 프로가 위 레벨, 플러스가 아래 레벨.
    /// 프로 연 구독
    static let yearlyProductID = "com.Ysoup.LeaveWise.pro.yearly"
    /// 플러스 연 구독 (`plus.yearly`는 App Store Connect에서 이미 쓰인 ID라 `annual`)
    static let plusProductID = "com.Ysoup.LeaveWise.plus.annual"
    /// 플러스 평생(비소모성)
    static let plusLifetimeProductID = "com.Ysoup.LeaveWise.plus"
    /// 플러스 평생을 산 사람이 프로 평생으로 올리는 값(비소모성). 열면 프로 평생과 같다.
    static let proUpgradeProductID = "com.Ysoup.LeaveWise.pro.upgrade"
    /// 구독 졸업: 구독 중인 사람만 보는 프로 평생(비소모성, `LeeoGraduation`). 열면 프로 평생과 같다.
    static let proGraduateProductID = "com.Ysoup.LeaveWise.pro.graduate"
    /// 주 · 월 구독. 없으면(App Store Connect 에 아직 없음) 페이월의 펼침 줄이 숨는다.
    static let plusMonthlyProductID = "com.Ysoup.LeaveWise.plus.monthly"
    static let plusWeeklyProductID = "com.Ysoup.LeaveWise.plus.weekly"
    static let proMonthlyProductID = "com.Ysoup.LeaveWise.pro.monthly"
    static let proWeeklyProductID = "com.Ysoup.LeaveWise.pro.weekly"
    static let shortTermProductIDs: Set<String> = [plusMonthlyProductID, plusWeeklyProductID,
                                                   proMonthlyProductID, proWeeklyProductID]
    /// 패밀리 연 구독. **판매를 멈췄다**(2.4.2). 구독 중인 사람은 끝날 때까지 프로와 같은 권한이다.
    static let familyProductID = "com.Ysoup.LeaveWise.family.yearly"

    /// 지금 파는 상품, 화면 순서대로. 패밀리는 없다.
    static let saleProductIDs = [plusProductID, plusLifetimeProductID, yearlyProductID, proProductID,
                                 proUpgradeProductID, proGraduateProductID,
                                 plusMonthlyProductID, plusWeeklyProductID, proMonthlyProductID, proWeeklyProductID]
    /// 권한을 여는 상품 전부. 판매를 멈춘 상품도 빼지 않는다(산 사람 · 구독 중인 사람의 권한은 그대로).
    static let allProductIDs = saleProductIDs + [familyProductID]
    /// 연 구독. 구독 졸업을 제안할 대상이다. 주 · 월 구독에 졸업가를 주면 한 주 값으로 평생이 싸진다.
    static let subscriptionProductIDs: Set<String> = [plusProductID, yearlyProductID, familyProductID]

    /// Pro 선물 (소모성). 산 사람이 아니라 **코드를 받은 사람**에게 평생 Pro(`proProductID`)를 연다(`LeeoGiftStore`).
    /// ⚠️ `allProductIDs` 에 넣지 않는다 — 넣으면 선물을 산 사람이 Pro 가 되고, 결제가 코드 없이 끝난다.
    /// App Store Connect 에 소모성 상품으로 만들어야 뜬다. 없으면 설정의 선물 행이 숨는다.
    static let giftProductID = "com.Ysoup.LeaveWise.gift.pro"
    /// Plus 선물 (소모성). 받은 사람에게 플러스 평생(`plusLifetimeProductID`)을 연다 — App Store 오퍼 코드로.
    /// ⚠️ `giftProductID` 와 같이 `allProductIDs` 에 넣지 않는다.
    static let plusGiftProductID = "com.Ysoup.LeaveWise.gift.plus"
    /// 구독 선물 (소모성). 받은 사람에게 그 구독의 무료 기간(1개월 · 1년)을 App Store 오퍼 코드로 연다.
    /// 값은 같은 구독보다 20% 싸다(2026-12-15 결정). ⚠️ 이것도 `allProductIDs` 에 넣지 않는다.
    static let subscriptionGifts: [(giftID: String, grantsID: String, tier: String, term: LeeoGiftTerm)] = [
        ("com.Ysoup.LeaveWise.gift.plus.monthly", plusMonthlyProductID, "Plus", .month),
        ("com.Ysoup.LeaveWise.gift.plus.annual", plusProductID, "Plus", .year),
        ("com.Ysoup.LeaveWise.gift.pro.monthly", proMonthlyProductID, "Pro", .month),
        ("com.Ysoup.LeaveWise.gift.pro.yearly", yearlyProductID, "Pro", .year),
    ]
    static let giftProductIDs: Set<String> = Set([giftProductID, plusGiftProductID] + subscriptionGifts.map(\.giftID))
    /// 팁(응원), 작은 것부터. 소모성이고 아무것도 열지 않는다(`LeeoTipJar`).
    /// ⚠️ 이것도 `allProductIDs` 에 넣지 않는다. 없으면 설정의 응원 행이 숨는다.
    static let tipProductIDs = [
        "com.Ysoup.LeaveWise.tip.small",
        "com.Ysoup.LeaveWise.tip.medium",
        "com.Ysoup.LeaveWise.tip.large",
    ]

    /// 무료로 등록할 수 있는 추천 수 — 그해 추천 목록 앞에서부터. 추천 화면·캘린더 탭의 게이트와
    /// '내 혜택' 화면의 "무료 한도와 비교" 가 모두 이 값을 쓴다(두 곳이 다른 숫자를 말하면 안 된다).
    static let freeRecommendationAddLimit = 3

    /// 상품이 여는 칸. 연 구독은 같은 칸의 평생과 같은 권한이다.
    static func tier(of productID: String) -> ProTier {
        switch productID {
        case plusProductID, plusLifetimeProductID, plusMonthlyProductID, plusWeeklyProductID: return .plus
        case proProductID, yearlyProductID, proUpgradeProductID, proGraduateProductID, familyProductID,
             proMonthlyProductID, proWeeklyProductID: return .pro
        default: return .free
        }
    }

    /// 한 번 사면 끝나는 상품인가 (자동 갱신 구독이 아닌 권한 상품)
    static func isLifetime(_ productID: String) -> Bool {
        tier(of: productID) != .free && !subscriptionProductIDs.contains(productID)
            && !shortTermProductIDs.contains(productID)
    }

    /// 가진 권한을 한데 모은 결과. `checkEntitlement` 가 쓰고, 시험이 StoreKit 없이 부른다.
    struct Entitlement: Equatable {
        var tier: ProTier = .free
        var plan: ActivePlan?
        /// 산 것만으로 프로 이상인가 (선물 · 패스 제외)
        var purchasedProTier = false
        /// 플러스 평생을 샀는가. 그러면 프로 평생은 올리기 상품으로 판다.
        var ownsPlusLifetime = false
        /// 프로 평생(올리기 · 졸업 포함)을 샀는가
        var ownsProLifetime = false
    }

    /// 가진 결제(상품 ID · 만료일), 받은 선물, 언제나 평생 패스로 칸을 정한다.
    /// 가장 높은 칸을 고르고, 같은 칸이면 평생이 구독보다 앞선다.
    /// 받은 선물은 프로 평생을 산 것과 같고, 패스는 이 앱의 가장 높은 칸(프로)을 연다.
    static func resolve(owned: [(productID: String, expires: Date?)], gifted: Bool, passActive: Bool) -> Entitlement {
        var result = Entitlement()
        for item in owned {
            let t = tier(of: item.productID)
            guard t != .free else { continue }
            let lifetime = isLifetime(item.productID)
            if item.productID == plusLifetimeProductID { result.ownsPlusLifetime = true }
            if lifetime && t == .pro { result.ownsProLifetime = true }
            let currentIsLifetime = result.plan == .lifetime
            if t > result.tier || (t == result.tier && lifetime && !currentIsLifetime) {
                result.tier = t
                if lifetime {
                    result.plan = .lifetime
                } else if shortTermProductIDs.contains(item.productID) {
                    result.plan = .shortTerm(expires: item.expires)
                } else {
                    result.plan = .yearly(expires: item.expires)
                }
            }
        }
        result.purchasedProTier = result.tier >= .pro
        if (gifted || passActive), result.tier < .pro {
            result.tier = .pro
            result.plan = .lifetime
        }
        return result
    }

    /// 2.4.0 전 마지막 빌드 번호. App Store 최초 다운로드가 이 빌드 이하면 기존 설치자다
    /// (빌드 번호는 지금까지 한 번도 줄어든 적이 없다 — Version.xcconfig).
    static let lastBuildBeforePaywallChange = 11
    private static let legacyUserKey = "proLegacyFreeFeatures"

    private var updateListenerTask: Task<Void, Never>?

    /// TestFlight 빌드인가 — 앱 거래 기록의 환경이 sandbox 다. `checkEntitlement` 가 채우고,
    /// 한 번 프로가 되면 `isPro`·`tier` 가 기기에 남아 다음 실행부터는 바로 프로로 뜬다.
    private(set) var isTestFlight = false

    // SwiftUI 옵저베이션을 위해 stored property로 보관하고, didSet으로 UserDefaults 동기화.
    // computed property로 두면 @Observable이 추적하지 못해 구매 직후 UI가 갱신되지 않음.
    /// 유료 트림(플러스 이상)인가 — 플러스 기능은 이것으로 본다.
    var isPro: Bool {
        didSet {
            UserDefaults.standard.set(isPro, forKey: "isPro")
        }
    }

    /// 지금 칸. TestFlight·DEBUG로 열린 경우는 프로(가장 높은 칸).
    private(set) var tier: ProTier {
        didSet { UserDefaults.standard.set(tier.rawValue, forKey: Self.tierKey) }
    }
    private static let tierKey = "proTier"

    /// 프로 트림 이상 — 보너스 연차·캘린더 자동 감지
    var hasProTier: Bool { tier >= .pro }

    /// **산 것만으로** 프로 트림 이상인가 (받은 선물 제외). 이미 산 사람은 선물을 받지 않고 코드를 넘기게 둔다.
    private(set) var hasPurchasedProTier = false
    /// 플러스 평생을 샀는가. 그러면 페이월의 프로 평생 버튼이 올리기 상품(`proUpgradeProductID`)을 판다.
    private(set) var ownsPlusLifetime = false
    /// 프로 평생을 샀는가 (올리기 · 졸업 포함). 언제나 평생 패스를 올리기 값으로 보인다.
    private(set) var ownsProLifetime = false

    /// 무료 체험을 받을 수 있는 구독 상품
    private(set) var trialEligibleIDs: Set<String> = []

    enum PurchaseState {
        case notPurchased
        case purchased
        case pending
    }

    enum ActivePlan: Equatable {
        case lifetime
        /// 다음 갱신(또는 끝나는) 날
        case yearly(expires: Date?)
        /// 주 · 월 구독. 졸업가 대상이 아니라 평생은 페이월에서 산다.
        case shortTerm(expires: Date?)
    }

    private init() {
        let defaults = UserDefaults.standard
        let storedIsPro = defaults.bool(forKey: "isPro")
        self.isPro = storedIsPro
        if let raw = defaults.object(forKey: Self.tierKey) as? Int {
            // 예전 패밀리(3)는 프로에 합쳤다
            self.tier = ProTier(rawValue: min(raw, ProTier.pro.rawValue)) ?? .free
        } else {
            // 2.4.0 전 평생 구매자는 트림 표시가 없다 — 권한 확인 전까지 프로로 둔다
            self.tier = storedIsPro ? .pro : .free
        }

        // 2.4.0을 처음 켜는 순간 이미 온보딩을 마친 기기라면 기존 설치자다.
        // 새로 설치한 사람은 여기서 false로 굳고, 온보딩을 마쳐도 바뀌지 않는다.
        // (GoldweekApp.init에서 shared를 먼저 만들기 때문에 온보딩보다 앞선다)
        if defaults.object(forKey: Self.legacyUserKey) == nil {
            defaults.set(defaults.bool(forKey: "hasCompletedOnboarding"), forKey: Self.legacyUserKey)
        }
        self.isLegacyUser = defaults.bool(forKey: Self.legacyUserKey)

        updateListenerTask = listenForTransactions()
        Task { await loadProducts() }
        Task { await checkLegacyFromAppStore() }
        // DEBUG에서는 UserDefaults에 isPro가 명시적으로 set 되어 있으면 StoreKit 검증을 skip
        // (시뮬레이터에서 Pro 화면 테스트하기 위함)
        #if DEBUG
        if !storedIsPro {
            Task { await checkEntitlement() }
        }
        #else
        Task { await checkEntitlement() }
        #endif
    }

    deinit {
        updateListenerTask?.cancel()
    }

    // MARK: - 기능별 권한

    /// 이 기능을 쓸 수 있는가 — Pro이거나, 2.4.0 전에 설치해 그 기능을 무료로 쓰던 사람.
    func has(_ feature: ProFeature) -> Bool {
        hasProTier || isLegacyUser
    }

    /// 지운 뒤 다시 설치한 기존 사용자 — 기기의 표시는 사라졌어도 App Store 최초 다운로드 빌드로 알아본다.
    private func checkLegacyFromAppStore() async {
        guard !isLegacyUser,
              case .verified(let app) = try? await AppTransaction.shared,
              Self.isLegacyBuild(app.originalAppVersion) else { return }
        await MainActor.run {
            UserDefaults.standard.set(true, forKey: Self.legacyUserKey)
            self.isLegacyUser = true
        }
    }

    /// `originalAppVersion`은 iOS에서 CFBundleVersion(빌드 번호)이다.
    /// 샌드박스는 "1.0"을 돌려주지만 TestFlight는 어차피 Pro라 상관없다.
    static func isLegacyBuild(_ originalAppVersion: String) -> Bool {
        guard let build = Int(originalAppVersion.split(separator: ".").first ?? "") else { return false }
        return build <= lastBuildBeforePaywallChange
    }

    // MARK: - Load Products

    var lifetimeProduct: Product? { products.first { $0.id == Self.proProductID } }
    var yearlyProduct: Product? { products.first { $0.id == Self.yearlyProductID } }

    /// 칸의 연 구독 상품 ID
    static func yearlyID(for tier: ProTier) -> String {
        tier == .plus ? plusProductID : yearlyProductID
    }

    /// 칸의 평생 상품 ID. 플러스 평생을 이미 산 사람에게 프로 평생은 올리기 상품이다.
    static func lifetimeID(for tier: ProTier, ownsPlusLifetime: Bool) -> String {
        if tier == .plus { return plusLifetimeProductID }
        return ownsPlusLifetime ? proUpgradeProductID : proProductID
    }

    func loadProducts() async {
        isLoading = true
        productLoadFailed = false
        defer { isLoading = false }

        do {
            // 할인 배너가 첫 구독 할인을 받을 수 있는 사람인지 보려고 파는 상품을 알려 준다 (LeeoKit).
            await MainActor.run { LeeoSale.productIDs = Self.saleProductIDs }
            let loaded = try await Product.products(for: Self.saleProductIDs)
            products = Self.saleProductIDs.compactMap { id in loaded.first { $0.id == id } }
            var eligible: Set<String> = []
            for product in products {
                guard let sub = product.subscription, sub.introductoryOffer?.paymentMode == .freeTrial,
                      await sub.isEligibleForIntroOffer else { continue }
                eligible.insert(product.id)
            }
            trialEligibleIDs = eligible
            productLoadFailed = products.isEmpty
            logDebug("StoreKit 제품 로드 완료: \(products.count)개", category: .app)
        } catch {
            productLoadFailed = true
            logError("StoreKit 제품 로드 실패: \(error.localizedDescription)", category: .app)
        }
    }

    // MARK: - Purchase

    func purchase(_ productID: String) async throws {
        if products.isEmpty { await loadProducts() }
        guard let product = products.first(where: { $0.id == productID }) else {
            throw ProPurchaseError.productNotFound
        }
        try await purchaseProduct(product)
    }

    private func purchaseProduct(_ product: Product) async throws {
        isLoading = true
        defer { isLoading = false }

        #if os(visionOS)
        // visionOS 는 결제 확인창을 띄울 창(scene)을 요구한다.
        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive })
                ?? UIApplication.shared.connectedScenes.first else {
            throw ProPurchaseError.productNotFound
        }
        let result = try await product.purchase(confirmIn: scene)
        #else
        let result = try await product.purchase()
        #endif

        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await transaction.finish()
            // 권한을 아직 한 번도 안 읽었더라도 '방금 샀다' 로 축하하게 지금 칸을 적어 둔다.
            if celebratedTier == nil { celebratedTier = isPro ? tier : .free }
            await checkEntitlement()
            UsageReportingService.record(event: "purchase_plan:\(Self.planSlice(product.id))")
            logInfo("Pro 구매 완료: \(product.id)", category: .app)

        case .userCancelled:
            logInfo("사용자가 구매를 취소", category: .app)

        case .pending:
            purchaseState = .pending
            logInfo("구매 대기 중", category: .app)

        @unknown default:
            break
        }
    }

    /// 구매 이벤트 슬라이스. 2.4.0 전 집계와 이어지게 프로 연간은 그대로 "yearly", 프로 평생은 "lifetime"
    static func planSlice(_ productID: String) -> String {
        switch productID {
        case plusProductID: return "plus"
        case plusLifetimeProductID: return "plus_lifetime"
        case familyProductID: return "family"
        case yearlyProductID: return "yearly"
        case proUpgradeProductID: return "upgrade"
        case proGraduateProductID: return "graduate"
        case plusMonthlyProductID: return "plus_monthly"
        case plusWeeklyProductID: return "plus_weekly"
        case proMonthlyProductID: return "monthly"
        case proWeeklyProductID: return "weekly"
        default: return "lifetime"
        }
    }

    // MARK: - Restore Purchases

    enum RestoreResult {
        case restored
        case nothingToRestore
        case failed(String)
    }

    /// 구매 복원 후 결과를 반환한다 — 호출부는 이 결과로 사용자에게 피드백을 보여줄 것
    @discardableResult
    func restorePurchases() async -> RestoreResult {
        isLoading = true
        defer { isLoading = false }

        do {
            try await AppStore.sync()
            await ProExtras.shared.gift?.refresh()   // 다른 기기에서 받은 선물도 다시 찾는다
            await ProExtras.shared.pass.refresh()    // 다른 앱에서 산 언제나 평생 패스도 다시 찾는다
            await checkEntitlement()
            logInfo("구매 복원 완료", category: .app)
            return isPro ? .restored : .nothingToRestore
        } catch {
            logError("구매 복원 실패: \(error.localizedDescription)", category: .app)
            return .failed(error.localizedDescription)
        }
    }

    // MARK: - Check Entitlement

    /// 가진 상품 중 가장 높은 칸(`resolve`). 구독이 끝나거나 환불되면 여기서 내려간다.
    /// 가족 공유로 받은 예전 패밀리도 currentEntitlements 에 들어온다.
    func checkEntitlement() async {
        let testFlight: Bool
        if case .verified(let app) = try? await AppTransaction.shared {
            testFlight = app.environment == .sandbox
        } else {
            testFlight = false
        }
        await MainActor.run { self.isTestFlight = testFlight }

        var owned: [(productID: String, expires: Date?)] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            owned.append((transaction.productID, transaction.expirationDate))
        }
        let (gifted, passActive) = await MainActor.run {
            (ProExtras.shared.gift?.redeemed != nil, ProExtras.shared.pass.isActive)
        }
        let found = Self.resolve(owned: owned, gifted: gifted, passActive: passActive)

        // 권한이 없을 때:
        // TestFlight 빌드는 sandbox에서 자동으로 Pro 부여 (init에서 이미 처리)
        // DEBUG 빌드는 UserDefaults에 저장된 값 존중 (시뮬레이터 테스트용)
        await MainActor.run {
            self.hasPurchasedProTier = found.purchasedProTier
            self.ownsPlusLifetime = found.ownsPlusLifetime
            self.ownsProLifetime = found.ownsProLifetime
            self.activePlan = found.plan
            if found.plan != nil {
                self.isPro = true
                self.tier = isTestFlight ? .pro : found.tier
            } else {
                #if DEBUG
                let storedIsPro = UserDefaults.standard.bool(forKey: "isPro")
                self.isPro = storedIsPro || isTestFlight
                #else
                self.isPro = isTestFlight
                #endif
                self.tier = self.isPro ? .pro : .free
            }
            self.purchaseState = self.isPro ? .purchased : .notPurchased
            self.celebrate(found)
        }
    }

    // MARK: - 축하 · 감사 (LeeoKit)

    /// 이 실행에서 마지막으로 본 칸. nil 이면 아직 권한을 한 번도 안 읽었다.
    @ObservationIgnored private var celebratedTier: ProTier?

    /// 산 칸이 있으면 LeeoKit 에 알린다 — 이 실행에서 올랐으면 콘페티로 축하, 이미 있었으면 칸마다 한 번 감사.
    /// TestFlight 로 열린 프로는 산 게 아니라서 건너뛴다. 칸이 없으면 회원 카드의 요금제를 지운다.
    @MainActor private func celebrate(_ found: Entitlement) {
        let now: ProTier = found.plan == nil ? .free : found.tier
        defer { celebratedTier = now }
        guard !isTestFlight else { return }
        // 권한을 다 읽었는데 산 칸이 없으면(구독이 끝남) 회원 카드의 요금제를 지운다.
        guard now > .free else { return LeeoMembership.shared.notePlan(id: nil, name: nil) }
        LeeoCelebration.shared.noteOwned(tierID: now == .pro ? "pro" : "plus",
                                         tierName: Strings.trimName(now),
                                         justNow: celebratedTier.map { now > $0 } ?? false)
    }

    // MARK: - 구독 졸업

    /// 지금 살아 있는 구독. 없으면 nil. 졸업 제안과 설정의 '평생으로 바꾸기' 줄이 쓴다.
    func currentSubscription() async -> LeeoGraduation.Subscription? {
        await LeeoGraduation.currentSubscription(among: Self.subscriptionProductIDs)
    }

    /// 졸업 상품(구독 중인 사람만 사는 프로 평생). 판매 목록에 없으면 nil.
    var graduateProduct: Product? { product(Self.proGraduateProductID) }

    /// 앱을 열 때 졸업 시트를 띄울 때인가. 띄울 때라면 띄운 것으로 적는다(창마다 한 번).
    func takeGraduationOfferIfDue() async -> Bool {
        guard !isTestFlight, !ownsProLifetime, let sub = await currentSubscription(),
              LeeoGraduation.isDue(sub, lastOffered: LeeoGraduation.lastOffered()) else { return false }
        if products.isEmpty { await loadProducts() }
        guard graduateProduct != nil else { return false }
        LeeoGraduation.markOffered()
        return true
    }

    // MARK: - Transaction Listener

    /// 갱신·만료·환불·가족 공유·오퍼 코드 — 어떤 변화든 권한을 처음부터 다시 센다.
    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    // 선물은 코드를 올린 뒤에 끝내야 한다 — 여기서 끝내면 돈만 받고 코드가 없다.
                    // 팁은 권한이 아니다. 둘 다 LeeoKit 엔진이 세고 끝낸다(`ProExtras`).
                    if Self.giftProductIDs.contains(transaction.productID) || Self.tipProductIDs.contains(transaction.productID) {
                        await ProExtras.shared.resumePending()
                        continue
                    }
                    await transaction.finish()
                }
                await self.checkEntitlement()
            }
        }
    }

    // MARK: - Verify Transaction

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw ProPurchaseError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }

    // MARK: - Formatted Price


    /// 상품을 하나라도 불러왔는가 — 구매 버튼을 켤지
    var hasAnyPrice: Bool { !products.isEmpty }

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    /// 무료 체험 일수 — 받을 수 없거나 체험이 없으면 nil
    func trialDays(for productID: String) -> Int? {
        guard trialEligibleIDs.contains(productID),
              let period = product(productID)?.subscription?.introductoryOffer?.period else { return nil }
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        case .month: return period.value * 30
        case .year: return period.value * 365
        @unknown default: return nil
        }
    }
}

// MARK: - 무료 한도 (freeGate)

/// 추천 등록의 무료 한도 — 정책은 계약(`GoldweekSpec.monetization` 의 `LeeoGatePolicy`)에 있고, 판정은 LeeoKit 이 한다.
/// 추천 화면·캘린더 탭이 같은 판정을 쓴다(두 곳이 다른 숫자를 말하면 안 된다).
///
/// 무료일 때 그해 추천을 **어느 것이든** `ProManager.freeRecommendationAddLimit` 개까지 넣을 수 있다.
/// 넣은 개수는 '내 혜택' 과 같은 셈법(`ProBenefits.recommendedPlanCount`)이고, 지우면 그 칸이 돌아온다.
enum RecommendationGate {
    static let key = "recommendationAdd"

    /// 무료로 넣을 수 있는 마지막 몇 칸에 미리 알린다. 벽(페이월)에 부딪히기 전에 안다.
    static let warnWhenRemaining = 1

    static var policy: LeeoGatePolicy { GoldweekSpec.monetization.gate }

    /// 이미 `used` 개를 넣었을 때 하나를 더 넣을 수 있는가.
    static func decision(used: Int, hasPro: Bool) -> LeeoGateDecision {
        LeeoGate(policy: policy, hasPro: hasPro, isTrialActive: false).evaluate(key, current: used)
    }

    /// 목록의 연도에 이미 넣은 추천 수. 빈 목록이면 0.
    static func used(records: [LeaveRecord], recommendations: [LeaveRecommendation]) -> Int {
        guard let start = recommendations.first?.startDate else { return 0 }
        return ProBenefits.recommendedPlanCount(records.map(ProBenefits.Entry.init),
                                                year: Calendar.app.component(.year, from: start))
    }
}

// MARK: - 응원(팁) · 선물

/// LeeoKit 의 팁 · 선물 엔진을 앱 전체에서 하나씩만 둔다.
///
/// `LeeoStore` 를 쓰지 않는 까닭: 구독 · 평생 · 트림 판정은 `ProManager` 가 이미 맡고 있다. 스토어를 하나 더 두면
/// 같은 거래를 두 리스너가 따로 끝낸다. 그래서 엔진만 꺼내 쓰고, 이어 주는 일(받은 선물 → Pro, 거래 갱신 → 엔진)은 여기서 한다.
/// ⚠️ 상품 ID · 컨테이너는 계약(`GoldweekSpec.monetization`)에 있다. 여기서 다시 적지 않는다.
@MainActor
final class ProExtras: ObservableObject {
    static let shared = ProExtras()

    /// 팁(응원). 판매 중인 팁이 없으면 `isAvailable` 이 false — 설정 행과 부탁 카드가 숨는다.
    let tipJar: LeeoTipJar?
    /// 파는 선물 전부, Pro 가 먼저(`GoldweekSpec` 의 gift + moreGifts). 판매는 오퍼 코드 묶음을 채운 뒤에 연다(`sellsGifts`).
    let gifts: [LeeoGiftStore]
    /// Pro 선물. 예전 방식(LeeoKit 코드)으로 받은 선물은 `ProManager.checkEntitlement()` 가 평생 Pro 로 친다.
    /// 오퍼 코드로 받은 선물은 App Store 결제로 들어와 따로 셀 것이 없다.
    var gift: LeeoGiftStore? { gifts.first }
    /// 언제나 평생 패스(LeeoKit). 열려 있으면 `ProManager.checkEntitlement()` 가 프로로 친다.
    /// ⚠️ 패스 상품(`<번들>.forever` …)은 `ProManager.allProductIDs` 에 넣지 않는다. 판정은 패스가 따로 한다.
    let pass = LeeoForeverPass(containerIdentifier: "iCloud.com.Ysoup.FeedbackHub")

    private var cancellables = Set<AnyCancellable>()

    private init() {
        let config = GoldweekSpec.paywall
        tipJar = config?.tipJar.map { LeeoTipJar(config: $0) }
        gifts = (config?.gifts ?? []).map { LeeoGiftStore(config: $0) }

        for gift in gifts {
            // 이미 산 사람은 선물을 받지 않는다(코드를 다른 사람에게 넘기게 둔다). TestFlight 의 Pro 는 산 것이 아니다.
            gift.alreadyEntitled = { ProManager.shared.hasPurchasedProTier }
            // 받거나(선물 코드 입력) 잃으면(환불 · 다른 사람이 먼저 씀) 트림을 다시 센다.
            gift.$redeemed
                .map { $0 != nil }
                .removeDuplicates()
                .dropFirst()
                .sink { _ in Task { await ProManager.shared.checkEntitlement() } }
                .store(in: &cancellables)
        }
        // 패스가 열리거나 닫히면(이 앱 · 다른 앱에서 사거나 만료) 칸을 다시 센다.
        pass.$isActive
            .removeDuplicates()
            .dropFirst()
            .sink { _ in Task { await ProManager.shared.checkEntitlement() } }
            .store(in: &cancellables)
        Task { await start() }
    }

    private func start() async {
        // 시험 실행은 서명 없이 돈다 — entitlements 없는 CloudKit 컨테이너를 만들면 그 자리에서 죽는다
        // (사용 통계와 같은 까닭, `UsageReportingService.isRunningTests`).
        guard !UsageReportingService.isRunningTests else { return }
        for gift in gifts { await gift.loadProduct() }   // 선물 상품을 모두 먼저 — 뒤 선물 줄이 늦게 서지 않게
        await resumePending()           // 결제는 됐는데 코드를 못 만든 선물 · 세지 못한 팁
        await tipJar?.loadProducts()    // 설정의 '응원하기' 줄은 상품이 있어야 선다
        for gift in gifts { await gift.refresh() }   // 받은 선물이 아직 내 것인지(환불 · 서명)
        await pass.refresh()            // 이 앱이나 다른 앱에서 산 언제나 평생 패스
    }

    /// 팁 상품이 왔는가. 상품은 앱이 뜬 뒤에 오므로 부탁 카드 · 설정 행이 이걸 보고 다시 그린다.
    var tipAvailability: AnyPublisher<Bool, Never> {
        guard let tipJar else { return Just(false).eraseToAnyPublisher() }
        return tipJar.$products.map { !$0.isEmpty }.removeDuplicates().eraseToAnyPublisher()
    }

    /// 끝나지 않은 선물 · 팁 거래를 마저 처리한다. `Transaction.updates` 로 들어온 것(승인 대기 뒤 결제)도 이리 온다.
    func resumePending() async {
        for gift in gifts { await gift.resumePending() }
        await tipJar?.resumePending()
    }
}

// MARK: - Errors

enum ProPurchaseError: LocalizedError {
    case productNotFound
    case verificationFailed
    case purchaseFailed

    var errorDescription: String? {
        switch LanguageManager.shared.currentLanguage {
        case .korean:
            switch self {
            case .productNotFound: return "제품을 찾을 수 없습니다."
            case .verificationFailed: return "구매 검증에 실패했습니다."
            case .purchaseFailed: return "구매에 실패했습니다."
            }
        case .english:
            switch self {
            case .productNotFound: return "Product not found."
            case .verificationFailed: return "Purchase verification failed."
            case .purchaseFailed: return "Purchase failed."
            }
        case .swedish:
            switch self {
            case .productNotFound: return "Produkten hittades inte."
            case .verificationFailed: return "Köpverifieringen misslyckades."
            case .purchaseFailed: return "Köpet misslyckades."
            }
        case .norwegian:
            switch self {
            case .productNotFound: return "Fant ikke produktet."
            case .verificationFailed: return "Kjøpsverifiseringen mislyktes."
            case .purchaseFailed: return "Kjøpet mislyktes."
            }
        case .danish:
            switch self {
            case .productNotFound: return "Produktet blev ikke fundet."
            case .verificationFailed: return "Verificering af købet mislykkedes."
            case .purchaseFailed: return "Købet mislykkedes."
            }
        case .finnish:
            switch self {
            case .productNotFound: return "Tuotetta ei löytynyt."
            case .verificationFailed: return "Oston vahvistus epäonnistui."
            case .purchaseFailed: return "Osto epäonnistui."
            }
        case .polish:
            switch self {
            case .productNotFound: return "Nie znaleziono produktu."
            case .verificationFailed: return "Weryfikacja zakupu nie powiodła się."
            case .purchaseFailed: return "Zakup nie powiódł się."
            }
        case .czech:
            switch self {
            case .productNotFound: return "Produkt nebyl nalezen."
            case .verificationFailed: return "Ověření nákupu se nezdařilo."
            case .purchaseFailed: return "Nákup se nezdařil."
            }
        case .greek:
            switch self {
            case .productNotFound: return "Το προϊόν δεν βρέθηκε."
            case .verificationFailed: return "Η επαλήθευση της αγοράς απέτυχε."
            case .purchaseFailed: return "Η αγορά απέτυχε."
            }
        case .turkish:
            switch self {
            case .productNotFound: return "Ürün bulunamadı."
            case .verificationFailed: return "Satın alma doğrulanamadı."
            case .purchaseFailed: return "Satın alma başarısız oldu."
            }
        case .russian:
            switch self {
            case .productNotFound: return "Товар не найден."
            case .verificationFailed: return "Не удалось подтвердить покупку."
            case .purchaseFailed: return "Не удалось совершить покупку."
            }
        case .indonesian:
            switch self {
            case .productNotFound: return "Produk tidak ditemukan."
            case .verificationFailed: return "Verifikasi pembelian gagal."
            case .purchaseFailed: return "Pembelian gagal."
            }
        case .thai:
            switch self {
            case .productNotFound: return "ไม่พบสินค้า"
            case .verificationFailed: return "ยืนยันการซื้อไม่สำเร็จ"
            case .purchaseFailed: return "การซื้อไม่สำเร็จ"
            }
        case .vietnamese:
            switch self {
            case .productNotFound: return "Không tìm thấy sản phẩm."
            case .verificationFailed: return "Xác minh giao dịch mua thất bại."
            case .purchaseFailed: return "Mua không thành công."
            }
        case .arabic:
            switch self {
            case .productNotFound: return "لم يُعثر على المنتج."
            case .verificationFailed: return "تعذّر التحقق من عملية الشراء."
            case .purchaseFailed: return "لم تكتمل عملية الشراء."
            }
        case .dutch:
            switch self {
            case .productNotFound: return "Product niet gevonden."
            case .verificationFailed: return "Aankoopverificatie mislukt."
            case .purchaseFailed: return "Aankoop mislukt."
            }
        case .japanese:
            switch self {
            case .productNotFound: return "商品が見つかりません。"
            case .verificationFailed: return "購入の検証に失敗しました。"
            case .purchaseFailed: return "購入に失敗しました。"
            }
        case .chinese:
            switch self {
            case .productNotFound: return "找不到产品。"
            case .verificationFailed: return "购买验证失败。"
            case .purchaseFailed: return "购买失败。"
            }
        case .german:
            switch self {
            case .productNotFound: return "Produkt nicht gefunden."
            case .verificationFailed: return "Kaufbestätigung fehlgeschlagen."
            case .purchaseFailed: return "Kauf fehlgeschlagen."
            }
        case .french:
            switch self {
            case .productNotFound: return "Produit introuvable."
            case .verificationFailed: return "Échec de la vérification de l’achat."
            case .purchaseFailed: return "Échec de l’achat."
            }
        case .spanish:
            switch self {
            case .productNotFound: return "Producto no encontrado."
            case .verificationFailed: return "No se pudo verificar la compra."
            case .purchaseFailed: return "No se pudo completar la compra."
            }
        case .italian:
            switch self {
            case .productNotFound: return "Prodotto non trovato."
            case .verificationFailed: return "Verifica dell’acquisto non riuscita."
            case .purchaseFailed: return "Acquisto non riuscito."
            }
        case .portuguese:
            switch self {
            case .productNotFound: return "Produto não encontrado."
            case .verificationFailed: return "Falha ao verificar a compra."
            case .purchaseFailed: return "Falha na compra."
            }
        case .chineseTraditional:
            switch self {
            case .productNotFound: return "找不到產品。"
            case .verificationFailed: return "購買驗證失敗。"
            case .purchaseFailed: return "購買失敗。"
            }
        }
    }
}
