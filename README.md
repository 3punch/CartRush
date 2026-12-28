# Cart Rush

A first-person **1v1 "fill your shopping cart"** game-jam game built with **Godot 4.8** (Forward+ / Vulkan).

- **AI in the game:** before the round each player names 3 products; a **local LLM** (`qwen3.5:4b` via Ollama, no internet or API key needed) invents each product — brand, package shape, colour, realistic price & cart volume, slogan — and stocks it on the "New Arrivals" island. An offline template generator takes over if Ollama isn't running.
- **Gameplay:** 90-second round, 48 L cart, highest cart value wins. Each AI product exists only once, so both players race for the best value-density items ($/L). A greedy bot rival is included for solo play.
- **Brand advertising:** the whole store, banners, cart, HUD and results screen are skinned from a single `brands/*.json` file — switch between **TWIK** (fake sneaker brand, two ticks) and **VOLT** live from the title screen or Settings, or drop in your own brand file.
- **Online (bonus):** LAN 1v1 with host-authoritative item validation, pose sync and mirrored results.
- **VR-ready:** architecture designed for conversion + experimental OpenXR path (`-- --xr`, untested on headset).

> 📖 Full documentation is in Persian below. **Quick start:** download `CartRush.exe` from the [Releases](../../releases) page, or open `project/` with Godot 4.8 (`Play Cart Rush.bat` runs the local build).
> **Controls:** `WASD` move · `Shift` sprint · `Space` jump · `E` / `LMB` grab · `Q` drop last (solo) · `Esc` release mouse.

## Screenshots

| | |
|---|---|
| ![Store](shots/04_store_spawn.png) | ![Island](shots/05_island_prompt.png) |
| ![Bakery stand](shots/10_bakery_stand.png) | ![Shelf](shots/07_shelf_prompt.png) |
| ![Title](shots/01_title.png) | ![Results](shots/09_results.png) |

---

## Cart Rush — بازی اول‌شخص ۱v۱ «سبد خریدت رو پر کن» با AI لوکال و برندینگ قابل‌سوییچ

ساخته‌شده برای گیم‌جم، با **Godot 4.8** (بدون نیاز به نصب؛ پرتابل در `tools/godot`).
شخصیت‌ها، قفسه‌ها، محصولات و کل فروشگاه به‌صورت پروسیجرال با کد ساخته می‌شن — هیچ فایل مدل خارجی یا Blender لازم نیست.

## اجرا

| راه | فایل |
|---|---|
| بازی نهایی (exe مستقل، ~۱۰۵ مگ) | `build/CartRush.exe` یا دابل‌کلیک روی `Play Cart Rush.bat` |
| اجرا از سورس | `Play from source.bat` (یا `tools\godot\Godot_v4.8-stable_win64.exe --path project`) |
| باز کردن پروژه در ادیتور Godot | `Open in Godot Editor.bat` (یا `... --path project -e`) |

## کنترل‌ها

- `WASD` / کلیدهای جهت: حرکت · `Shift`: دویدن · `Space`: پرش
- `E` یا کلیک چپ: برداشتن محصولی که نشانگر روی آن است
- `Q`: درآوردن آخرین آیتم از سبد (فقط در حالت تک‌نفره)
- `Esc`: آزاد/گرفتن ماوس · کلیک: گرفتن دوباره ماوس

## جریان بازی

1. **صفحه عنوان:** `PLAY vs BOT` / `HOST 1v1 (LAN)` / `JOIN 1v1 (LAN)` / `SETTINGS` — و دکمه `SPONSOR: TWIK ▸ switch brand` برای عوض کردن زندهٔ برند.
2. **مرحلهٔ ۱ — نام‌گذاری ۳ محصول:** ۳ محصول دلخواه تایپ کن (یا از چیپس‌های پیشنهادی بزن). رقیب هم ۳ محصول دارد.
3. **تولید با AI:** مدل لوکال `qwen3.5:4b` (روی Ollama) برای هر ۶ محصول اسم، برند، شکل بسته، رنگ، قیمت دلاری، حجم لیتری و شعار می‌سازد؛ محصولات روی جزیرهٔ **NEW ARRIVALS** وسط فروشگاه با حلقهٔ رنگی (لیمویی = مال تو، نارنجی = مال رقیب) و برچسب قیمت ظاهر می‌شن. از هر محصول فقط **یک نسخه** هست.
4. **راند ۹۰ ثانیه‌ای:** با سبد ۴۸ لیتری، گران‌ترین ترکیب اجناس را جمع کن. هر آیتم حجم می‌گیرد؛ اگر جا نشد پیام «Cart full» می‌آید. قفسه‌ها هم ۲۸ نوع جنس عادی با قیمت/حجم واقعی دارند (از هندوانهٔ ۶ لیتری ۶ دلاری تا زعفران ۰.۰۵ لیتری ۱۲ دلاری).
5. **پایان:** برنده = ارزش کل سبد بیشتر. صفحهٔ نتیجه ریز اقلام دو سبد را با قیمت، حجم و چگالی ($/L) نشان می‌دهد + پنل تبلیغ اسپانسر.

## AI لوکال (Ollama)

- پیش‌فرض: `http://127.0.0.1:11434` با مدل `qwen3.5:4b` (حالت `think: false`، خروجی JSON اسکیمادار، `keep_alive`).
- در صفحهٔ عنوان مدل warm-up می‌شود تا تولید بعد از فرم محصولات سریع باشد (تولید گرم: ~۱۱ ثانیه برای ۶ محصول، ~۵۸ توکن بر ثانیه روی RTX 4060).
- خروجی اعتبارسنجی و اصلاح می‌شود: کلمپ قیمت (۰.۵ تا ۵۰۰۰ دلار) و حجم (۰.۰۵ تا ۳۰ لیتر)، اصلاح شکل بسته با نگاشت کلیدواژه (مثلاً «هندوانه» همیشه میوه می‌شود، نه قوطی!).
- اگر Ollama در دسترس نبود یا مدل نبود، **مولد آفلاین قالبی** با قیمت/حجم واقع‌گرایانه جایگزین می‌شود؛ بازی هیچ‌وقت لنگ نمی‌زند.
- در `SETTINGS` می‌شود Provider (Ollama / Offline)، آدرس و نام مدل را عوض و اتصال را تست کرد.
- API سازگار با OpenAI هم در `user://settings.cfg` پشتیبانی می‌شود (`provider=openai`، `openai_base`، `openai_key`، `openai_model`).

> نکتهٔ این سیستم: متغیر `OLLAMA_MODELS` به `D:\ollama_models\models` اصلاح شد تا سرور Ollama مدل‌های موجود در آن پوشه را ببیند.

## قابلیت تبلیغ برند

- برند فعال از `project/brands/<id>.json` خوانده می‌شود: `brand_name`, `tagline`, `store_name`, رنگ‌ها (`color_primary/secondary/bg/panel`), `logo` (`two_ticks` یا `bolt`), `ad_line`.
- این مقادیر همه‌جا اعمال می‌شوند: دیوار و بیلبوردهای فروشگاه، نوارهای قفسه، لوگوی سبد خرید، HUD («Sponsored by …»)، صفحهٔ نتیجه (پنل AD SLOT) و کل تم UI.
- دو برند نمونه: **TWIK** (کفش، لوگوی دو تیک) و **VOLT** (نوشیدنی انرژی‌زا) — با دکمهٔ صفحهٔ عنوان یا Settings زنده سوییچ می‌شوند.
- افزودن برند جدید: یک فایل JSON با همان کلیدها در `project/brands/` بگذار (یا `-- --brand=mybrand` را اجرا کن) — بدون تغییر کد.
- لوگوها SVG هستند که در زمان اجرا از رنگ‌های برند ساخته و رستر می‌شوند (`Brand.logo_texture`).

## آنلاین ۱v۱ (LAN / IP مستقیم — امتیاز اضافه)

- **میزبان:** `HOST 1v1 (LAN)` → آدرس IP و پورت 7777 در صفحهٔ محصولات نمایش داده می‌شود؛ منتظر اتصال حریف بمان.
- **مهمان:** `JOIN 1v1 (LAN)` → IP میزبان را وارد کن (همان Wi-Fi: IP نمایش‌داده‌شده روی صفحهٔ میزبان؛ تست روی یک سیستم: `127.0.0.1`).
- تست روی یک سیستم: دو پنجره از بازی باز کن؛ یکی Host، دیگری Join با `127.0.0.1`.
- میزبان مرجع است: تولید محصولات با AI روی سیستم میزبان انجام می‌شود، برداشتن اجناس اعتبارسنجی می‌شود (رقابت هم‌زمان روی یک جنس: اولی برنده، دومی پیام «Too late» می‌گیرد)، امتیاز سبد حریف با RPC همگام می‌شود، حرکت بازیکن حریف با ۱۵ هرتز اینترپولیت می‌شود و پایان راند از سمت میزبان اعلام می‌شود.
- در حالت آنلاین `Q` (درآوردن آیتم) غیرفعال است.
- محدودیت: برای اینترنت باز (خارج از LAN) باید پورت 7777 روی روتر فوروارد شود یا از VPN/Hamachi استفاده شود؛ سرور واسط (relay) ندارد. در اولین اجرا ویندوز ممکن است اجازهٔ فایروال بخواهد → Allow.

## وضعیت VR (قابل تبدیل — نه اجرای فعلی)

- معماری از اول VRپسند است: دوربین اول‌شخص بدون تکان اجباری، همهٔ ورودی‌ها از InputMap، UI متنی/دنیایی، سبد به‌صورت شیء سه‌بعدی در دنیا، منطق برداشتن مستقل از ماوس (ری‌کست از دوربین + `_try_grab()`).
- مسیر آزمایشی: OpenXR را در `Project Settings > XR > OpenXR > Enabled` روشن کن و بازی را با `-- --xr` اجرا کن. `Player._setup_xr_if_requested()` یک `XROrigin3D` + `XRCamera3D` + دو `XRController3D` می‌سازد، سبد را جلوی دوربین XR می‌برد و تریگر/primary کنترلرها را به همان `_try_grab()` وصل می‌کند. حرکت فعلاً با WASD است؛ برای VR کامل باید لوکوموشن (teleport/thumbstick) و اسنپ‌ترن اضافه شود.
- **صادقانه:** این مسیر روی هدست واقعی تست نشده (هدست در دسترس نبود). روی دسکتاپ بدون `--xr` هیچ تغییری در رفتار بازی نیست.

## گرافیک و دارایی‌ها (Asset های آماده + رندر Forward+)

- **رندر:** موتور روی **Forward+ (Vulkan)**؛ تون‌مپ ACES، Glow/Bloom، SSAO، بازتاب صفحه‌ای (SSR) روی کف، مه حجمی ملایم، سایه‌های منتخب (دو نور سقف + اسپات‌لایت جزیره)، MSAA 2x + FXAA، دی‌بندینگ، فیلتر انیزوتروپیک.
- **تکسچرهای PBR (CC0 — Poly Haven):** کاشی کف `interior_tiles` (براق + SSR)، دیوار `white_plaster_02`، چوب `wood_table_001` برای تخته قفسه‌ها و کانترها. همه با triplanar جهانی و بستهٔ diffuse/normal/arm.
- **HDRI (CC0 — Poly Haven):** `empty_warehouse_01` (۱k) برای نور محیطی و رفلکشن‌ها.
- **مدل‌های آمادهٔ سه‌بعدی (CC0 — Poly Haven):** ۱۶ مدل غذای واقعی برای قفسه‌ها: موز، سیب، انار، کیوی، لیمو، آووکادو، گلابی آسیایی، کروسان، نان برگر، کیک هویج، کیک شکلاتی، سیب‌زمینی شیرین، پیاز، کنسرو، جیرهٔ غذایی و … (در `Catalog.FILLER` با کلید `model` و `model_h` ثبت شده‌اند؛ `ProductFactory` خودش مدل را instantiate و بر اساس AABB روی قفسه اندازه/تراز می‌کند). محصولات ساختهٔ AI همان مدل‌های پروسیجرال با برچسب برند هستند.
- **فونت‌ها (OFL — Google Fonts):** `Bungee` برای تیترها/تایمر و `Poppins` به‌عنوان فونت پایهٔ UI (`ThemeDB.fallback_font`).
- **دکور فروشگاه:** بیلبوردهای برند روی دیوارها، بنرهای آویزان دوطرفه، پلاک لوگو روی انتهای قفسه‌ها، لوگوی بزرگ روی کف، دو کانتر صندوق با نوار نقاله و صفحهٔ درخشان، طاق ورودی، نوارهای قیمت روی لبهٔ قفسه‌ها و نوارهای برند درخشان زیر سقف.
- **نقشهٔ فروشگاه (نسخهٔ خفن):**
  - دو **نورگیر سقفی (skylight)** با اسپات‌لایت سایه‌دار و ستون نور توی مه حجمی + داکت‌های فلزی و تیرهای سقف.
  - **حلقهٔ تراس (truss)** بالای جزیرهٔ New Arrivals با ۶ لامپ درخشان و اسپات‌لایت مرکزی.
  - **ستون‌های برند** (۴ عدد، لیمویی براق با پلاک لوگو در ۴ طرف و کلید برق‌رسانا) در دو طرف فروشگاه.
  - **استندهای FRESH PRODUCE و FRESH BAKERY** روی پالت چوبی با دو جعبهٔ پلاستیکی آماده و میوه/شیرینی واقعی روی آن‌ها + تابلو شناور.
  - **گیاهان گلدانی** (۴ گلدان)، **تخته‌سیاه ایستاده (A-frame)**، **تابلوی زمین خیس**، **چرخ‌دستی کافه (Coffee Cart)** گوشهٔ راست، **صندوق فروش واقعی (Cash Register)** روی کانترها، **چراغ‌های آویز صنعتی** بالای کانترها، جعبه‌های کارتنی و سبد حصیری.
  - **گرافیک کف:** حلقه‌های نئونی دور جزیره، شورون‌های راهنما روی فرش قرمز، دو لوگوی بزرگ برند روی کف.
  - ۱۳ مدل دکوری جدید Poly Haven (CC0): `CashRegister_01`, `potted_plant_01/02/04`, `plastic_crate_01/02`, `cardboard_box_01`, `WetFloorSign_01`, `standing_chalkboard_01`, `wicker_basket_01`, `CoffeeCart_01`, `hanging_industrial_lamp`, `planter_box_01`.
- فایل‌ها در `project/assets/` (textures, hdri, models, fonts) — همه داخل exe جاسازی می‌شوند.
- اگر سیستمی Vulkan نداشت: در `project.godot` مقدار `renderer/rendering_method` را به `gl_compatibility` برگردان (بازی کار می‌کند ولی SSR/SSAO/glow/مه حذف می‌شوند).

## ساختار پروژه

```
project/
  project.godot (Forward+)، icon.svg، export_presets.cfg
  brands/twik.json، volt.json
  assets/    textures/{floor,wall,wood,ceiling} · hdri/store.hdr · models/*.gltf · fonts/*.ttf
  autoload/  brand.gd (برند + لوگوی SVG) · ai_client.gd (Ollama/OpenAI/آفلاین) · game_state.gd (State + InputMap) · net.gd (ENet + RPCها)
  scripts/   main.gd (روتر صفحه‌ها + منطق راند/LAN) · store.gd (ساخت فروشگاه، نورپردازی و آیتم‌ها) · product_factory.gd (مدل‌های پروسیجرال + مدل‌های آماده)
             player.gd (کنترلر اول‌شخص + سبد) · bot.gd (رقیب AI) · hud.gd · remote_avatar.gd · remote_cart.gd
             ui_kit.gd · title_screen.gd · product_call.gd · join_screen.gd · results_screen.gd · settings_screen.gd
  tests/     smoke.gd/.tscn (تست هسته) · shot.gd/.tscn (اسکرین‌شات) 
docs/GAME_DESIGN.md   سند طراحی و وضعیت
shots/                اسکرین‌شات‌های گرفته‌شده از بازی واقعی
tools/                Godot 4.8 پرتابل، test_llm.py (بنچمارک مدل)، fetch_assets.py (دانلود assetها)، export_templates.tpz
build/CartRush.exe    خروجی ویندوز (تک‌فایل، pck و assetها داخلی، ~۲۲۸ مگ)
```

## تست و خروجی گرفتن

```bash
# تست هسته (AI آفلاین، شبیه‌سازی راند، ربات، Ollama واقعی) — headless
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path project res://tests/smoke.tscn

# اسکرین‌شات‌ها → shots/ (پنجره باز می‌شود)
tools/godot/Godot_v4.8-stable_win64_console.exe --path project res://tests/shot.tscn

# تست خودکار کل جریان بازی (بدون پنجره) — solo
build/CartRush.exe --headless -- --autobot --offline --roundtime=8 --autoquit

# تست خودکار LAN (دو ترمینال)
build/CartRush.exe --headless -- --autohost --offline --roundtime=8 --autoquit
build/CartRush.exe --headless -- --autoclient=127.0.0.1 --offline --roundtime=8 --autoquit

# خروجی گرفتن مجدد
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path project --export-release "Windows Desktop" ../build/CartRush.exe
```

## اعتبار asset ها

- Poly Haven (polyhaven.com) — تکسچرها، HDRI و مدل‌های غذا، لایسنس CC0.
- Google Fonts — Bungee و Poppins، لایسنس SIL OFL.
- بقیهٔ مدل‌ها (کفش، قوطی، بطری، جعبه‌ها، فروشگاه، سبد، کاراکترها، لوگوها) پروسیجرال و ساختهٔ کد خود پروژه‌اند.

## محدودیت‌های شناخته‌شده / ایده‌های بعدی

- خروجی exe به‌خاطر assetها از ۱۰۵ به ~۲۲۸ مگ رسید.
- رندر پیش‌فرض Forward+ (Vulkan) است؛ روی سیستم‌های خیلی قدیمی بدون Vulkan باید به gl_compatibility برگردی (جزئیات بالا).
- در حالت آنلاین `Q` غیرفعال است و اگر بازیکن حریف قطع شود راند بدون نتیجه تمام می‌شود.
- VR فقط در سطح معماری + اسکریپت آزمایشی است و روی هدست تست نشده.
- تولید AI یک درخواست ۶ محصولی است (~۱۱ ثانیه گرم)؛ برای سریع‌تر شدن می‌شود شعارها را کوتاه‌تر کرد یا خروجی را استریم کرد.
- ایده‌ها: راند چندنفره، لیگ/امتیاز، برندهای چندگانه هم‌زمان (اسپانسر جزیرهٔ New Arrivals)، محصولات با تصویر AI، لوکوموشن VR و اسنپ‌ترن.
