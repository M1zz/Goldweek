#!/usr/bin/env python3
"""Goldweek App Store 마케팅 스크린샷 — 12개 언어 × (iPhone 5장 + iPad 4장), 같은 구성·같은 디자인.

원본: docs/screenshots/raw/<로케일>/01-home.png …  (scripts/take_screenshots.sh 가 찍는다)
제출본: docs/screenshots/marketing/<로케일>/01-….png  (DeployBar 가 이 폴더를 올린다)

  01 홈(쉴 때)          hero-bleed
  02 추천 연휴          left-text
  03 캘린더             text-bottom
  04 42개국 공휴일       flags-many (화면 대신 국기 그리드)
  05 설정(국가·언어)     flat-rotate

iPad: 원본 docs/screenshots/raw/ipad/<로케일>/ → 제출본 marketing/<로케일>/1x-ipad-….png (2064×2752)
  (DeployBar 는 픽셀 크기로 기기를 가린다 — 같은 폴더에 둬도 iPhone 자리와 섞이지 않는다)

iPhone Duo(바깥 화면): 원본 docs/screenshots/raw/duo/<로케일>/ → 제출본 marketing/<로케일>/duo-0x-….png (1398×2034)
  아이폰과 같은 5장 · 같은 순서 · 같은 문구. 아이폰보다 넓고 낮아 글은 위, 기기는 아래로 걸친다.

사용법: python3 scripts/make_marketing_screenshots.py [--ipad | --duo] [로케일...]
"""
import pathlib, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "docs" / "screenshots" / "raw"
OUT = ROOT / "docs" / "screenshots" / "marketing"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
W, H = 1242, 2688   # App Store 6.5" 제출 규격
# 사용자가 쓰는 Chrome 과 프로필이 겹치면 헤드리스가 멈춘다 — 따로 쓴다
PROFILE = tempfile.mkdtemp(prefix="goldweek-chrome-")

# 지원 국가 — 앱의 Country 순서와 같게, 모든 언어에서 같은 순서
FLAGS = ["🇰🇷", "🇺🇸", "🇯🇵", "🇨🇳", "🇩🇪", "🇫🇷", "🇬🇧", "🇨🇦", "🇦🇺", "🇪🇸", "🇮🇹", "🇧🇷", "🇹🇼", "🇭🇰"]
# 지금 지원하는 42개 나라 전부 (Country 순서, 직접 입력 제외)
ALL_FLAGS = FLAGS + ["🇦🇪", "🇸🇦", "🇶🇦", "🇵🇪", "🇳🇱", "🇧🇪", "🇦🇹", "🇨🇭", "🇮🇪", "🇵🇹", "🇸🇪", "🇳🇴", "🇩🇰", "🇫🇮",
                     "🇵🇱", "🇨🇿", "🇬🇷", "🇹🇷", "🇪🇬", "🇿🇦", "🇲🇦", "🇲🇽", "🇦🇷", "🇨🇱", "🇨🇴", "🇳🇿", "🇷🇺", "🇮🇩"]

# (원본 파일, 레이아웃, COPY 의 몇 번째 문구) — 5장 구성은 모든 언어에서 같다
# 첫 장은 앱이 하는 일(최소 연차로 최대 연휴)부터 — 연차 통계로 열면 핵심이 아래로 묻힌다
SLIDES = [
    ("02-recommend.png", "left-text", 1),
    ("01-home.png", "hero-bleed", 0),
    ("03-calendar.png", "text-bottom", 2),
    (None, "flags", 3),
    ("04-settings.png", "flat-rotate", 4),
]

# 언어마다 (헤드라인, 서브카피) × 5 — 직역이 아니라 그 언어로 다시 쓴 문구
COPY = {
    "ko": [
        ("남은 연차와<br>다음 휴가를 한눈에", "연차가 남기 전에 쓰도록 페이스까지 챙겨요"),
        ("최소 연차로<br>최대 연휴", "공휴일과 주말을 엮은 조합을 추천해요"),
        ("한눈에 보는<br>휴가 달력", "날짜를 눌러 바로 등록하고 고쳐요"),
        ("42개 나라<br>공휴일", "지역마다 다른 공휴일도 골라 맞춰요"),
        ("내 나라,<br>내 언어로", "23개 언어로 쓸 수 있어요"),
    ],
    "en": [
        ("PTO left and<br>your next break", "A pace check so no days go to waste"),
        ("Fewest days off,<br>longest break", "Holidays and weekends, combined for you"),
        ("Your time off<br>at a glance", "Tap any date to add or edit leave"),
        ("Holidays for<br>42 countries", "Pick your state or region where it matters"),
        ("Your country,<br>your language", "Available in 23 languages"),
    ],
    "en-GB": [
        ("Leave left and<br>your next break", "A pace check so no days go to waste"),
        ("Fewest days off,<br>longest break", "Bank holidays and weekends, combined for you"),
        ("Your time off<br>at a glance", "Tap any date to add or edit leave"),
        ("Holidays for<br>42 countries", "Pick your state or region where it matters"),
        ("Your country,<br>your language", "Available in 23 languages"),
    ],
    "ja": [
        ("残りの有給と<br>次の休みがひと目で", "使い切れるよう、消化ペースもお知らせ"),
        ("最少の有給で<br>最長の連休", "祝日と週末を組み合わせて提案します"),
        ("休みがひと目で<br>わかるカレンダー", "日付をタップしてすぐ登録・編集"),
        ("42か国・地域の<br>祝日に対応", "地域で異なる祝日も選べます"),
        ("あなたの国、<br>あなたの言語で", "23言語に対応しています"),
    ],
    "zh-Hans": [
        ("剩余年假和下次休假<br>一目了然", "还会提醒你休假进度，年假不浪费"),
        ("最少年假<br>拼出最长假期", "把节假日和周末串起来推荐给你"),
        ("休假安排<br>一目了然", "点一下日期即可登记或修改"),
        ("42 个国家和地区<br>的节假日", "还会标出调休补班日"),
        ("你的国家<br>你的语言", "支持 23 种语言"),
    ],
    "zh-Hant": [
        ("剩餘特休和下次休假<br>一目了然", "還會提醒你休假進度，特休不浪費"),
        ("最少特休<br>排出最長連假", "串起國定假日和週末推薦給你"),
        ("休假安排<br>一目了然", "點一下日期就能登記或修改"),
        ("42 個國家與地區<br>的假日", "各地不同的假日也能選擇"),
        ("你的國家<br>你的語言", "支援 23 種語言"),
    ],
    "de": [
        ("Resturlaub und<br>nächste Auszeit", "Mit Tempo-Check, damit kein Tag verfällt"),
        ("Wenig Urlaub,<br>lange frei", "Feiertage und Wochenenden clever verbunden"),
        ("Dein Urlaub<br>auf einen Blick", "Tippe auf ein Datum zum Eintragen"),
        ("Feiertage in<br>42 Ländern", "Auch je nach Bundesland"),
        ("Dein Land,<br>deine Sprache", "In 23 Sprachen verfügbar"),
    ],
    "fr": [
        ("Congés restants<br>et prochaine pause", "Un suivi du rythme pour ne perdre aucun jour"),
        ("Moins de congés,<br>plus de repos", "Fériés et week-ends combinés pour vous"),
        ("Vos congés<br>en un coup d'œil", "Touchez une date pour poser un congé"),
        ("Les fériés<br>de 42 pays", "Chacun avec ses propres règles"),
        ("Votre pays,<br>votre langue", "Disponible en 23 langues"),
    ],
    "es": [
        ("Días libres y<br>próximo descanso", "Controla tu ritmo y no pierdas ningún día"),
        ("Menos días,<br>puentes más largos", "Festivos y fines de semana, combinados"),
        ("Tus vacaciones<br>de un vistazo", "Toca una fecha para añadir o editar"),
        ("Festivos de<br>42 países", "También por comunidad autónoma"),
        ("Tu país,<br>tu idioma", "Disponible en 23 idiomas"),
    ],
    "it": [
        ("Ferie rimaste e<br>prossima pausa", "Tieni il ritmo e non perdere nemmeno un giorno"),
        ("Meno ferie,<br>ponti più lunghi", "Festivi e weekend combinati per te"),
        ("Le tue ferie<br>a colpo d'occhio", "Tocca una data per aggiungere o modificare"),
        ("Festività di<br>42 Paesi", "Ognuno con le sue regole"),
        ("Il tuo Paese,<br>la tua lingua", "Disponibile in 23 lingue"),
    ],
    "ru": [
        ("Остаток отпуска<br>и что впереди", "Подскажем темп, чтобы дни не сгорели"),
        ("Меньше отпуска,<br>больше отдыха", "Праздники и выходные складываются в длинный отдых"),
        ("Весь отпуск<br>на одном экране", "Нажмите на дату, чтобы добавить или изменить"),
        ("Праздники<br>42 стран", "С переносами выходных по постановлению"),
        ("Ваша страна,<br>ваш язык", "23 языка интерфейса"),
    ],
    "id": [
        ("Sisa cuti dan<br>libur berikutnya", "Pantau ritme cuti agar tak ada yang hangus"),
        ("Cuti sedikit,<br>libur panjang", "Tanggal merah dan akhir pekan dirangkai untukmu"),
        ("Semua cutimu<br>dalam satu layar", "Ketuk tanggal untuk mencatat atau mengubah cuti"),
        ("Hari libur<br>42 negara", "Termasuk cuti bersama sesuai SKB"),
        ("Negaramu,<br>bahasamu", "Tersedia dalam 23 bahasa"),
    ],
    "pt-BR": [
        ("Suas folgas<br>e a próxima pausa", "Acompanhe o ritmo e não perca nenhum dia"),
        ("Menos dias,<br>feriadões maiores", "Feriados e fins de semana combinados"),
        ("Suas férias<br>num piscar de olhos", "Toque numa data para lançar ou editar"),
        ("Feriados de<br>42 países", "Cada um com suas regras"),
        ("Seu país,<br>seu idioma", "Disponível em 23 idiomas"),
    ],
    "nl": [
        ("Resterend verlof<br>en je vakantie", "Houd je tempo bij, zodat er niets vervalt"),
        ("Minder verlof,<br>langer vrij", "Feestdagen en weekenden slim voor je gecombineerd"),
        ("Al je verlof<br>in één oogopslag", "Tik een datum aan om verlof toe te voegen"),
        ("Feestdagen in<br>42 landen", "Van Koningsdag tot Hemelvaart, per land en regio"),
        ("Jouw land,<br>jouw taal", "Beschikbaar in 23 talen"),
    ],
    "sv": [
        ("Semester kvar<br>och nästa ledighet", "Håll takten så att inga dagar går förlorade"),
        ("Färre dagar,<br>längre ledighet", "Helgdagar och helger kombineras åt dig"),
        ("Din ledighet<br>i överblick", "Tryck på ett datum för att lägga till eller ändra"),
        ("Helgdagar i<br>42 länder", "Röda dagar för varje land och region"),
        ("Ditt land,<br>ditt språk", "Finns på 23 språk"),
    ],
    "nb": [
        ("Ferie igjen<br>og neste fridag", "Hold tempoet så ingen dager går tapt"),
        ("Færre dager,<br>lengre ferie", "Helligdager og helger satt sammen for deg"),
        ("Oversikt over<br>all ferien", "Trykk på en dato for å legge inn eller endre"),
        ("Helligdager i<br>42 land", "Røde dager for hvert land og hver region"),
        ("Ditt land,<br>ditt språk", "Tilgjengelig på 23 språk"),
    ],
    "da": [
        ("Ferie tilbage<br>og næste fridag", "Hold tempoet, så ingen dage går tabt"),
        ("Færre feriedage,<br>længere fri", "Helligdage og weekender lagt sammen for dig"),
        ("Hele ferien<br>på ét blik", "Tryk på en dato for at tilføje eller rette ferie"),
        ("Helligdage<br>i 42 lande", "Med danske navne, fra påske til juleaften"),
        ("Dit land,<br>dit sprog", "Fås på 23 sprog"),
    ],
    "fi": [
        ("Lomaa jäljellä<br>ja seuraava vapaa", "Seuraa tahtia, ettei yksikään päivä vanhene"),
        ("Vähin lomapäivin<br>pisin vapaa", "Pyhäpäivät ja viikonloput yhdistettyinä puolestasi"),
        ("Lomat yhdellä<br>silmäyksellä", "Napauta päivää lisätäksesi tai muokataksesi lomaa"),
        ("Pyhäpäivät<br>42 maasta", "Virallisin nimin loppiaisesta juhannukseen"),
        ("Sinun maasi,<br>sinun kielesi", "Saatavilla 23 kielellä"),
    ],
    "pl": [
        ("Pozostały urlop<br>i najbliższe wolne", "Pilnuj tempa, żeby żaden dzień nie przepadł"),
        ("Mniej urlopu,<br>dłuższe wolne", "Święta i weekendy połączone za Ciebie"),
        ("Urlop<br>w jednym miejscu", "Stuknij datę, by dodać lub zmienić urlop"),
        ("Święta<br>w 42 krajach", "Z polskimi nazwami, od majówki po Wigilię"),
        ("Twój kraj,<br>Twój język", "Dostępne w 23 językach"),
    ],
    "cs": [
        ("Zbývající dovolená<br>a příští volno", "Hlídejte tempo, ať žádný den nepropadne"),
        ("Méně dovolené,<br>delší volno", "Svátky a víkendy spojíme za tebe"),
        ("Dovolená<br>na první pohled", "Klepnutím na datum přidáš nebo upravíš volno"),
        ("Svátky<br>42 zemí", "České svátky pod oficiálními názvy"),
        ("Tvoje země,<br>tvůj jazyk", "K dispozici ve 23 jazycích"),
    ],
    "el": [
        ("Υπόλοιπο αδειών<br>και επόμενο ρεπό", "Δες τον ρυθμό σου για να μη χαθεί καμία μέρα"),
        ("Λιγότερη άδεια,<br>μεγαλύτερο ρεπό", "Ενώνουμε αργίες και Σαββατοκύριακα για σένα"),
        ("Οι άδειές σου<br>με μια ματιά", "Πάτα μια ημερομηνία για προσθήκη ή αλλαγή"),
        ("Αργίες για<br>42 χώρες", "Με το ορθόδοξο Πάσχα και τις κινητές γιορτές"),
        ("Η χώρα σου,<br>η γλώσσα σου", "Διαθέσιμο σε 23 γλώσσες"),
    ],
    "tr": [
        ("Kalan izin ve<br>sıradaki tatil", "Temponu takip et, hiçbir gün yanmasın"),
        ("En az izinle<br>en uzun tatil", "Resmî tatil ve hafta sonları senin için birleşir"),
        ("İzinlerin<br>tek bakışta", "İzin eklemek ya da düzenlemek için tarihe dokun"),
        ("42 ülkenin<br>resmî tatilleri", "Ramazan ve Kurban Bayramı dahil"),
        ("Senin ülken,<br>senin dilin", "23 dilde kullanılabilir"),
    ],
    # 태국·베트남은 내장 공휴일이 없다 — 데모는 직접 입력 모드에 그 나라 공휴일을 넣은 모습
    "th": [
        ("วันลาที่เหลือ<br>และวันหยุดถัดไป", "ดูจังหวะการลา ไม่ให้วันลาเสียเปล่า"),
        ("ลาน้อย<br>ได้หยุดยาว", "ต่อวันหยุดกับเสาร์-อาทิตย์ให้อัตโนมัติ"),
        ("วันลาทั้งหมด<br>ในหน้าเดียว", "แตะวันที่เพื่อเพิ่มหรือแก้ไขวันลา"),
        ("วันหยุด<br>42 ประเทศ", "ประเทศอื่นใส่วันหยุดเองได้"),
        ("ประเทศของคุณ<br>ภาษาของคุณ", "ใช้ได้ 23 ภาษา"),
    ],
    "vi": [
        ("Phép còn lại và<br>kỳ nghỉ tiếp theo", "Theo dõi nhịp nghỉ để không phí ngày phép"),
        ("Ít ngày phép,<br>nghỉ thật dài", "Tự ghép ngày lễ với cuối tuần cho bạn"),
        ("Mọi ngày nghỉ<br>trên một màn hình", "Chạm vào ngày để thêm hoặc sửa"),
        ("Ngày lễ của<br>42 quốc gia", "Nước khác có thể tự thêm ngày lễ"),
        ("Quốc gia của bạn,<br>ngôn ngữ của bạn", "Có 23 ngôn ngữ"),
    ],
    "ar": [
        ("رصيد إجازاتك<br>وإجازتك القادمة", "تابع وتيرتك كي لا يضيع أي يوم"),
        ("أقل إجازة،<br>أطول عطلة", "نجمع لك العطل الرسمية مع نهاية الأسبوع"),
        ("إجازاتك كلها<br>في لمحة", "اضغط على أي يوم لتسجيل إجازة أو تعديلها"),
        ("العطل الرسمية<br>في 42 دولة", "منها السعودية والإمارات وقطر ومصر والمغرب"),
        ("بلدك<br>ولغتك", "متوفر بـ 24 لغة"),
    ],
}

# 오른쪽에서 왼쪽으로 쓰는 언어(아랍어): 글은 오른쪽에서 시작하고, 기울인 기기는 거울처럼 뒤집는다.
# 가운데 맞춘 장면(hero-bleed · 국기 · iPad)은 dir=rtl 만으로 맞는다.
RTL = {"ar", "he"}
# 아랍어는 글자가 이어 쓰여서 글자 사이를 좁히면 끊어진다. Helvetica Neue 엔 아랍 글자가 없다.
RTL_CSS = """
body { font-family:"SF Arabic","Geeza Pro",-apple-system,sans-serif; }
.headline, .sub { letter-spacing:0; }
.headline { line-height:1.3; }
"""
RTL_LAYOUTS = {
    "left-text": """
.text { text-align:right; padding:250px 100px 0 90px; }
.wrap { left:auto; right:290px; perspective-origin:70% 30%; }
.phone { transform:rotateY(-16deg) rotateX(2deg); }
""",
    "text-bottom": ".phone { transform:rotateY(10deg) rotateX(2deg); }",
    "flat-rotate": ".wrap { left:auto; right:120px; } .phone { transform:rotate(6deg); }",
}

# 앱의 새 색(금박과 먹남색): 바탕 한지 #F6F1E6 · 글자 먹남색 #1B2A49 · 옅은 글자 #5B6478 · 금박 #C99A2E → #EBCB6E
BRAND = "#C99A2E"
BASE_CSS = f"""
* {{ margin:0; padding:0; box-sizing:border-box; }}
html,body {{ width:{W}px; height:{H}px; overflow:hidden; }}
body {{ background:linear-gradient(180deg,#F6F1E6 0%,#FBF8F1 55%,#F3EAD6 100%);
  font-family:-apple-system,"Apple SD Gothic Neo","Hiragino Sans","PingFang SC","PingFang TC",sans-serif;
  position:relative; }}
.headline {{ font-size:104px; font-weight:800; color:#1B2A49; letter-spacing:-2px; line-height:1.18; }}
.sub {{ font-size:46px; font-weight:500; color:#5B6478; letter-spacing:-0.5px; line-height:1.35; }}
.bar {{ width:120px; height:14px; border-radius:7px; background:linear-gradient(90deg,{BRAND},#EBCB6E); }}
.phone {{ background:#14161B; border-radius:112px; border:3px solid #3A3D45; padding:24px;
  box-shadow:50px 80px 110px rgba(27,42,73,.22),16px 26px 46px rgba(27,42,73,.14); }}
.phone img {{ width:100%; display:block; border-radius:90px; }}
"""

LAYOUTS = {
    "hero-bleed": """
.text { text-align:center; padding:250px 80px 0; } .bar { margin:0 auto 56px; }
.sub { margin-top:44px; }
.wrap { display:flex; justify-content:center; margin-top:120px; }
.phone { width:960px; }
""",
    "left-text": """
.text { text-align:left; padding:250px 90px 0 100px; } .bar { margin:0 0 56px; }
.sub { margin-top:44px; }
.wrap { perspective:2600px; perspective-origin:30% 30%; position:absolute; left:290px; top:1010px; }
.phone { width:820px; transform:rotateY(16deg) rotateX(2deg); }
""",
    "text-bottom": """
.wrap { perspective:2800px; perspective-origin:50% 40%; display:flex; justify-content:center; margin-top:150px; }
.phone { width:840px; transform:rotateY(-10deg) rotateX(2deg); }
.text { text-align:center; padding:110px 80px 0; } .bar { margin:0 auto 48px; }
.sub { margin-top:40px; }
""",
    "flat-rotate": """
.text { text-align:center; padding:250px 80px 0; } .bar { margin:0 auto 56px; }
.sub { margin-top:44px; }
.wrap { position:absolute; left:120px; top:1030px; }
.phone { width:980px; transform:rotate(-6deg); }
""",
    "flags": """
body { background:linear-gradient(160deg,#141F38 0%,#1B2A49 55%,#2C4170 100%); }
.headline { color:#fff; } .sub { color:rgba(255,255,255,.82); }
.bar { background:linear-gradient(90deg,#C99A2E,#EBCB6E); }
.text { text-align:center; padding:250px 80px 0; } .bar { margin:0 auto 56px; }
.sub { margin-top:44px; }
.grid { display:grid; grid-template-columns:repeat(4,200px); gap:56px 64px; justify-content:center; margin-top:170px; }
.grid div { width:200px; height:200px; border-radius:50%; background:rgba(255,255,255,.16);
  display:flex; align-items:center; justify-content:center; font-size:128px;
  box-shadow:0 18px 40px rgba(0,0,0,.18); border:3px solid rgba(255,255,255,.35); }
.grid div:nth-child(13) { grid-column:2; }
""",
    # 42개 국기 — 6열로 촘촘히
    "flags-many": """
body { background:linear-gradient(160deg,#141F38 0%,#1B2A49 55%,#2C4170 100%); }
.headline { color:#fff; } .sub { color:rgba(255,255,255,.82); }
.bar { background:linear-gradient(90deg,#C99A2E,#EBCB6E); }
.text { text-align:center; padding:250px 80px 0; } .bar { margin:0 auto 56px; }
.sub { margin-top:44px; }
.grid { display:grid; grid-template-columns:repeat(6,136px); gap:34px 34px; justify-content:center; margin-top:130px; }
.grid div { width:136px; height:136px; border-radius:50%; background:rgba(255,255,255,.16);
  display:flex; align-items:center; justify-content:center; font-size:86px;
  box-shadow:0 12px 28px rgba(0,0,0,.18); border:3px solid rgba(255,255,255,.35); }
""",
}

TEXT = '<div class="text"><div class="bar"></div><div class="headline">{h}</div><div class="sub">{s}</div></div>'
PHONE = '<div class="wrap"><div class="phone"><img src="{img}"></div></div>'
PAGE = '<!doctype html><html{attrs}><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'

# 헤드리스 Chrome 은 -apple-system 을 못 찾아 다음 글꼴(한글)로 그린다 — 그 글꼴엔 그리스 문자·체코 악센트가 없다.
# 한중일이 아닌 언어는 라틴·그리스·키릴을 다 가진 Helvetica Neue 로 먼저 그린다.
CJK = {"ko", "ja", "zh-Hans", "zh-Hant"}
LATIN_FONT = 'body { font-family:"Helvetica Neue",-apple-system,sans-serif; }'


def page(locale, css, body):
    if locale in RTL:
        return PAGE.format(attrs=f' lang="{locale}" dir="rtl"', css=css + RTL_CSS, body=body)
    return PAGE.format(attrs="", css=css + ("" if locale in CJK else LATIN_FONT), body=body)


# ── iPad 13" ─────────────────────────────────────────────
IW, IH = 2064, 2752
IPAD_SLIDES = [   # (원본, 레이아웃, COPY 의 몇 번째 문구)
    ("02-recommend.png", "ipad", 1),
    ("01-calendar.png", "ipad", 2),
    (None, "ipad-flags", 3),
    ("03-settings.png", "ipad", 4),
]

IPAD_CSS = f"""
* {{ margin:0; padding:0; box-sizing:border-box; }}
html,body {{ width:{IW}px; height:{IH}px; overflow:hidden; }}
body {{ background:linear-gradient(180deg,#F6F1E6 0%,#FBF8F1 55%,#F3EAD6 100%);
  font-family:-apple-system,"Apple SD Gothic Neo","Hiragino Sans","PingFang SC","PingFang TC",sans-serif; }}
.headline {{ font-size:124px; font-weight:800; color:#1B2A49; letter-spacing:-2px; line-height:1.15; text-wrap:balance; }}
.sub {{ font-size:58px; font-weight:500; color:#5B6478; line-height:1.35; margin-top:36px; }}
.bar {{ width:140px; height:16px; border-radius:8px; background:linear-gradient(90deg,{BRAND},#EBCB6E); margin:0 auto 48px; }}
.text {{ text-align:center; padding:150px 120px 0; }}
.wrap {{ display:flex; justify-content:center; margin-top:90px; }}
.tablet {{ width:1480px; background:#14161B; border-radius:72px; border:3px solid #3A3D45; padding:30px;
  box-shadow:50px 80px 110px rgba(27,42,73,.22),16px 26px 46px rgba(27,42,73,.14); }}
.tablet img {{ width:100%; display:block; border-radius:44px; }}
"""
IPAD_FLAGS_CSS = """
body { background:linear-gradient(160deg,#141F38 0%,#1B2A49 55%,#2C4170 100%); }
.headline { color:#fff; } .sub { color:rgba(255,255,255,.82); } .bar { background:linear-gradient(90deg,#C99A2E,#EBCB6E); }
.grid { display:grid; grid-template-columns:repeat(7,190px); gap:48px 48px; justify-content:center; margin-top:170px; }
.grid div { width:190px; height:190px; border-radius:50%; background:rgba(255,255,255,.16);
  display:flex; align-items:center; justify-content:center; font-size:120px;
  box-shadow:0 14px 32px rgba(0,0,0,.18); border:3px solid rgba(255,255,255,.35); }
"""


def shoot(html, png, w, h):
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as f:
        f.write(html)
    # 헤드리스 Chrome 은 그림을 다 쓰고도 끝나지 않을 때가 있다 — 파일이 생기면 끝낸다
    png.unlink(missing_ok=True)
    for _ in range(3):
        proc = subprocess.Popen([CHROME, "--headless=new", f"--screenshot={png}", f"--window-size={w},{h}",
                                 "--force-device-scale-factor=1", "--hide-scrollbars", "--disable-gpu",
                                 "--allow-file-access-from-files", f"--user-data-dir={PROFILE}", pathlib.Path(f.name).as_uri()],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(600):
            if proc.poll() is not None or (png.exists() and png.stat().st_size > 0):
                break
            time.sleep(0.5)
        time.sleep(1)   # 쓰는 중일 수 있다
        if proc.poll() is None:
            proc.kill()
            proc.wait()
        if png.exists() and png.stat().st_size > 0:
            break
    else:
        sys.exit(f"그리기 실패: {png}")
    pathlib.Path(f.name).unlink()
    print(f"  ✓ {png.relative_to(ROOT)}")


def render_ipad(locale):
    out_dir = OUT / locale
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("*-ipad-*.png"):
        old.unlink()
    for i, (src, layout, k) in enumerate(IPAD_SLIDES, start=11):
        h, s = COPY[locale][k]
        h = h.replace("<br>", " ")   # iPad 는 폭이 넓어 한 줄로
        text = TEXT.format(h=h, s=s)
        if layout == "ipad-flags":
            body = text + '<div class="grid">' + "".join(f"<div>{f}</div>" for f in ALL_FLAGS) + "</div>"
            css, name = IPAD_CSS + IPAD_FLAGS_CSS, "countries"
        else:
            img = RAW / "ipad" / locale / src
            if not img.exists():
                sys.exit(f"원본 없음: {img} — IPAD=1 scripts/take_screenshots.sh 먼저")
            body = text + f'<div class="wrap"><div class="tablet"><img src="{img.as_uri()}"></div></div>'
            css, name = IPAD_CSS, src[3:-4]
        shoot(page(locale, css, body), out_dir / f"{i:02d}-ipad-{name}.png", IW, IH)


# ── iPhone Duo 바깥 화면 ──────────────────────────────────
DW, DH = 1398, 2034
# 아이폰 레이아웃을 이 판에 맞게 줄인다. 바깥 화면은 모서리가 덜 둥글다.
DUO_CSS = f"""
html,body {{ width:{DW}px; height:{DH}px; }}
.headline {{ font-size:96px; }}
.sub {{ font-size:44px; }}
.phone {{ border-radius:80px; padding:22px; }}
.phone img {{ border-radius:58px; }}
"""
DUO_LAYOUTS = {
    "hero-bleed": ".text { padding-top:150px; } .wrap { margin-top:90px; } .phone { width:1080px; }",
    "left-text": ".text { padding-top:150px; } .wrap { left:330px; top:760px; } .phone { width:960px; }",
    "text-bottom": ".wrap { margin-top:110px; } .phone { width:1000px; } .text { padding-top:90px; }",
    "flat-rotate": ".text { padding-top:150px; } .wrap { left:150px; top:780px; } .phone { width:1100px; }",
    "flags-many": ".text { padding-top:150px; } .grid { grid-template-columns:repeat(7,140px); gap:30px 30px; margin-top:110px; }"
                  " .grid div { width:140px; height:140px; font-size:88px; }",
}


def render(locale, duo=False):
    out_dir = OUT / locale
    out_dir.mkdir(parents=True, exist_ok=True)
    prefix, raw, w, h_px = ("duo-", RAW / "duo", DW, DH) if duo else ("", RAW, W, H)
    for old in out_dir.glob(f"{prefix}0*.png"):
        old.unlink()
    for i, (src, layout, k) in enumerate(SLIDES, start=1):
        h, s = COPY[locale][k]
        text = TEXT.format(h=h, s=s)
        if layout == "flags":
            layout = "flags-many"
            body = text + '<div class="grid">' + "".join(f"<div>{f}</div>" for f in ALL_FLAGS) + "</div>"
            name = "countries"
        else:
            img = raw / locale / src
            if not img.exists():
                sys.exit(f"원본 없음: {img} — scripts/take_screenshots.sh 먼저")
            phone = PHONE.format(img=img.as_uri())
            body = phone + text if layout == "text-bottom" else text + phone
            name = src[3:-4]
        css = BASE_CSS + LAYOUTS[layout] + (DUO_CSS + DUO_LAYOUTS[layout] if duo else "")
        if locale in RTL and not duo:
            css += RTL_LAYOUTS.get(layout, "")
        shoot(page(locale, css, body), out_dir / f"{prefix}{i:02d}-{name}.png", w, h_px)


if __name__ == "__main__":
    args = sys.argv[1:]
    ipad, duo = "--ipad" in args, "--duo" in args
    locales = [a for a in args if not a.startswith("--")] or list(COPY)
    for loc in locales:
        render_ipad(loc) if ipad else render(loc, duo=duo)
