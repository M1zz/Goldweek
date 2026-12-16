//
//  NotificationService.swift
//  Goldweek
//
//  "지금 쉬어갈 때예요" 선제 알림 — 계획 시즌 밖에서도 앱을 열게 만드는 리텐션 훅.
//
//  한 알림에 두 근거를 결합한다:
//   1) 과학/이력: 평소 휴식 주기를 넘김 (BurnoutEngine)
//   2) 알고리즘: 가까운 미래의 저비용 휴식 창 (LeavePlanner / RecommendationEngine)
//   → "마지막 휴식 후 67일(평소 52일 초과). 2주 뒤 공휴일에 연차 1일이면 4일 휴식."
//
//  설계 원칙:
//   - 마찰 최소: 하루 1회 이하, overdue 이상일 때만, 스누즈/쿨다운 존중.
//   - UserNotifications 미링크 환경에서도 빌드되도록 canImport 가드.
//

import Foundation

#if canImport(UserNotifications)
import UserNotifications
import GoldweekCore
#endif

/// 단일문항 번아웃 체크인 (SIB, 0~10). 검증된 저마찰 측정 — docs/rest-radar-research.md 근거 E.
/// 가끔 사용자에게 물어 모델을 주관 상태로 보정한다. 묻는 빈도는 최소화.
enum FatigueCheckIn {
    private static let valueKey = "sib_value"          // 마지막 답변값 (0~10)
    private static let answeredKey = "sib_answered_at"  // 마지막 답변 시각
    private static let promptKey = "sib_prompted_at"    // 마지막 노출/스누즈 시각

    /// 답변값이 유효하다고 볼 기간 (이후엔 만료 — 상태는 변하므로)
    static let recencyDays = 14
    /// 체크인을 다시 물어보기까지의 최소 간격
    static let promptIntervalDays = 21

    /// 최근(유효 기간 내) 답변값. 없거나 만료면 nil → 엔진에서 미사용.
    static var recentValue: Int? {
        guard UserDefaults.standard.object(forKey: valueKey) != nil,
              let answered = UserDefaults.standard.object(forKey: answeredKey) as? Date else { return nil }
        let days = Calendar.app.dateComponents([.day], from: answered, to: Date()).day ?? 999
        guard days <= recencyDays else { return nil }
        return UserDefaults.standard.integer(forKey: valueKey)
    }

    /// 지금 체크인을 물어볼 때인가. 이력이 있고, 최근 답변이 없고, 쿨다운이 지났을 때.
    static func isDue(hasHistory: Bool) -> Bool {
        guard hasHistory, recentValue == nil else { return false }
        guard let prompted = UserDefaults.standard.object(forKey: promptKey) as? Date else { return true }
        let days = Calendar.app.dateComponents([.day], from: prompted, to: Date()).day ?? 999
        return days >= promptIntervalDays
    }

    /// 답변 기록.
    static func record(_ value: Int) {
        let v = max(0, min(10, value))
        UserDefaults.standard.set(v, forKey: valueKey)
        UserDefaults.standard.set(Date(), forKey: answeredKey)
        UserDefaults.standard.set(Date(), forKey: promptKey)
        logInfo("피로 체크인 기록: \(v)/10", category: .app)
    }

    /// "나중에" — 노출 시각만 갱신해 쿨다운 시작.
    static func skip() {
        UserDefaults.standard.set(Date(), forKey: promptKey)
    }
}

/// 알림 동행으로 전달할 "저비용 휴식 창" (LeavePlanner/RecommendationEngine에서 생성).
struct RestWindowHint {
    let startDate: Date
    let leaveDaysNeeded: Int
    let totalDaysOff: Int
    /// 포함된 대표 공휴일 이름 (없으면 빈 문자열)
    let holidayName: String
}

enum NotificationService {

    private static let restRadarIdentifier = "goldweek.rest_radar"
    private static let snoozeKey = "rest_radar_snooze_until"
    private static let lastShownKey = "rest_radar_last_shown"
    private static let enabledKey = "rest_radar_enabled"

    /// 알림 카테고리/액션 식별자 (델리게이트에서 탭/스누즈 구분용)
    static let categoryID = "rest_radar_category"
    static let snoozeActionID = "rest_radar_snooze_action"
    /// 알림 내 스누즈 액션 누름 시 보류 기간
    static let snoozeDays = 14

    /// 같은 알림을 다시 보내기까지의 최소 간격(쿨다운).
    private static let cooldownDays = 7

    // MARK: - 사용자 설정

    /// 휴식 레이더 알림 on/off (기본 on). 설정 화면에서 토글.
    static var isEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: enabledKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: enabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// "나중에" — N일간 알림 보류.
    static func snooze(days: Int = 14) {
        let until = Calendar.app.date(byAdding: .day, value: days, to: Date()) ?? Date()
        UserDefaults.standard.set(until, forKey: snoozeKey)
        cancelPending()
        logInfo("휴식 레이더 \(days)일 스누즈", category: .app)
    }

    private static var isSnoozed: Bool {
        guard let until = UserDefaults.standard.object(forKey: snoozeKey) as? Date else { return false }
        return Date() < until
    }

    /// 마지막으로 **울린** 뒤 쿨다운 기간 안인가. `lastShownKey` 에는 울릴 시각을 적는다 —
    /// 아직 안 울린(미래) 값은 `refreshRestRadar` 가 예약을 지우면서 함께 지운다.
    private static var inCooldown: Bool {
        guard let last = UserDefaults.standard.object(forKey: lastShownKey) as? Date, last <= Date() else { return false }
        let days = Calendar.app.dateComponents([.day], from: last, to: Date()).day ?? 999
        return days < cooldownDays
    }

    /// 다음에 알림을 울릴 시각 — 가장 가까운 오전 10시 (10시 전이면 오늘, 지났으면 내일).
    /// 업무 시작 직후, 휴식 계획에 적당한 시간. 평가는 이 시각 기준으로 해야 받는 순간 숫자가 맞는다.
    static func nextFireDate(after now: Date = Date()) -> Date {
        Calendar.app.nextDate(after: now, matching: DateComponents(hour: 10, minute: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(86_400)
    }

    // MARK: - 권한

    /// 알림 권한 요청. 이미 결정됐으면 현 상태 반환.
    @discardableResult
    static func requestAuthorization() async -> Bool {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                // provisional = 조용한 알림(권한 팝업 없이 알림센터에 전달) — 첫 마찰 최소화
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge, .provisional])
                logInfo("알림 권한 요청 결과: \(granted)", category: .app)
                return granted
            } catch {
                logWarning("알림 권한 요청 실패: \(error.localizedDescription)", category: .app)
                return false
            }
        @unknown default:
            return false
        }
        #else
        return false
        #endif
    }

    /// 델리게이트 + 카테고리(스누즈 액션) 등록. 앱 시작 시 1회 호출.
    /// 포그라운드 배너 표시 + 탭/스누즈 추적을 가능하게 한다.
    static func registerDelegate() {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        center.delegate = RestRadarNotificationDelegate.shared

        let snooze = UNNotificationAction(
            identifier: snoozeActionID,
            title: Strings.restRadarSnoozeAction,
            options: []
        )
        let category = UNNotificationCategory(
            identifier: categoryID,
            actions: [snooze],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
        #endif
    }

    // MARK: - 휴식 레이더 메인 진입점

    /// 번아웃 평가 + 저비용 창을 받아 필요 시 알림 예약.
    /// 보통 앱 진입·휴가 기록이 바뀔 때 호출. `assessment` 는 `fireDate` 기준으로 평가한 것이어야 한다.
    ///
    /// 먼저 예약된 알림을 지운다 — 예약 뒤 휴가를 기록했는데 옛 "마지막 휴식" 숫자로 울리던 문제(2026-12 피드백).
    static func refreshRestRadar(assessment: BurnoutAssessment, window: RestWindowHint?, fireDate: Date) async {
        cancelPending()
        // 아직 안 울린 예약을 지웠으니, 그 예약 시각은 쿨다운에 치지 않는다
        if let last = UserDefaults.standard.object(forKey: lastShownKey) as? Date, last > Date() {
            UserDefaults.standard.removeObject(forKey: lastShownKey)
        }
        guard isEnabled else { return }

        // overdue 이상 + 스누즈/쿨다운 아님일 때만
        guard assessment.level >= .overdue, !isSnoozed, !inCooldown else {
            logDebug("휴식 레이더 미발화 (level=\(assessment.level), snoozed=\(isSnoozed), cooldown=\(inCooldown))", category: .app)
            return
        }

        guard await requestAuthorization() else {
            logDebug("알림 권한 없음 — 휴식 레이더 건너뜀", category: .app)
            return
        }

        let (title, body) = content(for: assessment, window: window, asOf: fireDate)
        let subtitle = assessment.daysSinceLastBreak
            .flatMap { Calendar.app.date(byAdding: .day, value: -$0, to: fireDate) }
            .map(Strings.restRadarLastBreak) ?? ""
        await schedule(title: title, subtitle: subtitle, body: body, at: fireDate)

        UserDefaults.standard.set(fireDate, forKey: lastShownKey)
    }

    // MARK: - 예약/취소

    private static func schedule(title: String, subtitle: String, body: String, at fireDate: Date) async {
        #if canImport(UserNotifications)
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = body
        content.sound = .default
        content.categoryIdentifier = categoryID
        content.userInfo = ["type": "rest_radar"]

        let comps = Calendar.app.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let request = UNNotificationRequest(identifier: restRadarIdentifier, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            logInfo("휴식 레이더 알림 예약: \(title)", category: .app)
        } catch {
            logWarning("휴식 레이더 알림 예약 실패: \(error.localizedDescription)", category: .app)
        }
        #endif
    }

    static func cancelPending() {
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restRadarIdentifier])
        #endif
    }

    // MARK: - 문구 생성 (다국어)

    /// 과학(주기) + 알고리즘(저비용 창)을 결합한 알림 문구. `asOf` 는 알림이 울리는 시각 — "N일 후" 를 거기서 센다.
    static func content(for a: BurnoutAssessment, window: RestWindowHint?, asOf: Date = Date()) -> (String, String) {
        let lang = AppLanguage.current
        let since = a.daysSinceLastBreak
        let cycle = a.personalCycleDays

        let title: String
        switch lang {
        case .korean:   title = a.level == .critical ? "지금 쉬어갈 때예요 🌿" : "슬슬 쉬어갈 때예요 🌿"
        case .japanese: title = a.level == .critical ? "そろそろ休む時です 🌿" : "休憩を考える時期です 🌿"
        case .chinese:  title = a.level == .critical ? "该休息一下了 🌿" : "是时候安排休息了 🌿"
        case .english:  title = a.level == .critical ? "Time to recharge 🌿" : "A break is due soon 🌿"
        case .swedish:  title = a.level == .critical ? "Dags att ladda batterierna 🌿" : "En paus närmar sig 🌿"
        case .norwegian:  title = a.level == .critical ? "På tide å lade opp 🌿" : "En pause nærmer seg 🌿"
        case .danish:  title = a.level == .critical ? "Tid til at lade op 🌿" : "En pause nærmer sig 🌿"
        case .finnish:  title = a.level == .critical ? "Aika ladata akkuja 🌿" : "Tauko lähestyy 🌿"
        case .polish:  title = a.level == .critical ? "Czas się zregenerować 🌿" : "Przerwa już niedługo 🌿"
        case .czech:  title = a.level == .critical ? "Čas dobít baterky 🌿" : "Brzy je čas na pauzu 🌿"
        case .greek:  title = a.level == .critical ? "Ώρα για επαναφόρτιση 🌿" : "Σύντομα έρχεται ένα διάλειμμα 🌿"
        case .turkish:  title = a.level == .critical ? "Şarj olma zamanı 🌿" : "Yakında bir moladan yararlanma zamanı 🌿"
        case .russian:  title = a.level == .critical ? "Пора отдохнуть 🌿" : "Скоро пора отдохнуть 🌿"
        case .indonesian:  title = a.level == .critical ? "Waktunya isi ulang tenaga 🌿" : "Sebentar lagi waktunya istirahat 🌿"
        case .thai:  title = a.level == .critical ? "ถึงเวลาชาร์จพลังแล้ว 🌿" : "อีกไม่นานก็ถึงเวลาพักแล้ว 🌿"
        case .vietnamese:  title = a.level == .critical ? "Đến lúc nạp lại năng lượng 🌿" : "Sắp đến lúc nghỉ ngơi rồi 🌿"
        case .arabic: title = a.level == .critical ? "حان وقت الراحة 🌿" : "اقترب موعد استراحتك 🌿"
        case .dutch:  title = a.level == .critical ? "Tijd om op te laden 🌿" : "Je volgende vrije dagen komen eraan 🌿"
        case .german: title = a.level == .critical ? "Zeit zum Auftanken 🌿" : "Bald ist eine Pause fällig 🌿"
        case .french: title = a.level == .critical ? "Il est temps de souffler 🌿" : "Une pause approche 🌿"
        case .spanish: title = a.level == .critical ? "Es hora de recargar pilas 🌿" : "Se acerca un descanso 🌿"
        case .italian: title = a.level == .critical ? "È ora di ricaricarti 🌿" : "Una pausa si avvicina 🌿"
        case .portuguese: title = a.level == .critical ? "Hora de recarregar as energias 🌿" : "Uma pausa está chegando 🌿"
        case .chineseTraditional: title = a.level == .critical ? "該好好休息了 🌿" : "差不多該休息一下了 🌿"
        }

        // 1절: 이력 기반 사유
        let reasonText: String
        switch lang {
        case .korean:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "마지막 휴식 후 \(s)일 — 평소 주기 \(cycle)일을 넘겼어요."
            } else if let s = since {
                reasonText = "마지막 휴식 후 \(s)일이 지났어요."
            } else {
                reasonText = "아직 올해 쉰 기록이 없어요."
            }
        case .japanese:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "前回の休みから\(s)日 — いつもの周期\(cycle)日を超えました。"
            } else if let s = since {
                reasonText = "前回の休みから\(s)日が経ちました。"
            } else {
                reasonText = "今年はまだ休んだ記録がありません。"
            }
        case .chinese:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "距上次休息已\(s)天 — 超过了你通常的\(cycle)天周期。"
            } else if let s = since {
                reasonText = "距上次休息已过\(s)天。"
            } else {
                reasonText = "今年还没有休息记录。"
            }
        case .english:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "It's been \(s) days since your last break — past your usual \(cycle)-day cycle."
            } else if let s = since {
                reasonText = "It's been \(s) days since your last break."
            } else {
                reasonText = "No rest logged yet this year."
            }
        case .swedish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Det har gått \(s) dagar sedan din senaste paus — längre än din vanliga cykel på \(cycle) dagar."
            } else if let s = since {
                reasonText = "Det har gått \(s) dagar sedan din senaste paus."
            } else {
                reasonText = "Ingen vila är loggad ännu i år."
            }
        case .norwegian:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Det er \(s) dager siden sist du hadde fri – lenger enn din vanlige syklus på \(cycle) dager."
            } else if let s = since {
                reasonText = "Det er \(s) dager siden sist du hadde fri."
            } else {
                reasonText = "Ingen hvile registrert i år ennå."
            }
        case .danish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Der er gået \(s) dage siden din sidste pause — længere end din sædvanlige cyklus på \(cycle) dage."
            } else if let s = since {
                reasonText = "Der er gået \(s) dage siden din sidste pause."
            } else {
                reasonText = "Ingen hvile registreret i år endnu."
            }
        case .finnish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Viime tauostasi on \(s) päivää — yli tavallisen \(cycle) päivän jakson."
            } else if let s = since {
                reasonText = "Viime tauostasi on \(s) päivää."
            } else {
                reasonText = "Tälle vuodelle ei ole vielä kirjattu lepoa."
            }
        case .polish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Minęło \(s) dni od ostatniej przerwy — więcej niż Twój zwykły cykl (\(cycle) dni)."
            } else if let s = since {
                reasonText = "Minęło \(s) dni od ostatniej przerwy."
            } else {
                reasonText = "W tym roku nie zapisano jeszcze żadnego odpoczynku."
            }
        case .czech:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Od poslední pauzy uplynulo dní: \(s) — víc než tvůj obvyklý cyklus (\(cycle) d)."
            } else if let s = since {
                reasonText = "Od poslední pauzy uplynulo dní: \(s)."
            } else {
                reasonText = "Letos zatím nemáš zaznamenaný žádný odpočinek."
            }
        case .greek:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Έχουν περάσει \(s) ημέρες από το τελευταίο σου διάλειμμα, πέρα από τον συνηθισμένο κύκλο των \(cycle) ημερών."
            } else if let s = since {
                reasonText = "Έχουν περάσει \(s) ημέρες από το τελευταίο σου διάλειμμα."
            } else {
                reasonText = "Δεν έχεις καταγράψει ξεκούραση φέτος."
            }
        case .turkish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Son molandan bu yana \(s) gün geçti — normal \(cycle) günlük döngünü aştın."
            } else if let s = since {
                reasonText = "Son molandan bu yana \(s) gün geçti."
            } else {
                reasonText = "Bu yıl henüz dinlenme kaydı yok."
            }
        case .russian:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Вы не отдыхали уже \(s) \(ruPlural(s, "день", "дня", "дней")) — это дольше вашего обычного цикла (\(cycle) \(ruPlural(cycle, "день", "дня", "дней")))."
            } else if let s = since {
                reasonText = "Вы не отдыхали уже \(s) \(ruPlural(s, "день", "дня", "дней"))."
            } else {
                reasonText = "В этом году вы ещё не отдыхали."
            }
        case .indonesian:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Sudah \(s) hari sejak liburan terakhirmu — melewati siklus biasamu yang \(cycle) hari."
            } else if let s = since {
                reasonText = "Sudah \(s) hari sejak liburan terakhirmu."
            } else {
                reasonText = "Belum ada istirahat yang tercatat tahun ini."
            }
        case .thai:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "ผ่านมา \(s) วันแล้วตั้งแต่พักครั้งล่าสุด เกินรอบปกติของคุณที่ \(cycle) วัน"
            } else if let s = since {
                reasonText = "ผ่านมา \(s) วันแล้วตั้งแต่พักครั้งล่าสุด"
            } else {
                reasonText = "ปีนี้ยังไม่มีบันทึกการพักเลย"
            }
        case .vietnamese:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Đã \(s) ngày kể từ lần nghỉ gần nhất, vượt chu kỳ \(cycle) ngày quen thuộc của bạn."
            } else if let s = since {
                reasonText = "Đã \(s) ngày kể từ lần nghỉ gần nhất."
            } else {
                reasonText = "Năm nay bạn chưa ghi lại lần nghỉ nào."
            }
        case .arabic:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "مضى \(arDays(s)) على آخر استراحة لك، وهذا أطول من وتيرتك المعتادة (\(arDays(cycle)))."
            } else if let s = since {
                reasonText = "مضى \(arDays(s)) على آخر استراحة لك."
            } else {
                reasonText = "لم تسجّل أي استراحة هذا العام بعد."
            }
        case .dutch:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Het is \(s) dagen geleden sinds je laatste vrije dagen — langer dan je gebruikelijke cyclus van \(cycle) dagen."
            } else if let s = since {
                reasonText = "Het is \(s) dagen geleden sinds je laatste vrije dagen."
            } else {
                reasonText = "Dit jaar nog geen rust geregistreerd."
            }
        case .german:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Seit deiner letzten Pause sind \(s) Tage vergangen — mehr als dein üblicher \(cycle)-Tage-Rhythmus."
            } else if let s = since {
                reasonText = "Seit deiner letzten Pause sind \(s) Tage vergangen."
            } else {
                reasonText = "Dieses Jahr noch keine Auszeit eingetragen."
            }
        case .french:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Cela fait \(s) jours depuis votre dernière pause — au-delà de votre cycle habituel de \(cycle) jours."
            } else if let s = since {
                reasonText = "Cela fait \(s) jours depuis votre dernière pause."
            } else {
                reasonText = "Aucune pause enregistrée cette année."
            }
        case .spanish:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Han pasado \(s) días desde tu último descanso — más que tu ciclo habitual de \(cycle) días."
            } else if let s = since {
                reasonText = "Han pasado \(s) días desde tu último descanso."
            } else {
                reasonText = "Aún no has registrado ningún descanso este año."
            }
        case .italian:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Sono passati \(s) giorni dalla tua ultima pausa — oltre il tuo ciclo abituale di \(cycle) giorni."
            } else if let s = since {
                reasonText = "Sono passati \(s) giorni dalla tua ultima pausa."
            } else {
                reasonText = "Nessuna pausa registrata quest’anno."
            }
        case .portuguese:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "Já se passaram \(s) dias desde sua última pausa — mais do que seu ciclo habitual de \(cycle) dias."
            } else if let s = since {
                reasonText = "Já se passaram \(s) dias desde sua última pausa."
            } else {
                reasonText = "Nenhuma pausa registrada este ano ainda."
            }
        case .chineseTraditional:
            if let s = since, a.cycleIsPersonalized {
                reasonText = "距離上次休息已經 \(s) 天 — 超過你平常 \(cycle) 天的週期了。"
            } else if let s = since {
                reasonText = "距離上次休息已經過了 \(s) 天。"
            } else {
                reasonText = "今年還沒有休息紀錄。"
            }
        }

        // 2절: 알고리즘 기반 저비용 창 (있으면)
        var windowText = ""
        if let w = window {
            switch lang {
            case .korean:
                let h = w.holidayName.isEmpty ? "" : "\(w.holidayName)에 "
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang))후 \(h)연차 \(w.leaveDaysNeeded)일이면 \(w.totalDaysOff)일 휴식이 가능해요."
            case .japanese:
                let h = w.holidayName.isEmpty ? "" : "\(w.holidayName)に"
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang))後、\(h)有給\(w.leaveDaysNeeded)日で\(w.totalDaysOff)連休が作れます。"
            case .chinese:
                let h = w.holidayName.isEmpty ? "" : "在\(w.holidayName)"
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang))后\(h)请\(w.leaveDaysNeeded)天年假即可获得\(w.totalDaysOff)天假期。"
            case .english:
                let h = w.holidayName.isEmpty ? "" : " around \(w.holidayName)"
                windowText = " In \(daysFromNow(w.startDate, from: asOf, lang)),\(h) just \(w.leaveDaysNeeded) leave day(s) makes a \(w.totalDaysOff)-day break."
            case .swedish:
                let h = w.holidayName.isEmpty ? "" : " runt \(w.holidayName)"
                windowText = " Om \(daysFromNow(w.startDate, from: asOf, lang)),\(h) ger bara \(w.leaveDaysNeeded) semesterdag(ar) dig \(w.totalDaysOff) dagars ledighet."
            case .norwegian:
                let h = w.holidayName.isEmpty ? "" : " rundt \(w.holidayName)"
                windowText = " Om \(daysFromNow(w.startDate, from: asOf, lang)),\(h) gir bare \(w.leaveDaysNeeded) feriedag(er) deg \(w.totalDaysOff) dager fri."
            case .danish:
                let h = w.holidayName.isEmpty ? "" : " omkring \(w.holidayName)"
                windowText = " Om \(daysFromNow(w.startDate, from: asOf, lang)),\(h) giver blot \(w.leaveDaysNeeded) feriedag(e) en pause på \(w.totalDaysOff) dage."
            case .finnish:
                let h = w.holidayName.isEmpty ? "" : " (\(w.holidayName))"
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang)) päästä\(h): \(w.leaveDaysNeeded) lomapäivällä saat \(w.totalDaysOff) päivän tauon."
            case .polish:
                let h = w.holidayName.isEmpty ? "" : " przy: \(w.holidayName),"
                windowText = " Za \(daysFromNow(w.startDate, from: asOf, lang)),\(h) tylko \(w.leaveDaysNeeded) dni urlopu da Ci \(w.totalDaysOff) dni wolnego."
            case .czech:
                let h = w.holidayName.isEmpty ? "" : " kolem svátku \(w.holidayName)"
                windowText = " Za \(daysFromNow(w.startDate, from: asOf, lang)),\(h) ti stačí dovolená (dní: \(w.leaveDaysNeeded)) a máš volno v kuse (dní: \(w.totalDaysOff))."
            case .greek:
                let h = w.holidayName.isEmpty ? "" : " γύρω από \(w.holidayName)"
                windowText = " Σε \(daysFromNow(w.startDate, from: asOf, lang)),\(h) με μόλις \(w.leaveDaysNeeded) ημέρα(ες) άδειας έχεις διάλειμμα \(w.totalDaysOff) ημερών."
            case .turkish:
                let h = w.holidayName.isEmpty ? "" : " \(w.holidayName) çevresinde"
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang)),\(h) sadece \(w.leaveDaysNeeded) izin günüyle \(w.totalDaysOff) günlük bir mola yapabilirsin."
            case .russian:
                let h = w.holidayName.isEmpty ? "" : " (\(w.holidayName))"
                windowText = " Через \(daysFromNow(w.startDate, from: asOf, lang))\(h): всего \(w.leaveDaysNeeded) \(ruPlural(w.leaveDaysNeeded, "день", "дня", "дней")) отпуска — и \(w.totalDaysOff) \(ruPlural(w.totalDaysOff, "день", "дня", "дней")) отдыха."
            case .indonesian:
                let h = w.holidayName.isEmpty ? "" : " sekitar \(w.holidayName)"
                windowText = " Dalam \(daysFromNow(w.startDate, from: asOf, lang)),\(h) cukup \(w.leaveDaysNeeded) hari cuti untuk libur \(w.totalDaysOff) hari."
            case .thai:
                let h = w.holidayName.isEmpty ? "" : " ช่วง\(w.holidayName)"
                windowText = " อีก \(daysFromNow(w.startDate, from: asOf, lang))\(h) ลาเพียง \(w.leaveDaysNeeded) วันก็ได้หยุดยาว \(w.totalDaysOff) วัน"
            case .vietnamese:
                let h = w.holidayName.isEmpty ? "" : " quanh dịp \(w.holidayName)"
                windowText = " Trong \(daysFromNow(w.startDate, from: asOf, lang)),\(h) chỉ cần \(w.leaveDaysNeeded) ngày phép là được nghỉ \(w.totalDaysOff) ngày."
            case .arabic:
                let h = w.holidayName.isEmpty ? "" : " مع \(w.holidayName)"
                windowText = " بعد \(daysFromNow(w.startDate, from: asOf, lang))\(h) يكفيك \(arDays(w.leaveDaysNeeded)) من الإجازة لتستريح \(arDays(w.totalDaysOff, true))."
            case .dutch:
                let h = w.holidayName.isEmpty ? "" : " rond \(w.holidayName)"
                windowText = " Over \(daysFromNow(w.startDate, from: asOf, lang)):\(h) met slechts \(w.leaveDaysNeeded) verlofdag(en) heb je \(w.totalDaysOff) dagen vrij."
            case .german:
                let h = w.holidayName.isEmpty ? "" : " rund um \(w.holidayName)"
                windowText = " In \(daysFromNow(w.startDate, from: asOf, lang)),\(h) reichen nur \(w.leaveDaysNeeded) Urlaubstag(e) für \(w.totalDaysOff) Tage frei."
            case .french:
                let h = w.holidayName.isEmpty ? "" : " autour de \(w.holidayName)"
                windowText = " Dans \(daysFromNow(w.startDate, from: asOf, lang)),\(h) il suffit de \(w.leaveDaysNeeded) jour(s) de congé pour \(w.totalDaysOff) jours de repos."
            case .spanish:
                let h = w.holidayName.isEmpty ? "" : " cerca de \(w.holidayName)"
                windowText = " En \(daysFromNow(w.startDate, from: asOf, lang)),\(h) con solo \(w.leaveDaysNeeded == 1 ? "1 día" : "\(w.leaveDaysNeeded) días") de vacaciones tienes \(w.totalDaysOff) días de descanso."
            case .italian:
                let h = w.holidayName.isEmpty ? "" : " intorno a \(w.holidayName)"
                windowText = " Tra \(daysFromNow(w.startDate, from: asOf, lang)),\(h) \(w.leaveDaysNeeded == 1 ? "basta 1 giorno" : "bastano \(w.leaveDaysNeeded) giorni") di ferie per \(w.totalDaysOff) giorni di riposo."
            case .portuguese:
                let h = w.holidayName.isEmpty ? "" : " perto de \(w.holidayName)"
                windowText = " Daqui a \(daysFromNow(w.startDate, from: asOf, lang)),\(h) com só \(w.leaveDaysNeeded == 1 ? "1 dia" : "\(w.leaveDaysNeeded) dias") de férias você tem \(w.totalDaysOff) dias de descanso."
            case .chineseTraditional:
                let h = w.holidayName.isEmpty ? "" : "\(w.holidayName)前後"
                windowText = " \(daysFromNow(w.startDate, from: asOf, lang))後，\(h)只要請 \(w.leaveDaysNeeded) 天特休，就能連休 \(w.totalDaysOff) 天。"
            }
        }

        return (title, reasonText + windowText)
    }

    private static func daysFromNow(_ date: Date, from now: Date, _ lang: AppLanguage) -> String {
        let d = Calendar.app.dateComponents([.day], from: Calendar.app.startOfDay(for: now),
                                                to: Calendar.app.startOfDay(for: date)).day ?? 0
        switch lang {
        case .korean:   return "\(max(0, d))일"
        case .japanese: return "\(max(0, d))日"
        case .chinese:  return "\(max(0, d))天"
        case .english:  return "\(max(0, d)) day(s)"
        case .swedish:  return "\(max(0, d)) dag(ar)"
        case .norwegian:  return "\(max(0, d)) dag(er)"
        case .danish:  return "\(max(0, d)) dag(e)"
        case .finnish:  return "\(max(0, d)) pv"
        case .polish:  return "\(max(0, d)) dni"
        case .czech:  return "\(max(0, d)) d"
        case .greek:  return "\(max(0, d)) ημέρα(ες)"
        case .turkish:  return "\(max(0, d)) gün"
        case .russian:  return "\(max(0, d)) \(ruPlural(max(0, d), "день", "дня", "дней"))"
        case .indonesian:  return "\(max(0, d)) hari"
        case .thai:  return "\(max(0, d)) วัน"
        case .vietnamese:  return "\(max(0, d)) ngày"
        case .arabic: return arDays(max(0, d), true)
        case .dutch:  return "\(max(0, d)) dag(en)"
        case .german: return "\(max(0, d)) Tag(e)"
        case .french: return "\(max(0, d)) jour(s)"
        case .spanish: return d == 1 ? "1 día" : "\(max(0, d)) días"
        case .italian: return d == 1 ? "1 giorno" : "\(max(0, d)) giorni"
        case .portuguese: return d == 1 ? "1 dia" : "\(max(0, d)) dias"
        case .chineseTraditional: return "\(max(0, d)) 天"
        }
    }
}

// MARK: - 알림 델리게이트

#if canImport(UserNotifications)
/// 포그라운드 배너 표시 + 탭/스누즈 추적. 앱 시작 시 registerDelegate()로 연결.
final class RestRadarNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = RestRadarNotificationDelegate()

    /// 앱이 열려 있을 때도 배너로 표시 (기본은 억제됨)
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// 알림 탭(앱 진입) / 스누즈 액션 처리
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        switch response.actionIdentifier {
        case NotificationService.snoozeActionID:
            NotificationService.snooze(days: NotificationService.snoozeDays)
        default:
            break
        }
        completionHandler()
    }
}
#endif
