//
//  Strings+AppClip.swift
//  Goldweek
//
//  친구에게 연휴 보내기 — 추천 카드의 보내기 단추. 받는 쪽 화면(BreakInviteView)의 글귀는 BreakInvite.xcstrings.
//

import Foundation

extension Strings {
    private static var clipLang: AppLanguage { LanguageManager.shared.currentLanguage }

    /// 추천 카드의 보내기 단추
    public static var shareBreakWithFriend: String {
        switch clipLang {
        case .korean: return "친구에게 링크로 보내기"
        case .english: return "Send to a friend as a link"
        case .japanese: return "リンクで友だちに送る"
        case .chinese: return "以链接发送给朋友"
        case .german: return "Als Link an Freunde senden"
        case .french: return "Envoyer à un ami par lien"
        case .spanish: return "Enviar a un amigo con un enlace"
        case .italian: return "Invia a un amico con un link"
        case .portuguese: return "Enviar a um amigo por link"
        case .chineseTraditional: return "用連結傳給朋友"
        case .dutch: return "Als link naar een vriend sturen"
        case .swedish: return "Skicka till en vän som länk"
        case .norwegian: return "Send til en venn som lenke"
        case .danish: return "Send til en ven som link"
        case .finnish: return "Lähetä ystävälle linkkinä"
        case .polish: return "Wyślij znajomemu jako link"
        case .czech: return "Poslat kamarádovi odkazem"
        case .greek: return "Αποστολή σε φίλο με σύνδεσμο"
        case .turkish: return "Arkadaşına bağlantı olarak gönder"
        case .russian: return "Отправить другу ссылкой"
        case .indonesian: return "Kirim ke teman lewat tautan"
        case .thai: return "ส่งให้เพื่อนเป็นลิงก์"
        case .vietnamese: return "Gửi cho bạn bè bằng liên kết"
        case .arabic: return "أرسلها إلى صديق كرابط"
        }
    }

    /// 링크와 함께 가는 한 줄
    public static var shareBreakMessage: String {
        switch clipLang {
        case .korean: return "이 연휴 어때? 눌러 보면 앱 없이 달력으로 보이고, 너라면 연차가 며칠 드는지도 셈해 줘."
        case .english: return "How about this break? Tap to see it on a calendar, no app needed, and check how many leave days it would take you."
        case .japanese: return "この連休どう？タップするとアプリなしでカレンダーが見られて、自分なら有給が何日いるかも計算できるよ。"
        case .chinese: return "这个假期怎么样？点开无需 App 就能在日历上看到，还能算出你要请几天假。"
        case .german: return "Wie wär’s mit diesem Urlaub? Antippen, ohne App im Kalender ansehen und ausrechnen, wie viele Urlaubstage du bräuchtest."
        case .french: return "Que dis-tu de ces congés ? Touche le lien pour les voir sur un calendrier, sans app, et calculer combien de jours il te faudrait."
        case .spanish: return "¿Qué te parece este puente? Tócalo para verlo en un calendario sin app y calcular cuántos días de vacaciones necesitarías."
        case .italian: return "Che ne dici di questo ponte? Tocca il link per vederlo in calendario senza app e calcolare quanti giorni di ferie ti servono."
        case .portuguese: return "Que tal este feriadão? Toque para ver no calendário sem precisar do app e calcular quantos dias de férias você usaria."
        case .chineseTraditional: return "這個連假如何？點開不用 App 就能在月曆上看到，還能算出你要請幾天假。"
        case .dutch: return "Wat vind je van deze vakantie? Tik om hem zonder app in een kalender te zien en te berekenen hoeveel verlofdagen jij nodig hebt."
        case .swedish: return "Vad sägs om den här ledigheten? Tryck för att se den i en kalender utan app och räkna ut hur många semesterdagar du skulle behöva."
        case .norwegian: return "Hva med denne ferien? Trykk for å se den i en kalender uten app og regne ut hvor mange feriedager du trenger."
        case .danish: return "Hvad med denne ferie? Tryk for at se den i en kalender uden app og regne ud, hvor mange feriedage du skal bruge."
        case .finnish: return "Mitä sanot tästä lomasta? Napauta, niin näet sen kalenterissa ilman sovellusta ja voit laskea, montako lomapäivää tarvitsisit."
        case .polish: return "Co powiesz na ten urlop? Stuknij, by zobaczyć go w kalendarzu bez aplikacji i policzyć, ile dni urlopu potrzebujesz."
        case .czech: return "Co říkáš na tohle volno? Klepni a uvidíš ho v kalendáři bez aplikace a spočítáš si, kolik dní dovolené bys potřeboval."
        case .greek: return "Τι λες γι’ αυτές τις διακοπές; Πάτα για να τις δεις σε ημερολόγιο χωρίς εφαρμογή και να υπολογίσεις πόσες μέρες άδειας θα χρειαστείς."
        case .turkish: return "Bu tatile ne dersin? Dokun, uygulama olmadan takvimde gör ve sana kaç gün izin gerektiğini hesapla."
        case .russian: return "Как тебе такой отпуск? Нажми, и увидишь его в календаре без приложения и посчитаешь, сколько дней отпуска нужно тебе."
        case .indonesian: return "Gimana menurutmu libur panjang ini? Ketuk untuk melihatnya di kalender tanpa aplikasi dan hitung berapa hari cuti yang kamu perlukan."
        case .thai: return "วันหยุดยาวนี้เป็นไง? แตะดูในปฏิทินได้โดยไม่ต้องมีแอป และคำนวณว่าคุณต้องลากี่วัน"
        case .vietnamese: return "Kỳ nghỉ này thế nào? Chạm để xem trên lịch mà không cần ứng dụng và tính xem bạn cần bao nhiêu ngày phép."
        case .arabic: return "ما رأيك في هذه الإجازة؟ اضغط لتراها في التقويم دون تطبيق واحسب كم يوم إجازة تحتاج."
        }
    }
}
