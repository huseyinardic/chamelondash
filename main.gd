extends Node2D

@onready var chameleon: ChameleonBody = $Chameleon
@onready var gates_container: Node2D = $Gates
@onready var score_label: Label = $UI/ScoreLabel
@onready var tutorial_label: Label = $UI/TutorialLabel
@onready var vignette: TextureRect = $UI/Vignette
@onready var music_player: AudioStreamPlayer = $MusicPlayer
@onready var pause_button: Button = $UI/PauseButton
@onready var pause_panel: Control = $UI/PausePanel
@onready var sound_button: Button = $UI/StartPanel/SettingsRow/SoundButton
@onready var vibe_button: Button = $UI/StartPanel/SettingsRow/VibeButton
@onready var music_button: Button = $UI/StartPanel/SettingsRow/MusicButton
@onready var settings_row: HBoxContainer = $UI/StartPanel/SettingsRow
@onready var dim_overlay: ColorRect = $UI/DimOverlay
@onready var final_score_label: Label = $UI/ResultsPanel/Top/FinalScoreLabel
@onready var high_score_label: Label = $UI/ResultsPanel/Top/HighScoreLabel
@onready var pass_sound: AudioStreamPlayer = $PassSound
@onready var game_over_sound: AudioStreamPlayer = $GameOverSound
@onready var share_node: Share = $Share
const REVIEW_MIN_GAMES := 5   # değerlendirme penceresi en erken bu kadar oyundan sonra (yeni rekorda)
var _review: ReviewPrompt
var _promo_card: CrossPromo    # oyun sonu çapraz tanıtım kartı (varsa)
var reminders: Reminders       # günlük ödül hatırlatması (yerel bildirim)
@onready var share_button: Button = $UI/ResultsPanel/IconRow/ShareButton
@onready var streak_label: Label = $UI/ResultsPanel/Middle/StreakLabel
# oyun sonu — 1. aşama: devam teklifi
@onready var continue_panel: Control = $UI/ContinuePanel
@onready var continue_score_label: Label = $UI/ContinuePanel/Box/ContinueScoreLabel
@onready var countdown_ring: CountdownRing = $UI/ContinuePanel/Box/Countdown
@onready var countdown_number: Label = $UI/ContinuePanel/Box/Countdown/Number
@onready var continue_button: Button = $UI/ContinuePanel/Box/ContinueButton
@onready var no_thanks_button: Button = $UI/ContinuePanel/Box/NoThanksButton
# oyun sonu — 2. aşama: sonuç
@onready var results_panel: Control = $UI/ResultsPanel
@onready var results_top: VBoxContainer = $UI/ResultsPanel/Top
@onready var results_middle: VBoxContainer = $UI/ResultsPanel/Middle
@onready var best_badge: PanelContainer = $UI/ResultsPanel/Top/BestBadge
@onready var unlock_card: PanelContainer = $UI/ResultsPanel/Middle/UnlockCard
@onready var unlock_label: Label = $UI/ResultsPanel/Middle/UnlockCard/Row/UnlockLabel
@onready var unlock_swatch: Control = $UI/ResultsPanel/Middle/UnlockCard/Row/UnlockSwatch
@onready var retry_label: Label = $UI/ResultsPanel/RetryLabel
@onready var icon_row: HBoxContainer = $UI/ResultsPanel/IconRow
@onready var home_button: Button = $UI/ResultsPanel/IconRow/HomeButton
@onready var results_themes_button: Button = $UI/ResultsPanel/IconRow/ThemesButton
@onready var unlock_neon_button: Button = $UI/ThemesPanel/Box/UnlockNeonButton
@onready var start_panel: Control = $UI/StartPanel
@onready var header: VBoxContainer = $UI/StartPanel/Header
@onready var best_score_label: Label = $UI/StartPanel/Header/BestScoreLabel
@onready var streak_display_label: Label = $UI/StartPanel/Header/StreakDisplayLabel
@onready var tap_label: Label = $UI/StartPanel/TapLabel
@onready var themes_button: Button = $UI/StartPanel/ThemesButton
@onready var menu_rings: MenuRings = $UI/StartPanel/Rings
@onready var menu_chameleon: ChameleonBody = $UI/MenuChameleon
@onready var themes_panel: Control = $UI/ThemesPanel
@onready var themes_done_button: Button = $UI/ThemesPanel/Box/DoneButton
@onready var theme_swatches: Array[Button] = [
	$UI/ThemesPanel/Box/ThemeRow/ThemeBox0/ThemeSwatch0,
	$UI/ThemesPanel/Box/ThemeRow/ThemeBox1/ThemeSwatch1,
	$UI/ThemesPanel/Box/ThemeRow/ThemeBox2/ThemeSwatch2
]

var game_started = false

var theme_palettes = [
	# Classic - kirmizi / kehribar / mavi / zumrut
	[Color(0.910, 0.267, 0.263), Color(0.878, 0.659, 0.118), Color(0.235, 0.596, 0.925), Color(0.196, 0.804, 0.505)],
	# Sunset - koz kirmizisi / gun batimi turuncusu / camgobegi / menekse
	[Color(0.925, 0.259, 0.298), Color(0.980, 0.545, 0.145), Color(0.149, 0.776, 0.706), Color(0.639, 0.373, 0.816)],
	# Neon - magenta / camgobegi / lime / elektrik moru
	[Color(0.965, 0.157, 0.573), Color(0.133, 0.780, 0.780), Color(0.541, 0.831, 0.149), Color(0.612, 0.353, 0.988)],
]
var theme_names = ["Classic", "Sunset", "Neon"]

var colors: Array
var current_color_index = 0

var scroll_speed = 220.0
var min_gate_spacing = 380.0
var max_gate_spacing = 650.0
var gate_spawn_count = 0
var big_breath_interval = 10
var gate_thickness = 30.0
var chameleon_y_position = 0.0
var next_gate_y = -300.0
# adil kapı rengi: bir önceki kapıdan bu kapıya kalan sürede yetişilemeyecek
# kadar dokunuş isteyen renk seçilmez (bkz. _pick_gate_color)
const TAP_REACTION_SEC := 0.45   # kapıyı geçtikten sonra yeniden odaklanma payı
const TAP_INTERVAL_SEC := 0.2    # sayarak yapılan ardışık iki dokunuş arası
# Dokunuş merdiveni: renkler sabit sırayla döner, 2-3 dokunuşluk kapı yeni oyuncuyu
# saydırır — ilk saniyelerde ölümün asıl sebebi buydu (Brezilya testi: oyunların %86'sı
# 10'dan önce bitti). Kapının isteyebileceği en fazla dokunuş skorla artar:
# [1 dokunuşun bittiği skor, 2 dokunuşun bittiği skor]; sonrası serbest.
# Yeni oyuncu yardımı (merdiven + geç dokunuş toleransı) ilk HELP_FULL_GAMES oyunda tam, sonra
# HELP_END_GAMES'e kadar yavaşça azalır. Eskiden 5. oyunda birden kalkıyordu: BigQuery (2-11 Kasım)
# 0-4. oyunlarda 10+ skor ~%45, 6-11. oyunlarda ~%20; bırakma 5. oyunda sıçrıyordu. GA4 (Ekim,
# ~900 kişi): oyuncu başına ömür boyu ~5 oyun. Uçurumu 15'e taşımamak için kademeli.
const HELP_FULL_GAMES := 5
const HELP_END_GAMES := 15
const TAP_LADDER_NEW := [15, 30]
const TAP_LADDER := [8, 20]
const LADDER_SAME_WEIGHT := 0.5           # tek dokunuş evresinde bedava (aynı renk) kapı daha seyrek
const SCORE_GOALS := [10, 25, 50]         # sonuç ekranında kademeli hedef (rekor bunların altındaysa)
var _prev_gate_color := 0
var color_wheel: ColorWheel
# ateş böceği ekonomisi / Wardrobe (kodla kurulur: _build_economy_ui)
const NEW_BEST_FIREFLY_BONUS := 10
var costume_shop: CostumeShop
var _tab_costumes: Button
var _tab_themes: Button
var _fly_counter: HBoxContainer
var _fly_counter_label: Label
var _wardrobe_badge: Control
var _fly_row: HBoxContainer
var _fly_label: Label
var _x2_button: Button
var _goal_label: Label
var _santa_new := false          # bu oyunun sonunda Noel Baba şapkası açıldı: sonuçta duyurulur
var _theme_req: Array[Label] = []    # kilitli temanın altındaki kısa koşul ("Reach 75")
var _theme_hint: Label               # kilitli temaya dokununca beliren uzun açıklama
var _theme_hint_tween: Tween
var _milestone_box: VBoxContainer    # 50/100/150... kutlaması ("50!" + "Speed up!")
var _milestone_num: Label
var _milestone_sub: Label
var _milestone_flash: ColorRect
var _milestone_tween: Tween
var _run_fireflies := 0
var daily_panel: DailyRewardPanel
var _x2_claimed := false
var backdrop: JungleBackdrop

var score = 0
var game_over = false

# --- AdMob reklam birimi ID'leri ---
const INTERSTITIAL_ID_ANDROID := "ca-app-pub-4752797500144210/7742107229"      # gerçek (production)
const INTERSTITIAL_ID_ANDROID_TEST := "ca-app-pub-3940256099942544/1033173712"  # Google resmi test
const INTERSTITIAL_ID_IOS_TEST := "ca-app-pub-3940256099942544/4411468910"
const REWARDED_ID_ANDROID := "ca-app-pub-4752797500144210/9834321044"          # gerçek (production)
const REWARDED_ID_ANDROID_TEST := "ca-app-pub-3940256099942544/5224354917"      # Google resmi test
const REWARDED_ID_IOS_TEST := "ca-app-pub-3940256099942544/1712485313"

# --- geçiş reklamı sıklık kuralları ---
const AD_FREE_GAMES := 3          # ilk 3 oyun reklamsız
const AD_MIN_GAMES_GAP := 3       # en az bu kadar ölümde bir reklam
const AD_MIN_MSEC_GAP := 60000    # ve son reklamdan en az 60 sn sonra

var interstitial_ad: InterstitialAd
var interstitial_ad_load_callback := InterstitialAdLoadCallback.new()
var full_screen_callback := FullScreenContentCallback.new()
var rewarded_ad: RewardedAd
var rewarded_ad_load_callback := RewardedAdLoadCallback.new()
var _rewarded_purpose := ""          # "revive" | "unlock_neon"
var _rewarded_reward_earned := false
var _rewarded_dismissed := false
var _reward_deadline := 0            # dismiss sonrası ödülü bekleme son anı (ms)
var _rewarded_active := false        # ödüllü reklam gösteriliyor / çözülmeyi bekliyor
var _rewarded_shown_msec := 0       # reklamın ekrana geldiği an
const REWARD_ASSUME_MS := 15000    # bu kadar süre izlendiyse callback gelmese de ödül ver
const SUNSET_UNLOCK_SCORE := 75     # tek koşuda bu skora ulaşınca Sunset teması açılır
const SUNSET_NEAR_MISS := 25        # sonuçta "az kaldı" yazısı bu kadar yaklaşınca çıkar (50-74)
const SPEED_RAMP1_TOP := 480.0      # hızlı rampanın tavanı (skor 44); üstünde kapı aralığı açılır
const MILESTONE_EVERY := 50         # 50, 100, 150...: büyük kutlama + zemin bir kademe canlanır
const SQUEEZE_FROM := 44            # bu skordan sonra kapılar arası süre daralmaya başlar
const SQUEEZE_TO := 200.0           # ...ve burada tabana iner
const TIME_SQUEEZE := 0.25          # tabanda süre %25 kısa (1,07 sn -> ~0,80 sn)
const LATE_BREATH_FROM := 100       # bundan sonra geniş "nefes arası" daha seyrek
const LATE_BREATH_INTERVAL := 15
const FAIR_MARGIN := 0.92           # renk seçici kapılar arası süreyi %8 eksik varsayar (güvenli taraf)
const SAME_COLOR_WEIGHT_LATE := 0.4 # 44'ten sonra "aynı renk" kapının seçilme ağırlığı (diğerleri 1)
var _used_revive_this_run := false
var waiting_for_ad = false
var _ads_initialized := false
var _pending_restart := false
var _ad_showing := false
var last_spawned_gate: ColorRect = null
var can_restart = false

# yanlış renkli bariyer için senkron "coyote" bekleme penceresi (await yok)
var _pending_gate: ColorRect = null
var _pending_deadline := 0
const COYOTE_MS := 90
const COYOTE_MS_NEW := 160        # ilk oyunlarda geç dokunuşa daha geniş tolerans (görünmez yardım)

# revive sonrası kısa dokunulmazlık
var _revive_grace_until := 0

var _swatches_connected := false

# --- juice / oyun hissi ---
var _shake := 0.0
var _idle_t := 0.0
var _cham_home := Vector2.ZERO
var _death_flash: ColorRect = null

# --- başlangıç ekranı (menü) ---
const MENU_CHAM_SCALE := 1.5
const MENU_COLOR_INTERVAL := 1.2   # menüdeki bukalemunun renk değiştirme aralığı (sn)
# Menü bukalemunu ikondaki gibi yeşil tonla başlar (tema başına palet sırası:
# Classic zümrüt, Sunset camgöbeği, Neon lime). Oyun yine colors[0] ile başlar.
const MENU_START_COLOR := [3, 2, 2]
var _menu_center := Vector2.ZERO
var _menu_t := 0.0
var _menu_color_t := 0.0
var _menu_color_index := 0
var _starting := false             # menüden oyuna geçiş animasyonu sürüyor

# --- oyun sonu ekranı ---
const CONTINUE_SECONDS := 5.0
const CONTINUE_MIN_GAMES := 5     # ilk 5 ölümde "reklam izle, devam et" yok (doğrudan sonuç + tekrar oyna)
const CONTINUE_MIN_SCORE := 10    # düşük skorlu koşuda da teklif yok
var _go_stage := ""                 # "" | "continue" | "results"
var _continue_left := 0.0
var _continue_ad_pending := false   # "Continue"a basıldı, ödüllü reklamın çözülmesi bekleniyor
var _run_start_best := 0            # bu koşu başlarken kayıtlı en iyi skor ("New best" karşılaştırması)
var _newly_unlocked := -1
var _results_gen := 0
var _run_start_msec := 0            # analitik: koşu süresi (revive dahil)

# --- ilk oyun öğreticisi ---
# 1. kapı bukalemunla aynı renk, sonra birer dokunuş, 4.'sü iki dokunuş ("Tap twice!"), son birer
const TUTORIAL_GATES := [0, 1, 2, 0, 1]
const TUTORIAL_FREEZE_GAP := 240.0     # renk tutmazsa kapı bukalemunun bu kadar üstünde bekler
var _tutorial_active := false
var _tutorial_spawned := 0
var _tutorial_passed := 0
var _tutorial_msg_until := 0           # "Nice! Keep going" mesajının kalkacağı an (ms)

func _ready():
	colors = theme_palettes[GameState.active_theme]
	var screen_size = get_viewport_rect().size
	share_button.pressed.connect(_on_share_pressed)
	_review = ReviewPrompt.new()
	add_child(_review)
	interstitial_ad_load_callback.on_ad_failed_to_load = _on_interstitial_failed
	interstitial_ad_load_callback.on_ad_loaded = _on_interstitial_loaded
	full_screen_callback.on_ad_dismissed_full_screen_content = _on_ad_dismissed
	full_screen_callback.on_ad_showed_full_screen_content = _on_ad_shown
	full_screen_callback.on_ad_failed_to_show_full_screen_content = _on_ad_failed_to_show
	rewarded_ad_load_callback.on_ad_loaded = _on_rewarded_loaded
	rewarded_ad_load_callback.on_ad_failed_to_load = _on_rewarded_failed
	continue_button.pressed.connect(_on_continue_pressed)
	no_thanks_button.pressed.connect(_show_results)
	home_button.pressed.connect(_on_home_pressed)
	results_themes_button.pressed.connect(_open_themes)
	unlock_neon_button.pressed.connect(_on_unlock_neon_pressed)
	_setup_ads()

	_build_economy_ui()
	for b: Button in [continue_button, _x2_button, unlock_neon_button]:
		_add_ad_icon(b)
	_apply_safe_area()

	dim_overlay.visible = false
	continue_panel.visible = false
	results_panel.visible = false
	chameleon.position = Vector2(screen_size.x / 2.0, screen_size.y * 0.75)
	chameleon_y_position = chameleon.position.y
	_cham_home = chameleon.position
	backdrop = JungleBackdrop.new()
	backdrop.name = "JungleBackdrop"
	backdrop.glow_target = _cham_home
	add_child(backdrop)
	move_child(backdrop, $BackgroundGradient.get_index() + 1)
	backdrop.bg_gradient = $BackgroundGradient.gradient
	backdrop.dim_rects = [$UI/StartPanel/DimBackground, dim_overlay, $UI/ThemesPanel/Dim, $UI/PausePanel/Dim, daily_panel.dim]
	backdrop.set_theme(GameState.active_theme, false)
	_apply_costumes()
	color_wheel = ColorWheel.new()
	color_wheel.name = "ColorWheel"
	add_child(color_wheel)
	move_child(color_wheel, chameleon.get_index())   # bukalemunun ve kapıların altında
	update_chameleon_color(colors[current_color_index], false)

	_death_flash = ColorRect.new()
	_death_flash.name = "DeathFlash"
	_death_flash.color = Color(0.92, 0.12, 0.12, 0.0)
	_death_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(_death_flash)
	$UI.move_child(_death_flash, dim_overlay.get_index() + 1)

	start_panel.gui_input.connect(_on_start_panel_input)
	themes_button.pressed.connect(_open_themes)
	themes_done_button.pressed.connect(_close_themes)
	themes_panel.gui_input.connect(_on_themes_panel_input)
	get_viewport().size_changed.connect(_layout_menu)
	_start_tap_pulse(tap_label)
	_start_tap_pulse(retry_label)
	_start_tap_pulse(tutorial_label)

	sound_button.pressed.connect(_on_sound_toggled)
	vibe_button.pressed.connect(_on_vibe_toggled)
	music_button.pressed.connect(_on_music_toggled)
	pause_button.pressed.connect(_on_pause_pressed)
	pause_panel.get_node("Box/ResumeButton").pressed.connect(_on_resume_pressed)
	pause_panel.get_node("Box/MenuButton").pressed.connect(_on_pause_menu_pressed)
	_refresh_settings_ui()
	if music_player.stream:
		music_player.stream.loop = true
	_apply_music()

	_show_menu()

func spawn_gate(y_pos: float):
	var gate = ColorRect.new()
	var screen_width = get_viewport_rect().size.x
	gate.size = Vector2(screen_width, gate_thickness)
	gate.position = Vector2(0, y_pos)
	var gate_color_index := _pick_gate_color(y_pos)
	var is_tutorial_gate := _tutorial_active and _tutorial_spawned < TUTORIAL_GATES.size()
	if is_tutorial_gate:
		gate_color_index = TUTORIAL_GATES[_tutorial_spawned] % colors.size()
		_tutorial_spawned += 1
	gate.color = colors[gate_color_index]
	gate.set_meta("color_index", gate_color_index)
	gate.set_meta("passed", false)
	gate.set_meta("tutorial", is_tutorial_gate)
	_prev_gate_color = gate_color_index
	gates_container.add_child(gate)

	var highlight = ColorRect.new()
	highlight.size = Vector2(gate.size.x, 6)
	highlight.position = Vector2(0, 0)
	highlight.color = Color(1, 1, 1, 0.3)
	gate.add_child(highlight)

	# alt kenara ince koyu şerit -> parlak renkli bar'lar arka planda daha net durur
	var shade = ColorRect.new()
	shade.size = Vector2(gate.size.x, 4)
	shade.position = Vector2(0, gate_thickness - 4)
	shade.color = Color(0, 0, 0, 0.25)
	gate.add_child(shade)

	last_spawned_gate = gate

# Rastgele renk, ama bir önceki kapıyı geçtikten sonra kalan sürede
# yetişilemeyecek kadar dokunuş gerektiren renkler elenir — ölüm şanstan
# değil oyuncudan gelsin. Yavaş başlangıçta her renk serbest; kısıt ancak
# hız arttıkça ve kapılar sıklaştıkça devreye girer.
func _pick_gate_color(y_pos: float) -> int:
	var n := colors.size()
	var ahead := _gates_ahead()
	# Önceki kapıya uzaklık onun ŞU ANKİ konumundan ölçülür — kapılar kaydıkça
	# oluşturulduğu andaki konum eskir. (bu kapı bukalemuna ulaştığında öndeki
	# kapılar geçilmiş olacak -> hız o skora göre)
	var prev_y: float = last_spawned_gate.position.y if is_instance_valid(last_spawned_gate) else INF
	# %8 güvenlik payı: tahmin (hız, kare yuvarlaması) biraz iyimser kalabiliyordu
	var secs: float = (prev_y - y_pos) / _speed_for_score(score + ahead) * FAIR_MARGIN
	# 44'ten sonra süre daralınca "aynı renk" (dokunmadan geçilen bedava kapı) çoğalıyordu;
	# başka seçenek varken ağırlığını düşür ki zorluk renk çeşitliliğiyle de sürsün
	var same_w: float = SAME_COLOR_WEIGHT_LATE if score > SQUEEZE_FROM else 1.0
	var max_taps := _max_taps(int(score) + ahead)
	if max_taps == 1:
		same_w = LADDER_SAME_WEIGHT
	var options: Array[int] = []
	var weights: Array[float] = []
	var total := 0.0
	for c in n:
		var taps := posmod(c - _prev_gate_color, n)
		if taps > max_taps:
			continue
		if taps == 0 or TAP_REACTION_SEC + taps * TAP_INTERVAL_SEC <= secs:
			options.append(c)
			var w := same_w if taps == 0 else 1.0
			weights.append(w)
			total += w
	var r := randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[options.size() - 1]

# Bu skordaki bir kapının isteyebileceği en fazla dokunuş (dokunuş merdiveni).
func _max_taps(s: int) -> int:
	var h := _help()
	var one: int = roundi(lerpf(TAP_LADDER[0], TAP_LADDER_NEW[0], h))   # 8 .. 15
	var two: int = roundi(lerpf(TAP_LADDER[1], TAP_LADDER_NEW[1], h))   # 20 .. 30
	if s < one:
		return 1
	if s < two:
		return 2
	return colors.size() - 1

# Yeni oyuncu yardımının gücü: 1 = tam (ilk HELP_FULL_GAMES oyun), 0 = yok (HELP_END_GAMES ve sonrası).
# Örnek: 5. oyun 1.0, 10. oyun 0.5, 15. oyun 0.
func _help() -> float:
	var n: int = GameState.game_over_count        # bitirilmiş oyun sayısı (0 = ilk oyun)
	if n < HELP_FULL_GAMES:
		return 1.0
	return clampf(float(HELP_END_GAMES - n) / float(HELP_END_GAMES - HELP_FULL_GAMES), 0.0, 1.0)

# Henüz geçilmemiş kapı sayısı: yeni kapı bukalemuna ulaştığında skor ~ score + bu.
func _gates_ahead() -> int:
	var ahead := 0
	for g in gates_container.get_children():
		if not g.get_meta("passed"):
			ahead += 1
	return ahead

# 44'e kadar hızlı rampa (220 -> 480), sonra yavaş ikinci aşama (~120'de 540 tavan):
# yüksek skorda da hızlanma hissedilir. Kapı aralığı hızla birlikte açılır
# (get_next_spacing) -> kapılar arası SÜRE, dolayısıyla renk çeşitliliği korunur.
func _speed_for_score(s: int) -> float:
	return 220.0 + minf(s * 6.0, 260.0) + clampf((s - 44) * 0.8, 0.0, 60.0)

func _process(delta):
	_update_juice(delta)
	_update_backdrop()
	_update_menu(delta)
	_update_continue(delta)
	if _go_stage == "results":
		_refresh_x2_button()
	if _rewarded_active:
		_try_resolve_rewarded()   # dismiss sonrası ödül bekleme süresini kontrol et
	if not game_started or game_over:
		return

	_resolve_pending_gate()

	# öğretici kapısı yaklaştı ama renk tutmuyorsa kapılar bekler (ilk oyunda ölmek imkânsız)
	_update_tutorial_label()
	var move: float = 0.0 if _tutorial_gate_blocked() else scroll_speed * delta
	next_gate_y += move
	for gate in gates_container.get_children():
		gate.position.y += move

		if not gate.get_meta("passed") and gate.position.y + gate_thickness >= chameleon_y_position:
			gate.set_meta("passed", true)
			check_gate_collision(gate)

		if gate.position.y > get_viewport_rect().size.y + 100:
			gate.queue_free()
	
	if not is_instance_valid(last_spawned_gate) or last_spawned_gate.position.y > -1400.0:
		spawn_gate(next_gate_y)
		next_gate_y -= get_next_spacing()
	
	

# Arka plan katmanları kapılarla birlikte kayar; menüde ağır ağır süzülür,
# oyun bitince ve öğretici kapısı beklerken durur.
func _update_backdrop() -> void:
	if not game_started:
		backdrop.speed = 35.0
	elif game_over or _tutorial_gate_blocked():
		backdrop.speed = 0.0
	else:
		backdrop.speed = scroll_speed
	backdrop.glow_target = _cham_home if (game_started or _starting) else _menu_center

func _update_juice(delta):
	var shake_off := Vector2.ZERO
	if _shake > 0.01:
		_shake = max(0.0, _shake - delta * 45.0)
		shake_off = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	gates_container.position = shake_off

	var bob := 0.0
	if game_started and not game_over:
		_idle_t += delta
		bob = sin(_idle_t * 3.2) * 2.0
		var sr: float = clamp((scroll_speed - 220.0) / 260.0, 0.0, 1.0)
		vignette.self_modulate.a = 1.0 + sr * 0.5
	chameleon.position = _cham_home + shake_off + Vector2(0.0, bob)
	color_wheel.position = chameleon.position
	color_wheel.visible = game_started and not game_over and chameleon.visible

	# revive sonrası dokunulmazlık: bukalemun yanıp söner ("geri döndün, kısa süre güvendesin")
	if Time.get_ticks_msec() < _revive_grace_until:
		chameleon.modulate.a = 0.35 + 0.65 * abs(sin(Time.get_ticks_msec() * 0.018))
	elif chameleon.modulate.a != 1.0:
		chameleon.modulate.a = 1.0

func _squash(node: Node2D, amount: Vector2) -> void:
	node.scale = amount
	create_tween().tween_property(node, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _pop_label(lbl: Label, s: float) -> void:
	lbl.pivot_offset = lbl.size / 2
	lbl.scale = Vector2(s, s)
	create_tween().tween_property(lbl, "scale", Vector2.ONE, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _flash_gate(gate: ColorRect) -> void:
	if not is_instance_valid(gate):
		return
	gate.modulate = Color(1.9, 1.9, 1.9, 1.0)
	create_tween().tween_property(gate, "modulate", Color(1, 1, 1, 1), 0.25)

func _play_death_juice() -> void:
	_shake = 17.0
	if _death_flash:
		_death_flash.color.a = 0.0
		var ft := create_tween()
		ft.tween_property(_death_flash, "color:a", 0.2, 0.04)
		ft.tween_property(_death_flash, "color:a", 0.0, 0.26)
	var ct := create_tween()
	ct.set_parallel(true)
	ct.tween_property(chameleon, "scale", Vector2(0.1, 0.1), 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	ct.tween_property(chameleon, "rotation", chameleon.rotation + 1.3, 0.35)
	# küçülen bukalemun ekranın ortasında leke gibi kalmasın
	ct.chain().tween_callback(func(): if game_over: chameleon.visible = false)

func check_gate_collision(gate: ColorRect):
	if Time.get_ticks_msec() < _revive_grace_until:
		return   # revive sonrası kısa dokunulmazlık: bariyer zararsız geçer
	if gate.get_meta("color_index") == current_color_index:
		_award_pass(gate)
	else:
		# yanlış renk: geç dokunuşa küçük tolerans tanı (senkron, _process'te çözülür)
		_pending_gate = gate
		_pending_deadline = Time.get_ticks_msec() + roundi(lerpf(COYOTE_MS, COYOTE_MS_NEW, _help()))

func _resolve_pending_gate() -> void:
	if _pending_gate == null:
		return
	if Time.get_ticks_msec() < _revive_grace_until:
		_pending_gate = null
		return
	if not is_instance_valid(_pending_gate):
		_pending_gate = null
		return
	if _pending_gate.get_meta("color_index") == current_color_index:
		# oyuncu zamanında rengi düzeltti
		var g := _pending_gate
		_pending_gate = null
		_award_pass(g)
	elif Time.get_ticks_msec() >= _pending_deadline:
		_pending_gate = null
		end_game()

func _award_pass(gate: ColorRect):
	score += 1
	score_label.text = str(score)
	scroll_speed = _speed_for_score(score)
	pass_sound.pitch_scale = 1.0 + min(score * 0.02, 0.5)
	if GameState.sound_enabled:
		pass_sound.play()
	_vibrate(20)
	var milestone: bool = score % 10 == 0
	_pop_label(score_label, 1.5 if milestone else 1.22)
	_flash_gate(gate)
	if milestone:
		_shake = 6.0
		score_label.modulate = Color(1.5, 1.25, 0.35)
		create_tween().tween_property(score_label, "modulate", Color(1, 1, 1, 1), 0.45)
	if score % MILESTONE_EVERY == 0:
		_celebrate_milestone()
	if score == 10:                # ilk oturum kalitesi + reklamın "oyun içi olay" hedefi
		Analytics.log_event("score_10", {"games_played": GameState.game_over_count})
	if gate.get_meta("tutorial", false):
		_tutorial_passed += 1
		if _tutorial_passed >= TUTORIAL_GATES.size():
			_finish_tutorial()

# 50, 100, 150...: ortada kısa "50! Speed up!" + hafif altın ışık, zemin bir kademe
# canlanır (daha çok ateş böceği, geniş hale). Kısa ve yarı saydam: arkadan geçen
# kapının rengi okunmaya devam etsin.
func _celebrate_milestone() -> void:
	Analytics.log_event("milestone", {"score": score})
	backdrop.energy_target = clampf(float(score / MILESTONE_EVERY) / 3.0, 0.0, 1.0)
	_vibrate(40)
	if _milestone_box == null:
		_build_milestone_ui()
	_milestone_num.text = "%d!" % score
	# ekranın üst-ortası, ama her durumda bukalemunun rahatça üstünde
	var top := minf(get_viewport_rect().size.y * 0.28, _cham_home.y - 420.0)
	_milestone_box.offset_top = top
	_milestone_box.offset_bottom = top + 190.0
	_milestone_box.visible = true
	_milestone_box.pivot_offset = _milestone_box.size / 2.0
	_milestone_box.modulate.a = 0.0
	_milestone_box.scale = Vector2(0.6, 0.6)
	if _milestone_tween:
		_milestone_tween.kill()
	_milestone_tween = create_tween()
	_milestone_tween.tween_property(_milestone_box, "modulate:a", 0.92, 0.15)
	_milestone_tween.parallel().tween_property(_milestone_box, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_milestone_tween.tween_interval(0.6)
	_milestone_tween.tween_property(_milestone_box, "modulate:a", 0.0, 0.35)
	_milestone_tween.tween_callback(func(): _milestone_box.visible = false)
	_milestone_flash.color.a = 0.0
	var ft := create_tween()
	ft.tween_property(_milestone_flash, "color:a", 0.12, 0.06)
	ft.tween_property(_milestone_flash, "color:a", 0.0, 0.4)

func _build_milestone_ui() -> void:
	_milestone_box = VBoxContainer.new()
	_milestone_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_milestone_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_milestone_box.add_theme_constant_override("separation", -8)
	_milestone_num = score_label.duplicate(0)
	_milestone_num.add_theme_font_size_override("font_size", 120)
	_milestone_num.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	_milestone_sub = score_label.duplicate(0)
	_milestone_sub.text = "Speed up!"
	_milestone_sub.add_theme_font_size_override("font_size", 44)
	for l: Label in [_milestone_num, _milestone_sub]:
		l.scale = Vector2.ONE
		l.modulate = Color.WHITE
		l.visible = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_milestone_box.add_child(l)
	_milestone_box.visible = false
	$UI.add_child(_milestone_box)
	$UI.move_child(_milestone_box, score_label.get_index() + 1)
	_milestone_flash = ColorRect.new()
	_milestone_flash.color = Color(1.0, 0.85, 0.45, 0.0)
	_milestone_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_milestone_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(_milestone_flash)
	$UI.move_child(_milestone_flash, _milestone_box.get_index())

func _hide_milestone() -> void:
	if _milestone_tween:
		_milestone_tween.kill()
	if _milestone_box:
		_milestone_box.visible = false
		_milestone_flash.color.a = 0.0

func update_chameleon_color(new_color: Color, animate: bool = true):
	color_wheel.set_colors(colors)
	color_wheel.set_current(current_color_index, animate)
	if animate:
		create_tween().tween_property(chameleon, "skin", new_color, 0.15)
		_squash(chameleon, Vector2(1.18, 0.82))
	else:
		chameleon.skin = new_color

func _unhandled_input(event):
	if not game_started:
		return
	var touched = false
	if event is InputEventScreenTouch and event.pressed:
		touched = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		touched = true

	if not touched:
		return

	if game_over:
		if waiting_for_ad or not can_restart:
			return
		if _should_show_interstitial():
			_show_interstitial_then_restart()
		else:
			restart_run()
	else:
		current_color_index = (current_color_index + 1) % colors.size()
		update_chameleon_color(colors[current_color_index])

# Firebase konsolu skorun dağılımını göstermez (yalnız ortalama): skor aralığı ayrı bir
# metin parametresi olarak gider, özel boyut (custom dimension) olarak grafiklenir.
func _score_band(s: int) -> String:
	if s < 10: return "0-9"
	if s < 25: return "10-24"
	if s < 50: return "25-49"
	if s < 100: return "50-99"
	if s < 150: return "100-149"
	return "150+"

func end_game():
	game_over = true
	can_restart = false
	if GameState.sound_enabled:
		game_over_sound.play()
	_vibrate(70)
	score_label.visible = false
	pause_button.visible = false
	_hide_tutorial()
	_hide_milestone()
	_play_death_juice()

	# revive sonrası ikinci ölümde de gösterilebilsin diye koşu boyunca birikir
	if score >= SUNSET_UNLOCK_SCORE and 1 not in GameState.unlocked_themes:
		if GameState.unlock_theme(1):
			_newly_unlocked = 1
			Analytics.log_event("theme_unlocked", {"theme": theme_names[1], "source": "score"})
	if GameState.daily_streak >= 3 and 2 not in GameState.unlocked_themes:
		if GameState.unlock_theme(2):
			_newly_unlocked = 2
			Analytics.log_event("theme_unlocked", {"theme": theme_names[2], "source": "streak"})

	Analytics.log_event("game_over", {
		"score": score,
		"score_band": _score_band(score),
		"duration_sec": int(float(Time.get_ticks_msec() - _run_start_msec) / 1000.0),
		"revived": 1 if _used_revive_this_run else 0,
		"games_played": GameState.game_over_count,   # bundan önce bitirilen oyun sayısı (0 = ilk oyun)
	})

	if score > GameState.high_score:
		GameState.high_score = score
		GameState.save_data()

	GameState.game_over_count += 1
	GameState.games_since_ad += 1
	_santa_new = Costumes.try_grant_seasonal()      # Aralık: Noel Baba şapkası hediye
	GameState.save_data()

	dim_overlay.visible = true
	dim_overlay.modulate.a = 0.0
	create_tween().tween_property(dim_overlay, "modulate:a", 1.0, 0.25)

	# 1. aşama: "reklam izle, devam et" — koşu başına bir kez, reklam hazırsa.
	# Yoksa doğrudan sonuç ekranı. Yeni oyuncuya ilk CONTINUE_MIN_GAMES ölümde ve düşük skorda
	# gösterilmez (2026-12-03 BigQuery: yeni oyuncuların %39'u tek oyunda bırakıyordu; ilk ölümde
	# 5 sn'lik reklam teklifi + geri sayım "tekrar oyna"nın önüne geçiyordu, hiç kabul eden olmadı).
	if rewarded_ready() and not _used_revive_this_run and GameState.game_over_count > CONTINUE_MIN_GAMES and score >= CONTINUE_MIN_SCORE:
		_show_continue()
	else:
		_show_results()

# ------------------------------------------------------------------ oyun sonu ekranı

func _show_continue() -> void:
	_go_stage = "continue"
	can_restart = false
	_continue_left = CONTINUE_SECONDS
	_continue_ad_pending = false
	continue_score_label.text = str(score)
	continue_button.disabled = false
	countdown_ring.progress = 1.0
	countdown_number.text = str(int(CONTINUE_SECONDS))
	results_panel.visible = false
	continue_panel.visible = true
	continue_panel.modulate.a = 0.0
	Analytics.log_event("revive_offered", {"score": score})
	# ölüm animasyonu okunabilsin diye kısa bir gecikmeyle belirir
	create_tween().tween_property(continue_panel, "modulate:a", 1.0, 0.2).set_delay(0.2)

# Geri sayım; "Continue"a basıldıysa reklamın çözülmesini bekler. Reklam ödülsüz
# kapandıysa ya da hiç açılamadıysa (_rewarded_active düşer ama oyun hâlâ bitik)
# sonuç ekranına geçer. Ödül verildiyse _revive() zaten aşamayı temizlemiştir.
func _update_continue(delta: float) -> void:
	if _go_stage != "continue":
		return
	if _continue_ad_pending:
		if not _rewarded_active:
			_continue_ad_pending = false
			if game_over:
				_show_results()
		return
	_continue_left -= delta
	countdown_ring.progress = maxf(0.0, _continue_left / CONTINUE_SECONDS)
	countdown_number.text = str(maxi(1, ceili(_continue_left)))
	if _continue_left <= 0.0:
		_show_results()

func _on_continue_pressed() -> void:
	if not game_over or _used_revive_this_run or _go_stage != "continue" or _continue_ad_pending:
		return
	_continue_ad_pending = true
	continue_button.disabled = true
	Analytics.log_event("revive_accepted", {"score": score})
	_show_rewarded("revive")

func _show_results() -> void:
	if not game_over or _go_stage == "results":
		return
	_go_stage = "results"
	can_restart = false
	continue_panel.visible = false

	var is_new_best: bool = score > _run_start_best and score > 0
	var gap: int = _run_start_best - score
	if is_new_best:
		Analytics.log_event("new_best", {"score": score, "previous_best": _run_start_best})
	best_badge.visible = is_new_best
	high_score_label.visible = not is_new_best and GameState.high_score > 0
	if gap == 0:
		high_score_label.text = "Tied your best!"
	elif gap > 0 and gap <= 5:
		high_score_label.text = "%d away from your best" % gap
	else:
		high_score_label.text = "Best: " + str(GameState.high_score)

	unlock_card.visible = _newly_unlocked >= 0
	if _newly_unlocked >= 0:
		unlock_label.text = theme_names[_newly_unlocked] + " unlocked!"
		_fill_mini_swatch(unlock_swatch, theme_palettes[_newly_unlocked])
	streak_label.text = "🔥 " + str(GameState.daily_streak) + " day streak"
	streak_label.visible = GameState.daily_streak >= 2

	_award_run_fireflies(is_new_best)

	results_panel.visible = true
	results_panel.modulate.a = 0.0
	var promo := CrossPromo.pick("chameleon", GameState.game_over_count, is_new_best)
	if not promo.is_empty():
		_show_cross_promo(promo)
	create_tween().tween_property(results_panel, "modulate:a", 1.0, 0.25)

	# skor sayarak yükselir; yeni rekorsa rozet sonra zıplayarak gelir
	final_score_label.text = "0"
	if score > 0:
		create_tween().tween_method(
			func(v: float): final_score_label.text = str(int(round(v))),
			0.0, float(score), clampf(0.25 + score * 0.02, 0.35, 0.8)
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_new_best:
		best_badge.scale = Vector2.ZERO
		var bt := create_tween()
		bt.tween_interval(0.55)
		bt.tween_callback(func():
			best_badge.pivot_offset = best_badge.size / 2.0
			_vibrate(30))
		bt.tween_property(best_badge, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# yanlışlıkla anında yeniden başlamayı önle
	_results_gen += 1
	var gen := _results_gen
	if is_new_best and GameState.game_over_count >= REVIEW_MIN_GAMES:
		_ask_review_later(gen)
	await get_tree().create_timer(0.45).timeout
	if gen == _results_gen and _go_stage == "results":
		can_restart = true

# Yeni rekor rozeti yerine oturduktan sonra (oyuncunun en mutlu anı). Erken "tekrar dene"
# dokunuşuyla reklam açıldıysa sorma; pencere hazırlanırken de reklam açılmaz
# (_should_show_interstitial) — Google'ın hazırlığı birkaç saniye sürebiliyor.
func _ask_review_later(gen: int) -> void:
	await get_tree().create_timer(1.2).timeout
	if gen == _results_gen and _go_stage == "results" and not waiting_for_ad and not _rewarded_active:
		_review.maybe_ask("new_best")

# Çapraz tanıtım kartı (cross_promo.gd): sonuç satırlarıyla "Tap to retry" arasındaki
# boşluğun ortasında. Yerleşim bir kare sonra oturduğu için beklenir; sığmazsa gösterilmez.
func _show_cross_promo(g: Dictionary) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _go_stage != "results":
		return
	var card := CrossPromo.create(g, "chameleon", load("res://fonts/Fredoka-Bold.ttf"),
		load("res://fonts/Fredoka-Medium.ttf"), Color(0.3, 0.78, 0.45))
	var top := results_middle.get_global_rect().end.y + 24.0
	var bottom := retry_label.get_global_rect().position.y - 20.0
	if bottom - top < card.size.y:
		card.queue_free()
		return
	results_panel.add_child(card)
	card.global_position = Vector2((get_viewport_rect().size.x - card.size.x) / 2.0,
		(top + bottom - card.size.y) / 2.0)
	_promo_card = card
	card.appear(0.6)

func _fill_mini_swatch(holder: Control, palette: Array) -> void:
	if holder.get_child_count() == 0:
		for i in 4:
			var cell := ColorRect.new()
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.anchor_left = (i % 2) * 0.5
			cell.anchor_top = int(i / 2) * 0.5
			cell.anchor_right = cell.anchor_left + 0.5
			cell.anchor_bottom = cell.anchor_top + 0.5
			holder.add_child(cell)
	for i in 4:
		(holder.get_child(i) as ColorRect).color = palette[i]

func _hide_game_over_ui() -> void:
	_go_stage = ""
	if is_instance_valid(_promo_card):
		_promo_card.queue_free()
	_continue_ad_pending = false
	_results_gen += 1
	dim_overlay.visible = false
	continue_panel.visible = false
	results_panel.visible = false
	themes_panel.visible = false

func _on_home_pressed() -> void:
	if waiting_for_ad or _rewarded_active:
		return
	_return_to_menu()

# --- Reklam kurulumu: önce UMP consent, sonra MobileAds.initialize() ---

func _setup_ads() -> void:
	# Mobil dışında (editör/masaüstü) consent akışı yok; mock reklamlarla test için
	# doğrudan başlat. Editörde addon mock plugin'leri devreye girer, cihaz dışı
	# release'de _get_plugin null döner ve yükleyiciler sessizce no-op olur.
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		_initialize_ads()
		return
	_request_consent()

func _request_consent() -> void:
	var request := ConsentRequestParameters.new()
	# Debug build'de AEA bölgesini taklit ederek consent formunu test cihazında görebilirsin.
	if OS.is_debug_build():
		var debug_settings := ConsentDebugSettings.new()
		debug_settings.debug_geography = DebugGeography.Values.EEA
		# Test cihazları (logcat'teki addTestDeviceHashedId değeri):
		debug_settings.test_device_hashed_ids.append("0A19F3B168FC5DE628D41FE1E5BB333B")
		debug_settings.test_device_hashed_ids.append("D5B8A059081C01DFD1A8E0E2401DBAC3")
		request.consent_debug_settings = debug_settings
	UserMessagingPlatform.consent_information.update(
		request, _on_consent_info_updated, _on_consent_info_failed
	)

func _on_consent_info_updated() -> void:
	if UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_consent_form_loaded, _on_consent_form_failed)
	else:
		_initialize_ads()

func _on_consent_info_failed(_error: FormError) -> void:
	# İzin bilgisi alınamadı: yine de başlat, Google mevcut duruma göre reklam sunar.
	_initialize_ads()

func _on_consent_form_loaded(form: ConsentForm) -> void:
	if UserMessagingPlatform.consent_information.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
		form.show(_on_consent_form_dismissed)
	else:
		_initialize_ads()

func _on_consent_form_failed(_error: FormError) -> void:
	_initialize_ads()

func _on_consent_form_dismissed(_error: FormError) -> void:
	_initialize_ads()

# Reklamlar yalnız MobileAds başlatması BİTİNCE yüklenir: erken yükleme yavaş telefonlarda
# oyunu çökertiyordu ("MobileAds.initialize must be called before using the Google Mobile
# Ads SDK" — moto g24, Galaxy A2 Core). Hızlı telefonda başlatma 0,1 sn'de bittiği için fark
# edilmemişti.
func _initialize_ads() -> void:
	_apply_analytics_consent()
	if _ads_initialized:
		return
	_ads_initialized = true
	if not GameState.ads_init_started:
		GameState.ads_init_started = true
		if OS.get_name() != "Android" and OS.get_name() != "iOS":
			GameState.mark_ads_ready()        # masaüstü: eklentinin sahte (mock) reklamları
		else:
			var on_init := OnInitializationCompleteListener.new()
			on_init.on_initialization_complete = GameState.mark_ads_ready
			MobileAds.initialize(on_init)
		var conf := RequestConfiguration.new()
		# Test cihazları (logcat'teki setTestDeviceIds değeri) — release build'de bile test reklamı gösterir:
		conf.test_device_ids = ["0A19F3B168FC5DE628D41FE1E5BB333B", "D5B8A059081C01DFD1A8E0E2401DBAC3"]
		MobileAds.set_request_configuration(conf)
	var waited := 0.0
	while not GameState.ads_ready and waited < 60.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	load_interstitial_ad()
	load_rewarded_ad()

# UMP akışı her yoldan _initialize_ads()'e çıkar; analitik onayını da burada netleştiriyoruz.
# Onay gerektirmeyen bölgelerde analitik açık. AB/İngiltere'de oyuncunun seçimi UMP'nin cihaza
# yazdığı TCF dizesinden okunur (Snack Balance 1.0.39 ile aynı): eskiden oradaki herkes için
# kapalıydı, onay verse bile. Debug build'de test cihazı AB taklit eder: TCF yolu telefonda
# denenebilir (onay formunda kabul / ret, logcat'te "TCF").
func _apply_analytics_consent() -> void:
	if OS.get_name() != "Android":
		return
	match UserMessagingPlatform.consent_information.get_consent_status():
		ConsentInformation.ConsentStatus.NOT_REQUIRED:
			Analytics.set_consent(true)
		ConsentInformation.ConsentStatus.REQUIRED, ConsentInformation.ConsentStatus.OBTAINED:
			_apply_tcf_consent()
		_:
			# UNKNOWN (ör. çevrimdışı): önceki açılıştaki kalıcı tercih geçerli kalsın
			if OS.is_debug_build():
				Analytics.set_consent(true)

# TCF amaçları (1'den başlar; dizenin i. karakteri i+1. amaç, "1" = onay). Google'ın onay
# modu eşlemesi: reklam depolama = 1, reklam kullanıcı verisi = 1 ve 7, kişiselleştirme = 3 ve 4.
# Analitik: 1 (cihazda bilgi saklama) ve ölçüm amaçlarından biri (8 içerik ölçümü, 9 kitle
# istatistiği). Dize boşsa (form kapatıldı / onay yok) hepsi reddedilmiş sayılır.
func _apply_tcf_consent() -> void:
	var p := _tcf_purposes()
	var has := func(n: int) -> bool:
		return p.length() >= n and p[n - 1] == "1"
	var analytics: bool = has.call(1) and (has.call(8) or has.call(9))
	Analytics.set_consent(analytics, has.call(1), has.call(1) and has.call(7), has.call(3) and has.call(4))
	print("TCF purposes='", p, "' analytics=", analytics)

# UMP, TCF dizesini uygulamanın varsayılan SharedPreferences'ına yazar ("<paket>_preferences").
func _tcf_purposes() -> String:
	if not Engine.has_singleton("AndroidRuntime"):
		return ""
	var ctx = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if ctx == null:
		return ""
	var prefs = ctx.getSharedPreferences(str(ctx.getPackageName()) + "_preferences", 0)
	if prefs == null:
		return ""
	var v = prefs.getString("IABTCF_PurposeConsents", "")
	return "" if v == null else str(v)

# Geri tuşu: açık paneli kapatır / oyunu duraklatır; menüde oyunu kapatmaz, arka plana gönderir
# (Android'in ana ekran tuşu gibi). quit() ile kapanırken Godot'un çizim iş parçacığı yok edilmiş
# bir kilide dokunup çökebiliyordu (Snack Balance'ta recursive_mutex::lock SIGABRT). Dönüşte oyun
# olduğu yerden açılır.
func _on_back() -> void:
	if pause_panel.visible:
		_on_resume_pressed()
	elif themes_panel.visible:
		_close_themes()
	elif game_started and not game_over:
		_on_pause_pressed()
	else:
		_to_background()

func _to_background() -> void:
	if not Engine.has_singleton("AndroidRuntime"):
		get_tree().quit()
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func(): activity.moveTaskToBack(true)))

func _get_interstitial_unit_id() -> String:
	if OS.get_name() == "Android":
		return INTERSTITIAL_ID_ANDROID_TEST if OS.is_debug_build() else INTERSTITIAL_ID_ANDROID
	# iOS şu an kapalı; gerçek iOS ID alınca burada da debug/release ayrımı yap.
	return INTERSTITIAL_ID_IOS_TEST

func load_interstitial_ad():
	if not GameState.ads_ready:
		return
	InterstitialAdLoader.new().load(_get_interstitial_unit_id(), AdRequest.new(), interstitial_ad_load_callback)

func _on_interstitial_failed(ad_error: LoadAdError):
	pass

func _on_interstitial_loaded(ad: InterstitialAd):
	interstitial_ad = ad
	interstitial_ad.full_screen_content_callback = full_screen_callback

# --- geçiş reklamı: yalnızca "tekrar dene" dokunuşunda ---

func _should_show_interstitial() -> bool:
	if interstitial_ad == null:
		return false
	if _review.busy():         # değerlendirme penceresi hazırlanıyor/açık: üstüne reklam açılmasın
		return false
	if GameState.game_over_count <= AD_FREE_GAMES:
		return false
	if GameState.games_since_ad < AD_MIN_GAMES_GAP:
		return false
	if Time.get_ticks_msec() - GameState.last_ad_msec < AD_MIN_MSEC_GAP:
		return false
	return true

func _show_interstitial_then_restart() -> void:
	waiting_for_ad = true
	_pending_restart = true
	_ad_showing = false
	GameState.last_ad_msec = Time.get_ticks_msec()
	GameState.games_since_ad = 0
	interstitial_ad.show()   # referansı burada null'lama — callback'ler için canlı tut
	_start_ad_safety_timeout()

func _do_pending_restart() -> void:
	if not _pending_restart:
		return
	_pending_restart = false
	waiting_for_ad = false
	music_player.stream_paused = false
	interstitial_ad = null
	load_interstitial_ad()   # bir sonrakini hazırla (sahne yeniden yüklenmiyor)
	restart_run()

func _on_ad_shown() -> void:
	_ad_showing = true
	music_player.stream_paused = true

func _on_ad_dismissed() -> void:
	waiting_for_ad = false
	_do_pending_restart()

func _on_ad_failed_to_show(_error: AdError) -> void:
	_ad_showing = false
	_do_pending_restart()

func _start_ad_safety_timeout() -> void:
	# Reklam birkaç saniyede açılmadıysa bir şey ters gitti; oyuncuyu bekletme.
	await get_tree().create_timer(4.0).timeout
	if waiting_for_ad and not _ad_showing:
		_do_pending_restart()

# --- ödüllü reklam (revive + Neon teması açma) ---

func _apply_safe_area() -> void:
	# Çentikli / delik kameralı telefonlarda üst UI'yi status bar'ın altına it.
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return
	var scale_y: float = get_viewport_rect().size.y / float(win.y)
	var top_inset: float = float(safe.position.y) * scale_y
	var bottom_inset: float = maxf(0.0, float(win.y - safe.end.y) * scale_y)
	if top_inset > 0.0:
		for c: Control in [score_label, pause_button, header, settings_row, results_top, results_middle, _fly_counter]:
			c.offset_top += top_inset
			c.offset_bottom += top_inset
	if bottom_inset > 0.0:
		for c: Control in [tap_label, themes_button, retry_label, icon_row]:
			c.offset_top -= bottom_inset
			c.offset_bottom -= bottom_inset

func _get_rewarded_unit_id() -> String:
	if OS.get_name() == "Android":
		return REWARDED_ID_ANDROID_TEST if OS.is_debug_build() else REWARDED_ID_ANDROID
	return REWARDED_ID_IOS_TEST

func load_rewarded_ad() -> void:
	if not GameState.ads_ready:
		return
	RewardedAdLoader.new().load(_get_rewarded_unit_id(), AdRequest.new(), rewarded_ad_load_callback)

func _on_rewarded_loaded(ad: RewardedAd) -> void:
	rewarded_ad = ad
	rewarded_ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = _on_rewarded_dismissed
	rewarded_ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = _on_rewarded_failed_to_show
	rewarded_ad.full_screen_content_callback.on_ad_showed_full_screen_content = _on_rewarded_shown
	if start_panel.visible:
		_refresh_unlock_neon_button()

func _on_rewarded_shown() -> void:
	_rewarded_shown_msec = Time.get_ticks_msec()
	music_player.stream_paused = true

func _on_rewarded_failed(_error: LoadAdError) -> void:
	rewarded_ad = null

func rewarded_ready() -> bool:
	return rewarded_ad != null

func _show_rewarded(purpose: String) -> void:
	if rewarded_ad == null or _rewarded_active or waiting_for_ad:
		return
	_rewarded_purpose = purpose
	_rewarded_reward_earned = false
	_rewarded_dismissed = false
	_reward_deadline = 0
	_rewarded_shown_msec = 0
	_rewarded_active = true
	waiting_for_ad = true
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = _on_reward_earned
	rewarded_ad.show(listener)   # referansı burada null'lama — callback'ler için canlı tut
	_start_rewarded_safety_timeout()

# onUserEarnedReward, onAdDismissed'dan ÖNCE ya da SONRA gelebilir (AdMob dokümanı).
# Sıraya/kareye güvenme: her iki sinyali de kaydet, kararı _try_resolve_rewarded ver.
func _on_reward_earned(_item) -> void:
	_rewarded_reward_earned = true
	_try_resolve_rewarded()

func _on_rewarded_dismissed() -> void:
	_rewarded_dismissed = true
	# ödül callback'i dismiss'ten birkaç saniye sonra gelebilir (özellikle release'de).
	# O yüzden hemen "ödülsüz" kapatma; kısa bir süre bekle.
	if _reward_deadline == 0:
		_reward_deadline = Time.get_ticks_msec() + 2500
	_try_resolve_rewarded()

func _on_rewarded_failed_to_show(_error: AdError) -> void:
	_rewarded_dismissed = true
	_reward_deadline = Time.get_ticks_msec()   # hemen çöz (ödülsüz)
	_try_resolve_rewarded()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()
		return
	# Uygulama arka plana alınır alınmaz (tam ekran reklam da bunu tetikler) müziği
	# duraklat; reklam kapanıp öne dönünce kaldığı yerden devam ettir.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		music_player.stream_paused = true
		return

	# Tam ekran reklam kapandığında uygulama tekrar öne gelir (pencere fokusu döner).
	# Bu, plugin'in dismiss callback'i gelmese bile güvenilir "reklam bitti" sinyali;
	# ve reklam AÇIKKEN asla tetiklenmez (o sırada fokus bizde değil).
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		music_player.stream_paused = false
		if _rewarded_active:
			_rewarded_dismissed = true
			if _reward_deadline == 0:
				_reward_deadline = Time.get_ticks_msec() + 2500
			_try_resolve_rewarded()

func _start_rewarded_safety_timeout() -> void:
	# Son çare: reklam kapandı ama hiçbir sinyal gelmediyse UI'yi kilitli bırakma.
	# Yalnızca pencere fokusu bizdeyken (yani reklam artık EKRANDA DEĞİLKEN) çöz —
	# uzun playable reklam sürerken erken tetiklenmesin.
	await get_tree().create_timer(120.0).timeout
	if _rewarded_active and get_window().has_focus():
		_rewarded_dismissed = true
		_reward_deadline = Time.get_ticks_msec()
		_try_resolve_rewarded()

# Çözülme koşulu: ödül geldi, VEYA reklam kapandı ve bekleme süresi doldu.
# _process her karede çağırır (bekleme süresini kontrol etmek için).
func _try_resolve_rewarded() -> void:
	if not _rewarded_active:
		return
	# Reklam ekrandan GİTMEDEN oyunu devam ettirme. onUserEarnedReward reklam
	# sürerken gelebilir; o an çözersek oyun reklamın arkasında akmaya başlar.
	if not _rewarded_dismissed:
		return
	# dismiss geldi: ödül geldiyse hemen çöz; gelmediyse kısa süre bekle, sonra ödülsüz çöz.
	var deadline_passed: bool = _reward_deadline > 0 and Time.get_ticks_msec() >= _reward_deadline
	if not _rewarded_reward_earned and not deadline_passed:
		return
	# Yedek: bazı kreatifler onUserEarnedReward tetiklemiyor. Reklam yeterince
	# uzun süre ekranda kaldıysa (izlendiyse) callback gelmese de ödülü ver.
	var watched_long_enough: bool = _rewarded_shown_msec > 0 \
		and Time.get_ticks_msec() - _rewarded_shown_msec >= REWARD_ASSUME_MS
	_rewarded_active = false
	waiting_for_ad = false
	music_player.stream_paused = false
	var purpose := _rewarded_purpose
	var earned: bool = _rewarded_reward_earned or watched_long_enough
	_rewarded_purpose = ""
	_rewarded_reward_earned = false
	_rewarded_dismissed = false
	_reward_deadline = 0
	rewarded_ad = null
	load_rewarded_ad()   # bir sonrakini hazırla
	if earned:
		_grant_reward(purpose)

func _grant_reward(purpose: String) -> void:
	match purpose:
		"revive":
			_revive()
		"double_fireflies":
			_on_double_fireflies_granted()
		"unlock_neon":
			if GameState.unlock_theme(2):
				Analytics.log_event("theme_unlocked", {"theme": theme_names[2], "source": "ad"})
			setup_start_panel()

# Kilitli tema nasıl açılır: kısa (kutunun altı) ya da uzun (dokununca) metin.
func _theme_requirement(index: int, long: bool) -> String:
	match index:
		1:
			return ("Reach %d in one run to unlock!" if long else "Reach %d") % SUNSET_UNLOCK_SCORE
		2:
			return ("Play %d days in a row to unlock!" if long else "%d-day streak") % GameState.NEON_STREAK_DAY
	return ""

func _show_theme_hint(index: int) -> void:
	if _theme_hint == null or index >= _theme_req.size():
		return
	_theme_hint.text = _theme_requirement(index, true)
	_pop_label(_theme_req[index], 1.3)
	_vibrate(15)
	if _theme_hint_tween:
		_theme_hint_tween.kill()
	_theme_hint.modulate.a = 1.0
	_theme_hint_tween = create_tween()
	_theme_hint_tween.tween_interval(2.2)
	_theme_hint_tween.tween_property(_theme_hint, "modulate:a", 0.0, 0.4)

func _refresh_unlock_neon_button() -> void:
	var neon_locked: bool = 2 not in GameState.unlocked_themes
	var on_themes_tab: bool = costume_shop == null or not costume_shop.visible
	unlock_neon_button.visible = neon_locked and rewarded_ready() and on_themes_tab

func _on_unlock_neon_pressed() -> void:
	if 2 in GameState.unlocked_themes:
		unlock_neon_button.visible = false
		return
	_show_rewarded("unlock_neon")

func _revive() -> void:
	Analytics.log_event("revive_granted", {"score": score})
	_used_revive_this_run = true
	_vibrate(15)
	_reset_field(true)
	can_restart = true
	_revive_grace_until = Time.get_ticks_msec() + 1800   # ~1.8 sn dokunulmazlık
	# "geri döndün" geri bildirimi
	_pop_label(score_label, 1.4)
	_shake = 5.0

func _on_share_pressed():
	if share_node == null or not share_node.has_method("share_image"):
		return
	Analytics.log_event("share", {"content_type": "score", "score": score})
	await get_tree().process_frame
	var img = get_viewport().get_texture().get_image()
	var save_path = OS.get_user_data_dir() + "/share_score.png"
	img.save_png(save_path)
	share_node.share_image(
		save_path,
		"My Chameleon Dash Score",
		"Chameleon Dash",
		"I scored " + str(score) + " in Chameleon Dash! Can you beat me?"
	)
	
func get_next_spacing() -> float:
	gate_spawn_count += 1
	# Zorluk = kapılar arası SÜRE. 44'e kadar hız artışı süreyi kısaltır; sonra aralık
	# hızla orantılı açılır ama 200'e kadar yavaşça daralan bir payla (süre 1,07 sn ->
	# ~0,80 sn): oyun 44'ten sonra da zorlaşmaya devam eder, renk seçici her kapının
	# yetişilebilir olmasını yine garanti eder.
	var s: int = int(score) + _gates_ahead()
	var k := 1.0
	if s > SQUEEZE_FROM:
		var squeeze := TIME_SQUEEZE * clampf(float(s - SQUEEZE_FROM) / (SQUEEZE_TO - SQUEEZE_FROM), 0.0, 1.0)
		k = _speed_for_score(s) / SPEED_RAMP1_TOP * (1.0 - squeeze)
	var breath: int = big_breath_interval if s < LATE_BREATH_FROM else LATE_BREATH_INTERVAL
	if gate_spawn_count % breath == 0:
		return randf_range(900.0, 1100.0) * k
	else:
		return randf_range(min_gate_spacing, max_gate_spacing) * k
		
func setup_start_panel():
	
	check_retroactive_unlocks()
	best_score_label.text = "Best: " + str(GameState.high_score)
	streak_display_label.text = "🔥 " + str(GameState.daily_streak) + " day streak"
	# yeni oyuncuya "Best: 0" / "1 day streak" gibi boş bilgileri gösterme
	best_score_label.visible = GameState.high_score > 0
	streak_display_label.visible = GameState.daily_streak >= 2
	# temalar ilk oyundan sonra (ya da ikinci tema açıldıysa) görünür
	themes_button.visible = GameState.game_over_count > 0 or GameState.unlocked_themes.size() > 1
	_fly_counter_label.text = str(GameState.fireflies)
	_fly_counter.visible = GameState.fireflies > 0 or GameState.game_over_count > 0
	_wardrobe_badge.visible = Costumes.any_affordable()

	var theme_label_paths = [
		"Box/ThemeRow/ThemeBox0/ThemeLabel0",
		"Box/ThemeRow/ThemeBox1/ThemeLabel1",
		"Box/ThemeRow/ThemeBox2/ThemeLabel2"
	]
	for i in range(theme_swatches.size()):
		var swatch = theme_swatches[i]
		if not _swatches_connected:
			swatch.pressed.connect(_on_swatch_pressed.bind(i))
		update_swatch_visual(swatch, i)
		var label = themes_panel.get_node(theme_label_paths[i])
		label.text = theme_names[i]
		if i < _theme_req.size():
			_theme_req[i].text = "" if i in GameState.unlocked_themes else _theme_requirement(i, false)
	_swatches_connected = true
	if _theme_hint != null:
		_theme_hint.modulate.a = 0.0
	_refresh_unlock_neon_button()
	_refresh_menu_hero()

func update_swatch_visual(swatch: Button, index: int):
	var is_unlocked = index in GameState.unlocked_themes
	var palette = theme_palettes[index]

	# yuvarlatılmış koyu zemin (renk ızgarasının altında, sadece köşelerde görünür)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.12, 1.0)
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 16
	style.corner_radius_bottom_right = 16
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	for s in ["normal", "hover", "pressed", "focus"]:
		swatch.add_theme_stylebox_override(s, style)
	swatch.clip_contents = true
	swatch.text = ""

	# temanın 4 rengini 2x2 önizleme olarak göster; dış köşeler halkayla uyumlu yuvarlak
	var cell_radius := 12
	var grid := swatch.get_node_or_null("Swatch4") as Control
	if grid == null:
		grid = Control.new()
		grid.name = "Swatch4"
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grid.offset_left = 3.0
		grid.offset_top = 3.0
		grid.offset_right = -3.0
		grid.offset_bottom = -3.0
		swatch.add_child(grid)
		for i in 4:
			var cell := Panel.new()
			cell.name = "C%d" % i
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var col := i % 2
			var row := int(i / 2)
			cell.anchor_left = col * 0.5
			cell.anchor_top = row * 0.5
			cell.anchor_right = col * 0.5 + 0.5
			cell.anchor_bottom = row * 0.5 + 0.5
			cell.offset_left = 0.0
			cell.offset_top = 0.0
			cell.offset_right = 0.0
			cell.offset_bottom = 0.0
			grid.add_child(cell)
	for i in 4:
		var cell := grid.get_node("C%d" % i) as Panel
		var c: Color = palette[i]
		var cs := StyleBoxFlat.new()
		cs.bg_color = c if is_unlocked else c.darkened(0.55)
		cs.corner_radius_top_left = cell_radius if i == 0 else 0
		cs.corner_radius_top_right = cell_radius if i == 1 else 0
		cs.corner_radius_bottom_left = cell_radius if i == 2 else 0
		cs.corner_radius_bottom_right = cell_radius if i == 3 else 0
		cell.add_theme_stylebox_override("panel", cs)

	# kilitliyse üstte kilit simgesi
	var lock := swatch.get_node_or_null("LockLabel") as Label
	if lock == null:
		lock = Label.new()
		lock.name = "LockLabel"
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		swatch.add_child(lock)
	lock.text = "🔒" if not is_unlocked else ""

	# seçili temada beyaz halka — renk ızgarasının ÜSTÜNDE çizilir ki kapanmasın
	var ring := swatch.get_node_or_null("SelRing") as Panel
	if ring == null:
		ring = Panel.new()
		ring.name = "SelRing"
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		swatch.add_child(ring)
	swatch.move_child(ring, swatch.get_child_count() - 1)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_width_left = 4
	ring_style.border_width_right = 4
	ring_style.border_width_top = 4
	ring_style.border_width_bottom = 4
	ring_style.border_color = Color(1, 1, 1, 1)
	ring_style.corner_radius_top_left = 16
	ring_style.corner_radius_top_right = 16
	ring_style.corner_radius_bottom_left = 16
	ring_style.corner_radius_bottom_right = 16
	ring.add_theme_stylebox_override("panel", ring_style)
	ring.visible = (index == GameState.active_theme)

func _on_swatch_pressed(index: int):
	if index not in GameState.unlocked_themes:
		# kilitli Neon'a dokunulduysa ve ödüllü reklam hazırsa: aç teklifini göster
		if index == 2 and rewarded_ready():
			_show_rewarded("unlock_neon")
		else:
			_show_theme_hint(index)
		return
	GameState.active_theme = index
	GameState.save_data()
	Analytics.log_event("theme_selected", {"theme": theme_names[index]})
	colors = theme_palettes[index]
	backdrop.set_theme(index, true)
	for i in range(theme_swatches.size()):
		update_swatch_visual(theme_swatches[i], i)
	_refresh_menu_hero()
	update_chameleon_color(colors[current_color_index], false)

func start_game():
	game_started = true
	_used_revive_this_run = false
	_run_start_best = GameState.high_score
	_newly_unlocked = -1
	_run_start_msec = Time.get_ticks_msec()
	start_panel.visible = false
	pause_button.visible = true
	score_label.text = str(score)
	score_label.visible = true
	_apply_music()
	_begin_tutorial()

	while not is_instance_valid(last_spawned_gate) or last_spawned_gate.position.y > -2600.0:
		spawn_gate(next_gate_y)
		next_gate_y -= get_next_spacing()

func restart_run():
	_used_revive_this_run = false
	_run_start_best = GameState.high_score
	_newly_unlocked = -1
	_run_start_msec = Time.get_ticks_msec()
	_begin_tutorial()
	_reset_field(false)

# ------------------------------------------------------------------ ilk oyun öğreticisi

func _begin_tutorial() -> void:
	_tutorial_active = not GameState.tutorial_done
	_tutorial_spawned = 0
	_tutorial_passed = 0
	_tutorial_msg_until = 0
	# yazı, bekleyen kapı ile bukalemunun arasında dursun
	tutorial_label.offset_top = chameleon_y_position - 205.0
	tutorial_label.offset_bottom = chameleon_y_position - 145.0
	tutorial_label.visible = _tutorial_active

# Sıradaki (henüz geçilmemiş, bukalemuna en yakın) öğretici kapısı.
func _next_tutorial_gate() -> ColorRect:
	var best: ColorRect = null
	for gate in gates_container.get_children():
		if gate.get_meta("passed") or not gate.get_meta("tutorial", false):
			continue
		if best == null or gate.position.y > best.position.y:
			best = gate
	return best

func _tutorial_gate_blocked() -> bool:
	if not _tutorial_active:
		return false
	var gate := _next_tutorial_gate()
	if gate == null:
		return false
	var gap: float = chameleon_y_position - (gate.position.y + gate_thickness)
	return gap <= TUTORIAL_FREEZE_GAP and gate.get_meta("color_index") != current_color_index

func _update_tutorial_label() -> void:
	if _tutorial_active:
		var gate := _next_tutorial_gate()
		var taps: int = 0 if gate == null else posmod(int(gate.get_meta("color_index")) - current_color_index, colors.size())
		if taps >= 2:
			tutorial_label.text = "Tap twice!" if taps == 2 else "Tap %d times!" % taps
		elif taps == 1:
			tutorial_label.text = "Tap to change color"
		else:
			tutorial_label.text = "Match the gate's color"
		tutorial_label.visible = true
	elif _tutorial_msg_until > 0 and Time.get_ticks_msec() >= _tutorial_msg_until:
		_tutorial_msg_until = 0
		tutorial_label.visible = false

func _finish_tutorial() -> void:
	_tutorial_active = false
	GameState.tutorial_done = true
	GameState.save_data()
	Analytics.log_event("tutorial_complete")
	tutorial_label.text = "Nice! Keep going"
	tutorial_label.visible = true
	_tutorial_msg_until = Time.get_ticks_msec() + 1400

func _hide_tutorial() -> void:
	_tutorial_active = false
	_tutorial_msg_until = 0
	tutorial_label.visible = false

# keep_progress = true -> revive (skor/hız/renk korunur); false -> tam yeniden başlat
func _reset_field(keep_progress: bool) -> void:
	game_over = false
	_pending_gate = null
	if not keep_progress:
		_revive_grace_until = 0
		score = 0
		current_color_index = 0
		scroll_speed = 220.0
		gate_spawn_count = 0
		backdrop.energy_target = 0.0
	_hide_milestone()
	next_gate_y = -300.0
	last_spawned_gate = null
	_prev_gate_color = current_color_index

	for gate in gates_container.get_children():
		gate.queue_free()

	var screen_size = get_viewport_rect().size
	chameleon.position = Vector2(screen_size.x / 2.0, screen_size.y * 0.75)
	chameleon_y_position = chameleon.position.y
	chameleon.scale = Vector2.ONE
	chameleon.rotation = 0.0
	chameleon.modulate.a = 1.0
	chameleon.visible = true
	_cham_home = chameleon.position
	_shake = 0.0
	_idle_t = 0.0
	gates_container.position = Vector2.ZERO
	vignette.self_modulate = Color(1, 1, 1, 1)
	if _death_flash:
		_death_flash.color.a = 0.0
	update_chameleon_color(colors[current_color_index], false)

	score_label.text = str(score)
	score_label.scale = Vector2.ONE
	score_label.modulate = Color(1, 1, 1, 1)
	score_label.visible = true
	_hide_game_over_ui()
	pause_button.visible = true

	while not is_instance_valid(last_spawned_gate) or last_spawned_gate.position.y > -2600.0:
		spawn_gate(next_gate_y)
		next_gate_y -= get_next_spacing()

func check_retroactive_unlocks():
	if GameState.high_score >= SUNSET_UNLOCK_SCORE and 1 not in GameState.unlocked_themes:
		GameState.unlock_theme(1)
	if GameState.daily_streak >= 3 and 2 not in GameState.unlocked_themes:
		GameState.unlock_theme(2)

# ------------------------------------------------------------------ başlangıç ekranı

var _menu_skin_tween: Tween
var _menu_squash_tween: Tween

func _show_menu() -> void:
	_starting = false
	_kill_menu_tweens()
	chameleon.visible = false
	score_label.visible = false
	_hide_tutorial()
	themes_panel.visible = false
	start_panel.modulate.a = 1.0
	start_panel.visible = true
	menu_chameleon.visible = true
	menu_chameleon.scale = Vector2.ONE * MENU_CHAM_SCALE
	_menu_color_index = _menu_start_color()
	_menu_color_t = 0.0
	_layout_menu()
	setup_start_panel()
	_maybe_show_daily_reward()

func _layout_menu() -> void:
	var vs := get_viewport_rect().size
	_menu_center = Vector2(vs.x / 2.0, vs.y * 0.47)
	menu_rings.position = _menu_center
	if not _starting:
		menu_chameleon.position = _menu_center

func _menu_start_color() -> int:
	var t: int = GameState.active_theme
	return MENU_START_COLOR[t] if t >= 0 and t < MENU_START_COLOR.size() else 0

func _refresh_menu_hero() -> void:
	menu_rings.set_colors(colors)
	_menu_color_index = _menu_color_index % colors.size()
	_set_menu_color(_menu_color_index, false)

func _update_menu(delta: float) -> void:
	if not start_panel.visible or _starting:
		return
	_menu_t += delta
	menu_chameleon.position = _menu_center + Vector2(0.0, sin(_menu_t * 2.4) * 6.0)
	_menu_color_t += delta
	if _menu_color_t >= MENU_COLOR_INTERVAL:
		_menu_color_t = 0.0
		_menu_color_index = (_menu_color_index + 1) % colors.size()
		_set_menu_color(_menu_color_index, true)

# Menüdeki bukalemun sırayla temanın renklerine bürünür; aynı renkteki halka öne çıkar.
func _set_menu_color(index: int, animate: bool) -> void:
	menu_rings.highlight = index
	var c: Color = colors[index]
	if not animate:
		menu_chameleon.skin = c
		return
	_kill_menu_tweens()
	_menu_skin_tween = create_tween()
	_menu_skin_tween.tween_property(menu_chameleon, "skin", c, 0.15)
	menu_chameleon.scale = Vector2(1.12, 0.88) * MENU_CHAM_SCALE
	_menu_squash_tween = create_tween()
	_menu_squash_tween.tween_property(menu_chameleon, "scale", Vector2.ONE * MENU_CHAM_SCALE, 0.22) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _kill_menu_tweens() -> void:
	for t in [_menu_skin_tween, _menu_squash_tween]:
		if t and t.is_valid():
			t.kill()

func _start_tap_pulse(lbl: Label) -> void:
	var t := create_tween().set_loops()
	t.tween_property(lbl, "modulate:a", 0.45, 0.75).set_trans(Tween.TRANS_SINE)
	t.tween_property(lbl, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE)

func _is_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return false

# Ekranın boş herhangi bir yerine dokunmak oyunu başlatır (ayar/tema butonları kendi
# dokunuşlarını yutar, buraya ulaşmaz).
func _on_start_panel_input(event: InputEvent) -> void:
	if _is_tap(event):
		start_panel.accept_event()
		_begin_start()

# Menü bukalemunu, oyundaki bukalemunun yerine küçülerek iner; menü aynı anda solar.
func _begin_start() -> void:
	if _starting or game_started or waiting_for_ad or _rewarded_active:
		return
	_starting = true
	_kill_menu_tweens()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(start_panel, "modulate:a", 0.0, 0.25)
	tw.tween_property(menu_chameleon, "position", _cham_home, 0.38) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(menu_chameleon, "scale", Vector2.ONE, 0.38) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(menu_chameleon, "skin", colors[current_color_index], 0.2)
	tw.chain().tween_callback(_finish_start)

func _finish_start() -> void:
	menu_chameleon.visible = false
	chameleon.visible = true
	_starting = false
	start_game()
	start_panel.modulate.a = 1.0

func _open_themes(tab: String = "costumes") -> void:
	setup_start_panel()
	costume_shop.open(colors)
	_show_wardrobe_tab(tab)
	themes_panel.modulate.a = 0.0
	themes_panel.visible = true
	create_tween().tween_property(themes_panel, "modulate:a", 1.0, 0.18)

func _close_themes() -> void:
	themes_panel.visible = false
	setup_start_panel()   # sayaç / rozet satın alımlardan sonra güncellensin

func _on_themes_panel_input(event: InputEvent) -> void:
	if _is_tap(event):
		themes_panel.accept_event()
		_close_themes()

# ------------------------------------------------------------------ ateş böceği / Wardrobe

# Ekonomi arayüzü kodla kurulur; stil ve fontlar sahnedeki mevcut düğme ve
# etiketlerden kopyalanır (Themes paneli "Wardrobe" olur: Costumes + Themes sekmeleri).
func _build_economy_ui() -> void:
	var box: VBoxContainer = $UI/ThemesPanel/Box
	$UI/ThemesPanel/Box/ThemesTitle.text = "Wardrobe"
	box.add_theme_constant_override("separation", 18)
	# Wardrobe uzun; arkadaki menü yazıları (başlık, Tap to play) seçilmesin
	$UI/ThemesPanel/Dim.color.a = 0.96
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	_tab_costumes = _button_from(themes_done_button, "Costumes", Vector2(180, 56))
	_tab_themes = _button_from(themes_done_button, "Themes", Vector2(180, 56))
	_tab_costumes.pressed.connect(_show_wardrobe_tab.bind("costumes"))
	_tab_themes.pressed.connect(_show_wardrobe_tab.bind("themes"))
	tabs.add_child(_tab_costumes)
	tabs.add_child(_tab_themes)
	box.add_child(tabs)
	box.move_child(tabs, 1)
	costume_shop = CostumeShop.new()
	costume_shop.button_template = themes_done_button
	costume_shop.label_template = $UI/ThemesPanel/Box/ThemeRow/ThemeBox0/ThemeLabel0
	costume_shop.build()
	costume_shop.equipment_changed.connect(_apply_costumes)
	box.add_child(costume_shop)
	box.move_child(costume_shop, 2)

	# kilitli temaların altında koşul, dokununca altta uzun açıklama (metinler setup_start_panel'de)
	var name_tpl: Label = $UI/ThemesPanel/Box/ThemeRow/ThemeBox0/ThemeLabel0
	for i in theme_names.size():
		var req: Label = name_tpl.duplicate(0)
		req.text = ""
		req.add_theme_font_size_override("font_size", 18)
		req.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
		themes_panel.get_node("Box/ThemeRow/ThemeBox%d" % i).add_child(req)
		_theme_req.append(req)
	_theme_hint = name_tpl.duplicate(0)
	_theme_hint.text = ""
	_theme_hint.add_theme_font_size_override("font_size", 22)
	_theme_hint.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
	_theme_hint.modulate.a = 0.0
	var row: Control = $UI/ThemesPanel/Box/ThemeRow
	box.add_child(_theme_hint)
	box.move_child(_theme_hint, row.get_index() + 1)

	# giriş ekranı: sol üstte ateş böceği sayacı, Wardrobe düğmesinde "alınabilir" rozeti
	themes_button.text = "Wardrobe"
	_fly_counter = HBoxContainer.new()
	_fly_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly_counter.add_theme_constant_override("separation", 6)
	_fly_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_fly_counter.offset_left = 22.0
	_fly_counter.offset_top = 24.0
	_fly_counter.offset_right = 240.0
	_fly_counter.offset_bottom = 72.0
	var icon := FireflyIcon.new()
	icon.custom_minimum_size = Vector2(44, 44)
	_fly_counter.add_child(icon)
	_fly_counter_label = best_score_label.duplicate(0)
	_fly_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fly_counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fly_counter_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_fly_counter.add_child(_fly_counter_label)
	start_panel.add_child(_fly_counter)
	_wardrobe_badge = Panel.new()
	_wardrobe_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(1.0, 0.82, 0.25)
	bs.set_corner_radius_all(10)
	_wardrobe_badge.add_theme_stylebox_override("panel", bs)
	_wardrobe_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_wardrobe_badge.offset_left = -16.0
	_wardrobe_badge.offset_top = -4.0
	_wardrobe_badge.offset_right = 4.0
	_wardrobe_badge.offset_bottom = 16.0
	themes_button.add_child(_wardrobe_badge)

	# sonuç ekranı: "+18" ve yanında x2 ödüllü reklam düğmesi, altında sıradaki hedef.
	# Orta blok biraz yukarı alınır ve sıkılaştırılır ki alttaki "Tap to retry" ile
	# çakışmasın (taşarsa _fit_results_middle en önemsiz satırları gizler).
	results_middle.offset_top -= 40.0
	results_middle.offset_bottom -= 40.0
	results_middle.add_theme_constant_override("separation", 12)
	_fly_row = HBoxContainer.new()
	_fly_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_fly_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly_row.add_theme_constant_override("separation", 8)
	var ricon := FireflyIcon.new()
	ricon.custom_minimum_size = Vector2(48, 48)
	_fly_row.add_child(ricon)
	_fly_label = high_score_label.duplicate(0)
	_fly_label.visible = true
	_fly_label.add_theme_font_size_override("font_size", 40)
	_fly_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_fly_row.add_child(_fly_label)
	results_middle.add_child(_fly_row)
	results_middle.move_child(_fly_row, 1)
	_x2_button = _button_from(continue_button, "▶  x2", Vector2(150, 56))
	_x2_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_x2_button.add_theme_font_size_override("font_size", 26)
	_x2_button.pressed.connect(_on_x2_pressed)
	_x2_button.visible = false
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly_row.add_child(gap)
	_fly_row.add_child(_x2_button)
	_goal_label = streak_label.duplicate(0)
	results_middle.add_child(_goal_label)
	results_middle.move_child(_goal_label, 2)

	# günlük seri ödülü kartı (menünün üstünde, günün ilk açılışında)
	daily_panel = DailyRewardPanel.new()
	daily_panel.build($UI/ThemesPanel/Box/ThemesTitle, $UI/ThemesPanel/Box/ThemeRow/ThemeBox0/ThemeLabel0, continue_button)
	daily_panel.claimed.connect(_on_daily_claimed)
	reminders = Reminders.new()
	add_child(reminders)
	daily_panel.reminder_answer.connect(reminders.answer)
	$UI.add_child(daily_panel)

# Ödüllü reklam düğmesi: yazının soluna video kamerası simgesi (yazı rengiyle), oyuncu video
# izleyeceğini anlasın (2026-11-22; önce "▶" vardı, düz oynat düğmesi gibi görünüyordu).
# Simge yazının başındaki boşluklara çizilir: simge + yazı birlikte ortalı kalır.
const AD_ICON := preload("res://ad_icon.png")

func _add_ad_icon(b: Button) -> void:
	var font := b.get_theme_font("font")
	var fs := b.get_theme_font_size("font_size")
	var ih := fs * 0.7
	var iw := ih * AD_ICON.get_width() / AD_ICON.get_height()
	var gap := fs * 0.3
	var sp := maxf(font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 1.0)
	var label := b.text.replace("▶", "").strip_edges()
	b.text = " ".repeat(int(ceil((iw + gap) / sp))) + label
	var ic := TextureRect.new()
	ic.texture = AD_ICON
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.size = Vector2(iw, ih)
	ic.self_modulate = b.get_theme_color("font_color")
	b.add_child(ic)
	var place := func():
		var full := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ic.position = Vector2(roundf((b.size.x - full) / 2.0), roundf((b.size.y - ih) / 2.0))
	b.resized.connect(place)
	place.call()

func _button_from(template: Button, text: String, min_size: Vector2) -> Button:
	var b: Button = template.duplicate(0)
	b.text = text
	b.custom_minimum_size = min_size
	b.disabled = false
	b.visible = true
	return b

func _show_wardrobe_tab(tab: String) -> void:
	var costumes := tab == "costumes"
	costume_shop.visible = costumes
	$UI/ThemesPanel/Box/ThemeRow.visible = not costumes
	if _theme_hint != null:
		_theme_hint.visible = not costumes
	_refresh_unlock_neon_button()
	var hi := themes_done_button.get_theme_stylebox("hover")
	var lo := themes_done_button.get_theme_stylebox("normal")
	_tab_costumes.add_theme_stylebox_override("normal", hi if costumes else lo)
	_tab_themes.add_theme_stylebox_override("normal", lo if costumes else hi)

func _apply_costumes() -> void:
	for c: ChameleonBody in [chameleon, menu_chameleon]:
		c.head_item = GameState.equipped_head
		c.acc_item = GameState.equipped_acc
		c.aura_item = GameState.equipped_aura

# Koşu bitince (revive kararından sonra, sonuç ekranında bir kez): geçilen her
# kapı 1 ateş böceği, yeni rekor +10. Hemen kaydedilir; x2 reklamı aynı miktarı ekler.
func _award_run_fireflies(is_new_best: bool) -> void:
	_run_fireflies = score + (NEW_BEST_FIREFLY_BONUS if is_new_best else 0)
	_x2_claimed = false
	_fly_row.visible = _run_fireflies > 0
	if _run_fireflies > 0:
		GameState.fireflies += _run_fireflies
		GameState.save_data()
		Analytics.log_event("fireflies_earned", {"amount": _run_fireflies, "new_best": 1 if is_new_best else 0})
		_fly_label.text = "+0"
		create_tween().tween_method(
			func(v: float): _fly_label.text = "+%d" % int(round(v)),
			0.0, float(_run_fireflies), 0.6).set_delay(0.3)
	_refresh_x2_button()
	_refresh_goal_label()
	_fit_results_middle()

# Orta blok "Tap to retry"ye taşıyorsa (kısa ekran / büyük çentik) önce seri,
# sonra hedef satırını gizle — skor, ateş böceği ve açılan tema kartı kalır.
func _fit_results_middle() -> void:
	for lbl: Label in [streak_label, _goal_label]:
		await get_tree().process_frame
		if not results_panel.visible:
			return
		var limit: float = retry_label.get_global_rect().position.y - 12.0
		if results_middle.get_global_rect().end.y <= limit:
			return
		lbl.visible = false

func _refresh_x2_button() -> void:
	_x2_button.visible = _go_stage == "results" and not _x2_claimed and _run_fireflies > 0 		and rewarded_ready() and not _rewarded_active

func _on_x2_pressed() -> void:
	if _x2_claimed or not rewarded_ready() or _rewarded_active:
		return
	_show_rewarded("double_fireflies")

func _on_double_fireflies_granted() -> void:
	if _x2_claimed or _run_fireflies <= 0:
		return
	_x2_claimed = true
	GameState.fireflies += _run_fireflies
	GameState.save_data()
	Analytics.log_event("double_fireflies", {"amount": _run_fireflies})
	_fly_label.text = "+%d" % (_run_fireflies * 2)
	_pop_label(_fly_label, 1.4)
	_vibrate(30)
	_refresh_x2_button()
	_refresh_goal_label()
	_fit_results_middle()

# Günün ilk menü açılışında seri ödülü. Yeni oyuncuya ilk oyundan önce gösterilmez
# (önce oyunu tanısın); o günün ödülü bir sonraki menü açılışında gelir.
func _maybe_show_daily_reward() -> void:
	GameState.update_daily_streak()   # uygulama gece yarısını açık geçirdiyse
	if GameState.game_over_count > 0 and GameState.daily_reward_available():
		daily_panel.offer_reminder = reminders.should_ask()
		daily_panel.show_for(GameState.daily_reward_preview())

func _on_daily_claimed(r: Dictionary) -> void:
	Analytics.log_event("streak_reward", {"day": r["day"], "amount": r["amount"], "crown": 1 if r["crown"] else 0})
	if r["crown"]:
		Analytics.log_event("costume_unlocked", {"item": "crown", "source": "streak"})
	if r["neon"]:
		Analytics.log_event("theme_unlocked", {"theme": theme_names[2], "source": "streak"})
	_apply_costumes()
	setup_start_panel()
	_pop_label(_fly_counter_label, 1.5)
	reminders.refresh()          # bugünkü alındı: hatırlatma yarına kayar

# Sıradaki hedef: en ucuz alınmamış kostüm — "bir oyun daha" sebebi.
func _refresh_goal_label() -> void:
	# Sunset'e az kaldıysa kostüm hedefi yerine bu: "az kaldı" en güçlü tekrar sebebi.
	# Uzaktayken (skor < 50) gösterilmez — ulaşılmaz görünen hedef caydırır.
	var to_sunset: int = SUNSET_UNLOCK_SCORE - int(score)
	var near_sunset: bool = 1 not in GameState.unlocked_themes and to_sunset > 0 and to_sunset <= SUNSET_NEAR_MISS
	if _santa_new:                      # mevsimlik hediye her hedeften önce (x2 sonrası da kalır)
		_goal_label.add_theme_font_size_override("font_size", 30)
		_goal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
		_goal_label.visible = true
		_goal_label.text = "Free Santa Hat! Wear it in the Wardrobe"
		_goal_label.modulate = Color.WHITE
		get_tree().create_timer(0.7).timeout.connect(func():
			if _goal_label.visible and results_panel.visible:
				_pop_label(_goal_label, 1.25))
		return
	# seri satırının soluk stilini kopyalıyor; "az kaldı" göze çarpmalı: büyük ve tam opak
	_goal_label.add_theme_font_size_override("font_size", 32 if near_sunset else 24)
	_goal_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35) if near_sunset else Color(1, 1, 1, 0.65))
	if near_sunset:
		_goal_label.visible = true
		_goal_label.text = ("Only %d more point for Sunset!" if to_sunset == 1 else "Only %d more points for Sunset!") % to_sunset
		_goal_label.modulate = Color.WHITE
		get_tree().create_timer(0.7).timeout.connect(func():
			if _goal_label.visible and results_panel.visible:
				_pop_label(_goal_label, 1.25))
		return
	# rekor ilk hedeflerin altındaysa kostüm yerine skor hedefi: ilk oturumda ulaşılabilir
	# bir "başardım" anı (50 yeni oyuncuya uzak kalıyordu)
	for g: int in SCORE_GOALS:
		if GameState.high_score < g:
			_goal_label.visible = true
			_goal_label.text = "Next goal: reach %d!" % g
			_goal_label.modulate = Color.WHITE
			return
	var goal := Costumes.next_goal()
	_goal_label.visible = not goal.is_empty()
	if goal.is_empty():
		return
	if Costumes.any_affordable():
		_goal_label.text = "New costume ready in the Wardrobe!"
		_goal_label.modulate = Color(1.0, 0.88, 0.4)
	else:
		_goal_label.text = "%s: %d fireflies to go" % [goal["name"], goal["price"] - GameState.fireflies]
		_goal_label.modulate = Color(1, 1, 1, 1)

# ------------------------------------------------------------------ ayarlar

func _vibrate(ms: int) -> void:
	if GameState.vibration_enabled:
		Input.vibrate_handheld(ms)

func _apply_music() -> void:
	if music_player.stream == null:
		return
	if GameState.music_enabled:
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()

func _refresh_settings_ui() -> void:
	sound_button.set("is_on", GameState.sound_enabled)
	vibe_button.set("is_on", GameState.vibration_enabled)
	music_button.set("is_on", GameState.music_enabled)

func _on_sound_toggled() -> void:
	GameState.sound_enabled = not GameState.sound_enabled
	GameState.save_data()
	_refresh_settings_ui()

func _on_vibe_toggled() -> void:
	GameState.vibration_enabled = not GameState.vibration_enabled
	GameState.save_data()
	_refresh_settings_ui()
	if GameState.vibration_enabled:
		Input.vibrate_handheld(15)

func _on_music_toggled() -> void:
	GameState.music_enabled = not GameState.music_enabled
	GameState.save_data()
	_refresh_settings_ui()
	_apply_music()

# ------------------------------------------------------------------ duraklatma

func _on_pause_pressed() -> void:
	if not game_started or game_over:
		return
	get_tree().paused = true
	pause_panel.visible = true
	pause_button.visible = false

func _on_resume_pressed() -> void:
	get_tree().paused = false
	pause_panel.visible = false
	pause_button.visible = true

func _on_pause_menu_pressed() -> void:
	get_tree().paused = false
	pause_panel.visible = false
	_return_to_menu()

func _return_to_menu() -> void:
	game_started = false
	game_over = false
	can_restart = false
	_pending_gate = null
	_revive_grace_until = 0
	score = 0
	current_color_index = 0
	scroll_speed = 220.0
	gate_spawn_count = 0
	backdrop.energy_target = 0.0
	_hide_milestone()
	next_gate_y = -300.0
	last_spawned_gate = null
	_prev_gate_color = current_color_index
	_shake = 0.0
	_idle_t = 0.0

	for gate in gates_container.get_children():
		gate.queue_free()
	gates_container.position = Vector2.ZERO
	vignette.self_modulate = Color(1, 1, 1, 1)

	var screen_size = get_viewport_rect().size
	chameleon.position = Vector2(screen_size.x / 2.0, screen_size.y * 0.75)
	chameleon_y_position = chameleon.position.y
	chameleon.scale = Vector2.ONE
	chameleon.rotation = 0.0
	chameleon.modulate.a = 1.0
	_cham_home = chameleon.position
	update_chameleon_color(colors[current_color_index], false)

	score_label.text = "0"
	score_label.scale = Vector2.ONE
	score_label.modulate = Color(1, 1, 1, 1)
	score_label.visible = true
	_hide_game_over_ui()
	pause_button.visible = false
	_show_menu()
