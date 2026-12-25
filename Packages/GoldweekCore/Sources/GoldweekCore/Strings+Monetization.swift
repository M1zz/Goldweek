//
//  Strings+Monetization.swift
//  Goldweek
//
//  2.4.0 유료화 정리 — 연간 구독·평생 구매 고르기, 구독 고지, 새로 Pro가 된 기능 문구.
//  무료 한도 미리 알림 · 응원(팁) · 선물 행 문구.
//  무엇을 왜 Pro로 두는지는 docs/MONETIZATION.md.
//

import Foundation

extension Strings {
    private static var moneyLang: AppLanguage { LanguageManager.shared.currentLanguage }

    /// 요금제 카드 — 연간 구독
    public static var planYearly: String {
        switch moneyLang {
        case .korean: return "연간"
        case .english: return "Yearly"
        case .swedish: return "Årsvis"
        case .norwegian: return "Årlig"
        case .danish: return "Årligt"
        case .finnish: return "Vuosittain"
        case .polish: return "Rocznie"
        case .czech: return "Ročně"
        case .greek: return "Ετήσια"
        case .turkish: return "Yıllık"
        case .russian: return "На год"
        case .indonesian: return "Tahunan"
        case .thai: return "รายปี"
        case .vietnamese: return "Theo năm"
        case .arabic: return "سنوي"
        case .dutch: return "Per jaar"
        case .japanese: return "年額"
        case .chinese: return "按年"
        case .german: return "Jährlich"
        case .french: return "Annuel"
        case .spanish: return "Anual"
        case .italian: return "Annuale"
        case .portuguese: return "Anual"
        case .chineseTraditional: return "年繳"
        }
    }

    /// 요금제 카드 — 평생 구매
    public static var planLifetime: String {
        switch moneyLang {
        case .korean: return "평생"
        case .english: return "Lifetime"
        case .swedish: return "Livstid"
        case .norwegian: return "Livstid"
        case .danish: return "Livstid"
        case .finnish: return "Elinikäinen"
        case .polish: return "Na zawsze"
        case .czech: return "Navždy"
        case .greek: return "Εφ’ όρου ζωής"
        case .turkish: return "Ömür boyu"
        case .russian: return "Навсегда"
        case .indonesian: return "Selamanya"
        case .thai: return "ตลอดชีพ"
        case .vietnamese: return "Trọn đời"
        case .arabic: return "مدى الحياة"
        case .dutch: return "Levenslang"
        case .japanese: return "買い切り"
        case .chinese: return "永久"
        case .german: return "Lebenslang"
        case .french: return "À vie"
        case .spanish: return "De por vida"
        case .italian: return "A vita"
        case .portuguese: return "Vitalício"
        case .chineseTraditional: return "終身"
        }
    }

    /// 연간 가격 — "연 ₩X"
    public static func yearlyPriceLabel(_ price: String) -> String {
        switch moneyLang {
        case .korean: return "연 \(price)"
        case .english: return "\(price)/year"
        case .swedish: return "\(price)/år"
        case .norwegian: return "\(price)/år"
        case .danish: return "\(price)/år"
        case .finnish: return "\(price)/vuosi"
        case .polish: return "\(price)/rok"
        case .czech: return "\(price)/rok"
        case .greek: return "\(price)/έτος"
        case .turkish: return "Yıllık \(price)"
        case .russian: return "\(price) в год"
        case .indonesian: return "\(price)/tahun"
        case .thai: return "\(price)/ปี"
        case .vietnamese: return "\(price)/năm"
        case .arabic: return "\(price) سنويًا"
        case .dutch: return "\(price) per jaar"
        case .japanese: return "年額 \(price)"
        case .chinese: return "每年 \(price)"
        case .german: return "\(price)/Jahr"
        case .french: return "\(price)/an"
        case .spanish: return "\(price)/año"
        case .italian: return "\(price)/anno"
        case .portuguese: return "\(price)/ano"
        case .chineseTraditional: return "每年 \(price)"
        }
    }

    /// 연간 가격을 달로 나눈 값 — "한 달 ₩X꼴"
    public static func perMonthHint(_ price: String) -> String {
        switch moneyLang {
        case .korean: return "한 달 \(price)꼴"
        case .english: return "Just \(price) a month"
        case .swedish: return "Bara \(price) i månaden"
        case .norwegian: return "Bare \(price) i måneden"
        case .danish: return "Kun \(price) om måneden"
        case .finnish: return "Vain \(price) kuussa"
        case .polish: return "Tylko \(price) miesięcznie"
        case .czech: return "Jen \(price) měsíčně"
        case .greek: return "Μόνο \(price) τον μήνα"
        case .turkish: return "Ayda yalnızca \(price)"
        case .russian: return "Всего \(price) в месяц"
        case .indonesian: return "Setara \(price) per bulan"
        case .thai: return "เฉลี่ยเดือนละ \(price)"
        case .vietnamese: return "Chỉ khoảng \(price) mỗi tháng"
        case .arabic: return "ما يعادل \(price) شهريًا"
        case .dutch: return "Omgerekend \(price) per maand"
        case .japanese: return "月あたり約\(price)"
        case .chinese: return "每月约 \(price)"
        case .german: return "Nur \(price) im Monat"
        case .french: return "Soit \(price) par mois"
        case .spanish: return "Solo \(price) al mes"
        case .italian: return "Solo \(price) al mese"
        case .portuguese: return "Só \(price) por mês"
        case .chineseTraditional: return "每月約 \(price)"
        }
    }

    /// 구매 버튼
    public static var startPro: String {
        switch moneyLang {
        case .korean: return "Pro 시작하기"
        case .english: return "Start Pro"
        case .swedish: return "Starta Pro"
        case .norwegian: return "Start Pro"
        case .danish: return "Start Pro"
        case .finnish: return "Aloita Pro"
        case .polish: return "Włącz Pro"
        case .czech: return "Začít s Pro"
        case .greek: return "Ξεκίνα με το Pro"
        case .turkish: return "Pro'yu başlat"
        case .russian: return "Перейти на Pro"
        case .indonesian: return "Mulai Pro"
        case .thai: return "เริ่มใช้ Pro"
        case .vietnamese: return "Bắt đầu dùng Pro"
        case .arabic: return "ابدأ مع برو"
        case .dutch: return "Begin met Pro"
        case .japanese: return "Proをはじめる"
        case .chinese: return "开始使用 Pro"
        case .german: return "Pro starten"
        case .french: return "Passer à Pro"
        case .spanish: return "Empezar con Pro"
        case .italian: return "Inizia con Pro"
        case .portuguese: return "Obter o Pro"
        case .chineseTraditional: return "開始使用 Pro"
        }
    }

    /// 자동 갱신 구독 고지 — App Store 심사 필수 문구. 구매 버튼 바로 아래에 둔다.
    public static var subscriptionDisclosure: String {
        switch moneyLang {
        case .korean: return "연간 구독은 기간이 끝나기 24시간 전까지 해지하지 않으면 같은 가격으로 자동 갱신돼요. 결제는 Apple 계정으로 청구되고, 설정 > Apple 계정 > 구독에서 언제든 해지할 수 있어요. 평생 구매는 한 번만 결제해요."
        case .english: return "The yearly plan renews automatically at the same price unless you turn it off at least 24 hours before the period ends. Payment is charged to your Apple Account. Manage or cancel anytime in Settings > Apple Account > Subscriptions. Lifetime is a single payment."
        case .swedish: return "Årsplanen förnyas automatiskt till samma pris om du inte stänger av den minst 24 timmar innan perioden tar slut. Betalningen dras från ditt Apple-konto. Hantera eller avsluta när som helst i Inställningar > Apple-konto > Prenumerationer. Livstidslicensen är en engångsbetalning."
        case .norwegian: return "Årsabonnementet fornyes automatisk til samme pris med mindre du slår det av minst 24 timer før perioden er over. Beløpet belastes Apple-kontoen din. Administrer eller avslutt når som helst i Innstillinger > Apple-konto > Abonnementer. «For alltid» betales bare én gang."
        case .danish: return "Årsabonnementet fornyes automatisk til samme pris, medmindre du slår det fra mindst 24 timer før perioden udløber. Betalingen trækkes fra din Apple-konto. Administrer eller opsig når som helst under Indstillinger > Apple-konto > Abonnementer. Køb for altid betales én gang."
        case .finnish: return "Vuositilaus uusiutuu automaattisesti samaan hintaan, ellei sitä peru viimeistään 24 tuntia ennen kauden päättymistä. Maksu veloitetaan Apple-tililtäsi. Voit hallita tai perua tilauksen milloin tahansa: Asetukset > Apple-tili > Tilaukset. Elinikäinen maksetaan kerran."
        case .polish: return "Plan roczny odnawia się automatycznie w tej samej cenie, chyba że wyłączysz go co najmniej 24 godziny przed końcem okresu. Opłata zostanie pobrana z konta Apple. Zarządzaj subskrypcją lub anuluj ją w dowolnej chwili w Ustawienia > Konto Apple > Subskrypcje. Plan na zawsze to jednorazowa płatność."
        case .czech: return "Roční předplatné se automaticky obnoví za stejnou cenu, pokud ho nevypneš nejpozději 24 hodin před koncem období. Platba se strhne z tvého účtu Apple. Spravovat nebo zrušit ho můžeš kdykoli v Nastavení > Účet Apple > Předplatné. Možnost Navždy zaplatíš jen jednou."
        case .greek: return "Το ετήσιο πρόγραμμα ανανεώνεται αυτόματα στην ίδια τιμή, εκτός αν το απενεργοποιήσεις τουλάχιστον 24 ώρες πριν λήξει η περίοδος. Η χρέωση γίνεται στον λογαριασμό Apple σου. Μπορείς να το ακυρώσεις όποτε θέλεις στις Ρυθμίσεις > Λογαριασμός Apple > Συνδρομές. Η αγορά εφ’ όρου ζωής πληρώνεται μία φορά."
        case .turkish: return "Yıllık plan, dönem bitmeden en az 24 saat önce kapatmazsan aynı fiyatla otomatik olarak yenilenir. Ödeme Apple Hesabından alınır. Ayarlar > Apple Hesabı > Abonelikler bölümünden dilediğin zaman yönetebilir veya iptal edebilirsin. Ömür boyu seçeneği tek seferlik ödemedir."
        case .russian: return "Годовая подписка продлевается автоматически по той же цене, если не отключить её как минимум за 24 часа до конца периода. Оплата списывается с вашего аккаунта Apple. Управлять подпиской или отменить её можно в любой момент: Настройки > Аккаунт Apple > Подписки. Вариант «Навсегда» оплачивается один раз."
        case .indonesian: return "Paket tahunan diperpanjang otomatis dengan harga yang sama kecuali kamu mematikannya paling lambat 24 jam sebelum periode berakhir. Pembayaran ditagihkan ke Akun Apple kamu. Kelola atau batalkan kapan saja di Pengaturan > Akun Apple > Langganan. Paket Selamanya cukup dibayar sekali."
        case .thai: return "แผนรายปีจะต่ออายุอัตโนมัติในราคาเดิม เว้นแต่คุณจะปิดก่อนสิ้นสุดรอบอย่างน้อย 24 ชั่วโมง ระบบจะเรียกเก็บเงินจากบัญชี Apple ของคุณ จัดการหรือยกเลิกได้ทุกเมื่อที่ การตั้งค่า > บัญชี Apple > การสมัครรับ ส่วนแบบตลอดชีพจ่ายครั้งเดียว"
        case .vietnamese: return "Gói năm tự động gia hạn với cùng mức giá trừ khi bạn tắt ít nhất 24 giờ trước khi kỳ hạn kết thúc. Tiền được trừ vào Tài khoản Apple của bạn. Bạn có thể quản lý hoặc hủy bất cứ lúc nào trong Cài đặt > Tài khoản Apple > Đăng ký. Gói trọn đời chỉ trả một lần."
        case .arabic: return "يتجدد الاشتراك السنوي تلقائيًا بالسعر نفسه ما لم توقفه قبل نهاية المدة بـ 24 ساعة على الأقل. يُحتسب المبلغ على حساب Apple، ويمكنك الإيقاف في أي وقت من الإعدادات > حساب Apple > الاشتراكات. شراء مدى الحياة يُدفع مرة واحدة فقط."
        case .dutch: return "Het jaarabonnement wordt automatisch verlengd tegen dezelfde prijs, tenzij je het minstens 24 uur voor het einde van de periode uitzet. De betaling gaat via je Apple Account. Beheer of zeg op wanneer je wilt via Instellingen > Apple Account > Abonnementen. ‘Voor altijd’ betaal je maar één keer."
        case .japanese: return "年額プランは、期間終了の24時間前までに解約しない限り同じ料金で自動更新されます。お支払いはApple Accountに請求されます。設定 > Apple Account > サブスクリプション からいつでも管理・解約できます。買い切りは一度のお支払いです。"
        case .chinese: return "年度订阅会以相同价格自动续订，除非你在本期结束前至少 24 小时关闭。费用将从你的 Apple账户扣除。你可以随时在“设置 > Apple账户 > 订阅”中管理或取消。永久版只需付款一次。"
        case .german: return "Das Jahresabo verlängert sich automatisch zum gleichen Preis, wenn du es nicht spätestens 24 Stunden vor Ablauf kündigst. Die Zahlung erfolgt über deinen Apple Account. Verwalten oder kündigen kannst du jederzeit unter Einstellungen > Apple Account > Abonnements. Beim Einmalkauf zahlst du nur einmal."
        case .french: return "L’abonnement annuel se renouvelle automatiquement au même prix, sauf si vous le désactivez au moins 24 heures avant la fin de la période. Le paiement est débité de votre compte Apple. Gérez-le ou résiliez-le à tout moment dans Réglages > Compte Apple > Abonnements. L’option À vie se paie une seule fois."
        case .spanish: return "El plan anual se renueva automáticamente al mismo precio, salvo que lo desactives al menos 24 horas antes de que termine el periodo. El cobro se hace en tu cuenta de Apple. Puedes gestionarlo o cancelarlo cuando quieras en Ajustes > Cuenta de Apple > Suscripciones. La compra de por vida se paga una sola vez."
        case .italian: return "Il piano annuale si rinnova automaticamente allo stesso prezzo, a meno che tu non lo disattivi almeno 24 ore prima della fine del periodo. Il pagamento viene addebitato sul tuo Apple Account. Puoi gestirlo o annullarlo quando vuoi in Impostazioni > Apple Account > Abbonamenti. La licenza a vita si paga una volta sola."
        case .portuguese: return "O plano anual é renovado automaticamente pelo mesmo preço, a menos que você o desative pelo menos 24 horas antes do fim do período. A cobrança é feita na sua Conta Apple. Gerencie ou cancele quando quiser em Ajustes > Conta Apple > Assinaturas. O Vitalício é pago uma única vez."
        case .chineseTraditional: return "年度訂閱會以相同價格自動續訂，除非你在本期結束前至少 24 小時關閉。費用將從你的 Apple 帳號扣款。你可以隨時在「設定 > Apple 帳號 > 訂閱項目」中管理或取消。終身版只需付款一次。"
        }
    }

    /// 설정 — 구독 관리 버튼
    public static var manageSubscription: String {
        switch moneyLang {
        case .korean: return "구독 관리"
        case .english: return "Manage Subscription"
        case .swedish: return "Hantera prenumeration"
        case .norwegian: return "Administrer abonnement"
        case .danish: return "Administrer abonnement"
        case .finnish: return "Hallitse tilausta"
        case .polish: return "Zarządzaj subskrypcją"
        case .czech: return "Spravovat předplatné"
        case .greek: return "Διαχείριση συνδρομής"
        case .turkish: return "Aboneliği yönet"
        case .russian: return "Управлять подпиской"
        case .indonesian: return "Kelola langganan"
        case .thai: return "จัดการการสมัครรับ"
        case .vietnamese: return "Quản lý đăng ký"
        case .arabic: return "إدارة الاشتراك"
        case .dutch: return "Abonnement beheren"
        case .japanese: return "サブスクリプションを管理"
        case .chinese: return "管理订阅"
        case .german: return "Abo verwalten"
        case .french: return "Gérer l’abonnement"
        case .spanish: return "Gestionar suscripción"
        case .italian: return "Gestisci abbonamento"
        case .portuguese: return "Gerenciar assinatura"
        case .chineseTraditional: return "管理訂閱"
        }
    }

    /// 설정 — 연간 구독 중 (date는 이미 현지 형식으로 만든 날짜)
    public static func yearlyPlanUntil(_ date: String) -> String {
        switch moneyLang {
        case .korean: return "연간 구독 · \(date)까지"
        case .english: return "Yearly plan · through \(date)"
        case .swedish: return "Årsplan · t.o.m. \(date)"
        case .norwegian: return "Årsabonnement · t.o.m. \(date)"
        case .danish: return "Årsabonnement · t.o.m. \(date)"
        case .finnish: return "Vuositilaus · \(date) asti"
        case .polish: return "Plan roczny · do \(date)"
        case .czech: return "Roční předplatné · do \(date)"
        case .greek: return "Ετήσιο πρόγραμμα · έως \(date)"
        case .turkish: return "Yıllık plan · \(date) tarihine kadar"
        case .russian: return "Годовая подписка · до \(date)"
        case .indonesian: return "Paket tahunan · sampai \(date)"
        case .thai: return "แผนรายปี · ถึง \(date)"
        case .vietnamese: return "Gói năm · đến \(date)"
        case .arabic: return "اشتراك سنوي · حتى \(date)"
        case .dutch: return "Jaarabonnement · t/m \(date)"
        case .japanese: return "年額プラン・\(date)まで"
        case .chinese: return "年度订阅 · 至 \(date)"
        case .german: return "Jahresabo · bis \(date)"
        case .french: return "Abonnement annuel · jusqu’au \(date)"
        case .spanish: return "Plan anual · hasta el \(date)"
        case .italian: return "Piano annuale · fino al \(date)"
        case .portuguese: return "Plano anual · até \(date)"
        case .chineseTraditional: return "年度訂閱 · 至 \(date)"
        }
    }

    /// 온보딩 Pro 화면 부제 — 예전 "한 번 결제로 영구히"는 구독이 생겨 맞지 않는다
    public static var proOnboardingPitch: String {
        switch moneyLang {
        case .korean: return "남은 연차로 가장 길게 쉬는 방법을 앱이 찾아 드려요"
        case .english: return "Let the app find the longest breaks your remaining leave can make"
        case .swedish: return "Låt appen hitta de längsta ledigheterna dina dagar räcker till"
        case .norwegian: return "La appen finne de lengste friperiodene feriedagene dine kan gi"
        case .danish: return "Lad appen finde de længste friperioder, dine feriedage rækker til"
        case .finnish: return "Sovellus etsii pisimmät vapaat, jotka lomapäivilläsi saa"
        case .polish: return "Aplikacja znajdzie najdłuższy wypoczynek z Twoich dni urlopu"
        case .czech: return "Aplikace najde nejdelší volno, které ti dny dovolené dají"
        case .greek: return "Η εφαρμογή βρίσκει πώς να κάνεις τις πιο μεγάλες διακοπές με την άδεια που σου μένει"
        case .turkish: return "İzin günlerinle en uzun tatili uygulama bulsun"
        case .russian: return "Приложение подскажет, как отдохнуть дольше всего на оставшиеся дни отпуска"
        case .indonesian: return "Biar aplikasi yang mencari libur terpanjang dari sisa cutimu"
        case .thai: return "ให้แอปหาช่วงพักที่ยาวที่สุดจากวันลาที่คุณมี"
        case .vietnamese: return "Để ứng dụng tìm kỳ nghỉ dài nhất từ số ngày phép của bạn"
        case .arabic: return "دع التطبيق يجد لك أطول عطلة ممكنة برصيد إجازتك"
        case .dutch: return "Laat de app de langste vakanties vinden met je resterende verlof"
        case .japanese: return "残りの有給でいちばん長く休める方法をアプリが見つけます"
        case .chinese: return "让 App 用你剩下的年假拼出最长的假期"
        case .german: return "Die App findet die längsten Auszeiten für deine Urlaubstage"
        case .french: return "L’app trouve les plus longues pauses avec vos jours de congé"
        case .spanish: return "La app encuentra los descansos más largos con tus días libres"
        case .italian: return "L’app trova le pause più lunghe con i tuoi giorni di ferie"
        case .portuguese: return "O app encontra as folgas mais longas com seus dias de férias"
        case .chineseTraditional: return "讓 App 用你剩下的特休湊出最長的假期"
        }
    }

    /// Pro 기능 — 내 규칙대로 (연간 한도·넘겨 쓰기·학교 달력)
    public static var proFeatureRulesTitle: String {
        switch moneyLang {
        case .korean: return "내 회사·학교 규칙 그대로"
        case .english: return "Your workplace rules, built in"
        case .swedish: return "Din arbetsplats regler, inbyggda"
        case .norwegian: return "Arbeidsplassens egne regler"
        case .danish: return "Din arbejdsplads' egne regler"
        case .finnish: return "Työpaikkasi säännöt mukana"
        case .polish: return "Zasady Twojej pracy w aplikacji"
        case .czech: return "Pravidla vaší práce přímo v aplikaci"
        case .greek: return "Οι κανόνες της δουλειάς ή του σχολείου σου, όπως είναι"
        case .turkish: return "İş yerinin kuralları hazır"
        case .russian: return "Правила вашей работы — прямо в приложении"
        case .indonesian: return "Aturan kantor atau sekolahmu, sudah ada"
        case .thai: return "ตั้งตามกฎของที่ทำงานคุณ"
        case .vietnamese: return "Đúng quy định nơi bạn làm việc"
        case .arabic: return "قواعد عملك ومدرستك كما هي"
        case .dutch: return "Volgens de regels van je werk of school"
        case .japanese: return "職場や学校のルールそのままに"
        case .chinese: return "按你单位的规定来"
        case .german: return "Nach den Regeln deiner Firma oder Schule"
        case .french: return "Les règles de votre travail, intégrées"
        case .spanish: return "Con las reglas de tu trabajo o escuela"
        case .italian: return "Le regole della tua azienda o scuola, già incluse"
        case .portuguese: return "As regras da sua empresa ou escola"
        case .chineseTraditional: return "照你公司或學校的規定來"
        }
    }

    public static var proFeatureRulesDesc: String {
        switch moneyLang {
        case .korean: return "휴가 종류별 연간 한도와 넘겨 쓰기, 학교 달력 사진으로 방학 한 번에 넣기"
        case .english: return "Yearly allowances and carry-over per leave type, plus school calendars from a photo"
        case .swedish: return "Årskvoter och överföring per ledighetstyp, och skolkalendrar från ett foto"
        case .norwegian: return "Årlige kvoter og overføring per fraværstype, og skolekalendere fra et bilde"
        case .danish: return "Årlige kvoter og overførsel pr. fraværstype samt skolekalendere fra et foto"
        case .finnish: return "Vuosikiintiöt ja siirrot vapaatyypeittäin sekä koululomat kerralla koulun kalenterin kuvasta"
        case .polish: return "Roczne limity i przenoszenie dla każdego rodzaju urlopu oraz szkolny kalendarz ze zdjęcia"
        case .czech: return "Roční limity a převod podle typu volna a prázdniny najednou z fotky školního kalendáře"
        case .greek: return "Ετήσια όρια και μεταφορά ανά είδος άδειας, και σχολικό ημερολόγιο από φωτογραφία"
        case .turkish: return "İzin türüne göre yıllık hak ve devir, fotoğraftan okul takvimi"
        case .russian: return "Годовые лимиты и перенос по видам отпуска, школьный календарь по фото"
        case .indonesian: return "Jatah tahunan dan sisa yang terbawa per jenis cuti, plus kalender sekolah dari foto"
        case .thai: return "โควตารายปีและยกยอดแยกตามประเภทการลา พร้อมนำเข้าปฏิทินโรงเรียนจากรูปภาพ"
        case .vietnamese: return "Hạn mức năm và chuyển phép theo từng loại nghỉ, cùng lịch trường học từ ảnh chụp"
        case .arabic: return "حد سنوي وترحيل لكل نوع إجازة، وإضافة العطل المدرسية دفعة واحدة من صورة التقويم"
        case .dutch: return "Jaartegoed per verloftype en restant meenemen, plus schoolvakanties in één keer vanaf een foto"
        case .japanese: return "休暇の種類ごとの年間上限と繰り越し、学校カレンダーの写真から長期休みをまとめて登録"
        case .chinese: return "按假期类型设年度额度和结转，拍照导入校历"
        case .german: return "Jahreskontingente und Übertrag je Urlaubsart, dazu Schulkalender per Foto"
        case .french: return "Quotas annuels et report par type d’absence, et calendrier scolaire depuis une photo"
        case .spanish: return "Cupos anuales y arrastre por tipo de ausencia, y calendario escolar desde una foto"
        case .italian: return "Monte annuo e riporto per tipo di assenza, e calendario scolastico da una foto"
        case .portuguese: return "Cotas anuais e saldo transferido por tipo de folga, e calendário escolar por foto"
        case .chineseTraditional: return "依假別設定年度額度與遞延，拍照匯入學校行事曆"
        }
    }

    /// 페이월 비교표 — 휴가 종류별 연간 한도
    public static var paywallAllowanceFeature: String {
        switch moneyLang {
        case .korean: return "종류별 연간 한도·넘겨 쓰기"
        case .english: return "Allowances & carry-over"
        case .swedish: return "Kvoter och överföring"
        case .norwegian: return "Kvoter og overføring"
        case .danish: return "Kvoter og overførsel"
        case .finnish: return "Kiintiöt ja siirrot"
        case .polish: return "Limity i przenoszenie"
        case .czech: return "Limity a převod"
        case .greek: return "Όρια και μεταφορά"
        case .turkish: return "Haklar ve devir"
        case .russian: return "Лимиты и перенос"
        case .indonesian: return "Jatah dan sisa terbawa"
        case .thai: return "โควตาและการยกยอด"
        case .vietnamese: return "Hạn mức và chuyển phép"
        case .arabic: return "حدود سنوية وترحيل لكل نوع"
        case .dutch: return "Jaartegoed en restant meenemen"
        case .japanese: return "種類別の上限と繰り越し"
        case .chinese: return "按类型额度与结转"
        case .german: return "Kontingente und Übertrag"
        case .french: return "Quotas et report"
        case .spanish: return "Cupos y arrastre"
        case .italian: return "Monte annuo e riporto"
        case .portuguese: return "Cotas e saldo transferido"
        case .chineseTraditional: return "各假別的額度與遞延"
        }
    }

    /// 휴가 종류 편집 — 무료 사용자에게 한도 토글 아래 안내
    public static var allowanceProFooter: String {
        switch moneyLang {
        case .korean: return "연간 한도와 넘겨 쓰기는 Pro에서 쓸 수 있어요. 종류를 만들고 기록하는 건 무료예요."
        case .english: return "Yearly allowances and carry-over are part of Pro. Creating and logging leave types stays free."
        case .swedish: return "Årskvoter och överföring ingår i Pro. Att skapa och registrera ledighetstyper är fortfarande gratis."
        case .norwegian: return "Årlige kvoter og overføring er en del av Pro. Å lage og føre fraværstyper er fortsatt gratis."
        case .danish: return "Årlige kvoter og overførsel er en del af Pro. Det er stadig gratis at oprette og registrere fraværstyper."
        case .finnish: return "Vuosikiintiöt ja siirrot kuuluvat Pro-versioon. Vapaatyyppien luominen ja kirjaaminen on edelleen ilmaista."
        case .polish: return "Roczne limity i przenoszenie są w Pro. Tworzenie i zapisywanie rodzajów urlopu pozostaje bezpłatne."
        case .czech: return "Roční limity a převod jsou součástí Pro. Vytvářet a zapisovat typy volna můžeš dál zdarma."
        case .greek: return "Τα ετήσια όρια και η μεταφορά είναι μέρος του Pro. Η δημιουργία και καταγραφή ειδών άδειας παραμένει δωρεάν."
        case .turkish: return "Yıllık haklar ve devir Pro'ya dahildir. İzin türü oluşturmak ve kaydetmek ücretsiz kalır."
        case .russian: return "Годовые лимиты и перенос доступны в Pro. Создавать виды отпуска и вести записи можно бесплатно."
        case .indonesian: return "Jatah tahunan dan sisa terbawa ada di Pro. Membuat dan mencatat jenis cuti tetap gratis."
        case .thai: return "โควตารายปีและการยกยอดอยู่ใน Pro ส่วนการสร้างและบันทึกประเภทการลายังใช้ได้ฟรี"
        case .vietnamese: return "Hạn mức năm và chuyển phép có trong Pro. Tạo và ghi lại các loại nghỉ vẫn miễn phí."
        case .arabic: return "الحد السنوي والترحيل متاحان مع برو. إنشاء الأنواع وتسجيل الإجازات يبقى مجانيًا."
        case .dutch: return "Een jaartegoed instellen en het restant meenemen kan met Pro. Verloftypes maken en bijhouden blijft gratis."
        case .japanese: return "年間上限と繰り越しはProの機能です。種類を作って記録するのは無料のままです。"
        case .chinese: return "年度额度和结转属于 Pro 功能。创建和记录假期类型仍然免费。"
        case .german: return "Jahreskontingente und Übertrag gehören zu Pro. Urlaubsarten anlegen und eintragen bleibt kostenlos."
        case .french: return "Les quotas annuels et le report font partie de Pro. Créer et noter des types d’absence reste gratuit."
        case .spanish: return "Los cupos anuales y el arrastre son parte de Pro. Crear y registrar tipos de ausencia sigue siendo gratis."
        case .italian: return "Il monte annuo e il riporto fanno parte di Pro. Creare e registrare i tipi di assenza resta gratis."
        case .portuguese: return "Cotas anuais e saldo transferido fazem parte do Pro. Criar e registrar tipos de folga continua grátis."
        case .chineseTraditional: return "年度額度與遞延屬於 Pro 功能。建立和記錄假別仍然免費。"
        }
    }

    /// 2.4.0 전에 설치한 무료 사용자 — 새로 Pro가 된 기능을 계속 쓴다는 안내
    public static var legacyFeaturesNote: String {
        switch moneyLang {
        case .korean: return "먼저 써 주셔서 고마워요. 학교 달력 가져오기와 종류별 연간 한도는 계속 무료로 쓸 수 있어요."
        case .english: return "Thanks for being an early user. School calendar import and yearly allowances stay free for you."
        case .swedish: return "Tack för att du var med tidigt. Import av skolkalender och årskvoter förblir gratis för dig."
        case .norwegian: return "Takk for at du var med tidlig. Import av skolekalender og årlige kvoter forblir gratis for deg."
        case .danish: return "Tak, fordi du var med fra starten. Import af skolekalender og årlige kvoter forbliver gratis for dig."
        case .finnish: return "Kiitos, että olit mukana alusta asti. Koulukalenterin tuonti ja vuosikiintiöt pysyvät sinulle ilmaisina."
        case .polish: return "Dziękujemy, że jesteś z nami od początku. Import kalendarza szkolnego i roczne limity pozostają dla Ciebie bezpłatne."
        case .czech: return "Díky, že jsi s námi od začátku. Import školního kalendáře a roční limity ti zůstávají zdarma."
        case .greek: return "Ευχαριστούμε που είσαι μαζί μας από νωρίς. Η εισαγωγή σχολικού ημερολογίου και τα ετήσια όρια μένουν δωρεάν για εσένα."
        case .turkish: return "Bizi erkenden kullandığın için teşekkürler. Okul takvimi aktarma ve yıllık haklar senin için ücretsiz kalıyor."
        case .russian: return "Спасибо, что вы с нами с самого начала. Импорт школьного календаря и годовые лимиты останутся для вас бесплатными."
        case .indonesian: return "Terima kasih sudah memakai sejak awal. Impor kalender sekolah dan jatah tahunan tetap gratis untukmu."
        case .thai: return "ขอบคุณที่ใช้กันมาตั้งแต่แรก การนำเข้าปฏิทินโรงเรียนและโควตารายปียังใช้ได้ฟรีสำหรับคุณ"
        case .vietnamese: return "Cảm ơn bạn đã dùng từ sớm. Nhập lịch trường học và hạn mức năm vẫn miễn phí cho bạn."
        case .arabic: return "شكرًا لأنك من أوائل مستخدمينا. استيراد التقويم الدراسي والحدود السنوية لكل نوع يبقيان مجانيين لك."
        case .dutch: return "Bedankt dat je er vroeg bij was. Schoolkalender importeren en jaartegoed blijven voor jou gratis."
        case .japanese: return "早くから使ってくださりありがとうございます。学校カレンダーの取り込みと年間上限は引き続き無料です。"
        case .chinese: return "感谢你一直以来的使用。导入校历和年度额度对你继续免费。"
        case .german: return "Danke, dass du von Anfang an dabei bist. Schulkalender-Import und Jahreskontingente bleiben für dich kostenlos."
        case .french: return "Merci d’être là depuis le début. L’import du calendrier scolaire et les quotas annuels restent gratuits pour vous."
        case .spanish: return "Gracias por estar desde el principio. Importar el calendario escolar y los cupos anuales siguen siendo gratis para ti."
        case .italian: return "Grazie per essere con noi dall’inizio. L’importazione del calendario scolastico e il monte annuo restano gratis per te."
        case .portuguese: return "Obrigado por estar com a gente desde o começo. Importar o calendário escolar e as cotas anuais continuam grátis para você."
        case .chineseTraditional: return "感謝你很早就開始使用。匯入學校行事曆與年度額度，你仍可繼續免費使用。"
        }
    }
}

// MARK: - 칸 (무료 · 플러스 · 프로)

extension Strings {
    /// 칸 이름
    public static func trimName(_ tier: ProTier) -> String {
        switch tier {
        case .free: return pick([.korean: "무료", .english: "Free", .japanese: "無料", .chinese: "免费版", .german: "Gratis", .french: "Gratuit", .spanish: "Gratis", .italian: "Gratis", .portuguese: "Grátis", .chineseTraditional: "免費版", .dutch: "Gratis", .swedish: "Gratis", .norwegian: "Gratis", .danish: "Gratis", .finnish: "Ilmainen", .polish: "Darmowy", .czech: "Zdarma", .greek: "Δωρεάν", .turkish: "Ücretsiz", .russian: "Бесплатно", .indonesian: "Gratis", .thai: "ฟรี", .vietnamese: "Miễn phí", .arabic: "مجانية"])
        case .plus: return pick([.korean: "플러스", .english: "Plus", .japanese: "プラス", .chinese: "Plus", .german: "Plus", .french: "Plus", .spanish: "Plus", .italian: "Plus", .portuguese: "Plus", .chineseTraditional: "Plus", .dutch: "Plus", .swedish: "Plus", .norwegian: "Plus", .danish: "Plus", .finnish: "Plus", .polish: "Plus", .czech: "Plus", .greek: "Plus", .turkish: "Plus", .russian: "Plus", .indonesian: "Plus", .thai: "Plus", .vietnamese: "Plus", .arabic: "بلس"])
        case .pro: return pick([.korean: "프로", .english: "Pro", .japanese: "プロ", .chinese: "Pro", .german: "Pro", .french: "Pro", .spanish: "Pro", .italian: "Pro", .portuguese: "Pro", .chineseTraditional: "Pro", .dutch: "Pro", .swedish: "Pro", .norwegian: "Pro", .danish: "Pro", .finnish: "Pro", .polish: "Pro", .czech: "Pro", .greek: "Pro", .turkish: "Pro", .russian: "Pro", .indonesian: "Pro", .thai: "Pro", .vietnamese: "Pro", .arabic: "برو"])
        }
    }

    /// 칸 한 줄 설명
    public static func trimTagline(_ tier: ProTier) -> String {
        switch tier {
        case .free: return pick([.korean: "연차를 놓치지 않고, 올해 가장 긴 연휴를 찾아보세요.", .english: "Never lose a leave day, and find this year’s longest breaks.", .japanese: "休暇を無駄にせず、今年いちばん長い連休を見つけましょう。", .chinese: "不错过任何年假，找到今年最长的假期。", .german: "Verliere keinen Urlaubstag und finde die längsten Pausen des Jahres.", .french: "Ne perdez aucun jour de congé et trouvez les plus longues pauses de l’année.", .spanish: "No pierdas ningún día de permiso y encuentra los descansos más largos del año.", .italian: "Non perdere giorni di ferie e trova le pause più lunghe dell’anno.", .portuguese: "Não perca nenhum dia de folga e encontre as pausas mais longas do ano.", .chineseTraditional: "不錯過任何年假，找到今年最長的假期。", .dutch: "Verlies geen vrije dag en vind de langste pauzes van dit jaar.", .swedish: "Missa ingen ledig dag och hitta årets längsta ledigheter.", .norwegian: "Ikke mist en eneste feriedag, og finn årets lengste ferier.", .danish: "Mist ikke en eneste feriedag, og find årets længste ferier.", .finnish: "Älä menetä yhtään vapaapäivää ja löydä vuoden pisimmät lomat.", .polish: "Nie trać dni urlopu i znajdź najdłuższe przerwy w tym roku.", .czech: "Nepřijdeš o žádný den volna a najdeš nejdelší volno v roce.", .greek: "Μη χάνεις καμία μέρα άδειας και βρες τα μεγαλύτερα διαλείμματα της χρονιάς.", .turkish: "İzin günlerini kaçırma, bu yılın en uzun tatillerini bul.", .russian: "Не теряйте дни отпуска и находите самые длинные перерывы года.", .indonesian: "Jangan lewatkan hari cuti dan temukan libur terpanjang tahun ini.", .thai: "ไม่พลาดวันลา และค้นหาวันหยุดยาวที่สุดของปีนี้", .vietnamese: "Không bỏ lỡ ngày phép nào và tìm kỳ nghỉ dài nhất năm nay.", .arabic: "لا تفوّت يومًا من إجازتك، واعثر على أطول عطلات هذا العام."])
        case .plus: return pick([.korean: "추천을 마음껏 넣고, 작년과 내년까지 짜 보세요.", .english: "Add every suggestion you like and plan last year and next year too.", .japanese: "おすすめを好きなだけ追加して、去年と来年の分も計画しましょう。", .chinese: "随意添加推荐，还能查看去年并规划明年。", .german: "Füge beliebig viele Vorschläge hinzu und plane auch letztes und nächstes Jahr.", .french: "Ajoutez autant de suggestions que vous voulez, pour l’an dernier et l’an prochain aussi.", .spanish: "Añade todas las sugerencias que quieras y planifica también el año pasado y el próximo.", .italian: "Aggiungi tutti i suggerimenti che vuoi e pianifica anche l’anno scorso e il prossimo.", .portuguese: "Adicione quantas sugestões quiser e planeje também o ano passado e o próximo.", .chineseTraditional: "隨意加入推薦，還能查看去年並規劃明年。", .dutch: "Voeg zoveel suggesties toe als je wilt en plan ook vorig en volgend jaar.", .swedish: "Lägg till alla förslag du vill och planera även förra och nästa år.", .norwegian: "Legg til alle forslagene du vil, og planlegg også i fjor og neste år.", .danish: "Tilføj alle de forslag, du vil, og planlæg også sidste og næste år.", .finnish: "Lisää ehdotuksia vapaasti ja suunnittele myös viime ja ensi vuosi.", .polish: "Dodawaj propozycje bez ograniczeń i planuj także zeszły i przyszły rok.", .czech: "Přidávej návrhy podle libosti a plánuj i minulý a příští rok.", .greek: "Πρόσθεσε όσες προτάσεις θέλεις και σχεδίασε και την περσινή και την επόμενη χρονιά.", .turkish: "İstediğin kadar öneri ekle, geçen ve gelecek yılı da planla.", .russian: "Добавляйте сколько угодно рекомендаций и планируйте также прошлый и следующий год.", .indonesian: "Tambahkan rekomendasi sesukamu dan rencanakan juga tahun lalu dan tahun depan.", .thai: "เพิ่มคำแนะนำได้ตามใจ และวางแผนทั้งปีที่แล้วและปีหน้า", .vietnamese: "Thêm gợi ý tùy thích và lên kế hoạch cả năm ngoái lẫn năm sau.", .arabic: "أضف كل ما يعجبك من الاقتراحات، وخطّط للعام الماضي والقادم أيضًا."])
        case .pro: return pick([.korean: "복잡한 휴가 규칙도, 가족과 함께 쉬는 날도 알아서.", .english: "Complex leave rules and days off with family, handled for you.", .japanese: "複雑な休暇ルールも、家族と休む日もおまかせ。", .chinese: "复杂的休假规则和家人共同的休息日，都交给它。", .german: "Komplexe Urlaubsregeln und freie Tage mit der Familie, automatisch geregelt.", .french: "Règles de congés complexes et jours en famille, tout est géré.", .spanish: "Reglas de permisos complejas y días libres en familia, resueltos por ti.", .italian: "Regole complesse e giorni liberi in famiglia, ci pensa l’app.", .portuguese: "Regras complexas de folga e dias livres em família, tudo resolvido.", .chineseTraditional: "複雜的休假規則和家人共同的休息日，都交給它。", .dutch: "Ingewikkelde verlofregels en vrije dagen met het gezin, geregeld voor jou.", .swedish: "Krångliga ledighetsregler och lediga dagar med familjen, ordnat åt dig.", .norwegian: "Kompliserte ferieregler og fridager med familien, ordnet for deg.", .danish: "Komplicerede ferieregler og fridage med familien, klaret for dig.", .finnish: "Monimutkaiset lomasäännöt ja perheen yhteiset vapaat hoituvat puolestasi.", .polish: "Złożone zasady urlopów i wolne dni z rodziną załatwione za Ciebie.", .czech: "Složitá pravidla volna i dny s rodinou vyřešené za tebe.", .greek: "Σύνθετοι κανόνες αδειών και ρεπό με την οικογένεια, χωρίς κόπο.", .turkish: "Karmaşık izin kuralları ve aileyle izin günleri senin için halledilir.", .russian: "Сложные правила отпусков и выходные с семьёй — всё под контролем.", .indonesian: "Aturan cuti yang rumit dan hari libur bersama keluarga, semua beres.", .thai: "กฎการลาที่ซับซ้อนและวันหยุดกับครอบครัว จัดการให้เอง", .vietnamese: "Quy tắc nghỉ phức tạp và ngày nghỉ cùng gia đình, đã có ứng dụng lo.", .arabic: "قواعد الإجازات المعقدة وأيام الراحة مع العائلة، نتكفل بها عنك."])
        }
    }

    /// 주력 트림 표시
    public static var trimPopular: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "인기"
        case .english: return "Popular"
        case .japanese: return "人気"
        case .chinese: return "最受欢迎"
        case .german: return "Beliebt"
        case .french: return "Populaire"
        case .spanish: return "Popular"
        case .italian: return "Più scelto"
        case .portuguese: return "Popular"
        case .chineseTraditional: return "最受歡迎"
        case .dutch: return "Populair"
        case .swedish: return "Populär"
        case .norwegian: return "Populær"
        case .danish: return "Populær"
        case .finnish: return "Suosituin"
        case .polish: return "Popularny"
        case .czech: return "Oblíbené"
        case .greek: return "Δημοφιλές"
        case .turkish: return "Popüler"
        case .russian: return "Популярный"
        case .indonesian: return "Populer"
        case .thai: return "ยอดนิยม"
        case .vietnamese: return "Phổ biến"
        case .arabic: return "الأكثر طلبًا"
        }
    }

    /// 아래 트림 전부 포함
    public static func trimEverythingIn(_ name: String) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(name)의 모든 기능"
        case .english: return "Everything in \(name)"
        case .japanese: return "\(name)のすべての機能"
        case .chinese: return "\(name) 的全部功能"
        case .german: return "Alles aus \(name)"
        case .french: return "Tout \(name)"
        case .spanish: return "Todo lo de \(name)"
        case .italian: return "Tutte le funzioni di \(name)"
        case .portuguese: return "Tudo do \(name)"
        case .chineseTraditional: return "\(name) 的全部功能"
        case .dutch: return "Alles van \(name)"
        case .swedish: return "Allt i \(name)"
        case .norwegian: return "Alt i \(name)"
        case .danish: return "Alt i \(name)"
        case .finnish: return "Kaikki \(name)-ominaisuudet"
        case .polish: return "Wszystko z \(name)"
        case .czech: return "Vše z \(name)"
        case .greek: return "Όλα του \(name)"
        case .turkish: return "\(name) içindeki her şey"
        case .russian: return "Всё из \(name)"
        case .indonesian: return "Semua di \(name)"
        case .thai: return "ทุกอย่างใน \(name)"
        case .vietnamese: return "Mọi tính năng của \(name)"
        case .arabic: return "كل ميزات \(name)"
        }
    }

    /// 트림 기능 — 추천 무제한 등록
    public static var featUnlimitedRecs: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "추천 휴가 무제한 등록"
        case .english: return "Add unlimited suggestions"
        case .japanese: return "おすすめを無制限に登録"
        case .chinese: return "无限添加推荐"
        case .german: return "Unbegrenzt Vorschläge übernehmen"
        case .french: return "Suggestions illimitées"
        case .spanish: return "Sugerencias ilimitadas"
        case .italian: return "Suggerimenti illimitati"
        case .portuguese: return "Sugestões ilimitadas"
        case .chineseTraditional: return "無限新增推薦"
        case .dutch: return "Onbeperkt voorstellen toevoegen"
        case .swedish: return "Obegränsat med förslag"
        case .norwegian: return "Ubegrenset med forslag"
        case .danish: return "Ubegrænset med forslag"
        case .finnish: return "Rajattomasti ehdotuksia"
        case .polish: return "Nielimitowane propozycje"
        case .czech: return "Neomezený počet návrhů"
        case .greek: return "Απεριόριστες προτάσεις"
        case .turkish: return "Sınırsız öneri ekleme"
        case .russian: return "Без ограничения рекомендаций"
        case .indonesian: return "Rekomendasi tanpa batas"
        case .thai: return "เพิ่มคำแนะนำได้ไม่จำกัด"
        case .vietnamese: return "Thêm gợi ý không giới hạn"
        case .arabic: return "إضافة عدد غير محدود من الاقتراحات"
        }
    }

    /// 트림 기능 — 지난해·다음 해 추천
    public static var featOtherYears: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "지난해·다음 해 추천"
        case .english: return "Suggestions for last and next year"
        case .japanese: return "昨年・来年のおすすめ"
        case .chinese: return "去年和明年的推荐"
        case .german: return "Vorschläge für letztes und nächstes Jahr"
        case .french: return "Suggestions pour l’an dernier et l’an prochain"
        case .spanish: return "Sugerencias del año pasado y el próximo"
        case .italian: return "Suggerimenti per l’anno scorso e il prossimo"
        case .portuguese: return "Sugestões do ano passado e do próximo"
        case .chineseTraditional: return "去年和明年的推薦"
        case .dutch: return "Voorstellen voor vorig en volgend jaar"
        case .swedish: return "Förslag för förra och nästa år"
        case .norwegian: return "Forslag for i fjor og neste år"
        case .danish: return "Forslag for sidste og næste år"
        case .finnish: return "Ehdotukset viime ja ensi vuodelle"
        case .polish: return "Propozycje na zeszły i przyszły rok"
        case .czech: return "Návrhy na loňský a příští rok"
        case .greek: return "Προτάσεις για πέρσι και του χρόνου"
        case .turkish: return "Geçen ve gelecek yıl için öneriler"
        case .russian: return "Рекомендации на прошлый и следующий год"
        case .indonesian: return "Rekomendasi untuk tahun lalu dan tahun depan"
        case .thai: return "คำแนะนำปีที่แล้วและปีหน้า"
        case .vietnamese: return "Gợi ý cho năm ngoái và năm sau"
        case .arabic: return "اقتراحات العام الماضي والقادم"
        }
    }



    /// 구매 버튼 — 무료 체험
    public static func startTrial(_ days: Int) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(days)일 무료로 시작"
        case .english: return "Start \(days)-day free trial"
        case .japanese: return "\(days)日間無料で始める"
        case .chinese: return "开始 \(days) 天免费试用"
        case .german: return "\(days) Tage gratis testen"
        case .french: return "Essai gratuit de \(days) jours"
        case .spanish: return "Prueba gratis \(days) días"
        case .italian: return "Prova gratis per \(days) giorni"
        case .portuguese: return "Testar grátis por \(days) dias"
        case .chineseTraditional: return "開始 \(days) 天免費試用"
        case .dutch: return "\(days) \(oneOther(days, "dag", "dagen")) gratis proberen"
        case .swedish: return "Prova gratis i \(days) \(oneOther(days, "dag", "dagar"))"
        case .norwegian: return "Prøv gratis i \(days) dager"
        case .danish: return "Prøv gratis i \(days) \(oneOther(days, "dag", "dage"))"
        case .finnish: return "Kokeile \(days) päivää maksutta"
        case .polish: return "Wypróbuj za darmo przez \(days) dni"
        case .czech: return "Vyzkoušet \(days) \(csPlural(days, "den", "dny", "dní")) zdarma"
        case .greek: return "Δοκίμασε δωρεάν \(days) ημέρες"
        case .turkish: return "\(days) gün ücretsiz dene"
        case .russian: return "Попробовать \(days) \(ruPlural(days, "день", "дня", "дней")) бесплатно"
        case .indonesian: return "Coba gratis \(days) hari"
        case .thai: return "ทดลองใช้ฟรี \(days) วัน"
        case .vietnamese: return "Dùng thử miễn phí \(days) ngày"
        case .arabic: return "ابدأ تجربة مجانية لمدة \(arDays(days, true))"
        }
    }

    /// 구매 버튼
    public static func startTrim(_ name: String) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(name) 시작하기"
        case .english: return "Get \(name)"
        case .japanese: return "\(name)を始める"
        case .chinese: return "开通 \(name)"
        case .german: return "\(name) holen"
        case .french: return "Passer à \(name)"
        case .spanish: return "Empezar con \(name)"
        case .italian: return "Passa a \(name)"
        case .portuguese: return "Obter \(name)"
        case .chineseTraditional: return "開通 \(name)"
        case .dutch: return "\(name) nemen"
        case .swedish: return "Skaffa \(name)"
        case .norwegian: return "Start \(name)"
        case .danish: return "Start \(name)"
        case .finnish: return "Hanki \(name)"
        case .polish: return "Wybierz \(name)"
        case .czech: return "Pořídit \(name)"
        case .greek: return "Απόκτησε το \(name)"
        case .turkish: return "\(name) planına geç"
        case .russian: return "Подключить \(name)"
        case .indonesian: return "Mulai \(name)"
        case .thai: return "เริ่มใช้ \(name)"
        case .vietnamese: return "Nâng cấp \(name)"
        case .arabic: return "ابدأ مع \(name)"
        }
    }


    /// 이미 쓰고 있는 트림 이하
    public static var trimIncluded: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "지금 쓰는 요금제에 들어 있어요"
        case .english: return "Included in your plan"
        case .japanese: return "ご利用中のプランに含まれています"
        case .chinese: return "已包含在你的方案中"
        case .german: return "In deinem Abo enthalten"
        case .french: return "Inclus dans votre formule"
        case .spanish: return "Incluido en tu plan"
        case .italian: return "Incluso nel tuo piano"
        case .portuguese: return "Incluído no seu plano"
        case .chineseTraditional: return "已包含在你的方案中"
        case .dutch: return "Zit in je abonnement"
        case .swedish: return "Ingår i din plan"
        case .norwegian: return "Inkludert i planen din"
        case .danish: return "Inkluderet i dit abonnement"
        case .finnish: return "Sisältyy tilaukseesi"
        case .polish: return "W Twoim planie"
        case .czech: return "Součást tvého plánu"
        case .greek: return "Περιλαμβάνεται στο πρόγραμμά σου"
        case .turkish: return "Planına dahil"
        case .russian: return "Входит в ваш план"
        case .indonesian: return "Sudah termasuk paketmu"
        case .thai: return "รวมอยู่ในแผนของคุณแล้ว"
        case .vietnamese: return "Đã có trong gói của bạn"
        case .arabic: return "ضمن باقتك الحالية"
        }
    }

}

// MARK: - 함께 쉬기 (프로)

extension Strings {
    /// 함께 쉬기 이름
    public static var togetherTitle: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "함께 쉬기"
        case .english: return "Time Off Together"
        case .japanese: return "みんなで休む"
        case .chinese: return "一起休假"
        case .german: return "Gemeinsam frei"
        case .french: return "Congés ensemble"
        case .spanish: return "Descansar juntos"
        case .italian: return "Riposare insieme"
        case .portuguese: return "Folgas em família"
        case .chineseTraditional: return "一起休假"
        case .dutch: return "Samen vrij"
        case .swedish: return "Ledigt tillsammans"
        case .norwegian: return "Fri sammen"
        case .danish: return "Fri sammen"
        case .finnish: return "Yhteiset vapaat"
        case .polish: return "Wolne razem"
        case .czech: return "Volno spolu"
        case .greek: return "Άδεια μαζί"
        case .turkish: return "Birlikte izin"
        case .russian: return "Отдыхаем вместе"
        case .indonesian: return "Libur bersama"
        case .thai: return "หยุดพร้อมกัน"
        case .vietnamese: return "Cùng nghỉ"
        case .arabic: return "إجازة معًا"
        }
    }

    /// 가족 탭 입구 설명
    public static var togetherSubtitle: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "가족 모두 쉬는 날과 한 사람만 연차 내면 되는 날"
        case .english: return "Days everyone's off, and days only one person needs leave"
        case .japanese: return "家族みんなが休める日と、1人が有給を取ればそろう日"
        case .chinese: return "全家都休息的日子，以及只需一人请假就能一起休的日子"
        case .german: return "Tage, an denen alle frei haben – oder nur einer Urlaub braucht"
        case .french: return "Les jours où tout le monde est libre, ou à un congé près"
        case .spanish: return "Días libres para todos, o con que solo uno pida el día"
        case .italian: return "Giorni liberi per tutti, o a un solo giorno di ferie"
        case .portuguese: return "Dias em que todos folgam e dias em que só falta uma pessoa tirar férias"
        case .chineseTraditional: return "全家都放假的日子，以及只需一人請假就能一起休的日子"
        case .dutch: return "Dagen dat iedereen vrij is, of dat maar één iemand verlof hoeft te nemen"
        case .swedish: return "Dagar då alla är lediga, eller bara en behöver ta ledigt"
        case .norwegian: return "Dager alle har fri, eller bare én må ta fri"
        case .danish: return "Dage hvor alle har fri, eller kun én skal tage fri"
        case .finnish: return "Päivät, jolloin kaikki ovat vapaalla – tai vain yhden tarvitsee pitää lomaa"
        case .polish: return "Dni, gdy wszyscy mają wolne lub wystarczy urlop jednej osoby"
        case .czech: return "Dny, kdy mají volno všichni nebo kdy stačí, aby si dovolenou vzal jeden"
        case .greek: return "Μέρες που όλοι είναι ελεύθεροι, ή αρκεί άδεια ενός"
        case .turkish: return "Herkesin izinli olduğu ya da tek kişinin izin alması yeten günler"
        case .russian: return "Дни, когда отдыхают все или когда отпуск нужен только одному"
        case .indonesian: return "Hari semua libur, atau cukup satu orang ambil cuti"
        case .thai: return "วันที่ทุกคนหยุด หรือมีคนลาแค่คนเดียวก็หยุดพร้อมกัน"
        case .vietnamese: return "Ngày cả nhà đều nghỉ, hoặc chỉ một người cần xin phép"
        case .arabic: return "أيام يرتاح فيها الجميع، وأيام تكفيها إجازة شخص واحد"
        }
    }

    /// 잠겼을 때
    public static var togetherLocked: String {
        pick([.korean: "프로에서 쓸 수 있어요", .english: "Available with Pro", .japanese: "プロで使えます", .chinese: "Pro 可用", .german: "Mit Pro verfügbar", .french: "Disponible avec Pro", .spanish: "Disponible con Pro", .italian: "Disponibile con Pro", .portuguese: "Disponível no Pro", .chineseTraditional: "Pro 可用", .dutch: "Beschikbaar met Pro", .swedish: "Ingår i Pro", .norwegian: "Tilgjengelig med Pro", .danish: "Tilgængelig med Pro", .finnish: "Kuuluu Pro-versioon", .polish: "Dostępne w Pro", .czech: "K dispozici v Pro", .greek: "Διαθέσιμο με Pro", .turkish: "Pro ile kullanılabilir", .russian: "Доступно в Pro", .indonesian: "Tersedia di Pro", .thai: "ใช้ได้กับ Pro", .vietnamese: "Có trong gói Pro", .arabic: "متاح مع برو"])
    }

    /// 나
    public static var togetherMe: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "나"
        case .english: return "Me"
        case .japanese: return "自分"
        case .chinese: return "我"
        case .german: return "Ich"
        case .french: return "Moi"
        case .spanish: return "Yo"
        case .italian: return "Io"
        case .portuguese: return "Eu"
        case .chineseTraditional: return "我"
        case .dutch: return "Ik"
        case .swedish: return "Jag"
        case .norwegian: return "Meg"
        case .danish: return "Mig"
        case .finnish: return "Minä"
        case .polish: return "Ja"
        case .czech: return "Já"
        case .greek: return "Εγώ"
        case .turkish: return "Ben"
        case .russian: return "Я"
        case .indonesian: return "Saya"
        case .thai: return "ฉัน"
        case .vietnamese: return "Tôi"
        case .arabic: return "أنا"
        }
    }

    /// 섹션 — 다 같이 쉬는 날
    public static var togetherAllOffSection: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "다 같이 쉬는 날"
        case .english: return "Everyone's off"
        case .japanese: return "みんな休みの日"
        case .chinese: return "全家都休息"
        case .german: return "Alle haben frei"
        case .french: return "Tout le monde est libre"
        case .spanish: return "Todos libres"
        case .italian: return "Tutti liberi"
        case .portuguese: return "Todos de folga"
        case .chineseTraditional: return "全家都放假"
        case .dutch: return "Iedereen vrij"
        case .swedish: return "Alla lediga"
        case .norwegian: return "Alle har fri"
        case .danish: return "Alle har fri"
        case .finnish: return "Kaikki vapaalla"
        case .polish: return "Wszyscy mają wolne"
        case .czech: return "Všichni mají volno"
        case .greek: return "Όλοι ελεύθεροι"
        case .turkish: return "Herkes izinli"
        case .russian: return "Все отдыхают"
        case .indonesian: return "Semua libur"
        case .thai: return "ทุกคนหยุด"
        case .vietnamese: return "Cả nhà cùng nghỉ"
        case .arabic: return "الجميع في إجازة"
        }
    }

    /// 섹션 — 한 사람만 연차
    public static var togetherOneLeaveSection: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "한 사람만 연차 내면 다 같이 쉬어요"
        case .english: return "Only one person needs to take leave"
        case .japanese: return "1人が有給を取ればみんな休める"
        case .chinese: return "只需一人请假就能一起休"
        case .german: return "Nur einer braucht Urlaub"
        case .french: return "Un seul congé à poser"
        case .spanish: return "Solo uno pide el día"
        case .italian: return "Basta che uno solo prenda ferie"
        case .portuguese: return "Basta uma pessoa tirar férias para todos folgarem"
        case .chineseTraditional: return "只需一人請假就能一起休"
        case .dutch: return "Eén iemand neemt vrij"
        case .swedish: return "En behöver ta ledigt"
        case .norwegian: return "Én må ta fri"
        case .danish: return "Én skal tage fri"
        case .finnish: return "Yksi pitää lomaa"
        case .polish: return "Wystarczy urlop jednej osoby"
        case .czech: return "Stačí dovolená jednoho"
        case .greek: return "Αρκεί άδεια ενός"
        case .turkish: return "Tek kişi izin alsın yeter"
        case .russian: return "Отпуск нужен только одному"
        case .indonesian: return "Cukup satu yang cuti"
        case .thai: return "ลาแค่คนเดียวก็หยุดพร้อมกัน"
        case .vietnamese: return "Chỉ một người xin nghỉ"
        case .arabic: return "إجازة شخص واحد تكفي ليرتاح الجميع"
        }
    }

    /// 모두 쉰다
    public static var togetherEveryoneOff: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "모두 쉬어요"
        case .english: return "Everyone's off"
        case .japanese: return "みんな休み"
        case .chinese: return "全家都休息"
        case .german: return "Alle haben frei"
        case .french: return "Tout le monde est libre"
        case .spanish: return "Todos libres"
        case .italian: return "Tutti liberi"
        case .portuguese: return "Todos de folga"
        case .chineseTraditional: return "全家都放假"
        case .dutch: return "Iedereen vrij"
        case .swedish: return "Alla är lediga"
        case .norwegian: return "Alle har fri"
        case .danish: return "Alle har fri"
        case .finnish: return "Kaikki vapaalla"
        case .polish: return "Wszyscy mają wolne"
        case .czech: return "Všichni mají volno"
        case .greek: return "Όλοι ελεύθεροι"
        case .turkish: return "Herkes izinli"
        case .russian: return "Все отдыхают"
        case .indonesian: return "Semua libur"
        case .thai: return "ทุกคนหยุด"
        case .vietnamese: return "Cả nhà đều nghỉ"
        case .arabic: return "الجميع في إجازة"
        }
    }

    /// 찾은 게 없음
    public static var togetherNothingFound: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "앞으로 1년 안에는 없어요"
        case .english: return "None in the next 12 months"
        case .japanese: return "今後1年はありません"
        case .chinese: return "未来一年内没有"
        case .german: return "Keine in den nächsten 12 Monaten"
        case .french: return "Aucun dans les 12 prochains mois"
        case .spanish: return "Ninguno en los próximos 12 meses"
        case .italian: return "Nessuno nei prossimi 12 mesi"
        case .portuguese: return "Nenhum nos próximos 12 meses"
        case .chineseTraditional: return "未來一年內沒有"
        case .dutch: return "Geen in de komende 12 maanden"
        case .swedish: return "Inga under de kommande 12 månaderna"
        case .norwegian: return "Ingen de neste 12 månedene"
        case .danish: return "Ingen de næste 12 måneder"
        case .finnish: return "Ei yhtään seuraavan 12 kuukauden aikana"
        case .polish: return "Brak w ciągu najbliższych 12 miesięcy"
        case .czech: return "V příštích 12 měsících nic"
        case .greek: return "Κανένα τους επόμενους 12 μήνες"
        case .turkish: return "Önümüzdeki 12 ayda yok"
        case .russian: return "В ближайшие 12 месяцев нет"
        case .indonesian: return "Tidak ada dalam 12 bulan ke depan"
        case .thai: return "ไม่มีใน 12 เดือนข้างหน้า"
        case .vietnamese: return "Không có trong 12 tháng tới"
        case .arabic: return "لا يوجد خلال الاثني عشر شهرًا القادمة"
        }
    }

    /// 연속 일수
    public static func togetherDaysInRow(_ n: Int) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(n)일"
        case .english: return "\(n) \(oneOther(n, "day", "days"))"
        case .japanese: return "\(n)日間"
        case .chinese: return "\(n) 天"
        case .german: return "\(n) \(oneOther(n, "Tag", "Tage"))"
        case .french: return "\(n) \(oneOther(n, "jour", "jours"))"
        case .spanish: return "\(n) \(oneOther(n, "día", "días"))"
        case .italian: return "\(n) \(oneOther(n, "giorno", "giorni"))"
        case .portuguese: return "\(n) dias"
        case .chineseTraditional: return "\(n) 天"
        case .dutch: return "\(n) \(oneOther(n, "dag", "dagen"))"
        case .swedish: return "\(n) \(oneOther(n, "dag", "dagar"))"
        case .norwegian: return "\(n) dager"
        case .danish: return "\(n) \(oneOther(n, "dag", "dage"))"
        case .finnish: return "\(n) pv"
        case .polish: return "\(n) \(plPlural(n, "dzień", "dni", "dni"))"
        case .czech: return "\(n) \(csPlural(n, "den", "dny", "dní"))"
        case .greek: return "\(n) ημέρες"
        case .turkish: return "\(n) gün"
        case .russian: return "\(n) дн."
        case .indonesian: return "\(n) hari"
        case .thai: return "\(n) วัน"
        case .vietnamese: return "\(n) ngày"
        case .arabic: return arDays(n)
        }
    }

    /// 한 사람만 연차 — 설명
    public static func togetherLeaveNeeded(_ name: String, _ leave: Int, _ days: Int) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(name) 연차 \(leave)일이면 다 같이 \(days)일"
        case .english: return "\(name)'s leave: \(leave) → \(days) \(oneOther(days, "day", "days")) off together"
        case .japanese: return "\(name)が有給を\(leave)日取れば、みんなで\(days)日休み"
        case .chinese: return "\(name) 请假 \(leave) 天，全家一起休 \(days) 天"
        case .german: return "\(name): \(leave) \(oneOther(leave, "Urlaubstag", "Urlaubstage")) → \(days) \(oneOther(days, "Tag", "Tage")) gemeinsam"
        case .french: return "\(name) : \(leave) j de congé → \(days) jours ensemble"
        case .spanish: return "\(name): \(leave) \(oneOther(leave, "día", "días")) de vacaciones → \(days) \(oneOther(days, "día", "días")) juntos"
        case .italian: return "\(name): \(leave) g di ferie → \(days) giorni insieme"
        case .portuguese: return "\(name): \(leave) \(oneOther(leave, "dia", "dias")) de férias → \(days) dias juntos"
        case .chineseTraditional: return "\(name) 請假 \(leave) 天，全家一起休 \(days) 天"
        case .dutch: return "\(name): \(leave) \(oneOther(leave, "verlofdag", "verlofdagen")) → \(days) \(oneOther(days, "dag", "dagen")) samen vrij"
        case .swedish: return "\(name): \(leave) \(oneOther(leave, "semesterdag", "semesterdagar")) → \(days) dagar tillsammans"
        case .norwegian: return "\(name): \(leave) \(oneOther(leave, "feriedag", "feriedager")) → \(days) dager fri sammen"
        case .danish: return "\(name), feriedage: \(leave) → \(days) dage fri sammen"
        case .finnish: return "\(name): \(leave) lomapäivällä \(days) päivää yhdessä vapaalla"
        case .polish: return "\(name): \(leave) \(plPlural(leave, "dzień", "dni", "dni")) urlopu → \(days) \(plPlural(days, "dzień", "dni", "dni")) razem"
        case .czech: return "\(name): \(leave) \(csPlural(leave, "den", "dny", "dní")) dovolené → \(days) \(csPlural(days, "den", "dny", "dní")) spolu"
        case .greek: return "\(name): \(leave) ημ. άδεια → \(days) ημέρες μαζί"
        case .turkish: return "\(name): \(leave) gün izin → \(days) gün birlikte"
        case .russian: return "\(name): отпуск \(leave) \(ruPlural(leave, "день", "дня", "дней")) → \(days) \(ruPlural(days, "день", "дня", "дней")) вместе"
        case .indonesian: return "\(name) cuti \(leave) hari → libur bersama \(days) hari"
        case .thai: return "\(name) ลา \(leave) วัน → หยุดพร้อมกัน \(days) วัน"
        case .vietnamese: return "\(name) nghỉ \(leave) ngày → cả nhà nghỉ \(days) ngày"
        case .arabic: return "\(name): إجازة \(arDays(leave, true)) ← \(arDays(days)) معًا"
        }
    }

    /// 기념일 — 일하는 사람
    public static func togetherWorking(_ names: String) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "출근: \(names)"
        case .english: return "Working: \(names)"
        case .japanese: return "出勤: \(names)"
        case .chinese: return "上班：\(names)"
        case .german: return "Bei der Arbeit: \(names)"
        case .french: return "Au travail : \(names)"
        case .spanish: return "En el trabajo: \(names)"
        case .italian: return "Al lavoro: \(names)"
        case .portuguese: return "Trabalhando: \(names)"
        case .chineseTraditional: return "上班：\(names)"
        case .dutch: return "Werkt: \(names)"
        case .swedish: return "Jobbar: \(names)"
        case .norwegian: return "Jobber: \(names)"
        case .danish: return "Arbejder: \(names)"
        case .finnish: return "Töissä: \(names)"
        case .polish: return "W pracy: \(names)"
        case .czech: return "Pracuje: \(names)"
        case .greek: return "Εργάζεται: \(names)"
        case .turkish: return "Çalışıyor: \(names)"
        case .russian: return "На работе: \(names)"
        case .indonesian: return "Masuk kerja: \(names)"
        case .thai: return "ทำงาน: \(names)"
        case .vietnamese: return "Đi làm: \(names)"
        case .arabic: return "في العمل: \(names)"
        }
    }

    /// 기념일 — 공유한 사람
    public static func togetherSharedBy(_ name: String) -> String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "\(name)님이 공유"
        case .english: return "Shared by \(name)"
        case .japanese: return "\(name)さんが共有"
        case .chinese: return "\(name) 共享"
        case .german: return "Geteilt von \(name)"
        case .french: return "Partagé par \(name)"
        case .spanish: return "Compartido por \(name)"
        case .italian: return "Condiviso da \(name)"
        case .portuguese: return "Compartilhado por \(name)"
        case .chineseTraditional: return "\(name) 分享"
        case .dutch: return "Gedeeld door \(name)"
        case .swedish: return "Delad av \(name)"
        case .norwegian: return "Delt av \(name)"
        case .danish: return "Delt af \(name)"
        case .finnish: return "Jakanut \(name)"
        case .polish: return "Udostępnia \(name)"
        case .czech: return "Sdílí \(name)"
        case .greek: return "Κοινοποίηση από \(name)"
        case .turkish: return "\(name) paylaştı"
        case .russian: return "График: \(name)"
        case .indonesian: return "Dibagikan oleh \(name)"
        case .thai: return "\(name) แชร์"
        case .vietnamese: return "\(name) đã chia sẻ"
        case .arabic: return "شاركها \(name)"
        }
    }

    /// 계산 기준
    public static var togetherFooter: String {
        switch LanguageManager.shared.currentLanguage {
        case .korean: return "주말, 각자 나라의 공휴일, 공유한 휴가로 계산해요. 반차는 쉬는 날로 치지 않아요. 가족이 일정 공유를 켜야 보여요."
        case .english: return "Based on weekends, each person's public holidays and shared leave. Half days don't count as days off. Family members need to share their schedule."
        case .japanese: return "週末、それぞれの国の祝日、共有された休みで計算します。半休は休みに数えません。家族が予定を共有すると表示されます。"
        case .chinese: return "根据周末、各自国家的节假日和共享的休假计算。半天假不算休息日。家人需要开启日程共享。"
        case .german: return "Berechnet aus Wochenenden, den Feiertagen des jeweiligen Landes und geteiltem Urlaub. Halbe Tage zählen nicht als frei. Familienmitglieder müssen ihren Plan teilen."
        case .french: return "Calculé d’après les week-ends, les jours fériés de chacun et les congés partagés. Les demi-journées ne comptent pas. Chacun doit partager son planning."
        case .spanish: return "Se calcula con fines de semana, festivos de cada país y vacaciones compartidas. Los medios días no cuentan. Cada familiar debe compartir su agenda."
        case .italian: return "Calcolato su weekend, festività di ciascun paese e ferie condivise. Le mezze giornate non contano. Ogni familiare deve condividere la propria agenda."
        case .portuguese: return "Calculado pelos fins de semana, feriados de cada país e folgas compartilhadas. Meio período não conta. Cada familiar precisa compartilhar a agenda."
        case .chineseTraditional: return "根據週末、各自國家的國定假日和共享的休假計算。半天假不算休息日。家人需要開啟行程共享。"
        case .dutch: return "Op basis van weekenden, feestdagen per land en gedeeld verlof. Halve dagen tellen niet als vrij. Gezinsleden moeten hun planning delen."
        case .swedish: return "Beräknas utifrån helger, helgdagarna i vars och ens land och delad ledighet. Halvdagar räknas inte som lediga. Familjen behöver dela sitt schema."
        case .norwegian: return "Beregnet ut fra helger, helligdagene i landet til hver enkelt og delt ferie. Halve dager regnes ikke som fri. Familien må dele planen sin."
        case .danish: return "Beregnet ud fra weekender, helligdage i hver persons land og delt ferie. Halve dage tæller ikke som fri. Familien skal dele deres plan."
        case .finnish: return "Lasketaan viikonloppujen, kunkin maan pyhäpäivien ja jaettujen lomien mukaan. Puolikkaat päivät eivät ole vapaita. Perheenjäsenten pitää jakaa aikataulunsa."
        case .polish: return "Liczone z weekendów, świąt w kraju każdej osoby i udostępnionych urlopów. Pół dnia nie liczy się jako wolne. Członkowie rodziny muszą udostępnić plan."
        case .czech: return "Počítá se z víkendů, svátků v zemi každého z vás a sdíleného volna. Půlden se nepočítá jako volno. Rodina musí sdílet svůj plán."
        case .greek: return "Υπολογίζεται από Σαββατοκύριακα, αργίες κάθε χώρας και κοινές άδειες. Οι μισές μέρες δεν μετρούν. Η οικογένεια πρέπει να μοιράζεται το πρόγραμμα."
        case .turkish: return "Hafta sonları, herkesin ülkesindeki resmî tatiller ve paylaşılan izinlerle hesaplanır. Yarım günler tatil günü sayılmaz. Ailenin programını paylaşması gerekir."
        case .russian: return "Учитываются выходные, праздники страны каждого и отпуска из общих графиков. Полдня не считаются выходным. Члены семьи должны открыть доступ к своему графику."
        case .indonesian: return "Dihitung dari akhir pekan, hari libur negara masing-masing, dan cuti yang dibagikan. Setengah hari tidak dihitung libur. Anggota keluarga perlu membagikan jadwal."
        case .thai: return "คำนวณจากวันหยุดสุดสัปดาห์ วันหยุดนักขัตฤกษ์ของแต่ละประเทศ และวันลาที่แชร์ ลาครึ่งวันไม่นับเป็นวันหยุด สมาชิกครอบครัวต้องแชร์ตารางก่อน"
        case .vietnamese: return "Tính theo cuối tuần, ngày lễ của từng nước và ngày nghỉ được chia sẻ. Nghỉ nửa ngày không tính. Người nhà cần chia sẻ lịch."
        case .arabic: return "الحساب مبني على عطلة نهاية الأسبوع والعطل الرسمية في بلد كل فرد والإجازات المشارَكة. نصف اليوم لا يُحسب يوم راحة. يجب أن يفعّل أفراد العائلة مشاركة جدولهم."
        }
    }

}

// MARK: - 무료 한도 미리 알림 · 응원(팁) · 선물

extension Strings {
    /// 추천 목록 위 — 무료로 넣을 수 있는 칸이 거의 끝났다(`RecommendationGate`). `n` 은 지금 남은 무료 칸 수.
    public static func freeRecommendationNotice(remaining n: Int) -> String {
        pick([.korean: "무료로 넣을 수 있는 추천이 \(n)개 남았어요", .english: "Free suggestions left to add: \(n)", .japanese: "無料で追加できるおすすめは残り\(n)件です", .chinese: "还可免费添加的推荐：\(n)", .german: "Noch kostenlos hinzufügbare Vorschläge: \(n)", .french: "Suggestions gratuites restantes : \(n)", .spanish: "Sugerencias gratis restantes: \(n)", .italian: "Suggerimenti gratuiti rimasti: \(n)", .portuguese: "Sugestões grátis restantes: \(n)", .chineseTraditional: "還可免費加入的推薦：\(n)", .dutch: "Gratis suggesties over: \(n)", .swedish: "Gratisförslag kvar: \(n)", .norwegian: "Gratis forslag igjen: \(n)", .danish: "Gratis forslag tilbage: \(n)", .finnish: "Ilmaisia ehdotuksia jäljellä: \(n)", .polish: "Pozostałe darmowe propozycje: \(n)", .czech: "Zbývající návrhy zdarma: \(n)", .greek: "Δωρεάν προτάσεις που απομένουν: \(n)", .turkish: "Kalan ücretsiz öneri: \(n)", .russian: "Осталось бесплатных рекомендаций: \(n)", .indonesian: "Sisa rekomendasi gratis: \(n)", .thai: "คำแนะนำฟรีที่เหลือ: \(n)", .vietnamese: "Gợi ý miễn phí còn lại: \(n)", .arabic: "الاقتراحات المجانية المتبقية للإضافة: \(n)"])
    }

    /// 팁 부탁 카드의 숫자 한 줄 — 올해 추천으로 세운 휴가 계획 수(`ProBenefits.recommendedPlanCount`)
    public static func tipAskPlans(_ n: Int) -> String {
        pick([.korean: "올해 Goldweek 추천으로 휴가 계획을 \(n)개 세웠어요", .english: "You’ve planned \(n) \(oneOther(n, "break", "breaks")) with Goldweek’s recommendations this year", .japanese: "今年はGoldweekのおすすめで休みを\(n)回計画しました", .chinese: "今年你已用 Goldweek 的推荐规划了 \(n) 次休假", .german: "Du hast dieses Jahr \(n) \(oneOther(n, "Auszeit", "Auszeiten")) mit Goldweek-Empfehlungen geplant", .french: "Cette année, vous avez planifié \(n) congés grâce aux suggestions de Goldweek", .spanish: "Este año has planificado \(n) descansos con las recomendaciones de Goldweek", .italian: "Quest’anno hai pianificato \(n) pause con i suggerimenti di Goldweek", .portuguese: "Este ano você planejou \(n) folgas com as sugestões do Goldweek", .chineseTraditional: "今年你已用 Goldweek 的推薦規劃了 \(n) 次休假", .dutch: "Je hebt dit jaar \(n) keer vrij gepland met aanbevelingen van Goldweek", .swedish: "Du har planerat \(n) \(oneOther(n, "ledighet", "ledigheter")) med Goldweeks förslag i år", .norwegian: "Du har planlagt fri \(n) ganger med Goldweeks anbefalinger i år", .danish: "Du har planlagt fri \(n) \(oneOther(n, "gang", "gange")) med Goldweeks anbefalinger i år", .finnish: "Olet suunnitellut tänä vuonna \(n) \(oneOther(n, "loman", "lomaa")) Goldweekin ehdotuksilla", .polish: "Urlopy zaplanowane w tym roku z propozycji Goldweek: \(n)", .czech: "Volna naplánovaná letos podle doporučení Goldweeku: \(n)", .greek: "Άδειες που οργάνωσες φέτος με τις προτάσεις του Goldweek: \(n)", .turkish: "Bu yıl Goldweek önerileriyle \(n) izin planladın", .russian: "Отпусков по рекомендациям Goldweek в этом году: \(n)", .indonesian: "Tahun ini kamu sudah merencanakan \(n) cuti dari rekomendasi Goldweek", .thai: "ปีนี้คุณวางแผนวันหยุดจากคำแนะนำของ Goldweek ไปแล้ว \(n) ครั้ง", .vietnamese: "Năm nay bạn đã lên kế hoạch cho \(n) kỳ nghỉ nhờ gợi ý của Goldweek", .arabic: "خططت هذا العام لـ \(n) من إجازاتك باقتراحات Goldweek"])
    }

    /// 팁 부탁 카드의 숫자 한 줄 — 지금까지 적어 둔 휴가 기록 수
    public static func tipAskLeaves(_ n: Int) -> String {
        pick([.korean: "Goldweek로 휴가를 \(n)번 챙겼어요", .english: "You’ve tracked \(n) time-off \(oneOther(n, "entry", "entries")) in Goldweek", .japanese: "Goldweekで休みを\(n)件記録しました", .chinese: "你已在 Goldweek 记录了 \(n) 次休假", .german: "Du hast \(n) \(oneOther(n, "Urlaub", "Urlaube")) in Goldweek festgehalten", .french: "Vous avez noté \(n) congés dans Goldweek", .spanish: "Has registrado vacaciones \(n) \(oneOther(n, "vez", "veces")) en Goldweek", .italian: "Hai registrato \(n) periodi di ferie in Goldweek", .portuguese: "Você já registrou \(n) folgas no Goldweek", .chineseTraditional: "你已在 Goldweek 記錄了 \(n) 次休假", .dutch: "Je hebt \(n) keer verlof bijgehouden in Goldweek", .swedish: "Du har fört in \(n) \(oneOther(n, "ledighet", "ledigheter")) i Goldweek", .norwegian: "Du har registrert fri \(n) ganger i Goldweek", .danish: "Du har registreret fri \(n) \(oneOther(n, "gang", "gange")) i Goldweek", .finnish: "Olet kirjannut Goldweekiin \(n) \(oneOther(n, "loman", "lomaa"))", .polish: "Urlopy zapisane w Goldweek: \(n)", .czech: "Volna zapsaná v Goldweeku: \(n)", .greek: "Άδειες που κατέγραψες στο Goldweek: \(n)", .turkish: "Goldweek’e \(n) izin kaydettin", .russian: "Отпусков записано в Goldweek: \(n)", .indonesian: "Kamu sudah mencatat \(n) cuti di Goldweek", .thai: "คุณบันทึกวันลาใน Goldweek ไปแล้ว \(n) ครั้ง", .vietnamese: "Bạn đã ghi \(n) lần nghỉ phép trong Goldweek", .arabic: "نظّمت إجازاتك مع Goldweek \(arCount(n, "مرة واحدة", "مرتين", "مرات", "مرة", "مرة"))"])
    }

    /// 설정 — 선물 · 응원 섹션 머리
    // MARK: - 페이월 그림 장의 한 줄 설명 (PaywallShowcaseArt)

    public static var showcasePlannerDesc: String {
        pick([.korean: "남은 연차를 공휴일 사이에 놓아 가장 긴 연휴를 찾아요", .english: "Places your remaining leave around holidays for the longest breaks", .japanese: "残りの有給を祝日の間に置いて、いちばん長い連休を見つけます", .chinese: "把剩余年假安排在节假日之间，找出最长的假期", .german: "Verteilt deinen Resturlaub um Feiertage für die längsten Auszeiten", .french: "Place vos congés restants autour des jours fériés pour les plus longues pauses", .spanish: "Coloca tus días libres junto a los festivos para los descansos más largos", .italian: "Colloca le ferie rimaste tra le festività per le pause più lunghe", .portuguese: "Encaixa suas férias restantes entre os feriados para criar os feriadões mais longos", .chineseTraditional: "把剩餘特休排在假日之間，找出最長的連假", .dutch: "Plant je resterende verlof rond feestdagen voor de langste vrije periodes", .swedish: "Lägger din återstående semester kring helgdagar för de längsta ledigheterna", .norwegian: "Legger resten av ferien rundt helligdager for de lengste friperiodene", .danish: "Lægger din resterende ferie omkring helligdage, så du får de længste friperioder", .finnish: "Sijoittaa jäljellä olevat lomapäivät pyhien ympärille pisimpiin vapaisiin", .polish: "Układa pozostały urlop wokół świąt, by wyszły najdłuższe przerwy", .czech: "Rozloží zbývající dovolenou kolem svátků pro nejdelší volno", .greek: "Τοποθετεί την άδεια που απομένει γύρω από αργίες για τα μεγαλύτερα διαλείμματα", .turkish: "Kalan izinlerini tatillerin arasına yerleştirip en uzun tatili bulur", .russian: "Расставляет оставшийся отпуск вокруг праздников, чтобы отдыхать дольше", .indonesian: "Menaruh sisa cuti di sekitar hari libur untuk libur terpanjang", .thai: "จัดวันลาที่เหลือรอบวันหยุด ให้ได้วันหยุดยาวที่สุด", .vietnamese: "Xếp ngày phép còn lại quanh ngày lễ để có kỳ nghỉ dài nhất", .arabic: "يوزّع رصيدك المتبقي حول العطل الرسمية ليمنحك أطول عطلة"])
    }

    public static var showcaseRecsDesc: String {
        pick([.korean: "마음에 드는 추천 연휴를 몇 개든 일정에 넣어요", .english: "Add as many suggested breaks to your plan as you like", .japanese: "気に入ったおすすめ連休をいくつでも予定に入れられます", .chinese: "喜欢的推荐假期想加几个就加几个", .german: "Übernimm so viele vorgeschlagene Auszeiten, wie du willst", .french: "Ajoutez autant de pauses suggérées que vous voulez", .spanish: "Añade todos los descansos sugeridos que quieras", .italian: "Aggiungi tutte le pause suggerite che vuoi", .portuguese: "Adicione quantos feriadões sugeridos quiser", .chineseTraditional: "喜歡的推薦連假想加幾個就加幾個", .dutch: "Zet zoveel voorgestelde vrije periodes in je planning als je wilt", .swedish: "Lägg till så många föreslagna ledigheter du vill", .norwegian: "Legg til så mange foreslåtte friperioder du vil", .danish: "Tilføj så mange foreslåede fridage, du vil", .finnish: "Lisää ehdotettuja vapaita suunnitelmaan niin monta kuin haluat", .polish: "Dodawaj do planu dowolnie wiele proponowanych przerw", .czech: "Přidej do plánu tolik navržených volen, kolik chceš", .greek: "Πρόσθεσε όσα προτεινόμενα διαλείμματα θέλεις", .turkish: "Önerilen tatillerden istediğin kadarını plana ekle", .russian: "Добавляйте в план сколько угодно предложенных выходных", .indonesian: "Tambahkan rekomendasi libur sebanyak yang kamu mau", .thai: "เพิ่มวันหยุดที่แนะนำลงแผนได้ไม่จำกัด", .vietnamese: "Thêm bao nhiêu kỳ nghỉ gợi ý vào kế hoạch cũng được", .arabic: "أضف إلى خطتك كل ما يعجبك من العطل المقترحة"])
    }

    public static var showcaseYearsDesc: String {
        pick([.korean: "지난해와 내년 연휴도 미리 보고 계획해요", .english: "See last year and next year too, and plan ahead", .japanese: "昨年と来年の連休も見て、先まで計画できます", .chinese: "也能查看去年和明年的假期，提前规划", .german: "Sieh auch das letzte und nächste Jahr und plane voraus", .french: "Voyez aussi l'année passée et la suivante pour anticiper", .spanish: "Mira también el año pasado y el próximo y planifica con tiempo", .italian: "Guarda anche l'anno scorso e il prossimo e pianifica in anticipo", .portuguese: "Veja também o ano passado e o próximo e planeje antes", .chineseTraditional: "也能查看去年和明年的連假，提前規劃", .dutch: "Bekijk ook vorig en volgend jaar en plan vooruit", .swedish: "Se även förra och nästa år och planera i förväg", .norwegian: "Se også fjoråret og neste år, og planlegg i forkant", .danish: "Se også sidste og næste år, og planlæg i god tid", .finnish: "Näe myös viime ja ensi vuosi ja suunnittele etukäteen", .polish: "Zobacz też zeszły i przyszły rok i planuj z wyprzedzeniem", .czech: "Podívej se i na loňský a příští rok a plánuj dopředu", .greek: "Δες και την περσινή και την επόμενη χρονιά και σχεδίασε νωρίς", .turkish: "Geçen ve gelecek yılı da gör, önceden planla", .russian: "Смотрите прошлый и следующий год и планируйте заранее", .indonesian: "Lihat juga tahun lalu dan tahun depan, rencanakan lebih awal", .thai: "ดูปีที่แล้วและปีหน้าด้วย วางแผนล่วงหน้าได้", .vietnamese: "Xem cả năm trước và năm sau để lên kế hoạch sớm", .arabic: "اطّلع على عطل العام الماضي والقادم وخطّط مبكرًا"])
    }

    public static var showcaseCalendarDesc: String {
        pick([.korean: "휴가가 아이폰 캘린더에 저절로 들어가요", .english: "Your time off shows up in your iPhone calendar automatically", .japanese: "休暇がiPhoneのカレンダーに自動で入ります", .chinese: "假期会自动出现在 iPhone 日历里", .german: "Deine freien Tage landen automatisch in deinem iPhone-Kalender", .french: "Vos congés apparaissent tout seuls dans le calendrier de l'iPhone", .spanish: "Tus días libres aparecen solos en el calendario del iPhone", .italian: "Le tue ferie compaiono da sole nel calendario dell'iPhone", .portuguese: "Suas folgas aparecem sozinhas no calendário do iPhone", .chineseTraditional: "休假會自動出現在 iPhone 行事曆裡", .dutch: "Je vrije dagen verschijnen vanzelf in je iPhone-agenda", .swedish: "Din ledighet hamnar automatiskt i iPhones kalender", .norwegian: "Fridagene dine havner automatisk i iPhone-kalenderen", .danish: "Dine fridage kommer automatisk i iPhone-kalenderen", .finnish: "Vapaasi näkyvät iPhonen kalenterissa automaattisesti", .polish: "Urlop sam trafia do kalendarza w iPhonie", .czech: "Volno se samo objeví v kalendáři iPhonu", .greek: "Οι άδειές σου μπαίνουν αυτόματα στο ημερολόγιο του iPhone", .turkish: "İzinlerin iPhone takvimine kendiliğinden eklenir", .russian: "Отпуск сам появляется в календаре iPhone", .indonesian: "Cutimu otomatis muncul di kalender iPhone", .thai: "วันลาจะขึ้นในปฏิทิน iPhone ให้เอง", .vietnamese: "Ngày nghỉ tự hiện trong lịch iPhone", .arabic: "إجازاتك تظهر في تقويم الآيفون تلقائيًا"])
    }

    public static var showcaseBonusDesc: String {
        pick([.korean: "대체휴무·포상휴가도 남은 날과 만료일까지 챙겨요", .english: "Track comp days and reward leave, with days left and expiry dates", .japanese: "代休や報奨休暇も、残り日数と期限まで管理します", .chinese: "补休和奖励假也能管理剩余天数和到期日", .german: "Behalte Freizeitausgleich und Prämienurlaub samt Resttagen und Ablauf im Blick", .french: "Suivez récupérations et congés offerts, jours restants et échéances compris", .spanish: "Controla días compensatorios y de premio, con días restantes y caducidad", .italian: "Tieni traccia di riposi compensativi e permessi premio, con giorni rimasti e scadenze", .portuguese: "Acompanhe folgas compensatórias e prêmios, com dias restantes e validade", .chineseTraditional: "補休和獎勵假也能管理剩餘天數和到期日", .dutch: "Houd ook compensatie- en beloningsverlof bij, met resterende dagen en vervaldatum", .swedish: "Håll koll på kompledighet och extra ledighet, dagar kvar och sista dag", .norwegian: "Hold styr på avspasering og ekstra fri, dager igjen og utløpsdato", .danish: "Hold styr på afspadsering og ekstra fri, dage tilbage og udløbsdato", .finnish: "Seuraa ylityö- ja palkintovapaita, jäljellä olevia päiviä ja vanhenemispäiviä", .polish: "Pilnuj pozostałych dni i terminów odbioru wolnego oraz urlopu nagrodowego", .czech: "Hlídej náhradní a odměnové volno i zbývající dny a platnost", .greek: "Παρακολούθησε ρεπό και άδειες επιβράβευσης, με ημέρες και λήξη", .turkish: "Telafi ve ödül izinlerini kalan gün ve son tarihleriyle takip et", .russian: "Отгулы и поощрительные дни с остатком и сроком действия", .indonesian: "Pantau cuti pengganti dan cuti penghargaan, lengkap dengan sisa hari dan masa berlakunya", .thai: "ดูแลวันลาชดเชยและวันลารางวัล พร้อมวันคงเหลือและวันหมดอายุ", .vietnamese: "Theo dõi ngày nghỉ bù và nghỉ thưởng, số ngày còn lại và hạn dùng", .arabic: "تابع الإجازات التعويضية والمكافآت مع المتبقي منها وتاريخ انتهائها"])
    }

    public static var showcaseAllowanceDesc: String {
        pick([.korean: "휴가 종류마다 연간 한도와 남은 날을 따로 세요", .english: "Count a yearly limit and days left for each leave type", .japanese: "休暇の種類ごとに年間の上限と残り日数を数えます", .chinese: "每种假期分别计算年度额度和剩余天数", .german: "Zählt Jahreskontingent und Resttage für jede Urlaubsart einzeln", .french: "Un quota annuel et des jours restants pour chaque type de congé", .spanish: "Un cupo anual y días restantes para cada tipo de ausencia", .italian: "Un limite annuale e i giorni rimasti per ogni tipo di assenza", .portuguese: "Um limite anual e dias restantes para cada tipo de folga", .chineseTraditional: "每種假別分別計算年度額度和剩餘天數", .dutch: "Een jaartegoed en resterende dagen per verloftype", .swedish: "En årskvot och dagar kvar för varje typ av ledighet", .norwegian: "En årlig kvote og dager igjen for hver fraværstype", .danish: "En årlig kvote og dage tilbage for hver type fravær", .finnish: "Vuosikiintiö ja jäljellä olevat päivät jokaiselle vapaatyypille", .polish: "Roczny limit i pozostałe dni dla każdego rodzaju urlopu", .czech: "Roční limit a zbývající dny pro každý typ volna", .greek: "Ετήσιο όριο και ημέρες που απομένουν για κάθε είδος άδειας", .turkish: "Her izin türünün yıllık sınırını ve kalan gününü ayrı ayrı sayar", .russian: "Годовой лимит и остаток дней для каждого вида отпуска", .indonesian: "Jatah tahunan dan sisa hari untuk tiap jenis cuti", .thai: "นับโควตาต่อปีและวันคงเหลือแยกตามประเภทการลา", .vietnamese: "Hạn mức năm và số ngày còn lại cho từng loại nghỉ", .arabic: "حد سنوي ورصيد متبقٍّ لكل نوع من الإجازات"])
    }

    public static var showcaseSchoolDesc: String {
        pick([.korean: "학사 일정 사진 한 장으로 방학을 달력에 넣어요", .english: "Turn one photo of the school calendar into breaks on your calendar", .japanese: "学校行事表の写真1枚で、長期休みをカレンダーに入れます", .chinese: "拍一张校历，寒暑假就进到日历里", .german: "Ein Foto vom Schulkalender, und die Ferien stehen im Kalender", .french: "Une photo du calendrier scolaire et les vacances sont dans l'agenda", .spanish: "Con una foto del calendario escolar, las vacaciones escolares entran en tu calendario", .italian: "Con una foto del calendario scolastico le vacanze finiscono nel calendario", .portuguese: "Com uma foto do calendário escolar, as férias escolares entram no seu calendário", .chineseTraditional: "拍一張學校行事曆，寒暑假就會加入行事曆", .dutch: "Eén foto van de schoolkalender en de vakanties staan in je agenda", .swedish: "Ett foto av skolkalendern, så hamnar loven i kalendern", .norwegian: "Ett bilde av skoleruta, så havner skoleferiene i kalenderen", .danish: "Ét billede af skolekalenderen, så kommer ferierne i kalenderen", .finnish: "Yksi kuva koulun kalenterista, ja koululomat ovat kalenterissasi", .polish: "Jedno zdjęcie kalendarza szkolnego i ferie są w kalendarzu", .czech: "Jedna fotka školního kalendáře a prázdniny jsou v kalendáři", .greek: "Μια φωτογραφία του σχολικού ημερολογίου και οι διακοπές μπαίνουν στο ημερολόγιο", .turkish: "Okul takviminin tek fotoğrafıyla tatiller takvimine eklenir", .russian: "Одно фото школьного календаря — и каникулы уже в вашем календаре", .indonesian: "Satu foto kalender sekolah, liburnya langsung masuk kalender", .thai: "ถ่ายปฏิทินโรงเรียนรูปเดียว วันปิดเทอมก็เข้าปฏิทิน", .vietnamese: "Chỉ một tấm ảnh lịch trường học là kỳ nghỉ học vào ngay lịch", .arabic: "صورة واحدة للتقويم الدراسي تضيف العطل المدرسية إلى تقويمك"])
    }

    public static var showcaseDetectDesc: String {
        pick([.korean: "캘린더에 적어 둔 휴가 일정을 찾아 기록해 줘요", .english: "Finds time off you put in your calendar and records it", .japanese: "カレンダーに入れた休みの予定を見つけて記録します", .chinese: "找到日历里的休假安排并自动记录", .german: "Findet Urlaub in deinem Kalender und trägt ihn ein", .french: "Repère les congés notés dans votre calendrier et les enregistre", .spanish: "Encuentra los días libres de tu calendario y los registra", .italian: "Trova le ferie segnate nel calendario e le registra", .portuguese: "Encontra as folgas marcadas no seu calendário e as registra", .chineseTraditional: "找到行事曆裡的休假安排並自動記錄", .dutch: "Vindt vrije dagen in je agenda en legt ze vast", .swedish: "Hittar ledighet i din kalender och för in den", .norwegian: "Finner fri i kalenderen din og fører den inn", .danish: "Finder fridage i din kalender og registrerer dem", .finnish: "Löytää kalenteriin merkityt vapaat ja kirjaa ne", .polish: "Znajduje urlop zapisany w kalendarzu i go zapisuje", .czech: "Najde volno zapsané v kalendáři a zaznamená ho", .greek: "Βρίσκει τις άδειες στο ημερολόγιό σου και τις καταγράφει", .turkish: "Takvimindeki izin planlarını bulup kaydeder", .russian: "Находит отпуск в вашем календаре и записывает его", .indonesian: "Menemukan jadwal cuti di kalendermu dan mencatatnya", .thai: "หาวันลาที่จดไว้ในปฏิทินแล้วบันทึกให้", .vietnamese: "Tìm lịch nghỉ trong lịch của bạn và ghi lại", .arabic: "يعثر على الإجازات المدوّنة في تقويمك ويسجّلها لك"])
    }

    public static var showcaseTogetherDesc: String {
        pick([.korean: "가족이 다 같이 쉬는 날을 한눈에 찾아요", .english: "Spot the days your whole family is off at a glance", .japanese: "家族みんなが休める日がひと目でわかります", .chinese: "一眼找出全家都休息的日子", .german: "Sieh auf einen Blick, wann die ganze Familie frei hat", .french: "Repérez d'un coup d'œil les jours où toute la famille est libre", .spanish: "Ve de un vistazo los días en que toda la familia libra", .italian: "Vedi a colpo d'occhio i giorni liberi di tutta la famiglia", .portuguese: "Veja num relance os dias em que toda a família folga", .chineseTraditional: "一眼找出全家都休息的日子", .dutch: "Zie in één oogopslag wanneer het hele gezin vrij is", .swedish: "Se direkt när hela familjen är ledig", .norwegian: "Se med ett blikk når hele familien har fri", .danish: "Se med ét blik, hvornår hele familien har fri", .finnish: "Näe yhdellä silmäyksellä, milloin koko perhe on vapaalla", .polish: "Od razu widać dni wolne całej rodziny", .czech: "Na první pohled uvidíš, kdy má volno celá rodina", .greek: "Δες με μια ματιά πότε είναι όλη η οικογένεια ελεύθερη", .turkish: "Tüm ailenin izinli olduğu günleri bir bakışta gör", .russian: "С первого взгляда видно, когда отдыхает вся семья", .indonesian: "Lihat sekilas hari libur seluruh keluarga", .thai: "เห็นวันที่ทั้งครอบครัวหยุดพร้อมกันได้ในพริบตา", .vietnamese: "Nhìn là thấy ngày cả nhà cùng nghỉ", .arabic: "اكتشف بنظرة واحدة الأيام التي ترتاح فيها العائلة كلها"])
    }

    public static var showcaseAnniversaryDesc: String {
        pick([.korean: "생신·기념일에 맞춰 쉴 날을 미리 챙겨요", .english: "Plan time off around birthdays and anniversaries in advance", .japanese: "誕生日や記念日に合わせて休みを前もって準備します", .chinese: "提前围绕生日和纪念日安排休假", .german: "Plane freie Tage rund um Geburtstage und Jahrestage rechtzeitig", .french: "Prévoyez vos congés autour des anniversaires à l'avance", .spanish: "Planifica con tiempo tus días libres en cumpleaños y aniversarios", .italian: "Pianifica in anticipo le ferie intorno a compleanni e anniversari", .portuguese: "Planeje folgas em aniversários e datas especiais com antecedência", .chineseTraditional: "配合生日和紀念日，提早安排休假", .dutch: "Plan vrije dagen rond verjaardagen en jubilea op tijd", .swedish: "Planera ledighet kring födelsedagar och årsdagar i tid", .norwegian: "Planlegg fri rundt bursdager og merkedager i god tid", .danish: "Planlæg fri omkring fødselsdage og mærkedage i god tid", .finnish: "Suunnittele vapaat syntymä- ja vuosipäivien ympärille ajoissa", .polish: "Zaplanuj wolne wokół urodzin i rocznic z wyprzedzeniem", .czech: "Naplánuj si volno kolem narozenin a výročí s předstihem", .greek: "Σχεδίασε έγκαιρα άδεια γύρω από γενέθλια και επετείους", .turkish: "Doğum günleri ve yıl dönümleri için izni önceden planla", .russian: "Заранее планируйте выходные к дням рождения и годовщинам", .indonesian: "Rencanakan cuti di sekitar ulang tahun dan hari penting lebih awal", .thai: "วางแผนวันลารอบวันเกิดและวันครบรอบไว้ล่วงหน้า", .vietnamese: "Lên trước ngày nghỉ quanh sinh nhật và ngày kỷ niệm", .arabic: "رتّب إجازتك مبكرًا حول أعياد الميلاد والمناسبات"])
    }

    /// 설정: 선물 화면으로 들어가는 줄 · 그 화면 제목
    public static var giftEntry: String {
        pick([.korean: "선물하기", .english: "Send a Gift", .japanese: "ギフトを贈る", .chinese: "赠送礼物", .german: "Verschenken", .french: "Offrir", .spanish: "Regalar", .italian: "Regala", .portuguese: "Presentear", .chineseTraditional: "贈送禮物", .dutch: "Cadeau geven", .swedish: "Ge en gåva", .norwegian: "Gi en gave", .danish: "Giv en gave", .finnish: "Anna lahja", .polish: "Podaruj", .czech: "Darovat", .greek: "Κάνε δώρο", .turkish: "Hediye et", .russian: "Подарить", .indonesian: "Beri hadiah", .thai: "มอบของขวัญ", .vietnamese: "Tặng quà", .arabic: "إرسال هدية"])
    }

    public static var giftAndTipSection: String {
        pick([.korean: "선물과 응원", .english: "Gifts & Support", .japanese: "ギフトと応援", .chinese: "礼物与支持", .german: "Geschenke & Unterstützung", .french: "Cadeaux et soutien", .spanish: "Regalos y apoyo", .italian: "Regali e sostegno", .portuguese: "Presentes e apoio", .chineseTraditional: "禮物與支持", .dutch: "Cadeaus en steun", .swedish: "Gåvor och stöd", .norwegian: "Gaver og støtte", .danish: "Gaver og støtte", .finnish: "Lahjat ja tuki", .polish: "Prezenty i wsparcie", .czech: "Dárky a podpora", .greek: "Δώρα και στήριξη", .turkish: "Hediyeler ve destek", .russian: "Подарки и поддержка", .indonesian: "Hadiah dan dukungan", .thai: "ของขวัญและการสนับสนุน", .vietnamese: "Quà tặng và ủng hộ", .arabic: "الهدايا والدعم"])
    }

    // ⚠️ 아래 넷은 LeeoKit 카탈로그(`LeeoTipText` · `LeeoGiftText`)의 번역을 그대로 옮긴 것이다.
    //    LeeoKit 문구는 **기기 언어**를 따라서, 앱 언어만 바꾼 사람에게 설정 행이 다른 말로 남는다(지원 섹션 주석 참고).

    /// 설정 — 팁 화면으로 (`LeeoTipText.entry`)
    public static var tipEntry: String {
        pick([.korean: "개발자 응원하기", .english: "Support the Developer", .japanese: "開発者を応援する", .chinese: "支持开发者", .german: "Entwickler unterstützen", .french: "Soutenir le développeur", .spanish: "Apoya al desarrollador", .italian: "Sostieni lo sviluppatore", .portuguese: "Apoie o desenvolvedor", .chineseTraditional: "支持開發者", .dutch: "Steun de ontwikkelaar", .swedish: "Stöd utvecklaren", .norwegian: "Støtt utvikleren", .danish: "Støt udvikleren", .finnish: "Tue kehittäjää", .polish: "Wesprzyj twórcę", .czech: "Podpořit vývojáře", .greek: "Στήριξε τον δημιουργό", .turkish: "Geliştiriciyi Destekle", .russian: "Поддержать разработчика", .indonesian: "Dukung Pengembang", .thai: "สนับสนุนผู้พัฒนา", .vietnamese: "Ủng hộ nhà phát triển", .arabic: "ادعم المطوّر"])
    }

    /// 설정 — 팁 행 아래 한 줄 (`LeeoTipText.entrySubtitle`)
    public static var tipEntrySubtitle: String {
        pick([.korean: "기능은 그대로, 앱을 더 다듬는 데 쓰여요", .english: "Nothing changes in the app, it helps polish it further", .japanese: "機能はそのまま、アプリをさらに磨くために使われます", .chinese: "功能不变，用来把 App 做得更好", .german: "Die App bleibt gleich, es hilft beim Weiterentwickeln", .french: "Rien ne change dans l'app, cela aide à la peaufiner", .spanish: "No cambia nada en la app, ayuda a pulirla más", .italian: "L'app non cambia, aiuta a migliorarla ancora", .portuguese: "Nada muda no app, ajuda a deixá-lo ainda melhor", .chineseTraditional: "功能不變，用來把 App 做得更好", .dutch: "Er verandert niets in de app, het helpt om hem verder te verbeteren", .swedish: "Inget ändras i appen, det hjälper till att förbättra den", .norwegian: "Ingenting endres i appen, det hjelper til å gjøre den bedre", .danish: "Intet ændres i appen, det hjælper med at gøre den bedre", .finnish: "Sovellus pysyy samana, tuki auttaa hiomaan sitä", .polish: "Funkcje się nie zmieniają, to pomaga dalej dopracowywać aplikację", .czech: "V aplikaci se nic nemění, pomůže to ji dál vylepšovat", .greek: "Τίποτα δεν αλλάζει στην εφαρμογή, βοηθά να γίνει ακόμα καλύτερη", .turkish: "Uygulamada hiçbir şey değişmez, daha da iyileştirmeye yarar", .russian: "Функции не меняются, деньги идут на доработку приложения", .indonesian: "Fitur tetap sama, dipakai untuk menyempurnakan aplikasi", .thai: "ฟีเจอร์เหมือนเดิม ใช้เพื่อปรับแอปให้ดียิ่งขึ้น", .vietnamese: "Tính năng giữ nguyên, khoản ủng hộ giúp hoàn thiện ứng dụng hơn", .arabic: "لا يتغير شيء في الميزات، ودعمك يساعد على تحسين التطبيق"])
    }

    /// 설정 — 선물 보내기 (`LeeoGiftText.sendEntry`)
    public static var giftSendEntry: String {
        pick([.korean: "Pro 선물하기", .english: "Gift Pro", .japanese: "Proをプレゼント", .chinese: "赠送 Pro", .german: "Pro verschenken", .french: "Offrir Pro", .spanish: "Regalar Pro", .italian: "Regala Pro", .portuguese: "Presentear Pro", .chineseTraditional: "贈送 Pro", .dutch: "Pro cadeau geven", .swedish: "Ge bort Pro", .norwegian: "Gi bort Pro", .danish: "Giv Pro i gave", .finnish: "Anna Pro lahjaksi", .polish: "Podaruj Pro", .czech: "Darovat Pro", .greek: "Δώρο Pro", .turkish: "Pro hediye et", .russian: "Подарить Pro", .indonesian: "Hadiahkan Pro", .thai: "มอบ Pro เป็นของขวัญ", .vietnamese: "Tặng Pro", .arabic: "إهداء برو"])
    }

    /// 설정 — 받은 선물 코드 넣기 (`LeeoGiftText.redeemEntry`)
    public static var giftRedeemEntry: String {
        pick([.korean: "선물 코드 입력", .english: "Redeem Gift Code", .japanese: "ギフトコードを入力", .chinese: "输入礼品码", .german: "Geschenkcode eingeben", .french: "Saisir un code cadeau", .spanish: "Canjear código de regalo", .italian: "Riscatta codice regalo", .portuguese: "Resgatar código de presente", .chineseTraditional: "輸入禮物碼", .dutch: "Cadeaucode invoeren", .swedish: "Lös in presentkod", .norwegian: "Løs inn gavekode", .danish: "Indløs gavekode", .finnish: "Lunasta lahjakoodi", .polish: "Wpisz kod prezentu", .czech: "Zadat dárkový kód", .greek: "Εξαργύρωση κωδικού δώρου", .turkish: "Hediye kodu gir", .russian: "Ввести код подарка", .indonesian: "Tukarkan Kode Hadiah", .thai: "ใส่รหัสของขวัญ", .vietnamese: "Nhập mã quà tặng", .arabic: "إدخال رمز هدية"])
    }
}

// MARK: - 세 칸 페이월 (2.4.2)

extension Strings {
    /// 페이월 머리말
    public static var paywallLadderTitle: String {
        "Goldweek \(trimName(.plus)) · \(trimName(.pro))"
    }

    /// 페이월 머리말 아래 한 줄. 유료 칸마다 연 구독과 평생이 있다.
    public static var paywallLadderSubtitle: String {
        pick([.korean: "쉬는 습관은 무료. 계획과 자동화는 연 구독이나 평생으로", .english: "Resting well is free. Planning and automation, yearly or for life.", .japanese: "休む習慣は無料。計画と自動化は年額か買い切りで", .chinese: "好好休息免费。规划与自动化可按年订阅或终身购买", .german: "Gute Pausen sind kostenlos. Planung und Automatik jährlich oder für immer.", .french: "Bien se reposer est gratuit. Planification et automatisation à l’année ou à vie.", .spanish: "Descansar bien es gratis. Planificación y automatización, al año o para siempre.", .italian: "Riposare bene è gratis. Pianificazione e automazione, all’anno o per sempre.", .portuguese: "Descansar bem é grátis. Planejamento e automação, por ano ou para sempre.", .chineseTraditional: "好好休息免費。規劃與自動化可按年訂閱或終身購買", .dutch: "Goed rusten is gratis. Plannen en automatiseren per jaar of voor altijd.", .swedish: "Bra vila är gratis. Planering och automatik per år eller för alltid.", .norwegian: "God hvile er gratis. Planlegging og automatikk per år eller for alltid.", .danish: "God hvile er gratis. Planlægning og automatik pr. år eller for altid.", .finnish: "Hyvä lepo on ilmaista. Suunnittelu ja automaatio vuosittain tai ikuisesti.", .polish: "Dobry odpoczynek jest za darmo. Planowanie i automatyzacja na rok lub na zawsze.", .czech: "Dobrý odpočinek je zdarma. Plánování a automatizace na rok nebo navždy.", .greek: "Η καλή ξεκούραση είναι δωρεάν. Σχεδιασμός και αυτοματισμός ετήσια ή για πάντα.", .turkish: "İyi dinlenmek ücretsiz. Planlama ve otomasyon yıllık ya da ömür boyu.", .russian: "Хороший отдых бесплатно. Планирование и автоматизация на год или навсегда.", .indonesian: "Istirahat yang baik itu gratis. Perencanaan dan otomatisasi per tahun atau selamanya.", .thai: "การพักผ่อนที่ดีใช้ได้ฟรี การวางแผนและระบบอัตโนมัติเลือกแบบรายปีหรือตลอดชีพ", .vietnamese: "Nghỉ ngơi tốt là miễn phí. Lập kế hoạch và tự động hóa theo năm hoặc trọn đời.", .arabic: "عادة الراحة مجانية. التخطيط والأتمتة باشتراك سنوي أو شراء مدى الحياة"])
    }

    /// 무료 칸: 휴가 기록과 남은 연차
    public static var freeFeatTracking: String {
        pick([.korean: "휴가 기록과 남은 연차", .english: "Log time off and see what’s left", .japanese: "休暇の記録と残りの有給", .chinese: "记录休假，查看剩余年假", .german: "Urlaub eintragen, Resturlaub sehen", .french: "Notez vos congés et voyez le solde", .spanish: "Registra tus días libres y lo que te queda", .italian: "Registra le ferie e vedi quelle rimaste", .portuguese: "Registre folgas e veja o saldo", .chineseTraditional: "記錄休假，查看剩餘特休", .dutch: "Verlof bijhouden en je saldo zien", .swedish: "Registrera ledighet och se vad som är kvar", .norwegian: "Før fridager og se hva som er igjen", .danish: "Registrér fridage og se, hvad der er tilbage", .finnish: "Kirjaa lomat ja näe, paljonko on jäljellä", .polish: "Zapisuj urlop i sprawdzaj, ile zostało", .czech: "Zapisuj dovolenou a sleduj, kolik zbývá", .greek: "Κατέγραψε άδειες και δες το υπόλοιπο", .turkish: "İzinlerini kaydet, kalanı gör", .russian: "Учёт отпусков и оставшихся дней", .indonesian: "Catat cuti dan lihat sisanya", .thai: "บันทึกวันลาและดูวันลาที่เหลือ", .vietnamese: "Ghi ngày nghỉ và xem số ngày còn lại", .arabic: "تسجيل الإجازات ومعرفة الرصيد المتبقي"])
    }

    /// 무료 칸: 나라별 공휴일, 내 공휴일과 방학
    public static var freeFeatHolidays: String {
        pick([.korean: "나라별 공휴일, 내 공휴일과 방학", .english: "Public holidays, your own days off and school breaks", .japanese: "国ごとの祝日、自分の休日や長期休み", .chinese: "各国节假日，以及我的节假日和学校假期", .german: "Feiertage deines Landes, eigene freie Tage und Ferien", .french: "Jours fériés du pays, vos propres jours et vacances", .spanish: "Festivos de tu país, tus propios días y vacaciones escolares", .italian: "Festività del paese, giorni personali e vacanze", .portuguese: "Feriados do país, seus próprios dias e férias escolares", .chineseTraditional: "各國國定假日，以及自訂假日和寒暑假", .dutch: "Feestdagen per land, eigen vrije dagen en vakanties", .swedish: "Helgdagar i ditt land, egna lediga dagar och lov", .norwegian: "Helligdager i landet ditt, egne fridager og skoleferier", .danish: "Helligdage i dit land, egne fridage og skoleferier", .finnish: "Maasi pyhäpäivät, omat pyhäpäivät ja koululomat", .polish: "Święta w Twoim kraju, własne dni wolne i ferie", .czech: "Svátky tvé země, vlastní volna a prázdniny", .greek: "Αργίες της χώρας σου, δικές σου μέρες και διακοπές", .turkish: "Ülkenin resmî tatilleri, kendi tatillerin ve okul tatilleri", .russian: "Праздники вашей страны, свои выходные и каникулы", .indonesian: "Hari libur nasional, hari libur sendiri, dan libur sekolah", .thai: "วันหยุดของแต่ละประเทศ วันหยุดของคุณเองและปิดเทอม", .vietnamese: "Ngày lễ theo quốc gia, ngày nghỉ riêng và kỳ nghỉ học", .arabic: "العطل الرسمية لكل دولة، وعطلاتك الخاصة والعطل المدرسية"])
    }

    // MARK: - 페이월 비교표 · 주 / 월 구독

    public static var compareTitle: String { pick([.korean: "등급별로 비교하기", .english: "Compare plans", .japanese: "プランを比較", .chinese: "比较方案", .german: "Tarife vergleichen", .french: "Comparer les offres", .spanish: "Comparar planes", .italian: "Confronta i piani", .portuguese: "Comparar planos", .chineseTraditional: "比較方案", .dutch: "Abonnementen vergelijken", .swedish: "Jämför planer", .norwegian: "Sammenlign planer", .danish: "Sammenlign planer", .finnish: "Vertaile tasoja", .polish: "Porównaj plany", .czech: "Porovnat plány", .greek: "Σύγκριση προγραμμάτων", .turkish: "Planları karşılaştır", .russian: "Сравнить планы", .indonesian: "Bandingkan paket", .thai: "เปรียบเทียบแผน", .vietnamese: "So sánh các gói", .arabic: "مقارنة الباقات"]) }
    public static var compareRecommendations: String { pick([.korean: "올해 추천 일정에 넣기", .english: "Add this year’s suggestions", .japanese: "今年のおすすめを追加", .chinese: "添加今年的推荐", .german: "Vorschläge dieses Jahres hinzufügen", .french: "Ajouter les suggestions de l’année", .spanish: "Añadir sugerencias de este año", .italian: "Aggiungi i suggerimenti dell’anno", .portuguese: "Adicionar sugestões deste ano", .chineseTraditional: "加入今年的推薦", .dutch: "Suggesties van dit jaar toevoegen", .swedish: "Lägg till årets förslag", .norwegian: "Legg til årets forslag", .danish: "Tilføj årets forslag", .finnish: "Lisää tämän vuoden ehdotukset", .polish: "Dodaj propozycje na ten rok", .czech: "Přidat letošní návrhy", .greek: "Προσθήκη προτάσεων της χρονιάς", .turkish: "Bu yılın önerilerini ekle", .russian: "Добавить рекомендации этого года", .indonesian: "Tambahkan rekomendasi tahun ini", .thai: "เพิ่มคำแนะนำของปีนี้", .vietnamese: "Thêm gợi ý năm nay", .arabic: "إضافة اقتراحات هذا العام"]) }
    public static var compareUnlimited: String { pick([.korean: "무제한", .english: "Unlimited", .japanese: "無制限", .chinese: "无限", .german: "Unbegrenzt", .french: "Illimité", .spanish: "Sin límite", .italian: "Illimitati", .portuguese: "Ilimitado", .chineseTraditional: "無限", .dutch: "Onbeperkt", .swedish: "Obegränsat", .norwegian: "Ubegrenset", .danish: "Ubegrænset", .finnish: "Rajaton", .polish: "Bez limitu", .czech: "Neomezeně", .greek: "Απεριόριστα", .turkish: "Sınırsız", .russian: "Без лимита", .indonesian: "Tanpa batas", .thai: "ไม่จำกัด", .vietnamese: "Không giới hạn", .arabic: "بلا حدود"]) }
    public static var shortPlansTitle: String { pick([.korean: "주간 · 월간으로 보기", .english: "See weekly and monthly", .japanese: "週額・月額を見る", .chinese: "查看按周和按月", .german: "Wöchentlich und monatlich ansehen", .french: "Voir à la semaine et au mois", .spanish: "Ver semanal y mensual", .italian: "Vedi settimanale e mensile", .portuguese: "Ver semanal e mensal", .chineseTraditional: "查看按週和按月", .dutch: "Bekijk per week en per maand", .swedish: "Visa vecko- och månadsvis", .norwegian: "Se ukentlig og månedlig", .danish: "Se ugentligt og månedligt", .finnish: "Näytä viikoittain ja kuukausittain", .polish: "Zobacz tygodniowo i miesięcznie", .czech: "Zobrazit týdně a měsíčně", .greek: "Δες εβδομαδιαία και μηνιαία", .turkish: "Haftalık ve aylık gör", .russian: "Смотреть на неделю и месяц", .indonesian: "Lihat mingguan dan bulanan", .thai: "ดูแบบรายสัปดาห์และรายเดือน", .vietnamese: "Xem theo tuần và theo tháng", .arabic: "عرض الأسبوعي والشهري"]) }
    public static func shortPlanWeekly(_ price: String) -> String { pick([.korean: "주간 \(price)", .english: "Weekly \(price)", .japanese: "週額 \(price)", .chinese: "按周 \(price)", .german: "Wöchentlich \(price)", .french: "À la semaine \(price)", .spanish: "Semanal \(price)", .italian: "Settimanale \(price)", .portuguese: "Semanal \(price)", .chineseTraditional: "按週 \(price)", .dutch: "Per week \(price)", .swedish: "Veckovis \(price)", .norwegian: "Ukentlig \(price)", .danish: "Ugentligt \(price)", .finnish: "Viikoittain \(price)", .polish: "Tygodniowo \(price)", .czech: "Týdně \(price)", .greek: "Εβδομαδιαία \(price)", .turkish: "Haftalık \(price)", .russian: "На неделю \(price)", .indonesian: "Mingguan \(price)", .thai: "รายสัปดาห์ \(price)", .vietnamese: "Theo tuần \(price)", .arabic: "أسبوعي \(price)"]) }
    public static func shortPlanMonthly(_ price: String) -> String { pick([.korean: "월간 \(price)", .english: "Monthly \(price)", .japanese: "月額 \(price)", .chinese: "按月 \(price)", .german: "Monatlich \(price)", .french: "Au mois \(price)", .spanish: "Mensual \(price)", .italian: "Mensile \(price)", .portuguese: "Mensal \(price)", .chineseTraditional: "按月 \(price)", .dutch: "Per maand \(price)", .swedish: "Månadsvis \(price)", .norwegian: "Månedlig \(price)", .danish: "Månedligt \(price)", .finnish: "Kuukausittain \(price)", .polish: "Miesięcznie \(price)", .czech: "Měsíčně \(price)", .greek: "Μηνιαία \(price)", .turkish: "Aylık \(price)", .russian: "На месяц \(price)", .indonesian: "Bulanan \(price)", .thai: "รายเดือน \(price)", .vietnamese: "Theo tháng \(price)", .arabic: "شهري \(price)"]) }
    public static var shortPlansDisclosure: String { pick([.korean: "주간 · 월간 구독도 기간이 끝나기 24시간 전까지 끄지 않으면 같은 가격으로 자동 갱신돼요.", .english: "Weekly and monthly plans also renew automatically at the same price unless turned off at least 24 hours before the period ends.", .japanese: "週額・月額も、期間終了の24時間前までに解約しない限り同じ価格で自動更新されます。", .chinese: "按周和按月订阅同样会以相同价格自动续订，除非在周期结束前至少24小时关闭。", .german: "Wöchentliche und monatliche Abos verlängern sich ebenfalls automatisch zum selben Preis, sofern sie nicht mindestens 24 Stunden vor Ablauf beendet werden.", .french: "Les formules à la semaine et au mois se renouvellent aussi automatiquement au même prix, sauf résiliation au moins 24 heures avant la fin de la période.", .spanish: "Los planes semanales y mensuales también se renuevan automáticamente al mismo precio si no los cancelas al menos 24 horas antes de que termine el periodo.", .italian: "Anche i piani settimanali e mensili si rinnovano automaticamente allo stesso prezzo se non li disattivi almeno 24 ore prima della scadenza.", .portuguese: "Os planos semanais e mensais também renovam automaticamente pelo mesmo preço, a menos que sejam desativados pelo menos 24 horas antes do fim do período.", .chineseTraditional: "按週和按月訂閱同樣會以相同價格自動續訂，除非在週期結束前至少24小時關閉。", .dutch: "Week- en maandabonnementen worden ook automatisch tegen dezelfde prijs verlengd, tenzij je ze minstens 24 uur voor het einde van de periode stopzet.", .swedish: "Vecko- och månadsplaner förnyas också automatiskt till samma pris om du inte stänger av dem minst 24 timmar innan perioden tar slut.", .norwegian: "Ukes- og månedsplaner fornyes også automatisk til samme pris med mindre du slår dem av minst 24 timer før perioden er over.", .danish: "Uge- og månedsplaner fornyes også automatisk til samme pris, medmindre du slår dem fra mindst 24 timer før periodens udløb.", .finnish: "Viikko- ja kuukausitilaukset uusiutuvat myös automaattisesti samaan hintaan, ellei niitä peruta vähintään 24 tuntia ennen jakson loppua.", .polish: "Plany tygodniowe i miesięczne także odnawiają się automatycznie w tej samej cenie, chyba że wyłączysz je co najmniej 24 godziny przed końcem okresu.", .czech: "Týdenní a měsíční plány se také automaticky obnovují za stejnou cenu, pokud je nevypneš alespoň 24 hodin před koncem období.", .greek: "Τα εβδομαδιαία και μηνιαία προγράμματα ανανεώνονται επίσης αυτόματα στην ίδια τιμή, εκτός αν τα απενεργοποιήσεις τουλάχιστον 24 ώρες πριν από τη λήξη.", .turkish: "Haftalık ve aylık planlar da dönem bitmeden en az 24 saat önce kapatılmazsa aynı fiyattan otomatik yenilenir.", .russian: "Недельные и месячные планы также продлеваются автоматически по той же цене, если не отключить их минимум за 24 часа до конца периода.", .indonesian: "Paket mingguan dan bulanan juga diperpanjang otomatis dengan harga yang sama kecuali dimatikan setidaknya 24 jam sebelum periode berakhir.", .thai: "แผนรายสัปดาห์และรายเดือนจะต่ออายุอัตโนมัติในราคาเดิมเช่นกัน เว้นแต่จะปิดอย่างน้อย 24 ชั่วโมงก่อนสิ้นสุดรอบ", .vietnamese: "Gói theo tuần và theo tháng cũng tự động gia hạn với cùng mức giá trừ khi tắt ít nhất 24 giờ trước khi hết kỳ.", .arabic: "الاشتراكان الأسبوعي والشهري يتجددان تلقائيًا بالسعر نفسه أيضًا ما لم توقفهما قبل نهاية المدة بـ 24 ساعة على الأقل."]) }

    /// 평생 가격이 오르기 전까지 페이월에 서는 한 줄 (`LeeoLadderSchedule`). 가격은 App Store 값이 칸에 보이니 적지 않는다.
    public static func lifetimeDealNotice(_ date: String) -> String {
        pick([.korean: "\(date)부터 평생 이용권 가격이 올라요. 지금 사면 이 가격에 평생 쓸 수 있어요.", .english: "Lifetime prices go up on \(date). Buy now and keep this price for life.", .japanese: "\(date)から買い切り価格が上がります。今なら、この価格でずっと使えます。", .chinese: "永久版将于 \(date) 涨价。现在购买，以此价格永久使用。", .german: "Am \(date) steigen die Preise für den Einmalkauf. Jetzt kaufen und für immer zu diesem Preis nutzen.", .french: "Le prix de l’achat à vie augmente à partir du \(date). Achetez maintenant à ce prix et gardez l’accès pour toujours.", .spanish: "La compra de por vida sube de precio el \(date). Cómprala ahora y quédate con este precio para siempre.", .italian: "Il prezzo della licenza a vita aumenta il \(date). Acquista ora a questo prezzo, per sempre.", .portuguese: "Os preços vitalícios sobem em \(date). Compre agora por este preço, para sempre.", .chineseTraditional: "終身版將於 \(date) 漲價。現在購買，就能以這個價格終身使用。", .dutch: "Vanaf \(date) gaat de prijs van ‘Voor altijd’ omhoog. Koop nu en houd de app voor deze prijs voor altijd.", .swedish: "Priset på livstidslicensen höjs den \(date). Köp nu till det här priset, för alltid.", .norwegian: "Prisen på «For alltid» øker \(date). Kjøp nå, så får du tilgang for alltid til denne prisen.", .danish: "Prisen på For altid stiger den \(date). Køb nu til denne pris, og behold den for altid.", .finnish: "Elinikäisen hinta nousee \(date). Osta nyt, niin saat sen pysyvästi tähän hintaan.", .polish: "Od \(date) plan na zawsze będzie droższy. Kup teraz w obecnej cenie i korzystaj bez końca.", .czech: "Cena verze Navždy se zvýší \(date). Když ji koupíš teď, máš ji za tuto cenu navždy.", .greek: "Οι τιμές εφ’ όρου ζωής αυξάνονται στις \(date). Αγόρασε τώρα σε αυτή την τιμή, για πάντα.", .turkish: "Ömür boyu sürümün fiyatı \(date) tarihinde artıyor. Şimdi alırsan bu fiyata ömür boyu senin.", .russian: "Цены на покупку навсегда вырастут \(date). Купите сейчас по этой цене — навсегда.", .indonesian: "Harga paket Selamanya naik mulai \(date). Beli sekarang dengan harga ini, pakai selamanya.", .thai: "ราคาตลอดชีพจะขึ้นวันที่ \(date) ซื้อตอนนี้ในราคานี้ ใช้ได้ตลอดไป", .vietnamese: "Giá trọn đời sẽ tăng vào \(date). Mua ngay với giá này, dùng mãi mãi.", .arabic: "يرتفع سعر مدى الحياة ابتداءً من \(date). اشترِ الآن واحتفظ بهذا السعر دائمًا."])
    }

    /// 프로 칸: App Store 에서 프로 평생에 가족 공유가 켜져 있을 때만 선다.
    public static var proLifetimeFamilySharing: String { pick([.korean: "프로 평생은 한 번 사면 가족 공유로 6명까지 함께 써요.", .english: "Buy Pro Lifetime once and share it with up to 6 people through Family Sharing.", .japanese: "プロ買い切りは一度の購入で、ファミリー共有により最大6人で使えます。", .chinese: "专业永久版只需购买一次，可通过家人共享最多 6 人使用。", .german: "Pro Lebenslang einmal kaufen und per Familienfreigabe mit bis zu 6 Personen nutzen.", .french: "Achetez Pro à vie une fois et partagez-le jusqu’à 6 personnes avec le partage familial.", .spanish: "Compra Pro de por vida una vez y compártelo con hasta 6 personas en En familia.", .italian: "Acquista Pro a vita una volta e usalo in fino a 6 persone con In famiglia.", .portuguese: "Compre o Pro vitalício uma vez e use com até 6 pessoas pelo Compartilhamento Familiar.", .chineseTraditional: "專業永久版只需購買一次，可透過家人共享最多 6 人使用。", .dutch: "Koop Pro levenslang één keer en deel het met maximaal 6 personen via Delen met gezin.", .swedish: "Köp Pro livstid en gång och dela med upp till 6 personer via Familjedelning.", .norwegian: "Kjøp Pro livstid én gang og del med opptil 6 personer via Familiedeling.", .danish: "Køb Pro livstid én gang, og del med op til 6 personer via Familiedeling.", .finnish: "Osta Pro elinikäinen kerran ja jaa se enintään 6 henkilölle perhejaolla.", .polish: "Kup Pro na zawsze raz i korzystaj nawet w 6 osób dzięki Chmurze rodzinnej.", .czech: "Kup Pro navždy jednou a sdílej ho až s 6 lidmi přes Rodinné sdílení.", .greek: "Αγόρασε το Pro εφ’ όρου ζωής μία φορά και μοιράσου το με έως 6 άτομα μέσω της Οικογενειακής κοινής χρήσης.", .turkish: "Pro ömür boyunu bir kez al, Aile Paylaşımı ile en fazla 6 kişi kullansın.", .russian: "Купите Pro навсегда один раз и пользуйтесь вшестером через Семейный доступ.", .indonesian: "Beli Pro Selamanya sekali dan gunakan hingga 6 orang lewat Keluarga Berbagi.", .thai: "ซื้อโปรตลอดชีพครั้งเดียว ใช้ร่วมกันได้สูงสุด 6 คนผ่านการแชร์กันในครอบครัว", .vietnamese: "Mua Pro trọn đời một lần, dùng chung tối đa 6 người qua Chia sẻ trong gia đình.", .arabic: "اشترِ برو مدى الحياة مرة واحدة وشاركه مع ما يصل إلى 6 أشخاص عبر المشاركة العائلية."]) }

    /// 무료 칸: 올해 추천 전부 보기, n개까지 넣기 (`ProManager.freeRecommendationAddLimit`)
    public static func freeFeatRecommendations(_ n: Int) -> String {
        pick([.korean: "올해 추천 전부 보기, \(n)개까지 넣기", .english: "See all of this year’s suggestions, add up to \(n)", .japanese: "今年のおすすめをすべて表示、\(n)件まで登録", .chinese: "查看今年全部推荐，最多添加 \(n) 个", .german: "Alle Vorschläge für dieses Jahr, bis zu \(n) übernehmen", .french: "Toutes les suggestions de l’année, jusqu’à \(n) à ajouter", .spanish: "Todas las sugerencias del año, añade hasta \(n)", .italian: "Tutti i suggerimenti dell’anno, aggiungine fino a \(n)", .portuguese: "Todas as sugestões do ano, adicione até \(n)", .chineseTraditional: "查看今年全部推薦，最多新增 \(n) 個", .dutch: "Alle voorstellen van dit jaar, tot \(n) toevoegen", .swedish: "Alla förslag för i år, lägg till upp till \(n)", .norwegian: "Alle forslag for i år, legg til opptil \(n)", .danish: "Alle forslag for i år, tilføj op til \(n)", .finnish: "Kaikki tämän vuoden ehdotukset, lisää enintään \(n)", .polish: "Wszystkie propozycje na ten rok, dodaj do \(n)", .czech: "Všechny letošní návrhy, přidej až \(n)", .greek: "Όλες οι φετινές προτάσεις, πρόσθεσε έως \(n)", .turkish: "Bu yılın tüm önerileri, en fazla \(n) tane ekle", .russian: "Все рекомендации на этот год, добавить можно до \(n)", .indonesian: "Semua rekomendasi tahun ini, tambahkan hingga \(n)", .thai: "ดูคำแนะนำทั้งหมดของปีนี้ เพิ่มได้สูงสุด \(n) รายการ", .vietnamese: "Xem mọi gợi ý năm nay, thêm tối đa \(n)", .arabic: "عرض كل اقتراحات هذا العام، وإضافة \(n) منها"])
    }

    /// 무료 칸: 쉬는 간격 안내, 알림, 위젯
    public static var freeFeatRest: String {
        pick([.korean: "쉬는 간격 안내, 알림, 위젯", .english: "Rest reminders, alerts and widgets", .japanese: "休むタイミングの案内、通知、ウィジェット", .chinese: "休息间隔提醒、通知和小组件", .german: "Pausenhinweise, Mitteilungen und Widgets", .french: "Rappels de repos, notifications et widgets", .spanish: "Avisos de descanso, notificaciones y widgets", .italian: "Promemoria di riposo, notifiche e widget", .portuguese: "Lembretes de descanso, notificações e widgets", .chineseTraditional: "休息間隔提醒、通知和小工具", .dutch: "Rusttips, meldingen en widgets", .swedish: "Vilopåminnelser, notiser och widgetar", .norwegian: "Hvilepåminnelser, varsler og widgeter", .danish: "Påmindelser om pauser, notifikationer og widgets", .finnish: "Lepomuistutukset, ilmoitukset ja widgetit", .polish: "Przypomnienia o odpoczynku, powiadomienia i widżety", .czech: "Připomínky odpočinku, oznámení a widgety", .greek: "Υπενθυμίσεις ξεκούρασης, ειδοποιήσεις και widget", .turkish: "Dinlenme hatırlatıcıları, bildirimler ve araç takımları", .russian: "Напоминания об отдыхе, уведомления и виджеты", .indonesian: "Pengingat istirahat, notifikasi, dan widget", .thai: "เตือนให้พัก การแจ้งเตือน และวิดเจ็ต", .vietnamese: "Nhắc nghỉ ngơi, thông báo và tiện ích", .arabic: "تنبيهات فترات الراحة والإشعارات والأدوات"])
    }

    /// 무료 칸: iCloud 백업, 가족과 일정 보기 공유 (같이 계획하기는 프로)
    public static var freeFeatBackupShare: String {
        pick([.korean: "iCloud 백업, 가족과 일정 공유", .english: "iCloud backup and sharing schedules with family", .japanese: "iCloudバックアップ、家族と予定を共有", .chinese: "iCloud 备份，与家人共享日程", .german: "iCloud-Backup und Pläne mit der Familie teilen", .french: "Sauvegarde iCloud et planning partagé en famille", .spanish: "Copia en iCloud y agenda compartida con la familia", .italian: "Backup su iCloud e agenda condivisa in famiglia", .portuguese: "Backup no iCloud e agenda compartilhada com a família", .chineseTraditional: "iCloud 備份，與家人共享行程", .dutch: "iCloud-back-up en planning delen met je gezin", .swedish: "iCloud-säkerhetskopia och delat schema med familjen", .norwegian: "iCloud-sikkerhetskopi og deling av plan med familien", .danish: "iCloud-backup og delt plan med familien", .finnish: "iCloud-varmuuskopio ja aikataulun jakaminen perheelle", .polish: "Kopia w iCloud i plan udostępniany rodzinie", .czech: "Záloha na iCloud a sdílení plánu s rodinou", .greek: "Αντίγραφο στο iCloud και κοινό πρόγραμμα με την οικογένεια", .turkish: "iCloud yedeği ve aileyle takvim paylaşımı", .russian: "Резервная копия в iCloud и общий график с семьёй", .indonesian: "Backup iCloud dan berbagi jadwal dengan keluarga", .thai: "สำรองข้อมูล iCloud และแชร์ตารางกับครอบครัว", .vietnamese: "Sao lưu iCloud và chia sẻ lịch với gia đình", .arabic: "نسخ احتياطي على iCloud ومشاركة الجدول مع العائلة"])
    }

    /// 설정: 구독 중일 때만 서는 줄. 누르면 구독 졸업(프로 평생) 화면이 뜬다.
    /// `LeeoLadderText.switchToLifetimeEntry` 의 번역을 그대로 옮겼다. LeeoKit 문구는 기기 언어를 따르므로 앱 언어로 다시 적는다.
    public static var switchToLifetimeEntry: String {
        pick([.korean: "평생으로 바꾸기", .english: "Switch to Lifetime", .japanese: "買い切りに切り替える", .chinese: "改为永久版", .german: "Zum Einmalkauf wechseln", .french: "Passer à l’achat à vie", .spanish: "Cambiar a la versión de por vida", .italian: "Passa alla licenza a vita", .portuguese: "Mudar para o vitalício", .chineseTraditional: "改為終身版", .dutch: "Overstappen op ‘Voor altijd’", .swedish: "Byt till livstidslicens", .norwegian: "Bytt til For alltid", .danish: "Skift til For altid", .finnish: "Vaihda elinikäiseen", .polish: "Przejdź na plan na zawsze", .czech: "Přejít na verzi Navždy", .greek: "Μετάβαση σε εφ’ όρου ζωής", .turkish: "Ömür boyu sürüme geç", .russian: "Перейти на покупку навсегда", .indonesian: "Beralih ke paket Selamanya", .thai: "เปลี่ยนเป็นตลอดชีพ", .vietnamese: "Chuyển sang trọn đời", .arabic: "التحويل إلى مدى الحياة"])
    }
}

// MARK: - 페이월 템플릿 (2026-11, 클립키보드와 같은 틀)

extension Strings {

    /// 월 · 연 · 평생 목록의 월 줄 이름. `planYearly` · `planLifetime` 과 짝.
    public static var planMonthly: String {
        pick([.korean: "월간", .english: "Monthly", .japanese: "月額", .chinese: "按月", .german: "Monatlich", .french: "Mensuel", .spanish: "Mensual", .italian: "Mensile", .portuguese: "Mensal", .chineseTraditional: "月繳", .dutch: "Maandelijks", .swedish: "Månadsvis", .norwegian: "Månedlig", .danish: "Månedligt", .finnish: "Kuukausittain", .polish: "Miesięcznie", .czech: "Měsíčně", .greek: "Μηνιαία", .turkish: "Aylık", .russian: "На месяц", .indonesian: "Bulanan", .thai: "รายเดือน", .vietnamese: "Theo tháng", .arabic: "شهري"])
    }

    /// 월 줄 오른쪽의 값. `yearlyPriceLabel` 과 같은 모양.
    public static func monthlyPriceLabel(_ p: String) -> String {
        pick([.korean: "월 \(p)", .english: "\(p)/month", .japanese: "\(p)/月", .chinese: "\(p)/月", .german: "\(p)/Monat", .french: "\(p)/mois", .spanish: "\(p)/mes", .italian: "\(p)/mese", .portuguese: "\(p)/mês", .chineseTraditional: "每月 \(p)", .dutch: "\(p)/maand", .swedish: "\(p)/mån", .norwegian: "\(p)/mnd", .danish: "\(p)/md.", .finnish: "\(p)/kk", .polish: "\(p)/mies.", .czech: "\(p)/měs.", .greek: "\(p)/μήνα", .turkish: "Aylık \(p)", .russian: "\(p)/мес.", .indonesian: "\(p)/bulan", .thai: "\(p)/เดือน", .vietnamese: "\(p)/tháng", .arabic: "\(p) شهريًا"])
    }

    /// 연 줄의 배지: 월간 열두 달보다 얼마나 싼가. n = 퍼센트 정수.
    public static func yearlySaving(_ n: Int) -> String {
        pick([.korean: "\(n)% 절약", .english: "Save \(n)%", .japanese: "\(n)%お得", .chinese: "省 \(n)%", .german: "\(n) % sparen", .french: "−\(n) %", .spanish: "Ahorra un \(n) %", .italian: "Risparmio: \(n)%", .portuguese: "Economize \(n)%", .chineseTraditional: "省 \(n)%", .dutch: "\(n)% voordeel", .swedish: "Spara \(n) %", .norwegian: "Spar \(n) %", .danish: "Spar \(n) %", .finnish: "Säästä \(n) %", .polish: "Oszczędzasz \(n)%", .czech: "Ušetříš \(n) %", .greek: "Κερδίζεις \(n)%", .turkish: "%\(n) tasarruf", .russian: "Выгода \(n)%", .indonesian: "Hemat \(n)%", .thai: "ประหยัด \(n)%", .vietnamese: "Tiết kiệm \(n)%", .arabic: "وفّر \(n)%"])
    }

    /// 연 줄 아래: 처음 구독하는 사람의 첫 해 값(App Store 첫 구독 할인).
    public static func firstYearPrice(_ p: String) -> String {
        pick([.korean: "첫 해 \(p)", .english: "First year \(p)", .japanese: "初年度 \(p)", .chinese: "首年 \(p)", .german: "Erstes Jahr \(p)", .french: "Première année \(p)", .spanish: "Primer año \(p)", .italian: "Primo anno \(p)", .portuguese: "Primeiro ano \(p)", .chineseTraditional: "首年 \(p)", .dutch: "Eerste jaar \(p)", .swedish: "Första året \(p)", .norwegian: "Første år \(p)", .danish: "Første år \(p)", .finnish: "Ensimmäinen vuosi \(p)", .polish: "Pierwszy rok \(p)", .czech: "První rok \(p)", .greek: "Πρώτο έτος \(p)", .turkish: "İlk yıl \(p)", .russian: "Первый год — \(p)", .indonesian: "Tahun pertama \(p)", .thai: "ปีแรก \(p)", .vietnamese: "Năm đầu \(p)", .arabic: "السنة الأولى \(p)"])
    }

    /// 평생 줄 아래: 연 구독 몇 해 값인가. n ≥ 2.
    public static func lifetimeWorth(_ n: Int) -> String {
        pick([.korean: "연간 구독 \(n)년 값으로 평생", .english: "Lifetime for the price of \(n) \(oneOther(n, "year", "years"))", .japanese: "年額\(n)年分の価格でずっと使えます", .chinese: "\(n) 年订阅的价格，永久使用", .german: "Für immer zum Preis von \(n) Jahren", .french: "À vie pour le prix de \(n) ans", .spanish: "De por vida al precio de \(n) años", .italian: "Licenza a vita al prezzo di \(n) anni", .portuguese: "Vitalício pelo preço de \(n) anos", .chineseTraditional: "\(n) 年訂閱的價格，終身使用", .dutch: "Voor altijd, voor de prijs van \(n) jaar", .swedish: "Livstidslicens till priset av \(n) år", .norwegian: "For alltid til prisen av \(n) år", .danish: "For altid til prisen for \(n) år", .finnish: "Elinikäinen \(n) vuoden hinnalla", .polish: "Na zawsze w cenie \(n) \(oneOther(n, "roku", "lat")) subskrypcji rocznej", .czech: "Navždy za cenu \(n) \(csPlural(n, "roku", "let", "let")) předplatného", .greek: "Για πάντα στην τιμή \(n) ετών", .turkish: "\(n) yıllık abonelik fiyatına ömür boyu", .russian: "Навсегда по цене подписки за \(n) \(ruPlural(n, "год", "года", "лет"))", .indonesian: "Selamanya seharga langganan \(n) tahun", .thai: "ใช้ตลอดชีพในราคาสมาชิกรายปี \(n) ปี", .vietnamese: "Trọn đời với giá \(n) năm", .arabic: "مدى الحياة بسعر \(arCount(n, "سنة واحدة", "سنتين", "سنوات", "سنة", "سنة"))"])
    }

    /// 평생 줄 아래: 플러스 평생을 가진 사람이 프로 평생으로 오를 때. 값은 차액 상품(`proUpgradeProductID`).
    public static func upgradeLifetimeCaption(from: String, to: String) -> String {
        pick([.korean: "\(from)에서 \(to)로 바꾸는 차액 · 한 번 결제", .english: "Price to move up from \(from) to \(to) · one-time", .japanese: "\(from)から\(to)への差額・1回払い", .chinese: "从 \(from) 升级到 \(to) 的差价 · 一次性付款", .german: "Aufpreis von \(from) auf \(to) · einmalig", .french: "Passage de \(from) à \(to) · paiement unique", .spanish: "Precio para pasar de \(from) a \(to) · pago único", .italian: "Passaggio da \(from) a \(to) · pagamento unico", .portuguese: "Preço para passar de \(from) a \(to) · pagamento único", .chineseTraditional: "從 \(from) 升級到 \(to) 的差價 · 一次性付款", .dutch: "Prijs om van \(from) naar \(to) te gaan · eenmalig", .swedish: "Pris för att gå från \(from) till \(to) · engångsköp", .norwegian: "Pris for å gå fra \(from) til \(to) · engangskjøp", .danish: "Pris for at gå fra \(from) til \(to) · engangskøb", .finnish: "Hinta tasolta \(from) tasolle \(to) · kertamaksu", .polish: "Dopłata z \(from) do \(to) · jednorazowo", .czech: "Doplatek z \(from) na \(to) · jednorázově", .greek: "Τιμή αναβάθμισης από \(from) σε \(to) · εφάπαξ", .turkish: "\(from) sürümünden \(to) sürümüne geçiş ücreti · tek seferlik", .russian: "Доплата за переход с \(from) на \(to) · один раз", .indonesian: "Biaya beralih dari \(from) ke \(to) · sekali bayar", .thai: "ราคาอัปเกรดจาก \(from) เป็น \(to) · จ่ายครั้งเดียว", .vietnamese: "Giá nâng từ \(from) lên \(to) · trả một lần", .arabic: "فرق السعر للانتقال من \(from) إلى \(to) · دفعة واحدة"])
    }

    /// 구매 단추 아래: 고른 구독의 갱신 조건(심사 기준 3.1.2). yearly 가 false 면 월간.
    public static func renewalTerms(_ p: String, yearly: Bool) -> String {
        yearly
        ? pick([.korean: "1년마다 \(p)씩 자동으로 갱신돼요. 갱신 24시간 전까지 설정 > Apple 계정 > 구독에서 해지할 수 있어요.", .english: "Renews automatically at \(p) every year. Cancel at least 24 hours before renewal in Settings > Apple Account > Subscriptions.", .japanese: "毎年\(p)で自動更新されます。更新の24時間前までに設定 > Apple Account > サブスクリプションで解約できます。", .chinese: "每年按 \(p) 自动续订。可在续订前至少 24 小时于“设置 > Apple账户 > 订阅”中取消。", .german: "Verlängert sich automatisch jährlich für \(p). Kündigung bis 24 Stunden vor der Verlängerung unter Einstellungen > Apple Account > Abonnements.", .french: "Renouvellement automatique chaque année à \(p). Résiliez au moins 24 heures avant dans Réglages > Compte Apple > Abonnements.", .spanish: "Se renueva automáticamente cada año por \(p). Cancela al menos 24 horas antes en Ajustes > Cuenta de Apple > Suscripciones.", .italian: "Si rinnova automaticamente ogni anno a \(p). Disdici almeno 24 ore prima in Impostazioni > Apple Account > Abbonamenti.", .portuguese: "Renova automaticamente todo ano por \(p). Cancele até 24 horas antes em Ajustes > Conta Apple > Assinaturas.", .chineseTraditional: "每年以 \(p) 自動續訂。可在續訂前至少 24 小時於「設定 > Apple 帳號 > 訂閱項目」中取消。", .dutch: "Wordt elk jaar automatisch verlengd voor \(p). Zeg minstens 24 uur van tevoren op via Instellingen > Apple Account > Abonnementen.", .swedish: "Förnyas automatiskt varje år för \(p). Avsluta senast 24 timmar innan i Inställningar > Apple-konto > Prenumerationer.", .norwegian: "Fornyes automatisk hvert år for \(p). Avslutt senest 24 timer før fornyelsen i Innstillinger > Apple-konto > Abonnementer.", .danish: "Fornyes automatisk hvert år for \(p). Opsig senest 24 timer før fornyelsen under Indstillinger > Apple-konto > Abonnementer.", .finnish: "Uusiutuu automaattisesti vuosittain hintaan \(p). Peru viimeistään 24 tuntia ennen uusiutumista kohdassa Asetukset > Apple-tili > Tilaukset.", .polish: "Odnawia się automatycznie co rok za \(p). Anuluj najpóźniej 24 godziny wcześniej w Ustawienia > Konto Apple > Subskrypcje.", .czech: "Automaticky se obnovuje každý rok za \(p). Zrušit můžeš nejpozději 24 hodin předem v Nastavení > Účet Apple > Předplatné.", .greek: "Ανανεώνεται αυτόματα κάθε χρόνο στην τιμή \(p). Μπορείς να ακυρώσεις έως 24 ώρες πριν από την ανανέωση στις Ρυθμίσεις > Λογαριασμός Apple > Συνδρομές.", .turkish: "Her yıl \(p) ücretle otomatik yenilenir. Yenilemeden en az 24 saat önce Ayarlar > Apple Hesabı > Abonelikler bölümünden iptal edebilirsin.", .russian: "Продлевается автоматически каждый год за \(p). Отменить можно не позднее чем за 24 часа до продления: Настройки > Аккаунт Apple > Подписки.", .indonesian: "Diperpanjang otomatis setiap tahun seharga \(p). Batalkan paling lambat 24 jam sebelumnya di Pengaturan > Akun Apple > Langganan.", .thai: "ต่ออายุอัตโนมัติทุกปีในราคา \(p) ยกเลิกได้อย่างน้อย 24 ชั่วโมงก่อนต่ออายุที่ การตั้งค่า > บัญชี Apple > การสมัครรับ", .vietnamese: "Tự động gia hạn mỗi năm với giá \(p). Hủy ít nhất 24 giờ trước khi gia hạn trong Cài đặt > Tài khoản Apple > Đăng ký.", .arabic: "يتجدد تلقائيًا بمبلغ \(p) كل سنة. يمكنك الإلغاء قبل التجديد بـ 24 ساعة على الأقل من الإعدادات > حساب Apple > الاشتراكات."])
        : pick([.korean: "매달 \(p)씩 자동으로 갱신돼요. 갱신 24시간 전까지 설정 > Apple 계정 > 구독에서 해지할 수 있어요.", .english: "Renews automatically at \(p) every month. Cancel at least 24 hours before renewal in Settings > Apple Account > Subscriptions.", .japanese: "毎月\(p)で自動更新されます。更新の24時間前までに設定 > Apple Account > サブスクリプションで解約できます。", .chinese: "每月按 \(p) 自动续订。可在续订前至少 24 小时于“设置 > Apple账户 > 订阅”中取消。", .german: "Verlängert sich automatisch monatlich für \(p). Kündigung bis 24 Stunden vor der Verlängerung unter Einstellungen > Apple Account > Abonnements.", .french: "Renouvellement automatique chaque mois à \(p). Résiliez au moins 24 heures avant dans Réglages > Compte Apple > Abonnements.", .spanish: "Se renueva automáticamente cada mes por \(p). Cancela al menos 24 horas antes en Ajustes > Cuenta de Apple > Suscripciones.", .italian: "Si rinnova automaticamente ogni mese a \(p). Disdici almeno 24 ore prima in Impostazioni > Apple Account > Abbonamenti.", .portuguese: "Renova automaticamente todo mês por \(p). Cancele até 24 horas antes em Ajustes > Conta Apple > Assinaturas.", .chineseTraditional: "每月以 \(p) 自動續訂。可在續訂前至少 24 小時於「設定 > Apple 帳號 > 訂閱項目」中取消。", .dutch: "Wordt elke maand automatisch verlengd voor \(p). Zeg minstens 24 uur van tevoren op via Instellingen > Apple Account > Abonnementen.", .swedish: "Förnyas automatiskt varje månad för \(p). Avsluta senast 24 timmar innan i Inställningar > Apple-konto > Prenumerationer.", .norwegian: "Fornyes automatisk hver måned for \(p). Avslutt senest 24 timer før fornyelsen i Innstillinger > Apple-konto > Abonnementer.", .danish: "Fornyes automatisk hver måned for \(p). Opsig senest 24 timer før fornyelsen under Indstillinger > Apple-konto > Abonnementer.", .finnish: "Uusiutuu automaattisesti kuukausittain hintaan \(p). Peru viimeistään 24 tuntia ennen uusiutumista kohdassa Asetukset > Apple-tili > Tilaukset.", .polish: "Odnawia się automatycznie co miesiąc za \(p). Anuluj najpóźniej 24 godziny wcześniej w Ustawienia > Konto Apple > Subskrypcje.", .czech: "Automaticky se obnovuje každý měsíc za \(p). Zrušit můžeš nejpozději 24 hodin předem v Nastavení > Účet Apple > Předplatné.", .greek: "Ανανεώνεται αυτόματα κάθε μήνα στην τιμή \(p). Μπορείς να ακυρώσεις έως 24 ώρες πριν από την ανανέωση στις Ρυθμίσεις > Λογαριασμός Apple > Συνδρομές.", .turkish: "Her ay \(p) ücretle otomatik yenilenir. Yenilemeden en az 24 saat önce Ayarlar > Apple Hesabı > Abonelikler bölümünden iptal edebilirsin.", .russian: "Продлевается автоматически каждый месяц за \(p). Отменить можно не позднее чем за 24 часа до продления: Настройки > Аккаунт Apple > Подписки.", .indonesian: "Diperpanjang otomatis setiap bulan seharga \(p). Batalkan paling lambat 24 jam sebelumnya di Pengaturan > Akun Apple > Langganan.", .thai: "ต่ออายุอัตโนมัติทุกเดือนในราคา \(p) ยกเลิกได้อย่างน้อย 24 ชั่วโมงก่อนต่ออายุที่ การตั้งค่า > บัญชี Apple > การสมัครรับ", .vietnamese: "Tự động gia hạn mỗi tháng với giá \(p). Hủy ít nhất 24 giờ trước khi gia hạn trong Cài đặt > Tài khoản Apple > Đăng ký.", .arabic: "يتجدد تلقائيًا بمبلغ \(p) كل شهر. يمكنك الإلغاء قبل التجديد بـ 24 ساعة على الأقل من الإعدادات > حساب Apple > الاشتراكات."])
    }

    /// 구매 단추 아래: 평생을 골랐을 때.
    public static var lifetimeOnceTerms: String {
        pick([.korean: "한 번만 결제해요. 자동 갱신은 없어요.", .english: "One-time payment. No auto-renewal.", .japanese: "1回だけのお支払いです。自動更新はありません。", .chinese: "一次性付款，不会自动续订。", .german: "Einmalige Zahlung. Keine automatische Verlängerung.", .french: "Paiement unique. Aucun renouvellement automatique.", .spanish: "Pago único. Sin renovación automática.", .italian: "Pagamento unico. Nessun rinnovo automatico.", .portuguese: "Pagamento único. Sem renovação automática.", .chineseTraditional: "一次性付款，不會自動續訂。", .dutch: "Eenmalige betaling. Geen automatische verlenging.", .swedish: "Engångsbetalning. Ingen automatisk förnyelse.", .norwegian: "Engangsbetaling. Ingen automatisk fornyelse.", .danish: "Engangsbetaling. Ingen automatisk fornyelse.", .finnish: "Kertamaksu. Ei automaattista uusiutumista.", .polish: "Płatność jednorazowa. Bez automatycznego odnawiania.", .czech: "Jednorázová platba. Bez automatického obnovení.", .greek: "Εφάπαξ πληρωμή. Χωρίς αυτόματη ανανέωση.", .turkish: "Tek seferlik ödeme. Otomatik yenileme yok.", .russian: "Разовый платёж. Без автопродления.", .indonesian: "Bayar sekali. Tanpa perpanjangan otomatis.", .thai: "ชำระครั้งเดียว ไม่มีการต่ออายุอัตโนมัติ", .vietnamese: "Thanh toán một lần. Không tự động gia hạn.", .arabic: "دفعة واحدة فقط، دون تجديد تلقائي."])
    }
}
