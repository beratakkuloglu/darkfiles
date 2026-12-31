extends Node2D
## Blackstage - Vaka 1. Tüm oyun bu tek sahnede, vaka verisi data/case1.json içinde.
##
## Dünya "çizim pikseli" biriminde kurulur ve kamera 2x yakınlaştırır: ekran 640x360,
## dünya görünümü 320x180. Böylece 32x48 karakterler ve 344x192 PixelLab sahneleri aynı
## piksel boyutunda görünür. Arayüz (yazılar, paneller) 640x360 ekran biriminde kalır.

const VIEW_W := 640.0
const VIEW_H := 360.0
const ZOOM := 2.0
const WORLD_H := 180.0           # VIEW_H / ZOOM
const DEFAULT_FLOOR_Y := 168.0   # mekanda "floor_y" yoksa zemin çizgisi
const SPEED := 70.0
const INTERACT_RANGE := 22.0
const BAR_H := 30.0
const FEET_MARGIN := 8.0   # ayakların siyah bandın üstünde kalan boşluğu (dünya pikseli)
const CARD_W := 46.0              # kanıt tahtası kart ölçüsü
const CARD_H := 56.0              # alt/üst siyah bant yüksekliği (ekran birimi)
const TYPE_SPEED := 55.0         # daktilo efekti, saniyede karakter
const TEXT_SPEEDS := [0.55, 1.0, 1.8, 400.0]   # ayarlardaki yazı hızı çarpanı
## art/oscar.png sağa bakıyorsa true, sola bakıyorsa false yap.
const PLAYER_ART_FACES_RIGHT := true
## Yürüme şeridi (art/oscar_walk.png): yan yana eşit kareler, kare başına süre.
const WALK_FRAME_TIME := 0.10
const IDLE_FRAME_TIME := 0.7

# Palet: siyah, kahverengi, sarı
const C_BLACK := Color("#0f0b08")
const C_DARK := Color("#2b1d14")
const C_BROWN := Color("#5a3d2b")
const C_LIGHT := Color("#8a6a4f")
const C_YELLOW := Color("#e8c547")
const C_PALE := Color("#f2e3b3")
const C_PAPER := Color("#e9dcc0")

var data: Dictionary = {}
var case_no: int = 1   # yüklü vaka (data/case<N>.json)
var room_id: String = ""
var walk_min := 8.0
var walk_max := 336.0
var room_w: float = 320.0
var floor_y: float = DEFAULT_FLOOR_Y
var room_h: float = WORLD_H
var char_scale: float = 1.0   # hep 1.0: karakter ölçüsü sabit, mekan çizimleri ona uyar
var flags: Dictionary = {}
var clues: Dictionary = {}
var lab_done: Dictionary = {}
var deductions: Dictionary = {}
var pending_lab: Array = []
var eye_on: bool = false
var eye_uses: int = 3
var debt: int = 12480
var wrong_shows: int = 0
var wrong_press: int = 0   # yanlış okunan ifade
var right_reads: int = 0   # doğru okunan ifade
var final_hint_shown: bool = false
var hinted: Dictionary = {}
var looked: Dictionary = {}
var in_menu: bool = true

# Açılış sahnesi (data "cutscene": [{text, art?}])
var cut_panel: ColorRect
var cut_actors: Control
var cut_img: TextureRect
var cut_img_prev: TextureRect   # geçişte eski resim, yenisinin altında söner
var full_img: TextureRect       # oyun içi tam ekran resim (pencere, final)
var car_parked: bool = false
var arriving: bool = false      # haritadan arabayla gelindi; araba yanaşır, sonra inilir
var drive_road_nodes: Array = []  # yol katmanı (gündüz lambasız çizime döner)
var map_panel: Control          # şehir haritası
var map_hint: Label
var map_from_car: bool = false
var phase_running: bool = false
var tik_tween: Tween            # yalan tiki (portrede)
var lie_eye: TextureRect        # tikin üstünde yanıp sönen göz
var sol_panel: Control          # final çözüm sayfası
var sol_blanks: Array = []      # [{button, answer, word}]
var sol_selected: int = -1
var sol_pool: Control
var sol_result: Label
var sol_done: Callable
var wall_panel: Control         # Vesper duvarı    # müze önünde araba durmadan inilemez
var cut_text: Label
var cut_cards: Array = []
var cut_i: int = 0
var cut_tween: Tween
var cut_done: Callable = Callable()
var in_cutscene: bool = false

# Dünya
var room_layer: Node2D
var fx_layer: Node2D
var front_layer: Node2D        # oyuncunun önünde çizilenler (yoldaki araba)
var player: Node2D
var player_sprite: TextureRect
var walk_time: float = 0.0
var idle_time: float = 0.0
var idle_frames: Array = []
var walk_frames: Array = []
var camera: Camera2D
var target_x: float = -1.0
var pending_action: Callable = Callable()
var room_objects: Array = []
var bg_nodes: Array = []
var npc_anims: Array = []
var door_labels: Array = []      # [{label, x, data}] sadece yakındaki/üzerine gelinen kapının yazısı görünür
var anim_clock: float = 0.0
var maya_chat_idle := 0.0      # odada sakin geçen süre; dolunca Maya kendiliğinden laf atar
var maya_chat_cool := 20.0     # iki sohbet arası bekleme
# Ajan Maya Cole: Oscar'ı arkasından takip eder; tıklayınca ipucu verir.
var maya: TextureRect
var maya_x: float = 0.0
var obj_list: Array = []   # final sorgusu itirazları
var obj_i: int = 0
var obj_miss: int = 0
var obj_done: Callable = Callable()
var maya_walk: Array = []
var maya_idle: Array = []
var maya_moving: bool = false
var maya_script: bool = false     # true: Maya senaryoyla yürür, Oscar'ı takip etmez
var maya_target: float = 0.0
var maya_parked := false
var maya_speed: float = 1.0
var maya_cb: Callable = Callable()
var maya_hold: bool = false      # diyalogda Maya yerinde çakılı
var player_shadow: Polygon2D = null
var player_pose: Texture2D = null  # oturma gibi sabit poz (null: normal animasyon)
var in_car: bool = false
var drive_panel: Control
var drive_layers: Array = []      # [{node, speed, wrap}]
var drive_offset: float = 0.0
var driving: bool = false
var day_time: String = "gece"          # sabah / ogle / aksam / gece; yolculuklarda sırayla ilerler
var day_time_fresh: bool = false       # faz yeni sabah başlattı: ilk yolculuk saati ilerletmesin
var drives_today: int = 0             # ikinci gün yapılan yolculuk sayısı (her 2 yolculukta saat ilerler)
var drive_sky_nodes: Array = []        # yolculuk gökyüzü katmanları (saate göre değişir)
const DAY_ORDER := ["sabah", "ogle", "aksam", "gece"]
const DAY_NAMES := {"sabah": "Sabah", "ogle": "Öğlen", "aksam": "Akşam", "gece": "Gece"}
const DAY_TINT := {"sabah": Color(1.25, 1.12, 1.0), "ogle": Color(1.4, 1.35, 1.25), "aksam": Color(1.25, 0.9, 0.75), "gece": Color(1, 1, 1)}
var car_tween: Tween
var player_walking_script := false   # arabaya yürürken yürüme animasyonu
const EYE_TIME := 8.0
var eye_time: float = 0.0
var eye_bar: ColorRect
var quip_bag: Dictionary = {}     # tekrarsız rastgele replik torbaları
var npc_marks: Array = []         # [{data, mark}]
const CAR_SCALE := 1.0            # araba çizimi karakterlerle aynı ölçüde (PixelLab)
const CAR_WHEELS := [Vector2(30, 29), Vector2(102, 29)]  # araba.png'de teker merkezleri
var wheels: Array = []            # [{node, car, last_x, road}]
var wrong_accuse: int = 0
var summoned: String = ""
const CARD_MAX := 150.0   # ortaya gelen eşya resminin en uzun kenarı
var card_glow: Control
var card_glow_inner: Control
var card_glow_next := false
var card_glow_tw: Tween
var wires_open := false   # kablo paneli açıkken diyalog ilerlemez
var return_room: String = ""
var return_x: float = 0.0
var drive_street: Control
var drive_road: Control
var drive_road_car: Control
var drive_dir := 1.0   # 1 = sağa, -1 = sola (haritada hedef soldaysa)
var drive_street_car: Control

# Arayüz
var ui_root: Control
var msg_label: RichTextLabel
var debt_label: Label
var eye_button: Button
var notebook_button: Button
var accuse_hud: Button
var hover_label: Label
var dialog_panel: PanelContainer
var portrait_box: PanelContainer
var portrait: TextureRect
var name_label: Label
var dialog_text: RichTextLabel
var continue_label: Label
var dialog_choices: VBoxContainer
var notebook_panel: PanelContainer
var notebook_list: Control
var board_vbox: VBoxContainer   # kanıt ızgarası + "EŞYALAR" başlığı + eşya ızgarası
var item_header: Label
var item_list: GridContainer
var board_content: Control
var board_strings: Control
var board_preview: TextureRect
var board_cards: Dictionary = {}
var board_default_info: String = ""
var notebook_info: Label
var notebook_title: Label
var progress_label: Label
var tick_row: HBoxContainer      # gerekli sonuçlar: her biri için yeşil tik ya da boş kutu
var link_button: Button
var accuse_button: Button
var accuse_panel: PanelContainer
var accuse_list: VBoxContainer
var menu_panel: Control
## Atanabilir tuşlar (Ayarlar > Kontroller). user://settings.cfg [keys] bölümüne kaydedilir.
const DEFAULT_KEYS := {"left": KEY_A, "right": KEY_D, "interact": KEY_F, "interact2": KEY_E, "eye": KEY_Q, "notebook": KEY_TAB, "item": KEY_R, "notes": KEY_N, "fullscreen": KEY_F11}
const KEY_NAMES := [["left", "Sola yürü"], ["right", "Sağa yürü"], ["interact", "Etkileşim"], ["interact2", "Etkileşim (2)"], ["eye", "Oscar'ın Gözü"], ["notebook", "Kanıt tahtası"], ["notes", "Oscar'ın notları"], ["item", "Eşya seç (sıradaki)"], ["fullscreen", "Tam ekran"]]
var keys: Dictionary = DEFAULT_KEYS.duplicate()
var controls_panel: Control
var rebinding := ""             # tuşu değiştirilen eylem; boşsa bekleme yok
var rebind_buttons: Dictionary = {}
var case_panel: Control          # Vaka seç ekranı (Telltale tarzı)
var case_idx := 0
var case_widgets: Dictionary = {}
var fade_rect: ColorRect
var sfx: Dictionary = {}
const MUSIC_DB := -16.0
var music_player: AudioStreamPlayer
var static_player: AudioStreamPlayer
var radio_on := false
var ambient_once := false          # ortam sesi ara sahne için bir kez mi çalındı
var voice_player: AudioStreamPlayer   # kart seslendirmesi (sfx/voice/<ad>)
var music_key := ""
var music_tween: Tween

# Diyalog durumu
var line_queue: Array = []
var after_lines: Callable = Callable()
var busy: bool = true
var current_npc: String = ""
var select_mode: String = ""
var link_first: String = ""
var typing: bool = false
var type_acc: float = 0.0
var blip_count: int = 0
var msg_tween: Tween

# Ayarlar ve duraklatma
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://kayit.json"   # otomatik kayıt: kanıt bulununca, sonuç kartında ve oda değişince
var settings := {"music": 0.5, "sfx": 0.8, "fullscreen": true, "text_speed": 1, "atmosphere": true, "brightness": 0.5,
	"window_w": 0, "fill": false, "vsync": true, "max_fps": 0, "show_fps": false}
var pause_panel: Control
var settings_panel: Control
var atmo_dust: CPUParticles2D
var bright_add: ColorRect    # parlaklık ayarı: aydınlatma katmanı
var bright_dark: ColorRect   # parlaklık ayarı: karartma katmanı
var menu_button: Button
var menu_cont: Control            # ana menüdeki "Devam Et"
var paused: bool = false
var busy_before_pause: bool = false

# Eşya inceleme
const INSPECT_SIZE := 192.0
var inspect_panel: Control
var inspect_area: Control
var inspect_img: TextureRect
var inspect_card: Label
var inspect_spots: Control
var inspect_title: Label
var inspect_side_label: Label
var inspect_notes: Label
var inspect_flip: Button
var inspect_id: String = ""
var inspect_side: String = "front"
var inspect_done: Callable = Callable()
var card_img: TextureRect
var goals_label: Label
var goals_box: PanelContainer
var goals_acc := 0.0
var interjection_check := false  # yeni kanıt alındı: odadaki şüpheli hemen tepki versin
var pocket_bar: Control            # Oscar'ın üstünde açılan üç eşya kutusu (Distraint gibi)
var pocket_t := 0.0                # kutuların açık kalacağı süre
var pocket_top := 0                # kutularda görünen ilk sıra (0 = BOŞ)
var pocket_known: Array = []       # yeni gelen eşyayı fark etmek için
var pocket_sig := "?"
var pocket_dim: ColorRect          # kutular açıkken Oscar dışında her şey kararır
var held_item := ""              # eşya kullan: cepten seçilip dünyada bir şeye uygulanacak kanıt/eşya
var used_item := ""              # son kullanılan eşya ("consume": true onu düşürür)
var maya_bag := 0                # Maya ile bağ (gizli sayaç, vakadan vakaya taşınır)
var maya_bag_base := 0           # vaka başında önceki vakalardan gelen bağ
var maya_hint_asked: Dictionary = {}  # ipucu anahtarı -> kaç kez soruldu (1: belirsiz, 2+: net)
var puzzle_tick: Callable = Callable()   # açık bulmaca panelinin kare güncellemesi
var ambient_player: AudioStreamPlayer
var ambient_key := ""
var step_acc := 0.0                # ayak sesi için yürünen mesafe
var key_click_t := 0.0             # son daktilo tuşu sesinden beri geçen süre
var cut_chars_shown := 0
var next_door_sfx := ""
var puzzle_key: Callable = Callable()    # açık bulmaca paneli klavyeyi kendisi alır
var held_label: RichTextLabel
var notice_label: Label
var combine_button: Button
var found_details: Dictionary = {}
var notebook_selected: String = ""
var notebook_inspect_btn: Button

# Konuşma portreleri (büyük, parlayan; Oscar solda, karşısındaki sağda)
const BIG_PORTRAIT_SCALE := 3.0
const BIG_PORTRAIT_ROWS := 34
var big_portraits: Dictionary = {}   # "left" / "right" -> {"root", "img", "glow", "key", "tween"}


func _ready() -> void:
	case_no = int(Engine.get_meta("case_no", 1))
	var f := FileAccess.open("res://data/case%d.json" % case_no, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	_fold_optional_rooms()
	day_time = str(data.get("day_time", "gece"))   # vaka günün hangi saatinde başlıyor (Vaka 3: akşam)
	_load_progress()
	# Araba içi çizimi varsa ipuçları torpido/bagajda; yoksa otoparktaki arabada.
	if ResourceLoader.exists("res://art/rooms/araba_ic.png"):
		flags["has_car_art"] = true
	room_layer = Node2D.new()
	add_child(room_layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)
	_build_player()
	front_layer = Node2D.new()
	add_child(front_layer)
	pocket_dim = ColorRect.new()
	pocket_dim.color = Color(0, 0, 0, 0.86)
	pocket_dim.size = Vector2(VIEW_W, VIEW_H) * 3.0
	pocket_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pocket_dim.z_index = 90
	pocket_dim.visible = false
	add_child(pocket_dim)
	_build_atmosphere()
	_build_ui()
	_build_sfx()
	load_room(str(data["start_room"]), float(data["start_x"]))
	_build_menu()
	if Engine.has_meta("autostart"):
		# Vaka seçiminde başka bir vaka seçildi: o vakanın verisiyle yeniden yüklendik, doğrudan başla.
		Engine.remove_meta("autostart")
		_start_game.call_deferred()
	elif Engine.has_meta("autocontinue"):
		Engine.remove_meta("autocontinue")
		_continue_game.call_deferred()
	elif Engine.has_meta("open_cases"):
		# Vaka bitti: oyun baştan yüklendi, doğrudan vaka seçim ekranı açılsın.
		Engine.remove_meta("open_cases")
		_open_case_select.call_deferred()
	elif not Engine.has_meta("intro_done"):
		_play_intro()
	Engine.set_meta("intro_done", true)


# ================================================================ kurulum

func _build_player() -> void:
	var mtex := _art("maya")
	if mtex:
		maya = _child_tex(self, Vector2.ZERO, mtex)
		maya.pivot_offset = Vector2(mtex.get_width() / 2.0, mtex.get_height())
		maya_walk = _strip_frames(_art("maya_walk"), mtex.get_width())
		maya_idle = _strip_frames(_art("maya_idle"), mtex.get_width())
		if maya_idle.is_empty():
			maya_idle = [mtex]
	if maya:
		_add_shadow(maya, Vector2(mtex.get_width() / 2.0, mtex.get_height() - 0.5), true)
	player = Node2D.new()
	add_child(player)
	player_shadow = _add_shadow(player, Vector2(0, -0.5), false)
	var tex := _art("oscar")
	if tex:
		player_sprite = _child_tex(player, Vector2(-tex.get_width() / 2.0, -tex.get_height()), tex)
		walk_frames = _strip_frames(_art("oscar_walk"), tex.get_width())
		idle_frames = _strip_frames(_art("oscar_idle"), tex.get_width())
		if idle_frames.is_empty():
			idle_frames = [tex]
	else:
		_child_rect(player, Vector2(-8, -44), Vector2(16, 44), C_PALE)
	camera = Camera2D.new()
	camera.zoom = Vector2(ZOOM, ZOOM)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_bottom = int(WORLD_H)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	player.add_child(camera)
	camera.make_current()


## Ayak altına yumuşak, yarı saydam bir gölge: karakterler zemine bassın, havada durmasın.
func _add_shadow(parent: CanvasItem, center: Vector2, behind: bool) -> Polygon2D:
	var sh := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 2.0))
	sh.polygon = pts
	sh.color = Color(0, 0, 0, 0.38)
	sh.position = center
	sh.show_behind_parent = behind
	parent.add_child(sh)
	return sh


## Yan yana eşit karelerden oluşan bir şeridi karelere böler.
func _strip_frames(sheet: Texture2D, frame_w: int) -> Array:
	var out: Array = []
	if sheet == null or frame_w <= 0:
		return out
	var count: int = int(sheet.get_width() / frame_w)
	for i in range(count):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * frame_w, 0, frame_w, sheet.get_height())
		out.append(at)
	return out


func _child_rect(parent: Node, pos: Vector2, sz: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## art/<anahtar>.png varsa kutu yerine o çizim kullanılır.
func _art(key: String) -> Texture2D:
	var p := "res://art/" + key + ".png"
	if ResourceLoader.exists(p):
		return load(p)
	# Çizimi henüz gelmemiş karakter: vaka verisindeki "art_fallback" geçici olarak başka bir çizimi kullanır
	# (ör. "nina" -> "vivian"; nina_walk -> vivian_walk). Gerçek çizim gelince kendiliğinden o kullanılır.
	var fb: Dictionary = data.get("art_fallback", {})
	if not fb.is_empty():
		# Tam anahtar eşlemesi (ör. "items/kesik_ip": "items/kol2"); arka yüz "_back" de aynı eşlemeye gider.
		for suf in ["", "_back"]:
			var k0: String = key.trim_suffix(suf) if suf != "" else key
			if (suf == "" or key.ends_with(suf)) and fb.has(k0):
				var alt0: String = "res://art/" + str(fb[k0]) + str(suf) + ".png"
				if ResourceLoader.exists(alt0):
					return load(alt0)
		var base := key.get_slice("_", 0)
		# Karakterin kendi duruş çizimi geldiyse eksik kareler için başkasının çizimine dönülmez.
		if fb.has(base) and not ResourceLoader.exists("res://art/" + base + ".png"):
			var alt := str(fb[base]) + key.substr(base.length())
			if ResourceLoader.exists("res://art/" + alt + ".png"):
				return load("res://art/" + alt + ".png")
	return null


func _child_tex(parent: Node, pos: Vector2, tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.position = pos
	t.size = tex.get_size()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _build_atmosphere() -> void:
	# Vinyet: kenarları karartan radyal gradyan (dosya gerekmez)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.02, 0.01, 0.0, 0.75))
	g.add_point(0.55, Color(0, 0, 0, 0.05))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 128
	gt.height = 72
	var v := TextureRect.new()
	v.texture = gt
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.size = Vector2(VIEW_W, VIEW_H)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(v)

	# Parlaklık ayarı (göz yormasın): sahnenin üstüne ekleyen ya da karartan iki katman.
	bright_add = ColorRect.new()
	bright_add.size = Vector2(VIEW_W, VIEW_H)
	bright_add.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bright_add.material = addm
	layer.add_child(bright_add)
	bright_dark = ColorRect.new()
	bright_dark.size = Vector2(VIEW_W, VIEW_H)
	bright_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bright_dark)

	# Havada süzülen toz
	var dust := CPUParticles2D.new()
	atmo_dust = dust
	dust.amount = 40
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(VIEW_W / 2.0, VIEW_H / 2.0)
	dust.position = Vector2(VIEW_W / 2.0, VIEW_H / 2.0)
	dust.direction = Vector2(1, -0.2)
	dust.spread = 60.0
	dust.gravity = Vector2(0, 1.5)
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 6.0
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 2.0
	dust.color = Color(0.95, 0.89, 0.7, 0.18)
	layer.add_child(dust)


## Diyalog ve arayüz: daktilo yazısı (Courier Prime Bold, OFL, Türkçe karakterli). Ekran çözünürlüğünde net çizilir.
## Diyalog ve arayüz yazısı: Source Serif 4 SemiBold (OFL). Uzun okumada göz yormaz.
func _ui_font() -> Font:
	var p := "res://fonts/SourceSerif4-SemiBold.ttf"
	if not ResourceLoader.exists(p):
		return _type_font()
	var f: FontFile = load(p)
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	return f


## Daktilo yazısı (Courier Prime Bold): sadece notlar, not kartları ve bilgisayar ekranı.
func _type_font() -> Font:
	var p := "res://fonts/CourierPrime-Bold.ttf"
	if not ResourceLoader.exists(p):
		return null
	var f: FontFile = load(p)
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	return f


## Dünyadaki yazılar (kapı tabelaları) için MSDF Libre Franklin: kamera yakınlaştırınca bulanıklaşmaz.
var _wfont: Font = null
func _world_font() -> Font:
	if _wfont == null:
		var p := "res://fonts/LibreFranklin-ExtraBold.ttf"
		if not ResourceLoader.exists(p):
			return null
		var f := (load(p) as FontFile).duplicate() as FontFile
		f.multichannel_signed_distance_field = true
		f.msdf_pixel_range = 16
		f.msdf_size = 48
		_wfont = f
	return _wfont


## Başlık yazısı (Libre Franklin ExtraBold, OFL): kalın, dar dizi jeneriği havası. Başlıklar ve menü.
func _title_font() -> Font:
	var p := "res://fonts/LibreFranklin-ExtraBold.ttf"
	if not ResourceLoader.exists(p):
		return null
	var f: FontFile = load(p)
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_NONE
	return f


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = _ui_font()
	th.default_font_size = 11

	# 2003 dosya odası havası: koyu deri panel, pirinç çerçeve, gölge.
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.07, 0.05, 0.035, 0.96)
	panel.border_color = Color("#9c7a3c")
	panel.set_border_width_all(2)
	panel.border_width_top = 3
	panel.set_content_margin_all(12)
	panel.shadow_color = Color(0, 0, 0, 0.7)
	panel.shadow_size = 6
	panel.shadow_offset = Vector2(3, 4)
	th.set_stylebox("panel", "PanelContainer", panel)

	# Kabartmalı (bevel) butonlar: üst kenar açık, alt kenar koyu, basınca içeri göçer.
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color("#3a281b")
	btn.border_color = Color("#6b4e2e")
	btn.set_border_width_all(1)
	btn.border_width_bottom = 3
	btn.content_margin_left = 10
	btn.content_margin_right = 10
	btn.content_margin_top = 3
	btn.content_margin_bottom = 2
	btn.shadow_color = Color(0, 0, 0, 0.5)
	btn.shadow_size = 2
	btn.shadow_offset = Vector2(1, 2)
	var btn_hover := btn.duplicate() as StyleBoxFlat
	btn_hover.border_color = C_YELLOW
	btn_hover.bg_color = Color("#4a3423")
	var btn_pressed := btn.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color("#2b1d14")
	btn_pressed.border_color = C_YELLOW
	btn_pressed.border_width_bottom = 1
	btn_pressed.border_width_top = 3
	btn_pressed.shadow_size = 0
	var btn_disabled := btn.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.1, 0.07, 0.05)
	th.set_stylebox("normal", "Button", btn)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_pressed)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("disabled", "Button", btn_disabled)
	th.set_color("font_color", "Button", C_PALE)
	th.set_color("font_hover_color", "Button", C_YELLOW)
	th.set_color("font_pressed_color", "Button", C_YELLOW)
	th.set_color("font_focus_color", "Button", C_PALE)
	th.set_color("font_color", "Label", C_PALE)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.8))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)
	th.set_constant("separation", "VBoxContainer", 4)
	th.set_constant("separation", "HBoxContainer", 10)
	return th


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui_root = Control.new()
	ui_root.size = Vector2(VIEW_W, VIEW_H)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = _make_theme()
	layer.add_child(ui_root)
	# Sinematik siyah bantlar (alt ve üst); HUD alttaki bandın içinde durur.
	for y in [0.0, VIEW_H - BAR_H]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.position = Vector2(0, y)
		bar.size = Vector2(VIEW_W, BAR_H)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(bar)

	msg_label = _make_rich(12, C_YELLOW)
	msg_label.position = Vector2(0, BAR_H + 6)
	msg_label.size = Vector2(VIEW_W, 24)
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(msg_label)

	debt_label = Label.new()
	debt_label.position = Vector2(VIEW_W - 200, 10)
	debt_label.size = Vector2(190, 20)
	debt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_root.add_child(debt_label)
	_update_debt()

	notebook_button = _hud_button("ui/icon_notebook", "Defter", _key_name("notebook"))
	notebook_button.position = Vector2(VIEW_W - 100, 2)
	notebook_button.pressed.connect(func(): open_notebook(""))
	ui_root.add_child(notebook_button)
	notes_button = _hud_button("", "Notlar", _key_name("notes"))
	notes_button.position = Vector2(VIEW_W - 162, 2)
	notes_button.pressed.connect(func(): open_notes())
	ui_root.add_child(notes_button)

	eye_bar = ColorRect.new()
	eye_bar.color = Color(1, 1, 1, 0.9)
	eye_bar.size = Vector2(300, 3)
	eye_bar.position = Vector2(VIEW_W / 2.0 - 150, BAR_H + 3)
	eye_bar.visible = false
	eye_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(eye_bar)
	eye_button = _hud_button("ui/icon_eye", "Göz", _key_name("eye"))
	eye_button.position = Vector2(VIEW_W - 64, 2)
	eye_button.pressed.connect(toggle_eye)
	ui_root.add_child(eye_button)
	_update_eye_button()

	pocket_bar = Control.new()
	pocket_bar.size = Vector2(POCKET_BOX, POCKET_BOX * 3 + POCKET_GAP * 2)
	pocket_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pocket_bar.visible = false
	ui_root.add_child(pocket_bar)

	accuse_hud = Button.new()
	accuse_hud.text = "SUÇLA"
	accuse_hud.position = Vector2(VIEW_W / 2.0 - 30, 2)
	accuse_hud.add_theme_color_override("font_color", C_YELLOW)
	accuse_hud.visible = false
	accuse_hud.pressed.connect(func():
		if busy:
			return
		busy = true
		_open_accuse())
	ui_root.add_child(accuse_hud)

	hover_label = Label.new()
	hover_label.add_theme_color_override("font_color", C_YELLOW)
	hover_label.visible = false
	ui_root.add_child(hover_label)

	_build_big_portraits()

	# Diyalog kutusu: portre + isim + metin + seçenekler
	dialog_panel = PanelContainer.new()
	# Daha dar ve alçak kutu: sahne görünsün.
	dialog_panel.position = Vector2(70, 250)
	dialog_panel.custom_minimum_size = Vector2(VIEW_W - 140, 0)
	var dps := StyleBoxFlat.new()
	dps.bg_color = Color(0.06, 0.045, 0.03, 0.9)
	dps.border_color = C_YELLOW.darkened(0.25)
	dps.set_border_width_all(1)
	dps.content_margin_left = 8
	dps.content_margin_right = 8
	dps.content_margin_top = 5
	dps.content_margin_bottom = 4
	dialog_panel.add_theme_stylebox_override("panel", dps)
	dialog_panel.visible = false
	dialog_panel.gui_input.connect(_on_dialog_input)
	ui_root.add_child(dialog_panel)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_panel.add_child(hb)
	portrait_box = PanelContainer.new()
	portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = C_DARK
	pstyle.border_color = C_YELLOW
	pstyle.set_border_width_all(1)
	pstyle.set_content_margin_all(2)
	portrait_box.add_theme_stylebox_override("panel", pstyle)
	portrait_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(portrait_box)
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(44, 44)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_box.add_child(portrait)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	name_label = Label.new()
	# Konuşanın adı: kutusuz, başlık fontuyla sarı yazı + koyu kontur (jenerik havası).
	var ntf := _title_font()
	if ntf:
		name_label.add_theme_font_override("font", ntf)
	name_label.add_theme_color_override("font_color", C_YELLOW)
	name_label.add_theme_color_override("font_outline_color", C_BLACK)
	name_label.add_theme_constant_override("outline_size", 3)
	name_label.add_theme_constant_override("shadow_offset_x", 0)
	name_label.add_theme_constant_override("shadow_offset_y", 0)
	name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_label.add_theme_font_size_override("font_size", 10)
	vb.add_child(name_label)
	dialog_text = _make_rich(10, C_PALE)
	dialog_text.custom_minimum_size = Vector2(VIEW_W - 170, 22)
	dialog_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(dialog_text)
	dialog_choices = VBoxContainer.new()
	dialog_choices.add_theme_constant_override("separation", 1)
	vb.add_child(dialog_choices)
	continue_label = Label.new()
	continue_label.text = "tıkla / boşluk"
	continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_label.add_theme_color_override("font_color", C_LIGHT)
	continue_label.add_theme_font_size_override("font_size", 7)
	vb.add_child(continue_label)

	# Defter: mantar pano. Kanıtlar raptiyeli polaroidler, bağlantılar kırmızı ip.
	notebook_panel = PanelContainer.new()
	notebook_panel.position = Vector2(8, 8)
	notebook_panel.custom_minimum_size = Vector2(VIEW_W - 16, VIEW_H - 16)
	notebook_panel.visible = false
	notebook_panel.add_theme_stylebox_override("panel", _board_style())
	ui_root.add_child(notebook_panel)
	var nhb := HBoxContainer.new()
	nhb.add_theme_constant_override("separation", 10)
	notebook_panel.add_child(nhb)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(392, 0)
	nhb.add_child(left)
	var case_lb := Label.new()
	case_lb.text = str(data.get("case_name", "")).to_upper()
	case_lb.add_theme_font_size_override("font_size", 13)
	case_lb.add_theme_color_override("font_color", C_PALE)   # mantar panoda sarı okunmuyordu
	case_lb.add_theme_color_override("font_outline_color", Color("#1a120c"))
	case_lb.add_theme_constant_override("outline_size", 5)
	case_lb.add_theme_constant_override("shadow_offset_x", 0)
	case_lb.add_theme_constant_override("shadow_offset_y", 0)
	left.add_child(case_lb)
	var glow := case_lb.create_tween().set_loops()
	glow.tween_property(case_lb, "modulate", Color(1.25, 1.2, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
	glow.tween_property(case_lb, "modulate", Color(1, 1, 1), 0.9).set_trans(Tween.TRANS_SINE)
	notebook_title = Label.new()
	notebook_title.add_theme_color_override("font_color", C_PALE)
	notebook_title.add_theme_font_size_override("font_size", 11)
	notebook_title.add_theme_constant_override("shadow_offset_x", 2)
	notebook_title.add_theme_constant_override("shadow_offset_y", 2)
	left.add_child(notebook_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(392, 274)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	board_content = Control.new()
	scroll.add_child(board_content)
	# Kanıtlar üstte, eşyalar altta ayrı başlıkla (Berat: eşyalar kanıtlarla karışıyordu).
	board_vbox = VBoxContainer.new()
	board_vbox.position = Vector2(6, 6)
	board_vbox.add_theme_constant_override("separation", 6)
	board_content.add_child(board_vbox)
	notebook_list = GridContainer.new()
	(notebook_list as GridContainer).columns = 7
	notebook_list.add_theme_constant_override("h_separation", 6)
	notebook_list.add_theme_constant_override("v_separation", 8)
	board_vbox.add_child(notebook_list)
	item_header = Label.new()
	item_header.text = "EŞYALAR"
	item_header.add_theme_font_size_override("font_size", 10)
	item_header.add_theme_color_override("font_color", C_PALE)
	item_header.add_theme_color_override("font_outline_color", Color("#1a120c"))
	item_header.add_theme_constant_override("outline_size", 4)
	board_vbox.add_child(item_header)
	item_list = GridContainer.new()
	item_list.columns = 7
	item_list.add_theme_constant_override("h_separation", 6)
	item_list.add_theme_constant_override("v_separation", 8)
	board_vbox.add_child(item_list)
	board_strings = Control.new()
	board_strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_content.add_child(board_strings)

	# Sağda manila dosya kağıdı
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color("#d8c493")
	pst.border_color = Color("#8a6a3a")
	pst.set_border_width_all(1)
	pst.set_content_margin_all(8)
	pst.shadow_color = Color(0, 0, 0, 0.5)
	pst.shadow_size = 4
	pst.shadow_offset = Vector2(2, 3)
	paper.add_theme_stylebox_override("panel", pst)
	nhb.add_child(paper)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	paper.add_child(right)
	progress_label = Label.new()
	progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress_label.custom_minimum_size = Vector2(190, 0)
	_paper_label(progress_label, 11, Color("#7a1f12"))
	right.add_child(progress_label)
	tick_row = HBoxContainer.new()
	tick_row.add_theme_constant_override("separation", 3)
	right.add_child(tick_row)
	board_preview = TextureRect.new()
	board_preview.custom_minimum_size = Vector2(190, 72)
	board_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(board_preview)
	var info_scroll := ScrollContainer.new()
	info_scroll.custom_minimum_size = Vector2(190, 86)
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(info_scroll)
	notebook_info = Label.new()
	notebook_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notebook_info.custom_minimum_size = Vector2(180, 0)
	_paper_label(notebook_info, 11, Color("#2b1d14"))
	info_scroll.add_child(notebook_info)
	var notes_btn := Button.new()
	notes_btn.text = "Oscar'ın notları"
	notes_btn.pressed.connect(func():
		_sfx("click")
		open_notes())
	right.add_child(notes_btn)
	var hint_btn := Button.new()
	hint_btn.text = "Maya'ya sor (ipucu)"
	hint_btn.pressed.connect(func():
		_sfx("click")
		board_preview.texture = null
		board_preview.visible = false
		notebook_info.text = _hint_text())
	right.add_child(hint_btn)
	notebook_inspect_btn = Button.new()
	notebook_inspect_btn.text = "Yakından incele"
	notebook_inspect_btn.visible = false
	notebook_inspect_btn.pressed.connect(func():
		if notebook_selected != "":
			var sel := notebook_selected
			open_inspect(sel, func(): notebook_info.text = _clue_text(sel)))
	right.add_child(notebook_inspect_btn)
	combine_button = Button.new()
	combine_button.text = "Başka bir şeyle birleştir"
	combine_button.visible = false
	combine_button.pressed.connect(func():
		if notebook_selected != "":
			_sfx("click")
			var first := notebook_selected
			select_mode = "combine"
			link_first = first
			_fill_notebook(str(data["clues"][first]["name"]) + " elinde. Neyle birleştireceksin?"))
	right.add_child(combine_button)
	link_button = Button.new()
	link_button.text = "İki kanıtı iple bağla"
	link_button.pressed.connect(_start_link)
	right.add_child(link_button)
	accuse_button = Button.new()
	accuse_button.text = "Sorgu odasına git ve suçla"
	accuse_button.add_theme_color_override("font_color", C_YELLOW)
	accuse_button.pressed.connect(_open_accuse)
	right.add_child(accuse_button)
	var close_btn := Button.new()
	close_btn.text = "Kapat"
	_keycap_button(close_btn, "tab")
	close_btn.pressed.connect(_close_notebook)
	right.add_child(close_btn)

	# Suçlama
	accuse_panel = PanelContainer.new()
	accuse_panel.position = Vector2(190, 70)
	accuse_panel.custom_minimum_size = Vector2(260, 0)
	accuse_panel.visible = false
	ui_root.add_child(accuse_panel)
	accuse_list = VBoxContainer.new()
	accuse_panel.add_child(accuse_list)

	# Menü: üç çizgili (hamburger) simge, yazısız.
	menu_button = _hud_button("", "", "")
	menu_button.custom_minimum_size = Vector2(20, BAR_H - 4)
	menu_button.size = Vector2(20, BAR_H - 4)
	menu_button.position = Vector2(8, 2)
	menu_button.tooltip_text = "Menü (Esc)"
	for i in 3:
		var ln := ColorRect.new()
		ln.color = C_LIGHT
		ln.size = Vector2(14, 2)
		ln.position = Vector2(3, (BAR_H - 4) / 2.0 - 5.0 + i * 4.0)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_button.add_child(ln)
	menu_button.mouse_entered.connect(func():
		for c in menu_button.get_children():
			(c as ColorRect).color = C_YELLOW)
	menu_button.mouse_exited.connect(func():
		for c in menu_button.get_children():
			(c as ColorRect).color = C_LIGHT)
	menu_button.pressed.connect(open_pause)
	ui_root.add_child(menu_button)

	_build_inspect()
	_build_goals()

	# Sahne geçişi için kararma (her şeyin üstünde)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 10
	add_child(fade_layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.size = Vector2(VIEW_W, VIEW_H)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade_rect)


func _build_menu() -> void:
	menu_panel = Control.new()
	menu_panel.size = Vector2(VIEW_W, VIEW_H)
	menu_panel.clip_contents = true
	ui_root.add_child(menu_panel)
	var under := ColorRect.new()
	under.color = C_BLACK
	under.size = Vector2(VIEW_W, VIEW_H)
	menu_panel.add_child(under)
	# Arka plan: yağmurlu müze önü, yavaşça yaklaşan kamera (Ken Burns).
	var bgt := _art("ui/menu_bg")
	if bgt == null:
		bgt = _art("rooms/oscar_ofis")
	if bgt == null:
		bgt = _art("rooms/muze_onu")
	if bgt:
		var bg := TextureRect.new()
		bg.texture = bgt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.size = Vector2(VIEW_W, VIEW_H)
		bg.pivot_offset = Vector2(VIEW_W * 0.7, VIEW_H * 0.5)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_panel.add_child(bg)
		var kb := bg.create_tween().set_loops()
		kb.tween_property(bg, "scale", Vector2(1.12, 1.12), 18.0).set_trans(Tween.TRANS_SINE)
		kb.tween_property(bg, "scale", Vector2.ONE, 18.0).set_trans(Tween.TRANS_SINE)
	# Soldan sağa koyulaşan perde: yazılar okunur, sağda müze görünür.
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.01, 0.94))
	g.set_color(1, Color(0.03, 0.02, 0.01, 0.15))
	g.add_point(0.45, Color(0.03, 0.02, 0.01, 0.78))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.size = Vector2(VIEW_W, VIEW_H)
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(shade)
	# Yağmur
	var rain := CPUParticles2D.new()
	rain.amount = 220
	rain.lifetime = 0.7
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(VIEW_W * 0.6, 2)
	rain.position = Vector2(VIEW_W / 2.0 + 40, -8)
	rain.direction = Vector2(-0.18, 1)
	rain.spread = 1.5
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 520.0
	rain.initial_velocity_max = 600.0
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 1.0
	rain.color = Color(0.8, 0.75, 0.62, 0.28)
	_rain_quality(rain)
	menu_panel.add_child(rain)
	# Arada bir şimşek
	var flash := ColorRect.new()
	flash.color = Color(0.95, 0.92, 0.8, 0.0)
	flash.size = Vector2(VIEW_W, VIEW_H)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(flash)
	var ft := flash.create_tween().set_loops()
	ft.tween_interval(7.0)
	ft.tween_property(flash, "color:a", 0.22, 0.05)
	ft.tween_property(flash, "color:a", 0.0, 0.1)
	ft.tween_property(flash, "color:a", 0.14, 0.05)
	ft.tween_property(flash, "color:a", 0.0, 0.5)
	ft.tween_interval(4.0)

	var tf := _title_font()
	# Logo: yazı ve lambanın altındaki adam ayrı katman (siyah zemin toplamalı çizimde kaybolur), sadece lamba titrer.
	if _art("ui/logo_yazi") and _art("ui/logo_isik"):
		var logo := Control.new()
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.position = LOGO_MENU_POS
		logo.scale = Vector2.ONE * LOGO_MENU_SCALE
		menu_panel.add_child(logo)
		_logo_layer(logo, "ui/logo_yazi")
		var lamp := _logo_layer(logo, "ui/logo_isik")
		var lf := lamp.create_tween().set_loops()
		lf.tween_interval(3.2)
		lf.tween_property(lamp, "modulate:a", 0.35, 0.04)
		lf.tween_property(lamp, "modulate:a", 1.0, 0.04)
		lf.tween_property(lamp, "modulate:a", 0.6, 0.05)
		lf.tween_property(lamp, "modulate:a", 1.0, 0.08)
	else:
		var title := Label.new()
		title.text = "BLACKSTAGE"
		title.position = Vector2(44, 62)
		title.size = Vector2(360, 56)
		title.add_theme_font_size_override("font_size", 52)
		if tf:
			title.add_theme_font_override("font", tf)
		title.add_theme_color_override("font_color", C_YELLOW)
		title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		title.add_theme_constant_override("shadow_offset_x", 3)
		title.add_theme_constant_override("shadow_offset_y", 3)
		menu_panel.add_child(title)
		# Eski neon tabela gibi ara ara titreyen başlık
		var fl := title.create_tween().set_loops()
		fl.tween_interval(3.2)
		fl.tween_property(title, "modulate:a", 0.35, 0.04)
		fl.tween_property(title, "modulate:a", 1.0, 0.04)
		fl.tween_property(title, "modulate:a", 0.6, 0.05)
		fl.tween_property(title, "modulate:a", 1.0, 0.08)
		var line := ColorRect.new()
		line.color = C_YELLOW
		line.position = Vector2(46, 122)
		line.size = Vector2(0, 2)
		menu_panel.add_child(line)
		line.create_tween().tween_property(line, "size:x", 210.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Başlığın altında Oscar'ın kısa ön hikayesi (vaka adı Vaka seç ekranında).
	var sub := Label.new()
	sub.text = "Eski bir sihirbazın son numarası: gerçeği bulmak."
	sub.position = Vector2(46, 128)
	sub.size = Vector2(330, 16)
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", C_PALE)
	menu_panel.add_child(sub)

	var box := VBoxContainer.new()
	box.position = Vector2(40, 156)
	box.add_theme_constant_override("separation", 6)
	menu_panel.add_child(box)
	if FileAccess.file_exists(SAVE_PATH):
		var cont := _menu_item(box, "DEVAM ET", true, _continue_game)
		menu_cont = cont
		cont.grab_focus.call_deferred()
		_menu_item(box, "Vaka Seç", false, _open_case_select)
	else:
		var play := _menu_item(box, "VAKA SEÇ", true, _open_case_select)
		play.grab_focus.call_deferred()
	_menu_item(box, "Kayıtlı Oyunlar", false, open_slots)
	_menu_item(box, "Ayarlar", false, open_settings)
	_menu_item(box, "Çıkış", false, func(): get_tree().quit())
	var help := Label.new()
	help.text = ""
	help.visible = false
	help.position = Vector2(0, VIEW_H - 22)
	help.size = Vector2(VIEW_W, 14)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 9)
	help.add_theme_color_override("font_color", C_LIGHT)
	menu_panel.add_child(help)
	menu_panel.modulate.a = 0.0
	menu_panel.create_tween().tween_property(menu_panel, "modulate:a", 1.0, 1.0)
	_set_hud_visible(false)
	# Oyun ilk açılınca menü sönükten belirirken arkada ofis ve oturan Oscar görünmesin.
	_set_world_visible(false)
	busy = true
	in_menu = true
	_play_music("menu")
	_build_pause()
	_build_settings()


## Ana menü satırı: düz yazı; üzerine gelince sarıya döner ve sağa kayar. big: büyük, çerçeveli, nabız gibi atan "oyna" düğmesi.
# ---------------------------------------------------------------- logo ve açılış

const LOGO_MENU_SCALE := 0.4             # logo çizimi 1344x756
const LOGO_MENU_POS := Vector2(-39, -72)
const LOGO_MAN := Vector2(901, 372)      # lambanın altındaki adamın çizimdeki yeri
const LOGO_SIZE := Vector2(1344, 756)     # yerleşim bu ölçüye göre; dosya daha büyük olsa da aynı yere oturur
# Logo pürüzsüz bir çizim: büyürken kareleşmesin ya da bulanmasın diye çift kübik (Catmull-Rom) örneklenir.
const LOGO_SHARP := """
vec3 sharp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 c = floor(px - 0.5) + 0.5;
	vec2 f = px - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 p0 = (c - 1.0) / size;
	vec2 p3 = (c + 2.0) / size;
	vec2 p12 = (c + w2 / w12) / size;
	vec3 sum = texture(tex, vec2(p0.x, p0.y)).rgb * w0.x * w0.y;
	sum += texture(tex, vec2(p12.x, p0.y)).rgb * w12.x * w0.y;
	sum += texture(tex, vec2(p3.x, p0.y)).rgb * w3.x * w0.y;
	sum += texture(tex, vec2(p0.x, p12.y)).rgb * w0.x * w12.y;
	sum += texture(tex, p12).rgb * w12.x * w12.y;
	sum += texture(tex, vec2(p3.x, p12.y)).rgb * w3.x * w12.y;
	sum += texture(tex, vec2(p0.x, p3.y)).rgb * w0.x * w3.y;
	sum += texture(tex, vec2(p12.x, p3.y)).rgb * w12.x * w3.y;
	sum += texture(tex, p3).rgb * w3.x * w3.y;
	return clamp(sum, 0.0, 1.0);
}
"""
var intro_panel: Control
var intro_tw: Tween


func _logo_layer(parent: Control, art: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _art(art)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = LOGO_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode blend_add;\n" + LOGO_SHARP + """
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() { COLOR = vec4(sharp(TEXTURE, UV), 1.0) * tint; }
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	t.material = mat
	parent.add_child(t)
	return t


## Oyun açılırken bir kez (~8 sn): karanlıkta lamba yanar, altında adam. Kamera geri çekilir, adam logodaki
## yerine gelir, yazı belirir. Lamba yanıp söner, karanlık, ana menü. (Berat hızlı halleri denedi, bunu seçti.)
## Hareket gölgelendiricide yapılır: düğümü ölçeklemek tam piksele yuvarlandığı için titriyordu.
func _play_intro() -> void:
	if _art("ui/logo_yazi") == null or _art("ui/logo_isik") == null:
		return
	intro_panel = Control.new()
	intro_panel.size = Vector2(VIEW_W, VIEW_H)
	intro_panel.clip_contents = true
	ui_root.add_child(intro_panel)
	var black := _child_rect(intro_panel, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color.BLACK)
	var pic := _child_rect(intro_panel, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color.WHITE)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode blend_add;\n" + LOGO_SHARP + """
uniform sampler2D word_tex : filter_linear, repeat_disable;
uniform sampler2D lamp_tex : filter_linear, repeat_disable;
uniform float word = 0.0;
uniform float lamp = 0.0;
uniform vec2 mid = vec2(0.5);
uniform vec2 span = vec2(1.0);
void fragment() {
	vec2 uv = mid + (UV - 0.5) * span;
	COLOR = vec4(sharp(word_tex, uv) * word + sharp(lamp_tex, uv) * lamp, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("word_tex", _art("ui/logo_yazi"))
	mat.set_shader_parameter("lamp_tex", _art("ui/logo_isik"))
	mat.set_shader_parameter("word", 0.0)
	mat.set_shader_parameter("lamp", 0.0)
	pic.material = mat
	if music_tween:
		music_tween.kill()
	music_key = ""
	var menu_song: Resource = load("res://music/menu.mp3")   # önceden yükle, animasyonun ortasında takılmasın
	# z: 0 = yakın (adam ekranın ortasında), 1 = logonun tamamı ortada.
	var place := func(z: float) -> void:
		mat.set_shader_parameter("mid", LOGO_MAN.lerp(Vector2(672, 372), z) / LOGO_SIZE)
		mat.set_shader_parameter("span", Vector2(VIEW_W, VIEW_H) / lerpf(0.95, 0.56, z) / LOGO_SIZE)
	place.call(0.0)
	# İlk kareler menüyü yüklerken uzun sürer; animasyon onlar bitince başlasın.
	var me := intro_panel
	for i in 4:
		await get_tree().process_frame
	if not is_instance_valid(me):
		return
	var tw := intro_panel.create_tween()
	intro_tw = tw
	var lamp_to := func(a: float, sec: float) -> void:
		tw.tween_property(mat, "shader_parameter/lamp", a, sec)
	tw.tween_interval(0.7)
	tw.tween_callback(_sfx.bind("kadran_sec"))
	lamp_to.call(0.8, 0.03)
	lamp_to.call(0.1, 0.07)
	tw.tween_interval(0.12)
	lamp_to.call(1.0, 0.05)
	tw.tween_interval(1.3)
	tw.tween_callback(func():
		if menu_song:
			_play_music("menu"))
	tw.tween_method(place, 0.0, 1.0, 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(mat, "shader_parameter/word", 1.0, 1.5).set_delay(0.9)
	tw.tween_interval(1.3)
	# Lamba yanıp söner; yazı da onunla biraz kararır.
	for st in [[0.15, 0.05], [1.0, 0.05], [0.4, 0.06], [1.0, 0.1], [0.05, 0.05], [0.8, 0.06]]:
		lamp_to.call(st[0], st[1])
		tw.parallel().tween_property(mat, "shader_parameter/word", 0.45 + 0.55 * float(st[0]), st[1])
	tw.tween_interval(0.12)
	tw.tween_callback(_sfx.bind("kadran_sec"))
	lamp_to.call(0.0, 0.04)
	tw.parallel().tween_property(mat, "shader_parameter/word", 0.0, 0.12)
	tw.tween_interval(0.35)
	# Karanlıktan menüye.
	tw.tween_property(black, "color:a", 0.0, 0.7)
	tw.tween_callback(_end_intro)


func _end_intro() -> void:
	if intro_panel == null:
		return
	if intro_tw:
		intro_tw.kill()
	intro_panel.queue_free()
	intro_panel = null
	_play_music("menu")


func _menu_item(box: Control, text: String, big: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(190 if big else 150, 34 if big else 22)
	b.add_theme_font_size_override("font_size", 20 if big else 14)
	var tf := _title_font()
	if tf:
		b.add_theme_font_override("font", tf)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.04, 0.02, 0.75) if big else Color(0, 0, 0, 0)
	normal.border_color = C_YELLOW if big else Color(0, 0, 0, 0)
	normal.set_border_width_all(2 if big else 0)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.91, 0.77, 0.28, 0.95) if big else Color(0.91, 0.77, 0.28, 0.12)
	hover.border_color = C_YELLOW
	hover.border_width_left = 3
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", C_YELLOW if big else C_PALE)
	b.add_theme_color_override("font_hover_color", C_BLACK if big else C_YELLOW)
	b.add_theme_color_override("font_focus_color", C_YELLOW if big else C_PALE)
	b.add_theme_color_override("font_pressed_color", C_BLACK if big else C_YELLOW)
	b.mouse_entered.connect(func():
		_sfx("blip")
		b.create_tween().tween_property(b, "position:x", 8.0, 0.12))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "position:x", 0.0, 0.12))
	b.pressed.connect(func():
		_sfx("click")
		cb.call())
	box.add_child(b)
	if big:
		var pulse := b.create_tween().set_loops()
		pulse.tween_property(b, "self_modulate", Color(1.25, 1.2, 1.0), 0.8).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(b, "self_modulate", Color(1, 1, 1), 0.8).set_trans(Tween.TRANS_SINE)
	return b


# ================================================================ kayıt

const SAVE_KEYS := ["flags", "clues", "lab_done", "deductions", "pending_lab", "eye_uses", "debt",
	"wrong_shows", "wrong_press", "right_reads", "wrong_accuse", "final_hint_shown", "hinted", "looked",
	"found_details", "day_time", "day_time_fresh", "drives_today", "maya_bag", "maya_bag_base", "goal_since", "goal_n", "notes_got"]


## Sorgu, araba, ara sahne gibi yarım anlarda kayıt alınmaz; bir sonraki uygun anda alınır.
func _save_state() -> Dictionary:
	if room_id == "" or room_id == "sorgu" or summoned != "" or flags.has("vaka_kapandi") or _no_player():
		return {}
	var st := {"version": 1, "case": case_no, "room": room_id, "x": player.position.x}
	for k in SAVE_KEYS:
		st[k] = get(k)
	return st


func _save_game() -> void:
	if in_menu:
		return
	var st := _save_state()
	if st.is_empty():
		return
	_slot_meta(st)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st))


# ================================================================ kayıt yuvaları

## Kayıt ekranı (Arkham City "Select Saved Game" düzeni): solda yuva kartları
## (kapak, vaka, mekan, saat, tarih, ilerleme), sağda seçili yuvanın mekanı büyük,
## altta tuş ipuçları. En üst kart otomatik kayıt (sadece yüklenir).
const SLOT_COUNT := 3
var slots_panel: Control
var slots_box: Control
var slot_sel := 0
var slot_art: TextureRect
var slot_status: Label
var slot_del := -99   # silmek için onay bekleyen yuva
var slot_confirm := -1


func _slot_path(i: int) -> String:
	return SAVE_PATH if i < 0 else "user://yuva_%d.json" % i


func _read_slot(i: int) -> Dictionary:
	if not FileAccess.file_exists(_slot_path(i)):
		return {}
	var f := FileAccess.open(_slot_path(i), FileAccess.READ)
	var st = JSON.parse_string(f.get_as_text()) if f else null
	return st if typeof(st) == TYPE_DICTIONARY else {}


## Kartta görünen bilgiler kayda yazılır (eski kayıtlarda yoksa kart boş bırakır).
func _slot_meta(st: Dictionary) -> void:
	st["time"] = Time.get_datetime_string_from_system(false, true).substr(0, 16)
	st["case_name"] = str(data.get("case_name", "Vaka %d" % case_no))
	st["room_name"] = str(data["rooms"][room_id].get("name", room_id))
	var total := (data.get("clues", {}) as Dictionary).size() + (data.get("deductions", []) as Array).size()
	var have := clues.size() + deductions.size()
	st["progress"] = clampi(int(round(100.0 * have / max(total, 1))), 0, 99)


## Yuva listesi: -1 otomatik kayıt (varsa), sonra 0..SLOT_COUNT-1.
func _slot_ids() -> Array:
	var ids := []
	if FileAccess.file_exists(SAVE_PATH):
		ids.append(-1)
	for i in SLOT_COUNT:
		ids.append(i)
	return ids


func _slot_room_tex(st: Dictionary) -> Texture2D:
	var rid := str(st.get("room", ""))
	var dt := str(st.get("day_time", "gece"))
	var t: Texture2D = null
	if rid != "":
		t = _art("rooms/" + rid + "_" + dt)
		if t == null and dt in ["sabah", "ogle"]:
			t = _art("rooms/" + rid + "_gunduz")
		if t == null:
			t = _art("rooms/" + rid)
	if t == null:
		t = _art("ui/case%d_cover" % int(st.get("case", 1)))
	return t


## Ana menüde sadece yükleme; oyun içinde (duraklatma menüsü) kaydet + yükle.
func open_slots() -> void:
	if slots_panel == null:
		_build_slots()
	_sfx("click")
	slot_sel = 0
	slot_confirm = -1
	slot_del = -99
	# Arkadaki menü düğmesi odakta kalırsa Enter/oklar onu tetikler.
	get_viewport().gui_release_focus()
	_refresh_slots()
	slots_panel.visible = true
	ui_root.move_child(slots_panel, ui_root.get_child_count() - 1)


func _build_slots() -> void:
	slots_panel = Control.new()
	slots_panel.size = Vector2(VIEW_W, VIEW_H)
	slots_panel.clip_contents = true
	slots_panel.visible = false
	ui_root.add_child(slots_panel)
	_child_rect(slots_panel, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), C_BLACK)
	# Sağda seçili yuvanın mekanı; sola doğru karanlığa erir.
	slot_art = TextureRect.new()
	slot_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	slot_art.position = Vector2(250, 0)
	slot_art.size = Vector2(VIEW_W - 250, VIEW_H)
	slot_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_panel.add_child(slot_art)
	var g := Gradient.new()
	g.set_color(0, C_BLACK)
	g.set_color(1, Color(C_BLACK, 0.0))
	g.add_point(0.35, Color(C_BLACK, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var fade := TextureRect.new()
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fade.position = Vector2(250, 0)
	fade.size = Vector2(260, VIEW_H)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_panel.add_child(fade)
	# Alt şerit
	_child_rect(slots_panel, Vector2(0, VIEW_H - 30), Vector2(VIEW_W, 30), Color(0.02, 0.015, 0.01, 0.92))
	_child_rect(slots_panel, Vector2(0, VIEW_H - 30), Vector2(VIEW_W, 1), C_BROWN)
	var head := Label.new()
	head.text = "KAYITLI OYUNLAR"
	head.position = Vector2(26, 16)
	var tf := _title_font()
	if tf:
		head.add_theme_font_override("font", tf)
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", C_YELLOW)
	head.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	head.add_theme_constant_override("shadow_offset_x", 2)
	head.add_theme_constant_override("shadow_offset_y", 2)
	slots_panel.add_child(head)
	_child_rect(slots_panel, Vector2(28, 46), Vector2(150, 2), C_YELLOW)
	slots_box = Control.new()
	slots_box.position = Vector2(24, 60)
	slots_box.size = Vector2(300, 240)
	slots_panel.add_child(slots_box)
	slot_status = Label.new()
	slot_status.position = Vector2(14, VIEW_H - 23)
	slot_status.size = Vector2(300, 16)
	slot_status.add_theme_font_size_override("font_size", 9)
	slot_status.add_theme_color_override("font_color", C_LIGHT)
	slots_panel.add_child(slot_status)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	keys.position = Vector2(VIEW_W - 330, VIEW_H - 27)
	keys.size = Vector2(320, 24)
	keys.alignment = BoxContainer.ALIGNMENT_END
	slots_panel.add_child(keys)
	for kd in [["enter", "Yükle", "load"], ["s", "Kaydet", "save"], ["x", "Sil", "delete"], ["esc", "Geri", "back"]]:
		var b := Button.new()
		b.text = kd[1]
		b.name = "key_" + kd[2]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		_keycap_button(b, kd[0])
		var act: String = kd[2]
		b.pressed.connect(func(): _slot_action(act))
		keys.add_child(b)


func _close_slots() -> void:
	if slots_panel:
		slots_panel.visible = false


func _slot_card(parent: Control, y: float, id: int, st: Dictionary, selected: bool) -> void:
	var w := 300.0
	var h := 50.0
	var card := _child_rect(parent, Vector2(0, y), Vector2(w, h), C_YELLOW if selected else Color("#3a2a1c"))
	var inner := _child_rect(card, Vector2(1, 1) * (2 if selected else 1), Vector2(w, h) - Vector2(2, 2) * (2 if selected else 1), Color("#2a1d13") if selected else Color(0.07, 0.05, 0.035, 0.92))
	var tag := "OTOMATİK KAYIT" if id < 0 else "YUVA %d" % (id + 1)
	_puzzle_label(inner, Vector2(82, 2), tag, 8, C_LIGHT)
	if st.is_empty():
		_child_rect(inner, Vector2(8, 7), Vector2(66, 34), Color("#1a120c"))
		_puzzle_label(inner, Vector2(82, 16), "Boş", 13, C_BROWN)
	else:
		_child_rect(inner, Vector2(7, 6), Vector2(68, 36), Color("#efe6cf"))
		var cov := _art("ui/case%d_cover" % int(st.get("case", 1)))
		if cov:
			var t := _child_tex(inner, Vector2(8, 7), cov)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			t.size = Vector2(66, 34)
		var cname := str(st.get("case_name", "Vaka %d" % int(st.get("case", 1))))
		if cname.find(":") != -1:
			cname = cname.substr(cname.find(":") + 1).strip_edges()
		_puzzle_label(inner, Vector2(82, 11), cname.to_upper(), 13, C_YELLOW if selected else C_PALE)
		var where := str(st.get("room_name", ""))
		var dn := str(DAY_NAMES.get(str(st.get("day_time", "")), ""))
		if dn != "":
			where = (where + "  ·  " + dn) if where != "" else dn
		_puzzle_label(inner, Vector2(82, 31), where, 9, C_PALE)
		var when := str(st.get("time", "")).replace("T", " ")
		var tl := _puzzle_label(inner, Vector2(w - 112, 2), when, 8, C_LIGHT)
		tl.size = Vector2(104, 12)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if st.has("progress"):
			var pl := _puzzle_label(inner, Vector2(w - 72, 22), "%%%d" % int(st["progress"]), 16, C_YELLOW if selected else C_PALE)
			pl.size = Vector2(64, 20)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.size = Vector2(w, h)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(btn)
	var idx := _slot_ids().find(id)
	btn.pressed.connect(func():
		if slot_sel == idx:
			_slot_action("load")
		else:
			slot_sel = idx
			slot_confirm = -1
			slot_del = -99
			_sfx("click")
			_refresh_slots())


func _refresh_slots() -> void:
	for c in slots_box.get_children():
		c.queue_free()
	var ids := _slot_ids()
	slot_sel = clampi(slot_sel, 0, ids.size() - 1)
	var y := 0.0
	for k in ids.size():
		_slot_card(slots_box, y, ids[k], _read_slot(ids[k]), k == slot_sel)
		y += 56.0
	var cur: int = ids[slot_sel]
	var st := _read_slot(cur)
	var tex := _slot_room_tex(st) if not st.is_empty() else _art("ui/case%d_cover" % case_no)
	if tex != slot_art.texture:
		slot_art.texture = tex
		slot_art.modulate.a = 0.0
		slot_art.create_tween().tween_property(slot_art, "modulate:a", 1.0, 0.35)
	var can_save := not in_menu and cur >= 0 and not _save_state().is_empty()
	var kb := slots_panel.find_child("key_save", true, false) as Button
	if kb:
		kb.visible = not in_menu
		kb.disabled = not can_save
	var lb := slots_panel.find_child("key_load", true, false) as Button
	if lb:
		lb.disabled = st.is_empty()
	var db := slots_panel.find_child("key_delete", true, false) as Button
	if db:
		db.disabled = st.is_empty()
	if slot_del == cur:
		slot_status.text = "Bu kayıt silinsin mi? Silmek için bir daha Sil."
		slot_status.add_theme_color_override("font_color", Color("#e0604a"))
	elif slot_confirm == cur:
		slot_status.text = "Bu yuva dolu. Üstüne yazmak için bir daha Kaydet."
		slot_status.add_theme_color_override("font_color", C_YELLOW)
	elif not in_menu and cur >= 0 and _save_state().is_empty():
		slot_status.text = "Burada kayıt alınamıyor (sorgu, ara sahne ya da vaka sonu)."
		slot_status.add_theme_color_override("font_color", C_LIGHT)
	elif not in_menu and cur < 0:
		slot_status.text = "Otomatik kayıt kendiliğinden alınır, sadece yüklenir."
		slot_status.add_theme_color_override("font_color", C_LIGHT)
	else:
		slot_status.text = ""


func _slot_action(act: String) -> void:
	var ids := _slot_ids()
	var cur: int = ids[clampi(slot_sel, 0, ids.size() - 1)]
	var ask_del := slot_del == cur
	slot_del = -99
	match act:
		"delete":
			slot_confirm = -1
			if not FileAccess.file_exists(_slot_path(cur)):
				_refresh_slots()
				return
			if not ask_del:
				slot_del = cur
				_sfx("click")
				_refresh_slots()
				return
			DirAccess.remove_absolute(_slot_path(cur))
			_sfx("kagit")
			_refresh_slots()
			slot_status.text = "Kayıt silindi."
			slot_status.add_theme_color_override("font_color", C_YELLOW)
			# Otomatik kayıt silindiyse ana menüde "Devam Et" kalmasın.
			if cur < 0 and in_menu and is_instance_valid(menu_cont):
				menu_cont.queue_free()
		"back":
			_sfx("click")
			_close_slots()
		"load":
			_load_slot(cur)
		"save":
			if in_menu or cur < 0:
				return
			if FileAccess.file_exists(_slot_path(cur)) and slot_confirm != cur:
				slot_confirm = cur
				_sfx("click")
				_refresh_slots()
				return
			slot_confirm = -1
			_save_slot(cur)


## Kayıt ekranı açıkken klavye: yukarı/aşağı seç, Enter yükle, S kaydet, X sil.
func _slots_key(key: InputEventKey) -> void:
	var n := _slot_ids().size()
	match key.keycode:
		KEY_UP, KEY_W:
			slot_sel = (slot_sel - 1 + n) % n
			slot_confirm = -1
			slot_del = -99
			_sfx("click")
			_refresh_slots()
		KEY_DOWN:
			slot_sel = (slot_sel + 1) % n
			slot_confirm = -1
			slot_del = -99
			_sfx("click")
			_refresh_slots()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_slot_action("load")
		KEY_S:
			_slot_action("save")
		KEY_X, KEY_DELETE:
			_slot_action("delete")


func _save_slot(i: int) -> void:
	var st := _save_state()
	if st.is_empty():
		return
	_slot_meta(st)
	var f := FileAccess.open(_slot_path(i), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st))
		f.close()
	_sfx("kagit")
	_refresh_slots()
	slot_status.text = "Kaydedildi."
	slot_status.add_theme_color_override("font_color", C_YELLOW)


## Yuvayı otomatik kaydın yerine koyup o vakayla oyunu yeniden açar (Devam Et gibi).
func _load_slot(i: int) -> void:
	var st := _read_slot(i)
	if st.is_empty():
		return
	_sfx("click")
	if i >= 0:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f == null:
			return
		f.store_string(JSON.stringify(st))
		f.close()
	Engine.set_meta("case_no", int(st.get("case", 1)))
	Engine.set_meta("autocontinue", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


## Vakalar arası kalıcı ilerleme: borç ve bitirilen vakalar (user://ilerleme.json).
const PROGRESS_PATH := "user://ilerleme.json"


func _load_progress() -> void:
	if not FileAccess.file_exists(PROGRESS_PATH):
		return
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	var pr = JSON.parse_string(f.get_as_text()) if f else null
	if typeof(pr) == TYPE_DICTIONARY and pr.has("debt"):
		debt = int(pr["debt"])


func _save_progress() -> void:
	var done: Array = []
	var story: Dictionary = {}
	if FileAccess.file_exists(PROGRESS_PATH):
		var rf := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
		var old = JSON.parse_string(rf.get_as_text()) if rf else null
		if typeof(old) == TYPE_DICTIONARY:
			done = old.get("done", [])
			story = old.get("story", {})
	if not done.has(case_no):
		done.append(case_no)
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"debt": debt, "done": done, "story": story, "last_done": case_no}))


## Önceki vakaların kararları yeni vakada bayrak olarak açılır; Maya bağı sayaca döner.
func _load_story() -> void:
	if not FileAccess.file_exists(PROGRESS_PATH):
		return
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	var pr = JSON.parse_string(f.get_as_text()) if f else null
	if typeof(pr) != TYPE_DICTIONARY:
		return
	var story: Dictionary = pr.get("story", {})
	# Bu vakanın ve sonrakilerin kararları yüklenmez: vaka tekrar oynanırken eski seçimler baştan yapılmış görünüyordu.
	var early: Array = []
	var late: Array = []
	for i in range(1, CASES.size() + 1):
		var cf := FileAccess.open("res://data/case%d.json" % i, FileAccess.READ)
		var cd = JSON.parse_string(cf.get_as_text()) if cf else null
		if typeof(cd) == TYPE_DICTIONARY:
			(early if i < case_no else late).append_array(cd.get("final", {}).get("carry_flags", []))
	for k in story.keys():
		if late.has(str(k)) and not early.has(str(k)):
			continue
		if str(k).begins_with("maya_bag_"):
			# Her vaka kendi katkısını saklar; aynı vakayı yeniden oynamak iki kez saymaz.
			if str(k) != "maya_bag_" + str(case_no):
				maya_bag += int(story[k])
		elif typeof(story[k]) == TYPE_BOOL and bool(story[k]):
			flags[str(k)] = true


## Sonraki vakalara taşınan kararlar (ör. benny, polis, maya_guven) progress dosyasında "story" altında.
func _save_story(keys: Array) -> void:
	var pr: Dictionary = {}
	if FileAccess.file_exists(PROGRESS_PATH):
		var rf := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
		var old = JSON.parse_string(rf.get_as_text()) if rf else null
		if typeof(old) == TYPE_DICTIONARY:
			pr = old
	var story: Dictionary = pr.get("story", {})
	for k in keys:
		if flags.has(str(k)):
			story[str(k)] = true
		else:
			story.erase(str(k))
	story["maya_bag_" + str(case_no)] = maya_bag - maya_bag_base
	pr["story"] = story
	pr["debt"] = debt
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pr))


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _continue_game() -> void:
	if not in_menu:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var st = JSON.parse_string(f.get_as_text())
	if typeof(st) == TYPE_DICTIONARY and int(st.get("case", 1)) != case_no:
		Engine.set_meta("case_no", int(st.get("case", 1)))
		Engine.set_meta("autocontinue", true)
		get_tree().reload_current_scene()
		return
	if typeof(st) != TYPE_DICTIONARY or not data["rooms"].has(str(st.get("room", ""))):
		_delete_save()
		_open_case_select()
		return
	_sfx("click")
	in_menu = false
	for k in SAVE_KEYS:
		if not st.has(k):
			continue
		var v = st[k]
		var cur = get(k)
		# JSON sayıları float döner: int alanlara geri çevir.
		if typeof(cur) == TYPE_INT:
			v = int(v)
		set(k, v)
	_update_debt()
	var tw := create_tween()
	tw.tween_property(menu_panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		menu_panel.visible = false
		_set_hud_visible(true)
		_set_world_visible(true)
		go_room(str(st["room"]), float(st.get("x", 100.0))))


func _start_game() -> void:
	if not in_menu:
		return
	_sfx("click")
	in_menu = false
	_delete_save()   # vakaya baştan başlamak eski kaydı siler
	_set_world_visible(false)   # menü sönerken arkadaki ofis (oturan Oscar) görünmesin; ofis açılış sahnesinde belirir
	_load_story()
	maya_bag_base = maya_bag
	# "start_flags": vaka ofiste değil olay yerinde başlıyorsa (V2 radyo önü) atlanan açılışın bayrakları.
	# "default_flags": [[a, b]]: önceki vakanın kararı kayıtta yoksa (vaka tek başına oynanıyorsa) ilki geçerli sayılır.
	for df in data.get("default_flags", []):
		var some := false
		for f0 in df:
			some = some or flags.has(str(f0))
		if not some:
			flags[str(df[0])] = true
	for fl in data.get("start_flags", []):
		flags[str(fl)] = true
	var opener: Callable = _office_intro if str(data["start_room"]) == "oscar_ofis" else _cold_open
	var tw := create_tween()
	tw.tween_property(menu_panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		menu_panel.visible = false
		_play_cutscene(data.get("cutscene", []), opener))


# ================================================================ açılış sahnesi

func _set_world_visible(v: bool) -> void:
	room_layer.visible = v
	fx_layer.visible = v
	front_layer.visible = v
	player.visible = v
	if maya and not v:
		maya.visible = false
	RenderingServer.set_default_clear_color(Color(0, 0, 0))


const CUT_HINT_TIME := 5.0
var cut_hint: Control
var cut_hint_tw: Tween


## Siyah ekranda resimli, daktiloyla yazılan kartlar. Tıkla/Boşluk devam, Esc atla.
func _play_cutscene(cards: Array, done: Callable) -> void:
	if cards.is_empty():
		done.call()
		return
	cut_cards = cards
	cut_i = 0
	cut_done = done
	in_cutscene = true
	busy = true
	_sfx("kart")   # ilk kart da sesle gelsin (açılıştaki ay sahnesi)
	if cut_panel == null:
		cut_panel = ColorRect.new()
		cut_panel.color = Color(0, 0, 0, 1)
		cut_panel.size = Vector2(VIEW_W, VIEW_H)
		cut_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		cut_panel.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_cut_advance())
		ui_root.add_child(cut_panel)
		cut_img_prev = TextureRect.new()
		cut_img_prev.position = Vector2(VIEW_W / 2.0 - 200, 24)
		cut_img_prev.size = Vector2(400, 225)
		cut_img_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cut_img_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cut_img_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut_panel.add_child(cut_img_prev)
		cut_img = TextureRect.new()
		cut_img.position = Vector2(VIEW_W / 2.0 - 200, 24)
		cut_img.size = Vector2(400, 225)
		cut_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cut_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cut_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut_panel.add_child(cut_img)
		cut_actors = Control.new()
		cut_actors.position = cut_img.position
		cut_actors.size = cut_img.size
		cut_actors.clip_contents = true
		cut_actors.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut_panel.add_child(cut_actors)
		cut_text = Label.new()
		cut_text.position = Vector2(60, 262)
		cut_text.size = Vector2(VIEW_W - 120, 60)
		cut_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cut_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cut_text.add_theme_font_size_override("font_size", 15)
		cut_text.add_theme_color_override("font_color", C_PALE)
		cut_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut_panel.add_child(cut_text)
		var hint := _make_rich(9, C_LIGHT)
		_rich_set(hint, "{k:mouse_left} / {k:space} devam     {k:esc} atla", 13, HORIZONTAL_ALIGNMENT_RIGHT)
		hint.position = Vector2(0, VIEW_H - 26)
		hint.size = Vector2(VIEW_W - 16, 18)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut_panel.add_child(hint)
		cut_hint = hint
	# Tuş yazısı ara sahnenin başında gelir, birkaç saniye sonra söner.
	if cut_hint_tw:
		cut_hint_tw.kill()
	cut_hint.modulate.a = 0.0
	cut_hint_tw = create_tween()
	cut_hint_tw.tween_property(cut_hint, "modulate:a", 1.0, 0.4)
	cut_hint_tw.tween_interval(CUT_HINT_TIME)
	cut_hint_tw.tween_property(cut_hint, "modulate:a", 0.0, 0.8)
	ui_root.move_child(cut_panel, -1)
	cut_panel.visible = true
	cut_panel.modulate.a = 1.0
	cut_img.texture = null
	cut_img_prev.texture = null
	_show_cut_card()


func _show_cut_card() -> void:
	var c: Dictionary = cut_cards[cut_i]
	var tex: Texture2D = _art(str(c["art"])) if c.has("art") else null
	# "art_alt": asıl çizim henüz yoksa geçici resim.
	if tex == null and c.has("art_alt"):
		tex = _art(str(c["art_alt"]))
	var old_tex: Texture2D = cut_img.texture
	cut_img.texture = tex
	# Aynı resim tekrar belirmez; farklı resme geçerken eskisi yavaşça söner (crossfade).
	var same := tex != null and tex == old_tex
	var cross := tex != null and old_tex != null and not same
	cut_img_prev.texture = old_tex if cross else null
	cut_img_prev.modulate.a = 1.0
	# Resim yoksa yazı ekranın ortasına iner.
	cut_text.position.y = 262.0 if tex else VIEW_H / 2.0 - 30.0
	cut_text.text = str(c["text"])
	var note := str(c.get("style", "")) == "note"
	cut_text.add_theme_font_size_override("font_size", 19 if note else 15)
	cut_text.add_theme_color_override("font_color", C_YELLOW if note else C_PALE)
	var tyf := _type_font() if note else _ui_font()
	if tyf:
		cut_text.add_theme_font_override("font", tyf)
	# Sahnedeki kişiler: "actors": [[çizim, x, zemin_y, sola_bak], ...] (mekan pikseli, 344x192 sahneye göre)
	for ch in cut_actors.get_children():
		cut_actors.remove_child(ch)
		ch.queue_free()
	if tex:
		var k: float = minf(cut_img.size.x / tex.get_width(), cut_img.size.y / tex.get_height())
		var off := (cut_img.size - Vector2(tex.get_size()) * k) / 2.0
		for a in c.get("actors", []):
			var at := _art(str(a[0]))
			if at == null:
				continue
			var trx := TextureRect.new()
			trx.texture = at
			trx.size = at.get_size()
			trx.scale = Vector2(k, k) * float(a[4] if a.size() > 4 else 1.0)
			trx.position = off + Vector2(float(a[1]) * k - at.get_width() * trx.scale.x / 2.0, float(a[2]) * k - at.get_height() * trx.scale.y)
			trx.flip_h = a.size() > 3 and bool(a[3])
			trx.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cut_actors.add_child(trx)
	cut_actors.modulate.a = 0.0
	if c.has("music"):
		_play_music(str(c["music"]))
	_set_radio(bool(c.get("radio", false)))
	# Kartta "ambient": "amb_yagmur" -> o karttan itibaren ortam sesi (boş = sus). Ara sahne bitince odanınki döner.
	if c.has("ambient"):
		_set_ambient(str(c["ambient"]))
	if c.has("sfx"):
		_sfx(str(c["sfx"]))
	_play_voice(str(c.get("voice", "")))
	cut_text.visible_ratio = 0.0
	cut_img.modulate.a = 1.0 if same else 0.0
	if cut_tween:
		cut_tween.kill()
	cut_tween = create_tween()
	cut_tween.tween_property(cut_img, "modulate:a", 1.0, 1.6 if cross else (0.01 if same else 0.6))
	if cross:
		cut_tween.parallel().tween_property(cut_img_prev, "modulate:a", 0.0, 1.6)
	cut_tween.parallel().tween_property(cut_actors, "modulate:a", 1.0, 0.6)
	cut_tween.parallel().tween_property(cut_text, "visible_ratio", 1.0, 0.035 * cut_text.text.length())
	# Yazı akarken her harfte daktilo tuşu (_process -> _cut_type_sound).
	cut_chars_shown = 0


func _cut_type_sound() -> void:
	if not in_cutscene or cut_text == null:
		return
	# Seslendirmeli kartta daktilo susar, ses net duyulsun.
	if cut_i < cut_cards.size() and (cut_cards[cut_i] as Dictionary).has("voice"):
		return
	var t := cut_text.text
	var shown := int(cut_text.visible_ratio * t.length())
	if shown > cut_chars_shown:
		cut_chars_shown = shown
		if shown < t.length():
			_key_click(t[shown - 1])


func _cut_advance() -> void:
	if not in_cutscene:
		return
	if cut_tween and cut_tween.is_running():
		cut_tween.kill()
		cut_img.modulate.a = 1.0
		cut_img_prev.modulate.a = 0.0
		cut_actors.modulate.a = 1.0
		cut_text.visible_ratio = 1.0
		_stop_sfx("daktilo")
		return
	_stop_sfx("daktilo")
	_play_voice("")
	# Eski "blip" bayat bulundu: kart geçişinde sadece sfx/kart varsa o çalar (yoksa sessiz).
	_sfx("kart")
	cut_i += 1
	if cut_i >= cut_cards.size():
		_end_cutscene()
	else:
		_show_cut_card()


func _end_cutscene() -> void:
	if not in_cutscene:
		return
	in_cutscene = false
	_stop_sfx("daktilo")
	_play_voice("")
	_set_radio(false)
	if room_id != "":
		# Ara sahnede bir kez çalıp susan ses odada da varsa yeniden, bu sefer döngüyle başlar.
		if ambient_once or not ambient_player.playing:
			ambient_key = ""
		_set_ambient(_room_ambient(room_id))
	if cut_tween:
		cut_tween.kill()
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		cut_panel.visible = false
		var cb := cut_done
		cut_done = Callable()
		if cb.is_valid():
			cb.call())


func _set_hud_visible(v: bool) -> void:
	notebook_button.visible = v
	notes_button.visible = v
	menu_button.visible = v
	eye_button.visible = v
	debt_label.visible = false   # borç HUD'da değil, Oscar'ın odasında görünür
	if not v:
		accuse_hud.visible = false


## sfx/<ad>.wav dosyaları varsa çalınır; yoksa sessiz geçer.
func _build_sfx() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	_load_settings()
	for n in ["blip", "pickup", "door", "click", "deduce", "wrong", "solve", "eye", "car_door", "engine", "lighter", "car_remote", "trunk_open", "trunk_close", "book", "gunshot", "kart", "daktilo", "daktilo2", "step_ahsap", "step_beton", "step_beton2", "step_beton3", "kopek", "klavye", "klavye2", "kasa_tus", "kasa_acilis", "kadran_tik", "kadran_sec", "ahize", "asansor", "kagit", "kilitli", "raptiye", "telefon_zil", "yaris", "alarm", "anahtar", "bant_tak", "su_dokme", "kapi_gum", "cep_telefon", "kart_dusme", "jeton", "hat_zil", "kalp"]:
		var p: String = "res://sfx/" + n + ".wav"
		for ext in [".ogg", ".mp3"]:
			if not ResourceLoader.exists(p) and ResourceLoader.exists("res://sfx/" + n + ext):
				p = "res://sfx/" + n + ext
		if ResourceLoader.exists(p):
			var a := AudioStreamPlayer.new()
			a.stream = load(p)
			# Ses dosyaları 2026-12-08'de kulağı yormayacak seviyeye indirildi; burada ek kısma yok.
			a.volume_db = 0.0
			a.bus = "SFX"
			if n.begins_with("step_") or n.begins_with("daktilo") or n.begins_with("klavye") or n == "kasa_tus":
				a.max_polyphony = 3
			add_child(a)
			sfx[n] = a
	# Müzik: music/<anahtar>.mp3. Menü "menu", vaka verisinde "music" (ör. vaka2), sorguda "music_tense" (varsayılan sorgu).
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = MUSIC_DB
	music_player.bus = "Music"
	add_child(music_player)
	music_player.finished.connect(music_player.play)
	# Oda ortam sesi: oda verisinde "ambient": "amb_kafe" -> sfx/amb_kafe.wav, çok kısık döngü.
	ambient_player = AudioStreamPlayer.new()
	ambient_player.bus = "SFX"
	ambient_player.volume_db = -80.0
	add_child(ambient_player)
	# Odada döner; ara sahnede bir kez çalar, bitince başa sarmaz.
	ambient_player.finished.connect(func():
		if not in_cutscene:
			ambient_player.play())
	# Radyo cızırtısı: ara sahnenin "radio": true kartlarında bir kez çalar.
	if ResourceLoader.exists("res://sfx/radio_static.wav"):
		static_player = AudioStreamPlayer.new()
		static_player.stream = load("res://sfx/radio_static.wav")
		static_player.volume_db = -10.0
		static_player.bus = "SFX"
		add_child(static_player)


## Müziği değiştir (yumuşak geçiş). Dosya yoksa çalan müzik sürer.
func _play_music(key: String) -> void:
	if key == "" or key == music_key or music_player == null:
		return
	var p := "res://music/" + key + ".mp3"
	if not ResourceLoader.exists(p):
		return
	music_key = key
	var stream: AudioStream = load(p)
	if music_tween:
		music_tween.kill()
	music_tween = create_tween()
	if music_player.playing:
		music_tween.tween_property(music_player, "volume_db", -40.0, 0.8)
	music_tween.tween_callback(func():
		music_player.stream = stream
		music_player.volume_db = -40.0
		music_player.play())
	music_tween.tween_property(music_player, "volume_db", MUSIC_DB, 1.2)


## Radyo sahnesi: cızırtıyı aç/kapat, müziği arkaya çek.
func _set_radio(on: bool) -> void:
	if static_player == null or on == radio_on:
		return
	radio_on = on
	if on:
		static_player.play()
	else:
		static_player.stop()
	if music_player:
		if music_tween:
			music_tween.kill()
		music_tween = create_tween()
		music_tween.tween_property(music_player, "volume_db", MUSIC_DB - 14.0 if on else MUSIC_DB, 0.6)


## Kart seslendirmesi: "voice": "<ad>" -> sfx/voice/<ad>.wav/.ogg/.mp3. Boş ad sesi durdurur.
func _play_voice(n: String) -> void:
	if voice_player == null:
		voice_player = AudioStreamPlayer.new()
		voice_player.bus = "SFX"
		add_child(voice_player)
	voice_player.stop()
	if n == "":
		return
	for ext in [".wav", ".ogg", ".mp3"]:
		var p: String = "res://sfx/voice/" + n + ext
		if ResourceLoader.exists(p):
			voice_player.stream = load(p)
			voice_player.volume_db = -2.0
			voice_player.play()
			return


func _stop_sfx(n: String) -> void:
	if sfx.has(n):
		(sfx[n] as AudioStreamPlayer).stop()


## Henüz gelmemiş sesin yerine çalan yakın ses (dosya gelince kendisi çalar).
const SFX_FALLBACK := {"cep_telefon": "telefon_zil", "kart_dusme": "kart", "jeton": "anahtar", "hat_zil": "telefon_zil"}


func _sfx(n: String) -> void:
	if not sfx.has(n) and SFX_FALLBACK.has(n):
		n = str(SFX_FALLBACK[n])
	if sfx.has(n):
		var a: AudioStreamPlayer = sfx[n]
		if n == "blip":
			a.pitch_scale = randf_range(0.9, 1.1)
		a.play()


## Yazı akarken daktilo tuşu: boşluk olmayan her yeni harfte, en sık 0.07 sn'de bir, iki tuş sesinden biri.
func _key_click(ch: String) -> void:
	if ch == " " or ch == "\n" or key_click_t < 0.07:
		return
	var n := "daktilo2" if (sfx.has("daktilo2") and randf() < 0.5) else "daktilo"
	if not sfx.has(n):
		return
	key_click_t = 0.0
	var a: AudioStreamPlayer = sfx[n]
	a.pitch_scale = randf_range(0.92, 1.08)
	a.play()


## Ayak sesi: oda verisinde "floor_sfx": "ahsap" / "beton"; yoksa ahşap odalar listesi, gerisi beton.
const RAIN_ROOMS := ["sokak", "muze_onu", "radyo_onu", "diner_onu", "bakkal_onu", "ev_dis", "iskele", "pist"]
const WOOD_ROOMS := ["oscar_ofis", "koridor", "kowalski_ev", "benny_oda", "bakkal", "diner", "pansiyon", "ev_calisma", "nina_ofis", "leo_dukkan", "felix_atolye", "ofis", "sigorta_ofis", "okul"]
func _footstep(dist: float) -> void:
	step_acc += dist
	if step_acc < 21.0:
		return
	step_acc = 0.0
	var room: Dictionary = data["rooms"].get(room_id, {})
	var kind := str(room.get("floor_sfx", "ahsap" if room_id in WOOD_ROOMS else "beton"))
	var n := "step_" + kind
	if not sfx.has(n):
		return
	# Birden fazla adım sesi varsa (step_beton, step_beton2, step_beton3) rastgele karışsın, tekdüze olmasın.
	var vars: Array = [n]
	for i in [2, 3]:
		if sfx.has(n + str(i)):
			vars.append(n + str(i))
	n = str(vars[randi() % vars.size()])
	var a: AudioStreamPlayer = sfx[n]
	a.pitch_scale = randf_range(0.9, 1.1)
	a.play()


## Yağmur sadece akşam ve gece (gündüz hava kapalı ama yağmıyor). Vaka "rain_day": true ile gündüz de yağar.
func _is_rainy() -> bool:
	return bool(data.get("rain_day", false)) or not (day_time in ["sabah", "ogle"])


func _room_ambient(id: String) -> String:
	var rdat: Dictionary = data["rooms"].get(id, {})
	var amb := str(rdat.get("ambient", "amb_yagmur" if (id in RAIN_ROOMS or bool(rdat.get("rain", false))) else ""))
	if amb == "amb_yagmur" and not _is_rainy():
		return ""
	return amb


var ambient_tw: Tween

func _set_ambient(key: String) -> void:
	# "a|b": ilk var olan ses (ör. amb_arama gelene kadar amb_yagmur).
	if "|" in key:
		var pick := ""
		for k in key.split("|"):
			if ResourceLoader.exists("res://sfx/" + k + ".wav"):
				pick = k
				break
		key = pick
	if key == ambient_key or ambient_player == null:
		return
	ambient_key = key
	# Önceki geçiş yarıda kalmasın: eski kısılma sonradan yeni sesi durdurmasın.
	if ambient_tw:
		ambient_tw.kill()
	ambient_tw = create_tween()
	var tw := ambient_tw
	if key == "" or not ResourceLoader.exists("res://sfx/" + key + ".wav"):
		tw.tween_property(ambient_player, "volume_db", -80.0, 0.8)
		tw.tween_callback(ambient_player.stop)
		return
	ambient_player.stream = load("res://sfx/" + key + ".wav")
	ambient_player.volume_db = -80.0
	ambient_player.play()
	tw.tween_property(ambient_player, "volume_db", 0.0, 1.2)
	ambient_once = in_cutscene
	if ambient_once:
		# Tekrar etmeyeceği için sonunda birden kesilmesin, yavaşça sönsün.
		tw.tween_interval(maxf(0.1, ambient_player.stream.get_length() - 3.7))
		tw.tween_property(ambient_player, "volume_db", -40.0, 2.4)


# ================================================================ mekan

func go_room(id: String, spawn_x: float) -> void:
	busy = true
	if next_door_sfx != "-":
		_sfx(next_door_sfx if next_door_sfx != "" and sfx.has(next_door_sfx) else "door")
	next_door_sfx = ""
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.25)
	tw.tween_callback(load_room.bind(id, spawn_x))
	# Asansörle geliniyorsa ekran karanlıkken herkes kapalı kapının arkasına yerleşir.
	var prep := {}
	tw.tween_callback(func():
		if elevator_arriving:
			elevator_arriving = false
			player.modulate = Color(1, 1, 1, 1)
			if maya:
				maya.modulate = Color(1, 1, 1, 1)
			prep.merge(_elevator_prepare()))
	tw.tween_property(fade_rect, "color:a", 0.0, 0.3)
	tw.tween_callback(func():
		if not prep.is_empty():
			_elevator_open(prep, func() -> void:
				busy = false
				_room_event()
				_save_game.call_deferred())
			return
		if not dialog_panel.visible and not notebook_panel.visible:
			if paused:
				busy_before_pause = false
			else:
				busy = false
				_room_event()
				_save_game.call_deferred())


# ================================================================ asansör

var elevator_arriving := false
var anim_last_x := 0.0


## Odadaki kapının ekrandaki dikdörtgeni (yakalama payı olmadan).
func _door_rect_of(o: Dictionary) -> Rect2:
	if o.has("panel"):
		# Kapı kanatlarının çizimdeki tam yeri: [x, y, w, h] (dünya px).
		var pa: Array = o["panel"]
		return Rect2(float(pa[0]), float(pa[1]), float(pa[2]), float(pa[3]))
	for e in room_objects:
		if e["data"] == o:
			var n: Control = e["node"]
			return Rect2(n.position, n.size * n.scale)
	return Rect2()


## Kapının çizimini (mekan resminden) iki kanada böler; kanatlar kayarak açılıp kapanır.
## Kabin de kanatlar da fx_layer'da: dışarıdaki karakterler hep kapının önünde kalır. İçeridekiler kabinin
## içine çizilir (_lift_put), kapı ancak onların önüne kapanır; kabinin dışına taşan yerleri kırpılır.
func _elevator_doors(r: Rect2) -> Dictionary:
	if bg_nodes.is_empty() or r.size.x < 4.0:
		return {}
	var bg: TextureRect = bg_nodes[0]
	var k := 1.0 / bg.scale.x
	# Asansörün içi aydınlık (Berat: karanlık duruyordu): pirinç duvar, tepede lamba, ortada panel çizgileri.
	var inside := ColorRect.new()
	inside.color = Color(0.46, 0.36, 0.24)
	inside.position = r.position
	inside.size = r.size
	inside.clip_contents = true
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.visible = false
	var glow_top := ColorRect.new()
	glow_top.color = Color(0.62, 0.5, 0.32)
	glow_top.size = Vector2(r.size.x, r.size.y * 0.45)
	glow_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(glow_top)
	var lamp := ColorRect.new()
	lamp.color = Color(1.0, 0.9, 0.6)
	lamp.position = Vector2(2, 1)
	lamp.size = Vector2(maxf(r.size.x - 4.0, 1.0), 2)
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(lamp)
	for px in [r.size.x * 0.25, r.size.x * 0.75]:
		var seam := ColorRect.new()
		seam.color = Color(0.3, 0.22, 0.14)
		seam.position = Vector2(px, 4)
		seam.size = Vector2(1, r.size.y - 4.0)
		seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(seam)
	var rail := ColorRect.new()
	rail.color = Color(0.78, 0.62, 0.34)
	rail.position = Vector2(0, r.size.y * 0.55)
	rail.size = Vector2(r.size.x, 1)
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(rail)
	fx_layer.add_child(inside)
	var clip := Control.new()
	clip.position = r.position
	clip.size = r.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(clip)
	var half := r.size.x / 2.0
	var leaves: Array = []
	for i in 2:
		var at := AtlasTexture.new()
		at.atlas = bg.texture
		at.region = Rect2((r.position + Vector2(half * i, 0)) * k, Vector2(half, r.size.y) * k)
		var leaf := TextureRect.new()
		leaf.texture = at
		leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		leaf.stretch_mode = TextureRect.STRETCH_SCALE
		leaf.texture_filter = bg.texture_filter
		leaf.size = Vector2(half, r.size.y)
		leaf.position = Vector2(half * i, 0)
		leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(leaf)
		leaves.append(leaf)
	return {"inside": inside, "clip": clip, "leaves": leaves, "half": half}


func _elevator_slide(d: Dictionary, open: bool, t: float) -> Tween:
	var half: float = d["half"]
	var tw := create_tween().set_parallel(true)
	var l: TextureRect = d["leaves"][0]
	var rr: TextureRect = d["leaves"][1]
	tw.tween_property(l, "position:x", -half + 1.0 if open else 0.0, t).set_trans(Tween.TRANS_SINE)
	tw.tween_property(rr, "position:x", half * 2.0 - 1.0 if open else half, t).set_trans(Tween.TRANS_SINE)
	return tw


func _elevator_free(d: Dictionary) -> void:
	if d.is_empty():
		return
	(d["inside"] as Node).queue_free()
	(d["clip"] as Node).queue_free()


## Kişiyi kabinin içine koyar: gerçek çizimi gizlenir, yerine kabinde duran kopyası gelir.
## step true ise eşikten içeri bir adım atar (ayaklar zeminden kapının dibine çıkar).
func _lift_put(d: Dictionary, spr: TextureRect, tex: Texture2D, x: float, step: bool) -> TextureRect:
	var cab: Control = d["inside"]
	var g := TextureRect.new()
	g.texture = tex
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.flip_h = spr.flip_h
	g.size = spr.size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var y := cab.size.y - g.size.y
	g.position = Vector2(roundf(x - g.size.x / 2.0 - cab.position.x), y)
	cab.add_child(g)
	if step:
		g.position.y = y + floor_y - cab.position.y - cab.size.y
		g.create_tween().tween_property(g, "position:y", y, 0.18)
	return g


func _elevator_board(o: Dictionary, done: Callable) -> void:
	var r := _door_rect_of(o)
	var d := _elevator_doors(r)
	if d.is_empty():
		_sfx("asansor")
		done.call()
		return
	busy = true
	var cx := r.position.x + r.size.x / 2.0
	var maya_in := maya != null and maya.visible
	(d["inside"] as Control).visible = true
	var tw := create_tween()
	tw.tween_callback(func(): _sfx("kadran_tik"))
	tw.tween_interval(0.05)
	tw.tween_callback(func(): _elevator_slide(d, true, 0.5))
	tw.tween_interval(0.5)
	# Sırayla binerler: önce Maya kapının ortasına yürüyüp içeri, arkaya geçer, sonra Oscar önüne girer.
	if maya_in:
		var maya_t := absf(maya_x - cx) / (SPEED * 1.3)
		tw.tween_callback(func(): maya_go(cx, 1.3, Callable()))
		tw.tween_interval(maxf(0.1, maya_t + 0.05))
		tw.tween_callback(func():
			maya.modulate.a = 0.0
			var g := _lift_put(d, maya, maya_idle[0], cx, true)
			g.create_tween().tween_property(g, "position:x", g.position.x + 6.0, 0.25))
		tw.tween_interval(0.25)
	var walk_t := absf(player.position.x - cx) / SPEED
	tw.tween_callback(func():
		player_walking_script = true
		_face(cx - player.position.x))
	tw.tween_property(player, "position:x", cx, maxf(0.15, walk_t))
	tw.tween_callback(func():
		player_walking_script = false
		_face(1.0)
		player.modulate.a = 0.0
		var g := _lift_put(d, player_sprite, idle_frames[0], cx, true)
		if maya_in:
			g.create_tween().tween_property(g, "position:x", g.position.x - 5.0, 0.18))
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		_sfx("asansor")
		_elevator_slide(d, false, 0.55))
	tw.tween_interval(0.85)
	tw.tween_callback(func():
		# Kapı kapandı, içeridekiler gizli kalır (varışta geri gelir).
		_elevator_free(d)
		if maya_in:
			maya_follow()
		done.call())


## Asansörle gelince: kapı kapalıyken içeridedirler, kapı açılır (ses), dışarı çıkarlar, kapı kapanır.
## Odada asansör kapısı yoksa boş döner (normal varış).
func _elevator_prepare() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 90.0
	for e in room_objects:
		var od: Dictionary = e["data"]
		if str(od["type"]) == "door" and str(od.get("sfx", "")) == "asansor" and absf(float(od["x"]) - player.position.x) < best_d:
			best_d = absf(float(od["x"]) - player.position.x)
			best = od
	if best.is_empty() or dialog_panel.visible:
		return {}
	var r := _door_rect_of(best)
	var d := _elevator_doors(r)
	if d.is_empty():
		return {}
	var cx := r.position.x + r.size.x / 2.0
	# Kapının önünde durmasınlar: en az 52 px uzağa, Maya da arkalarında kapıyı boşaltacak kadar yürürler.
	var out_x := player.position.x
	if absf(out_x - cx) < 52.0:
		out_x = clampf(cx + (52.0 if cx < room_w / 2.0 else -52.0), walk_min, walk_max)
	d["out_x"] = out_x
	d["maya_in"] = maya != null and maya.visible
	(d["inside"] as Control).visible = true
	_face(out_x - cx)
	if bool(d["maya_in"]):
		maya_x = cx
		maya_go(cx, 1.3, Callable())
		maya.modulate.a = 0.0
		maya.flip_h = out_x < cx
		d["maya_g"] = _lift_put(d, maya, maya_idle[0], cx + 6.0, false)
	player.position.x = cx
	player.modulate.a = 0.0
	d["oscar_g"] = _lift_put(d, player_sprite, idle_frames[0], cx - (5.0 if bool(d["maya_in"]) else 0.0), false)
	return d


func _elevator_open(d: Dictionary, done: Callable) -> void:
	busy = true
	var maya_in: bool = d["maya_in"]
	var out_x: float = d["out_x"]
	var cab: Control = d["inside"]
	var tw := create_tween()
	tw.tween_interval(0.15)
	tw.tween_callback(func():
		_sfx("asansor")
		_elevator_slide(d, true, 0.55))
	tw.tween_interval(0.75)
	# Önce Oscar eşikten dışarı adım atar ve yürür, kapı boşalınca Maya peşinden çıkar.
	var out_t := maxf(0.2, absf(out_x - player.position.x) / SPEED)
	tw.tween_callback(func():
		var g: Control = d["oscar_g"]
		player.position = Vector2(cab.position.x + g.position.x + g.size.x / 2.0, cab.position.y + cab.size.y)
		player.modulate.a = 1.0
		g.queue_free()
		player_walking_script = true
		_face(out_x - player.position.x))
	tw.tween_property(player, "position:x", out_x, out_t)
	tw.parallel().tween_property(player, "position:y", floor_y, 0.18)
	if maya_in:
		tw.parallel().tween_callback(func():
			var mg: Control = d["maya_g"]
			maya_x = cab.position.x + mg.position.x + mg.size.x / 2.0
			mg.queue_free()
			maya.modulate.a = 1.0
			maya_follow()).set_delay(minf(0.4, out_t * 0.6))
	tw.tween_callback(func(): player_walking_script = false)
	if maya_in:
		tw.tween_interval(0.35)
	tw.tween_callback(func(): _elevator_slide(d, false, 0.5))
	tw.tween_interval(0.55)
	tw.tween_callback(func():
		_elevator_free(d)
		done.call())


# ================================================================ açılış akışı

func _scene(key: String) -> Array:
	return data.get("scenes", {}).get(key, [])


func _room_obj(type_name: String) -> Dictionary:
	for e in room_objects:
		if str(e["data"]["type"]) == type_name:
			return e
	return {}


## Maya'yı senaryoyla x'e yürütür; varınca cb çağrılır. speed_mul: Oscar hızına oran.
func maya_go(x: float, speed_mul: float, cb: Callable) -> void:
	maya_script = true
	maya_target = x
	maya_speed = speed_mul
	maya_cb = cb


func maya_follow() -> void:
	maya_script = false
	maya_cb = Callable()
	if maya:
		maya.visible = true


func _wait(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec).timeout.connect(cb)


## Mekan yüklenince (ekran karanlıkken) kişilerin yerleşimi.
func _room_setup(id: String, spawn_x: float) -> void:
	player.visible = true
	player_pose = null
	if player_sprite:
		player_sprite.position.y = -player_sprite.size.y
	in_car = false
	maya_follow()
	# Maya bir işe gittiyse (delil torbaları arabada) "maya_in" satırına kadar yanımıza ışınlanmaz.
	if flags.has("maya_away") and maya:
		maya.visible = false
	player.modulate.a = 1.0
	if _no_player():
		player.visible = false
		if maya:
			maya.visible = false
		show_msg(str(data["rooms"][id].get("exit_hint", "{key:interact2} dışarı çık")))
		return
	match id:
		"oscar_ofis":
			_spawn_office_chair()
			if not flags.has("ofis_done"):
				var sit := _art("oscar_sit")
				player_pose = sit if sit else _art("oscar")
				var rr: Dictionary = data["rooms"][id]
				player.position.x = float(rr.get("sit_x", player.position.x))
				player_sprite.position.y = -player_sprite.size.y + float(rr.get("sit_dy", 0.0))
				camera.reset_smoothing()
				_face(1.0)
				if maya:
					maya.visible = false
			elif maya and _maya_at_lift():
				# Maya asansörün önünde bekliyor; odaya geri dönersek peşimizden ışınlanmasın.
				maya.visible = false
		"sorgu":
			if summoned != "":
				# Oscar ve şüpheli masada oturur (çizim varsa), Maya ayakta bekler.
				var rr: Dictionary = data["rooms"]["sorgu"]
				var sart := _npc_art(summoned)
				var sit_art := sart + "_sit"
				var npc_o := {"type": "npc", "dialogue": summoned, "art": sart, "x": float(rr.get("suspect_x", 214))}
				if _art(sit_art) != null:
					npc_o["art"] = sit_art
					npc_o["idle"] = sit_art
					npc_o["x"] = float(rr.get("suspect_sit_x", 198))
				_spawn_object(npc_o, _art("rooms/sorgu") != null)
				var osit := _art("oscar_sit_sorgu")
				if osit != null:
					player_pose = osit
					player.position.x = float(rr.get("oscar_sit_x", 146))
					player_sprite.position.y = -player_sprite.size.y + float(rr.get("sit_dy", 0.0))
				else:
					player.position.x = 132.0
				_face(1.0)
				if maya:
					maya_x = 96.0
				_refresh_npc_marks()
		"koridor":
			if not flags.has("koridor_done") and maya:
				maya_x = spawn_x + 20.0
				maya_go(maya_x, 1.0, Callable())
			elif maya and _maya_at_lift():
				var elev := _maya_wait_x()
				maya_x = elev
				maya_go(maya_x, 1.0, Callable())
		_:
			pass
	if arriving and not _room_obj("car").is_empty():
		in_car = true
		player.visible = false
		if maya:
			maya.visible = false
		car_parked = false
		var car := _room_obj("car")
		if not car.is_empty():
			player.position.x = float(car["data"]["x"])
			# Araba ekran açılmadan önce solda, görünmeyen yerde beklesin; _car_arrive sürer.
			var cn: Control = car["node"]
			if not cn.has_meta("final_x"):
				cn.set_meta("final_x", cn.position.x)
			cn.position.x = -cn.size.x * cn.scale.x - 40.0
		camera.reset_smoothing()


## Vaka başında Maya asansörün önünde bekler (koridor sahnesi bitti, FCD'ye daha inilmedi).
func _maya_at_lift() -> bool:
	if not data["rooms"].has("koridor"):
		return false
	# Koridor "maya_wait_until": Maya'nın beklemeyi bıraktığı şart (Vaka 3: Kowalski'nin evine girilince).
	var until := str(data["rooms"]["koridor"].get("maya_wait_until", "visited:fcd"))
	return flags.has("koridor_done") and not _cond_ok([until])


## Maya'nın koridorda beklediği yer: "maya_wait_x" (Vaka 3 Kowalski'nin kapısı), yoksa asansörün önü.
func _maya_wait_x() -> float:
	var r: Dictionary = data["rooms"]["koridor"]
	if r.has("maya_wait_x"):
		return float(r["maya_wait_x"])
	return float(r.get("elevator_x", room_w - 30.0)) - 12.0


## Kapıdan girip ekran açılınca: odaya özel sahne, yoksa "enter_lines".
func _room_event() -> void:
	if arriving:
		_car_arrive()
		return
	match room_id:
		"koridor":
			if not flags.has("koridor_done"):
				flags["koridor_done"] = true
				var elev := _maya_wait_x()
				play_lines(_scene("koridor"), func():
					_close_dialog()
					maya_go(elev, 1.7, Callable()))
				return
		"sorgu":
			if summoned != "":
				var who := summoned
				current_npc = who
				play_lines(data["final"].get("interrogation_intro", []), func(): _accuse(who))
				return
	_play_enter_lines()


## Oyun başı: hikaye kartlarından sonra Oscar'ın odası yavaşça aydınlanır, Maya gelir.
func _office_intro() -> void:
	busy = true
	fade_rect.color.a = 1.0
	_set_world_visible(true)
	var door := float(data["rooms"]["oscar_ofis"].get("door_x", room_w - 30.0))
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		if maya == null:
			_office_talk()
			return
		maya_x = door
		maya.visible = true
		maya.modulate.a = 0.0
		maya.create_tween().tween_property(maya, "modulate:a", 1.0, 0.3)
		_sfx("door")
		maya_go(door - 70.0, 1.0, _office_talk))


## Olay yerinde açılış (V2): ekran açılır, Maya yanımızda, mekanın enter_lines satırları oynar.
func _cold_open() -> void:
	busy = true
	fade_rect.color.a = 1.0
	_set_world_visible(true)
	if maya and not flags.has("maya_away"):
		maya_x = clampf(player.position.x - 40.0, walk_min, walk_max)
		maya.visible = true
		maya.modulate.a = 1.0
	_face(1.0)
	camera.reset_smoothing()
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 2.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		busy = false
		_set_hud_visible(true)
		_play_enter_lines())


func _office_talk() -> void:
	play_lines(_scene("ofis"), func():
		_close_dialog()
		busy = true
		# son yudum, sonra ayağa kalk
		var sip := _art("oscar_sip")
		var sit := player_pose
		var tw := create_tween()
		tw.tween_interval(0.4)
		if sip:
			tw.tween_callback(func(): player_pose = sip)
			tw.tween_interval(1.3)
			tw.tween_callback(func(): player_pose = sit)
			tw.tween_interval(0.5)
		else:
			tw.tween_property(player_sprite, "position:y", player_sprite.position.y - 1.0, 0.4)
			tw.tween_property(player_sprite, "position:y", player_sprite.position.y, 0.4)
			tw.tween_interval(0.6)
		# ayağa kalkma kareleri (art/oscar_stand.png)
		var stand: Array = _strip_frames(_art("oscar_stand"), 32) if _art("oscar_stand") != null else []
		# Kalkma karelerinde sandalye çizimden silinir; boş sandalye arkada belirir.
		tw.tween_callback(func():
			if office_chair:
				office_chair.visible = true)
		for f in stand:
			tw.tween_callback(func(): player_pose = f)
			tw.tween_interval(0.14)
		tw.tween_callback(func():
			player_pose = null
			player_sprite.position.y = -player_sprite.size.y
			flags["ofis_done"] = true
			if office_chair:
				office_chair.visible = true
			_set_hud_visible(true)
			# Ofiste Maya ile yapılacak bir konuşma (faz) varsa Maya o bitene kadar odada kalır.
			if _phase_pending("oscar_ofis"):
				maya_exit_after_phase = true
			else:
				_maya_exit_office()
			play_lines(_scene("ofis_after"), Callable())))


var maya_exit_after_phase := false

func _maya_exit_office() -> void:
	maya_exit_after_phase = false
	if not maya or not maya.visible:
		return
	var door := float(data["rooms"]["oscar_ofis"].get("door_x", room_w - 30.0))
	maya_go(door, 1.1, func():
		_sfx("door")
		var mt := maya.create_tween()
		mt.tween_property(maya, "modulate:a", 0.0, 0.3)
		mt.tween_callback(func():
			maya.visible = false
			maya.modulate.a = 1.0))


func _phase_pending(room: String) -> bool:
	for ph in data.get("phases", []):
		if flags.has(str(ph["flag"])):
			continue
		var rooms: Array = ph.get("rooms", [])
		if rooms.has(room) and _cond_ok(ph.get("requires", [])):
			return true
	return false


# ---------------------------------------------------------------- araba

## Sokakta arabaya biniş: Maya ve Oscar arabaya yürür, kapılar çarpar, araba hafifçe çöker, motor çalışır.
func _board_car() -> void:
	var car := _room_obj("car")
	if car.is_empty():
		_open_map(false)
		return
	busy = true
	var n: Control = car["node"]
	var cx := float(car["data"]["x"])
	var px := clampf(cx + 14.0, walk_min, walk_max)
	var mx := clampf(cx - 18.0, walk_min, walk_max)
	if maya:
		maya_go(mx, 1.3, Callable())
	var walk_t := absf(player.position.x - px) / SPEED
	player_walking_script = true
	_face(px - player.position.x)
	var tw := create_tween()
	tw.tween_property(player, "position:x", px, walk_t)
	tw.tween_callback(func():
		player_walking_script = false
		_face(-1.0))
	tw.tween_interval(maxf(0.0, absf(maya_x - mx) / (SPEED * 1.3) - walk_t) + 0.15)
	# Önce Maya biner
	tw.tween_callback(func(): _sfx("car_door"))
	if maya:
		tw.tween_property(maya, "modulate:a", 0.0, 0.25)
	tw.tween_property(n, "position:y", n.position.y + 1.0, 0.08)
	tw.tween_property(n, "position:y", n.position.y, 0.12)
	tw.tween_interval(0.35)
	# Sonra Oscar
	tw.tween_property(player, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): _sfx("car_door"))
	tw.tween_property(n, "position:y", n.position.y + 1.5, 0.08)
	tw.tween_property(n, "position:y", n.position.y, 0.14)
	tw.tween_interval(0.3)
	tw.tween_callback(func(): _sfx("engine"))
	# Motor titremesi
	for i in range(6):
		tw.tween_property(n, "position:y", n.position.y + (0.5 if i % 2 == 0 else 0.0), 0.06)
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		player.visible = false
		player.modulate.a = 1.0
		if maya:
			maya.visible = false
			maya.modulate.a = 1.0
		_open_map(true))


func _start_drive(dest: String = "muze_onu", spawn: float = 0.0) -> void:
	busy = true
	_build_drive()   # tween'ler düğümlere şimdiden bağlanabilsin diye önce kur
	var car_off_left := -drive_street_car.size.x * drive_street_car.scale.x - 20.0
	drive_panel.visible = false
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.5)
	tw.tween_callback(func():
		_advance_day_time()
		# Gündüz yağmur yok: yolculuk yağmuru ve sesi günün saatine göre.
		for rn in get_tree().get_nodes_in_group("screen_rain"):
			(rn as CanvasItem).visible = _is_rainy()
		_set_ambient("amb_yagmur" if _is_rainy() else "")
		drive_panel.visible = true
		drive_street.visible = true
		drive_road.visible = false
		drive_street.scale = Vector2.ONE
		_set_car_dir(drive_street_car, drive_dir)
		_set_car_dir(drive_road_car, drive_dir)
		drive_street_car.position.x = car_off_left if drive_dir > 0.0 else VIEW_W + 40.0)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.8)
	# 1) Sokak: araba durmadan bir yandan girip öbür yandan çıkar (kamera hafif yakınlaşır).
	tw.tween_property(drive_street_car, "position:x", VIEW_W + 40.0 if drive_dir > 0.0 else car_off_left, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(drive_street, "scale", Vector2(1.1, 1.1), 3.4).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(fade_rect, "color:a", 1.0, 0.7).set_delay(2.7)
	# 2) Yolculuk: araba ortada, yol ve direkler altından kayar.
	tw.tween_callback(func():
		drive_street.visible = false
		drive_road.visible = true
		driving = true
		drive_offset = 0.0)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.8)
	tw.tween_interval(1.0)
	var lines: Array = []
	if dest == "muze_onu" and not flags.has("drive_intro"):
		flags["drive_intro"] = true
		lines = _scene("drive")
	tw.tween_callback(func():
		if not lines.is_empty():
			_show_car_inside(true)
		play_lines(lines, func():
			_close_dialog()
			_show_car_inside(false)
			busy = true
			var by_car := false
			for o in data["rooms"][dest]["objects"]:
				if str(o["type"]) == "car":
					by_car = true
			var t2 := create_tween()
			t2.tween_interval(1.0 if not lines.is_empty() else 1.6)
			t2.tween_property(fade_rect, "color:a", 1.0, 0.8)
			t2.tween_callback(func():
				driving = false
				drive_panel.visible = false
				arriving = by_car
				load_room(dest, spawn))
			t2.tween_property(fade_rect, "color:a", 0.0, 0.8)
			t2.tween_callback(func():
				if by_car:
					_car_arrive()
				else:
					busy = false
					_room_event())))


## Yolculuk konuşması arabanın içinden: art/drive/araba_ic.png (Oscar ve Maya önde, camdan yağmurlu sokak).
## Hafif sarsıntı, camdan geçen sokak lambası ışığı ve yağmur kodla. Çizim yoksa dışarıdan görünüş kalır.
var car_inside: Control

## Araba içi iki bağlantılı plan: drive/araba_ic_maya (direksiyonda Maya, Oscar'ın koltuğundan)
## ve drive/araba_ic_oscar (yolcu koltuğunda Oscar, Maya'nın tarafından). Konuşan kişiye göre plan değişir.
## Çizim yoksa dışarıdan görünüş kalır (Vaka 2'nin radyo resmi artık burada kullanılmıyor).
var car_inside_img: TextureRect

func _car_inside_tex(who: String) -> Texture2D:
	var t := _art("drive/araba_ic_" + ("oscar" if who == "Oscar" else "maya"))
	if t == null:
		t = _art("drive/araba_ic")
	return t


func _car_inside_speaker(who: String) -> void:
	if not is_instance_valid(car_inside) or not is_instance_valid(car_inside_img):
		return
	if who != "Oscar" and who != "Maya":
		return
	var t := _car_inside_tex(who)
	if t != null and car_inside_img.texture != t:
		car_inside_img.texture = t


func _show_car_inside(on: bool) -> void:
	var tex := _car_inside_tex("Maya")
	if tex == null:
		return
	if on:
		if is_instance_valid(car_inside):
			car_inside.queue_free()
		var root := Control.new()
		root.size = Vector2(VIEW_W, VIEW_H)
		root.clip_contents = true
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drive_panel.add_child(root)
		car_inside = root
		var img := TextureRect.new()
		img.texture = tex
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.size = Vector2(VIEW_W + 8, VIEW_H + 8)
		img.position = Vector2(-4, -4)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(img)
		car_inside_img = img
		# Yol sarsıntısı
		var bob := img.create_tween().set_loops()
		bob.tween_property(img, "position:y", -3.0, 0.22).set_trans(Tween.TRANS_SINE)
		bob.tween_property(img, "position:y", -4.0, 0.3).set_trans(Tween.TRANS_SINE)
		bob.tween_property(img, "position:y", -5.0, 0.18).set_trans(Tween.TRANS_SINE)
		bob.tween_property(img, "position:y", -4.0, 0.26).set_trans(Tween.TRANS_SINE)
		# Geçen sokak lambası: sarı ışık bandı sağdan sola süzülür.
		var glow := ColorRect.new()
		glow.color = Color(1.0, 0.82, 0.45, 0.0)
		glow.size = Vector2(140, VIEW_H)
		glow.position = Vector2(VIEW_W, 0)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat
		root.add_child(glow)
		var gt := glow.create_tween().set_loops()
		gt.tween_property(glow, "position:x", VIEW_W, 0.0)
		gt.parallel().tween_property(glow, "color:a", 0.0, 0.0)
		gt.tween_property(glow, "position:x", -140.0, 1.1)
		gt.parallel().tween_property(glow, "color:a", 0.16, 0.45)
		gt.tween_interval(1.4)
		_add_screen_rain(root, -0.6)
		root.modulate.a = 0.0
		root.create_tween().tween_property(root, "modulate:a", 1.0, 0.5)
	elif is_instance_valid(car_inside):
		var r := car_inside
		car_inside = null
		var tw := r.create_tween()
		tw.tween_property(r, "modulate:a", 0.0, 0.5)
		tw.tween_callback(r.queue_free)


## Arabanın üstüne iki dönen teker koyar (art/araba_wheel.png). road: yolculukta sürekli döner.
func _add_wheels(car: Control, road: bool) -> void:
	var wt := _art("araba_wheel")
	if wt == null or not (car is TextureRect):
		return
	for c in CAR_WHEELS:
		var w := TextureRect.new()
		w.texture = wt
		w.size = wt.get_size()
		w.pivot_offset = wt.get_size() / 2.0
		w.position = (c as Vector2) - wt.get_size() / 2.0
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		car.add_child(w)
		wheels.append({"node": w, "car": car, "last_x": car.global_position.x, "road": road})


func _spin_wheels(delta: float) -> void:
	var keep: Array = []
	for e in wheels:
		var w = e["node"]
		if not is_instance_valid(w):
			continue
		keep.append(e)
		var car: Control = e["car"]
		var sc := car.get_global_transform().get_scale().x
		var x := car.global_position.x
		var spin := (x - float(e["last_x"])) / (5.0 * sc)
		if bool(e["road"]) and driving:
			spin += 220.0 / (5.0 * sc) * delta * drive_dir
		e["last_x"] = x
		(w as Control).rotation += spin
	wheels = keep


func _car_w() -> float:
	var t := _art("araba")
	return t.get_width() * DRIVE_CAR_SCALE if t else 160.0


## Arabanın tekerlek hizası (ekran pikseli). Çizim gelince yola göre ayarlanır.
const DRIVE_CAR_BOTTOM := 306.0
const DRIVE_CAR_SCALE := 3.0     # yol sahnelerinde araba (dünyada 1x, burada daha yakın çekim)


## Arabayı sağa (1) ya da sola (-1) baktırır: çizim aynalanır, tekerler de yer değiştirir.
func _set_car_dir(car: Control, dir: float) -> void:
	if car == null or not (car is TextureRect):
		return
	var flip := dir < 0.0
	if (car as TextureRect).flip_h == flip:
		return
	(car as TextureRect).flip_h = flip
	for w in car.get_children():
		var c := w as Control
		if c:
			c.position.x = car.size.x - c.position.x - c.size.x


func _make_drive_car(parent: Control, x: float) -> Control:
	var car_tex := _art("araba")
	var car: Control
	if car_tex:
		car = TextureRect.new()
		(car as TextureRect).texture = car_tex
		car.size = car_tex.get_size()
		car.scale = Vector2(DRIVE_CAR_SCALE, DRIVE_CAR_SCALE)
		car.position = Vector2(x, DRIVE_CAR_BOTTOM - car_tex.get_height() * DRIVE_CAR_SCALE)
	else:
		car = ColorRect.new()
		(car as ColorRect).color = C_BROWN
		car.size = Vector2(160, 50)
		car.position = Vector2(x, DRIVE_CAR_BOTTOM - 50.0)
	car.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(car)
	return car


## 344x192 çizimi 2x büyütüp ekrana ortalar.
func _drive_bg(parent: Control, tex: Texture2D, tile: bool) -> TextureRect:
	var trx := TextureRect.new()
	trx.texture = tex
	trx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tile:
		trx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trx.stretch_mode = TextureRect.STRETCH_TILE
		trx.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		trx.size = Vector2(VIEW_W / ZOOM + tex.get_width() * 2.0, tex.get_height())
	else:
		trx.size = tex.get_size()
	trx.scale = Vector2(ZOOM, ZOOM)
	trx.position = Vector2(-(tex.get_width() * ZOOM - VIEW_W) / 2.0 if not tile else 0.0, -(tex.get_height() * ZOOM - VIEW_H) / 2.0)
	parent.add_child(trx)
	return trx


## Çizimler: art/drive/street.png (sokak, 344x192), art/drive/sky.png (gökyüzü, sabit),
## art/drive/road.png (yol ve direkler, şeffaf üst, yatayda kesintisiz tekrar eden), isteğe bağlı art/drive/lamps.png.
func _build_drive() -> void:
	if drive_panel != null:
		return
	drive_panel = Control.new()
	drive_panel.size = Vector2(VIEW_W, VIEW_H)
	drive_panel.clip_contents = true
	drive_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(drive_panel)
	ui_root.move_child(drive_panel, 0)
	# sokak sahnesi
	drive_street = Control.new()
	drive_street.size = Vector2(VIEW_W, VIEW_H)
	drive_street.pivot_offset = Vector2(VIEW_W / 2.0, VIEW_H * 0.75)
	drive_panel.add_child(drive_street)
	var st := _art("drive/street")
	var sky_t := _art("drive/sky")
	var road_t := _art("drive/road")
	if st:
		_drive_bg(drive_street, st, false)
	elif sky_t and road_t:
		# Ayrı sokak çizimi yoksa gökyüzü + yol katmanı durağan olarak kullanılır.
		drive_sky_nodes.append(_drive_bg(drive_street, sky_t, false))
		drive_road_nodes.append(_drive_bg(drive_street, road_t, false))
	else:
		_build_drive_placeholder(drive_street, false)
	drive_street_car = _make_drive_car(drive_street, -200.0)
	_add_wheels(drive_street_car, false)
	# yolculuk sahnesi
	drive_road = Control.new()
	drive_road.size = Vector2(VIEW_W, VIEW_H)
	drive_panel.add_child(drive_road)
	var any_layer := false
	for layer in [["drive/sky", 0.0], ["drive/lamps", 90.0], ["drive/road", 220.0]]:
		var tex := _art(str(layer[0]))
		if tex == null:
			continue
		any_layer = true
		var sp := float(layer[1])
		var trx := _drive_bg(drive_road, tex, sp > 0.0)
		if str(layer[0]) == "drive/sky":
			drive_sky_nodes.append(trx)
		elif str(layer[0]) == "drive/road":
			drive_road_nodes.append(trx)
		if sp > 0.0:
			drive_layers.append({"node": trx, "speed": sp, "wrap": tex.get_width() * ZOOM})
	if not any_layer:
		_build_drive_placeholder(drive_road, true)
	var car := _make_drive_car(drive_road, VIEW_W / 2.0 - _car_w() / 2.0)
	_add_wheels(car, true)
	drive_road_car = car
	var bob := car.create_tween().set_loops()
	bob.tween_property(car, "position:y", car.position.y - 2.0, 0.18)
	bob.tween_property(car, "position:y", car.position.y, 0.18)
	# Ravenport'ta hep yağar: yolculukta da yağmur (araba ilerlerken damlalar eğik düşer).
	_add_screen_rain(drive_street, -0.15)
	_add_screen_rain(drive_road, -0.45)


func _add_screen_rain(parent: Control, slant: float) -> void:
	var rain := CPUParticles2D.new()
	rain.add_to_group("screen_rain")
	rain.visible = _is_rainy()
	rain.amount = 140
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(VIEW_W * 0.75, 2)
	rain.position = Vector2(VIEW_W * 0.6, -6)
	rain.direction = Vector2(slant, 1)
	rain.spread = 2.0
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 420.0
	rain.initial_velocity_max = 500.0
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 2.0
	rain.color = Color(0.75, 0.7, 0.6, 0.3)
	_rain_quality(rain)
	parent.add_child(rain)


## Gece yolu çizimleri gelene kadar geçici görüntü. moving: direkler ve şeritler kayar.
func _build_drive_placeholder(parent: Control, moving: bool) -> void:
	var sky := ColorRect.new()
	sky.color = Color("#0b0c16")
	sky.size = Vector2(VIEW_W, VIEW_H)
	parent.add_child(sky)
	var moon := ColorRect.new()
	moon.color = C_PALE
	moon.size = Vector2(22, 22)
	moon.position = Vector2(500, 40)
	parent.add_child(moon)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(40):
		var star := ColorRect.new()
		star.color = Color(C_PALE, rng.randf_range(0.3, 0.9))
		star.size = Vector2(2, 2)
		star.position = Vector2(rng.randf_range(0, VIEW_W), rng.randf_range(0, 180))
		parent.add_child(star)
	var lamps := Control.new()
	parent.add_child(lamps)
	for i in range(8):
		var x: float = i * 120.0
		var pole := ColorRect.new()
		pole.color = C_DARK
		pole.size = Vector2(4, 130)
		pole.position = Vector2(x, 160)
		lamps.add_child(pole)
		var head := ColorRect.new()
		head.color = C_YELLOW
		head.size = Vector2(16, 4)
		head.position = Vector2(x - 6, 158)
		lamps.add_child(head)
	var road := ColorRect.new()
	road.color = Color("#1a1612")
	road.size = Vector2(VIEW_W, 70)
	road.position = Vector2(0, 290)
	parent.add_child(road)
	var dashes := Control.new()
	parent.add_child(dashes)
	for i in range(12):
		var d := ColorRect.new()
		d.color = C_YELLOW
		d.size = Vector2(30, 3)
		d.position = Vector2(i * 70.0, 330)
		dashes.add_child(d)
	if moving:
		drive_layers.append({"node": lamps, "speed": 90.0, "wrap": 120.0})
		drive_layers.append({"node": dashes, "speed": 220.0, "wrap": 70.0})


func _update_drive(delta: float) -> void:
	if not driving:
		return
	drive_offset += delta
	for l in drive_layers:
		var sp: float = l["speed"]
		if sp <= 0.0:
			continue
		var wrap: float = l["wrap"]
		if drive_dir > 0.0:
			(l["node"] as Control).position.x = -fmod(drive_offset * sp, wrap)
		else:
			(l["node"] as Control).position.x = -wrap + fmod(drive_offset * sp, wrap)


# ================================================================ koşullar ve gün geçişleri

## "flag:x", "clue:x", "ded:x" koşullarının hepsi tutmalı; "a|b" ikisinden biri yeter.
func _cond_ok(reqs: Array) -> bool:
	for r in reqs:
		var any := false
		for part0 in str(r).split("|"):
			var part: String = str(part0)
			var neg := part.begins_with("!")
			if neg:
				part = part.substr(1)
			var kv := part.split(":")
			var k := kv[0]
			var v := part.substr(k.length() + 1)   # "flag:pressed:rook" gibi iki noktalı adlar bölünmesin
			var hit: bool = (k == "flag" and flags.has(v)) or (k == "clue" and clues.has(v)) or (k == "ded" and deductions.has(v)) or (k == "bag" and maya_bag >= int(v)) or (k == "visited" and flags.has("visited:" + v)) or (k == "here" and room_id == v) or (k == "looked" and looked.has(part.substr(7))) or (k == "asked" and flags.has(part)) or (k == "pairs" and not _ready_pairs().is_empty()) or (k == "pressed" and flags.has(part)) or (k == "n" and clues.size() >= int(v))
			if hit != neg:
				any = true
		if not any:
			return false
	return true


## data "phases": şartlar tamamlanınca bir kez oynar (gece biter, arama izni gelir...).
## Her yolculukta günün saati bir adım ilerler (ikinci günden itibaren).
## Gökyüzü: art/drive/sky_<saat>.png varsa o, yoksa gece çizimi saate göre renklenir.
func _advance_day_time() -> void:
	var prev := day_time
	if flags.has("gun2"):
		# Gün sabah başlar, her iki yolculukta bir adım ilerler, gecede durur (başa sarmaz).
		if day_time_fresh:
			day_time_fresh = false
			drives_today = 0
		else:
			drives_today += 1
		day_time = DAY_ORDER[mini(drives_today / 2, DAY_ORDER.size() - 1)]
	var sky := _art("drive/sky_" + day_time)
	if sky == null:
		sky = _art("drive/sky")
	for n in drive_sky_nodes:
		if is_instance_valid(n):
			(n as TextureRect).texture = sky
	# Sabah/öğle: sokak lambaları yanmaz, lambasız yol çizimi (drive/road_gunduz) kullanılır.
	var road: Texture2D = _art("drive/road_gunduz") if day_time in ["sabah", "ogle"] else null
	if road == null:
		road = _art("drive/road")
	for n in drive_road_nodes:
		if is_instance_valid(n):
			(n as TextureRect).texture = road
	var tint: Color = DAY_TINT[day_time] if _art("drive/sky_" + day_time) == null else Color(1, 1, 1)
	if drive_panel:
		drive_panel.modulate = tint
	if flags.has("gun2") and (day_time != prev or drives_today == 0):
		show_msg(str(DAY_NAMES[day_time]))


func _check_phases() -> bool:
	if _no_player() or room_id == "sorgu":
		return false
	for ph in data.get("phases", []):
		var f := str(ph["flag"])
		if flags.has(f):
			continue
		var rooms: Array = ph.get("rooms", [])
		if not rooms.is_empty() and not rooms.has(room_id):
			continue
		if not _cond_ok(ph.get("requires", [])):
			continue
		flags[f] = true
		if ph.has("day_time"):
			day_time = str(ph["day_time"])
			day_time_fresh = true
		_run_phase(ph)
		return true
	return false


func _run_phase(ph: Dictionary) -> void:
	phase_running = true
	if ph.has("choices"):
		var rest := ph.duplicate()
		rest.erase("choices")
		rest["lines"] = []
		play_lines(ph.get("lines", []), func(): _offer_choices(ph["choices"], func(): _run_phase(rest)))
		return
	play_lines(ph.get("lines", []), func():
		_close_dialog()
		for pf in ph.get("set_flag", []):
			flags[str(pf)] = true
		var cards: Array = ph.get("cards", [])
		var goto: Array = ph.get("goto", [])
		if goto.is_empty():
			phase_running = false
			_refresh_visibility()
			_refresh_npc_marks()
			if ph.has("msg"):
				show_msg(str(ph["msg"]))   # arayüz ipucu (ör. "Arabaya binince harita açılır"), anlatıcı satırı değil
			if maya_exit_after_phase and room_id == "oscar_ofis" and not _phase_pending("oscar_ofis"):
				_maya_exit_office()
			return
		busy = true
		var tw := create_tween()
		tw.tween_property(fade_rect, "color:a", 1.0, 0.6)
		tw.tween_callback(func():
			fade_rect.color.a = 0.0
			_play_cutscene(cards, func():
				load_room(str(goto[0]), float(goto[1]))
				var t2 := create_tween()
				t2.tween_property(fade_rect, "color:a", 0.0, 0.8)
				t2.tween_callback(func():
					phase_running = false
					play_lines(ph.get("after_lines", []), func():
						if ph.has("msg"):
							show_msg(str(ph["msg"])))))))


# ================================================================ şehir haritası

func _map_pin_open(pin: Dictionary) -> bool:
	return _cond_ok(pin.get("requires", []))


## Arabaya binince (ya da içerideki "Araba" kapısından) açılır. İğneye tıkla: yol, varış. Geri: iptal.
func _open_map(from_car: bool) -> void:
	var m: Dictionary = data.get("map", {})
	if m.is_empty():
		if from_car:
			_start_drive()
		return
	busy = true
	map_from_car = from_car
	_set_hud_visible(false)
	if map_panel != null:
		map_panel.queue_free()
	map_panel = Control.new()
	map_panel.size = Vector2(VIEW_W, VIEW_H)
	map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(map_panel)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.size = map_panel.size
	map_panel.add_child(bg)
	var tex := _art(str(m.get("art", "ui/harita")))
	var k := 1.0
	var off := Vector2.ZERO
	if tex:
		k = maxf(VIEW_W / float(tex.get_width()), VIEW_H / float(tex.get_height()))
		off = (Vector2(VIEW_W, VIEW_H) - Vector2(tex.get_size()) * k) / 2.0
		var img := TextureRect.new()
		img.texture = tex
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.size = Vector2(tex.get_size()) * k
		img.position = off
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_panel.add_child(img)
	var title := Label.new()
	title.text = "RAVENPORT"
	title.position = Vector2(0, BAR_H + 4)
	title.size = Vector2(VIEW_W, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", C_YELLOW)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	title.add_theme_constant_override("outline_size", 4)
	map_panel.add_child(title)
	for pin in m.get("pins", []):
		if not _map_pin_open(pin):
			continue
		var here := str(pin["room"]) == room_id
		var pos := off + Vector2(float(pin["mx"]), float(pin["my"])) * k
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		# Simge: art/ui/map_<id>.png varsa resim, yoksa pin "emoji" (ör. 🚨 📻), o da yoksa ◆.
		var ic := _art("ui/map_" + str(pin["id"]))
		var mark := "" if ic else str(pin.get("emoji", "◆")) + " "
		if ic:
			b.icon = ic
			b.expand_icon = false
		# Kısa ad ("short": "FCD") göz yormasın; bulunduğun yer soluk renkte ve başında ">" ile.
		b.text = ("> " if here else "") + mark + str(pin.get("short", pin["name"]))
		b.add_theme_font_size_override("font_size", 9)
		var col := C_PALE if here else C_YELLOW
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		b.add_theme_constant_override("outline_size", 4)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.1, 0.06, 0.03, 0.75)
		st.border_color = col
		st.set_border_width_all(1)
		st.content_margin_left = 4
		st.content_margin_right = 4
		var sh := st.duplicate() as StyleBoxFlat
		sh.bg_color = Color(0.35, 0.22, 0.08, 0.9)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		map_panel.add_child(b)
		b.reset_size()
		b.position = Vector2(clampf(pos.x - 6.0, 4.0, VIEW_W - b.size.x - 4.0), clampf(pos.y - b.size.y / 2.0, BAR_H + 22.0, VIEW_H - BAR_H - 40.0))
		var hint := str(pin.get("hint", ""))
		b.mouse_entered.connect(func():
			if is_instance_valid(map_hint):
				map_hint.text = "Oscar: " + hint)
		b.mouse_exited.connect(func():
			if is_instance_valid(map_hint):
				map_hint.text = "Gideceğin yeri seç.")
		if here:
			b.pressed.connect(_close_map.bind(true))
		else:
			b.pressed.connect(_travel.bind(pin))
			if not flags.has("visited:" + str(pin["room"])):
				var bt := b.create_tween().set_loops()
				bt.tween_property(b, "modulate:a", 0.45, 0.6).set_trans(Tween.TRANS_SINE)
				bt.tween_property(b, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	map_hint = Label.new()
	map_hint.text = "Gideceğin yeri seç."
	map_hint.position = Vector2(20, VIEW_H - BAR_H - 34)
	map_hint.size = Vector2(VIEW_W - 40, 28)
	map_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_hint.add_theme_font_size_override("font_size", 10)
	map_hint.add_theme_color_override("font_color", C_PALE)
	map_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	map_hint.add_theme_constant_override("outline_size", 4)
	map_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(map_hint)
	var back := _sol_button("Geri", Color(0.85, 0.74, 0.52))
	back.position = Vector2(12, BAR_H + 4)
	back.pressed.connect(_close_map.bind(true))
	map_panel.add_child(back)
	map_panel.modulate.a = 0.0
	map_panel.create_tween().tween_property(map_panel, "modulate:a", 1.0, 0.3)
	_sfx("book")


## cancel: Geri. Arabadan açıldıysa Oscar ve Maya arabadan iner.
func _close_map(cancel: bool) -> void:
	if map_panel == null:
		return
	_sfx("click")
	var panel := map_panel
	map_panel = null
	map_hint = null
	panel.visible = false
	panel.queue_free()
	_set_hud_visible(true)
	if cancel:
		if map_from_car:
			_unboard_car()
		else:
			busy = false


func _travel(pin: Dictionary) -> void:
	var dest := str(pin["room"])
	# Haritada hedef bulunduğumuz yerin solundaysa araba sola gider; bilinmiyorsa her yolculukta yön değişir.
	var here_mx := -1.0
	for p in data.get("map", {}).get("pins", []):
		if str(p["room"]) == room_id:
			here_mx = float(p.get("mx", -1))
	if here_mx >= 0.0 and pin.has("mx"):
		drive_dir = -1.0 if float(pin["mx"]) < here_mx else 1.0
	else:
		drive_dir = -drive_dir
	flags["visited:" + dest] = true
	var from_car := map_from_car
	_close_map(false)
	if from_car:
		_start_drive(dest, float(pin.get("x", 60)))
		return
	# içeriden: önce dışarı çıkıp arabaya binilmiş sayılır
	_sfx("engine")
	_start_drive(dest, float(pin.get("x", 60)))


## Haritada Geri: arabadan inilir, kimse bir yere gitmez.
func _unboard_car() -> void:
	var car := _room_obj("car")
	var cx := float(car["data"]["x"]) if not car.is_empty() else player.position.x
	# Arabanın içinden değil yanından insinler: arabanın sağ ucunun biraz ötesi.
	var half := 26.0
	if not car.is_empty():
		var cn: Control = car["node"]
		half = cn.size.x * cn.scale.x / 2.0
	player.position.x = clampf(cx + half + 14.0, walk_min, walk_max)
	player.visible = true
	player.modulate.a = 0.0
	_sfx("car_door")
	var tw := create_tween()
	tw.tween_property(player, "modulate:a", 1.0, 0.3)
	tw.tween_callback(func():
		if maya:
			maya_x = clampf(cx + half + 34.0, walk_min, walk_max)
			maya.visible = true
			maya.modulate.a = 0.0
			maya_follow()
			maya.create_tween().tween_property(maya, "modulate:a", 1.0, 0.3)
		busy = false)


## Araba soldan gelip yanaşır; E/F ya da tıklama ile inilir.
func _car_arrive() -> void:
	busy = true
	in_car = true
	player.visible = false
	if maya:
		maya.visible = false
	var car := _room_obj("car")
	if car.is_empty():
		car_parked = true
		_exit_car()
		return
	var n: Control = car["node"]
	var final_x: float = float(n.get_meta("final_x", n.position.x))
	n.position.x = -n.size.x * n.scale.x - 40.0
	car_tween = create_tween()
	var tw := car_tween
	tw.tween_property(n, "position:x", final_x, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		car_parked = true
		show_msg("Arabadan in: {key:interact2} / {key:interact}"))


func _exit_car() -> void:
	if not in_car or not car_parked or (car_tween and car_tween.is_running()):
		return
	in_car = false
	arriving = false
	flags["arrived"] = true
	var car := _room_obj("car")
	var cx := float(car["data"]["x"]) if not car.is_empty() else player.position.x
	player.position.x = clampf(cx + 26.0, walk_min, walk_max)
	player.visible = true
	player.modulate.a = 0.0
	_face(1.0)
	busy = true
	_sfx("car_door")
	var tw := create_tween()
	tw.tween_property(player, "modulate:a", 1.0, 0.3)
	tw.tween_interval(0.3)
	tw.tween_callback(func():
		_sfx("car_door")
		if maya:
			maya_x = clampf(cx + 4.0, walk_min, walk_max)
			maya.modulate.a = 0.0
			maya_follow()
			maya.create_tween().tween_property(maya, "modulate:a", 1.0, 0.3))
	tw.tween_interval(0.4)
	tw.tween_callback(func():
		busy = false
		_play_enter_lines())


## Torbadan tekrarsız bir replik çeker; torba bitince karıştırılıp yeniden dolar.
## Replik "metin" ya da ["Konuşan", "metin"] olabilir.
func _pick_quip(key: String) -> Array:
	var bag: Array = quip_bag.get(key, [])
	if bag.is_empty():
		bag = (data.get(key, ["..."]) as Array).duplicate()
		bag.shuffle()
	var q = bag.pop_back()
	quip_bag[key] = bag
	if q is Array:
		return q
	return ["Maya", str(q)]


## Tanışılmamış kişinin adı görünmez.
func _npc_label(did: String) -> String:
	# "no_note": sahneye başka anahtarla giren tanıdık kişi (Stan depoda); adı bilinir, ünlem çıkmaz.
	if bool(data["dialogues"][did].get("no_note", false)):
		return str(data["dialogues"][did]["name"])
	if not flags.has("seen_" + did) and not flags.has("seen_" + did.rstrip("0123456789")):
		return "???"
	return str(data["dialogues"][did]["name"])


## Kafadaki ünlem: tanışılmadıysa ya da sorulmamış soru varsa görünür.
func _refresh_npc_marks() -> void:
	for m in npc_marks:
		# Yüzleşme sahnesinde kimseye "konuş" işareti çıkmaz.
		(m["mark"] as Control).visible = summoned == "" and _npc_open(str(m["data"]["dialogue"]))


## Tanışılmadıysa ya da sorulmamış bir soru kaldıysa true.
func _npc_open(did: String) -> bool:
	if _npc_label(did) == "???":
		return true
	for t in data["dialogues"][did].get("topics", []):
		if t.has("requires_clue") and not clues.has(t["requires_clue"]):
			continue
		if t.has("requires_flag") and not _has_flags(t["requires_flag"]):
			continue
		if not _cond_ok(t.get("requires", [])):
			continue
		if not flags.has("asked:" + did + ":" + str(t["q"])):
			return true
	return false


## Sol üstte vakanın o anki sorusu.
func _build_goals() -> void:
	goals_box = PanelContainer.new()
	goals_box.position = Vector2(8, BAR_H + 4)
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(0.03, 0.02, 0.015, 0.62)
	gs.content_margin_left = 7
	gs.content_margin_right = 8
	gs.content_margin_top = 4
	gs.content_margin_bottom = 5
	gs.corner_radius_top_left = 2
	gs.corner_radius_top_right = 2
	gs.corner_radius_bottom_left = 2
	gs.corner_radius_bottom_right = 2
	goals_box.add_theme_stylebox_override("panel", gs)
	goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(goals_box)
	goals_label = Label.new()
	goals_label.custom_minimum_size = Vector2(230, 0)
	goals_label.add_theme_font_size_override("font_size", 9)
	goals_label.add_theme_color_override("font_color", C_PALE)
	goals_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02))
	goals_label.add_theme_constant_override("outline_size", 3)
	goals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f := _ui_font()
	if f:
		goals_label.add_theme_font_override("font", f)
	goals_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goals_box.add_child(goals_label)


var goal_shown := ""

func _update_goals() -> void:
	if goals_label == null:
		return
	var txt := ""
	if not busy and not paused and not in_car and not _no_player() and room_id != "sorgu":
		txt = _goal_text()
	if txt != goals_label.text:
		goals_label.text = txt
		goals_box.reset_size()
		if txt != "" and txt != goal_shown:
			# Yeni hedef: kısa bir parlama, göz oraya kaysın.
			goal_shown = txt
			goals_box.modulate = Color(1.9, 1.7, 1.1)
			goals_box.create_tween().tween_property(goals_box, "modulate", Color(1, 1, 1), 1.2)
	goals_box.visible = txt != ""


## Sol üst: şu an ne yapılacağı. data "goals": [{text, requires, until, room}]. En son açılan hedef yazılır
## (küpe bulununca "Küpenin sahibini bul"); o bitince bir öncekine dönülür. Aynı anda açılanlarda listede sonraki kazanır.
## Berat 2026-12-31: soru sorma, cevabı ve şifreyi söyleme; gidişatı göster, oyuncu etrafı inceledikçe değişsin.
var goal_since: Dictionary = {}   # hedef sırası -> kaçıncı açıldığı
var goal_n := 0

func _goal_text() -> String:
	var best := ""
	var best_n := -1
	var gs: Array = data.get("goals", [])
	for i in gs.size():
		var gd: Dictionary = gs[i]
		var key := str(i)
		if not _cond_ok(gd.get("requires", [])) or (gd.has("until") and not (gd["until"] as Array).is_empty() and _cond_ok(gd["until"])):
			goal_since.erase(key)
			continue
		if not goal_since.has(key):
			goal_n += 1
			goal_since[key] = goal_n
		if gd.has("room") and str(gd["room"]) != room_id:
			continue
		if int(goal_since[key]) > best_n:
			best_n = int(goal_since[key])
			best = str(gd["text"])
	return best


## Bir diyaloğun portre çizimi: speakers tablosu, yoksa id'nin rakamsız hali (vivian2 -> vivian).
func _npc_art(did: String) -> String:
	var d: Dictionary = data["dialogues"][did]
	if d.has("art"):
		return str(d["art"])
	var speakers: Dictionary = data.get("speakers", {})
	var nm := str(d["name"])
	if speakers.has(nm):
		return str(speakers[nm])
	if speakers.has(nm.split(" ")[0]):
		return str(speakers[nm.split(" ")[0]])
	return did.rstrip("0123456789")


## Mekanın "enter_lines" satırları ilk girişte bir kez oynar; yoksa sırası gelen bir NPC çıkışı.
func _play_enter_lines() -> void:
	var r: Dictionary = data["rooms"][room_id]
	var key := "entered_" + room_id
	if r.has("enter_lines") and not flags.has(key):
		flags[key] = true
		play_lines(r["enter_lines"], Callable())
		return
	_try_interjection()


## Şüpheli, Oscar odaya girince yanına gelip itiraz eder; oyuncu cevap seçer.
func _try_interjection() -> void:
	for it in data.get("interjections", []):
		var id := "inter_" + str(it["id"])
		if flags.has(id) or str(it["room"]) != room_id:
			continue
		if it.has("clue") and not clues.has(it["clue"]):
			continue
		# Oscar'la henüz tanışmamış biri kendiliğinden gelip konuşmaz.
		if not flags.has("seen_" + str(it["npc"])):
			continue
		var npc := {}
		for e in room_objects:
			if str(e["data"]["type"]) == "npc" and str(e["data"]["dialogue"]).rstrip("0123456789") == str(it["npc"]) and (e["node"] as Control).visible:
				npc = e
		if npc.is_empty():
			continue
		flags[id] = true
		current_npc = str(npc["data"]["dialogue"])
		_npc_walk_up(npc, func():
			_face_each_other(npc["data"])
			_sfx("blip")
			_interjection_talk(it))
		return


func _interjection_talk(it: Dictionary) -> void:
	play_lines(it["lines"], func():
		_clear_choices()
		busy = true
		dialog_panel.visible = true
		_offer_choices(it.get("choices", []), Callable()))


## Şüpheli itiraz etmeden önce yürüyerek Oscar'ın yanına gelir (art/<ad>_walk.png).
func _npc_walk_up(e: Dictionary, done: Callable) -> void:
	var o: Dictionary = e["data"]
	var n: Control = e["node"]
	var ox := float(o["x"])
	var side := 1.0 if ox > player.position.x else -1.0
	var tx := clampf(player.position.x + side * 26.0, walk_min, walk_max)
	var dist := absf(tx - ox)
	if dist < 6.0:
		done.call()
		return
	busy = true
	var anim := {}
	for a in npc_anims:
		if a["node"] == n:
			anim = a
	# Yürüme çizimi olmayan (sabit) NPC kaymasın: yerinde durup konuşur.
	if anim.is_empty() or (anim["walk"] as Array).is_empty():
		busy = false
		done.call()
		return
	anim["moving"] = true
	var step := func(x: float) -> void:
		o["x"] = x
		n.position.x = x - n.size.x / 2.0
	var tw := create_tween()
	tw.tween_method(step, ox, tx, dist / 45.0)
	tw.tween_callback(func():
		if not anim.is_empty():
			anim["moving"] = false
		busy = false
		done.call())


## Kişi odanın kapısına (Oscar'ın girdiği en yakın kapı) hızlı adımlarla yürüyüp çıkar,
## ya da kapı sesiyle kapıda belirip kendi yerine yürür. Yürüme çizimi yoksa sadece solup belirir.
var maya_face_lock := 0.0   # 0 değilse Maya o yöne bakar (omuz atarken kapıya)


func _maya_shove(door_x: float, done: Callable) -> void:
	if maya == null or not maya.visible:
		_sfx("kapi_gum" if sfx.has("kapi_gum") else "kilitli")
		done.call()
		return
	busy = true
	var side := -1.0 if maya_x < door_x else 1.0
	var stand := clampf(door_x + side * 16.0, walk_min, walk_max)
	var into := -side   # kapıya doğru yön
	maya_go(stand, 1.6, func():
		maya_face_lock = into
		var hit := func(last: bool) -> void:
			_sfx("kapi_gum" if sfx.has("kapi_gum") else "kilitli")
			if last:
				_sfx("door")
			var cam0 := camera.offset
			var ct := create_tween()
			for i in 4:
				ct.tween_property(camera, "offset", cam0 + Vector2(randf_range(-2, 2), randf_range(-1.5, 1.5)), 0.03)
			ct.tween_property(camera, "offset", cam0, 0.04)
		var set_x := func(x: float) -> void:
			maya_x = x
			maya_target = x
		var tw := create_tween()
		for k in 2:
			tw.tween_method(set_x, stand, stand - into * 4.0, 0.2).set_trans(Tween.TRANS_SINE)
			tw.tween_method(set_x, stand - into * 4.0, stand + into * 7.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(hit.bind(k == 1))
			tw.tween_method(set_x, stand + into * 7.0, stand, 0.22).set_trans(Tween.TRANS_SINE)
			tw.tween_interval(0.35)
		tw.tween_callback(func():
			maya_face_lock = 0.0
			maya_follow()
			done.call()))


## Kişi odada verilen noktaya yürür ve orada kalır (odadan çıkılınca eski yerine döner).
func _npc_go(did: String, x: float, done: Callable) -> void:
	var e := {}
	for re in room_objects:
		if str(re["data"]["type"]) == "npc" and str(re["data"].get("dialogue", "")) == did and (re["node"] as Control).visible:
			e = re
	if e.is_empty():
		done.call()
		return
	var o: Dictionary = e["data"]
	var n: Control = e["node"]
	if not npc_home.has(did):
		npc_home[did] = float(o["x"])
	var from_x := float(o["x"])
	var anim := {}
	for a in npc_anims:
		if a["node"] == n:
			anim = a
	var can_walk := not anim.is_empty() and not (anim["walk"] as Array).is_empty()
	var y0 := n.position.y
	o["_dir"] = signf(x - from_x)
	if can_walk:
		anim["moving"] = true
	elif n is TextureRect:
		(n as TextureRect).flip_h = (x > from_x) != (str(o.get("faces", "right")) == "right")
	var was_busy := busy
	busy = true
	var step := func(v: float) -> void:
		o["x"] = v
		n.position.x = v - n.size.x / 2.0
		if not can_walk:
			n.position.y = y0 - (1.0 if int(absf(v - from_x) / 5.0) % 2 == 1 else 0.0)
	var tw := create_tween()
	tw.tween_method(step, from_x, x, maxf(0.2, absf(x - from_x) / 75.0))
	tw.tween_callback(func():
		if not anim.is_empty():
			anim["moving"] = false
		o.erase("_dir")
		step.call(x)
		n.position.y = y0
		busy = was_busy
		done.call())


var npc_home: Dictionary = {}   # "walk:" ile yer değiştirenlerin asıl yeri

func _npc_door_walk(did: String, entering: bool, done: Callable) -> void:
	# "exit:leo,riley_leo": birden fazla kişi aynı anda kapıdan çıkar (polis şüpheliyi önüne katıp götürür).
	if "," in did:
		var ids := did.split(",", false)
		var left := [ids.size()]
		for i in ids.size():
			var one := str(ids[i]).strip_edges()
			var fin := func() -> void:
				left[0] -= 1
				if left[0] == 0:
					done.call()
			# Arkadaki kişi bir adım geriden gelir.
			if i == 0:
				_npc_door_walk(one, entering, fin)
			else:
				_wait(0.25 * i, _npc_door_walk.bind(one, entering, fin))
		return
	enter_hold.erase(did)
	var e := {}
	# Aynı kişinin birden fazla nesnesi olabilir: çıkışta ekranda görüneni, girişte artık görünmesi gerekeni al.
	for re in room_objects:
		if str(re["data"]["type"]) == "npc" and str(re["data"].get("dialogue", "")) == did:
			var want: bool = _obj_visible(re["data"]) if entering else (re["node"] as Control).visible
			if want or e.is_empty():
				e = re
	if e.is_empty():
		done.call()
		return
	var o: Dictionary = e["data"]
	var n: Control = e["node"]
	var home := float(o["x"])
	var door_x := home
	var best := INF
	for re in room_objects:
		if str(re["data"]["type"]) == "door":
			var dx := float(re["data"]["x"])
			if absf(dx - home) < best:
				best = absf(dx - home)
				door_x = dx
	# "door_x": en yakın kapı yanlışsa (Benny depodan çıkar, dükkan kapısından değil).
	if o.has("door_x"):
		door_x = float(o["door_x"])
	var anim := {}
	for a in npc_anims:
		if a["node"] == n:
			anim = a
	var can_walk := not anim.is_empty() and not (anim["walk"] as Array).is_empty()
	# Yürüme çizimi olmayan kişi de kapıya kadar gider (Berat: Leo tutuklanınca yerinde kayboluyordu);
	# adım hissi için her birkaç pikselde bir piksel sekerek ilerler. Yürüme çizimi Ocak PixelLab turunda.
	var glide := not can_walk and bool(o.get("glide_exit", true)) and absf(door_x - home) > 8.0
	if not can_walk and not glide:
		door_x = home
	var from_x := door_x if entering else home
	var to_x := home if entering else door_x
	var was_busy := busy
	busy = true
	var y0 := n.position.y
	var step := func(x: float) -> void:
		o["x"] = x
		n.position.x = x - n.size.x / 2.0
		if glide:
			n.position.y = y0 - (1.0 if int(absf(x - from_x) / 5.0) % 2 == 1 else 0.0)
	step.call(from_x)
	n.visible = true
	o["_dir"] = signf(to_x - from_x)
	if can_walk:
		anim["moving"] = true
	var tw := create_tween()
	if entering:
		_sfx("door")
		n.modulate.a = 0.0
		tw.tween_interval(0.35)
		tw.tween_property(n, "modulate:a", 1.0, 0.25)
	if glide and n is TextureRect:
		var faces_right := str(o.get("faces", "right")) == "right"
		(n as TextureRect).flip_h = (to_x > from_x) != faces_right
	if can_walk or glide:
		tw.tween_method(step, from_x, to_x, absf(to_x - from_x) / 75.0)
	if not entering:
		tw.tween_property(n, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func(): _sfx("door"))
		tw.tween_interval(0.3)
	tw.tween_callback(func():
		if not anim.is_empty():
			anim["moving"] = false
		o.erase("_dir")
		step.call(home)
		n.position.y = y0
		n.modulate.a = 1.0
		# Çıkan kişi bayrağı sonradan konsa bile (set_flag_after) geri belirmesin.
		n.visible = _obj_visible(o) if entering else false
		if not entering and bool(o.get("once", false)):
			flags["gone:" + did] = true
		busy = was_busy
		done.call())


## Dış mekanlar günün saatine göre: rooms/<id>_<saat>.png, sabah/öğlen için rooms/<id>_gunduz.png, yoksa gece çizimi.
func _room_tex(id: String) -> Texture2D:
	var t := _art("rooms/" + id + "_" + day_time)
	if t == null and day_time in ["sabah", "ogle"]:
		t = _art("rooms/" + id + "_gunduz")
	if t == null:
		t = _art("rooms/" + id)
	return t


## Hangi saat çizimi kullanılıyor: "aksam", "gunduz" gibi; gece/varsayılan çizimde "".
## Oda ve nesnelerde "<alan>_<varyant>" (ör. "floor_y_gunduz", "x_aksam") o çizime özel değeri verir.
func _room_variant(id: String) -> String:
	if _art("rooms/" + id + "_" + day_time) != null:
		return day_time
	if day_time in ["sabah", "ogle"] and _art("rooms/" + id + "_gunduz") != null:
		return "gunduz"
	return ""


func _variant_obj(o: Dictionary, rv: String) -> Dictionary:
	if rv == "":
		return o
	var out := o
	var copied := false
	for k in ["x", "y", "w", "h", "spawn_x", "label_y", "label_dx"]:
		var vk: String = str(k) + "_" + rv
		if o.has(vk):
			if not copied:
				out = o.duplicate()
				copied = true
			out[k] = o[vk]
	return out


## "optional_rooms": {oda: yerine}. Odanın çizimi (rooms/<oda>.png) henüz yoksa oda hiç yokmuş gibi davranılır:
## haritadaki iğne "yerine" odasını açar, o odadaki kapı "else" ile verilen hedefe gider. Çizim gelince kendiliğinden açılır.
func _fold_optional_rooms() -> void:
	var opt: Dictionary = data.get("optional_rooms", {})
	for id in opt:
		if ResourceLoader.exists("res://art/rooms/" + str(id) + ".png"):
			continue
		data["rooms"].erase(id)
		for pin in data.get("map", {}).get("pins", []):
			if str(pin["room"]) == str(id):
				pin["room"] = opt[id]
				pin["x"] = pin.get("else_x", pin["x"])
		for r in data["rooms"]:
			for o in data["rooms"][r].get("objects", []):
				if str(o.get("to", "")) == str(id):
					o.merge(o.get("else", {}), true)


func load_room(id: String, spawn_x: float) -> void:
	enter_hold.clear()
	if id != room_id:
		patience.clear()
		shut_npc.clear()
	flags["visited:" + id] = true
	room_id = id
	# Ortam sesi: odada "ambient" yoksa dış mekanlarda yağmur (Ravenport'ta hep yağar).
	var rdat: Dictionary = data["rooms"].get(id, {})
	_set_ambient(_room_ambient(id))
	for c in room_layer.get_children():
		room_layer.remove_child(c)
		c.queue_free()
	for c in fx_layer.get_children():
		fx_layer.remove_child(c)
		c.queue_free()
	for c in front_layer.get_children():
		front_layer.remove_child(c)
		c.queue_free()
	for re0 in room_objects:
		var od0: Dictionary = re0["data"]
		if npc_home.has(str(od0.get("dialogue", ""))):
			od0["x"] = npc_home[str(od0["dialogue"])]
	npc_home.clear()
	room_objects.clear()
	npc_marks.clear()
	bg_nodes.clear()
	npc_anims.clear()
	door_labels.clear()
	var r: Dictionary = data["rooms"][id]
	room_w = float(r["width"])
	var rv := _room_variant(id)
	floor_y = float(r.get("floor_y_" + rv, r.get("floor_y", DEFAULT_FLOOR_Y)))
	char_scale = 1.0   # Berat kararı (2026-11-28): karakterler her mekanda sabit 1x, sahneler bu ölçüye göre çizilir
	if player_sprite:
		player_sprite.pivot_offset = Vector2(player_sprite.size.x / 2.0, player_sprite.size.y)
		player_sprite.scale = Vector2(char_scale, char_scale)
	var mk := str(data.get("music", ""))
	if id == "sorgu" and summoned != "":
		mk = str(data.get("music_tense", "sorgu"))
	_play_music(mk)
	var bg_tex := _room_tex(id)
	room_h = WORLD_H
	if bg_tex:
		# Yüksek çözünürlüklü mekan (ör. 688x384): iki kat ayrıntı, dünyada 344x192 yer kaplar.
		# Pencere tam sayı katıyla büyüdüğü için her doku pikseli ekranda net kalır.
		var bg_k := maxf(1.0, floorf(bg_tex.get_height() / 190.0))
		room_w = maxf(room_w, bg_tex.get_width() / bg_k)
		room_h = maxf(WORLD_H, bg_tex.get_height() / bg_k)
		var bg_node := _child_tex(room_layer, Vector2.ZERO, bg_tex)
		bg_node.scale = Vector2.ONE / bg_k
		if bg_k > 1.0:
			bg_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg_nodes.append(bg_node)
	else:
		_draw_fallback_room(r)
	# Yürünebilir aralık: "walk": [min, max] (ör. holde soldaki kapıların üstüne basılmasın).
	var wl: Array = r.get("walk", [8.0, room_w - 8.0])
	if bool(r.get("no_player", false)):
		wl = [room_w / 2.0, room_w / 2.0]
		spawn_x = room_w / 2.0
	walk_min = float(wl[0])
	walk_max = float(wl[1])
	for o in r["objects"]:
		_spawn_object(_variant_obj(o, rv), bg_tex != null)
	if bool(r.get("rain", false)) and _is_rainy():
		_add_rain()
	player.position = Vector2(clampf(spawn_x, walk_min, walk_max), floor_y)
	# Odaya girince Oscar odanın içine baksın; Maya arkasında dursun (o da aynı yöne bakar).
	var in_dir := 1.0 if player.position.x <= room_w / 2.0 else -1.0
	_face(in_dir)
	maya_x = clampf(player.position.x - in_dir * 22.0 * char_scale, walk_min, walk_max)
	if absf(maya_x - player.position.x) < 12.0:
		maya_x = clampf(player.position.x + in_dir * 22.0 * char_scale, walk_min, walk_max)
	# Sahne 180'den uzunsa (PixelLab 192) dikeyde ortala.
	# Alt/üst siyah bantlar dünyadan BAR_H/ZOOM kadar örter: zemini bandın üstünde tut,
	# gerekirse kamera odanın altına taşabilsin (bandın arkası zaten siyah).
	var bar_w := BAR_H / ZOOM
	camera.limit_top = int(-bar_w)
	if bool(r.get("no_player", false)):
		camera.position = Vector2(0, room_h / 2.0 - floor_y)
	else:
		# Alt bant resmin altından başlar: ayağın altında resmin zemin şeridi tamamen görünür.
		var view_bottom := maxf(room_h, floor_y + FEET_MARGIN) + bar_w
		camera.position = Vector2(0, view_bottom - VIEW_H / ZOOM / 2.0 - floor_y)
	camera.limit_right = int(room_w)
	camera.limit_bottom = int(maxf(room_h, floor_y + FEET_MARGIN) + bar_w)
	camera.reset_smoothing()
	talk_npc_x = -1.0
	eye_on = false
	eye_uses = 3
	_update_eye_button()
	target_x = -1.0
	pending_action = Callable()
	_refresh_visibility()
	_refresh_npc_marks()
	show_msg((str(r["place"]) + "  ·  " if r.has("place") else "") + str(r["name"]))
	_complete_lab()
	maya_chat_idle = 0.0
	_room_setup(id, spawn_x)


## Sahne çizimi (art/rooms/<id>.png) yokken basit duvar ve zemin.
func _draw_fallback_room(r: Dictionary) -> void:
	var wall := Color.html(str(r.get("bg", "#2b1d14")))
	bg_nodes.append(_child_rect(room_layer, Vector2.ZERO, Vector2(room_w, WORLD_H), wall))
	bg_nodes.append(_child_rect(room_layer, Vector2(0, floor_y - 40), Vector2(room_w, 40), wall.darkened(0.25)))
	bg_nodes.append(_child_rect(room_layer, Vector2(0, floor_y - 42), Vector2(room_w, 2), C_BROWN))
	bg_nodes.append(_child_rect(room_layer, Vector2(0, floor_y - 4), Vector2(room_w, 4), C_BROWN))
	bg_nodes.append(_child_rect(room_layer, Vector2(0, floor_y), Vector2(room_w, WORLD_H - floor_y), C_BLACK))
	for d in r.get("decor", []):
		var w: float = float(d["w"])
		var h: float = float(d["h"])
		var pos := Vector2(float(d["x"]) - w / 2.0, floor_y - float(d.get("y", 0)) - h)
		bg_nodes.append(_child_rect(room_layer, pos, Vector2(w, h), Color.html(str(d.get("color", "#3a2a1e")))))


func _add_rain() -> void:
	var rain := CPUParticles2D.new()
	rain.amount = 120
	rain.lifetime = 0.8
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(room_w / 2.0, 2)
	rain.position = Vector2(room_w / 2.0, -4)
	rain.direction = Vector2(-0.15, 1)
	rain.spread = 2.0
	rain.gravity = Vector2(0, 0)
	rain.initial_velocity_min = 220.0
	rain.initial_velocity_max = 260.0
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 1.0
	rain.color = Color(0.75, 0.7, 0.6, 0.35)
	_rain_quality(rain)
	fx_layer.add_child(rain)


func _spawn_object(o: Dictionary, has_bg: bool) -> void:
	var t: String = str(o["type"])
	var w: float = maxf(float(o.get("w", 6)), 4.0)
	var h: float = maxf(float(o.get("h", 6)), 4.0)
	var col := C_YELLOW
	var label_text := ""
	var art_key := ""
	match t:
		"clue":
			art_key = str(o["id"])
		"npc":
			art_key = str(o.get("art", o["dialogue"]))
			w = 18.0
			h = 44.0
			col = C_LIGHT
		"look":
			art_key = str(o.get("art", ""))
			col = C_LIGHT
		"car":
			art_key = str(o.get("art", "araba"))
			w = 80.0
			h = 30.0
			col = C_BROWN
		"door":
			art_key = str(o.get("art", "door"))
			w = float(o.get("w", 24))
			h = float(o.get("h", 54))
			col = C_DARK
			label_text = str(o.get("label", data["rooms"][o["to"]]["name"]))
	var tex := _art(art_key)
	var frames: Array = []
	var walk_frames_npc: Array = []
	if t == "npc" and tex:
		var idle_key := str(o.get("idle", art_key + "_idle"))
		frames = _strip_frames(_art(idle_key), tex.get_width())
		if _art(art_key + "_walk"):
			walk_frames_npc = _strip_frames(_art(art_key + "_walk"), tex.get_width())
	if tex:
		w = tex.get_width()
		h = tex.get_height()
	var pos := Vector2(float(o["x"]) - w / 2.0, floor_y - float(o.get("y", 0)) - h)
	var n: Control
	var parent: Node = front_layer if (t == "car" or bool(o.get("front", false))) else room_layer
	if tex:
		n = _child_tex(parent, pos, tex)
	else:
		n = _child_rect(parent, pos, Vector2(w, h), col)
		if t == "door":
			# kapı çerçevesi ve tokmak; sahne çizimi varsa kapı görünmez, sadece tıklanır
			if has_bg:
				(n as ColorRect).color = Color(0, 0, 0, 0)
			else:
				_child_rect(n, Vector2(-2, -2), Vector2(w + 4, 2), C_BROWN)
				_child_rect(n, Vector2(-2, 0), Vector2(2, h), C_BROWN)
				_child_rect(n, Vector2(w, 0), Vector2(2, h), C_BROWN)
				_child_rect(n, Vector2(w - 6, h / 2.0), Vector2(2, 2), C_YELLOW)
	if t == "npc":
		n.pivot_offset = Vector2(w / 2.0, h)
		n.scale = Vector2(char_scale, char_scale)
		if not bool(o.get("no_shadow", false)):
			_add_shadow(n, Vector2(w / 2.0, h - 0.5), true)
	if t == "car":
		n.pivot_offset = Vector2(w / 2.0, h)
		n.scale = Vector2(CAR_SCALE, CAR_SCALE) * char_scale
		if bool(o.get("flip", false)) and n is TextureRect:
			(n as TextureRect).flip_h = true
		_add_wheels(n, false)
	if t == "npc" and not frames.is_empty():
		npc_anims.append({"node": n, "frames": frames, "walk": walk_frames_npc, "data": o, "moving": false, "phase": randf() * 2.0})
	if t == "clue" or t == "look":
		if has_bg and not tex:
			# Sahne çiziminde nesne zaten resimde: kutu yerine yanıp sönen bir yıldız.
			(n as ColorRect).color = Color(0, 0, 0, 0)
			var star := Control.new()
			star.position = Vector2(w / 2.0, h / 2.0)
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			n.add_child(star)
			for sp in [[Vector2(-2, 0), Vector2(5, 1)], [Vector2(0, -2), Vector2(1, 5)]]:
				var arm := _child_rect(star, sp[0], sp[1], C_YELLOW)
				arm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var core := _child_rect(star, Vector2.ZERO, Vector2(1, 1), C_PALE)
			core.mouse_filter = Control.MOUSE_FILTER_IGNORE
			star.modulate.a = 0.0
			var st := star.create_tween().set_loops()
			st.tween_interval(randf_range(0.2, 1.6))
			st.tween_property(star, "modulate:a", 1.0, 0.25)
			st.tween_property(star, "modulate:a", 0.0, 0.5)
		elif t == "clue" and not bool(o.get("static", false)):
			# ipucu parıltısı ("static": true olan çizimli nesneler parlamaz: kapı, uyuyan bekçi)
			var tw := n.create_tween().set_loops()
			tw.tween_property(n, "self_modulate:a", 0.45, 0.7)
			tw.tween_property(n, "self_modulate:a", 1.0, 0.7)
	if t == "door" and label_text != "":
		# Kapı yazısı: büyük punto yarım ölçekte + kalın siyah kontur, silik görünmesin.
		var lb := Label.new()
		lb.text = label_text
		var wf := _world_font()
		# Kutu yazının kendi genişliğinde: yazı kapının tam üstünde ortalanır,
		# sadece gerçekten ekran dışına taşacaksa kenara kayar.
		var text_w: float = label_text.length() * 9.0
		if wf:
			text_w = wf.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		lb.size = Vector2(text_w + 12.0, 20)
		# "label_scale": tabelaya sığsın diye küçültme; "label_y": yazı ortasının dünya y'si (çizimdeki tabelanın içi).
		var ls := float(o.get("label_scale", 0.4))
		lb.scale = Vector2(ls, ls)
		var lbw := lb.size.x * ls
		var left_w := clampf(float(o["x"]) + float(o.get("label_dx", 0)) - lbw / 2.0, 1.0, room_w - lbw - 1.0)
		var top_y := -12.0
		if o.has("label_y"):
			top_y = float(o["label_y"]) - lb.size.y * ls / 2.0 - pos.y
		lb.position = Vector2(left_w - pos.x, top_y)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", 16)
		if wf:
			lb.add_theme_font_override("font", wf)
		lb.add_theme_color_override("font_color", C_YELLOW)
		lb.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02))
		lb.add_theme_constant_override("outline_size", 5)
		lb.add_theme_constant_override("shadow_offset_x", 0)
		lb.add_theme_constant_override("shadow_offset_y", 0)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.visible = false
		lb.modulate.a = 0.0
		n.add_child(lb)
		door_labels.append({"label": lb, "x": float(o["x"]), "data": o})
	if t == "npc":
		# İsim yok; konuşulacak bir şey varsa başın üstünde parlayan ünlem (art/ui/unlem.png).
		var mk := TextureRect.new()
		var mtex := _art("ui/unlem")
		mk.texture = mtex
		var ms := Vector2(7, 18) if mtex == null else Vector2(mtex.get_size())
		mk.size = ms
		mk.scale = Vector2(1.0 / char_scale, 1.0 / char_scale)
		var top := -ms.y / char_scale - 4.0 / char_scale
		var head_x: float = _head_center_x(tex) if tex else w / 2.0
		mk.position = Vector2(head_x - ms.x / 2.0 / char_scale, top)
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(mk)
		var bt := mk.create_tween().set_loops()
		bt.tween_property(mk, "position:y", top - 3.0 / char_scale, 0.45).set_trans(Tween.TRANS_SINE)
		bt.tween_property(mk, "position:y", top, 0.45).set_trans(Tween.TRANS_SINE)
		var sh := mk.create_tween().set_loops()
		sh.tween_interval(1.1)
		sh.tween_property(mk, "self_modulate", Color(1.9, 1.9, 1.7), 0.12)
		sh.tween_property(mk, "self_modulate", Color(1, 1, 1), 0.35)
		sh.tween_interval(0.6)
		npc_marks.append({"data": o, "mark": mk})
	room_objects.append({"data": o, "node": n})


## Bayrak ya da bayrak listesi (listede hepsi gerekir).
func _has_flags(v: Variant) -> bool:
	if v is Array:
		for f in v:
			if not flags.has(str(f)):
				return false
		return true
	return flags.has(str(v))


## Yerdeki ipucunu alırken eğilme (art/oscar_crouch.png): in, bekle, kalk.
func _crouch_then(done: Callable) -> void:
	var fr := _strip_frames(_art("oscar_crouch"), 32)
	busy = true
	var tw := create_tween()
	for f in fr:
		tw.tween_callback(func(): player_pose = f)
		tw.tween_interval(0.08)
	tw.tween_interval(0.25)
	for i in range(fr.size() - 2, -1, -1):
		var f2: Texture2D = fr[i]
		tw.tween_callback(func(): player_pose = f2)
		tw.tween_interval(0.08)
	tw.tween_callback(func():
		player_pose = null
		busy = false
		done.call())


## Bir kez incelenen eşya bir daha parlamaz ve tıklanmaz ("keep": true olanlar hariç).
func _look_key(o: Dictionary) -> String:
	return room_id + ":" + str(o.get("name", o.get("x", "")))


func _obj_visible(o: Dictionary) -> bool:
	# "once": sadece bir sahne için gelen kişi (kafede çarpan çocuk). Kapıdan çıkınca bir daha görünmez.
	if bool(o.get("once", false)) and flags.has("gone:" + str(o.get("dialogue", ""))):
		return false
	if o.has("requires_flag") and not _has_flags(o["requires_flag"]):
		return false
	# Sırada "enter:<diyalog>" satırı varsa kişi kapıdan girene kadar görünmesin (Harold garaj önünde belirmesin).
	if str(o["type"]) == "npc" and _enter_pending(str(o.get("dialogue", ""))):
		return false
	if o.has("hide_if_flag") and _has_flags(o["hide_if_flag"]):
		return false
	# Çizimi olan nesne (kapı, araba, ceset) bakılınca kaybolmaz.
	if str(o["type"]) == "look" and looked.has(_look_key(o)) and not bool(o.get("keep", false)) and not o.has("art"):
		return false
	if str(o["type"]) == "clue":
		if clues.has(o["id"]):
			return false
		if bool(o.get("hidden", false)) and not eye_on:
			return false
	return true


var enter_hold: Dictionary = {}


func _enter_pending(did: String) -> bool:
	if did == "":
		return false
	if enter_hold.has(did):
		return true
	for q in line_queue:
		if q is Array and (q as Array).has("enter:" + did):
			return true
	return false


func _refresh_visibility() -> void:
	# Oscar'ın Gözü: sahne ve herkes kararır, sadece Oscar ve ipuçları parlak kalır.
	var dim := Color(0.22, 0.2, 0.2)
	for e in room_objects:
		var o: Dictionary = e["data"]
		var n: Control = e["node"]
		n.visible = _obj_visible(o)
		n.modulate = dim if (eye_on and str(o["type"]) != "clue") else Color(1, 1, 1)
	if not wet_keys.is_empty():
		_apply_wet()
	for b in bg_nodes:
		b.modulate = dim if eye_on else Color(1, 1, 1)
	# Oscar'ın odasındaki boş sandalye ayrı çizilir; o da kararsın (Oscar'la birlikte parlamasın).
	if is_instance_valid(office_chair):
		office_chair.modulate = dim if eye_on else Color(1, 1, 1)
	if maya:
		maya.self_modulate = dim if eye_on else Color(1, 1, 1)
	if player_sprite:
		player_sprite.modulate = Color(1.3, 1.22, 1.0) if eye_on else Color(1, 1, 1)


func _object_at(pos: Vector2) -> Dictionary:
	# Önce ipucu/bakılacak şey, sonra kapı/araba, en son kişi: kapının ya da kişinin
	# geniş alanı üstündeki notu, ayağının dibindeki ipucunu yutmasın.
	for pass_i in 3:
		for i in range(room_objects.size() - 1, -1, -1):
			var e: Dictionary = room_objects[i]
			var n: Control = e["node"]
			if not n.visible:
				continue
			var et := str(e["data"]["type"])
			var tier := 2 if et == "npc" else (1 if et in ["door", "car"] else 0)
			if tier != pass_i:
				continue
			if _obj_rect(e).has_point(pos):
				return e["data"]
	return {}


## Tıklama alanı: ölçek hesaba katılır, kişilerin alanı daha geniştir.
func _obj_rect(e: Dictionary) -> Rect2:
	var n: Control = e["node"]
	var sz := n.size * n.scale
	var r := Rect2(n.position + n.pivot_offset - n.pivot_offset * n.scale, sz)
	return r.grow(10.0 if str(e["data"]["type"]) == "npc" else 4.0)


func _hover_text(o: Dictionary) -> String:
	match str(o["type"]):
		"clue":
			return "İncele"
		"npc":
			return "Konuş: " + _npc_label(str(o["dialogue"]))
		"door":
			if bool(o.get("map", false)):
				return "Arabaya dön (harita)"
			return "Git: " + str(data["rooms"][o["to"]]["name"])
		"look":
			return "Bak: " + str(o.get("name", ""))
		"car":
			return "Arabaya bin"
	return ""


# ================================================================ hareket ve girdi

func _process(delta: float) -> void:
	_update_pocket(delta)
	_update_door_labels(delta)
	_update_maya_chat(delta)
	_update_maya(delta)
	_update_drive(delta)
	_update_eye_timer(delta)
	_spin_wheels(delta)
	_animate(delta)
	_type_step(delta)
	key_click_t += delta
	_cut_type_sound()
	_update_hover()
	if puzzle_tick.is_valid():
		puzzle_tick.call(delta)
	goals_acc += delta
	if goals_acc > 0.3:
		goals_acc = 0.0
		_check_notes()
		_update_goals()
	if busy or paused or dialog_panel.visible:
		return
	if not phase_running and not in_car and _check_phases():
		return
	if interjection_check and not phase_running and not in_car and not inspect_panel.visible and not notebook_panel.visible and not board_content.is_visible_in_tree() and map_panel == null:
		interjection_check = false
		_try_interjection()
		if busy:
			return
	var dir := 0.0
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(_key("left")):
		dir -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(_key("right")):
		dir += 1.0
	if dir != 0.0:
		target_x = -1.0
		pending_action = Callable()
		var px0 := player.position.x
		player.position.x = clampf(player.position.x + dir * SPEED * delta, walk_min, walk_max)
		_footstep(absf(player.position.x - px0))
		_face(dir)
		return
	if target_x >= 0.0:
		var dx: float = target_x - player.position.x
		var step: float = SPEED * delta
		_footstep(minf(absf(dx), step))
		if absf(dx) <= step:
			player.position.x = target_x
			target_x = -1.0
			var cb := pending_action
			pending_action = Callable()
			if cb.is_valid():
				cb.call()
		else:
			player.position.x += signf(dx) * step
			_face(dx)


func _update_hover() -> void:
	if busy:
		hover_label.visible = false
		return
	var mpos := get_global_mouse_position()
	var o := _object_at(mpos)
	var txt := ""
	if held_item != "":
		var iname := _item_name(held_item)
		if not o.is_empty() and (not (str(o["type"]) in ["door", "car"]) or _door_takes(o, held_item)):
			var tn := _npc_label(str(o["dialogue"])) if str(o["type"]) == "npc" else str(o.get("name", o.get("label", "bunu")))
			txt = "Kullan: " + iname + " > " + tn
		elif maya and maya.visible and _maya_rect().has_point(mpos):
			txt = "Kullan: " + iname + " > Maya"
	elif not o.is_empty():
		txt = _hover_text(o)
	elif maya and maya.visible and not _player_moving() and _maya_rect().has_point(mpos):
		txt = "Konuş: Maya"
	if txt == "":
		hover_label.visible = false
		return
	hover_label.text = txt
	hover_label.reset_size()
	# Fare kenardayken yazı ekranın dışına taşmasın.
	var hsz := hover_label.get_combined_minimum_size()
	var hp := get_viewport().get_mouse_position() + Vector2(12, -18)
	hover_label.position = Vector2(clampf(hp.x, 4.0, VIEW_W - hsz.x - 4.0), clampf(hp.y, 2.0, VIEW_H - hsz.y - 2.0))
	hover_label.visible = true


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return
		if notes_panel != null and notes_panel.visible:
			if key.keycode in [KEY_ESCAPE, KEY_TAB, _key("notebook"), _key("notes")] or _is_interact(key):
				_close_notes()
			elif key.keycode in [KEY_UP, KEY_DOWN]:
				_notes_step(1 if key.keycode == KEY_DOWN else -1)
			return
		if puzzle_notes and key.keycode == KEY_TAB and not dialog_panel.visible:
			open_notes()
			return
		if code_talk and (key.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE] or _is_interact(key)):
			_advance()
			return
		if puzzle_key.is_valid() and not dialog_panel.visible:
			puzzle_key.call(key)
			return
		if map_panel != null:
			# Haritada Esc = Geri (eskiden duraklatma menüsü açılıp karakterler arabada kalıyordu).
			if key.keycode == KEY_ESCAPE:
				_close_map(true)
			return
		if key.keycode == KEY_ESCAPE and not busy and (held_item != "" or pocket_t > 0.0):
			# Esc bir basışta tek iş yapar: önce eşya bırakılıp kutular kapanır, menü bir sonraki basışta.
			_drop_item()
			pocket_t = 0.0
			return
		if in_cutscene:
			if key.keycode == KEY_ESCAPE:
				_end_cutscene()
			elif key.keycode in [KEY_SPACE, KEY_ENTER] or _is_interact(key):
				_cut_advance()
			return
		if key.keycode == KEY_ESCAPE:
			if settings_panel.visible:
				_close_settings()
			elif controls_panel and controls_panel.visible:
				_close_controls()
			elif slots_panel and slots_panel.visible:
				_close_slots()
			elif case_panel and case_panel.visible:
				_close_case_select()
			elif inspect_panel.visible:
				_close_inspect()
			elif notebook_panel.visible:
				_close_notebook()
			elif dialog_panel.visible:
				_esc_dialog()
			elif paused:
				close_pause()
			elif not in_menu:
				open_pause()
			return
		if key.keycode == _key("fullscreen"):
			settings["fullscreen"] = not bool(settings["fullscreen"])
			_apply_settings()
			_save_settings()
			return
		if slots_panel and slots_panel.visible:
			_slots_key(key)
			return
		if paused or settings_panel.visible or (controls_panel and controls_panel.visible) or (slots_panel and slots_panel.visible):
			return
		if inspect_panel.visible:
			if key.keycode == _key("interact"):
				_flip_inspect()
			elif key.keycode == KEY_SPACE or key.keycode == KEY_ENTER or key.keycode == _key("interact2"):
				_close_inspect()
			return
		if in_menu:
			if case_panel and case_panel.visible:
				if key.keycode in [KEY_LEFT, _key("left")]:
					_case_step(-1)
				elif key.keycode in [KEY_RIGHT, _key("right")]:
					_case_step(1)
				elif key.keycode == KEY_ENTER or key.keycode == KEY_SPACE:
					_case_start()
			elif key.keycode == KEY_ENTER or key.keycode == KEY_SPACE:
				_open_case_select()
			return
		if key.keycode == _key("notebook"):
			if notebook_panel.visible:
				_close_notebook()
			else:
				open_notebook("")
			return
		if in_car and not dialog_panel.visible and _is_interact(key):
			_exit_car()
			return
		if _no_player() and not busy and _is_interact(key):
			_leave_interior()
			return
		if busy or dialog_panel.visible:
			if dialog_panel.visible and not wires_open and dialog_choices.get_child_count() == 0 and (key.keycode == KEY_SPACE or key.keycode == KEY_ENTER or _is_interact(key)):
				_advance()
			return
		if _is_interact(key):
			if held_item != "":
				_use_nearest()
			else:
				_interact_nearest()
		elif key.keycode == _key("eye"):
			toggle_eye()
		elif key.keycode == _key("item"):
			_pocket_step(1)
		elif key.keycode == _key("notes"):
			open_notes()
		return
	var mb := event as InputEventMouseButton
	if in_car and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not dialog_panel.visible:
		_exit_car()
		return
	# Diyalog açıkken ekranın herhangi bir yerine tıklamak satırı ilerletir; arkada yürüme/inceleme olmaz.
	if mb != null and dialog_panel.visible:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not wires_open and dialog_choices.get_child_count() == 0:
			_advance()
		return
	if busy:
		return
	if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_pocket_step(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and held_item != "" and not busy:
		_pocket_look(held_item)   # sağ tık: elindekine yakından bak
		return
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and held_item != "":
		var upos := get_global_mouse_position()
		if maya and maya.visible and not _player_moving() and _maya_rect().has_point(upos):
			walk_to(maya_x + (24.0 if player.position.x > maya_x else -24.0), _talk_to_maya)
			return
		var uo := _object_at(upos)
		if uo.is_empty() or (str(uo["type"]) in ["door", "car"] and not _door_takes(uo, held_item)):
			_drop_item()
			if not uo.is_empty():
				walk_to(_approach_x(uo), _interact.bind(uo))
			else:
				walk_to(upos.x, Callable())
		elif _no_player():
			_use_on(uo)
		else:
			walk_to(_approach_x(uo), _use_on.bind(uo))
		return
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var pos := get_global_mouse_position()
		if maya and maya.visible and not _player_moving() and _maya_rect().has_point(pos):
			if eye_on:
				_eye_warning()
				return
			walk_to(maya_x + (24.0 if player.position.x > maya_x else -24.0), _talk_to_maya)
			return
		var o := _object_at(pos)
		if _no_player():
			if not o.is_empty():
				_interact(o)
			return
		if not o.is_empty():
			walk_to(_approach_x(o), _interact.bind(o))
		else:
			walk_to(pos.x, Callable())


## Kapı yazıları sürekli ekranda durmaz: sadece Oscar'ın yakınındaki ya da farenin üstündeki tek kapınınki belirir.
func _update_door_labels(delta: float) -> void:
	if door_labels.is_empty():
		return
	var hovered: Dictionary = _object_at(get_global_mouse_position()) if not busy else {}
	var best: Dictionary = {}
	var best_d := 46.0
	for e in door_labels:
		var d := absf(float(e["x"]) - player.position.x)
		if (e["data"] as Dictionary) == hovered:
			d = -1.0
		if d < best_d and (e["label"] as Label).get_parent().visible:
			best_d = d
			best = e
	for e in door_labels:
		var lb: Label = e["label"]
		var want := 1.0 if e == best and not busy else 0.0
		lb.modulate.a = move_toward(lb.modulate.a, want, delta * 5.0)
		lb.visible = lb.modulate.a > 0.01


## Oscar'ın yürüme / durma kareleri ve şüphelilerin nefes alma kareleri.
func _animate(delta: float) -> void:
	anim_clock += delta
	for a in npc_anims:
		var frames: Array = a["frames"]
		# 2 kare = nefes (sürekli). Daha uzun şeritler hareket (sigara, el ovuşturma): yavaş oynar,
		# sonra kişi bir süre normal durur ("idle_pause", yoksa 4-7 sn arası).
		var ft := IDLE_FRAME_TIME if frames.size() <= 2 else 0.3
		if bool(a["moving"]) and not (a["walk"] as Array).is_empty():
			frames = a["walk"]
			ft = 0.1
		var i := int((anim_clock + float(a["phase"])) / ft) % frames.size()
		var od: Dictionary = a["data"]
		var pause := float(od.get("idle_pause", 0.0))
		if frames.size() > 2 and not bool(a["moving"]):
			pause = maxf(pause, 4.0 + float(a["phase"]) * 1.5)
		if pause > 0.0 and not bool(a["moving"]):
			var play_t := frames.size() * ft
			var t := fmod(anim_clock + float(a["phase"]) * 3.0, play_t + pause)
			i = mini(int(t / ft), frames.size() - 1) if t < play_t else 0
		(a["node"] as TextureRect).texture = frames[i]
	if not player_sprite:
		return
	# Kişiler her zaman Oscar'a doğru bakar (çizimler sağa bakıyor varsayılır, "faces":"left" ile ters).
	for e in room_objects:
		var o: Dictionary = e["data"]
		if str(o["type"]) != "npc" or not (e["node"] is TextureRect):
			continue
		var dx := player.position.x - float(o["x"])
		if o.has("_dir"):
			dx = float(o["_dir"]) * 10.0
		if absf(dx) > 3.0:
			var faces_right := str(o.get("faces", "right")) == "right"
			(e["node"] as TextureRect).flip_h = (dx < 0.0) == faces_right
	if player_pose != null:
		player_sprite.texture = player_pose
		return
	var moving := not busy and (target_x >= 0.0 or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right") or Input.is_key_pressed(_key("left")) or Input.is_key_pressed(_key("right")))
	# Senaryolu yürüyüşte de (asansör, kapı) adım atsın; ayakta kayıyordu.
	if player_walking_script and absf(player.position.x - anim_last_x) > 0.05:
		moving = true
	anim_last_x = player.position.x
	if moving and not walk_frames.is_empty():
		walk_time += delta
		var i := int(walk_time / WALK_FRAME_TIME) % walk_frames.size()
		player_sprite.texture = walk_frames[i]
	else:
		walk_time = 0.0
		idle_time += delta
		var j := int(idle_time / IDLE_FRAME_TIME) % idle_frames.size()
		player_sprite.texture = idle_frames[j]


func _face(dir: float) -> void:
	if player_sprite and dir != 0.0:
		player_sprite.flip_h = (dir > 0.0) != PLAYER_ART_FACES_RIGHT


## Kişilerin dibine girmeden, durduğumuz taraftan biraz uzakta dur.
func _approach_x(o: Dictionary) -> float:
	var x := float(o["x"])
	if not _is_person(o):
		return x
	var gap := 26.0 * char_scale
	var d := absf(player.position.x - x)
	if d <= gap and d >= 18.0 * char_scale:
		return player.position.x
	# Üst üste binilmez: durduğu tarafta yer yoksa öbür yana geçer.
	var side := 1.0 if player.position.x > x else -1.0
	if x + side * gap < walk_min or x + side * gap > walk_max:
		side = -side
	return x + side * gap


## Kişi mi (uyuyan bekçi gibi "person": true nesneler dahil)?
func _is_person(o: Dictionary) -> bool:
	return str(o["type"]) == "npc" or bool(o.get("person", false))


## Konuşma başlarken Oscar ya da Maya kişinin üstündeyse kenara çekilir, sonra iş başlar.
func _clear_person(o: Dictionary, cb: Callable) -> void:
	var x := float(o["x"])
	var to := clampf(_approach_x(o), walk_min, walk_max)
	var side := 1.0 if to > x else -1.0
	if maya and maya.visible and not maya_script and absf(maya_x - x) < 18.0 * char_scale:
		var mx := to + side * 22.0 * char_scale
		if mx < walk_min or mx > walk_max:
			mx = x - side * 26.0 * char_scale
		maya_go(clampf(mx, walk_min, walk_max), 1.4, func(): maya_follow())
	if absf(to - player.position.x) < 1.0:
		cb.call()
	else:
		walk_to(to, cb)


func walk_to(x: float, cb: Callable) -> void:
	target_x = clampf(x, walk_min, walk_max)
	pending_action = cb


## Elde eşya varken etkileşim tuşu: en yakın nesneye/kişiye uygula (Maya da olabilir).
func _use_nearest() -> void:
	# Eşyanın işe yaradığı şey yakındaysa önce o (yanında duran Maya ya da başka bir nesne araya girmesin).
	for e in room_objects:
		var od0: Dictionary = e["data"]
		var u0: Dictionary = od0.get("use", {})
		if str(od0["type"]) == "npc" and u0.is_empty():
			u0 = data["dialogues"].get(str(od0["dialogue"]), {}).get("use", {})
		if (e["node"] as Control).visible and u0.has(held_item) and absf(float(od0["x"]) - player.position.x) < INTERACT_RANGE + 8.0:
			_use_on(od0)
			return
	if maya and maya.visible and absf(maya_x - player.position.x) < INTERACT_RANGE + 8.0:
		var nearest_obj := false
		for e in room_objects:
			var od: Dictionary = e["data"]
			if (e["node"] as Control).visible and str(od["type"]) in ["npc", "look", "clue"] and absf(float(od["x"]) - player.position.x) < absf(maya_x - player.position.x):
				nearest_obj = true
		if not nearest_obj:
			_talk_to_maya()
			return
	var best: Dictionary = {}
	var best_d := INTERACT_RANGE + 8.0
	for e in room_objects:
		var od: Dictionary = e["data"]
		if not (e["node"] as Control).visible or (str(od["type"]) in ["door", "car"] and not _door_takes(od, held_item)):
			continue
		var d := absf(float(od["x"]) - player.position.x)
		if d < best_d:
			best_d = d
			best = od
	if best.is_empty():
		play_lines([["Oscar", "Bunu kullanacak bir şey yok yakınımda."]], Callable())
	else:
		_use_on(best)


func _interact_nearest() -> void:
	var best: Dictionary = {}
	var best_d := INTERACT_RANGE
	for e in room_objects:
		var n: Control = e["node"]
		if not n.visible:
			continue
		var o: Dictionary = e["data"]
		var d := absf(float(o["x"]) - player.position.x)
		if str(o["type"]) in ["door", "car"]:
			d += 8.0   # kapının üstündeki not/ipucu kapıdan önce gelsin
		if str(o["type"]) == "npc":
			d -= 16.0 * char_scale   # kişilerle biraz uzaktan da konuşulabilir
			if d > 2.0 and best_d < INTERACT_RANGE:
				continue
		if d < best_d:
			best_d = d
			best = o
	if not best.is_empty():
		_interact(best)


## Konuşurken Oscar kişiye, kişi Oscar'a döner (çizimler sağa bakıyor varsayılır;
## sola bakan bir çizim için JSON'da "faces": "left").
var talk_npc_x := -1.0   # konuşulan kişinin yeri (Maya araya girince Oscar sonra ona geri döner)

func _face_each_other(o: Dictionary) -> void:
	var dx := float(o["x"]) - player.position.x
	talk_npc_x = float(o["x"])
	_face(dx)
	for e in room_objects:
		if e["data"] == o and e["node"] is TextureRect:
			var faces_right := str(o.get("faces", "right")) == "right"
			(e["node"] as TextureRect).flip_h = (dx > 0.0) == faces_right


## Odadaki herkesle en az bir kez konuşulmadan çıkılmaz; Maya uyarır.
func _room_locked() -> bool:
	if flags.has("vaka_kapandi") or room_id == "sorgu":
		return false
	for e in room_objects:
		var od: Dictionary = e["data"]
		if str(od["type"]) != "npc" or not (e["node"] as Control).visible or bool(od.get("no_lock", false)):
			continue
		var did := str(od["dialogue"])
		if not flags.has("seen_" + did):
			play_lines([data.get("room_lock_line", ["Maya", "Penn, önce buradakilerle konuşalım."])], Callable())
			return true
	return false


func _interact(o: Dictionary, placed: bool = false) -> void:
	if not placed and _is_person(o) and not eye_on:
		_clear_person(o, func(): _interact(o, true))
		return
	match str(o["type"]):
		"clue":
			if float(o.get("y", 0)) <= 6.0 and _art("oscar_crouch"):
				_crouch_then(func(): give_clue(str(o["id"]), Callable()))
			else:
				give_clue(str(o["id"]), Callable())
		"door":
			if _room_locked():
				return
			if bool(o.get("map", false)):
				_sfx("car_door")
				_open_map(false)
				return
			var lock := str(o.get("lock_flag", o.get("requires_flag", "")))
			next_door_sfx = str(o.get("sfx", ""))
			if lock != "" and not flags.has(lock):
				next_door_sfx = ""
				_sfx("kilitli")
				# Hedefler kilitli kapıyı görmeye bağlanabilir: "flag:kilitli_<oda>".
				flags["kilitli_" + str(o["to"])] = true
				_update_goals.call_deferred()
				if o.has("locked_lines"):
					play_lines(o["locked_lines"], Callable())
				else:
					play_lines([["Oscar", str(o.get("locked_text", "Kilitli."))]], Callable())
			elif next_door_sfx == "asansor":
				# Asansör: karakterler içeri biner, kapı kapanır (ses), sonra varsa ara sahne, varışta kapı açılır (ses).
				var to_id := str(o["to"])
				var to_x := float(o["spawn_x"])
				var scene_key := str(o.get("scene", ""))
				var play_scene := scene_key != "" and not flags.has("scene_seen:" + scene_key)
				if play_scene:
					flags["scene_seen:" + scene_key] = true
				_elevator_board(o, func():
					next_door_sfx = "-"
					elevator_arriving = true
					if play_scene:
						_show_fullscreen(str(o.get("scene_art", "")), _scene(scene_key), func(): go_room(to_id, to_x))
					else:
						go_room(to_id, to_x))
			elif o.has("scene") and not flags.has("scene_seen:" + str(o["scene"])):
				# Kapıdan geçerken bir kez oynayan ara sahne.
				flags["scene_seen:" + str(o["scene"])] = true
				var to_id := str(o["to"])
				var to_x := float(o["spawn_x"])
				if next_door_sfx != "" and sfx.has(next_door_sfx):
					_sfx(next_door_sfx)
					next_door_sfx = "-"
				_show_fullscreen(str(o.get("scene_art", "")), _scene(str(o["scene"])), func(): go_room(to_id, to_x))
			else:
				go_room(str(o["to"]), float(o["spawn_x"]))
		"npc":
			if eye_on:
				_eye_warning()
				return
			_face_each_other(o)
			start_dialogue(str(o["dialogue"]))
		"look":
			if bool(o.get("wall", false)) and _wall_found() > 0:
				_open_vesper_wall()
				return
			if bool(o.get("final_reveal", false)):
				_open_final_chest(o)
				return
			if o.has("action"):
				var act: Dictionary = o["action"]
				if not (act.has("set_flag") and _has_flags(act["set_flag"])) and _cond_ok(act.get("requires", [])):
					looked[_look_key(o)] = true
					used_item = ""
					_run_action(act, Callable())
					return
			if o.has("show"):
				looked[_look_key(o)] = true
				_show_card(str(o["show"]), _fill_lines(o.get("lines", [])), int(o.get("show_flip", -1)), func():
					_close_dialog()
					_refresh_visibility())
				return
			if o.has("fullscreen"):
				var again: bool = looked.has(_look_key(o))
				looked[_look_key(o)] = true
				# "fs_ambient": tam ekran resme bakarken çalan ortam sesi (pencereden yağmur); kapanınca odanınki döner.
				var fs_amb := str(o.get("fs_ambient", ""))
				if fs_amb == "amb_yagmur" and not _is_rainy():
					fs_amb = ""
				if fs_amb != "":
					_set_ambient(fs_amb)
				_show_fullscreen(str(o["fullscreen"]), _fill_lines(o.get("lines_after", o["lines"]) if again else o["lines"]), func():
					if fs_amb != "":
						_set_ambient(_room_ambient(room_id))
					_refresh_visibility())
				return
			looked[_look_key(o)] = true
			if o.has("enter") and flags.has(str(o.get("set_flag", ""))) and _art("rooms/" + str(o["enter"])):
				_enter_interior(str(o["enter"]), str(o.get("enter_sfx", "car_door")))
				return
			if o.has("set_flag") and not flags.has(o["set_flag"]):
				flags[o["set_flag"]] = true
				if o.has("sfx"):
					_sfx(str(o["sfx"]))
				_refresh_visibility()
				play_lines(_fill_lines(o.get("lines", [])), func():
					_refresh_visibility()
					if o.has("enter") and _art("rooms/" + str(o["enter"])):
						_close_dialog()
						_enter_interior(str(o["enter"]), str(o.get("enter_sfx", "car_door"))))
			else:
				play_lines(_fill_lines(o.get("lines_after", o.get("lines", []))), _refresh_visibility)
		"car":
			if _room_locked():
				return
			_board_car()


## Metindeki {debt} yerine güncel borç yazılır.
func _fill_lines(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		var row: Array = (l as Array).duplicate()
		row[1] = str(row[1]).replace("{debt}", str(debt))
		out.append(row)
	return out


## Arabanın içine/bagajına geçiş: Oscar kapıyı açıp eğilerek girer, ekran kararır, iç görünüm açılır.
func _enter_interior(room: String, sound: String = "car_door") -> void:
	busy = true
	_sfx(sound)
	var tw := create_tween()
	tw.tween_property(player, "modulate:a", 0.0, 0.35)
	if maya:
		tw.parallel().tween_property(maya, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func():
		player.modulate.a = 1.0
		if maya:
			maya.modulate.a = 1.0
		go_room(room, 0.0))


# ================================================================ ipuçları

func give_clue(id: String, done: Callable) -> void:
	if clues.has(id):
		if done.is_valid():
			done.call()
		return
	clues[id] = true
	interjection_check = true
	_save_game()
	_sfx("pickup")
	var c: Dictionary = data["clues"][id]
	if c.has("sets_flag"):
		flags[c["sets_flag"]] = true
	var lines: Array = [["", ("Yeni eşya: " if bool(c.get("item", false)) else "Yeni kanıt: ") + str(c["name"]) + ("" if c.has("inspect") else "\n" + str(c["desc"]))]]
	if c.has("comment"):
		lines.append(["Oscar", str(c["comment"])])
	if c.has("analysis"):
		pending_lab.append(id)
		lines.append(["Maya", "Bunu laboratuvara yolluyorum. Sonuç bir sonraki mekanda gelir."])
	_add_link_hint(lines)
	_refresh_visibility()
	if c.has("inspect"):
		open_inspect(id, func(): play_lines(lines, done))
	else:
		# Çizimi varsa eşya/kanıt ekranın ortasında görünür, yazı altında akar.
		card_glow_next = true
		_show_card("items/" + id, lines, -1, done)


func _complete_lab() -> void:
	if pending_lab.is_empty():
		return
	var lines: Array = []
	for id in pending_lab:
		lab_done[id] = true
		var c: Dictionary = data["clues"][id]
		lines.append(["Maya", "Lab sonucu geldi. " + str(c["name"]) + ": " + str(c["analysis"])])
	pending_lab.clear()
	_add_link_hint(lines)
	play_lines(lines, Callable())


## Bağlanmaya hazır (iki ipucu da elde, lab bitmiş, henüz bağlanmamış) dedüksiyonlar.
func _ready_pairs() -> Array:
	var out: Array = []
	for d in data["deductions"]:
		if deductions.has(d["id"]) or not _cond_ok(d.get("requires", [])):
			continue
		var p: Array = d["pair"]
		if clues.has(p[0]) and clues.has(p[1]) and not pending_lab.has(p[0]) and not pending_lab.has(p[1]):
			out.append(d)
	return out


## İki delil bağlanabilir olunca Maya komut vermeden sezdirir (deduction "nudge").
## Maya yanda değilse soru Oscar'ın kendi aklına gelir.
func _nudge_line(d: Dictionary) -> Array:
	if flags.has("maya_away") or not d.has("nudge"):
		return ["", "Kafama bir soru takıldı: " + str(d.get("q", "Bu iki şey neden aklımda?"))]
	return ["Maya", str(d["nudge"])]


func _next_nudge() -> Dictionary:
	for d in _ready_pairs():
		if not hinted.has(d["id"]):
			return d
	return {}


func _add_link_hint(lines: Array) -> void:
	var d := _next_nudge()
	if not d.is_empty():
		hinted[d["id"]] = true
		lines.append(_nudge_line(d))


func _hint_text() -> String:
	return "Maya: " + _maya_hint()


func _update_hud() -> void:
	accuse_hud.visible = false


func _clue_text(id: String) -> String:
	var c: Dictionary = data["clues"][id]
	var t := str(c["name"]) + "\n\n" + str(c["desc"])
	if lab_done.has(id):
		t += "\n\nLab: " + str(c["analysis"])
	elif pending_lab.has(id):
		t += "\n\nLab: sonuç bekleniyor."
	var notes := _found_notes(id)
	if notes != "":
		t += "\n\n" + notes
	return t


# ================================================================ diyalog

func play_lines(lines: Array, done: Callable) -> void:
	line_queue = _filter_lines(lines)
	for l in line_queue:
		if str((l as Array)[0]) == "Maya":
			_ensure_maya()
			break
	after_lines = done
	busy = true
	dialog_panel.visible = true
	_clear_choices()
	_next_line()


## Satırın üçüncü öğesi "if:flag:x,!flag:y" ise şart tutmayan satır atlanır (kararlara göre değişen metin).
func _filter_lines(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		var row: Array = l
		# Satırda birden fazla etiket olabilir: ["Maya", "...", "if:flag:x", "music:y"].
		var keep := true
		var tags: Array = []
		for ti in range(2, row.size()):
			var tg := str(row[ti])
			if tg.begins_with("if:"):
				if not _cond_ok(Array(tg.substr(3).split(","))):
					keep = false
			else:
				tags.append(row[ti])
		if not keep:
			continue
		if row.size() > 2:
			row = [row[0], row[1]] + tags
		out.append(row)
	return out


## Oyuncu kararı: her seçenek {text, requires} + bir eylem (bkz. _run_action: lines, set_flag, debt, maya, choices, race, code...).
func _offer_choices(chs: Array, done: Callable) -> void:
	_clear_choices()
	busy = true
	# Seçeneklerin hepsi köpek yarışıysa ("race") yazı listesi yerine resimli seçim paneli açılır.
	var race_chs: Array = chs.filter(func(ch): return (ch as Dictionary).has("race") and (not (ch as Dictionary).has("requires") or _cond_ok(ch["requires"])))
	if not race_chs.is_empty() and race_chs.size() == chs.size():
		_open_dog_pick(race_chs, done)
		return
	# "auto": true tek seçenek düğme olmaz, sahne kendiliğinden başlar (Leo'nun kaçışı).
	for ch in chs:
		if bool((ch as Dictionary).get("auto", false)) and _cond_ok((ch as Dictionary).get("requires", [])):
			used_item = ""
			_run_action(ch, done)
			return
	dialog_panel.visible = true
	for ch in chs:
		var c: Dictionary = ch
		if c.has("requires") and not _cond_ok(c["requires"]):
			continue
		_add_choice(str(c["text"]), func():
			_clear_choices()
			used_item = ""
			_run_action(c, done))
	_layout_dialog()


func _next_line() -> void:
	if wires_open:
		return
	if line_queue.is_empty():
		var cb := after_lines
		after_lines = Callable()
		if cb.is_valid():
			cb.call()
		else:
			_close_dialog()
		return
	var l: Array = line_queue.pop_front()
	# "wires": satır gelmeden önce kablo birleştirme paneli açılır (V2 radyo). Bitince satır gösterilir.
	if l.has("wires"):
		var l2: Array = l.duplicate()
		l2.erase("wires")
		dialog_panel.visible = false
		wires_open = true
		_open_wires(data.get("wires", {}), func():
			wires_open = false
			dialog_panel.visible = true
			line_queue.push_front(l2)
			_next_line())
		return
	# "exit:<diyalog>" / "enter:<diyalog>": satırdan önce o kişi kapıya yürüyüp çıkar
	# ya da kapı sesiyle kapıdan girip yerine yürür (Harold kasa sahnesi).
	for ti in range(2, l.size()):
		var tg0 := str(l[ti])
		# "shove:<x>": Maya o x'teki kapıya yürür, iki kez omuz atar (gümleme sesi, sarsıntı), kapı açılır.
		if tg0.begins_with("shove:"):
			var l4: Array = l.duplicate()
			l4.erase(tg0)
			dialog_panel.visible = false
			_hide_big_portraits()
			wires_open = true
			_maya_shove(float(tg0.substr(6)), func():
				wires_open = false
				dialog_panel.visible = true
				line_queue.push_front(l4)
				_next_line())
			return
		# "walk:<diyalog>:<x>": kişi o noktaya yürür, sonra satır gelir (Hale arka kapıya gider).
		if tg0.begins_with("walk:"):
			var l5: Array = l.duplicate()
			l5.erase(tg0)
			dialog_panel.visible = false
			_hide_big_portraits()
			wires_open = true
			_npc_go(tg0.get_slice(":", 1), float(tg0.get_slice(":", 2)), func():
				wires_open = false
				dialog_panel.visible = true
				line_queue.push_front(l5)
				_next_line())
			return
		# "oscar:<x>[:<mx>]": Oscar x'e yürür, sonra satır gelir (V7: kapağın üstüne, Danny'nin yanına).
		# mx verilirse Maya peşinden gelmez, orada bekler.
		if tg0.begins_with("oscar:"):
			var l6: Array = l.duplicate()
			l6.erase(tg0)
			dialog_panel.visible = false
			_hide_big_portraits()
			wires_open = true
			var ox := clampf(float(tg0.get_slice(":", 1)), walk_min, walk_max)
			if tg0.get_slice_count(":") > 2:
				maya_go(float(tg0.get_slice(":", 2)), 1.0, Callable())
				maya_parked = true   # diyalog kapanınca yine Oscar'ı izler
			player_walking_script = true
			_face(ox - player.position.x)
			var tw6 := create_tween()
			tw6.tween_property(player, "position:x", ox, maxf(0.15, absf(player.position.x - ox) / SPEED))
			tw6.tween_callback(func():
				player_walking_script = false
				wires_open = false
				dialog_panel.visible = true
				line_queue.push_front(l6)
				_next_line())
			return
		if tg0.begins_with("exit:") or tg0.begins_with("enter:"):
			var l3: Array = l.duplicate()
			l3.erase(tg0)
			dialog_panel.visible = false
			_hide_big_portraits()
			wires_open = true
			_npc_door_walk(tg0.get_slice(":", 1), tg0.begins_with("enter:"), func():
				wires_open = false
				dialog_panel.visible = true
				line_queue.push_front(l3)
				_next_line())
			return
	_show_line(str(l[0]), str(l[1]), true)
	# Üçüncü öğe "sfx:<ad>": bu satır ekrana gelince ses çalar (ör. banttaki silah sesi tam yerinde).
	# "music:<anahtar>": müzik o satırda music/<anahtar>.mp3'e geçer (oda değişince vakanın müziği döner).
	for ti in range(2, l.size()):
		var tg := str(l[ti])
		if tg.begins_with("sfx:"):
			_sfx(tg.substr(4))
		elif tg.begins_with("flag:"):
			flags[tg.substr(5)] = true
			_refresh_visibility()
		elif tg.begins_with("show:"):
			_epi_show(tg.substr(5))
		elif tg.begins_with("voice:"):
			_play_voice(tg.substr(6))   # sfx/voice/<ad>.wav
		elif tg.begins_with("splash:"):
			_splash_on(tg.substr(7))
		elif tg.begins_with("hop:"):
			_hop_obj(tg.substr(4))
		elif tg.begins_with("music:"):
			_play_music(tg.substr(6))
		elif tg == "maya_in":
			_maya_comes_in()


## Satır etiketi "splash:<ad>": o kişinin/nesnenin (diyalog id ya da çizim adı) tepesinden su dökülür.
func _splash_on(key: String) -> void:
	var n := _obj_node_by_key(key)
	if n == null:
		return
	# Uyuyan çizim (gus_sit) sonra ayakta kişiye (gus) döner: ikisi de ıslak.
	for k in [key, key.trim_suffix("_sit")]:
		if not wet_keys.has(k):
			wet_keys.append(k)
	get_tree().create_timer(0.35).timeout.connect(_apply_wet)
	var w := CPUParticles2D.new()
	w.amount = 130
	w.lifetime = 0.7
	w.one_shot = true
	w.explosiveness = 0.55
	w.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	w.emission_rect_extents = Vector2(6, 1)
	w.position = n.position + Vector2(n.size.x * n.scale.x / 2.0, 4.0)
	w.direction = Vector2(0, 1)
	w.spread = 25.0
	w.gravity = Vector2(0, 420)
	w.initial_velocity_min = 20.0
	w.initial_velocity_max = 60.0
	w.scale_amount_min = 1.0
	w.scale_amount_max = 2.0
	w.color = Color(0.62, 0.78, 0.92, 0.85)
	fx_layer.add_child(w)
	w.emitting = true
	get_tree().create_timer(1.6).timeout.connect(w.queue_free)
	# Islanan kişi bir an titrer
	var x0 := n.position.x
	var tw := n.create_tween()
	for i in 6:
		tw.tween_property(n, "position:x", x0 + (1.0 if i % 2 == 0 else -1.0), 0.05)
	tw.tween_property(n, "position:x", x0, 0.05)


## Islanan kişi ıslak kalır: rengi koyulaşır, üstünden damla akar, ayağının dibinde su birikir.
var wet_keys: Array = []

func _apply_wet() -> void:
	for e in room_objects:
		var od: Dictionary = e["data"]
		var n: Control = e["node"]
		if not n.visible or n.has_meta("wet") or not (wet_keys.has(str(od.get("dialogue", "-"))) or wet_keys.has(str(od.get("art", "-")))):
			continue
		n.set_meta("wet", true)
		n.self_modulate = Color(0.62, 0.76, 0.95)
		var pud := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 16:
			pts.append(Vector2(cos(i * TAU / 16.0) * (n.size.x * 0.55), sin(i * TAU / 16.0) * 2.5))
		pud.polygon = pts
		pud.color = Color(0.5, 0.68, 0.85, 0.5)
		pud.position = Vector2(n.size.x / 2.0, n.size.y)
		pud.show_behind_parent = true
		n.add_child(pud)
		var w := CPUParticles2D.new()
		w.amount = 12
		w.lifetime = 0.8
		w.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		w.emission_rect_extents = Vector2(6, 8)
		w.position = Vector2(n.size.x / 2.0, n.size.y * 0.45)
		w.direction = Vector2(0, 1)
		w.spread = 8.0
		w.gravity = Vector2(0, 90)
		w.initial_velocity_min = 4.0
		w.initial_velocity_max = 12.0
		w.scale_amount_min = 1.0
		w.scale_amount_max = 1.0
		w.color = Color(0.7, 0.86, 1.0, 0.95)
		n.add_child(w)


## Satır etiketi "hop:<ad>": kişi irkilip zıplar (ör. uyanan bekçi).
func _hop_obj(key: String) -> void:
	var n := _obj_node_by_key(key)
	if n == null:
		return
	var y0 := n.position.y
	var tw := n.create_tween()
	tw.tween_property(n, "position:y", y0 - 7.0, 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position:y", y0, 0.16).set_ease(Tween.EASE_IN)


func _obj_node_by_key(key: String) -> Control:
	for e in room_objects:
		var od: Dictionary = e["data"]
		var n: Control = e["node"]
		if not n.visible:
			continue
		if str(od.get("dialogue", "")) == key or str(od.get("art", "")) == key or str(od.get("id", "")) == key:
			return n
	return null


## Konuşan kişinin adını, portresini ve metni gösterir.
func _show_line(who: String, text: String, animate: bool) -> void:
	name_label.text = who
	name_label.visible = who != ""
	_set_portrait(who)
	_car_inside_speaker(who)
	# Maya konuşurken Oscar ona dönsün; Maya zaten Oscar'a bakar (karşılıklı dururlar).
	if who == "Maya" and current_npc == "" and maya and maya.visible and player.visible and absf(maya_x - player.position.x) > 2.0 and not player_walking_script and player_pose == null and room_id != "sorgu":
		_face(maya_x - player.position.x)
	elif who != "Maya" and who != "" and current_npc != "" and talk_npc_x >= 0.0 and player_pose == null and room_id != "sorgu" and not player_walking_script:
		_face(talk_npc_x - player.position.x)
	_rich_set(dialog_text, text, 13, HORIZONTAL_ALIGNMENT_LEFT)
	if animate:
		typing = true
		type_acc = 0.0
		dialog_text.visible_characters = 0
	else:
		typing = false
		dialog_text.visible_characters = -1
	continue_label.visible = animate
	_layout_dialog()


func _set_portrait(who: String) -> void:
	# Küçük kutu portresi yerine büyük, parlayan portreler kullanılıyor.
	portrait_box.visible = false
	var speakers: Dictionary = data.get("speakers", {})
	var key: String = str(speakers.get(who, ""))
	var right_key := ""
	if current_npc != "":
		right_key = _npc_art(current_npc)
	if key != "" and key != "oscar" and key != right_key:
		right_key = key   # konuşan sağda değilse (ör. Maya araya girdi) sağa o gelir
	var left_on := key == "oscar" or right_key != ""
	_show_big_portrait("left", "oscar" if left_on else "", key == "oscar")
	_show_big_portrait("right", right_key, key != "" and key == right_key)


func _type_step(delta: float) -> void:
	if not typing:
		return
	type_acc += delta * TYPE_SPEED * float(TEXT_SPEEDS[clampi(int(settings["text_speed"]), 0, 3)])
	var n := int(type_acc)
	var total := dialog_text.get_total_character_count()
	if n >= total:
		typing = false
		dialog_text.visible_characters = -1
		return
	if n != dialog_text.visible_characters:
		dialog_text.visible_characters = n
		var txt := dialog_text.get_parsed_text()
		if n > 0 and n <= txt.length():
			_key_click(txt[n - 1])


func _advance() -> void:
	if typing:
		typing = false
		dialog_text.visible_characters = -1
		return
	_next_line()


func _on_dialog_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if dialog_choices.get_child_count() == 0:
			_advance()


## Diyalogda Esc: "Ayrıl" seçeneği varsa ona basar; yoksa hiçbir şey yapmaz (oyun duraklamaz).
func _esc_dialog() -> void:
	for c in dialog_choices.get_children():
		var b := c as Button
		if b != null and b.text.begins_with("Ayrıl"):
			b.pressed.emit()
			return


func _clear_choices() -> void:
	for c in dialog_choices.get_children():
		dialog_choices.remove_child(c)
		c.queue_free()


func _add_choice(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 9)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.17, 0.12, 0.08, 0.85)
	cs.content_margin_left = 6
	cs.content_margin_top = 1
	cs.content_margin_bottom = 1
	var ch := cs.duplicate() as StyleBoxFlat
	ch.bg_color = Color(0.35, 0.25, 0.12, 0.95)
	ch.border_color = C_YELLOW
	ch.border_width_left = 2
	b.add_theme_stylebox_override("normal", cs)
	b.add_theme_stylebox_override("focus", cs)
	b.add_theme_stylebox_override("hover", ch)
	b.add_theme_stylebox_override("pressed", ch)
	b.add_theme_color_override("font_hover_color", C_YELLOW)
	b.pressed.connect(func():
		_sfx("click")
		cb.call())
	dialog_choices.add_child(b)
	return b


func _ask_topic(t: Dictionary, akey: String) -> void:
	flags[akey] = true
	_run_result(t)


func _layout_dialog() -> void:
	dialog_panel.reset_size()
	dialog_panel.position.y = VIEW_H - BAR_H - 4.0 - dialog_panel.get_combined_minimum_size().y
	if _sorgu_scene() or _epi_stage():
		# Sorguda kutu üstte: masada oturan Oscar ve şüpheli altta görünsün (Berat: oturduklarını görmüyoruz).
		dialog_panel.position.y = BAR_H + 4.0
	for side in big_portraits:
		var root: Control = big_portraits[side]["root"]
		root.position.y = dialog_panel.position.y - BIG_PORTRAIT_ROWS * BIG_PORTRAIT_SCALE + 1.0
		if not root.visible or root.position.x == 0.0:
			continue
		root.position.x = _portrait_home_x(str(side), root.size.x)


func _close_dialog() -> void:
	if maya_parked:
		maya_parked = false
		maya_follow()
	dialog_panel.visible = false
	_hide_big_portraits()
	typing = false
	_clear_choices()
	busy = false
	current_npc = ""
	_refresh_npc_marks()


func start_dialogue(did: String) -> void:
	current_npc = did
	var d: Dictionary = data["dialogues"][did]
	if shut_npc.has(did):
		play_lines([["", _npc_first_name(did) + " başını çevirdi. Şimdilik benimle konuşmayacak."]], _close_dialog)
		return
	var key := "seen_" + did
	var lines: Array = []
	if not flags.has(key):
		flags[key] = true
		lines = d.get("intro", [])
		if d.has("intro_flag"):
			flags[d["intro_flag"]] = true
	play_lines(lines, _npc_menu)


# ================================================================ sorgu: sözünü tart

## Kişi sözünü söyler, Oscar yüzüne bakar (tell), oyuncu karar verir: İnan / Şüphelen / Yalan.
## "lie" olan yalan söylüyor (doğru kanıt "needs"); "read": {truth: "inan"|"suphe", tell, right, wrong}.
## Yanlış okuma sabır götürür. Sabır bitince kişi, Oscar odadan çıkana kadar konuşmaz. Oyun kilitlenmez.
const PATIENCE := 2
const MISS_POOL := [
	"Bunun benim söylediğimle ne ilgisi var?",
	"Elinizdekini gösterip yüzüme mi bakacaksınız?",
	"Bu mu? Bununla mı geldiniz?",
]
var patience: Dictionary = {}   # diyalog id -> kalan sabır
var shut_npc: Dictionary = {}   # odadan çıkana kadar konuşmayanlar
var focus_rect: TextureRect
var focus_tween: Tween


func _can_judge(did: String) -> bool:
	var d: Dictionary = data["dialogues"][did]
	return (d.has("lie") or d.has("read")) and not flags.has("pressed:" + did)


func _npc_first_name(did: String) -> String:
	var nm := str(data["dialogues"][did]["name"])
	return nm if nm.begins_with("Şef") or nm.begins_with("Bay") or nm.begins_with("Memur") else nm.split(" ")[0]


## Kenarlar kararır, kalp atışı gelir: o an sadece karşıdaki yüz var.
func _focus(on: bool) -> void:
	if focus_rect == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0.02, 0.01, 0.01, 0.25))
		gr.set_color(1, Color(0.02, 0.01, 0.01, 0.96))
		gr.set_offset(1, 0.85)
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.62, 0.45)
		gt.fill_to = Vector2(1.1, 0.45)
		gt.width = 160
		gt.height = 90
		focus_rect = TextureRect.new()
		focus_rect.texture = gt
		focus_rect.size = Vector2(VIEW_W, VIEW_H)
		focus_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		focus_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_rect.modulate.a = 0.0
		ui_root.add_child(focus_rect)
		# Portrelerin ve diyalog kutusunun arkasında kalsın.
		var idx := dialog_panel.get_index()
		for side in big_portraits:
			idx = mini(idx, (big_portraits[side]["root"] as Control).get_index())
		ui_root.move_child(focus_rect, idx)
	if focus_tween:
		focus_tween.kill()
	focus_tween = create_tween()
	focus_tween.tween_property(focus_rect, "modulate:a", 1.0 if on else 0.0, 0.5 if on else 0.25)
	if on:
		_sfx("kalp")
	elif sfx.has("kalp"):
		(sfx["kalp"] as AudioStreamPlayer).stop()


func _open_judge() -> void:
	var did := current_npc
	var d: Dictionary = data["dialogues"][did]
	var info: Dictionary = d.get("lie", d.get("read", {}))
	_clear_choices()
	_focus(true)
	var lines: Array = []
	if info.has("tell"):
		lines.append(["", str(info["tell"])])
	if int(patience.get(did, PATIENCE)) < PATIENCE:
		lines.append(["", "Sabrı tükeniyordu. Bir kere daha yanılırsam susacak."])
	play_lines(lines, func():
		_clear_choices()
		_show_line(str(d["name"]), "\"" + str(d.get("claim", "...")) + "\"", false)
		_light_face()
		_play_tik(str(info.get("tik", "")))
		_add_choice("İnan. Doğruyu söylüyor.", _judge.bind(did, "inan"))
		_add_choice("Şüphelen. Bir şey saklıyor.", _judge.bind(did, "suphe"))
		_add_choice("Yalan söylüyor. Bunu kanıtlayabilirim.", _judge.bind(did, "yalan"))
		_add_choice("Bekle. Daha karar vermedim.", func():
			_focus(false)
			_npc_menu())
		_layout_dialog())
	_light_face()


## Karanlıkta sadece karşıdaki yüz aydınlık kalır.
func _light_face() -> void:
	if big_portraits.has("right"):
		(big_portraits["right"]["root"] as Control).modulate = Color(1.12, 1.08, 1.0)


func _judge(did: String, verdict: String) -> void:
	_clear_choices()
	var d: Dictionary = data["dialogues"][did]
	var nm := _npc_first_name(did)
	if verdict == "yalan":
		# Kanıt seçilir; vazgeçmek serbest (_close_notebook menüye döner).
		open_notebook("press")
		return
	var rd: Dictionary = d.get("read", {})
	if d.has("lie") or str(rd.get("truth", "")) == "yalan":
		# read "yalan": yalanı çürüten kanıtın cevabı kişinin "show" sahnesinde (proof).
		var lie: Dictionary = d.get("lie", {"nofact_lines": rd.get("right", []), "trust_lines": rd.get("wrong", [])})
		if verdict == "suphe":
			# Doğru koku, ama kanıtsız: kişi lafı çevirir, ceza yok.
			_sfx("raptiye")
			var l: Array = (lie.get("nofact_lines", [["Oscar", "Bir şey saklıyorsunuz. Ama ne olduğunu bilmiyorum."], [nm, "O zaman ben de söylemem."]]) as Array).duplicate()
			l.append(["", "Kaçtı. Şüphe tek başına yetmiyor, bunu yüzüne vuracak bir şey lazım."])
			play_lines(l, _judge_back)
		else:
			_judge_miss(did, lie.get("trust_lines", [["Oscar", "Peki. Size inanıyorum."], ["", "Omuzları düştü. Fazla rahatladı."]]))
		return
	flags["pressed:" + did] = true
	if verdict == str(rd.get("truth", "inan")):
		right_reads += 1
		_sfx("deduce")
		play_lines(rd.get("right", []), _judge_back)
	elif verdict == "inan":
		# Sakladığı şey saklı kaldı: bilgi gitti, ama kişi küsmedi.
		wrong_press += 1
		_sfx("wrong")
		play_lines(rd.get("wrong", [["Oscar", "Peki. Size inanıyorum."], ["", "Gözlerini kaçırdı. Bir şeyi elimden kaçırdım, ne olduğunu bilmiyorum."]]), _judge_back)
	else:
		_judge_offend(did)


func _judge_back() -> void:
	_focus(false)
	_npc_menu()


## Doğru söyleyen (ya da kanıtsız suçlanan) biri kırılır; tavrı kalıcı değişir.
func _judge_offend(did: String) -> void:
	var d: Dictionary = data["dialogues"][did]
	flags["pressed:" + did] = true
	flags["kizgin:" + did] = true
	_sfx("wrong")
	wrong_press += 1
	var lines: Array = (d.get("read", {}).get("angry", d.get("angry_lines", [[_npc_first_name(did), "Demek bana böyle bakıyorsunuz. Anladım."]])) as Array).duplicate()
	lines.append(["Maya", str(data.get("press_warning", "Penn. Kimin üzerine gittiğine dikkat et."))])
	play_lines(lines, _judge_back)


## Yalancı karşısında yanlış hamle: sabır azalır, biterse konuşma kapanır.
func _judge_miss(did: String, lines_in: Array) -> void:
	_sfx("wrong")
	wrong_press += 1
	patience[did] = int(patience.get(did, PATIENCE)) - 1
	var lines := lines_in.duplicate()
	if int(patience[did]) > 0:
		play_lines(lines, _judge_back)
		return
	shut_npc[did] = true
	lines.append([_npc_first_name(did), "Bu konuşma burada bitti."])
	lines.append(["Maya", "Kapandı. Biraz dolaşalım, sonra yeniden dene. Bu sefer elinde ne olduğunu bilerek."])
	play_lines(lines, func():
		_focus(false)
		_close_dialog())


## "Yalan" dedikten sonra seçilen kanıt.
func _press_pick(id: String) -> void:
	var did := current_npc
	if not data["dialogues"].has(did):
		_close_notebook()
		return
	var d: Dictionary = data["dialogues"][did]
	var nm := _npc_first_name(did)
	var rd: Dictionary = d.get("read", {})
	if (rd.get("proof", []) as Array).has(id):
		_focus(false)
		_show_clue(id)   # kanıtın kendi sahnesi oynar
		return
	if not d.has("lie") and str(rd.get("truth", "")) != "yalan":
		_judge_offend(did)
		return
	var lie: Dictionary = d.get("lie", {})
	if id != str(lie.get("needs", "")):
		_judge_miss(did, [["Oscar", "Peki bunu nasıl açıklıyorsunuz?"], [nm, str(MISS_POOL[randi() % MISS_POOL.size()])], ["", "Haklıydı. Elimdeki, söylediği cümleyi çürütmüyordu."]])
		return
	var nf := str(lie.get("needs_flag", ""))
	if nf != "" and not flags.has(nf):
		play_lines([["", "Doğru kanıt buydu, hissediyordum. Ama tek başına bir şey anlatmıyordu. Bir parçası eksik."]], _judge_back)
		return
	_catch_lie(did)


## Yalan yakalandı.
func _catch_lie(did: String) -> void:
	var lie: Dictionary = data["dialogues"][did]["lie"]
	flags["pressed:" + did] = true
	right_reads += 1
	_sfx("raptiye")
	_sfx("deduce")
	if lie.has("hint_flag"):
		flags[str(lie["hint_flag"])] = true
	var gives := str(lie.get("gives", ""))
	play_lines(lie.get("press_lines", []), func():
		_focus(false)
		if gives != "" and not clues.has(gives):
			give_clue(gives, _npc_menu)
		else:
			_npc_menu())


## Sağdaki büyük portrede <ad>_tik.png (32 px kareler) bir kez oynar, sonra normale döner.
func _play_tik(tik_key: String) -> void:
	var tex := _art(tik_key)
	if tex == null or not big_portraits.has("right"):
		return
	var p: Dictionary = big_portraits["right"]
	var fw := 32
	var n := maxi(1, floori(tex.get_width() / float(fw)))
	if tik_tween:
		tik_tween.kill()
	tik_tween = create_tween()
	tik_tween.tween_interval(0.3)
	for i in n:
		tik_tween.tween_callback(_set_portrait_frame.bind(p, tex, i * fw, fw))
		tik_tween.tween_interval(0.13)
	tik_tween.tween_callback(func():
		var base := _art(str(p["key"]))
		if base:
			_set_portrait_frame(p, base, 0, base.get_width()))
	# küçük göz parıltısı
	if lie_eye == null:
		lie_eye = TextureRect.new()
		lie_eye.texture = _art("ui/icon_eye")
		lie_eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(lie_eye)
	if lie_eye.texture == null:
		return
	ui_root.move_child(lie_eye, -1)
	var root: Control = p["root"]
	lie_eye.position = Vector2(_portrait_home_x("right", root.size.x) + root.size.x - 18.0, root.position.y - 6.0)
	lie_eye.visible = true
	lie_eye.modulate.a = 0.0
	var et := lie_eye.create_tween()
	et.tween_interval(0.3)
	for k in 3:
		et.tween_property(lie_eye, "modulate:a", 1.0, 0.15)
		et.tween_property(lie_eye, "modulate:a", 0.2, 0.2)
	et.tween_property(lie_eye, "modulate:a", 0.0, 0.2)
	et.tween_callback(func(): lie_eye.visible = false)


func _set_portrait_frame(p: Dictionary, tex: Texture2D, x: int, w: int) -> void:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(x, 0, w, mini(BIG_PORTRAIT_ROWS, tex.get_height()))
	(p["img"] as TextureRect).texture = at
	for g in (p["glow"] as Control).get_children():
		(g as TextureRect).texture = at


func _npc_menu() -> void:
	# Konuşma arada kapandıysa (ipucu, araya giren şüpheli, panel...) menüyü açma.
	if current_npc == "" or not data["dialogues"].has(current_npc):
		_close_dialog()
		_refresh_visibility()
		return
	_clear_choices()
	busy = true
	dialog_panel.visible = true
	var d: Dictionary = data["dialogues"][current_npc]
	var angry := flags.has("kizgin:" + current_npc)
	var claim_txt := str(d.get("angry_claim", d.get("claim", "..."))) if angry else str(d.get("claim", "..."))
	_show_line(str(d["name"]), "\"" + claim_txt + "\"", false)
	if _can_judge(current_npc):
		var jb := _add_choice("Sözünü tart", _open_judge)
		jb.add_theme_color_override("font_color", C_YELLOW)
	var ti := -1
	for t in d.get("topics", []):
		ti += 1
		if angry and int(d.get("angry_lock", -1)) == ti:
			continue
		if t.has("requires_clue") and not clues.has(t["requires_clue"]):
			continue
		if t.has("requires_flag") and not _has_flags(t["requires_flag"]):
			continue
		if not _cond_ok(t.get("requires", [])):
			continue
		if t.has("hide_if_flag") and _has_flags(t["hide_if_flag"]):
			continue
		var akey := "asked:" + current_npc + ":" + str(t["q"])
		var b := _add_choice("Sor: " + str(t["q"]), _ask_topic.bind(t, akey))
		if flags.has(akey):
			b.disabled = true
			b.modulate = Color(0.55, 0.55, 0.55)
	var kb := _add_choice("Kanıt göster", func(): open_notebook("show"))
	if not _useful_ids("show").is_empty():
		kb.add_theme_color_override("font_color", C_YELLOW)
	var base := current_npc.rstrip("0123456789")
	if _final_ready() and _is_suspect(base) and _summon_ok(base):
		var lbl := str(data["final"].get("summon_label", "Bizimle FCD'ye geliyorsun. (Suçla)"))
		if not _decoy().is_empty() and _decoy().has("summon_label"):
			lbl = str(_decoy()["summon_label"])   # yem sorgusunun kendi düğme yazısı (V6 Calloway)
		var sb := _add_choice(("Sorgu odasına geçelim. (Suçla)" if room_id == "fcd" else lbl), _summon_gate.bind(base))
		sb.add_theme_color_override("font_color", C_YELLOW)
	_add_choice("Ayrıl", _close_dialog)
	_layout_dialog()


func _run_result(r: Dictionary) -> void:
	if r.has("set_flag"):
		flags[r["set_flag"]] = true
	var after := _after_result.bind(str(r.get("gives_clue", "")))
	if r.has("choices"):
		play_lines(r.get("lines", []), func(): _offer_choices(r["choices"], after))
		return
	play_lines(r.get("lines", []), after)


func _after_result(gives: String) -> void:
	if gives != "" and not clues.has(gives):
		give_clue(gives, _after_result.bind(""))
	elif not _npc_present(current_npc):
		_close_dialog()   # kişi sahneden çıktı (kaçtı, tutuklandı...): menü açılmaz
	else:
		_npc_menu()


func _npc_present(did: String) -> bool:
	for e in room_objects:
		var od: Dictionary = e["data"]
		if str(od["type"]) == "npc" and str(od.get("dialogue", "")) == did:
			return (e["node"] as Control).visible
	return true


func _show_clue(id: String) -> void:
	if not data["dialogues"].has(current_npc):
		_close_notebook()
		return
	var d: Dictionary = data["dialogues"][current_npc]
	var shows: Dictionary = d.get("show", {})
	if shows.has(id):
		if _can_judge(current_npc) and (d.get("read", {}).get("proof", []) as Array).has(id):
			flags["pressed:" + current_npc] = true
			right_reads += 1
		_sfx("raptiye")
		var r: Dictionary = shows[id]
		# Seçimli bir gösterme (rüşvet, takas) bir kez yaşanır; tekrar gösterilince etkisi yinelenmez
		# (Berat: Vivian'a kanıtı tekrar gösterip Maya bağını sonsuz artırmak mümkündü).
		var once_key := "shown_" + current_npc + "_" + id
		if r.has("choices") and flags.has(once_key):
			play_lines(r.get("again_lines", [["Oscar", "Bunu zaten konuştuk."]]), _npc_menu)
			return
		flags[once_key] = true
		# Gösterilen eşya seçimdeki "consume" ile elden çıkar (Ray'e verilen viski envanterde kalıyordu).
		used_item = id if r.has("choices") else ""
		_sfx("deduce")
		_run_result(r)
	elif _can_judge(current_npc) and str(d.get("lie", {}).get("needs", "")) == id:
		_press_pick(id)   # yalanı çürüten kanıt "Kanıt göster" ile de işler
	else:
		wrong_shows += 1
		_sfx("wrong")
		var q: Array = _pick_quip("wrong_quips")
		play_lines([[str(q[0]), str(q[1])]], _npc_menu)


# ================================================================ defter ve dedüksiyon

func open_notebook(mode: String) -> void:
	if in_menu:
		return
	if mode == "" and busy:
		return
	busy = true
	_sfx("kagit" if sfx.has("kagit") else "book")
	select_mode = mode
	link_first = ""
	dialog_panel.visible = false
	_hide_big_portraits()
	notebook_panel.visible = true
	_fill_notebook("Bir ipucuna tıkla, ayrıntısını gör." if mode == "" else ("Söylediği şey: \"" + str(data["dialogues"][current_npc].get("claim", "")) + "\"\n\nBunu hangi kanıt yalanlıyor?" if mode == "press" else "Hangi kanıtı göstereceksin?"))


func _fill_notebook(info: String) -> void:
	for grid in [notebook_list, item_list]:
		for c in (grid as Control).get_children():
			(grid as Control).remove_child(c)
			c.queue_free()
	board_cards.clear()
	match select_mode:
		"show":
			notebook_title.text = "KANIT GÖSTER"
		"press":
			notebook_title.text = "YALANINI ÇÜRÜT"
		"link":
			notebook_title.text = "KANIT TAHTASI  (bağlanacak iki kanıtı seç)"
		"combine":
			notebook_title.text = "BİRLEŞTİR  (ikinci eşyayı seç)"
		"objection":
			notebook_title.text = "İTİRAZ  (çürütecek kanıtı seç)"
		_:
			notebook_title.text = "KANIT TAHTASI  (" + str(clues.keys().filter(func(i): return not bool(data["clues"][i].get("item", false))).size()) + " kanıt)"
	# Birine gösterilecek kanıtlar parlar (_useful_ids). Bağlama ekranında parlama yok: orada Maya sezdirir.
	# Taşınan eşyalar tahtada durmaz, Oscar'ın üstündeki kutulardadır. Sadece birine göstermek/birleştirmek için
	# açılınca ya da bir bağlantının parçasıysa (V2 makara) görünür.
	var ids: Array = _board_order(clues.keys().filter(func(i): return not (select_mode in ["", "link"]) or not bool(data["clues"][i].get("item", false)) or _in_pair(str(i))))
	var n_items := 0
	for id in ids:
		var is_item := bool(data["clues"][id].get("item", false))
		if is_item:
			n_items += 1
		_add_board_card(str(id), item_list if is_item else notebook_list)
	item_header.visible = n_items > 0
	item_header.text = "EŞYALAR  (" + str(n_items) + ")"
	board_content.custom_minimum_size = board_vbox.get_combined_minimum_size() + Vector2(12, 12)
	_draw_board_strings.call_deferred()
	if ids.is_empty():
		info = "Henüz kanıt yok. Mekanlardaki parlayan noktalara tıkla."
	var concl := ""
	for d in data["deductions"]:
		if deductions.has(d["id"]):
			concl += "\n- " + str(d["text"])
	# Eldeki kanıtlarla cevaplanabilecek sorular: neyi bağlayacağını soru söyler, cevabı söylemez.
	var open_q := ""
	if select_mode == "" or select_mode == "link":
		for d in _ready_pairs():
			if d.has("q"):
				open_q += "\n? " + str(d["q"])
	if open_q != "":
		info += "\n\nAÇIK SORULAR" + open_q
	board_default_info = info + ("\n\nSONUÇLAR" + concl if concl != "" else "")
	board_preview.texture = null
	board_preview.visible = false
	notebook_info.text = board_default_info
	notebook_selected = ""
	notebook_inspect_btn.visible = false
	combine_button.visible = false
	var req: Array = _cur_required()
	var done := 0
	for rid in req:
		if deductions.has(rid):
			done += 1
	progress_label.text = "Suçluya giden yol: " + str(done) + "/" + str(req.size())
	# Her gerekli sonuç için bir kutu: bulunanlarda yeşil tik.
	for c in tick_row.get_children():
		tick_row.remove_child(c)
		c.queue_free()
	var tick_tex := _art("ui/tick")
	for i in req.size():
		var on := i < done
		if tick_tex:
			var trx := TextureRect.new()
			trx.texture = tick_tex
			trx.custom_minimum_size = Vector2(14, 14)
			trx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			trx.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			trx.modulate = Color(1, 1, 1) if on else Color(0.25, 0.2, 0.15, 0.45)
			tick_row.add_child(trx)
		else:
			var box := ColorRect.new()
			box.custom_minimum_size = Vector2(10, 10)
			box.color = Color("#3d8b37") if on else Color(0.3, 0.22, 0.15, 0.5)
			tick_row.add_child(box)
	_update_hud()
	link_button.visible = select_mode == ""
	accuse_button.visible = false
	if select_mode == "" and _final_ready():
		progress_label.text += "\nBu kadarı yeter. Kim yaptı?"



func _in_pair(id: String) -> bool:
	for d in data["deductions"]:
		if (d["pair"] as Array).has(id):
			return true
	return false


## Bir kanıt polaroidi: çizim, ad, raptiye; üstüne gelince büyür ve sağda detayı gösterir.
## Şu anki seçimde işe yarayan kanıtlar: karşıdaki kişide bir şey açan, yalanını ya da itirazını çürüten.
func _useful_ids(mode: String = select_mode) -> Array:
	var out: Array = []
	if mode == "objection":
		if obj_i < obj_list.size():
			out = (obj_list[obj_i].get("answers", []) as Array).duplicate()
	elif mode in ["show", "press"] and data["dialogues"].has(current_npc):
		var d: Dictionary = data["dialogues"][current_npc]
		if _can_judge(current_npc):
			var lie: Dictionary = d.get("lie", {})
			var nf := str(lie.get("needs_flag", ""))
			if lie.has("needs") and (nf == "" or flags.has(nf)):
				out.append(str(lie["needs"]))
			out += d.get("read", {}).get("proof", [])
		if mode == "show":
			var shows: Dictionary = d.get("show", {})
			for id in shows:
				var r: Dictionary = shows[id]
				if flags.has("shown_" + current_npc + "_" + str(id)):
					continue
				if r.has("set_flag") or r.has("gives_clue") or r.has("choices"):
					out.append(str(id))
	return out.filter(func(i): return clues.has(i))


func _add_board_card(id: String, grid: Control = null) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_W, CARD_H)
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#efe6cf")
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 3
	st.shadow_offset = Vector2(2, 2)
	st.set_border_width_all(2)
	st.border_color = Color("#efe6cf")
	if id == link_first:
		st.border_color = Color("#b3261e")
	var useful := _useful_ids().has(id)
	if useful:
		# Karşımızdakine şimdi gösterilecek kanıt: altın kenar, yanıp sönen ışık (Berat 2026-12-31).
		st.border_color = Color("#ffc22e")
		st.set_border_width_all(3)
		st.shadow_color = Color(1.0, 0.72, 0.15, 0.95)
		st.shadow_size = 9
		st.shadow_offset = Vector2.ZERO
	var hv := st.duplicate() as StyleBoxFlat
	hv.border_color = C_YELLOW if id != link_first else Color("#b3261e")
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	(grid if grid != null else notebook_list).add_child(b)
	if useful:
		var gt := b.create_tween().set_loops()
		gt.tween_property(st, "shadow_color:a", 0.25, 0.55).set_trans(Tween.TRANS_SINE)
		gt.tween_property(st, "shadow_color:a", 0.95, 0.55).set_trans(Tween.TRANS_SINE)
	var icon := TextureRect.new()
	icon.position = Vector2(4, 4)
	icon.size = Vector2(CARD_W - 8, CARD_H - 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _art("items/" + id)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	if icon.texture == null:
		var ph := ColorRect.new()
		ph.position = icon.position
		ph.size = icon.size
		ph.color = Color("#3a2a1e")
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ph)
	# Kart yazısı tek satır, kartın tam ortasında; sığmazsa punto küçülür (kesilmez, kaymaz).
	var lb := Label.new()
	var txt := str(data["clues"][id].get("short", data["clues"][id]["name"]))
	lb.text = txt
	var fsz := 7
	var fnt := _ui_font()
	if fnt:
		while fsz > 5 and fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > CARD_W - 4:
			fsz -= 1
	_paper_label(lb, fsz, Color("#2b1d14"))
	if fnt:
		lb.add_theme_font_override("font", fnt)   # ölçülen yazı tipiyle aynı: ortası kaymasın
	lb.clip_text = true
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lb)
	lb.custom_minimum_size = Vector2(CARD_W - 4, 12)
	lb.position = Vector2(2, CARD_H - 14)
	lb.size = Vector2(CARD_W - 4, 12)
	# Raptiye: art/ui/raptiye.png (9x10), yoksa eski kırmızı nokta.
	var pin_tex := _art("ui/raptiye")
	if pin_tex:
		var pin_img := _child_tex(b, Vector2(CARD_W / 2.0 - 4.0, -5), pin_tex)
		pin_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		var pin := ColorRect.new()
		pin.size = Vector2(5, 5)
		pin.position = Vector2(CARD_W / 2.0 - 2.0, -2)
		pin.color = Color("#b3261e")
		pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pin)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	b.pivot_offset = Vector2(CARD_W / 2.0, CARD_H / 2.0)
	b.rotation = deg_to_rad(rng.randf_range(-2.0, 2.0))
	b.pressed.connect(_on_clue_pressed.bind(id))
	b.mouse_entered.connect(func():
		b.scale = Vector2(1.18, 1.18)
		b.z_index = 2
		board_preview.texture = _art("items/" + id)
		board_preview.visible = board_preview.texture != null
		notebook_info.text = _clue_text(id))
	b.mouse_exited.connect(func():
		b.scale = Vector2.ONE
		b.z_index = 0
		if notebook_selected != "":
			board_preview.texture = _art("items/" + notebook_selected)
			board_preview.visible = board_preview.texture != null
			notebook_info.text = _clue_text(notebook_selected)
		else:
			board_preview.texture = null
			board_preview.visible = false
			notebook_info.text = board_default_info)
	board_cards[id] = b


## Bağlanmış kanıtlar tahtada yan yana dursun: her bulunan sonucun iki kanıtı ardışık dizilir.
func _board_order(ids: Array) -> Array:
	var out: Array = []
	for d in data["deductions"]:
		if not deductions.has(d["id"]):
			continue
		var p: Array = d["pair"]
		var a: String = str(p[0])
		var b: String = str(p[1])
		if not ids.has(a) or not ids.has(b):
			continue
		var ia := out.find(a)
		var ib := out.find(b)
		if ia == -1 and ib == -1:
			out.append(a)
			out.append(b)
		elif ia != -1 and ib == -1:
			out.insert(ia + 1, b)
		elif ib != -1 and ia == -1:
			out.insert(ib, a)
	for i in ids:
		if not out.has(i):
			out.append(i)
	return out


## Bulunan her sonuç için iki kanıtın raptiyeleri arasına kırmızı ip.
func _draw_board_strings() -> void:
	for c in board_strings.get_children():
		board_strings.remove_child(c)
		c.queue_free()
	for d in data["deductions"]:
		if not deductions.has(d["id"]):
			continue
		var p: Array = d["pair"]
		if not board_cards.has(p[0]) or not board_cards.has(p[1]):
			continue
		var a: Control = board_cards[p[0]]
		var b: Control = board_cards[p[1]]
		var line := Line2D.new()
		line.width = 1.5
		line.default_color = Color("#b3261e")
		# Kart eşya ızgarasında da olabilir: konumu ipin katmanına göre hesapla.
		var inv := board_strings.get_global_transform().affine_inverse()
		var pa := inv * (a.global_position + Vector2(CARD_W / 2.0, 0))
		var pb := inv * (b.global_position + Vector2(CARD_W / 2.0, 0))
		var mid := (pa + pb) / 2.0 + Vector2(0, 10)   # ip biraz sarkar
		line.points = PackedVector2Array([pa, mid, pb])
		board_strings.add_child(line)


func _board_style() -> StyleBox:
	var tex := _art("ui/board")
	if tex:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.set_content_margin_all(14)
		return sb
	var f := StyleBoxFlat.new()
	f.bg_color = Color("#7a5232")
	f.border_color = Color("#2b1d14")
	f.set_border_width_all(6)
	f.set_content_margin_all(12)
	f.shadow_color = Color(0, 0, 0, 0.6)
	f.shadow_size = 6
	return f


func _paper_label(lb: Label, size: int, col: Color) -> void:
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", col)
	lb.add_theme_constant_override("shadow_offset_x", 0)
	lb.add_theme_constant_override("shadow_offset_y", 0)


func _on_clue_pressed(id: String) -> void:
	_sfx("click")
	match select_mode:
		"show":
			notebook_panel.visible = false
			dialog_panel.visible = true
			select_mode = ""
			_show_clue(id)
		"press":
			notebook_panel.visible = false
			dialog_panel.visible = true
			select_mode = ""
			_press_pick(id)
		"objection":
			notebook_panel.visible = false
			dialog_panel.visible = true
			select_mode = ""
			_objection_pick(id)
		"link":
			if link_first == "":
				link_first = id
				_fill_notebook("İlk ipucu: " + str(data["clues"][id]["name"]) + "\nŞimdi ikinci ipucunu seç.")
			else:
				var a := link_first
				link_first = ""
				select_mode = ""
				_link_pick(a, id)
		"combine":
			var a := link_first
			link_first = ""
			if a == id:
				_fill_notebook("Oscar: Kendisiyle birleştirmek mi? O numara bende bile yok.")
				select_mode = "combine"
				link_first = a
			else:
				_try_combine(a, id)
		_:
			notebook_selected = id
			notebook_inspect_btn.visible = data["clues"][id].has("inspect") or _has_back_art(id)
			var can_use := room_id != "sorgu" and summoned == "" and not _no_player()
			combine_button.visible = can_use and not data.get("combine", []).is_empty()
			notebook_info.text = _clue_text(id)


func _start_link() -> void:
	_sfx("click")
	select_mode = "link"
	link_first = ""
	_fill_notebook("Bağlamak istediğin ilk ipucunu seç.")


## İki kart bağlandı: ip tutuyorsa önce "bu ne demek?" sorulur, sonuç oyuncunun yorumuyla çıkar.
func _link_pick(a: String, b: String) -> void:
	for d in _ready_pairs():
		var p: Array = d["pair"]
		if a != b and p.has(a) and p.has(b) and d.has("mean"):
			_ask_meaning(d, func(): _fill_notebook(_try_link(a, b)))
			return
	_fill_notebook(_try_link(a, b))


func _ask_meaning(d: Dictionary, done: Callable) -> void:
	_sfx("raptiye")
	var layer := _puzzle_layer(0.8)
	var box := _puzzle_box(layer, 440, 250)
	for i in 2:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.texture = _art("items/" + str(d["pair"][i]))
		tr.position = box.position + Vector2(90 + i * 170, 10)
		tr.size = Vector2(90, 64)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.add_child(tr)
	_child_rect(layer, box.position + Vector2(186, 41), Vector2(68, 2), Color("#b3261e"))
	var vb := VBoxContainer.new()
	vb.position = box.position + Vector2(20, 80)
	vb.custom_minimum_size = Vector2(400, 0)
	vb.add_theme_constant_override("separation", 5)
	layer.add_child(vb)
	var q := Label.new()
	q.text = str(d.get("q", "Bu ikisi ne anlatıyor?"))
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(400, 0)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 11)
	q.add_theme_color_override("font_color", C_YELLOW)
	vb.add_child(q)
	var said := Label.new()
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(400, 0)
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	said.add_theme_font_size_override("font_size", 9)
	said.add_theme_color_override("font_color", C_PALE)
	said.text = "Bu iki kanıt birlikte ne söylüyor?"
	var opts: Array = [str(d["mean"])] + (d.get("wrong", []) as Array)
	opts.shuffle()
	for o in opts:
		var b := Button.new()
		b.text = str(o)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(400, 26)
		b.add_theme_font_size_override("font_size", 9)
		b.set_meta("dogru", str(o) == str(d["mean"]))
		b.pressed.connect(func():
			if bool(b.get_meta("dogru")):
				layer.queue_free()
				done.call()
				return
			_sfx("wrong")
			wrong_shows += 1
			b.disabled = true
			said.text = ("" if flags.has("maya_away") else "Maya: ") + "Kanıtlar bunu söylemiyor. Bir daha bak, neyi gördük, neyi uydurduk?")
		vb.add_child(b)
	vb.add_child(said)
	layer.name = "MeaningLayer"


func _try_link(a: String, b: String) -> String:
	if a == b:
		return "Oscar: Aynı ipucunu kendisiyle bağlamak. Yorgunum ama bu kadar değil."
	if pending_lab.has(a) or pending_lab.has(b):
		return "Maya: Önce laboratuvar sonucunu bekle."
	for d in data["deductions"]:
		var p: Array = d["pair"]
		if (p[0] == a and p[1] == b) or (p[0] == b and p[1] == a):
			if deductions.has(d["id"]):
				return "Bu bağlantıyı zaten kurdun."
			# "requires": önce gerekli konuşma yapılmalı (Berat: Teddy'ye sormadan daktilo bilgisi çıkmasın).
			if d.has("requires") and not _cond_ok(d["requires"]):
				_sfx("wrong")
				return str(d.get("not_yet", "Oscar: Bir parça eksik. Önce birine sormam lazım."))
			deductions[d["id"]] = true
			_save_game()
			_sfx("raptiye")
			_sfx("deduce")
			var t := "YENİ SONUÇ:\n" + str(d["text"])
			if _final_ready() and not final_hint_shown:
				final_hint_shown = true
				t += "\n\nOscar: Artık biliyorum. Geriye bunu yüzüne söylemek kalıyor."
			return t
	_sfx("wrong")
	# Kartlardan biri açık bir soruya aitse sıcak-soğuk: hangisinin doğru olduğu söylenir.
	for d in _ready_pairs():
		for c in [a, b]:
			if (d["pair"] as Array).has(c):
				return "Oscar: '" + str(data["clues"][c]["name"]) + "' bir şey anlatmak istiyor, hissediyorum. Ama yanındaki bu değil."
	var q: Array = data["link_fail_quips"]
	return "Oscar: " + str(q[randi() % q.size()])


## "decoy": finalden önce sorguya çekilen bariz suçlu (V1 Harold). Sorgusu oynanır, itiraf eder,
## ters köşe gelir; sonra asıl suçlunun "required" listesi devreye girer. Bayrak konunca biter.
func _decoy() -> Dictionary:
	var dc: Dictionary = data.get("final", {}).get("decoy", {})
	if dc.is_empty() or flags.has(str(dc.get("flag", "decoy_done"))):
		return {}
	return dc


func _cur_required() -> Array:
	var dc := _decoy()
	if not dc.is_empty():
		return dc.get("required", [])
	return data.get("final", {}).get("required", [])


## Bu kişi şimdi FCD'ye çağrılabilir mi? Decoy açıkken sadece decoy, sonra decoy hariç herkes.
func _summon_ok(base: String) -> bool:
	var dc := _decoy()
	if not dc.is_empty():
		return base == str(dc["id"])
	var all_dc: Dictionary = data.get("final", {}).get("decoy", {})
	return all_dc.is_empty() or base != str(all_dc["id"])


func _accuse_decoy(dc: Dictionary) -> void:
	obj_list = dc.get("objections", [])
	obj_i = 0
	obj_miss = 0
	play_lines(dc.get("objection_intro", []), func(): _next_objection(func():
		play_lines(dc.get("lines", []), func():
			_close_dialog()
			flags[str(dc.get("flag", "decoy_done"))] = true
			summoned = ""
			final_hint_shown = false
			_save_game()
			busy = true
			phase_running = true   # geçiş bitene kadar evre (phase) başlamasın; yoksa evrenin seçimleri yarıda kalır (V6)
			var end_decoy := func() -> void:
				phase_running = false
				_close_dialog()
			var goto: Array = dc.get("goto", [return_room, return_x])
			var tw := create_tween()
			tw.tween_property(fade_rect, "color:a", 1.0, 0.6)
			tw.tween_callback(func():
				fade_rect.color.a = 0.0
				_play_cutscene(dc.get("after", []), func():
					load_room(str(goto[0]), float(goto[1]))
					var t2 := create_tween()
					t2.tween_property(fade_rect, "color:a", 0.0, 0.8)
					t2.tween_callback(func():
						var after_l: Array = dc.get("after_lines", [])
						var gv := str(dc.get("gives", ""))
						if gv != "":
							give_clue(gv, func(): play_lines(after_l, end_decoy))
						else:
							play_lines(after_l, end_decoy)))))))


func _final_ready() -> bool:
	# "requires": bağlantılar tamam olsa da önce olması gereken şey (V3: Benny kurtulmadan Walter suçlanmaz).
	if _decoy().is_empty() and not _cond_ok(data.get("final", {}).get("requires", [])):
		return false
	for id in _cur_required():
		if not deductions.has(id):
			return false
	return true


func _close_notebook() -> void:
	if select_mode == "objection":
		return   # sorguda itiraz çürütülmeden defter kapanmaz
	notebook_panel.visible = false
	if select_mode == "show" or select_mode == "press":
		select_mode = ""
		dialog_panel.visible = true
		_judge_back()
	else:
		select_mode = ""
		busy = false


# ================================================================ suçlama ve final

func _open_accuse() -> void:
	notebook_panel.visible = false
	select_mode = ""
	for c in accuse_list.get_children():
		accuse_list.remove_child(c)
		c.queue_free()
	var t := Label.new()
	t.text = "FCD SORGU ODASI\nSuçlu kim?"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", C_YELLOW)
	accuse_list.add_child(t)
	for s in data["final"]["suspects"]:
		var b := Button.new()
		b.text = str(s[1])
		b.pressed.connect(_accuse.bind(str(s[0])))
		accuse_list.add_child(b)
	var back := Button.new()
	back.text = "Vazgeç"
	back.pressed.connect(func():
		accuse_panel.visible = false
		busy = false)
	accuse_list.add_child(back)
	accuse_panel.visible = true


func _is_suspect(id: String) -> bool:
	for sp in data["final"]["suspects"]:
		if str(sp[0]) == id:
			return true
	return false


## Kişiye FCD'ye gelmesini söyle; sorgu odasına geçilir.
func _summon(id: String) -> void:
	var fin: Dictionary = data["final"]
	# "in_place": sorgu FCD'de değil, olduğumuz yerde (V4 deposu): şüpheli kaçamaz, itirazlar burada çürütülür.
	if bool(fin.get("in_place", false)):
		summoned = id
		return_room = room_id
		return_x = player.position.x
		current_npc = id
		_refresh_npc_marks()
		play_lines(fin.get("interrogation_intro", []), func(): _accuse(id))
		return
	var nm := str(data["dialogues"][id]["name"])
	var lines: Array = [["Oscar", nm + ", bizimle FCD'ye gelmen gerekiyor. Birkaç sorumuz var."]]
	lines.append_array(fin.get("summon", {}).get(id, [[nm, "Ne? Şimdi mi? ...Peki. Ama avukatımı arayacağım."]]))
	if room_id == "fcd":
		# Şüpheli zaten FCD'de (V2: Nina kelepçeli bekliyor): doğrudan sorgu odasına.
		lines = [["Oscar", nm.get_slice(" ", 0) + ", sorgu odasına geçelim."]]
	play_lines(lines, func():
		_close_dialog()
		summoned = id
		return_room = room_id
		return_x = player.position.x
		go_room("sorgu", 70.0))


func _accuse(id: String) -> void:
	accuse_panel.visible = false
	var fin: Dictionary = data["final"]
	var dc := _decoy()
	if not dc.is_empty() and id == str(dc["id"]):
		_accuse_decoy(dc)
		return
	if id == str(fin["culprit"]):
		# "objections": şüpheli itiraz eder, oyuncu doğru kanıtı seçip çürütür (oynanır final sorgusu).
		obj_list = fin.get("objections", [])
		obj_i = 0
		obj_miss = 0
		play_lines(fin.get("objection_intro", []), func(): _next_objection(func(): _accuse_tail(fin)))
	else:
		_accuse_wrong(id, fin)


func _accuse_tail(fin: Dictionary) -> void:
	play_lines(fin["lines"], func():
		_close_dialog()
		if fin.has("reveal_item") and fin.has("chest_room"):
			# Sandığı oyuncu kendisi açsın: bodruma gidilir, sandık parlar.
			flags["sandik_bekliyor"] = true
			summoned = ""
			go_room(str(fin["chest_room"]), float(fin.get("chest_spawn_x", 120)))
		elif fin.has("reveal_item"):
			open_inspect(str(fin["reveal_item"]), func(): play_lines(_reveal_lines(), _epilogue))
		elif fin.has("choice"):
			# Final kararı (ör. Vaka 3 Benny'nin sırrı): satırlar, seçim, sonra epilog.
			var fc: Dictionary = fin["choice"]
			# "art": karar sahnesi tam ekran resmin üstünde (V3: FCD önünde Benny), seçimler de onun üstünde.
			var fart: Texture2D = _art(str(fc.get("art", ""))) if fc.has("art") else null
			if fart != null:
				_full_img_show(fart)
			play_lines(fc.get("lines", []), func(): _offer_choices(fc.get("choices", []), func():
				if fart != null:
					_full_img_hide()
				_epilogue()))
		else:
			_epilogue())


func _accuse_wrong(id: String, fin: Dictionary) -> void:
	wrong_accuse += 1
	if fin.has("wrong_flag"):
		flags[str(fin["wrong_flag"])] = true
	_sfx("wrong")
	var lines: Array = (fin["wrong"].get(id, []) as Array).duplicate()
	lines.append(_pick_quip("accuse_quips"))
	play_lines(lines, func():
		_close_dialog()
		summoned = ""
		# Yanlış suçlamanın ardından: şüphelinin kendi sahnesi, sonra arabayla müzeye dönüş.
		var cards: Array = (fin.get("wrong_after", {}).get(id, []) as Array).duplicate()
		cards.append_array(fin.get("wrong_return", []))
		busy = true
		var tw := create_tween()
		tw.tween_property(fade_rect, "color:a", 1.0, 0.5)
		tw.tween_callback(func():
			fade_rect.color.a = 0.0
			_play_cutscene(cards, func(): go_room(return_room, return_x))))


## Final sorgusu: sıradaki itiraz; satırlar biter, defter "itiraz" kipinde açılır.
func _next_objection(done: Callable) -> void:
	if obj_i >= obj_list.size():
		obj_done = Callable()
		done.call()
		return
	obj_done = done
	var o: Dictionary = obj_list[obj_i]
	play_lines(o.get("lines", []), func(): _open_objection_pick())


func _open_objection_pick() -> void:
	var o: Dictionary = obj_list[obj_i]
	open_notebook("objection")
	# Kanıt seçerken şüphelinin cümlesi ekranda kalsın; oyuncu neyi çürüttüğünü görsün.
	var said: Array = o.get("lines", [])
	var ask := "Buna hangi kanıtla cevap vereceksin?"
	if not said.is_empty():
		ask = str(said[-1][0]) + ": \"" + str(said[-1][1]) + "\"\n\n" + ask
	_fill_notebook(str(o.get("prompt", ask)))


func _objection_pick(id: String) -> void:
	var o: Dictionary = obj_list[obj_i]
	if (o.get("answers", []) as Array).has(id):
		_sfx("deduce")
		obj_i += 1
		obj_miss = 0
		var d := obj_done
		play_lines(o.get("hit_lines", []), func(): _next_objection(d))
		return
	obj_miss += 1
	_sfx("wrong")
	var lines: Array = (o.get("miss_lines", [["", "Yanlış kanıt. Karşımdaki rahatladı."]]) as Array).duplicate()
	if obj_miss >= 2 and o.has("hint"):
		lines.append(["Maya", str(o["hint"])])
	play_lines(lines, func(): _open_objection_pick())


## Final: bodrumdaki sandık açılır, yakut incelenir, kapanış satırları ve epilog.
func _open_final_chest(o: Dictionary) -> void:
	var fin: Dictionary = data["final"]
	flags.erase("sandik_bekliyor")
	_sfx(str(o.get("sfx", "trunk_open")))
	play_lines(_fill_lines(o.get("lines", [])), func():
		_close_dialog()
		_refresh_visibility()
		open_inspect(str(fin["reveal_item"]), func(): play_lines(_reveal_lines(), _epilogue)))


## reveal_lines; Vesper ipuçlarının hepsi bulunduysa sona Oscar'ın satırı eklenir.
func _reveal_lines() -> Array:
	var lines: Array = (data["final"].get("reveal_lines", []) as Array).duplicate()
	var w: Dictionary = data.get("vesper_wall", {})
	if w.is_empty():
		return lines
	for pin in w.get("pins", []):
		if not clues.has(str(pin["clue"])):
			return lines
	lines.append(w.get("all_line", []))
	return lines


# ================================================================ final çözüm sayfası

## Suçlamadan önce: çözüm bir kez doğru yazılmalı. Sonra doğrudan sorguya.
func _summon_gate(id: String) -> void:
	var fin: Dictionary = data["final"]
	if fin.has("trick") and not flags.has("numara_kuruldu"):
		# Önce suçlunun numarası sahnede yeniden kurulur; doğru sıra sorguyu açar.
		_clear_choices()
		dialog_panel.visible = false
		_hide_big_portraits()
		var on_ok := func() -> void:
			flags["numara_kuruldu"] = true
			play_lines(fin.get("trick_lines", []), func(): _summon(id))
		_open_trick(str(fin["trick"]), on_ok, _close_dialog)
		return
	if flags.has("cozum_tamam") or not data["final"].has("solution"):
		_summon(id)
		return
	_open_solution(func(): _summon(id))


func _sol_word_open(cond: String) -> bool:
	if cond == "":
		return true
	if cond.begins_with("clue:"):
		return clues.has(cond.substr(5))
	if cond.begins_with("flag:"):
		return flags.has(cond.substr(5))
	return true


func _sol_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb


func _sol_button(text: String, bg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", C_DARK)
	b.add_theme_color_override("font_hover_color", Color("#7a1f12"))
	b.add_theme_color_override("font_pressed_color", Color("#7a1f12"))
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.33, 0.25, 0.5))
	b.add_theme_stylebox_override("normal", _sol_style(bg, C_BROWN))
	b.add_theme_stylebox_override("hover", _sol_style(bg.lightened(0.15), Color("#7a1f12")))
	b.add_theme_stylebox_override("pressed", _sol_style(bg.lightened(0.15), Color("#7a1f12")))
	b.add_theme_stylebox_override("disabled", _sol_style(Color(bg, 0.35), Color(C_BROWN, 0.3)))
	return b


func _sol_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", C_DARK)
	return l


func _open_solution(done: Callable) -> void:
	var sol: Dictionary = data["final"]["solution"]
	sol_done = done
	busy = true
	dialog_panel.visible = false
	_hide_big_portraits()
	_set_hud_visible(false)
	if sol_panel != null:
		sol_panel.queue_free()
	sol_panel = Control.new()
	sol_panel.size = Vector2(VIEW_W, VIEW_H)
	sol_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(sol_panel)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.size = sol_panel.size
	sol_panel.add_child(bg)
	var tex := _art("ui/cozum_sayfasi")
	if tex:
		var img := TextureRect.new()
		img.texture = tex
		img.size = sol_panel.size
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sol_panel.add_child(img)
	# kağıdın üstüne yazının okunacağı açık bir yaprak
	var sheet := PanelContainer.new()
	sheet.position = Vector2(100, 40)
	sheet.custom_minimum_size = Vector2(440, 280)
	sheet.size = Vector2(440, 280)
	var ss := _sol_style(Color(0.93, 0.85, 0.66, 0.88), Color(C_BROWN, 0.6))
	ss.content_margin_left = 12
	ss.content_margin_right = 12
	ss.content_margin_top = 8
	ss.content_margin_bottom = 8
	sheet.add_theme_stylebox_override("panel", ss)
	sol_panel.add_child(sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	sheet.add_child(box)
	var title := _sol_label("ÇÖZÜM: " + str(data.get("case_name", "")).get_slice(": ", 1))
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color("#7a1f12"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var help := _sol_label("Boşluğa tıkla, sonra kelimeyi seç. Kelimeler bulduğun kanıtlarla açılır.")
	help.add_theme_font_size_override("font_size", 8)
	help.add_theme_color_override("font_color", C_BROWN)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)
	sol_blanks.clear()
	sol_selected = -1
	var n := 1
	for sen in sol["sentences"]:
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 3)
		row.add_theme_constant_override("v_separation", 2)
		box.add_child(row)
		row.add_child(_sol_label(str(n) + "."))
		n += 1
		var parts: PackedStringArray = str(sen[0]).split("___")
		var answers: Array = sen[1]
		for i in parts.size():
			if parts[i].strip_edges() != "":
				for w in parts[i].strip_edges().split(" "):
					row.add_child(_sol_label(w))
			if i < parts.size() - 1:
				var b := _sol_button("________", Color(0.98, 0.93, 0.78))
				var idx := sol_blanks.size()
				b.pressed.connect(_sol_click_blank.bind(idx))
				row.add_child(b)
				sol_blanks.append({"button": b, "answer": str(answers[i]), "word": ""})
	var sep := HSeparator.new()
	box.add_child(sep)
	sol_pool = HFlowContainer.new()
	sol_pool.add_theme_constant_override("h_separation", 3)
	sol_pool.add_theme_constant_override("v_separation", 3)
	box.add_child(sol_pool)
	var shown := 0
	for w in sol["words"]:
		if not _sol_word_open(str(w[1])):
			continue
		var wb := _sol_button(str(w[0]), Color(0.85, 0.74, 0.52))
		wb.set_meta("word", str(w[0]))
		wb.pressed.connect(_sol_pick_word.bind(wb))
		sol_pool.add_child(wb)
		shown += 1
	var locked := (sol["words"] as Array).size() - shown
	if locked > 0:
		var lk := _sol_label("(+" + str(locked) + " kelime kilitli)")
		lk.add_theme_font_size_override("font_size", 8)
		lk.add_theme_color_override("font_color", C_BROWN)
		sol_pool.add_child(lk)
	sol_result = _sol_label("")
	sol_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sol_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sol_result.add_theme_color_override("font_color", Color("#7a1f12"))
	box.add_child(sol_result)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 10)
	box.add_child(btns)
	var check := _sol_button("Kontrol et", Color(0.91, 0.77, 0.28))
	check.pressed.connect(_sol_check)
	btns.add_child(check)
	var back := _sol_button("Vazgeç", Color(0.85, 0.74, 0.52))
	back.pressed.connect(_close_solution.bind(false))
	btns.add_child(back)
	sol_panel.modulate.a = 0.0
	sol_panel.create_tween().tween_property(sol_panel, "modulate:a", 1.0, 0.3)
	_sfx("book")


func _sol_refresh() -> void:
	for i in sol_blanks.size():
		var bl: Dictionary = sol_blanks[i]
		var b: Button = bl["button"]
		b.text = str(bl["word"]) if str(bl["word"]) != "" else "________"
		var bgc := Color(0.98, 0.93, 0.78) if i != sol_selected else Color(0.95, 0.82, 0.4)
		b.add_theme_stylebox_override("normal", _sol_style(bgc, Color("#7a1f12") if i == sol_selected else C_BROWN))
	var used: Array = []
	for bl in sol_blanks:
		used.append(str(bl["word"]))
	for c in sol_pool.get_children():
		if c is Button:
			(c as Button).disabled = used.has(str(c.get_meta("word")))


func _sol_click_blank(i: int) -> void:
	_sfx("click")
	var bl: Dictionary = sol_blanks[i]
	if str(bl["word"]) != "":
		bl["word"] = ""
	sol_selected = i
	_sol_refresh()


func _sol_pick_word(b: Button) -> void:
	_sfx("click")
	var target := sol_selected
	if target < 0 or str(sol_blanks[target]["word"]) != "":
		target = -1
		for i in sol_blanks.size():
			if str(sol_blanks[i]["word"]) == "":
				target = i
				break
	if target < 0:
		return
	sol_blanks[target]["word"] = str(b.get_meta("word"))
	# sıradaki boşluğu seç
	sol_selected = -1
	for i in sol_blanks.size():
		if str(sol_blanks[i]["word"]) == "":
			sol_selected = i
			break
	_sol_refresh()


const SOL_SUFFIX := {0: "'ı", 1: "'i", 2: "'si", 3: "'ü", 4: "'ü", 5: "'i", 6: "'sı", 7: "'si", 8: "'i"}

func _sol_check() -> void:
	var ok := 0
	for bl in sol_blanks:
		if str(bl["word"]) == str(bl["answer"]):
			ok += 1
	if ok == sol_blanks.size():
		_sfx("solve")
		flags["cozum_tamam"] = true
		_close_solution(true)
		return
	_sfx("wrong")
	var q: Array = data["final"]["solution"].get("wrong_quips", [["Maya", "Olmamış, Penn."]])
	var quip: Array = q[randi() % q.size()]
	sol_result.text = str(sol_blanks.size()) + " boşluktan " + str(ok) + str(SOL_SUFFIX.get(ok, "'i")) + " doğru.\n" + str(quip[0]) + ": \"" + str(quip[1]) + "\""


func _close_solution(solved: bool) -> void:
	if sol_panel == null:
		return
	var panel := sol_panel
	sol_panel = null
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(panel.queue_free)
	_set_hud_visible(true)
	if solved:
		var cb := sol_done
		sol_done = Callable()
		play_lines(data["final"]["solution"].get("solved_lines", []), func():
			if cb.is_valid():
				cb.call())
	else:
		sol_done = Callable()
		dialog_panel.visible = true
		_npc_menu()


# ================================================================ Vesper duvarı

## Oscar'ın odasındaki pano: bulunan Vesper ipuçları iğnelenir, ortadaki karta kırmızı iple bağlanır.
## Vesper duvarında bulunan ipucu sayısı (hiç yoksa pano sıradan bir bak gibi davranır).
func _wall_found() -> int:
	var n := 0
	for pin in data.get("vesper_wall", {}).get("pins", []):
		if clues.has(str(pin["clue"])):
			n += 1
	return n


func _open_vesper_wall() -> void:
	var w: Dictionary = data.get("vesper_wall", {})
	busy = true
	_set_hud_visible(false)
	if wall_panel != null:
		wall_panel.queue_free()
	wall_panel = Control.new()
	wall_panel.size = Vector2(VIEW_W, VIEW_H)
	wall_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(wall_panel)
	ui_root.move_child(wall_panel, 0)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.size = wall_panel.size
	wall_panel.add_child(bg)
	var tex := _art("ui/vesper_duvar")
	if tex:
		var img := TextureRect.new()
		img.texture = tex
		img.size = wall_panel.size
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wall_panel.add_child(img)
	var center := Vector2(VIEW_W / 2.0, 175.0)
	var strings := Control.new()
	strings.size = wall_panel.size
	strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall_panel.add_child(strings)
	var found := 0
	for pin in w.get("pins", []):
		var pos := Vector2(float(pin["x"]), float(pin["y"]))
		var cid := str(pin["clue"])
		if clues.has(cid):
			found += 1
			var line := Line2D.new()
			line.points = PackedVector2Array([pos, center])
			line.width = 2.0
			line.default_color = Color("#a3241a")
			strings.add_child(line)
			var it := _art("items/" + cid)
			var card := TextureButton.new()
			card.texture_normal = it
			card.ignore_texture_size = true
			card.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			card.size = Vector2(52, 52)
			card.position = pos - card.size / 2.0
			card.rotation_degrees = randf_range(-6.0, 6.0)
			card.pivot_offset = card.size / 2.0
			card.tooltip_text = str(data["clues"][cid].get("name", cid)) if data["clues"].has(cid) else cid
			var txt := str(pin["text"])
			card.pressed.connect(func():
				_sfx("click")
				play_lines([["Oscar", txt]], func(): dialog_panel.visible = false))
			wall_panel.add_child(card)
		else:
			var q := Label.new()
			q.text = "?"
			q.add_theme_font_size_override("font_size", 22)
			q.add_theme_color_override("font_color", Color(C_PALE, 0.55))
			q.size = Vector2(52, 52)
			q.position = pos - q.size / 2.0
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wall_panel.add_child(q)
	var vk := _art(str(w.get("center", "items/v_kart")))
	if vk:
		var vt := TextureRect.new()
		vt.texture = vk
		vt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vt.size = Vector2(60, 60)
		vt.position = center - vt.size / 2.0
		vt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wall_panel.add_child(vt)
	var close := _sol_button("Kapat", Color(0.85, 0.74, 0.52))
	close.position = Vector2(VIEW_W - 70, BAR_H + 6)
	close.pressed.connect(_close_vesper_wall)
	wall_panel.add_child(close)
	wall_panel.modulate.a = 0.0
	wall_panel.create_tween().tween_property(wall_panel, "modulate:a", 1.0, 0.3)
	var intro: Array = [["Oscar", "Vesper. " + str(found) + " / " + str((w.get("pins", []) as Array).size()) + " ipucu. Daha çok iğneye ihtiyacım var." if found < (w.get("pins", []) as Array).size() else "Hepsi aynı karta çıkıyor."]]
	play_lines(intro, func(): dialog_panel.visible = false)


func _close_vesper_wall() -> void:
	if wall_panel == null:
		return
	_sfx("click")
	var panel := wall_panel
	wall_panel = null
	_close_dialog()
	_set_hud_visible(true)
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(panel.queue_free)


## Final sonrası kısa sahne: yakut yeniden vitrinde (data final.epilogue).
func _epilogue() -> void:
	flags["vaka_kapandi"] = true
	_delete_save()
	var ep: Dictionary = data["final"].get("epilogue", {})
	if ep.is_empty():
		_win()
		return
	_close_dialog()
	if ep.has("scenes"):
		_epi_scene(ep["scenes"], 0)
		return
	var art := str(ep.get("art", ""))
	if _art(art) == null and ep.has("art_alt"):
		art = str(ep["art_alt"])
	_show_fullscreen(art, ep.get("lines", []), _win)


## Epilog sahneleri: final.epilogue.scenes = [{title, art, art_alt, if, actors, sfx, lines}].
## Her sahne kararıp açılır, önce "title" (zaman/yer) görünür, kişiler mekanın içinde durur.
## actors: {art, x, y, left, if, hidden}; "hidden" olan, satırdaki "show:<art>" etiketiyle yürüyerek gelir.
## V3 finali tek resim üstünde herkesin konuştuğu hızlı bir liste gibiydi (Berat 2026-12-31).
var epi_actors: Control
var epi_title: Label

func _epi_scene(scenes: Array, i: int) -> void:
	busy = true
	if i >= scenes.size():
		var tl := create_tween()
		tl.tween_property(fade_rect, "color:a", 1.0, 0.8)
		tl.tween_callback(func():
			_full_img_hide()
			if epi_actors:
				epi_actors.visible = false
			busy = false
			_win())
		tl.tween_property(fade_rect, "color:a", 0.0, 0.6)
		return
	var s: Dictionary = scenes[i]
	var next := func(): _epi_scene(scenes, i + 1)
	if s.has("if") and not _cond_ok(s["if"]):
		next.call()
		return
	if epi_actors == null:
		epi_actors = Control.new()
		epi_actors.size = Vector2(VIEW_W, VIEW_H)
		epi_actors.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(epi_actors)
		epi_title = Label.new()
		epi_title.size = Vector2(VIEW_W, 40)
		epi_title.position = Vector2(0, VIEW_H / 2.0 - 20)
		epi_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		epi_title.add_theme_font_size_override("font_size", 19)
		epi_title.add_theme_color_override("font_color", C_YELLOW)
		epi_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tf := _type_font()
		if tf:
			epi_title.add_theme_font_override("font", tf)
		fade_rect.add_child(epi_title)
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.7)
	tw.tween_callback(func():
		_close_dialog()
		busy = true
		var tex := _art(str(s.get("art", "")))
		if tex == null:
			tex = _art(str(s.get("art_alt", "")))
		if tex:
			_full_img_show(tex)
			full_img.modulate.a = 1.0
			ui_root.move_child(epi_actors, full_img.get_index() + 1)
		epi_actors.visible = tex != null
		for ch in epi_actors.get_children():
			epi_actors.remove_child(ch)
			ch.queue_free()
		if tex:
			var k := maxf(VIEW_W / float(tex.get_width()), VIEW_H / float(tex.get_height()))
			var off := (Vector2(VIEW_W, VIEW_H) - Vector2(tex.get_size()) * k) / 2.0
			for a in s.get("actors", []):
				var at := _art(str(a["art"]))
				if at == null or (a.has("if") and not _cond_ok(a["if"])):
					continue
				var tr := TextureRect.new()
				tr.name = str(a["art"])
				tr.texture = at
				tr.size = at.get_size()
				tr.scale = Vector2(k, k)
				tr.position = off + Vector2(float(a["x"]) * k - at.get_width() * k / 2.0, float(a.get("y", 157)) * k - at.get_height() * k)
				tr.flip_h = bool(a.get("left", false))
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tr.visible = not bool(a.get("hidden", false))
				epi_actors.add_child(tr)
		if s.has("sfx"):
			_sfx(str(s["sfx"]))
		epi_title.text = str(s.get("title", ""))
		epi_title.modulate.a = 0.0)
	if s.has("title"):
		tw.tween_property(epi_title, "modulate:a", 1.0, 0.5)
		tw.tween_interval(1.3)
		tw.tween_property(epi_title, "modulate:a", 0.0, 0.4)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.9)
	tw.tween_interval(0.5)
	tw.tween_callback(func(): play_lines(s.get("lines", []), next))


## Satır etiketi "show:<art>": epilog sahnesindeki gizli kişi yürüyerek yerine gelir.
func _epi_show(key: String) -> void:
	if epi_actors == null:
		return
	var n := epi_actors.get_node_or_null(NodePath(key)) as TextureRect
	if n == null or n.visible:
		return
	var x := n.position.x
	var side := 90.0 if x > VIEW_W / 2.0 else -90.0
	n.position.x = x + side
	n.modulate.a = 0.0
	n.visible = true
	var tw := n.create_tween()
	tw.tween_property(n, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(n, "position:x", x, 1.1)


## Tam ekran resim üstünde satırlar (diyalog kutusu resmin önünde). Bitince resim söner.
func _show_fullscreen(art: String, lines: Array, done: Callable) -> void:
	var tex := _art(art)
	if tex == null:
		play_lines(lines, done)
		return
	busy = true
	if full_img == null:
		full_img = TextureRect.new()
		full_img.size = Vector2(VIEW_W, VIEW_H)
		full_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		full_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		full_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Tıklama resimde takılmasın: diyalog ekranın her yerine tıklayınca ilerlesin.
		full_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(full_img)
	ui_root.move_child(full_img, 0)
	full_img.texture = tex
	full_img.visible = true
	full_img.modulate.a = 0.0
	_set_hud_visible(false)
	var tw := create_tween()
	tw.tween_property(full_img, "modulate:a", 1.0, 0.5)
	tw.tween_callback(func():
		play_lines(lines, func():
			_close_dialog()
			busy = true
			var t2 := create_tween()
			t2.tween_property(full_img, "modulate:a", 0.0, 0.5)
			t2.tween_callback(func():
				full_img.visible = false
				_set_hud_visible(true)
				busy = false
				if done.is_valid():
					done.call())))


func _full_img_show(tex: Texture2D) -> void:
	if full_img == null:
		full_img = TextureRect.new()
		full_img.size = Vector2(VIEW_W, VIEW_H)
		full_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		full_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		full_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		full_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(full_img)
	ui_root.move_child(full_img, 0)
	full_img.texture = tex
	full_img.visible = true
	full_img.modulate.a = 0.0
	_set_hud_visible(false)
	full_img.create_tween().tween_property(full_img, "modulate:a", 1.0, 0.5)


func _full_img_hide() -> void:
	if full_img == null:
		return
	full_img.visible = false
	_set_hud_visible(true)


## Bakılan şeyin resmi ekranın ortasında, konuşma kutusunun üstünde durur (satranç pozisyonu, fotoğraf).
## flip_at >= 0 ise o satıra gelince resim yatay dönüp kaybolur (ör. fotoğraf duvara çevrilir).
func _show_card(art: String, lines: Array, flip_at: int, done: Callable) -> void:
	var tex := _art(art)
	if tex == null:
		play_lines(lines, done)
		return
	if card_img == null:
		card_img = TextureRect.new()
		card_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(card_img)
		ui_root.move_child(card_img, dialog_panel.get_index())
	var tw_size := Vector2(tex.get_width(), tex.get_height())
	# Eşya ekranın ortasında, en uzun kenarı ~150 px (Berat: kova ekrandan taşıyordu). Büyük (576 px) çizimler
	# yumuşak küçülür, küçük piksel çizimler keskin kalır.
	var k := CARD_MAX / maxf(tw_size.x, tw_size.y)
	card_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if maxf(tw_size.x, tw_size.y) > CARD_MAX * 3.0 else CanvasItem.TEXTURE_FILTER_NEAREST
	card_img.texture = tex
	card_img.size = tw_size
	card_img.pivot_offset = tw_size / 2.0
	card_img.scale = Vector2(k, k)
	var center := Vector2(VIEW_W / 2.0, VIEW_H * 0.42)
	card_img.position = center - tw_size / 2.0
	card_img.visible = true
	card_img.modulate.a = 0.0
	# Eşyanın kendi hatlarında sarı parıltı (diyalog portreleri gibi): aynı çizim sarıya boyanıp
	# sekiz yöne kaydırılır, arkada kalır ve nefes alır.
	# Parıltı sadece eşya/kanıt alınınca; sadece bakılan resimler (satranç tahtası, masalar) parlamaz.
	var want_glow := card_glow_next
	card_glow_next = false
	if card_glow == null:
		card_glow = Control.new()
		card_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(card_glow)
		card_glow_inner = Control.new()
		card_glow_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_glow.add_child(card_glow_inner)
		var mat := _flat_color_material()
		for i in 8:
			var g := TextureRect.new()
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.stretch_mode = TextureRect.STRETCH_SCALE
			g.modulate = Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, 0.6)
			g.material = mat
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_glow_inner.add_child(g)
	ui_root.move_child(card_glow, card_img.get_index())
	# move_child, parıltı zaten resmin hemen arkasındaysa onu öne atar (her eşyada yer değiştiriyordu,
	# sarı kutu hatası); parıltı her zaman resmin arkasında kalsın.
	if card_glow.get_index() > card_img.get_index():
		ui_root.move_child(card_glow, card_img.get_index())
	card_glow.size = tw_size
	card_glow.pivot_offset = tw_size / 2.0
	card_glow.scale = Vector2(k, k)
	card_glow.position = card_img.position
	var dirs := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]
	var off := 2.5 / k   # ekranda ~2.5 px kalınlık
	for i in 8:
		var g: TextureRect = card_glow_inner.get_child(i)
		g.texture = tex
		g.texture_filter = card_img.texture_filter
		g.size = tw_size
		g.position = (dirs[i] as Vector2) * off
	card_glow.visible = want_glow
	card_glow.modulate.a = 0.0
	card_glow_inner.modulate.a = 1.0
	if card_glow_tw:
		card_glow_tw.kill()
	card_glow_tw = card_glow_inner.create_tween().set_loops()
	card_glow_tw.tween_property(card_glow_inner, "modulate:a", 0.35, 0.6).set_trans(Tween.TRANS_SINE)
	card_glow_tw.tween_property(card_glow_inner, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	busy = true
	var first: Array = lines if flip_at < 0 else lines.slice(0, flip_at)
	var rest: Array = [] if flip_at < 0 else lines.slice(flip_at)
	var tw := create_tween()
	tw.tween_property(card_img, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(card_glow, "modulate:a", 1.0, 0.3)
	tw.tween_callback(func():
		play_lines(first, func():
			if not rest.is_empty():
				_show_line(str(rest[0][0]), str(rest[0][1]), true)
				line_queue = _filter_lines(rest.slice(1))
				after_lines = done
			var t2 := create_tween()
			if flip_at >= 0:
				t2.tween_property(card_img, "scale:x", 0.0, 0.35)
				t2.parallel().tween_property(card_glow, "scale:x", 0.0, 0.35)
			else:
				t2.tween_property(card_img, "modulate:a", 0.0, 0.3)
			t2.parallel().tween_property(card_glow, "modulate:a", 0.0, 0.3)
			t2.tween_callback(func():
				card_img.visible = false
				card_glow.visible = false
				if card_glow_tw:
					card_glow_tw.kill()
				if rest.is_empty() and done.is_valid():
					done.call())))


## Köpek seçimi: her köpek bir satır; solda resmi, sağda adı ve özellikleri 1-5 yeşil kutularla.
## Satıra tıklanınca o seçeneğin eylemi çalışır (yarış ve sonuç).
func _open_dog_pick(chs: Array, done: Callable) -> void:
	var dogs: Dictionary = {}
	for dg in (data.get("race", {}) as Dictionary).get("dogs", []):
		dogs[str(dg["id"])] = dg
	dialog_panel.visible = false
	_hide_big_portraits()
	var layer := _puzzle_layer()
	var row_h := 74.0
	var pw := 400.0
	var ph := 46.0 + row_h * chs.size()
	var box := _puzzle_box(layer, pw, ph)
	_puzzle_label(box, Vector2(14, 8), str((data.get("race", {}) as Dictionary).get("pick_title", "Hangi köpeğe oynuyorsun?")), 15, C_YELLOW)
	var green := Color("#5fa84a")
	var empty := Color("#3a3026")
	for i in chs.size():
		var c: Dictionary = chs[i]
		var dg: Dictionary = dogs.get(str(c["race"]), {})
		var y := 38.0 + i * row_h
		var row := _child_rect(box, Vector2(10, y), Vector2(pw - 20, row_h - 6), Color("#2a2018"))
		# Fotoğraf: krem çerçeve içinde iki kat büyük, piksel keskin.
		_child_rect(row, Vector2(6, 6), Vector2(62, 56), Color("#efe6cf"))
		_child_rect(row, Vector2(9, 9), Vector2(56, 50), Color("#b88f5a"))
		# Seçim panelinde büyük portre (ui/dog_<id>_foto), yoksa pistteki küçük çizim.
		var tex := _art("ui/dog_" + str(c["race"]) + "_foto")
		if tex == null:
			tex = _art("ui/dog_" + str(c["race"]))
		if tex:
			var t := _child_tex(row, Vector2(9, 9), tex)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if tex.get_width() > 168 else CanvasItem.TEXTURE_FILTER_NEAREST
			t.size = Vector2(56, 50)
		_puzzle_label(row, Vector2(80, 4), str(dg.get("name", c["text"])), 14, C_YELLOW)
		var st: Dictionary = dg.get("stats", {})
		var sy := 26.0
		for key in st.keys():
			_puzzle_label(row, Vector2(80, sy - 4), str(key), 10, C_PALE)
			for b in 5:
				var on := b < int(st[key])
				_child_rect(row, Vector2(176 + b * 14, sy), Vector2(11, 9), Color("#1a120c"))
				_child_rect(row, Vector2(177 + b * 14, sy + 1), Vector2(9, 7), green if on else empty)
			sy += 13.0
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = Vector2.ZERO
		btn.size = row.size
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(btn)
		btn.mouse_entered.connect(func(): row.color = Color("#3d2e20"))
		btn.mouse_exited.connect(func(): row.color = Color("#2a2018"))
		btn.pressed.connect(func():
			_sfx("click")
			layer.queue_free()
			dialog_panel.visible = true
			used_item = ""
			_run_action(c, done))


## Küçük köpek yarışı: data "race" = {title, dogs:[{id, name, stats:{Hız,Güç,Dayanıklılık}, pace:[4 hız]}]}.
## Sonuç pace değerlerinden çıkar (hikayede sabit); oyuncunun seçtiği köpeğin adı sarı yazılır.
func _show_race(pick: String, done: Callable) -> void:
	var rd: Dictionary = data.get("race", {})
	var dogs: Array = rd.get("dogs", [])
	if dogs.is_empty():
		done.call()
		return
	busy = true
	_sfx("yaris")
	var layer := Control.new()
	layer.size = Vector2(VIEW_W, VIEW_H)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(layer)
	_child_rect(layer, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color(0, 0, 0, 0.7))
	var pw := 460.0
	var lane_h := 44.0
	var ph := 70.0 + lane_h * dogs.size()
	var p0 := Vector2((VIEW_W - pw) / 2.0, (VIEW_H - ph) / 2.0)
	_child_rect(layer, p0 - Vector2(2, 2), Vector2(pw + 4, ph + 4), C_YELLOW)
	var panel := _child_rect(layer, p0, Vector2(pw, ph), C_DARK)
	var mk_label := func(parent: Node, pos: Vector2, text: String, size: int, col: Color) -> Label:
		var lb := Label.new()
		lb.text = text
		lb.position = pos
		lb.add_theme_font_size_override("font_size", size)
		lb.add_theme_color_override("font_color", col)
		var f := _ui_font()
		if f:
			lb.add_theme_font_override("font", f)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(lb)
		return lb
	mk_label.call(panel, Vector2(12, 8), str(rd.get("title", "Koşu")), 14, C_YELLOW)
	var track_x := 170.0
	var track_w := pw - track_x - 30.0
	var icons: Array = []
	var base_y: Array = []
	var totals: Array = []
	for i in dogs.size():
		var dg: Dictionary = dogs[i]
		var y := 36.0 + i * lane_h
		var name_col := C_YELLOW if str(dg["id"]) == pick else C_PALE
		mk_label.call(panel, Vector2(12, y), str(dg["name"]), 12, name_col)
		var st: Dictionary = dg.get("stats", {})
		var sy := y + 17.0
		for key in st.keys():
			mk_label.call(panel, Vector2(12, sy - 3), str(key), 8, C_LIGHT)
			for b in 5:
				_child_rect(panel, Vector2(86 + b * 9, sy), Vector2(7, 5), C_YELLOW if b < int(st[key]) else C_BROWN)
			sy += 8.0
		_child_rect(panel, Vector2(track_x, y), Vector2(track_w + 20, lane_h - 4), Color("#b88f5a"))
		_child_rect(panel, Vector2(track_x, y + lane_h - 5), Vector2(track_w + 20, 1), C_PALE)
		var tex := _art("ui/dog_" + str(dg["id"]))
		var icon: Control
		if tex:
			icon = _child_tex(panel, Vector2(track_x, y + lane_h - 8 - tex.get_height()), tex)
		else:
			icon = _child_rect(panel, Vector2(track_x, y + 14), Vector2(20, 12), C_PALE)
		icons.append(icon)
		base_y.append(icon.position.y)
		var pace: Array = dg.get("pace", [1, 1, 1, 1])
		var tot := 0.0
		for v in pace:
			tot += float(v)
		totals.append(tot)
	_child_rect(panel, Vector2(track_x + track_w + 6, 36), Vector2(2, lane_h * dogs.size() - 4), C_PALE)
	var best: float = totals.max()
	var status: Label = mk_label.call(panel, Vector2(12, ph - 22), "Koşu başlıyor...", 11, C_PALE)
	var step := func(t: float) -> void:
		for i in dogs.size():
			var pace: Array = (dogs[i] as Dictionary).get("pace", [1, 1, 1, 1])
			var seg := t * pace.size()
			var dist := 0.0
			for k in pace.size():
				dist += float(pace[k]) * clampf(seg - k, 0.0, 1.0)
			var ic: Control = icons[i]
			ic.position.x = track_x + track_w * dist / best
			ic.position.y = float(base_y[i]) - absf(sin(t * 60.0 + i * 1.3)) * 2.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		status.text = ""
		_sfx("kopek"))
	tw.tween_method(step, 0.0, 1.0, 6.0)
	tw.tween_callback(func():
		var order: Array = range(dogs.size())
		order.sort_custom(func(a, b): return totals[a] > totals[b])
		var txt := ""
		for r in order.size():
			txt += str(r + 1) + ". " + str((dogs[order[r]] as Dictionary)["name"]) + "   "
		status.text = txt)
	tw.tween_interval(2.2)
	tw.tween_property(layer, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		layer.queue_free()
		done.call())


func _win() -> void:
	_sfx("solve")
	var fin: Dictionary = data["final"]
	var base: int = int(fin.get("reward", 900))
	var cut_show := wrong_shows * 25
	var cut_press := wrong_press * 50
	var cut_acc := wrong_accuse * 150
	var total_clues: int = data["clues"].size() - (1 if fin.has("reveal_item") else 0)
	var bonus := 0
	if clues.size() >= total_clues:
		bonus = 100
	var read_bonus := right_reads * 25
	var pay := maxi(150, base - cut_show - cut_acc - cut_press + bonus + read_bonus)
	if fin.has("fixed_pay"):
		pay = int(fin["fixed_pay"])
	# "pay_override": [{"when": [şart], "pay": n, "text": "..."}]: önceki vakadaki bir seçim ödemeyi değiştirir (V3 Ruby).
	var pay_text := str(fin.get("pay_text", ""))
	for po in fin.get("pay_override", []):
		if _cond_ok(po.get("when", [])):
			pay = int(po.get("pay", pay))
			pay_text = str(po.get("text", pay_text))
			break
	debt -= pay
	_update_debt()
	_save_progress()
	if fin.has("carry_flags"):
		_save_story(fin["carry_flags"])
	_clear_choices()
	_close_dialog()
	busy = true
	var rows: Array = [["Kanıt", "%d / %d" % [mini(clues.size(), total_clues), total_clues]]]
	if right_reads > 0:
		rows.append(["Doğru okunan ifade", str(right_reads)])
	if wrong_shows + wrong_press + wrong_accuse > 0:
		rows.append(["Hata", str(wrong_shows + wrong_press + wrong_accuse)])
	if pay_text == "":
		rows.append(["Ödeme", "$" + str(pay)])
	rows.append(["Kalan borç", "$" + str(debt)])
	_show_case_end(rows, pay_text)


## Vaka sonu: kapak, sayarak dolan %100, kısa rapor ve iki düğme (sonraki vaka / tekrar oyna).
var end_panel: Control

func _show_case_end(rows: Array, note: String) -> void:
	var layer := _puzzle_layer(1.0)
	end_panel = layer
	layer.modulate.a = 0.0
	var tf := _title_font()
	var cov := _art("ui/case%d_cover" % case_no)
	if cov:
		var img := TextureRect.new()
		img.texture = cov
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.size = Vector2(VIEW_W, VIEW_H)
		img.modulate = Color(0.42, 0.38, 0.34)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(img)
	var iris := _iris(layer)
	iris.set_shader_parameter("center", Vector2(VIEW_W / 2.0, 128))
	iris.set_shader_parameter("radius", 60.0)
	iris.set_shader_parameter("soft", 330.0)
	iris.set_shader_parameter("dark", 0.94)
	var put := func(y: float, h: float, text: String, size: int, col: Color) -> Label:
		var lb := _puzzle_label(layer, Vector2(0, y), text, size, col, VIEW_W)
		lb.size = Vector2(VIEW_W, h)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_color_override("font_outline_color", C_BLACK)
		lb.add_theme_constant_override("outline_size", 6)
		if tf and size > 12:
			lb.add_theme_font_override("font", tf)
		return lb
	put.call(26.0, 20.0, str(data.get("case_name", "")).replace("i", "İ").to_upper(), 15, C_PALE)
	var big: Label = put.call(52.0, 70.0, "%0", 58, C_YELLOW)
	put.call(120.0, 20.0, "VAKA TAMAMLANDI", 17, C_PALE)
	var y := 152.0
	for r in rows:
		var l: Label = _puzzle_label(layer, Vector2(VIEW_W / 2.0 - 130, y), str(r[0]), 11, C_LIGHT, 170)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var v: Label = _puzzle_label(layer, Vector2(VIEW_W / 2.0 + 30, y), str(r[1]), 11, C_PALE, 100)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		y += 17.0
	if note != "":
		put.call(y + 2.0, 30.0, note, 10, C_LIGHT)
	var nx := -1
	for i in CASES.size():
		if int(CASES[i]["no"]) == case_no + 1 and bool(CASES[i]["open"]):
			nx = i
	var bw := 236.0
	var by := VIEW_H - 86.0
	var again := func():
		Engine.set_meta("case_no", case_no)
		Engine.set_meta("autostart", true)
		get_tree().reload_current_scene()
	if nx >= 0:
		_end_button(layer, Vector2(VIEW_W / 2.0 + 8, by), bw, "SONRAKİ VAKA", str(CASES[nx]["title"]), true, func():
			Engine.set_meta("case_no", case_no + 1)
			Engine.set_meta("autostart", true)
			get_tree().reload_current_scene())
		_end_button(layer, Vector2(VIEW_W / 2.0 - 8 - bw, by), bw, "TEKRAR OYNA", "Vakaya baştan başla", false, again)
	else:
		_end_button(layer, Vector2(VIEW_W / 2.0 - bw / 2.0, by), bw, "TEKRAR OYNA", "Vakaya baştan başla", true, again)
	var menu := Button.new()
	menu.text = "Vaka seçimi"
	menu.flat = true
	menu.focus_mode = Control.FOCUS_NONE
	menu.add_theme_font_size_override("font_size", 10)
	menu.add_theme_color_override("font_color", C_LIGHT)
	menu.add_theme_color_override("font_hover_color", C_YELLOW)
	menu.size = Vector2(120, 20)
	menu.position = Vector2(VIEW_W / 2.0 - 60, VIEW_H - 36)
	menu.pressed.connect(func():
		Engine.set_meta("open_cases", true)
		get_tree().reload_current_scene())
	layer.add_child(menu)
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.7)
	tw.tween_method(func(v: float): big.text = "%" + str(int(v)), 0.0, 100.0, 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _sfx("raptiye"))


func _end_button(parent: Control, pos: Vector2, w: float, title: String, sub: String, main: bool, cb: Callable) -> void:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(w, 40)
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.95, 0.89, 0.7, 0.95) if main else Color(0.1, 0.07, 0.05, 0.85)
	st.border_color = Color(0.95, 0.89, 0.7)
	st.set_border_width_all(1)
	var hv := st.duplicate() as StyleBoxFlat
	hv.bg_color = C_YELLOW if main else Color(0.28, 0.2, 0.12, 0.95)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	parent.add_child(b)
	var col := C_BLACK if main else C_PALE
	var t := _puzzle_label(b, Vector2(0, 3), title, 15, col, w)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tf := _title_font()
	if tf:
		t.add_theme_font_override("font", tf)
	var s2 := _puzzle_label(b, Vector2(0, 23), sub, 10, Color(col, 0.75), w)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l in [t, s2]:
		(l as Label).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.mouse_entered.connect(func(): _sfx("blip"))
	b.pressed.connect(func():
		_sfx("click")
		cb.call())


func _add_stay_choice() -> void:
	_add_choice(str(data["final"].get("stay_label", "Etrafta dolaş")), func():
		_close_dialog()
		summoned = ""
		# Vaka verisi "stay_room": [oda, x]; yoksa ya da oda bu vakada yoksa FCD'ye dönülür.
		var stay: Array = data["final"].get("stay_room", ["fcd", 160])
		var sr: String = str(stay[0])
		if not (data["rooms"] as Dictionary).has(sr):
			sr = "fcd" if (data["rooms"] as Dictionary).has("fcd") else str(data["start_room"])
		go_room(sr, float(stay[1])))


# ================================================================ küçük yardımcılar

func toggle_eye() -> void:
	if busy:
		return
	if eye_on:
		eye_on = false
	elif eye_uses > 0:
		eye_on = true
		eye_uses -= 1
		eye_time = EYE_TIME
		_sfx("eye")
	else:
		show_msg("Oscar'ın Gözü bu mekanda yoruldu.")
		return
	_refresh_visibility()
	_update_eye_button()


func _update_eye_timer(delta: float) -> void:
	if eye_bar == null:
		return
	eye_bar.visible = eye_on
	if not eye_on:
		return
	if not (busy or paused):
		eye_time -= delta
	var w := 300.0 * clampf(eye_time / EYE_TIME, 0.0, 1.0)
	eye_bar.size.x = w
	eye_bar.position.x = VIEW_W / 2.0 - w / 2.0
	if eye_time <= 0.0:
		eye_on = false
		_refresh_visibility()
		_update_eye_button()


func _eye_warning() -> void:
	_sfx("wrong")
	show_msg("Oscar'ın Gözü açıkken konuşamazsın. Kapatmak için Q.")


func _update_eye_button() -> void:
	if eye_button:
		var has_icon := eye_button.icon != null
		eye_button.text = ("" if has_icon else ("Gözü kapat " if eye_on else "Göz ")) + _key_name("eye") + "  " + str(eye_uses)
		eye_button.modulate = Color(1.4, 1.3, 0.9) if eye_on else Color(1, 1, 1)
		eye_button.tooltip_text = "Oscar'ın Gözü (" + str(eye_uses) + " hak)"


## Alttaki banttaki sade HUD düğmesi: simge (art/ui/...) + küçük tuş ipucu. Simge yoksa kısa yazı.
func _hud_button(icon_key: String, fallback: String, key_hint: String) -> Button:
	var b := Button.new()
	var tex: Texture2D = _art(icon_key) if icon_key != "" else null
	b.icon = tex
	b.expand_icon = false
	b.text = (key_hint if tex else fallback + " " + key_hint)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_color_override("font_color", C_LIGHT)
	b.add_theme_color_override("font_hover_color", C_YELLOW)
	b.add_theme_constant_override("h_separation", 2)
	b.add_theme_constant_override("icon_max_width", 16)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var flat := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, flat)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, BAR_H - 4)
	b.size = Vector2(0, BAR_H - 4)
	return b


func _update_debt() -> void:
	debt_label.text = "Borç: $" + str(debt)


func show_msg(t: String) -> void:
	_rich_set(msg_label, t, 15, HORIZONTAL_ALIGNMENT_CENTER)
	msg_label.modulate.a = 1.0
	if msg_tween:
		msg_tween.kill()
	msg_tween = create_tween()
	msg_tween.tween_interval(2.0)
	msg_tween.tween_property(msg_label, "modulate:a", 0.0, 0.8)


# ================================================================ ayarlar ve duraklatma

func _overlay(title_text: String) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.015, 0.01, 0.78)
	bg.size = Vector2(VIEW_W, VIEW_H)
	bg.visible = false
	ui_root.add_child(bg)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(240, 0)
	panel.position = Vector2(VIEW_W / 2.0 - 120, 80)
	bg.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var t := Label.new()
	t.text = title_text
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", C_YELLOW)
	t.add_theme_font_size_override("font_size", 18)
	box.add_child(t)
	return [bg, box]


func _menu_btn(box: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	if text.ends_with(" [Esc]"):
		b.text = text.trim_suffix(" [Esc]")
		_keycap_button(b, "esc")
	b.pressed.connect(func():
		_sfx("click")
		cb.call())
	box.add_child(b)


var pause_info: Control


## Duraklatma: oyun arkada kararır, solda büyük menü, sağ altta vaka kartı (mekan, saat, ilerleme, hedef).
func _build_pause() -> void:
	pause_panel = Control.new()
	pause_panel.size = Vector2(VIEW_W, VIEW_H)
	pause_panel.visible = false
	ui_root.add_child(pause_panel)
	var g := Gradient.new()
	g.set_color(0, Color(C_BLACK, 0.94))
	g.set_color(1, Color(C_BLACK, 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.size = Vector2(VIEW_W, VIEW_H)
	pause_panel.add_child(shade)
	var head := Label.new()
	head.text = "DURAKLATILDI"
	head.position = Vector2(26, 16)
	var tf := _title_font()
	if tf:
		head.add_theme_font_override("font", tf)
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", C_YELLOW)
	pause_panel.add_child(head)
	_child_rect(pause_panel, Vector2(28, 46), Vector2(150, 2), C_YELLOW)
	var box := VBoxContainer.new()
	box.position = Vector2(22, 66)
	box.add_theme_constant_override("separation", 6)
	pause_panel.add_child(box)
	_menu_item(box, "Devam et", true, close_pause)
	_menu_item(box, "Kaydet / Yükle", false, open_slots)
	_menu_item(box, "Ayarlar", false, open_settings)
	_menu_item(box, "Kontroller", false, open_controls)
	_menu_item(box, "Ana menüye dön", false, func(): get_tree().reload_current_scene())
	_menu_item(box, "Oyundan çık", false, func(): get_tree().quit())
	pause_info = Control.new()
	pause_info.position = Vector2(VIEW_W - 262, VIEW_H - 132)
	pause_info.size = Vector2(246, 116)
	pause_panel.add_child(pause_info)


func _refresh_pause_info() -> void:
	for c in pause_info.get_children():
		c.queue_free()
	var w := pause_info.size.x
	var h := pause_info.size.y
	var card := _child_rect(pause_info, Vector2.ZERO, Vector2(w, h), Color("#3a2a1c"))
	var inner := _child_rect(card, Vector2(1, 1), Vector2(w - 2, h - 2), Color(0.07, 0.05, 0.035, 0.95))
	var cov := _art("ui/case%d_cover" % case_no)
	if cov:
		_child_rect(inner, Vector2(7, 7), Vector2(82, 48), Color("#efe6cf"))
		var t := _child_tex(inner, Vector2(8, 8), cov)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		t.size = Vector2(80, 46)
	var cname := str(data.get("case_name", "Vaka %d" % case_no))
	_puzzle_label(inner, Vector2(98, 4), cname.substr(0, cname.find(":")) if cname.find(":") != -1 else "", 8, C_LIGHT)
	_puzzle_label(inner, Vector2(98, 14), (cname.substr(cname.find(":") + 1).strip_edges() if cname.find(":") != -1 else cname).to_upper(), 13, C_YELLOW)
	var where := str(data["rooms"].get(room_id, {}).get("name", "")) if room_id != "" else ""
	var dn := str(DAY_NAMES.get(day_time, ""))
	_puzzle_label(inner, Vector2(98, 33), where + ("  ·  " + dn if dn != "" and where != "" else dn), 9, C_PALE)
	var total := (data.get("clues", {}) as Dictionary).size() + (data.get("deductions", []) as Array).size()
	var pct := clampi(int(round(100.0 * (clues.size() + deductions.size()) / max(total, 1))), 0, 99)
	var pl := _puzzle_label(inner, Vector2(w - 70, 2), "%%%d" % pct, 16, C_YELLOW)
	pl.size = Vector2(62, 20)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var step := _goal_text()
	if step != "":
		_child_rect(inner, Vector2(7, 61), Vector2(w - 16, 1), C_BROWN)
		_puzzle_label(inner, Vector2(8, 64), "HEDEF", 8, C_LIGHT)
		var gl := _puzzle_label(inner, Vector2(8, 74), step, 9, C_PALE, w - 18)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_settings() -> void:
	var o := _overlay("AYARLAR")
	settings_panel = o[0]
	var outer: VBoxContainer = o[1]
	var panel := outer.get_parent() as PanelContainer
	panel.custom_minimum_size = Vector2(584, 0)
	panel.position = Vector2(VIEW_W / 2.0 - 292, 36)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.045, 0.035, 0.97)
	psb.border_color = C_BROWN
	psb.set_border_width_all(1)
	psb.border_width_top = 2
	psb.border_color = C_BROWN
	psb.set_corner_radius_all(2)
	psb.content_margin_left = 18
	psb.content_margin_right = 18
	psb.content_margin_top = 12
	psb.content_margin_bottom = 12
	psb.shadow_color = Color(0, 0, 0, 0.6)
	psb.shadow_size = 6
	panel.add_theme_stylebox_override("panel", psb)
	outer.add_theme_constant_override("separation", 3)
	var title := outer.get_child(0) as Label
	var tf := _title_font()
	if tf:
		title.add_theme_font_override("font", tf)
	title.add_theme_font_size_override("font_size", 16)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	outer.add_child(cols)
	var lcol := VBoxContainer.new()
	var rcol := VBoxContainer.new()
	for c in [lcol, rcol]:
		c.custom_minimum_size = Vector2(262, 0)
		c.add_theme_constant_override("separation", 3)
		cols.add_child(c)
	_settings_header(lcol, "SES")
	_add_slider(lcol, "Müzik", "music")
	_add_slider(lcol, "Efektler", "sfx")
	_settings_header(lcol, "OYUN")
	_add_choice_row(lcol, "Yazı hızı", "text_speed", func() -> Array: return [[0, "Yavaş"], [1, "Normal"], [2, "Hızlı"], [3, "Anında"]])
	_settings_header(lcol, "KONTROLLER")
	var kb := _settings_value_btn(_settings_row(lcol, "Tuşlar"))
	kb.text = "Değiştir  ›"
	kb.pressed.connect(open_controls)
	_settings_header(rcol, "GÖRÜNTÜ")
	_add_choice_row(rcol, "Ekran", "fullscreen", func() -> Array: return [[true, "Tam ekran"], [false, "Pencere"]])
	_add_choice_row(rcol, "Pencere boyutu", "window_w", _window_choices)
	_add_choice_row(rcol, "Ölçek", "fill", func() -> Array: return [[false, "Net pikseller"], [true, "Ekranı doldur"]])
	_add_slider(rcol, "Parlaklık", "brightness")
	_settings_header(rcol, "PERFORMANS")
	_add_choice_row(rcol, "Kare hızı sınırı", "max_fps", func() -> Array: return [[0, "Yok"], [30, "30"], [60, "60"], [120, "120"], [144, "144"]])
	_add_toggle(rcol, "V-Sync", "vsync")
	_add_choice_row(rcol, "Efekt kalitesi", "atmosphere", func() -> Array: return [[true, "Yüksek"], [false, "Düşük"]])
	_add_toggle(rcol, "FPS göster", "show_fps")
	if _embedded():
		var note := Label.new()
		note.text = "Oyun Godot'un içinde açık. Tam ekran ve pencere boyutu burada çalışmaz."
		note.add_theme_font_size_override("font_size", 8)
		note.add_theme_color_override("font_color", C_YELLOW)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		outer.add_child(note)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	outer.add_child(gap)
	_menu_btn(outer, "Geri [Esc]", _close_settings)


## Ayarlar başlığı: küçük sarı harfler, sağa uzanan ince çizgi.
func _settings_header(box: Control, text: String) -> void:
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 4)
	box.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	box.add_child(hb)
	var h := Label.new()
	h.text = text
	h.add_theme_font_size_override("font_size", 8)
	h.add_theme_color_override("font_color", C_YELLOW)
	hb.add_child(h)
	var ln := ColorRect.new()
	ln.color = Color(C_BROWN, 0.8)
	ln.custom_minimum_size = Vector2(0, 1)
	ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ln)


## Bir ayar satırı: solda ad, sağda kontrol. Sağdaki kutuyu döndürür.
func _settings_row(box: Control, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 18)
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var lb := Label.new()
	lb.text = label_text
	lb.custom_minimum_size = Vector2(84, 0)
	lb.add_theme_font_size_override("font_size", 10)
	lb.add_theme_color_override("font_color", C_PALE)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lb)
	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	return right


## Satırın sağındaki düz yazı düğmesi (yazı hızı, tuşlar): kutusuz, üstüne gelince sarı.
func _settings_value_btn(parent: Control) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", C_PALE)
	b.add_theme_color_override("font_hover_color", C_YELLOW)
	b.add_theme_color_override("font_pressed_color", C_YELLOW)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	parent.add_child(b)
	return b


var settings_paint: Array = []      # ayar düğmelerinin yazısını tazeleyenler (F11 ile de değişebilir)
var fps_label: Label


## Seçenekli ayar: tıklayınca sıradakine geçer. opts() -> [[değer, yazı], ...]
func _add_choice_row(box: Control, label_text: String, key: String, opts: Callable) -> void:
	var b := _settings_value_btn(_settings_row(box, label_text))
	var find := func(list: Array) -> int:
		for i in list.size():
			if list[i][0] == settings[key]:
				return i
		return 0
	var paint := func() -> void:
		var list: Array = opts.call()
		b.text = "‹  " + str(list[find.call(list)][1]) + "  ›"
	paint.call()
	settings_paint.append(paint)
	b.pressed.connect(func():
		var list: Array = opts.call()
		settings[key] = list[(int(find.call(list)) + 1) % list.size()][0]
		_sfx("click")
		_apply_settings()
		_save_settings())


## Oyun Godot editörünün içindeki sekmede mi çalışıyor (pencere ayarları orada geçmez).
func _embedded() -> bool:
	return Engine.has_method("is_embedded_in_editor") and bool(Engine.call("is_embedded_in_editor"))


## Ekrana gerçekten sığan pencere boyları (görev çubuğu ve başlık çubuğu dahil), büyükten küçüğe.
## Pencere tam ekranla aynı boyda olamaz: 1080p ekranda "pencere" de ekranı kaplıyordu.
func _window_sizes() -> Array:
	var use := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var out: Array = []
	for w in [3200, 2560, 1920, 1600, 1280, 960, 640]:
		# "Net pikseller" açıkken ara boylarda siyah çerçeve kalır, sadece tam katlar.
		if not bool(settings["fill"]) and w % int(VIEW_W) != 0:
			continue
		if w < use.x and w * 9 / 16 + 36 < use.y:
			out.append(w)
	if out.is_empty():
		out.append(640)
	return out


func _window_choices() -> Array:
	var sizes := _window_sizes()
	var out: Array = [[0, "Otomatik (%d x %d)" % [sizes[0], sizes[0] * 9 / 16]]]
	for w in sizes:
		out.append([w, "%d x %d" % [w, w * 9 / 16]])
	return out


## Açık / kapalı anahtarı: küçük kutu, açıkken sarı dolu.
func _add_toggle(box: Control, label_text: String, key: String) -> void:
	var b := _settings_value_btn(_settings_row(box, label_text))
	var paint := func() -> void:
		var on := bool(settings[key])
		b.text = "AÇIK" if on else "KAPALI"
		b.add_theme_color_override("font_color", C_YELLOW if on else C_LIGHT)
	paint.call()
	b.pressed.connect(func():
		settings[key] = not bool(settings[key])
		paint.call()
		_sfx("click")
		_apply_settings()
		_save_settings())


## İnce kaydırıcı: koyu ray, dolu kısım sarı, küçük kare tutamaç; sağda yüzde.
func _add_slider(box: Control, label_text: String, key: String) -> void:
	var right := _settings_row(box, label_text)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(settings[key])
	sl.custom_minimum_size = Vector2(126, 12)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.11, 0.08)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(C_YELLOW, 0.85)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var gi := Image.create(6, 10, false, Image.FORMAT_RGBA8)
	gi.fill(C_PALE)
	var gt := ImageTexture.create_from_image(gi)
	sl.add_theme_icon_override("grabber", gt)
	sl.add_theme_icon_override("grabber_highlight", gt)
	right.add_child(sl)
	var val := Label.new()
	val.custom_minimum_size = Vector2(26, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 9)
	val.add_theme_color_override("font_color", C_LIGHT)
	val.text = str(int(round(sl.value * 100)))
	right.add_child(val)
	sl.value_changed.connect(func(v: float):
		settings[key] = v
		val.text = str(int(round(v * 100)))
		_apply_settings()
		if key == "sfx":
			_sfx("blip"))
	sl.drag_ended.connect(func(_changed: bool): _save_settings())


func open_pause() -> void:
	if in_menu or paused:
		return
	paused = true
	busy_before_pause = busy
	busy = true
	target_x = -1.0
	pending_action = Callable()
	_refresh_pause_info()
	pause_panel.visible = true


func close_pause() -> void:
	paused = false
	pause_panel.visible = false
	busy = busy_before_pause


func open_settings() -> void:
	_sfx("click")
	settings_panel.visible = true
	ui_root.move_child(settings_panel, ui_root.get_child_count() - 1)


func _close_settings() -> void:
	settings_panel.visible = false
	_save_settings()


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k in settings.keys():
			settings[k] = cf.get_value("settings", k, settings[k])
		for k in DEFAULT_KEYS.keys():
			keys[k] = int(cf.get_value("keys", k, DEFAULT_KEYS[k]))
	_apply_settings()
	_refresh_controls()


func _save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings.keys():
		cf.set_value("settings", k, settings[k])
	for k in keys.keys():
		cf.set_value("keys", k, keys[k])
	cf.save(SETTINGS_PATH)


func _apply_settings() -> void:
	for pair in [["Music", "music"], ["SFX", "sfx"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx == -1:
			continue
		var v: float = float(settings[pair[1]])
		if pair[1] == "music":
			v = v * v   # müzik kulağa daha yumuşak azalsın: %25 ayar = %6 ses
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))
	if atmo_dust:
		atmo_dust.visible = bool(settings["atmosphere"])
	if bright_add:
		var b: float = float(settings["brightness"])
		var up: float = maxf(0.0, b - 0.5) * 0.36
		bright_add.color = Color(up, up * 0.94, up * 0.82, 1.0)
		bright_add.visible = up > 0.001
		bright_dark.color = Color(0, 0, 0, maxf(0.0, 0.5 - b) * 1.1)
		bright_dark.visible = b < 0.499
	Engine.max_fps = int(settings["max_fps"])
	get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if bool(settings["fill"]) else Window.CONTENT_SCALE_STRETCH_INTEGER
	_apply_window()
	_show_fps(bool(settings["show_fps"]))
	for r in get_tree().get_nodes_in_group("yagmur"):
		_rain_quality(r)
	for p in settings_paint:
		p.call()


func _apply_window() -> void:
	if _embedded():
		return
	var vs := DisplayServer.VSYNC_ENABLED if bool(settings["vsync"]) else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != vs:
		DisplayServer.window_set_vsync_mode(vs)
	if bool(settings["fullscreen"]):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		Engine.set_meta("pencere", "")
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		Engine.set_meta("pencere", "")
	# Aynı boydaysa dokunma: oyuncunun taşıdığı pencere, sahne yeniden yüklenince de yerinde kalsın.
	var sizes := _window_sizes()
	var w: int = int(settings["window_w"]) if sizes.has(int(settings["window_w"])) else int(sizes[0])
	if str(Engine.get_meta("pencere", "")) == str(w):
		return
	Engine.set_meta("pencere", str(w))
	var sz := Vector2i(w, w * 9 / 16)
	var use := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(sz)
	DisplayServer.window_set_position(use.position + Vector2i((use.size.x - sz.x) / 2, maxi(32, (use.size.y - sz.y) / 2)))


func _show_fps(on: bool) -> void:
	if fps_label == null:
		if not on:
			return
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		fps_label = Label.new()
		fps_label.position = Vector2(6, VIEW_H - 16)
		fps_label.add_theme_font_size_override("font_size", 8)
		fps_label.add_theme_color_override("font_color", C_LIGHT)
		fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(fps_label)
		var tm := Timer.new()
		tm.wait_time = 0.5
		tm.autostart = true
		tm.process_mode = Node.PROCESS_MODE_ALWAYS
		tm.timeout.connect(func(): fps_label.text = "%d FPS" % Engine.get_frames_per_second())
		layer.add_child(tm)
	fps_label.visible = on


## Efekt kalitesi düşükken yağmur damlaları üçte bire iner (toz da kapanır).
func _rain_quality(r: CPUParticles2D) -> void:
	if not r.has_meta("tam"):
		r.set_meta("tam", r.amount)
		r.add_to_group("yagmur")
	var n: int = int(r.get_meta("tam")) if bool(settings["atmosphere"]) else int(r.get_meta("tam")) / 3
	if r.amount != n:
		r.amount = n


# ================================================================ eşya inceleme

## İpucunu büyük gösterir: önünü / arkasını çevir, parlayan noktalara tıklayıp detay bul.
## Çizim: art/items/<id>.png (ön) ve art/items/<id>_back.png (arka), 96x96 (tools/pixelize.py bu boyutta üretir).
func _build_inspect() -> void:
	inspect_panel = ColorRect.new()
	(inspect_panel as ColorRect).color = Color(0.02, 0.015, 0.01, 0.85)
	inspect_panel.size = Vector2(VIEW_W, VIEW_H)
	inspect_panel.visible = false
	ui_root.add_child(inspect_panel)
	var panel := PanelContainer.new()
	panel.position = Vector2(48, 44)
	panel.custom_minimum_size = Vector2(VIEW_W - 96, 0)
	inspect_panel.add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	panel.add_child(hb)

	var frame := PanelContainer.new()
	var fstyle := StyleBoxFlat.new()
	fstyle.bg_color = Color("#1a120c")
	fstyle.border_color = C_YELLOW
	fstyle.set_border_width_all(1)
	fstyle.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", fstyle)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(frame)
	inspect_area = Control.new()
	inspect_area.custom_minimum_size = Vector2(INSPECT_SIZE, INSPECT_SIZE)
	inspect_area.pivot_offset = Vector2(INSPECT_SIZE / 2.0, INSPECT_SIZE / 2.0)
	frame.add_child(inspect_area)
	inspect_img = TextureRect.new()
	inspect_img.size = Vector2(INSPECT_SIZE, INSPECT_SIZE)
	inspect_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inspect_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inspect_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_area.add_child(inspect_img)
	inspect_card = Label.new()
	inspect_card.size = Vector2(INSPECT_SIZE, INSPECT_SIZE)
	inspect_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inspect_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inspect_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspect_card.add_theme_color_override("font_color", C_LIGHT)
	inspect_card.add_theme_font_size_override("font_size", 16)
	inspect_area.add_child(inspect_card)
	inspect_spots = Control.new()
	inspect_spots.size = Vector2(INSPECT_SIZE, INSPECT_SIZE)
	inspect_spots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_area.add_child(inspect_spots)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	hb.add_child(right)
	inspect_title = Label.new()
	inspect_title.add_theme_color_override("font_color", C_YELLOW)
	inspect_title.add_theme_font_size_override("font_size", 16)
	inspect_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(inspect_title)
	inspect_side_label = Label.new()
	inspect_side_label.add_theme_color_override("font_color", C_LIGHT)
	inspect_side_label.add_theme_font_size_override("font_size", 11)
	right.add_child(inspect_side_label)
	inspect_notes = Label.new()
	inspect_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspect_notes.custom_minimum_size = Vector2(250, 150)
	inspect_notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(inspect_notes)
	var row := HBoxContainer.new()
	right.add_child(row)
	inspect_flip = Button.new()
	inspect_flip.text = "Çevir"
	_keycap_button(inspect_flip, "f")
	inspect_flip.pressed.connect(_flip_inspect)
	row.add_child(inspect_flip)
	var ok := Button.new()
	ok.text = "Tamam"
	_keycap_button(ok, "space")
	ok.pressed.connect(_close_inspect)
	row.add_child(ok)


func open_inspect(id: String, done: Callable) -> void:
	busy = true
	inspect_id = id
	inspect_side = "front"
	inspect_done = done
	inspect_area.scale = Vector2.ONE
	inspect_panel.visible = true
	ui_root.move_child(inspect_panel, ui_root.get_child_count() - 1)
	inspect_panel.modulate.a = 0.0
	create_tween().tween_property(inspect_panel, "modulate:a", 1.0, 0.2)
	_show_inspect_side()


func _inspect_data() -> Dictionary:
	return data["clues"][inspect_id].get("inspect", {})


## Arka yüzün kendi çizimi varsa, tıklanacak detayı olmayan kanıt da defterden çevrilebilir.
func _has_back_art(id: String) -> bool:
	return ResourceLoader.exists("res://art/items/" + id + "_back.png")


func _show_inspect_side() -> void:
	var c: Dictionary = data["clues"][inspect_id]
	var ins := _inspect_data()
	inspect_title.text = str(c["name"])
	inspect_side_label.text = ("ÖN YÜZ" if inspect_side == "front" else "ARKA YÜZ") + "   (parlayan noktalara tıkla)"
	inspect_flip.visible = ins.has("back") or _has_back_art(inspect_id)
	var tex := _art("items/" + inspect_id + ("" if inspect_side == "front" else "_back"))
	inspect_img.texture = tex
	inspect_card.visible = tex == null
	inspect_card.text = str(c["name"]) + ("" if inspect_side == "front" else "\n(arka yüz)")
	for ch in inspect_spots.get_children():
		inspect_spots.remove_child(ch)
		ch.queue_free()
	var spots: Array = ins.get(inspect_side, [])
	var next_key := _next_spot_key(inspect_id)
	var other_has_next := next_key != "" and not next_key.begins_with(inspect_id + ":" + inspect_side + ":")
	inspect_side_label.text = ("ÖN YÜZ" if inspect_side == "front" else "ARKA YÜZ") + ("   (çevirip arkasına bak)" if other_has_next else ("   (parlayan noktaya tıkla)" if next_key != "" else ("   (her şey incelendi)" if not ins.is_empty() else "")))
	for i in range(spots.size()):
		var sp: Dictionary = spots[i]
		var key := inspect_id + ":" + inspect_side + ":" + str(i)
		if key != next_key:
			continue   # sadece sıradaki nokta görünür; bulunanlar kaybolur
		var b := Button.new()
		b.text = "?"
		b.custom_minimum_size = Vector2(18, 18)
		b.size = Vector2(18, 18)
		b.position = Vector2(float(sp.get("x", 0.5)), float(sp.get("y", 0.5))) * INSPECT_SIZE - Vector2(9, 9)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_inspect_spot.bind(key))
		inspect_spots.add_child(b)
		if not found_details.has(key):
			b.pivot_offset = Vector2(9, 9)
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2(1.2, 1.2), 0.5)
			tw.tween_property(b, "scale", Vector2.ONE, 0.5)
	var notes := _found_notes(inspect_id)
	inspect_notes.text = notes if notes != "" else str(c["desc"])


func _on_inspect_spot(key: String) -> void:
	if found_details.has(key):
		return
	found_details[key] = true
	_sfx("pickup")
	_show_inspect_side()


## Detaylar sırayla açılır: önce ön yüz, sonra arka yüz.
func _next_spot_key(id: String) -> String:
	var ins: Dictionary = data["clues"][id].get("inspect", {})
	for side in ["front", "back"]:
		var spots: Array = ins.get(side, [])
		for i in range(spots.size()):
			var key: String = id + ":" + side + ":" + str(i)
			if not found_details.has(key):
				return key
	return ""


## Bu ipucunda bulunan detaylar ve sayaç.
func _found_notes(id: String) -> String:
	var ins: Dictionary = data["clues"][id].get("inspect", {})
	var total := 0
	var found: Array = []
	for side in ["front", "back"]:
		var spots: Array = ins.get(side, [])
		for i in range(spots.size()):
			total += 1
			if found_details.has(id + ":" + side + ":" + str(i)):
				found.append("- " + str(spots[i]["text"]))
	if total == 0:
		return ""
	if found.is_empty():
		return "Henüz bir şey fark etmedin. Parlayan soru işaretine tıkla."
	var t := "Detaylar " + str(found.size()) + "/" + str(total)
	for f in found:
		t += "\n" + str(f)
	return t


func _flip_inspect() -> void:
	if not _inspect_data().has("back") and not _has_back_art(inspect_id):
		return
	_sfx("click")
	var tw := create_tween()
	tw.tween_property(inspect_area, "scale:x", 0.0, 0.12)
	tw.tween_callback(func():
		inspect_side = "back" if inspect_side == "front" else "front"
		_show_inspect_side())
	tw.tween_property(inspect_area, "scale:x", 1.0, 0.12)


func _close_inspect() -> void:
	inspect_panel.visible = false
	var cb := inspect_done
	inspect_done = Callable()
	if cb.is_valid():
		cb.call()


# ================================================================ konuşma portreleri

## Hotline Miami tarzı: konuşanın portresi büyür, parlar ve hafifçe sallanır; dinleyen kararır.
func _build_big_portraits() -> void:
	var w := 32.0 * BIG_PORTRAIT_SCALE
	for side in ["left", "right"]:
		var root := Control.new()
		root.size = Vector2(w, BIG_PORTRAIT_ROWS * BIG_PORTRAIT_SCALE)
		root.pivot_offset = Vector2(w / 2.0, root.size.y)
		root.position = Vector2(20.0 if side == "left" else VIEW_W - 20.0 - w, 120)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.visible = false
		ui_root.add_child(root)
		# Parıltı: aynı çizim sarıya boyanıp dört yöne kaydırılır, arkada kalır.
		var glow := Control.new()
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(glow)
		for off in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4), Vector2(0, 4), Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
			var g := TextureRect.new()
			g.position = off
			g.size = root.size
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.stretch_mode = TextureRect.STRETCH_SCALE
			g.modulate = Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, 0.55)
			g.material = _flat_color_material()
			g.flip_h = side == "right"
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glow.add_child(g)
		var img := TextureRect.new()
		img.size = root.size
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_SCALE
		img.flip_h = side == "right"
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(img)
		var tw := glow.create_tween().set_loops()
		tw.tween_property(glow, "modulate:a", 0.35, 0.45)
		tw.tween_property(glow, "modulate:a", 1.0, 0.45)
		big_portraits[side] = {"root": root, "img": img, "glow": glow, "key": "", "sway": null}


## Çizimi tek renge (beyaza) çeviren shader; modulate ile sarı parıltı olur.
func _flat_color_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvarying vec4 tint;\nvoid vertex() { tint = COLOR; }\nvoid fragment() { COLOR = vec4(tint.rgb, tint.a * texture(TEXTURE, UV).a); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Epilogda kişiler sahnede duruyorsa kutu üste çıkar, büyük portre gelmez; yoksa kutu onları örter.
func _epi_stage() -> bool:
	return epi_actors != null and epi_actors.visible and epi_actors.get_child_count() > 0


## Sorgu odasında şüpheli masada: büyük portreler yerine sahnenin kendisi görünür.
func _sorgu_scene() -> bool:
	# Final sonrası tam ekran sahne (epilog) sorgu odasında açılsa da kutu altta durur.
	return room_id == "sorgu" and summoned != "" and not (full_img != null and full_img.visible)


func _show_big_portrait(side: String, key: String, speaking: bool) -> void:
	var p: Dictionary = big_portraits[side]
	var root: Control = p["root"]
	var tex: Texture2D = _art(key) if key != "" and not _sorgu_scene() and not _epi_stage() else null
	if tex == null:
		root.visible = false
		p["key"] = ""
		return
	if str(p["key"]) != key or not root.visible:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0, 0, tex.get_width(), mini(BIG_PORTRAIT_ROWS, tex.get_height()))
		(p["img"] as TextureRect).texture = at
		for g in (p["glow"] as Control).get_children():
			(g as TextureRect).texture = at
		p["key"] = key
		# İçeri kayarak gir
		var home_x: float = _portrait_home_x(side, root.size.x)
		root.position.x = home_x + (-160.0 if side == "left" else 160.0)
		root.visible = true
		root.create_tween().tween_property(root, "position:x", home_x, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(p["glow"] as Control).visible = speaking
	root.modulate = Color(1, 1, 1) if speaking else Color(0.45, 0.42, 0.4)
	var sway = p["sway"]
	if sway != null:
		(sway as Tween).kill()
		p["sway"] = null
	root.rotation = 0.0
	root.scale = Vector2.ONE
	if speaking:
		root.scale = Vector2(1.06, 1.06)
		var st := root.create_tween().set_loops()
		st.tween_property(root, "rotation", deg_to_rad(2.0), 0.35).set_trans(Tween.TRANS_SINE)
		st.tween_property(root, "rotation", deg_to_rad(-2.0), 0.7).set_trans(Tween.TRANS_SINE)
		st.tween_property(root, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
		p["sway"] = st


func _hide_big_portraits() -> void:
	for side in big_portraits:
		var p: Dictionary = big_portraits[side]
		(p["root"] as Control).visible = false
		p["key"] = ""
		var sway = p["sway"]
		if sway != null:
			(sway as Tween).kill()
			p["sway"] = null


# ================================================================ Maya

func _update_maya(delta: float) -> void:
	if maya == null:
		return
	var facing_right := not player_sprite.flip_h if PLAYER_ART_FACES_RIGHT else player_sprite.flip_h
	var target := player.position.x + (-22.0 if facing_right else 22.0) * char_scale
	var speed := SPEED * 1.05
	if maya_script:
		target = maya_target
		speed = SPEED * maya_speed
		maya_hold = false
	elif dialog_panel.visible and not player_walking_script and absf(maya_x - player.position.x) < 70.0 and absf(maya_x - player.position.x) > 14.0 and not _maya_covers(maya_x):
		# Diyalogda Maya olduğu yerde çakılı durur (yürüyorsa da hemen durur); sadece
		# senaryolu sahnelerde (maya_go: anahtar çalma, kapıya omuz) yer değiştirir.
		target = maya_x
		maya_hold = true
	else:
		maya_hold = false
		# Birinin üstünde durmasın: önce Oscar'ın arkası, doluysa önü, o da doluysa biraz açığı (Berat 2026-12-31).
		if not _player_moving() and _maya_covers(target):
			var back := signf(target - player.position.x)
			for off in [-22.0, 44.0, -44.0, 66.0, -66.0]:
				var cand: float = player.position.x + back * off * char_scale
				if cand >= walk_min and cand <= walk_max and not _maya_covers(cand):
					target = cand
					break
	target = clampf(target, walk_min, walk_max)
	var dx := target - maya_x
	maya_moving = absf(dx) > (0.5 if maya_script else 4.0) and not maya_hold
	if maya_moving:
		maya_x += signf(dx) * minf(absf(dx), speed * delta)
		maya.flip_h = dx < 0.0
	else:
		if maya_face_lock != 0.0:
			maya.flip_h = maya_face_lock < 0.0
		elif maya_hold:
			# Kişiyle konuşurken Maya da o kişiye bakar; yalnız sohbetteyse Oscar'a. Dönüp durmaz.
			var look_x := talk_npc_x if current_npc != "" and talk_npc_x >= 0.0 else player.position.x
			if absf(look_x - maya_x) > 6.0:
				maya.flip_h = look_x < maya_x
		else:
			maya.flip_h = player.position.x < maya_x
		if maya_script and maya_cb.is_valid():
			var cb := maya_cb
			maya_cb = Callable()
			cb.call()
	maya.scale = Vector2(char_scale, char_scale)
	maya.position = Vector2(maya_x - maya.size.x / 2.0, floor_y - maya.size.y)
	var frames: Array = maya_walk if maya_moving and not maya_walk.is_empty() else maya_idle
	var ft := WALK_FRAME_TIME if maya_moving else IDLE_FRAME_TIME
	maya.texture = frames[int(anim_clock / ft) % frames.size()]


## Maya x'te dursa sahnedeki birinin üstüne biner mi?
func _maya_covers(x: float) -> bool:
	for e in room_objects:
		var od: Dictionary = e["data"]
		if (e["node"] as Control).visible and _is_person(od) and absf(float(od["x"]) - x) < 20.0 * char_scale:
			return true
	return false


## Satır etiketi "maya_in": işe giden Maya en yakın kapıdan girip Oscar'ın yanına koşar.
func _maya_comes_in() -> void:
	flags.erase("maya_away")
	if maya == null or not player.visible:
		return
	var door_x := player.position.x - 80.0
	var best := INF
	for e in room_objects:
		var od: Dictionary = e["data"]
		if str(od["type"]) == "door" and absf(float(od["x"]) - player.position.x) < best:
			best = absf(float(od["x"]) - player.position.x)
			door_x = float(od["x"])
	_sfx("door")
	maya_x = clampf(door_x, walk_min, walk_max)
	maya.visible = true
	maya.modulate.a = 0.0
	maya.create_tween().tween_property(maya, "modulate:a", 1.0, 0.25)
	maya_go(clampf(player.position.x - 22.0 * signf(player.position.x - door_x if player.position.x != door_x else 1.0), walk_min, walk_max), 1.6, func(): maya_follow())


## Maya'nın konuştuğu bir satır gelir ama Maya odada yoksa (ofisten çıkmış, asansörde kalmış),
## önce gelir: kapıdan/ekran kenarından girip Oscar'ın yanına yürür.
func _ensure_maya() -> void:
	if flags.has("maya_away"):
		return
	if maya == null or in_car or _no_player() or in_cutscene or in_menu or room_id == "" or room_id == "sorgu":
		return
	if not player.visible:
		return
	if maya.visible and (maya_script or absf(maya_x - player.position.x) < 140.0):
		return   # yakında ya da senaryolu yürüyüşte (kapıya/asansöre gidiyor)
	if room_id == "oscar_ofis" and not flags.has("ofis_done"):
		return   # açılış sahnesi Maya'yı kendisi getirir
	var from_x := player.position.x - 120.0
	if room_id == "oscar_ofis":
		from_x = float(data["rooms"]["oscar_ofis"].get("door_x", room_w - 30.0))
		_sfx("door")
	maya_x = clampf(from_x, walk_min, walk_max)
	maya.visible = true
	maya.modulate.a = 0.0
	maya.create_tween().tween_property(maya, "modulate:a", 1.0, 0.3)
	maya_follow()


func _maya_rect() -> Rect2:
	# Çizimin tamamı değil, gövdenin ortası: yürürken yanlışlıkla tıklanmasın.
	var sz := maya.size * maya.scale
	var w := sz.x * 0.45
	return Rect2(Vector2(maya_x - w / 2.0, floor_y - sz.y * 0.9), Vector2(w, sz.y * 0.9))


func _player_moving() -> bool:
	return player_walking_script or target_x >= 0.0 or Input.is_key_pressed(_key("left")) or Input.is_key_pressed(_key("right")) or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")


## Maya ara ara kendiliğinden sohbet açar (data maya_chats). Her sohbet bir kez, cevabı oyuncu seçer.
func _update_maya_chat(delta: float) -> void:
	maya_chat_cool = maxf(0.0, maya_chat_cool - delta)
	# Maya yanında değilse (asansörde bekliyor, ekran dışında) kendiliğinden konuşmaz.
	if busy or paused or in_menu or eye_on or maya == null or not maya.visible or _player_moving() or maya_script or absf(maya_x - player.position.x) > 90.0:
		maya_chat_idle = 0.0
		return
	maya_chat_idle += delta
	# Bir konuşma eksik parçayı tamamladıysa (yeni kanıt gelmeden) Maya ilk boşlukta sezdirir.
	if maya_chat_idle > 2.5:
		var nd := _next_nudge()
		if not nd.is_empty():
			hinted[nd["id"]] = true
			maya_chat_idle = 0.0
			play_lines([_nudge_line(nd)], _close_dialog)
			return
	if maya_chat_idle < 8.0 or maya_chat_cool > 0.0:
		return
	for c in data.get("maya_chats", []):
		var chat: Dictionary = c
		var key := "maya_chat:" + str(chat["id"])
		if flags.has(key):
			continue
		if chat.has("room") and str(chat["room"]) != room_id:
			continue
		if chat.has("requires_flag") and not flags.has(str(chat["requires_flag"])):
			continue
		if chat.has("requires_clue") and not clues.has(str(chat["requires_clue"])):
			continue
		flags[key] = true
		maya_chat_idle = 0.0
		maya_chat_cool = 45.0
		_face(maya_x - player.position.x)
		play_lines(chat["lines"], func():
			var last: Array = (chat["lines"] as Array).back()
			_show_line(str(last[0]), str(last[1]), false)
			for ch in chat.get("choices", []):
				var choice: Dictionary = ch
				_add_choice(str(choice["text"]), func():
					var reply: Array = [["Oscar", str(choice["text"])]]
					reply.append_array(choice.get("reply", []))
					var fx := {}
					if choice.has("maya"):
						fx["maya"] = choice["maya"]
					if choice.has("set_flag"):
						fx["set_flag"] = choice["set_flag"]
					play_lines(reply, func():
						_close_dialog()
						if not fx.is_empty():
							_apply_effects(fx)))
			_layout_dialog())
		return


## İç görünüm mekanları (araba içi, bagaj): Oscar ve Maya görünmez, tıklanan şey doğrudan incelenir.
func _no_player() -> bool:
	return bool(data["rooms"].get(room_id, {}).get("no_player", false))



# ================================================================ vaka seç

## Vaka listesi. Yeni vaka eklenince buraya bir satır: kapak art/ui/<cover>.png (320x180).
const CASES := [
	{"no": 1, "title": "KIZIL GÖZ", "tag": "Finch-Moore Müzesi. Kızıl Göz yakutu bir gecede kayboldu.", "cover": "ui/case1_cover", "fallback": "rooms/hol", "open": true},
	{"no": 2, "title": "GECE YAYINI", "tag": "Ravenport Radyosu. Bir sunucu canlı yayında vuruldu. Ya da öyle sandılar.", "cover": "ui/case2_cover", "fallback": "rooms/fcd", "open": true},
	{"no": 3, "title": "KAYIP ÇOCUK", "tag": "Bayan Kowalski'nin torunu okuldan dönmedi. Kapının altında bir fidye notu var.", "cover": "ui/case3_cover", "fallback": "rooms/oscar_ofis", "open": true},
	{"no": 4, "title": "PERDEYİ ÇEKEN ADAM", "tag": "Limandaki bir depoda bir rehinci sandığın altında kaldı. Herkes kaza diyor.", "cover": "ui/case4_cover", "fallback": "rooms/sokak", "open": true},
	{"no": 5, "title": "ÜÇ KARDEŞ", "tag": "Gloriana'nın eski sahibi öldü. Kasası boş, vasiyeti kayıp, üç çocuğu da birbirini suçluyor.", "cover": "ui/case5_cover", "fallback": "rooms/ev_dis", "open": true},
	{"no": 6, "title": "PROVA", "tag": "Gloriana yeniden açılıyor. Son provada yönetmen, 1998'deki kapaktan düştü.", "cover": "ui/case6_cover", "fallback": "rooms/salon", "open": true},
	{"no": 7, "title": "KAYBOLAN ADAM", "tag": "Kowalski'nin tavşanı ve Maya'nın kardeşi aynı gece kayboldu. Kafeste bir maça kızı var.", "cover": "ui/case7_cover", "fallback": "rooms/salon", "open": true},
]


func _build_case_select() -> void:
	case_panel = Control.new()
	case_panel.size = Vector2(VIEW_W, VIEW_H)
	case_panel.clip_contents = true
	case_panel.visible = false
	ui_root.add_child(case_panel)
	var under := ColorRect.new()
	under.color = C_BLACK
	under.size = Vector2(VIEW_W, VIEW_H)
	case_panel.add_child(under)
	var cover := TextureRect.new()
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.size = Vector2(VIEW_W, VIEW_H)
	cover.pivot_offset = Vector2(VIEW_W / 2.0, VIEW_H / 2.0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	case_panel.add_child(cover)
	var kb := cover.create_tween().set_loops()
	kb.tween_property(cover, "scale", Vector2(1.06, 1.06), 14.0).set_trans(Tween.TRANS_SINE)
	kb.tween_property(cover, "scale", Vector2.ONE, 14.0).set_trans(Tween.TRANS_SINE)
	# Üstte ve altta koyulaşan perde: yazılar okunsun.
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.01, 0.85))
	g.set_color(1, Color(0.03, 0.02, 0.01, 0.95))
	g.add_point(0.22, Color(0.03, 0.02, 0.01, 0.0))
	g.add_point(0.6, Color(0.03, 0.02, 0.01, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.size = Vector2(VIEW_W, VIEW_H)
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	case_panel.add_child(shade)
	# Yağmur (ana menüdeki gibi, daha seyrek)
	var rain := CPUParticles2D.new()
	rain.amount = 120
	rain.lifetime = 0.7
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(VIEW_W * 0.6, 2)
	rain.position = Vector2(VIEW_W / 2.0 + 40, -8)
	rain.direction = Vector2(-0.18, 1)
	rain.spread = 1.5
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 520.0
	rain.initial_velocity_max = 600.0
	rain.color = Color(0.8, 0.75, 0.62, 0.18)
	_rain_quality(rain)
	case_panel.add_child(rain)

	var tf := _title_font()
	var head := Label.new()
	head.text = "VAKA SEÇ"
	head.position = Vector2(0, 14)
	head.size = Vector2(VIEW_W, 26)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 24)
	if tf:
		head.add_theme_font_override("font", tf)
	head.add_theme_color_override("font_color", C_PALE)
	head.add_theme_color_override("font_outline_color", C_BLACK)
	head.add_theme_constant_override("outline_size", 6)
	case_panel.add_child(head)
	var sub := Label.new()
	sub.position = Vector2(0, 42)
	sub.size = Vector2(VIEW_W, 16)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", C_YELLOW)
	sub.add_theme_color_override("font_outline_color", C_BLACK)
	sub.add_theme_constant_override("outline_size", 4)
	case_panel.add_child(sub)
	for dir in [-1, 1]:
		var ar := Button.new()
		ar.text = "<" if dir < 0 else ">"
		ar.flat = true
		if tf:
			ar.add_theme_font_override("font", tf)
		ar.focus_mode = Control.FOCUS_NONE
		ar.add_theme_font_size_override("font_size", 22)
		ar.add_theme_color_override("font_color", C_PALE)
		ar.add_theme_color_override("font_hover_color", C_YELLOW)
		ar.add_theme_color_override("font_pressed_color", C_YELLOW)
		ar.add_theme_color_override("font_outline_color", C_BLACK)
		ar.add_theme_constant_override("outline_size", 5)
		ar.size = Vector2(40, 34)
		ar.position = Vector2(VIEW_W / 2.0 - 150 if dir < 0 else VIEW_W / 2.0 + 110, 12)
		# Pirinç ok çizimi (art/ui/ok.png) varsa yazı yerine o.
		var okt := _ok_tex(dir < 0)
		if okt != null:
			ar.text = ""
			ar.icon = okt
			ar.expand_icon = true
			ar.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ar.add_theme_constant_override("icon_max_width", 26)
		var d: int = dir
		ar.pressed.connect(func(): _case_step(d))
		case_panel.add_child(ar)
		case_widgets["arrow%d" % dir] = ar
	# Altta fırça darbesi gibi açık şerit + koyu yazılı "Vakaya başla".
	var band := ColorRect.new()
	band.color = Color(0.95, 0.89, 0.7, 0.92)
	band.position = Vector2(VIEW_W / 2.0 - 130, VIEW_H - 88)
	band.size = Vector2(260, 30)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	case_panel.add_child(band)
	var start := Button.new()
	start.flat = true
	start.focus_mode = Control.FOCUS_NONE
	start.position = band.position
	start.size = band.size
	start.add_theme_font_size_override("font_size", 18)
	if tf:
		start.add_theme_font_override("font", tf)
	start.add_theme_color_override("font_color", C_BLACK)
	start.add_theme_color_override("font_hover_color", C_BROWN)
	start.add_theme_color_override("font_pressed_color", C_BROWN)
	start.add_theme_color_override("font_disabled_color", Color(0.25, 0.2, 0.15))
	start.mouse_entered.connect(func(): _sfx("blip"))
	start.pressed.connect(_case_start)
	case_panel.add_child(start)
	var tag := Label.new()
	tag.position = Vector2(0, VIEW_H - 52)
	tag.size = Vector2(VIEW_W, 14)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", C_PALE)
	case_panel.add_child(tag)
	var back := Button.new()
	back.text = "Önceki menü"
	_keycap_button(back, "esc")
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(14, VIEW_H - 38)
	back.add_theme_font_size_override("font_size", 10)
	back.add_theme_color_override("font_color", C_LIGHT)
	back.add_theme_color_override("font_hover_color", C_YELLOW)
	back.pressed.connect(_close_case_select)
	case_panel.add_child(back)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 6)
	dots.position = Vector2(VIEW_W / 2.0 - CASES.size() * 5, VIEW_H - 24)
	case_panel.add_child(dots)
	for i in CASES.size():
		var dt := ColorRect.new()
		dt.custom_minimum_size = Vector2(4, 4)
		dots.add_child(dt)
	case_widgets["cover"] = cover
	case_widgets["sub"] = sub
	case_widgets["start"] = start
	case_widgets["tag"] = tag
	case_widgets["dots"] = dots


func _open_case_select() -> void:
	if case_panel == null:
		_build_case_select()
	_sfx("click")
	case_idx = _next_case_idx()
	_case_refresh()
	case_panel.visible = true
	case_panel.modulate.a = 0.0
	ui_root.move_child(case_panel, ui_root.get_child_count() - 1)
	case_panel.create_tween().tween_property(case_panel, "modulate:a", 1.0, 0.35)


## Bitirilen en son vakadan sonraki vaka: seçim ekranı oradan açılır.
func _next_case_idx() -> int:
	if not FileAccess.file_exists(PROGRESS_PATH):
		return 0
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	var pr = JSON.parse_string(f.get_as_text()) if f else null
	var last := 0
	if typeof(pr) == TYPE_DICTIONARY:
		for c in pr.get("done", []):
			last = maxi(last, int(c))
		if pr.has("last_done"):
			last = int(pr["last_done"])
	for i in CASES.size():
		if int(CASES[i]["no"]) == last + 1:
			return i
	return maxi(0, mini(last, CASES.size()) - 1)


func _close_case_select() -> void:
	_sfx("click")
	case_panel.visible = false


func _case_step(dir: int) -> void:
	var n: int = clampi(case_idx + dir, 0, CASES.size() - 1)
	if n == case_idx:
		return
	case_idx = n
	_sfx("blip")
	var cover: TextureRect = case_widgets["cover"]
	var tw := cover.create_tween()
	tw.tween_property(cover, "modulate:a", 0.0, 0.15)
	tw.tween_callback(_case_refresh)
	tw.tween_property(cover, "modulate:a", 1.0, 0.25)


func _case_refresh() -> void:
	var c: Dictionary = CASES[case_idx]
	var is_open: bool = bool(c["open"])
	var cover: TextureRect = case_widgets["cover"]
	var tex := _art(str(c["cover"]))
	var dim := false
	if tex == null:
		tex = _art(str(c["fallback"]))
		dim = not is_open
	cover.texture = tex
	cover.self_modulate = Color(0.32, 0.27, 0.22) if dim else Color.WHITE
	var sub: Label = case_widgets["sub"]
	sub.text = "VAKA %d: %s" % [int(c["no"]), str(c["title"])]
	var start: Button = case_widgets["start"]
	start.text = "VAKAYA BAŞLA" if is_open else "?  YAKINDA"
	start.disabled = not is_open
	var tag: Label = case_widgets["tag"]
	tag.text = str(c["tag"])
	(case_widgets["arrow-1"] as Button).modulate.a = 0.25 if case_idx == 0 else 1.0
	(case_widgets["arrow1"] as Button).modulate.a = 0.25 if case_idx == CASES.size() - 1 else 1.0
	var dots: HBoxContainer = case_widgets["dots"]
	for i in dots.get_child_count():
		(dots.get_child(i) as ColorRect).color = C_YELLOW if i == case_idx else C_BROWN


func _case_start() -> void:
	var c: Dictionary = CASES[case_idx]
	if not bool(c["open"]):
		_sfx("wrong")
		return
	if int(c["no"]) != case_no:
		Engine.set_meta("case_no", int(c["no"]))
		Engine.set_meta("autostart", true)
		get_tree().reload_current_scene()
		return
	case_panel.create_tween().tween_property(case_panel, "modulate:a", 0.0, 0.4)
	_start_game()
	get_tree().create_timer(0.5).timeout.connect(func(): case_panel.visible = false)


## Araba içi / bagaj: E ile dışarı çık (odanın "exit": [oda, x] alanı).
func _leave_interior() -> void:
	var ex: Array = data["rooms"][room_id].get("exit", ["otopark", 200])
	_sfx(str(data["rooms"][room_id].get("exit_sfx", "car_door")))
	go_room(str(ex[0]), float(ex[1]))


## Büyük konuşma portreleri diyalog kutusunun iki üst köşesine oturur.
func _portrait_home_x(side: String, w: float) -> float:
	var left := dialog_panel.position.x + 8.0
	var right := dialog_panel.position.x + dialog_panel.size.x - 8.0 - w
	return left if side == "left" else right


var _head_cache: Dictionary = {}

## Çizimde kafanın yatay ortası (üstteki dolu piksellere göre); ünlem tam başın üstüne gelsin.
func _head_center_x(tex: Texture2D) -> float:
	var key := tex.resource_path
	if _head_cache.has(key):
		return float(_head_cache[key])
	var img := tex.get_image()
	var cx := tex.get_width() / 2.0
	if img:
		var top := -1
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					top = y
					break
			if top != -1:
				break
		if top != -1:
			var xs: Array = []
			for y in range(top, mini(top + 8, img.get_height())):
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.5:
						xs.append(x)
			if not xs.is_empty():
				cx = (float(xs.min()) + float(xs.max()) + 1.0) / 2.0
	_head_cache[key] = cx
	return cx


# ================================================================ kontroller (tuş atama)

func _key(action: String) -> int:
	return int(keys.get(action, DEFAULT_KEYS.get(action, 0)))


# ================================================================ tuş resimleri (art/ui/keys)

## Tuş kodu -> keys klasöründeki dosya adı.
func _keycap_name(code: int) -> String:
	match code:
		KEY_SPACE: return "space"
		KEY_ESCAPE: return "esc"
		KEY_TAB: return "tab"
		KEY_ENTER, KEY_KP_ENTER: return "enter"
		KEY_SHIFT: return "shift"
		KEY_F11: return "f11"
	return OS.get_keycode_string(code).to_lower()


func _keycap_tex(key_id: String) -> Texture2D:
	var t := _art("ui/keys/" + key_id)
	if t == null:
		t = _art("ui/keys/key")
	return t


## Metindeki {key:eylem} (atanan tuş) ve {k:dosya} parçalarını tuş resmine çevirir.
func _rich_set(rtl: RichTextLabel, text: String, img_h: int, align: HorizontalAlignment) -> void:
	rtl.clear()
	rtl.push_paragraph(align)
	var i := 0
	while i < text.length():
		var a := text.find("{", i)
		if a == -1:
			rtl.add_text(text.substr(i))
			break
		var b := text.find("}", a)
		if b == -1:
			rtl.add_text(text.substr(i))
			break
		rtl.add_text(text.substr(i, a - i))
		var tok := text.substr(a + 1, b - a - 1)
		var tex: Texture2D = null
		if tok.begins_with("key:"):
			tex = _keycap_tex(_keycap_name(_key(tok.substr(4))))
		elif tok.begins_with("k:"):
			tex = _keycap_tex(tok.substr(2))
		if tex:
			rtl.add_image(tex, 0, img_h)
		else:
			rtl.add_text(text.substr(a, b - a + 1))
		i = b + 1
	rtl.pop()


func _make_rich(font_size: int, col: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = false
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_color_override("default_color", col)
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	r.add_theme_constant_override("shadow_offset_x", 1)
	r.add_theme_constant_override("shadow_offset_y", 1)
	return r


func _keycap_button(b: Button, key_id: String) -> void:
	b.icon = _keycap_tex(key_id)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 34 if key_id == "space" else 18)


func _key_name(action: String) -> String:
	return OS.get_keycode_string(_key(action))


func _is_interact(key: InputEventKey) -> bool:
	return key.keycode == _key("interact") or key.keycode == _key("interact2")


func _build_controls() -> void:
	var o := _overlay("KONTROLLER")
	controls_panel = o[0]
	var outer: VBoxContainer = o[1]
	var panel := outer.get_parent() as Control
	panel.custom_minimum_size = Vector2(300, 0)
	panel.position = Vector2(VIEW_W / 2.0 - 150, 22)
	outer.add_theme_constant_override("separation", 5)
	var mouse := _make_rich(8, C_LIGHT)
	_rich_set(mouse, "{k:mouse_left} yürü, incele, konuş     {k:esc} menü / geri     tekerlek: eşya seç", 12, HORIZONTAL_ALIGNMENT_LEFT)
	outer.add_child(mouse)
	# Tuşlar sığmazsa liste kaydırılır (fare tekerleği / sürükleme çubuğu).
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, minf(KEY_NAMES.size() * 18.0, 170.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(grid)
	for pair in KEY_NAMES:
		var action: String = pair[0]
		var lb := Label.new()
		lb.text = str(pair[1])
		lb.custom_minimum_size = Vector2(170, 0)
		lb.add_theme_font_size_override("font_size", 9)
		lb.add_theme_color_override("font_color", C_PALE)
		grid.add_child(lb)
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 15)
		b.add_theme_font_size_override("font_size", 9)
		b.pressed.connect(func():
			_sfx("click")
			rebinding = action
			_refresh_controls())
		grid.add_child(b)
		rebind_buttons[action] = b
	var hint := Label.new()
	hint.text = "Değiştirmek için tuşa tıkla, sonra yeni tuşa bas."
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", C_LIGHT)
	outer.add_child(hint)
	_menu_btn(outer, "Varsayılana dön", func():
		keys = DEFAULT_KEYS.duplicate()
		rebinding = ""
		_save_settings()
		_refresh_controls())
	_menu_btn(outer, "Geri [Esc]", _close_controls)


func _refresh_controls() -> void:
	for action in rebind_buttons:
		var b: Button = rebind_buttons[action]
		b.text = "... bir tuşa bas" if rebinding == action else ""
		b.icon = null if rebinding == action else _keycap_tex(_keycap_name(_key(str(action))))
		b.expand_icon = false
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 40)
	if notebook_button:
		notebook_button.text = _key_name("notebook") if notebook_button.icon else "Defter " + _key_name("notebook")
	_update_eye_button()


func open_controls() -> void:
	if controls_panel == null:
		_build_controls()
	_sfx("click")
	rebinding = ""
	_refresh_controls()
	controls_panel.visible = true
	ui_root.move_child(controls_panel, ui_root.get_child_count() - 1)


func _close_controls() -> void:
	rebinding = ""
	controls_panel.visible = false
	_save_settings()


## Tuş atama beklerken basılan ilk tuşu yakalar (Esc iptal eder). Aynı tuş başka eylemdeyse yer değiştirir.
func _input(event: InputEvent) -> void:
	if intro_panel != null:
		# Açılış: herhangi bir tuş ya da tıklama doğrudan menüye geçer.
		if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
			_end_intro()
		get_viewport().set_input_as_handled()
		return
	if rebinding == "":
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	get_viewport().set_input_as_handled()
	if k.keycode != KEY_ESCAPE:
		var old := _key(rebinding)
		for a in keys.keys():
			if a != rebinding and int(keys[a]) == k.keycode:
				keys[a] = old
		keys[rebinding] = k.keycode
		_sfx("click")
		_save_settings()
	rebinding = ""
	_refresh_controls()


var office_chair: TextureRect

## Oscar kalkınca sandalye yerinde kalır (art/oscar_chair.png, oscar_sit ile aynı tuval ve konum).
func _spawn_office_chair() -> void:
	office_chair = null
	var t := _art("oscar_chair")
	if t == null:
		return
	var rr: Dictionary = data["rooms"]["oscar_ofis"]
	office_chair = TextureRect.new()
	office_chair.texture = t
	office_chair.size = t.get_size()
	office_chair.position = Vector2(float(rr.get("sit_x", 140.0)) - t.get_width() / 2.0, floor_y - t.get_height() + float(rr.get("sit_dy", 0.0)))
	office_chair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	office_chair.visible = flags.has("ofis_done")
	room_layer.add_child(office_chair)


# ================================================================ bulmaca sistemleri
# Hepsi veriyle sürülür. Bir "eylem" sözlüğü şunları taşıyabilir (sırayla işlenir):
#   önce:    pre_lines (paneldan önce oynayan satırlar, ör. Maya dikkat dağıtır)
#   panel:   code {answer,title,sub} | sleight {title,zone,speed,fail_lines} | trick "<data.tricks anahtarı>"
#            | danger "<data.dangers anahtarı>" | race "<köpek id>"
#   etki:    set_flag (metin/liste), debt (+/-), maya (+1/-1), consume (true: kullanılan eşya düşer), sfx
#   sonra:   lines, gives (kanıt id ya da liste), choices (iç içe seçim)
#   özel:    hint: true (Maya'nın iki seviyeli ipucu)

func _run_action(a: Dictionary, done: Callable) -> void:
	# "maya_to": "<diyalog id>": Maya o kişinin öbür yanına yürür, karşılıklı konuşurlar (kişi Maya'ya döner,
	# Oscar'a sırtı döner). İş bitince Maya Oscar'ın arkasına döner. Oscar sonra "approach" ile arkadan yanaşır.
	if a.has("maya_to") and not a.has("_maya_there") and maya and maya.visible:
		var mx := -1.0
		var mo := {}
		for e in room_objects:
			var od: Dictionary = e["data"]
			if str(od["type"]) == "npc" and str(od.get("dialogue", "")) == str(a["maya_to"]) and (e["node"] as Control).visible:
				mx = float(od["x"])
				mo = e
		if mx >= 0.0:
			var side := 1.0 if mx >= player.position.x else -1.0
			var stand := clampf(mx + side * 24.0, walk_min, walk_max)
			if absf(stand - mx) < 12.0:
				side = -side
				stand = clampf(mx + side * 24.0, walk_min, walk_max)
			var a3 := a.duplicate()
			a3["_maya_there"] = true
			a3.erase("pre_lines")
			var back := func() -> void:
				maya_face_lock = 0.0
				maya_follow()
				if done.is_valid():
					done.call()
				else:
					_close_dialog()
					_refresh_visibility()
			var go := func() -> void:
				_close_dialog()
				busy = true
				maya_go(stand, 1.2, func():
					maya_face_lock = -side
					var nn: Control = mo["node"]
					if nn is TextureRect:
						var faces_right := str((mo["data"] as Dictionary).get("faces", "right")) == "right"
						(nn as TextureRect).flip_h = (side > 0.0) != faces_right
					var run := func() -> void:
						busy = false
						_run_action(a3, back)
					if a.has("maya_lines"):
						play_lines(_fill_lines(a["maya_lines"]), run)
					else:
						run.call())
			if a.has("pre_lines"):
				play_lines(_fill_lines(a["pre_lines"]), go)
			else:
				go.call()
			return
	# "approach": "<diyalog id>": iş başlamadan Oscar (ve peşindeki Maya) o kişinin yanına yürür.
	if a.has("approach") and not a.has("_approached"):
		var tx := -1.0
		for e in room_objects:
			var od: Dictionary = e["data"]
			if str(od["type"]) == "npc" and str(od.get("dialogue", "")) == str(a["approach"]) and (e["node"] as Control).visible:
				tx = float(od["x"])
		if tx >= 0.0 and absf(tx - player.position.x) > 36.0:
			var a2 := a.duplicate()
			a2["_approached"] = true
			# "far_lines": kişi uzaktaysa yürümeden önce bir espri (V1: Harold üç oda ötede).
			if a.has("far_lines") and absf(tx - player.position.x) > 120.0 and not a.has("_far_done"):
				a2["_far_done"] = true
				a2.erase("_approached")
				play_lines(_fill_lines(a["far_lines"]), func(): _run_action(a2, done))
				return
			_close_dialog()
			busy = false
			walk_to(tx - 30.0 * signf(tx - player.position.x), func():
				_face(tx - player.position.x)
				_run_action(a2, done))
			return
	busy = true
	var finish := func() -> void:
		# Satırlarda "enter:<diyalog>" varsa o kişi bayrak konunca hemen belirmesin, kapıdan girene kadar beklesin.
		for key in ["lines", "after_lines"]:
			for ln in a.get(key, []):
				if ln is Array:
					for tg in ln:
						if str(tg).begins_with("enter:"):
							for one in str(tg).substr(6).split(",", false):
								enter_hold[one.strip_edges()] = true
		_apply_effects(a)
		var lines: Array = a.get("lines", [])
		if bool(a.get("hint", false)):
			lines = [["Oscar", "Cole, ne yapsak?"], ["Maya", _maya_hint()]]
		var after0 := func() -> void:
			if not enter_hold.is_empty():
				enter_hold.clear()
				_refresh_visibility()
			# "set_flag_after": satırlar bitince konan bayrak (ör. uyanan bekçi ancak o zaman ayağa kalkar).
			if a.has("set_flag_after"):
				var sfa = a["set_flag_after"]
				for fk in (sfa if typeof(sfa) == TYPE_ARRAY else [sfa]):
					flags[str(fk)] = true
				_refresh_visibility()
				_refresh_npc_marks()
			# "talk": "<diyalog>": ardından o kişiyle konuşma kendiliğinden başlar.
			if a.has("talk"):
				var who := str(a["talk"])
				for e in room_objects:
					var od: Dictionary = e["data"]
					if str(od["type"]) == "npc" and str(od.get("dialogue", "")) == who and (e["node"] as Control).visible:
						_face_each_other(od)
				_close_dialog()
				start_dialogue(who)
				return
			if a.has("choices"):
				_offer_choices(a["choices"], done)
			elif done.is_valid():
				done.call()
			else:
				_close_dialog()
				_refresh_visibility()
		# "after_lines": eşyalar verildikten sonra oynar (ör. portre yerine asılır, Harold döner).
		var after := func() -> void:
			if a.has("after_lines"):
				play_lines(_fill_lines(a["after_lines"]), after0)
			else:
				after0.call()
		var g = a.get("gives", [])
		var give_list: Array = g if typeof(g) == TYPE_ARRAY else [g]
		if lines.is_empty():
			_give_all(give_list, after)
		elif a.has("scene_art") and _art(str(a["scene_art"])) != null:
			# "scene_art": satırlar tam ekran resmin üstünde (oyuncunun göremediği yakın plan, ör. açık kasa).
			_close_dialog()
			_show_fullscreen(str(a["scene_art"]), _fill_lines(lines), func(): _give_all(give_list, after))
		else:
			play_lines(_fill_lines(lines), func(): _give_all(give_list, after))
	var cancel := func() -> void:
		_close_dialog()
		_refresh_visibility()
	var hide_dialog := func() -> void:
		_clear_choices()
		dialog_panel.visible = false
		_hide_big_portraits()
	var start := func() -> void:
		if a.has("code"):
			hide_dialog.call()
			_open_code(a["code"], finish, cancel)
		elif a.has("sleight"):
			hide_dialog.call()
			var sc: Dictionary = (a["sleight"] as Dictionary).duplicate()
			if not sc.has("item"):
				var g1 = a.get("gives", "")
				sc["item"] = str(g1[0]) if g1 is Array and not (g1 as Array).is_empty() else str(g1)
			_open_sleight(sc, finish)
		elif a.has("trick"):
			hide_dialog.call()
			_open_trick(str(a["trick"]), finish, cancel)
		elif a.has("danger"):
			hide_dialog.call()
			_open_danger(str(a["danger"]), finish)
		elif a.has("race"):
			hide_dialog.call()
			_show_race(str(a["race"]), finish)
		elif a.has("chess"):
			hide_dialog.call()
			_open_chess(a["chess"], finish, cancel)
		elif a.has("tape"):
			hide_dialog.call()
			_open_tape(a["tape"], finish, cancel)
		else:
			finish.call()
	var leave_then_start := func() -> void:
		if bool(a.get("maya_leave", false)) and maya and maya.visible:
			# Maya sahneden kapıdan yürüyerek çıkar (arabaya iner, ışınlanmaz). "maya_in" etiketli satıra kadar
			# hiçbir mekanda yanımıza gelmez (Berat 2026-12-12).
			flags["maya_away"] = true
			var door_x := -1.0
			var best := INF
			for e in room_objects:
				var od: Dictionary = e["data"]
				if str(od["type"]) == "door" and absf(float(od["x"]) - maya_x) < best:
					best = absf(float(od["x"]) - maya_x)
					door_x = float(od["x"])
			var gone := func() -> void:
				var mt := maya.create_tween()
				mt.tween_callback(func(): _sfx("door"))
				mt.tween_property(maya, "modulate:a", 0.0, 0.25)
				mt.tween_callback(func():
					maya.visible = false
					maya.modulate.a = 1.0
					maya_follow()
					maya.visible = false
					start.call())
			if door_x >= 0.0:
				busy = true
				dialog_panel.visible = false
				maya_go(door_x, 1.2, gone)
			else:
				gone.call()
		else:
			start.call()
	if a.has("pre_lines"):
		play_lines(_fill_lines(a["pre_lines"]), leave_then_start)
	else:
		leave_then_start.call()


func _give_all(ids: Array, done: Callable) -> void:
	var rest: Array = ids.filter(func(i): return str(i) != "" and data["clues"].has(str(i)))
	if rest.is_empty():
		done.call()
		return
	var first: String = str(rest.pop_front())
	give_clue(first, func(): _give_all(rest, done))


func _apply_effects(a: Dictionary) -> void:
	var sf = a.get("set_flag", [])
	for f in (sf if typeof(sf) == TYPE_ARRAY else [sf]):
		if str(f) != "":
			flags[str(f)] = true
	if a.has("debt"):
		debt += int(a["debt"])
		_update_debt()
	if a.has("sfx"):
		_sfx(str(a["sfx"]))
	if bool(a.get("consume", false)) and used_item != "":
		clues.erase(used_item)
		used_item = ""
	# "maya": +1/-1 bağı değiştirir; 0 da yazılabilir: bağ değişmez ama "Maya bunu hatırlayacak." yine çıkar.
	if a.has("maya"):
		var bag0 := maya_bag
		maya_bag += int(a["maya"])
		_show_maya_notice(str(a.get("maya_text", "Maya bunu hatırlayacak.")), bag0, maya_bag)
	_refresh_visibility()
	_save_game()


## "Maya bunu hatırlayacak." (Telltale tarzı): sağ üstte Maya'nın yüzü, kalın yazı, altında bağ çubuğu.
## Çubuk eski bağdan yenisine kayar; artınca yeşil, azalınca kırmızı parlar. Bağ -10..+10 arası gösterilir.
const BAG_SHOW := 10.0
var maya_notice: Control

func _show_maya_notice(text: String, old_bag: int, new_bag: int) -> void:
	if is_instance_valid(maya_notice):
		maya_notice.queue_free()
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sol üstte hedef yazısı var; not sağ üstte durur.
	box.position = Vector2(VIEW_W - 220, BAR_H + 6)
	box.size = Vector2(240, 34)
	ui_root.add_child(box)
	maya_notice = box
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.015, 0.72)
	bg.size = Vector2(210, 32)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bg)
	# Maya'nın yüzü: duruş çiziminin üst kısmı, küçük çerçevede.
	var face_tex: Texture2D = maya_idle[0] if not maya_idle.is_empty() else null
	if face_tex:
		var at := AtlasTexture.new()
		at.atlas = face_tex
		at.region = Rect2(face_tex.get_width() / 2.0 - 9.0, 0, 18, 18)
		var fr := ColorRect.new()
		fr.color = C_YELLOW
		fr.position = Vector2(5, 5)
		fr.size = Vector2(22, 22)
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(fr)
		var fi := TextureRect.new()
		fi.texture = at
		fi.position = Vector2(6, 6)
		fi.size = Vector2(20, 20)
		fi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face_bg := ColorRect.new()
		face_bg.color = Color(0.1, 0.07, 0.05)
		face_bg.position = Vector2(6, 6)
		face_bg.size = Vector2(20, 20)
		face_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(face_bg)
		box.add_child(fi)
	var lb := Label.new()
	lb.text = text
	lb.position = Vector2(33, 2)
	lb.size = Vector2(176, 16)
	lb.add_theme_font_size_override("font_size", 11)
	lb.add_theme_color_override("font_color", C_PALE)
	lb.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.01))
	lb.add_theme_constant_override("outline_size", 3)
	lb.add_theme_constant_override("shadow_offset_x", 0)
	lb.add_theme_constant_override("shadow_offset_y", 0)
	var tf := _title_font()
	if tf:
		lb.add_theme_font_override("font", tf)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lb)
	# Bağ çubuğu
	var bw := 150.0
	var bx := 34.0
	var by := 21.0
	var track := ColorRect.new()
	track.color = Color(0.18, 0.12, 0.09)
	track.position = Vector2(bx, by)
	track.size = Vector2(bw, 5)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(track)
	var frac := func(b: int) -> float:
		return clampf((float(b) + BAG_SHOW) / (BAG_SHOW * 2.0), 0.0, 1.0)
	var fill := ColorRect.new()
	fill.color = C_YELLOW
	fill.position = Vector2(bx, by)
	fill.size = Vector2(bw * float(frac.call(old_bag)), 5)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(fill)
	var mid := ColorRect.new()
	mid.color = Color(C_PALE, 0.5)
	mid.position = Vector2(bx + bw / 2.0, by - 1)
	mid.size = Vector2(1, 7)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(mid)
	var delta := new_bag - old_bag
	var up_col := Color("#7fd36b")
	var down_col := Color("#d8553f")
	if delta != 0:
		# Küçük üçgen ok: artınca yukarı yeşil, azalınca aşağı kırmızı.
		var arrow := Polygon2D.new()
		var ax := bx + bw + 8.0
		var ay := by + 2.5
		if delta > 0:
			arrow.polygon = PackedVector2Array([Vector2(ax - 4, ay + 3), Vector2(ax + 4, ay + 3), Vector2(ax, ay - 3)])
			arrow.color = up_col
		else:
			arrow.polygon = PackedVector2Array([Vector2(ax - 4, ay - 3), Vector2(ax + 4, ay - 3), Vector2(ax, ay + 3)])
			arrow.color = down_col
		box.add_child(arrow)
	box.modulate.a = 0.0
	ui_root.move_child(box, ui_root.get_child_count() - 1)
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.35)
	tw.tween_interval(0.25)
	if delta != 0:
		tw.tween_callback(func(): fill.color = up_col if delta > 0 else down_col)
		tw.tween_property(fill, "size:x", bw * float(frac.call(new_bag)), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5)
		tw.tween_property(fill, "color", C_YELLOW, 0.5)
	tw.tween_interval(2.6)
	tw.tween_property(box, "modulate:a", 0.0, 0.8)
	tw.tween_callback(box.queue_free)


## Ekranın sağ üstünde birkaç saniyelik not.
func _show_notice(text: String) -> void:
	if notice_label == null:
		notice_label = Label.new()
		notice_label.add_theme_font_size_override("font_size", 10)
		notice_label.add_theme_color_override("font_color", C_YELLOW)
		notice_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02))
		notice_label.add_theme_constant_override("outline_size", 4)
		notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		notice_label.size = Vector2(300, 16)
		notice_label.position = Vector2(VIEW_W - 310, BAR_H + 6)
		notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := _ui_font()
		if f:
			notice_label.add_theme_font_override("font", f)
		ui_root.add_child(notice_label)
	notice_label.text = text
	notice_label.modulate.a = 0.0
	ui_root.move_child(notice_label, ui_root.get_child_count() - 1)
	var tw := notice_label.create_tween()
	tw.tween_property(notice_label, "modulate:a", 1.0, 0.4)
	tw.tween_interval(3.0)
	tw.tween_property(notice_label, "modulate:a", 0.0, 0.8)


# ---------------------------------------------------------------- eşya kullan / birleştir

func _hold_item(id: String) -> void:
	held_item = id
	if held_label == null:
		held_label = _make_rich(9, C_YELLOW)
		held_label.size = Vector2(VIEW_W, 16)
		held_label.position = Vector2(0, VIEW_H - BAR_H - 17)
		held_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(held_label)
		ui_root.move_child(held_label, pocket_bar.get_index() + 1)
	_rich_set(held_label, _item_name(id) + "     {key:interact} kullan     sağ tık bak     {k:esc} bırak", 11, HORIZONTAL_ALIGNMENT_CENTER)
	held_label.visible = true


# ---------------------------------------------------------------- cep

## Cepte ne var: "item": true olan (ya da "pocket": true) kanıtlar ve vakanın "pocket_items" eşyaları
## ({id: {name, icon, has: [şart], until: [şart], desc}}). Bütün işi bitmiş eşya cepten çıkar.
func _pocket_ids() -> Array:
	var out: Array = []
	for id in clues:
		if not data["clues"].has(id):
			continue
		var c: Dictionary = data["clues"][id]
		if (bool(c.get("item", false)) or bool(c.get("pocket", false))) and not _item_spent(str(id)):
			out.append(str(id))
	var extra: Dictionary = data.get("pocket_items", {})
	for id in extra:
		var it: Dictionary = extra[id]
		if _cond_ok(it.get("has", [])) and not (it.has("until") and _cond_ok(it["until"])):
			out.append(str(id))
	return out


## Eşyanın kullanıldığı her yer bittiyse true. Hiçbir yerde kullanılmayan eşya cepte kalır.
func _item_spent(id: String) -> bool:
	var any := false
	for rid in data["rooms"]:
		for o in data["rooms"][rid].get("objects", []):
			var u: Dictionary = (o as Dictionary).get("use", {})
			if u.has(id) and (u[id] as Dictionary).has("set_flag"):
				any = true
				if not _has_flags(u[id]["set_flag"]):
					return false
	return any


func _item_info(id: String) -> Dictionary:
	return data["clues"].get(id, data.get("pocket_items", {}).get(id, {}))


func _item_name(id: String) -> String:
	return str(_item_info(id).get("name", id))


## Bu kapı eldeki eşyayla açılıyor mu (V5 Martha'nın odası)?
func _door_takes(o: Dictionary, id: String) -> bool:
	return (o.get("use", {}) as Dictionary).has(id)


const POCKET_BOX := 32.0
const POCKET_GAP := 7.0
const POCKET_OPEN := 2.2

func _pocket_allowed() -> bool:
	return notebook_button.visible and not in_menu and not in_cutscene and not in_car and not paused and not _no_player() and room_id != "sorgu" and summoned == ""


func _update_pocket(delta: float) -> void:
	var ids := _pocket_ids()
	if held_item != "" and not ids.has(held_item):
		_drop_item()
	var ok := _pocket_allowed() and not busy
	if held_label:
		held_label.visible = held_item != "" and ok
	# Yeni eşya alınınca kutular kendiliğinden bir kez açılır.
	if ok:
		for id in ids:
			if not pocket_known.has(id) and not pocket_known.is_empty():
				pocket_t = POCKET_OPEN
		pocket_known = ["-"] + ids
		pocket_t = maxf(0.0, pocket_t - delta)
	else:
		pocket_t = 0.0
	pocket_bar.visible = pocket_t > 0.0
	# Arka plan hızla kararır, kutular kapanırken geri gelir; Oscar karartmanın önünde kalır.
	var dim := pocket_dim.modulate.a if pocket_dim.visible else 0.0
	dim = minf(minf(1.0, pocket_t / 0.35), dim + delta / 0.12) if ok else 0.0
	pocket_dim.visible = dim > 0.0
	pocket_dim.modulate.a = dim
	pocket_dim.position = player.position - pocket_dim.size / 2.0
	player.z_index = 91 if pocket_dim.visible else 0
	if not pocket_bar.visible:
		return
	pocket_bar.modulate.a = minf(1.0, pocket_t / 0.35)
	# Oscar'ın üstünde: en alttaki kutu gövdesine, diğer ikisi başının üstüne gelir.
	var feet: Vector2 = get_viewport().get_canvas_transform() * player.global_position
	pocket_bar.position = Vector2(roundf(feet.x - POCKET_BOX / 2.0), roundf(maxf(BAR_H + 4.0, feet.y - 36.0 - pocket_bar.size.y)))
	var row: Array = [""] + ids
	var cur := maxi(0, row.find(held_item))
	pocket_top = clampi(pocket_top, maxi(0, cur - 2), cur)
	pocket_top = mini(pocket_top, maxi(0, row.size() - 3))
	var sig := ",".join(ids) + "|" + held_item + "|" + str(pocket_top)
	if sig == pocket_sig:
		return
	pocket_sig = sig
	for c in pocket_bar.get_children():
		pocket_bar.remove_child(c)
		c.queue_free()
	for k in 3:
		var at := pocket_top + k
		var b := _pocket_slot(str(row[at]) if at < row.size() else "", at == cur, at < row.size())
		b.position = Vector2(0, k * (POCKET_BOX + POCKET_GAP))
		pocket_bar.add_child(b)


## Seçili kutu parlak ve beyaz çerçeveli, diğerleri yarı saydam. İlk sıra "BOŞ": eller boş.
func _pocket_slot(id: String, on: bool, real: bool) -> Button:
	var b := Button.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # kutular tıklamayı yutmaz, arkasındaki şeye tıklanır
	b.custom_minimum_size = Vector2(POCKET_BOX, POCKET_BOX)
	b.size = b.custom_minimum_size
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.1, 0.1, 0.92 if on else 0.55)
	st.border_color = Color(0.93, 0.92, 0.88) if on else Color(0.45, 0.43, 0.4, 0.6)
	st.set_border_width_all(1)
	for sn in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(sn, st)
	if id != "":
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.texture = _art("items/" + str(_item_info(id).get("icon", id)))
		pic.position = Vector2(3, 3)
		pic.size = Vector2(POCKET_BOX - 6, POCKET_BOX - 6)
		pic.modulate.a = 1.0 if on else 0.5
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
	elif real:
		b.text = "BOŞ"
		b.add_theme_font_size_override("font_size", 10)
		var tc := Color(0.95, 0.68, 0.35, 1.0 if on else 0.5)
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(cn, tc)
	return b


func _pocket_set(id: String) -> void:
	pocket_t = POCKET_OPEN
	_sfx("click")
	if id == "":
		_drop_item()
	else:
		_hold_item(id)


## Tekerlek / tuş: kutuları açar ve sıradakine geçer; sondan sonra başa (BOŞ) döner.
func _pocket_step(dir: int) -> void:
	if busy or not _pocket_allowed():
		return
	var row: Array = [""] + _pocket_ids()
	_pocket_set(str(row[posmod(row.find(held_item) + dir, row.size())]))


func _pocket_look(id: String) -> void:
	_drop_item()
	if data["clues"].has(id) and (data["clues"][id].has("inspect") or _has_back_art(id)):
		open_inspect(id, _close_dialog)
	else:
		play_lines([["", _item_name(id) + ". " + str(_item_info(id).get("desc", ""))]], _close_dialog)


func _drop_item() -> void:
	held_item = ""
	if held_label:
		held_label.visible = false


## Elindeki eşya bir nesneye/kişiye uygulanır: nesnenin "use": {eşya_id: eylem}. Yoksa komik bir satır.
func _use_on(o: Dictionary) -> void:
	var item := held_item
	_drop_item()
	if item == "":
		return
	var u: Dictionary = o.get("use", {})
	if o.get("type", "") == "npc":
		_face_each_other(o)
		u = u if not u.is_empty() else data["dialogues"].get(str(o["dialogue"]), {}).get("use", {})
	if u.has(item) and _cond_ok((u[item] as Dictionary).get("requires", [])):
		used_item = item
		if str(o.get("type", "")) == "door":
			# Kapı açılınca Oscar hemen içeri girer.
			_run_action(u[item], func():
				_close_dialog()
				_refresh_visibility()
				_interact(o))
		else:
			_run_action(u[item], Callable())
		return
	_use_wrong(item, o.get("use_wrong", []))


func _use_wrong(item: String, custom: Array) -> void:
	_sfx("wrong")
	if not custom.is_empty():
		play_lines(custom, Callable())
		return
	var qs: Array = data.get("use_wrong_quips", [
		"Bunu buna sürtersem bir şey olacağını sanmıyorum. Denedim ama.",
		"Sahnede olsaydık seyirci şu an gülerdi. Burada sadece Maya bakıyor.",
		"{item} burada işe yaramaz. Ama cebimde güzel duruyor.",
		"Hayır. Kendime bile inandıramadım."])
	var q: String = str(qs[randi() % qs.size()]).replace("{item}", _item_name(item))
	play_lines([["Oscar", q]], Callable())


## Defterde iki eşya birleştirilir: data "combine": [{pair:[a,b], ...eylem}].
func _try_combine(a: String, b: String) -> void:
	notebook_panel.visible = false
	select_mode = ""
	for c in data.get("combine", []):
		var cd: Dictionary = c
		var p: Array = cd["pair"]
		if (str(p[0]) == a and str(p[1]) == b) or (str(p[0]) == b and str(p[1]) == a):
			if cd.has("set_flag") and _has_flags(cd["set_flag"]):
				play_lines([["Oscar", "Bunu zaten yaptım."]], Callable())
				return
			used_item = ""
			if bool(cd.get("consume", false)):
				clues.erase(a)
				clues.erase(b)
			_run_action(cd, Callable())
			return
	_sfx("wrong")
	var qs: Array = data.get("combine_fail_quips", ["İkisini birleştirince sadece cebim doluyor.", "Olmuyor. Sihirbazlıkta da olmazdı."])
	play_lines([["Oscar", str(qs[randi() % qs.size()])]], Callable())


# ---------------------------------------------------------------- ortak panel parçaları

func _puzzle_layer(dim: float = 0.72) -> Control:
	var layer := Control.new()
	layer.size = Vector2(VIEW_W, VIEW_H)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(layer)
	_child_rect(layer, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color(0, 0, 0, dim))
	return layer


func _puzzle_box(layer: Control, w: float, h: float, border: Color = C_YELLOW) -> ColorRect:
	var p0 := Vector2(roundf((VIEW_W - w) / 2.0), roundf((VIEW_H - h) / 2.0))
	_child_rect(layer, p0 - Vector2(2, 2), Vector2(w + 4, h + 4), border)
	return _child_rect(layer, p0, Vector2(w, h), C_DARK)


func _puzzle_label(parent: Node, pos: Vector2, text: String, size: int, col: Color, w: float = 0.0) -> Label:
	var lb := Label.new()
	lb.position = pos
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", col)
	var f := _ui_font()
	if f:
		lb.add_theme_font_override("font", f)
	lb.text = text
	if col.get_luminance() < 0.3:
		# Krem kart üstündeki koyu yazı: temanın siyah gölgesi harfleri kalın ve bulanık gösteriyordu.
		lb.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		lb.add_theme_constant_override("shadow_offset_x", 0)
		lb.add_theme_constant_override("shadow_offset_y", 0)
		lb.add_theme_constant_override("outline_size", 0)
	if w > 0.0:
		# Satırları kendimiz kırıyoruz (Godot'un otomatik kaydırması burada tutmadı, yazı kutudan taşıyordu).
		lb.set_meta("wrap_w", w)
		lb.set_meta("wrap_size", size)
		lb.text = _wrap_text(text, size, w)
		lb.size = Vector2(w, 0)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lb)
	return lb


## Metni verilen genişliğe sığacak şekilde kelime kelime satırlara böler (UI yazı tipiyle ölçer).
func _wrap_text(text: String, size: int, w: float) -> String:
	var f := _ui_font()
	var maxw := w - 6.0
	var out: PackedStringArray = []
	for para in text.split("\n"):
		var line := ""
		for word in para.split(" ", false):
			var cand: String = word if line == "" else line + " " + word
			var cw: float = f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if f else cand.length() * size * 0.6
			if cw > maxw and line != "":
				out.append(line)
				line = word
			else:
				line = cand
		out.append(line)
	return "\n".join(out)


## _puzzle_label ile genişlik verilmiş etikete sonradan yazı koyarken de satır kır.
func _set_label_text(lb: Label, text: String) -> void:
	if lb.has_meta("wrap_w"):
		lb.text = _wrap_text(text, int(lb.get_meta("wrap_size")), float(lb.get_meta("wrap_w")))
	else:
		lb.text = text


var ok_left_tex: Texture2D

func _ok_tex(left: bool) -> Texture2D:
	var t := _art("ui/ok")
	if t == null or not left:
		return t
	if ok_left_tex == null:
		var img := t.get_image()
		img.flip_x()
		ok_left_tex = ImageTexture.create_from_image(img)
	return ok_left_tex


func _puzzle_button(parent: Node, pos: Vector2, sz: Vector2, text: String, cb: Callable) -> Control:
	# Ok düğmeleri: art/ui/ok.png (sağa bakan) varsa çizim kullanılır, sol ok aynalanır. Üstüne gelince parlar.
	var ok_tex := _art("ui/ok")
	if ok_tex != null and (text == "<" or text == ">"):
		var tb := TextureButton.new()
		tb.texture_normal = ok_tex
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.flip_h = text == "<"
		tb.position = pos
		tb.size = sz
		tb.custom_minimum_size = sz
		tb.focus_mode = Control.FOCUS_NONE
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tb.mouse_entered.connect(func(): tb.modulate = Color(1.25, 1.2, 1.0))
		tb.mouse_exited.connect(func(): tb.modulate = Color(1, 1, 1))
		tb.button_down.connect(func(): tb.scale = Vector2(0.92, 0.92))
		tb.button_up.connect(func(): tb.scale = Vector2.ONE)
		tb.pivot_offset = sz / 2.0
		tb.pressed.connect(func():
			_sfx("click")
			cb.call())
		parent.add_child(tb)
		return tb
	var b := _sol_button(text, C_PAPER)
	b.position = pos
	b.size = sz
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		_sfx("click")
		cb.call())
	parent.add_child(b)
	return b


var puzzle_win: Callable   # testler panelleri buradan bitirir
var puzzle_notes := false   # şifre ekranı açık: Tab notları açar

func _close_puzzle(layer: Control) -> void:
	puzzle_tick = Callable()
	puzzle_key = Callable()
	puzzle_win = Callable()
	puzzle_notes = false
	if is_instance_valid(layer):
		layer.queue_free()


func _shake(n: Control) -> void:
	var x0 := n.position.x
	var tw := n.create_tween()
	for i in 4:
		tw.tween_property(n, "position:x", x0 + (4.0 if i % 2 == 0 else -4.0), 0.04)
	tw.tween_property(n, "position:x", x0, 0.04)


## Türkçe büyük harf (i -> İ, ı -> I) ve boşluksuz karşılaştırma.
func _tr_upper(t: String) -> String:
	return t.replace("i", "İ").replace("ı", "I").to_upper().replace(" ", "")


# ---------------------------------------------------------------- kablo paneli

## Aynı renkli uçları sürükleyip birleştirme (radyo tamiri). cfg: {title, sub}.
## art/ui/panel_kablo.png varsa kutunun arkasına konur (Gemini çizimi).
func _open_wires(cfg: Dictionary, ok: Callable) -> void:
	var cols: Array = [Color("#c8402e"), Color("#3d6fc4"), Color("#e2b23a"), Color("#7b4aa8")]
	# Gemini çizimi kablolar: art/ui/kablo/<renk>_sol|kablo|sag.png (yoksa düz renk).
	var cnames: Array = ["kirmizi", "mavi", "sari", "mor"]
	var layer := _puzzle_layer()
	var pw := 300.0
	var ph := 225.0   # panel_kablo.png 4:3 (1152x864 -> 300x225); soketler y 62.5 + 36.2*i
	var box := _puzzle_box(layer, pw, ph, Color("#7a5a36"))
	box.color = Color("#241a12")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var skin := _art("ui/panel_kablo")
	if skin:
		var skin_rect := TextureRect.new()
		skin_rect.texture = skin
		skin_rect.size = Vector2(pw, ph)
		skin_rect.stretch_mode = TextureRect.STRETCH_SCALE
		skin_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(skin_rect)
	_puzzle_label(box, Vector2(0, 27), str(cfg.get("title", "Radyonun kabloları")), 13, C_YELLOW, pw)
	_puzzle_label(box, Vector2(0, ph - 21), str(cfg.get("sub", "Aynı renkteki uçları sürükleyip birleştir.")), 9, C_LIGHT, pw)
	var right_order: Array = [0, 1, 2, 3]
	while right_order == [0, 1, 2, 3]:
		right_order.shuffle()
	var lpos: Array = []
	var rpos: Array = []
	for i in 4:
		# Kablo uçları soketlerden çıkar (sol soket x 14, sağ soket x pw-14).
		var y := roundf(62.5 + i * 36.2)
		var ry := roundf(62.5 + right_order.find(i) * 36.2)
		var tl := _art("ui/kablo/" + str(cnames[i]) + "_sol")
		var tr := _art("ui/kablo/" + str(cnames[i]) + "_sag")
		if tl and tr:
			# Fişin metal ucu sokete girer; kablo, fişin çıplak telinden hemen önce başlar.
			var pl := TextureRect.new()
			pl.texture = tl
			pl.position = Vector2(6, y - 5)
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(pl)
			var pr := TextureRect.new()
			pr.texture = tr
			pr.position = Vector2(pw - 6 - tr.get_width(), ry - 5)
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(pr)
			lpos.append(Vector2(6 + 37, y + 0.5))
			rpos.append(Vector2(pw - 6 - tr.get_width() + 8, ry + 0.5))
		else:
			lpos.append(Vector2(38, y))
			rpos.append(Vector2(pw - 38, ry))
			_child_rect(box, Vector2(12, y - 3), Vector2(26, 6), cols[i])
			_child_rect(box, Vector2(pw - 38, ry - 3), Vector2(26, 6), cols[i])
	var lines: Array = []
	for i in 4:
		var ln := Line2D.new()
		ln.width = 5.0
		ln.default_color = cols[i]
		var wt := _art("ui/kablo/" + str(cnames[i]) + "_kablo")
		if wt:
			ln.texture = wt
			ln.texture_mode = Line2D.LINE_TEXTURE_TILE
			ln.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ln.width = float(wt.get_height())
			ln.default_color = Color.WHITE
		ln.visible = false
		box.add_child(ln)
		lines.append(ln)
	var done: Array = [false, false, false, false]
	# Başta kablolar karışık: sarı kırmızının soketinde, kırmızı morun soketinde; mavi ve mor boşta.
	# wrong[i] = i. kablonun yanlış takılı olduğu sağ soket (-1 boşta).
	var wrong: Array = [3, -1, 0, -1]
	for i in 4:
		if int(wrong[i]) >= 0:
			var wl: Line2D = lines[i]
			wl.points = PackedVector2Array([lpos[i], rpos[int(wrong[i])]])
			wl.visible = true
	var drag := [-1]
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = (ev as InputEventMouseButton).position
			if (ev as InputEventMouseButton).pressed:
				for i in 4:
					if not done[i] and (mp.distance_to(lpos[i]) < 16.0 or Rect2(4, lpos[i].y - 8, 44, 16).has_point(mp)):
						wrong[i] = -1   # yanlış takılıysa tutunca soketten çıkar
						drag[0] = i
						var ln: Line2D = lines[i]
						ln.points = PackedVector2Array([lpos[i], mp])
						ln.visible = true
						_sfx("click")
			elif drag[0] >= 0:
				var i: int = drag[0]
				drag[0] = -1
				var ln: Line2D = lines[i]
				if mp.distance_to(rpos[i]) < 18.0:
					# O sokette yanlış bir kablo takılıysa fırlar, boşa düşer.
					for k in 4:
						if int(wrong[k]) == i:
							wrong[k] = -1
							(lines[k] as Line2D).visible = false
					done[i] = true
					ln.points = PackedVector2Array([lpos[i], rpos[i]])
					_sfx("pickup")
					if not done.has(false):
						_sfx("solve")
						var tw := layer.create_tween()
						tw.tween_interval(0.7)
						tw.tween_callback(func():
							_close_puzzle(layer)
							ok.call())
				else:
					ln.visible = false
					for j in 4:
						if mp.distance_to(rpos[j]) < 18.0:
							_sfx("wrong")
		elif ev is InputEventMouseMotion and drag[0] >= 0:
			var i: int = drag[0]
			var ln: Line2D = lines[i]
			ln.points = PackedVector2Array([lpos[i], (ev as InputEventMouseMotion).position]))


# ---------------------------------------------------------------- şifre paneli

## Şifre şakaları: doğru olmayan ama komik denemelere Oscar'la Maya laf atar.
## Vakanın kilidinde "tries": {"PASSWORD": [[kim, söz], ...]}, "#3" = üçüncü yanlışta; "intro" = panel açılınca.
## Rakamlı her kilitte CODE_TRIES de geçer; "alone": true ise (Maya odada yok) CODE_TRIES_ALONE.
const CODE_TRIES := {
	"0000": [["Maya", "Fabrika ayarı. Pek sana göre."], ["Oscar", "Bazı insanlar hiç değiştirmez."]],
	"1234": [["Maya", "Kim kasasına 1234 koyar?"], ["Oscar", "Ben."], ["Maya", "Senin kasan yok."], ["Oscar", "Artık yok."]],
	"4321": [["Oscar", "Bir de tersten denedim."], ["Maya", "Dâhice."]],
	"1111": [["Maya", "Çevirmeye üşendin, değil mi?"], ["Oscar", "Parmaklarım sigortalı değil."]],
	"9999": [["Oscar", "On bin ihtimalin birini eledim."], ["Maya", "Sabaha biter o zaman."]],
	"0007": [["Oscar", "Penn. Oscar Penn."], ["Maya", "Kasa etkilenmedi. Ben de."]],
	"1998": [["Oscar", "Elim kendiliğinden o yıla gitti."], ["Maya", "Geri gel, Penn."]],
}
const CODE_TRIES_ALONE := {
	"1234": [["Oscar", "1234. İyi ki Maya görmedi."]],
	"4321": [["Oscar", "Bir de tersten denedim. Kimseye anlatmam."]],
	"1111": [["Oscar", "Dört tane bir. Kilit bana acıdı."]],
	"9999": [["Oscar", "On bin ihtimalin birini eledim. Güzel tempo."]],
	"0007": [["Oscar", "Penn. Oscar Penn. Çekmece etkilenmedi."]],
	"1998": [["Oscar", "Elim kendiliğinden o yıla gitti. Geri çektim."]],
}
var code_fails := 0


## Bu denemenin şakası varsa ekranın üstünde oynatır. count: yanlış sayılsın mı (çarklı kilitte sayılmaz).
func _code_try(layer: Control, cfg: Dictionary, typed: String, count: bool = true) -> bool:
	if count:
		code_fails += 1
	var own: Dictionary = cfg.get("tries", {})
	var common: Dictionary = CODE_TRIES_ALONE if bool(cfg.get("alone", false)) else CODE_TRIES
	var lines: Array = own.get(typed, common.get(typed, []))
	if lines.is_empty() and count:
		lines = own.get("#%d" % code_fails, [])
	if lines.is_empty():
		return false
	_code_say(layer, lines)
	return true


## Şifre ekranında laf atma: normal diyalog kutusu ve büyük portreler panelin önüne gelir, bitince panel sürer.
var code_talk := false

func _code_say(_layer: Control, lines: Array) -> void:
	if lines.is_empty() or code_talk:
		return
	code_talk = true
	var keep := current_npc
	current_npc = ""
	var guard := _child_rect(ui_root, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color(0, 0, 0, 0.45))
	guard.mouse_filter = Control.MOUSE_FILTER_STOP
	guard.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_advance())
	var front: Array = [big_portraits["left"]["root"], big_portraits["right"]["root"], dialog_panel]
	var old: Array = front.map(func(n): return (n as Control).get_index())
	for n in front:
		ui_root.move_child(n, ui_root.get_child_count() - 1)
	play_lines(lines, func():
		_close_dialog()
		for i in front.size():
			ui_root.move_child(front[i], old[i])
		guard.queue_free()
		current_npc = keep
		code_talk = false
		busy = true)


## Rakamlı kilit / kasa / bilgisayar şifresi. cfg: {answer, title, sub, wrong, style}.
## Rakamsa kasa tuş takımı (çelik panel, kırmızı ekran), harfse eski bilgisayar (monitör + Q klavye).
## style "pc" / "kasa" zorlar. art/ui/panel_<style>.png varsa kutunun arkasına konur.
func _open_code(cfg: Dictionary, ok: Callable, cancel: Callable) -> void:
	busy = true
	code_fails = 0
	var answer := str(cfg.get("answer", "")).to_upper().replace(" ", "")   # şifreler Türkçe harfsiz (A-Z, 0-9)
	var digits := answer.is_valid_int()
	var style := str(cfg.get("style", "kasa" if digits else "pc"))
	# Çizimler geldiyse: bilgisayarda gerçek monitör ekranı, kasada çevrilen kadran.
	if style == "pc" and _art("ui/monitor") != null:
		_open_monitor(cfg, answer, ok, cancel)
		return
	if style == "kasa" and digits and _art("ui/kasa_kapak") != null and _art("ui/kasa_kadran") != null:
		_open_dial(cfg, answer, ok, cancel)
		return
	if style == "cekmece" and digits:
		_open_wheels(cfg, answer, ok, cancel)
		return
	var layer := _puzzle_layer()
	_notes_button(layer)
	var pw := 250.0 if digits else 384.0
	var ph := 270.0 if digits else 276.0
	var box := _puzzle_box(layer, pw, ph, Color("#8d8f92") if digits else Color("#b9b096"))
	box.color = Color("#3f4448") if digits else Color("#2b2723")
	var skin := _art("ui/panel_" + style)
	if skin:
		var skin_rect := TextureRect.new()
		skin_rect.texture = skin
		skin_rect.size = Vector2(pw, ph)
		skin_rect.stretch_mode = TextureRect.STRETCH_SCALE
		skin_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(skin_rect)
	var scr_bg := Color("#2a0c0a") if digits else Color("#0f170e")
	var scr_fg := Color("#ff6a45") if digits else Color("#9fe870")
	var sub: Label
	var shown: Label
	var screen: ColorRect
	if digits:
		_puzzle_label(box, Vector2(0, 8), str(cfg.get("title", "Kasa")), 13, C_YELLOW, pw)
		sub = _puzzle_label(box, Vector2(14, 28), str(cfg.get("sub", "")), 9, C_LIGHT, pw - 28)
		screen = _child_rect(box, Vector2(36, 72), Vector2(pw - 72, 26), scr_bg)
		shown = _puzzle_label(screen, Vector2(0, 4), "", 14, scr_fg, pw - 72)
	else:
		# Monitör: bej çerçeve, içinde yeşil ekran; başlık, açıklama ve yazılan şifre ekranda.
		var bezel := _child_rect(box, Vector2(18, 8), Vector2(pw - 36, 118), Color("#cfc7aa"))
		screen = _child_rect(bezel, Vector2(10, 8), Vector2(bezel.size.x - 20, 102), scr_bg)
		_puzzle_label(screen, Vector2(0, 5), str(cfg.get("title", "Şifre")), 12, scr_fg, screen.size.x)
		sub = _puzzle_label(screen, Vector2(10, 22), str(cfg.get("sub", "")), 9, Color(scr_fg, 0.75), screen.size.x - 20)
		shown = _puzzle_label(screen, Vector2(0, 76), "", 14, scr_fg, screen.size.x)
	var typed := [""]
	var refresh := func() -> void:
		var t: String = typed[0]
		var s := ""
		for i in answer.length():
			s += (t[i] if i < t.length() else "_") + " "
		shown.text = s.strip_edges()
	var check := func() -> void:
		if typed[0] == answer:
			_sfx("kasa_acilis" if style == "kasa" and sfx.has("kasa_acilis") else "solve")
			shown.add_theme_color_override("font_color", C_YELLOW)
			var tw := layer.create_tween()
			tw.tween_interval(0.6)
			tw.tween_callback(func():
				_close_puzzle(layer)
				ok.call())
		else:
			_sfx("wrong")
			_shake(screen)
			if not _code_try(layer, cfg, typed[0]):
				_set_label_text(sub, str(cfg.get("wrong", "Olmadı.")))
			typed[0] = ""
			refresh.call()
	var press := func(ch: String) -> void:
		if typed[0].length() < answer.length():
			typed[0] += ch
			_code_key_sfx(style)
			refresh.call()
			if typed[0].length() == answer.length():
				check.call()
	var back := func() -> void:
		if typed[0].length() > 0:
			typed[0] = typed[0].substr(0, typed[0].length() - 1)
			_sfx("click")
			refresh.call()
	var quit := func() -> void:
		_close_puzzle(layer)
		cancel.call()
	if digits:
		# Kasa tuş takımı: pirinç tuşlar.
		var keys_list := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "<", "0", "x"]
		for i in keys_list.size():
			var k: String = keys_list[i]
			var label := k
			if k == "<":
				label = "Sil"
			elif k == "x":
				label = "Çık"
			var bpos := Vector2(pw / 2.0 - 76 + (i % 3) * 52, 110 + (i / 3) * 38)
			_key_cap(box, bpos, Vector2(48, 32), label, Color("#b8924a"), Color("#2a1d0c"), func():
				if k == "<":
					back.call()
				elif k == "x":
					quit.call()
				else:
					press.call(k))
	else:
		# Klavye: düz Q dizilimi (Türkçe harf yok; şifreler de A-Z), açık renk tuşlar.
		var base := _child_rect(box, Vector2(10, 134), Vector2(pw - 20, 104), Color("#45403a"))
		var rows := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
		for r in rows.size():
			var row: String = rows[r]
			var n := row.length() + (1 if r == 2 else 0)
			var x0 := (base.size.x - n * 29.0 + 3.0) / 2.0
			for i in row.length():
				var k: String = row[i]
				_key_cap(base, Vector2(x0 + i * 29.0, 8 + r * 31), Vector2(26, 26), k, Color("#e6dfcc"), Color("#2a2622"), func(): press.call(k))
			if r == 2:
				_key_cap(base, Vector2(x0 + row.length() * 29.0, 8 + r * 31), Vector2(40, 26), "Sil", Color("#b9a98a"), Color("#2a2622"), back)
		_puzzle_button(box, Vector2(pw / 2.0 - 40, ph - 32), Vector2(80, 24), "Vazgeç", quit)
	refresh.call()
	puzzle_key = func(key: InputEventKey) -> void:
		if key.keycode == KEY_ESCAPE:
			quit.call()
		elif key.keycode == KEY_BACKSPACE:
			back.call()
		elif key.unicode > 32:
			var ch := String.chr(key.unicode).to_upper()
			var ok_ch := ch.is_valid_int() if digits else (ch.length() == 1 and ch >= "A" and ch <= "Z")
			if ok_ch:
				press.call(ch)


## Monitör: art/ui/monitor.png (Gemini, boş siyah ekranlı eski CRT). Ekranın içine yeşil yazı:
## "PASSWORD:" ve yazılan şifre, yanıp sönen imleç, tarama çizgileri. Klavyeden yazılır.
## Ekranın resimdeki yeri MONITOR_SCREEN (resim boyuna oranla).
const MONITOR_SCREEN := Rect2(0.25, 0.24, 0.51, 0.5)

func _open_monitor(cfg: Dictionary, answer: String, ok: Callable, cancel: Callable) -> void:
	busy = true
	var tex := _art("ui/monitor")
	var layer := _puzzle_layer(0.8)
	_notes_button(layer)
	var k := minf(360.0 / tex.get_width(), 248.0 / tex.get_height())
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	var p0 := Vector2(roundf((VIEW_W - sz.x) / 2.0), roundf((VIEW_H - sz.y) / 2.0) - 20.0)
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	img.position = p0
	img.size = sz
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(img)
	var sr := Rect2(p0 + MONITOR_SCREEN.position * sz, MONITOR_SCREEN.size * sz)
	var screen := Control.new()
	screen.position = sr.position
	screen.size = sr.size
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	var green := Color("#9fe870")
	var title := _puzzle_label(screen, Vector2(0, 8), str(cfg.get("screen_title", "SECURITY SYSTEM")), 11, Color(green, 0.85), sr.size.x)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prompt_lb := _puzzle_label(screen, Vector2(12, sr.size.y * 0.42), "PASSWORD:", 13, green)
	var typed_lb := _puzzle_label(screen, Vector2(12, sr.size.y * 0.42 + 18), "", 15, green)
	var msg := _puzzle_label(screen, Vector2(12, sr.size.y - 22), "", 10, Color(green, 0.8))
	var tyf := _type_font()
	if tyf:
		for lbx in [title, prompt_lb, typed_lb, msg]:
			(lbx as Label).add_theme_font_override("font", tyf)
	# Tarama çizgileri: her 3 pikselde bir koyu ince çizgi.
	var yy := 0.0
	while yy < sr.size.y:
		_child_rect(screen, Vector2(0, yy), Vector2(sr.size.x, 1), Color(0, 0, 0, 0.22))
		yy += 3.0
	var hint := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 6), str(cfg.get("sub", "")), 10, C_PALE, VIEW_W)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys_lb := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 24), "Klavyeden yaz  ·  Enter: gir  ·  Esc: vazgeç", 9, Color(C_LIGHT, 0.7), VIEW_W)
	keys_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var typed := [""]
	var blink := [0.0]
	var locked := [false]
	var refresh := func() -> void:
		var cur := "_" if fmod(blink[0], 1.0) < 0.5 else " "
		typed_lb.text = "> " + str(typed[0]) + cur
	puzzle_tick = func(delta: float) -> void:
		blink[0] += delta
		refresh.call()
	var quit := func() -> void:
		_close_puzzle(layer)
		cancel.call()
	var submit := func() -> void:
		if locked[0] or str(typed[0]) == "":
			return
		if str(typed[0]) == answer:
			locked[0] = true
			_sfx("solve")
			msg.text = "ACCESS GRANTED"
			var tw := layer.create_tween()
			tw.tween_interval(0.8)
			tw.tween_callback(func():
				_close_puzzle(layer)
				ok.call())
		else:
			_sfx("wrong")
			_shake(screen)
			msg.text = "ACCESS DENIED"
			if not _code_try(layer, cfg, str(typed[0])):
				_set_label_text(hint, str(cfg.get("wrong", "Olmadı.")))
			typed[0] = ""
	puzzle_key = func(key: InputEventKey) -> void:
		if locked[0]:
			return
		if key.keycode == KEY_ESCAPE:
			quit.call()
		elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			submit.call()
		elif key.keycode == KEY_BACKSPACE:
			if str(typed[0]).length() > 0:
				typed[0] = str(typed[0]).substr(0, str(typed[0]).length() - 1)
				_code_key_sfx("pc")
		elif key.unicode > 32 and str(typed[0]).length() < 12:
			var ch := String.chr(key.unicode).to_upper()
			if ch.length() == 1 and ((ch >= "A" and ch <= "Z") or ch.is_valid_int()):
				typed[0] = str(typed[0]) + ch
				msg.text = ""
				_code_key_sfx("pc")
	refresh.call()
	_code_say(layer, cfg.get("intro", []))


## Kadranlı kasa: art/ui/kasa_kapak.png (kasa kapısı) + art/ui/kasa_kadran.png (rakamsız düğme, şeffaf).
## Rakamlar 0-9 düğmeyle birlikte döner; üstteki işaretin altındaki rakam seçilir.
## Sağ/sol ok, A/D ya da fare tekerleği: bir rakam çevirir. Enter / boşluk / düğmeye tık: rakamı kilitler.
const DIAL_CENTER := Vector2(0.498, 0.5)   # düğmenin kapak resmindeki yeri (orana göre)
const DIAL_SIZE := 0.31                  # düğme çapı / kapak genişliği

func _open_dial(cfg: Dictionary, answer: String, ok: Callable, cancel: Callable) -> void:
	busy = true
	var door := _art("ui/kasa_kapak")
	# Rakamları çizimde olan kadran (art/ui/kasa_kadran_rakamli.png) varsa o kullanılır, kod rakam yazmaz.
	var knob_num := _art("ui/kasa_kadran_rakamli")
	var knob := knob_num if knob_num != null else _art("ui/kasa_kadran")
	var layer := _puzzle_layer(0.8)
	_notes_button(layer)
	var k := minf(280.0 / door.get_width(), 272.0 / door.get_height())
	var sz := Vector2(door.get_width(), door.get_height()) * k
	var p0 := Vector2(roundf((VIEW_W - sz.x) / 2.0), roundf((VIEW_H - sz.y) / 2.0) - 12.0)
	var dimg := TextureRect.new()
	dimg.texture = door
	dimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dimg.stretch_mode = TextureRect.STRETCH_SCALE
	dimg.position = p0
	dimg.size = sz
	dimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dimg)
	var d := sz.x * DIAL_SIZE
	var center := p0 + DIAL_CENTER * sz
	var rot := Control.new()
	rot.size = Vector2(d, d)
	rot.position = center - Vector2(d, d) / 2.0
	rot.pivot_offset = Vector2(d, d) / 2.0
	rot.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rot)
	var kimg := TextureRect.new()
	kimg.texture = knob
	kimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	kimg.stretch_mode = TextureRect.STRETCH_SCALE
	kimg.size = Vector2(d, d)
	kimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rot.add_child(kimg)
	# Rakamlar düğmenin dış halkasında, düğmeyle birlikte döner.
	for i in (0 if knob_num != null else 10):
		var a := deg_to_rad(i * 36.0 - 90.0)
		var r := d * 0.39
		var lb := _puzzle_label(rot, Vector2.ZERO, str(i), 11, Color("#f1e3b8"))
		lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 3)
		lb.size = Vector2(16, 14)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.position = Vector2(d, d) / 2.0 + Vector2(cos(a), sin(a)) * r - Vector2(8, 7)
		lb.pivot_offset = Vector2(8, 7)
		lb.rotation = deg_to_rad(i * 36.0)
	# Sabit işaret: düğmenin tepesinde küçük kırmızı üçgen.
	var mark := Polygon2D.new()
	mark.polygon = PackedVector2Array([Vector2(-5, -7), Vector2(5, -7), Vector2(0, 1)])
	mark.color = Color("#c8402e")
	mark.position = center - Vector2(0, d / 2.0 + 1.0)
	layer.add_child(mark)
	var shown := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 4), "", 15, C_YELLOW, VIEW_W)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 24), str(cfg.get("sub", "")), 9, C_LIGHT, VIEW_W)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys_lb := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 40), "Ok tuşları / tekerlek: çevir  ·  Enter ya da düğmeye tıkla: rakamı seç  ·  Esc: vazgeç", 8, Color(C_LIGHT, 0.7), VIEW_W)
	keys_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var digit := [0]
	var typed := [""]
	var locked := [false]
	var refresh := func() -> void:
		var t: String = typed[0]
		var s2 := ""
		for i in answer.length():
			s2 += (t[i] if i < t.length() else "_") + " "
		shown.text = s2.strip_edges()
	var turn := func(step: int) -> void:
		if locked[0]:
			return
		digit[0] = (int(digit[0]) + step + 10) % 10
		# Kadran tıkırtısı (sfx/kadran_tik), yoksa tuş bipi. Her tıkta ton azıcık değişir.
		var tn := "kadran_tik" if sfx.has("kadran_tik") else ("kasa_tus" if sfx.has("kasa_tus") else "click")
		if sfx.has(tn):
			var ta: AudioStreamPlayer = sfx[tn]
			ta.pitch_scale = randf_range(0.95, 1.05)
			ta.play()
		var tw := rot.create_tween()
		# Rakam i tepeye gelsin: düğme -36*i derece döner.
		var target := deg_to_rad(-36.0 * int(digit[0]))
		var cur := rot.rotation
		while target - cur > PI:
			target -= TAU
		while cur - target > PI:
			target += TAU
		tw.tween_property(rot, "rotation", target, 0.08)
	var quit := func() -> void:
		_close_puzzle(layer)
		cancel.call()
	var pick := func() -> void:
		if locked[0]:
			return
		typed[0] = str(typed[0]) + str(digit[0])
		_sfx("kadran_sec" if sfx.has("kadran_sec") else "click")
		refresh.call()
		if str(typed[0]).length() < answer.length():
			return
		if str(typed[0]) == answer:
			locked[0] = true
			_sfx("kasa_acilis" if sfx.has("kasa_acilis") else "solve")
			shown.add_theme_color_override("font_color", Color("#9fe870"))
			var tw := layer.create_tween()
			tw.tween_property(rot, "rotation", rot.rotation + TAU, 0.6)
			tw.tween_interval(0.6)
			tw.tween_callback(func():
				_close_puzzle(layer)
				ok.call())
		else:
			_sfx("wrong")
			_shake(rot)
			if not _code_try(layer, cfg, str(typed[0])):
				_set_label_text(hint, str(cfg.get("wrong", "Olmadı.")))
			typed[0] = ""
			var tw2 := layer.create_tween()
			tw2.tween_interval(0.5)
			tw2.tween_callback(refresh)
	rot.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			turn.call(1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			turn.call(-1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			pick.call())
	_puzzle_button(layer, Vector2(p0.x - 34, center.y - 12), Vector2(28, 24), "<", func(): turn.call(-1))
	_puzzle_button(layer, Vector2(p0.x + sz.x + 6, center.y - 12), Vector2(28, 24), ">", func(): turn.call(1))
	puzzle_key = func(key: InputEventKey) -> void:
		match key.keycode:
			KEY_ESCAPE:
				quit.call()
			KEY_LEFT, KEY_A:
				turn.call(-1)
			KEY_RIGHT, KEY_D:
				turn.call(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				pick.call()
	refresh.call()


## Çekmece/dosya dolabı: çarklı şifre kilidi. Her çark yukarı/aşağı çevrilir (tık, tekerlek, ok tuşları);
## doğru sıra tutunca kendiliğinden açılır. Arkada art/ui/cekmece_kilit.png varsa o çizim (çekmece önü),
## çarklar çizimdeki kilit penceresine oturur: cfg "wheel_rect" [x, y, w, h] (resme oranla), yoksa ortada.
func _open_wheels(cfg: Dictionary, answer: String, ok: Callable, cancel: Callable) -> void:
	busy = true
	var n := answer.length()
	var layer := _puzzle_layer(0.8)
	_notes_button(layer)
	var art := _art("ui/cekmece_kilit")
	var sz := Vector2(300, 200)
	if art:
		var k := minf(320.0 / art.get_width(), 250.0 / art.get_height())
		sz = Vector2(art.get_width(), art.get_height()) * k
	var p0 := Vector2(roundf((VIEW_W - sz.x) / 2.0), roundf((VIEW_H - sz.y) / 2.0) - 14.0)
	if art:
		var im := TextureRect.new()
		im.texture = art
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_SCALE
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if art.get_width() > sz.x * 1.5 else CanvasItem.TEXTURE_FILTER_NEAREST
		im.position = p0
		im.size = sz
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(im)
	else:
		_child_rect(layer, p0 - Vector2(2, 2), sz + Vector2(4, 4), Color("#5d6166"))
		_child_rect(layer, p0, sz, Color("#8d9196"))
		_child_rect(layer, p0 + Vector2(sz.x / 2.0 - 40, 18), Vector2(80, 10), Color("#55595e"))
	var wr: Array = cfg.get("wheel_rect", [0.368, 0.567, 0.262, 0.115] if art else [0.3, 0.38, 0.4, 0.24])
	var area := Rect2(p0 + Vector2(float(wr[0]), float(wr[1])) * sz, Vector2(float(wr[2]), float(wr[3])) * sz)
	if not art:
		_child_rect(layer, area.position - Vector2(3, 3), area.size + Vector2(6, 6), Color("#a8873e"))
		_child_rect(layer, area.position - Vector2(1, 1), area.size + Vector2(2, 2), Color("#2a2420"))
	var vals: Array = []
	var labels: Array = []
	var strips: Array = []
	var sel := [0]
	var locked := [false]
	var ww := area.size.x / n
	var marks: Array = []
	var step_h := 15.0
	var mid_y := (area.size.y - 16.0) / 2.0
	for i in n:
		vals.append(0)
		# Kaydırmalı çark: gümüş silindir, ortada büyük rakam, üstte/altta komşu rakamlar yarım görünür.
		var cell := _child_rect(layer, area.position + Vector2(i * ww + 1, 0), Vector2(ww - 2, area.size.y), Color("#c9ccce"))
		cell.clip_contents = true
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var strip := Control.new()
		strip.size = cell.size
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(strip)
		var trio: Array = []
		for k2 in 3:
			var col := Color("#1d1712") if k2 == 1 else Color("#6f7275")
			var lb := _puzzle_label(strip, Vector2(0, mid_y + (k2 - 1) * step_h), "0", 14 if k2 == 1 else 12, col, cell.size.x)
			trio.append(lb)
		labels.append(trio)
		strips.append(strip)
		# Silindir gölgesi: üst ve alt kenarlar koyu, ortada ince parlak çizgi.
		var sh_top := _child_rect(cell, Vector2.ZERO, Vector2(cell.size.x, 5), Color(0, 0, 0, 0.35))
		sh_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh_bot := _child_rect(cell, Vector2(0, cell.size.y - 5), Vector2(cell.size.x, 5), Color(0, 0, 0, 0.35))
		sh_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mk := _child_rect(layer, area.position + Vector2(i * ww + 3, area.size.y + 4), Vector2(ww - 6, 2), C_YELLOW)
		marks.append(mk)
	var hint := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 6), str(cfg.get("sub", "")), 9, C_LIGHT, VIEW_W)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys_lb := _puzzle_label(layer, Vector2(0, p0.y + sz.y + 22), "Çarka tıkla ya da tekerlekle çevir  ·  ok tuşları: seç / çevir  ·  Esc: vazgeç", 8, Color(C_LIGHT, 0.7), VIEW_W)
	keys_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_lb := _puzzle_label(layer, Vector2(0, p0.y - 18), str(cfg.get("title", "Kilit")), 13, C_YELLOW, VIEW_W)
	title_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var refresh := func() -> void:
		for i in n:
			var trio: Array = labels[i]
			for k2 in 3:
				(trio[k2] as Label).text = str((int(vals[i]) + k2 - 1 + 10) % 10)
			(marks[i] as ColorRect).visible = i == int(sel[0])
	var check := func() -> void:
		var t := ""
		for v in vals:
			t += str(v)
		if t != answer:
			_code_try(layer, cfg, t, false)
			return
		locked[0] = true
		_sfx("anahtar" if sfx.has("anahtar") else "solve")
		for trio in labels:
			((trio as Array)[1] as Label).add_theme_color_override("font_color", Color("#2f7a2a"))
		var tw := layer.create_tween()
		tw.tween_interval(0.9)
		tw.tween_callback(func():
			_close_puzzle(layer)
			ok.call())
	var roll := func(i: int, step: int) -> void:
		if locked[0]:
			return
		sel[0] = i
		vals[i] = (int(vals[i]) + step + 10) % 10
		var tn := "kadran_tik" if sfx.has("kadran_tik") else "click"
		if sfx.has(tn):
			var ta: AudioStreamPlayer = sfx[tn]
			ta.pitch_scale = randf_range(1.05, 1.2)
			ta.play()
		# Çark kayar: yeni rakam alttan (ya da üstten) gelip ortaya oturur.
		var strip: Control = strips[i]
		strip.position.y = step_h * step
		strip.create_tween().tween_property(strip, "position:y", 0.0, 0.1)
		refresh.call()
		check.call()
	for i in n:
		var idx := i
		var cell: Control = (strips[i] as Control).get_parent()
		cell.gui_input.connect(func(ev: InputEvent) -> void:
			var mb := ev as InputEventMouseButton
			if mb == null or not mb.pressed:
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_LEFT:
				roll.call(idx, 1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_RIGHT:
				roll.call(idx, -1))
	var quit := func() -> void:
		_close_puzzle(layer)
		cancel.call()
	_puzzle_button(layer, Vector2(VIEW_W / 2.0 - 40, p0.y + sz.y + 36), Vector2(80, 18), "Vazgeç", quit)
	puzzle_key = func(key: InputEventKey) -> void:
		match key.keycode:
			KEY_ESCAPE:
				quit.call()
			KEY_LEFT, KEY_A:
				sel[0] = (int(sel[0]) - 1 + n) % n
				refresh.call()
			KEY_RIGHT, KEY_D:
				sel[0] = (int(sel[0]) + 1) % n
				refresh.call()
			KEY_UP, KEY_W:
				roll.call(int(sel[0]), 1)
			KEY_DOWN, KEY_S:
				roll.call(int(sel[0]), -1)
	refresh.call()


## Bant makinesi (V2): makara takılı makine (art/items/bant_makinesi.png) büyük görünür, makaralar döner.
## Geri sar / Oynat / İleri sar / Dur düğmeleri çizimin üstünde. Bant oynarken altta duyulan yazı çıkar.
## İlk dinlemede silah sesinden sonra Oscar şüphelenir; görev: bandı silahtan hemen önceki kesikte durdurmak.
## cfg: {segments: [{from, to, text, sfx?, voice?}], splice: [başla, bit], length, first_note, task, wrong, win}
const TAPE_BTN := [Rect2(132, 390, 34, 32), Rect2(170, 390, 32, 32), Rect2(208, 390, 34, 32), Rect2(245, 390, 33, 32)]
const TAPE_COUNTER := Rect2(370, 393, 50, 25)
const TAPE_REELS := [Vector2(160, 150), Vector2(412, 150)]
const TAPE_REEL_R := 116.0

func _open_tape(cfg: Dictionary, ok: Callable, cancel: Callable) -> void:
	var tex := _art("items/bant_makinesi")
	if tex == null:
		ok.call()
		return
	busy = true
	var layer := _puzzle_layer(0.85)
	var k := 232.0 / tex.get_height()
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	var p0 := Vector2(roundf((VIEW_W - sz.x) / 2.0), BAR_H + 4.0)
	var u := k * tex.get_width() / 576.0
	var mimg := TextureRect.new()
	mimg.texture = tex
	mimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mimg.stretch_mode = TextureRect.STRETCH_SCALE
	mimg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mimg.position = p0
	mimg.size = sz
	mimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(mimg)
	# Dönen makaralar: aynı resmin makara bölgesi, daire maskeli kopya olarak üstte döner.
	var mask := Shader.new()
	mask.code = "shader_type canvas_item;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); if (distance(UV, vec2(0.5)) > 0.5) { c.a = 0.0; } COLOR = c; }"
	var reels: Array = []
	for rc in TAPE_REELS:
		var at := AtlasTexture.new()
		at.atlas = tex
		var src_k := tex.get_width() / 576.0
		at.region = Rect2((Vector2(rc) - Vector2(TAPE_REEL_R, TAPE_REEL_R)) * src_k, Vector2(TAPE_REEL_R, TAPE_REEL_R) * 2.0 * src_k)
		var r := TextureRect.new()
		r.texture = at
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.size = Vector2(TAPE_REEL_R, TAPE_REEL_R) * 2.0 * u
		r.position = p0 + (Vector2(rc) - Vector2(TAPE_REEL_R, TAPE_REEL_R)) * u
		r.pivot_offset = r.size / 2.0
		var mat := ShaderMaterial.new()
		mat.shader = mask
		r.material = mat
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(r)
		reels.append(r)
	# Sayaç: çizimdeki pencerenin üstüne yazılır.
	var cr: Rect2 = TAPE_COUNTER
	var counter_bg := _child_rect(layer, p0 + cr.position * u, cr.size * u, Color("#141414"))
	var counter := _puzzle_label(counter_bg, Vector2(0, -1), "000", 9, Color("#f2f0e6"), cr.size.x * u)
	# Duyulan: makinenin altında, daktilo yazısıyla.
	var heard := _puzzle_label(layer, Vector2(30, p0.y + sz.y + 6), "", 10, C_PALE, VIEW_W - 60)
	var note := _puzzle_label(layer, Vector2(30, p0.y + sz.y + 36), str(cfg.get("intro", "Makara takılı. Oynat'a bas.")), 9, C_YELLOW, VIEW_W - 60)
	var keys_lb := _puzzle_label(layer, Vector2(0, VIEW_H - BAR_H - 14), "Boşluk ya da makineye tıkla: oynat / durdur  ·  Esc: çık", 8, Color(C_LIGHT, 0.7), VIEW_W)
	keys_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var segs: Array = cfg.get("segments", [])
	var length := float(cfg.get("length", 22.0))
	var sp: Array = cfg.get("splice", [14.2, 15.4])
	# mode: 0 dur, 1 oynat, -4 geri sar, 4 ileri sar
	var st := {"t": 0.0, "mode": 0, "heard_shot": false, "done": false, "seg": -1}
	var set_note := func(t: String) -> void:
		_set_label_text(note, t)
	var seg_at := func(t: float) -> int:
		for i in segs.size():
			var sd: Dictionary = segs[i]
			if t >= float(sd["from"]) and t < float(sd["to"]):
				return i
		return -1
	var set_mode := func(m: int) -> void:
		if bool(st["done"]):
			return
		var prev := int(st["mode"])
		st["mode"] = m
		_sfx("click")
		if m != 1:
			_play_voice("")
		# Basit kural (Berat 2026-12-11): bant kendiliğinden çalar; "tık" ya da hemen ardındaki
		# silah sesinde durdurmak yeter. Erken durdurursan bekler, kaçırırsan bant kendisi geri sarar.
		if m == 0 and prev == 1:
			var t := float(st["t"])
			if t >= float(sp[0]) - 0.3 and t <= float(sp[1]) + 1.2:
				st["done"] = true
				_set_label_text(heard, "")
				set_note.call(str(cfg.get("win", "Kesik!")))
				_sfx("deduce")
				var tw := layer.create_tween()
				tw.tween_interval(2.4)
				tw.tween_callback(func():
					_close_puzzle(layer)
					ok.call())
				return
			elif t < float(sp[0]):
				set_note.call(str(cfg.get("early", "Daha değil. Oynat'a bas, tık sesini bekle.")))
		if m == 1:
			st["seg"] = -1
	var btns := [func(): set_mode.call(-4 if int(st["mode"]) != -4 else 0), func(): set_mode.call(1 if int(st["mode"]) != 1 else 0), func(): set_mode.call(4 if int(st["mode"]) != 4 else 0), func(): set_mode.call(0)]
	for bi in 4:
		var br: Rect2 = TAPE_BTN[bi]
		var hot := Control.new()
		hot.position = p0 + br.position * u
		hot.size = br.size * u
		hot.mouse_filter = Control.MOUSE_FILTER_STOP
		hot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		layer.add_child(hot)
		var cb: Callable = btns[bi]
		hot.gui_input.connect(func(ev: InputEvent) -> void:
			var mb := ev as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				cb.call())
	var whole := Control.new()
	whole.position = p0
	whole.size = sz
	whole.mouse_filter = Control.MOUSE_FILTER_PASS
	whole.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	layer.add_child(whole)
	layer.move_child(whole, mimg.get_index() + 1)
	whole.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			(btns[1] as Callable).call())
	var quit := func() -> void:
		_play_voice("")
		_close_puzzle(layer)
		cancel.call()
	# Makine açılınca bant kendiliğinden çalmaya başlar.
	var auto := layer.create_tween()
	auto.tween_interval(0.8)
	auto.tween_callback(func():
		if int(st["mode"]) == 0 and float(st["t"]) == 0.0:
			set_mode.call(1))
	puzzle_tick = func(delta: float) -> void:
		var m := int(st["mode"])
		if m == 0 or bool(st["done"]):
			return
		var t0 := float(st["t"])
		var t := clampf(t0 + delta * m, 0.0, length)
		st["t"] = t
		for r in reels:
			(r as Control).rotation += delta * m * 2.2
		counter.text = "%03d" % int(t * 10.0)
		if t <= 0.0 or t >= length:
			st["mode"] = 0
			if t >= length and m == 1:
				_set_label_text(heard, "")
		if m != 1:
			_set_label_text(heard, "")
			return
		var si: int = seg_at.call(t)
		if si != int(st["seg"]):
			st["seg"] = si
			if si >= 0:
				var sd: Dictionary = segs[si]
				_set_label_text(heard, str(sd.get("text", "")))
				if sd.has("voice") and t - float(sd["from"]) < 0.5:
					_play_voice(str(sd["voice"]))
				elif sd.has("voice") and voice_player:
					_play_voice(str(sd["voice"]))
					voice_player.seek(t - float(sd["from"]))
				if sd.has("sfx"):
					_sfx(str(sd["sfx"]))
				if bool(sd.get("shot", false)) and not bool(st["heard_shot"]):
					st["heard_shot"] = true
			else:
				_set_label_text(heard, "")
		# Kaçırdı: bant silahtan biraz öncesine kendisi geri sarar ve yeniden çalar.
		if t > float(sp[1]) + 1.6:
			st["t"] = float(cfg.get("rewind_to", maxf(0.0, float(sp[0]) - 4.5)))
			st["seg"] = -1
			_play_voice("")
			_sfx("click")
			set_note.call(str(cfg.get("wrong", "Kaçırdın. Bant geri sarıldı.")))
	puzzle_key = func(key: InputEventKey) -> void:
		match key.keycode:
			KEY_ESCAPE:
				quit.call()
			KEY_LEFT, KEY_A:
				(btns[0] as Callable).call()
			KEY_RIGHT, KEY_D:
				(btns[2] as Callable).call()
			KEY_SPACE, KEY_ENTER:
				(btns[1] as Callable).call()
	_sfx("bant_tak")


## Şifre tuşu sesi: bilgisayarda klavye (sfx/klavye, klavye2), kasada tuş bipi (sfx/kasa_tus).
## Dosya yoksa eski sesler (daktilo / tık) çalar.
func _code_key_sfx(style: String) -> void:
	if style == "kasa":
		_sfx("kasa_tus" if sfx.has("kasa_tus") else "click")
		return
	if sfx.has("klavye"):
		var n := "klavye2" if (sfx.has("klavye2") and randf() < 0.5) else "klavye"
		var a: AudioStreamPlayer = sfx[n]
		a.pitch_scale = randf_range(0.94, 1.06)
		a.play()
	else:
		_key_click("x")


## Şifre panelinin tuşu: düz renkli, alt kenarı koyu (basılınca hafif iner).
func _key_cap(parent: Node, pos: Vector2, sz: Vector2, text: String, bg: Color, fg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	var f := _ui_font()
	if f:
		b.add_theme_font_override("font", f)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, fg)
	var mk := func(c: Color, down: bool) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.border_color = c.darkened(0.45)
		sb.set_border_width_all(1)
		sb.border_width_bottom = 1 if down else 3
		sb.set_corner_radius_all(3)
		sb.content_margin_top = 2 if down else 0
		return sb
	b.add_theme_stylebox_override("normal", mk.call(bg, false))
	b.add_theme_stylebox_override("hover", mk.call(bg.lightened(0.12), false))
	b.add_theme_stylebox_override("pressed", mk.call(bg.darkened(0.1), true))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- satranç şifresi

## Satranç tahtası şifresi: bazı karelere kurşun kalemle harf yazılmış.
## cfg: {title, sub, marks: {"c6": "F", ...}, order: ["c6", "a1", ...], wrong}.
## Oyuncu defterdeki kareleri sırayla tıklar; her doğru karede harf aşağıdaki şeride düşer.
func _open_chess(cfg: Dictionary, ok: Callable, cancel: Callable) -> void:
	busy = true
	var marks: Dictionary = cfg.get("marks", {})
	var order: Array = cfg.get("order", [])
	var layer := _puzzle_layer()
	var pw := 380.0
	var ph := 318.0
	var cell := 24.0
	var box := _puzzle_box(layer, pw, ph)
	_puzzle_label(box, Vector2(0, 6), str(cfg.get("title", "Satranç tahtası")), 13, C_YELLOW, pw)
	var sub := _puzzle_label(box, Vector2(10, 24), str(cfg.get("sub", "")), 9, C_LIGHT, pw - 20)
	var board := Vector2(28, 52)
	var files := "abcdefgh"
	var idx := [0]
	var out := [""]
	# Sağda defter: kareler sırayla, bulunan harf altında.
	var note := _child_rect(box, Vector2(board.x + cell * 8 + 18, board.y), Vector2(pw - (board.x + cell * 8 + 18) - 14, cell * 8), C_PAPER)
	_puzzle_label(note, Vector2(0, 4), "Benny'nin defteri", 9, C_DARK, note.size.x)
	var note_lines: Array = []
	for i in order.size():
		var lb := _puzzle_label(note, Vector2(10 + (i % 2) * 58, 22 + (i / 2) * 18), str(order[i]) + "  ?", 10, C_DARK)
		note_lines.append(lb)
	var screen := _child_rect(box, Vector2(20, board.y + cell * 8 + 18), Vector2(pw - 40, 24), Color("#141a12"))
	var shown := _puzzle_label(screen, Vector2(0, 3), "", 14, Color("#9fe870"), pw - 40)
	var refresh := func() -> void:
		var t := ""
		for i in order.size():
			t += (str(marks.get(str(order[i]), "?")) if i < idx[0] else "_") + " "
			(note_lines[i] as Label).text = str(order[i]) + "  " + (str(marks.get(str(order[i]), "?")) if i < idx[0] else "?")
		shown.text = t.strip_edges()
	var click := func(sq: String) -> void:
		if idx[0] >= order.size():
			return
		if sq == str(order[idx[0]]):
			idx[0] += 1
			_sfx("click")
			refresh.call()
			if idx[0] == order.size():
				_sfx("solve")
				shown.add_theme_color_override("font_color", C_YELLOW)
				var tw := layer.create_tween()
				tw.tween_interval(0.9)
				tw.tween_callback(func():
					_close_puzzle(layer)
					ok.call())
		else:
			_sfx("wrong")
			_shake(screen)
			_set_label_text(sub, str(cfg.get("wrong", "Olmadı. Defterdeki sırayla, baştan.")))
			idx[0] = 0
			refresh.call()
	for r in 8:
		for f in 8:
			var sq: String = files[f] + str(8 - r)
			var light := (f + r) % 2 == 0
			var c := _child_rect(box, board + Vector2(f * cell, r * cell), Vector2(cell, cell), Color("#d9c7a0") if light else Color("#8a6845"))
			c.mouse_filter = Control.MOUSE_FILTER_STOP
			c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if marks.has(sq):
				_puzzle_label(c, Vector2(3, 1), str(marks[sq]), 10, Color("#3a3a3a"))
			c.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.is_pressed() and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					click.call(sq))
	for f in 8:
		_puzzle_label(box, board + Vector2(f * cell + 8, cell * 8 + 1), files[f], 9, C_LIGHT)
	for r in 8:
		_puzzle_label(box, board + Vector2(-12, r * cell + 6), str(8 - r), 9, C_LIGHT)
	_puzzle_button(box, Vector2(pw - 92, ph - 30), Vector2(80, 24), "Vazgeç", func():
		_close_puzzle(layer)
		cancel.call())
	refresh.call()
	puzzle_key = func(key: InputEventKey) -> void:
		if key.keycode == KEY_ESCAPE:
			_close_puzzle(layer)
			cancel.call()


# ---------------------------------------------------------------- el çabukluğu

## Sahne ışığı: ortada yuvarlak bir ışık, dışı karanlık. El çabukluğu, tehlike ve vaka sonu ekranı kullanır.
func _iris(parent: Control) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec2 center = vec2(320.0, 150.0);
uniform vec2 screen = vec2(640.0, 360.0);
uniform float radius = 200.0;
uniform float soft = 40.0;
uniform float dark = 0.93;
uniform vec4 rim : source_color = vec4(0.0, 0.0, 0.0, 0.0);
void fragment() {
	float d = distance(UV * screen, center);
	float a = smoothstep(radius, radius + soft, d);
	float edge = smoothstep(radius - 6.0, radius, d) * (1.0 - smoothstep(radius, radius + soft * 0.8, d));
	COLOR = vec4(mix(vec3(0.02, 0.012, 0.01), rim.rgb, edge * rim.a), max(a * dark, edge * rim.a * 0.8));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("screen", Vector2(VIEW_W, VIEW_H))
	var c := _child_rect(parent, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color.WHITE)
	c.material = m
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


## Dünyadaki bir x'in ekrandaki yeri (kişinin gövde yüksekliğinde).
func _on_screen(x: float) -> Vector2:
	return get_viewport().get_canvas_transform() * Vector2(x, floor_y - 26.0 * char_scale)


## Karşımızdaki başka yere bakarken eşya onun yanından Oscar'ın yanına çekilir: basılı tut, sana dönerken bırak.
## cfg: {hits (yol uzunluğu, 3), item (çekilen şeyin çizimi), mark (kişinin adı), fail_lines, title}.
## Kişi verilmezse fail_lines'ın ilk konuşanı. art/ui/el_oscar.png gelirse eşyayı tutan el olarak çizilir.
func _open_sleight(cfg: Dictionary, ok: Callable) -> void:
	busy = true
	var fails: Array = cfg.get("fail_lines", [["Oscar", "Ha ha. Elim kaydı. Ceketinizde tüy vardı, onu alıyordum."]])
	var who := str(cfg.get("mark", fails[0][0] if not fails.is_empty() else ""))
	var speakers: Dictionary = data.get("speakers", {})
	var key := str(speakers.get(who, _npc_art(current_npc) if current_npc != "" else ""))
	var need := int(cfg.get("hits", 3))
	# Vaka "sleight_harder_flag": o bayrak varsa yol uzar (V5: Rook'u vuran Oscar'ın elleri titrer).
	var hf := str(data.get("sleight_harder_flag", ""))
	var shaky := hf != "" and flags.has(hf)
	var total := 0.9 + 0.75 * need + (0.9 if shaky else 0.0)
	var layer := _puzzle_layer(0.0)
	var iris := _iris(layer)
	iris.set_shader_parameter("center", Vector2(VIEW_W / 2.0, 226))
	iris.set_shader_parameter("radius", 60.0)
	iris.set_shader_parameter("soft", 250.0)
	iris.set_shader_parameter("dark", 0.95)
	# İki büyük portre: solda Oscar, sağda hedef.
	var bust := func(k: String, x: float, flip: bool) -> TextureRect:
		var t := TextureRect.new()
		var tex := _art(k) if k != "" else null
		if tex:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(0, 0, tex.get_width(), mini(BIG_PORTRAIT_ROWS, tex.get_height()))
			t.texture = at
		t.size = Vector2(32, BIG_PORTRAIT_ROWS) * 5.0
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.position = Vector2(x, VIEW_H - BAR_H - t.size.y)
		t.pivot_offset = Vector2(t.size.x / 2.0, t.size.y)
		t.flip_h = flip
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(t)
		return t
	var osc: TextureRect = bust.call("oscar", 34.0, not PLAYER_ART_FACES_RIGHT)
	var mark: TextureRect = bust.call(key, VIEW_W - 194.0, true)
	osc.modulate = Color(0.62, 0.56, 0.52)
	# Çekilen şey
	var from := Vector2(VIEW_W - 196.0, 262)
	var to := Vector2(196, 262)
	var path := Line2D.new()
	path.width = 1.0
	path.default_color = Color(C_YELLOW, 0.28)
	var bend := func(t: float) -> Vector2:
		return from.lerp(to, t) + Vector2(0, 26.0 * sin(t * PI))
	for i in 25:
		path.add_point(bend.call(i / 24.0))
	layer.add_child(path)
	var thing := Control.new()
	thing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(thing)
	var itex := _art("items/" + str(cfg.get("item", ""))) if str(cfg.get("item", "")) != "" else null
	if itex == null:
		itex = _art("ui/el_esya")
	if itex:
		var ti := TextureRect.new()
		ti.texture = itex
		ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ti.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ti.size = Vector2(66, 66)
		ti.position = -ti.size / 2.0
		ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thing.add_child(ti)
	else:
		for sp in [[Vector2(-9, -1), Vector2(18, 2)], [Vector2(-1, -9), Vector2(2, 18)], [Vector2(-3, -3), Vector2(6, 6)]]:
			_child_rect(thing, sp[0], sp[1], C_PALE)
	var hand := _art("ui/el_oscar")
	if hand:
		var hi := TextureRect.new()
		hi.texture = hand
		hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		hi.size = Vector2(150, 84)
		hi.position = Vector2(-138, -30)
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thing.add_child(hi)
	# Göz: açıksa bakıyor, kapanınca çek.
	var eye: Control = _child_tex(layer, Vector2.ZERO, _art("ui/icon_eye")) if _art("ui/icon_eye") else _child_rect(layer, Vector2.ZERO, Vector2(16, 8), C_PALE)
	eye.scale = Vector2(2, 2)
	eye.pivot_offset = eye.size / 2.0
	eye.position = Vector2(VIEW_W - 194.0 + 80.0 - eye.size.x / 2.0, mark.position.y - 22.0)
	eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip := _puzzle_label(layer, Vector2(0, VIEW_H - BAR_H - 20), "Gözü başka yerdeyken basılı tut, sana dönerken bırak.", 11, C_PALE, VIEW_W)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_outline_color", C_BLACK)
	tip.add_theme_constant_override("outline_size", 5)
	# Durum: 0 bakmıyor, 1 dönüyor (uyarı), 2 bakıyor
	var st := {"p": 0.0, "mode": 2, "t": 1.1, "seen": 0.0, "done": false, "c": 0.0, "snd": 0.0}
	var pose := func() -> void:
		var m := int(st["mode"])
		mark.flip_h = m == 2
		mark.modulate = Color(1.08, 1.02, 0.95) if m == 2 else (Color(0.8, 0.72, 0.62) if m == 1 else Color(0.42, 0.4, 0.42))
		eye.modulate = Color(1.3, 0.55, 0.4) if m == 2 else (C_YELLOW if m == 1 else Color(0.5, 0.45, 0.4, 0.5))
		eye.create_tween().tween_property(eye, "scale:y", 2.0 if m == 2 else (1.1 if m == 1 else 0.25), 0.1)
	pose.call()
	var held := func() -> bool:
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(_key("interact")) or Input.is_key_pressed(_key("interact2"))
	# Panel açılırken basılı kalan tuş çekiş sayılmasın.
	var armed := [false]
	var win := func() -> void:
		if bool(st["done"]):
			return
		st["done"] = true
		puzzle_tick = Callable()
		_sfx("pickup")
		var tw := layer.create_tween()
		tw.tween_property(thing, "position", Vector2(116, 250), 0.18)
		tw.parallel().tween_property(thing, "scale", Vector2(0.2, 0.2), 0.18)
		tw.parallel().tween_property(osc, "modulate", Color(1.1, 1.05, 0.95), 0.18)
		tw.tween_callback(func(): thing.visible = false)
		tw.tween_interval(0.45)
		tw.tween_callback(func():
			_close_puzzle(layer)
			ok.call())
	puzzle_win = win
	var fail := func() -> void:
		st["done"] = true
		puzzle_tick = Callable()
		_sfx("wrong")
		_shake(mark)
		var tw2 := layer.create_tween()
		tw2.tween_property(thing, "position", from, 0.2)
		tw2.tween_interval(0.45)
		tw2.tween_callback(func():
			_close_puzzle(layer)
			play_lines(fails, func():
				var keep_npc := current_npc   # kaçırınca konuşma bitmesin; başarınca menü aynı kişiyle döner
				_close_dialog()
				current_npc = keep_npc
				busy = true
				_open_sleight(cfg, ok)))
	puzzle_tick = func(delta: float) -> void:
		if bool(st["done"]):
			return
		st["c"] = float(st["c"]) + delta
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) <= 0.0:
			st["mode"] = (int(st["mode"]) + 1) % 3
			st["seen"] = 0.0
			match int(st["mode"]):
				0: st["t"] = randf_range(1.0, 1.9)
				1:
					st["t"] = 0.5
					_sfx("blip")
				2: st["t"] = randf_range(0.8, 1.5)
			pose.call()
		var pull: bool = held.call()
		if not pull:
			armed[0] = true
		pull = pull and bool(armed[0])
		if pull:
			if int(st["mode"]) == 2:
				st["seen"] = float(st["seen"]) + delta
				if float(st["seen"]) > 0.16:
					fail.call()
					return
			else:
				st["p"] = minf(1.0, float(st["p"]) + delta / total)
				st["snd"] = float(st["snd"]) + delta
				if float(st["snd"]) > 0.32:
					st["snd"] = 0.0
					_sfx("kagit" if sfx.has("kagit") else "click")
		var jit := 2.2 if shaky else (0.8 if pull else 0.0)
		thing.position = bend.call(float(st["p"])) + Vector2(sin(float(st["c"]) * 41.0), cos(float(st["c"]) * 33.0)) * jit
		thing.rotation = -0.25 * sin(float(st["p"]) * PI)
		if float(st["p"]) >= 1.0:
			win.call()
	thing.position = from
	puzzle_key = func(_key_ev: InputEventKey) -> void:
		pass


# ---------------------------------------------------------------- numarayı yeniden kur

## data "tricks": {anahtar: {title, cards: [doğru sırada metinler], wrong, ok_line}}.
## Sahne gibi bir panel: üstte numaralı boş kart yuvaları, altta karışık iskambil kartları.
## Oyuncu kartlara olay sırasıyla tıklar; yuvadaki karta tıklayınca o karttan sonrası geri alınır. Dolunca "Canlandır".
func _open_trick(key: String, ok: Callable, cancel: Callable) -> void:
	var td: Dictionary = data.get("tricks", {}).get(key, {})
	var cards: Array = td.get("cards", [])
	if cards.is_empty():
		ok.call()
		return
	busy = true
	var n := cards.size()
	# Kart: düz yazı ya da {"text": kısa yazı, "caption": sahnenin altındaki tek cümle}.
	var ctext := func(i: int) -> String:
		var c = cards[i]
		return str(c.get("text", "")) if typeof(c) == TYPE_DICTIONARY else str(c)
	var ccap := func(i: int) -> String:
		var c = cards[i]
		return str(c.get("caption", c.get("text", ""))) if typeof(c) == TYPE_DICTIONARY else str(c)
	var layer := _puzzle_layer(0.8)
	var pw := 600.0
	var ph := 306.0
	var box := _puzzle_box(layer, pw, ph, Color("#6e1a12"))
	box.color = Color("#1c1310")
	# Perde: üstte bordo saçak, iki yanda dikey perde şeritleri.
	_child_rect(box, Vector2(0, 0), Vector2(pw, 14), Color("#6e1a12"))
	for i in int(pw / 12.0):
		_child_rect(box, Vector2(i * 12.0 + 3.0, 14), Vector2(6, 4), Color("#6e1a12"))
	_child_rect(box, Vector2(0, 14), Vector2(10, ph - 14), Color("#57140e"))
	_child_rect(box, Vector2(pw - 10, 14), Vector2(10, ph - 14), Color("#57140e"))
	_puzzle_label(box, Vector2(0, 1), "NUMARAYI YENİDEN KUR", 9, C_PALE, pw)
	_puzzle_label(box, Vector2(0, 18), str(td.get("title", "")), 13, C_YELLOW, pw)
	# Solda sahne: "art" çizim kareleri (<art>_0 boş sahne, <art>_k k. kartın anı). Konan son kartın anı görünür.
	# Çizimi olmayan numarada sahne kutusu yok: solda tam cümleli kartlar, sağda yuvalar, altta açıklama.
	var art_base := str(td.get("art", ""))
	var wide := art_base == ""
	var stage_pos := Vector2(24, 42)
	var stage_sz := Vector2(220, 160)
	if not wide:
		_child_rect(box, stage_pos - Vector2(2, 2), stage_sz + Vector2(4, 4), Color("#8a6a3a"))
		_child_rect(box, stage_pos, stage_sz, Color("#120c0a"))
	var stage := TextureRect.new()
	stage.position = stage_pos
	stage.size = stage_sz
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stage)
	var show_frame := func(f: int) -> void:
		stage.texture = _art(art_base + "_" + str(f)) if art_base != "" else null
	var cap_pos := Vector2(24, 238) if wide else Vector2(stage_pos.x, stage_pos.y + stage_sz.y + 6)
	var caption := _puzzle_label(box, cap_pos, str(td.get("sub", "Kartları olduğu sırayla diz.")), 10 if wide else 9, C_PALE if wide else C_LIGHT, pw - 48.0 if wide else stage_sz.x)
	# Sağda numaralı yuvalar: küçük, tek satırlık kutular.
	var sx0 := 306.0 if wide else 268.0
	var sw := pw - sx0 - 24.0
	var placed: Array = []
	var slot_labels: Array = []
	var slot_rects: Array = []
	var pool: Array = []
	var go_btn: Array = [null]
	var refresh := func() -> void:
		for i in n:
			var filled := i < placed.size()
			_set_label_text(slot_labels[i] as Label, ctext.call(int(placed[i])) if filled else "")
			(slot_rects[i] as ColorRect).color = Color("#efe3c4") if filled else Color("#2c211b")
		for pc in pool:
			var used := placed.has(int((pc as Control).get_meta("ci")))
			(pc as Control).modulate.a = 0.25 if used else 1.0
			(pc as Control).set_meta("off", used)
		if placed.is_empty():
			show_frame.call(0)
			_set_label_text(caption, str(td.get("sub", "Kartları olduğu sırayla diz.")))
		else:
			var last: int = placed[placed.size() - 1]
			show_frame.call(last + 1)
			_set_label_text(caption, ccap.call(last))
		(go_btn[0] as Button).visible = placed.size() == n
	var sh := 30.0 if wide else 26.0
	var sgap := 6.0 if wide else 8.0
	var sy0 := 56.0 if wide else 46.0
	if wide:
		_puzzle_label(box, Vector2(24, 40), "- ne oldu? -", 8, Color("#8a6a3a"), sw)
		_puzzle_label(box, Vector2(sx0, 40), "- hangi sırayla? -", 8, Color("#8a6a3a"), sw)
	for i in n:
		var sy := sy0 + i * (sh + sgap)
		_child_rect(box, Vector2(sx0 - 1, sy - 1), Vector2(sw + 2, sh + 2), Color("#8a6a3a"))
		var slot := _child_rect(box, Vector2(sx0, sy), Vector2(sw, sh), Color("#2c211b"))
		_puzzle_label(slot, Vector2(5, 6 if wide else 4), str(i + 1), 12, Color("#b3261e"))
		var lb := _puzzle_label(slot, Vector2(24, 2 if wide else 6), "", 9, C_BLACK, sw - 30)
		if wide:
			_fit_two_lines(lb, sh)
		slot_labels.append(lb)
		slot_rects.append(slot)
		var idx := i
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and idx < placed.size():
				placed.resize(idx)
				_sfx("click")
				refresh.call())
	# Karışık kartlar: krem iskambil kartı, kırmızı kenar, kısa yazı.
	var order: Array = range(n)
	order.shuffle()
	if n > 1 and order == range(n):
		order.reverse()
	var gap := 8.0
	var cw := (sw - (n - 1) * gap) / n
	var cy := 46.0 + n * (sh + 8.0) + 10.0
	if not wide:
		_puzzle_label(box, Vector2(sx0, cy - 12), "- kartlar -", 8, Color("#8a6a3a"), sw)
	for j in n:
		var ci: int = order[j]
		var cpos := Vector2(24, sy0 + j * (sh + sgap)) if wide else Vector2(sx0 + j * (cw + gap), cy)
		var card := _choice_card(box, cpos, Vector2(sw, sh) if wide else Vector2(cw, 44), ctext.call(ci), Color("#efe3c4"), Color("#8a6a3a") if wide else Color("#b3261e"), func():
			if not placed.has(ci) and placed.size() < n:
				placed.append(ci)
				_sfx("kart" if sfx.has("kart") else "click")
				refresh.call())
		card.set_meta("ci", ci)
		if wide:
			_fit_two_lines(card.get_child(0) as Label, sh)
		pool.append(card)
	go_btn[0] = _puzzle_button(box, Vector2(pw / 2.0 - 130, ph - 36), Vector2(140, 26), "Canlandır", func():
		# Baştan doğru dizilen kartlar yerinde kalır; oyuncu yanlış karttan devam eder.
		var ok_count := 0
		while ok_count < n and int(placed[ok_count]) == ok_count:
			ok_count += 1
		if ok_count == n:
			_sfx("solve")
			(go_btn[0] as Button).visible = false
			# Numara baştan sona oynar: her kart bir an, sonunda alkış satırı.
			var tw := layer.create_tween()
			for i in n:
				var fi := i
				tw.tween_callback(func():
					show_frame.call(fi + 1)
					_set_label_text(caption, ccap.call(fi)))
				tw.tween_interval(0.9)
			tw.tween_callback(func():
				_set_label_text(caption, str(td.get("ok_line", "Perde. Seyirci ayakta.")))
				caption.add_theme_color_override("font_color", C_YELLOW))
			tw.tween_interval(1.6)
			tw.tween_callback(func():
				_close_puzzle(layer)
				ok.call())
		else:
			_sfx("wrong")
			_shake(box)
			placed.resize(ok_count)
			refresh.call()
			_set_label_text(caption, str(td.get("wrong", "Oscar: Bu sırayla yapsaydım kuş hâlâ kafeste olurdu. Yanlış kartları yeniden diz."))))
	_puzzle_button(box, Vector2(pw / 2.0 + 20, ph - 36), Vector2(100, 26), "Vazgeç", func():
		_close_puzzle(layer)
		cancel.call())
	refresh.call()
	puzzle_key = func(k: InputEventKey) -> void:
		if k.keycode == KEY_ESCAPE:
			_close_puzzle(layer)
			cancel.call()


## Yazıyı kutunun tam boyuna yayar ve dikey ortalar; satır arası dar, iki satır 30 px kutuya sığar.
func _fit_two_lines(lb: Label, h: float) -> void:
	lb.add_theme_constant_override("line_spacing", -4)
	lb.position.y = 0.0
	lb.size.y = h
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Tıklanabilir kart: düz renk kutu + kenar + ortalanmış, satırları kırılmış yazı. Üstüne gelince hafif aydınlanır.
## meta "off" true ise tıklama çalışmaz.
func _choice_card(parent: Node, pos: Vector2, sz: Vector2, text: String, bg: Color, edge: Color, cb: Callable) -> ColorRect:
	_child_rect(parent, pos - Vector2(1, 1), sz + Vector2(2, 2), edge)
	var c := _child_rect(parent, pos, sz, bg)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var lb := _puzzle_label(c, Vector2(4, 0), text, 9, C_BLACK, sz.x - 8)
	lb.position.y = maxf(2.0, (sz.y - (lb.text.count("\n") + 1) * 12.0) / 2.0)
	c.mouse_entered.connect(func(): c.color = bg.lightened(0.18))
	c.mouse_exited.connect(func(): c.color = bg)
	c.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not bool(c.get_meta("off", false)):
			cb.call())
	return c


# ---------------------------------------------------------------- tehlike sahnesi

## data "dangers": {anahtar: {title, time (sn), intro, art, focus, steps: [{text, options: [..], answer, wrong}], win, fail}}.
## Kart, çubuk, sayaç yok: sahne ışığı. Süre azaldıkça ışık daralır, kalp hızlanır; altta durum ve yapılacaklar düz yazı.
## Yanlış seçim: ışık birden kısılıp açılır, adım başa döner, süre sürer. Işık kapanırsa baştan; ceza yok.
## "art" varsa çizim tam ekran arkada, yoksa oda olduğu gibi durur. "focus": [x, y] ışığın ortası (640x360 içinde).
func _open_danger(key: String, ok: Callable) -> void:
	var dd: Dictionary = data.get("dangers", {}).get(key, {})
	var steps: Array = dd.get("steps", [])
	if steps.is_empty():
		ok.call()
		return
	busy = true
	var layer := _puzzle_layer(0.0)
	var center := Vector2(VIEW_W / 2.0, 142)
	var tex := _art(str(dd.get("art", "")))
	var img: TextureRect = null
	if tex:
		img = TextureRect.new()
		img.texture = tex
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.size = Vector2(VIEW_W, VIEW_H)
		img.pivot_offset = center
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(img)
		# Yavaş yaklaşma: sahne canlı kalsın.
		img.create_tween().tween_property(img, "scale", Vector2(1.12, 1.12), 40.0)
	else:
		var px := _on_screen(player.position.x)
		center = Vector2(clampf(px.x, 150.0, VIEW_W - 150.0), clampf(px.y, 90.0, 190.0))
	if dd.has("focus"):
		center = Vector2(float(dd["focus"][0]), float(dd["focus"][1]))
	var iris := _iris(layer)
	iris.set_shader_parameter("center", center)
	iris.set_shader_parameter("soft", 46.0)
	iris.set_shader_parameter("dark", 0.97)
	iris.set_shader_parameter("rim", Color(0.75, 0.12, 0.05, 0.0))
	iris.set_shader_parameter("radius", 420.0)
	# Altta yazının okunacağı koyuluk (kutu değil, geçiş).
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.012, 0.01, 0.0))
	g.set_color(1, Color(0.02, 0.012, 0.01, 0.96))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(0, VIEW_H - 190)
	shade.size = Vector2(VIEW_W, 120)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	var under := _child_rect(layer, Vector2(0, VIEW_H - 70), Vector2(VIEW_W, 70), Color(0.02, 0.012, 0.01, 0.96))
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tf := _title_font()
	var say := _puzzle_label(layer, Vector2(70, VIEW_H - 146), "", 13, C_PALE, VIEW_W - 140)
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say.add_theme_color_override("font_outline_color", C_BLACK)
	say.add_theme_constant_override("outline_size", 6)
	var opts := Control.new()
	opts.position = Vector2(0, VIEW_H - 106)
	opts.size = Vector2(VIEW_W, 100)
	opts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(opts)
	var total := float(dd.get("time", 45)) * 1.5
	var st := {"t": total, "i": 0, "over": true, "beat": 0.0, "hit": 0.0, "sel": -1}
	var picks: Array = []
	var rows: Array = []
	var talk := func(text: String) -> void:
		_set_label_text(say, text)
		# Durum yazısı seçeneklerin hemen üstünde biter.
		say.position.y = opts.position.y - 8.0 - (say.text.count("\n") + 1) * 18.0
		shade.position.y = say.position.y - 60.0
		under.position.y = shade.position.y + shade.size.y
		under.size.y = VIEW_H - under.position.y
		say.modulate.a = 0.0
		say.create_tween().tween_property(say, "modulate:a", 1.0, 0.25)
	var mark := func() -> void:
		for i in rows.size():
			var on := i == int(st["sel"])
			(rows[i] as Label).add_theme_color_override("font_color", C_YELLOW if on else Color(0.72, 0.62, 0.5))
			(rows[i] as Label).scale = Vector2(1.08, 1.08) if on else Vector2.ONE
	var clear_opts := func() -> void:
		picks.clear()
		rows.clear()
		st["sel"] = -1
		for c in opts.get_children():
			c.queue_free()
	var win := func() -> void:
		if bool(st["over"]) and int(st["i"]) >= steps.size():
			return
		st["over"] = true
		st["i"] = steps.size()
		puzzle_tick = Callable()
		puzzle_key = Callable()
		_stop_sfx("kalp")
		_sfx("solve")
		clear_opts.call()
		talk.call(str(dd.get("win", "Kurtuldun.")))
		var tw := layer.create_tween()
		tw.tween_method(func(v: float): iris.set_shader_parameter("radius", v), lerpf(70.0, 300.0, float(st["t"]) / total), 520.0, 0.5)
		tw.tween_interval(1.7)
		tw.tween_callback(func():
			_close_puzzle(layer)
			ok.call())
	puzzle_win = win
	var show_step := func(_self: Callable, note: String) -> void:
		clear_opts.call()
		var sd: Dictionary = steps[int(st["i"])]
		var options: Array = sd.get("options", [])
		# Doğru cevap hep aynı sırada durmasın.
		var order: Array = range(options.size())
		order.shuffle()
		var oy := 0.0
		for row_i in order.size():
			var choice_i: int = order[row_i]
			var pick := func() -> void:
				if bool(st["over"]):
					return
				if choice_i == int(sd.get("answer", 0)):
					_sfx("click")
					st["i"] = int(st["i"]) + 1
					if int(st["i"]) >= steps.size():
						win.call()
					else:
						_self.call(_self, "")
				else:
					_sfx("wrong")
					_shake(say)
					st["hit"] = 1.0
					st["i"] = 0
					_self.call(_self, str(sd.get("wrong", "Olmadı. Baştan!")))
			picks.append(pick)
			var lb := _puzzle_label(opts, Vector2(80, oy), str(options[choice_i]), 13, C_LIGHT, VIEW_W - 160)
			lb.size = Vector2(VIEW_W - 160, (lb.text.count("\n") + 1) * 18.0)
			oy += lb.size.y + 5.0
			lb.pivot_offset = lb.size / 2.0
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lb.add_theme_color_override("font_outline_color", C_BLACK)
			lb.add_theme_constant_override("outline_size", 5)
			if tf:
				lb.add_theme_font_override("font", _ui_font())
			lb.mouse_filter = Control.MOUSE_FILTER_STOP
			lb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			rows.append(lb)
			lb.mouse_entered.connect(func():
				st["sel"] = row_i
				_sfx("blip")
				mark.call())
			lb.gui_input.connect(func(ev: InputEvent) -> void:
				var mb := ev as InputEventMouseButton
				if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					pick.call())
		opts.position.y = VIEW_H - 14.0 - oy
		talk.call((note + " " if note != "" else "") + str(sd.get("text", "")))
		mark.call()
	var start := func() -> void:
		st["t"] = total
		st["i"] = 0
		st["over"] = false
		show_step.call(show_step, "")
	puzzle_key = func(k: InputEventKey) -> void:
		if picks.is_empty():
			return
		if k.keycode in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
			var d := 1 if k.keycode in [KEY_DOWN, KEY_S] else -1
			st["sel"] = posmod(int(st["sel"]) + d, picks.size()) if int(st["sel"]) >= 0 else (0 if d > 0 else picks.size() - 1)
			_sfx("blip")
			mark.call()
		elif k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or _is_interact(k):
			if int(st["sel"]) >= 0:
				(picks[int(st["sel"])] as Callable).call()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_4 and k.keycode - KEY_1 < picks.size():
			(picks[k.keycode - KEY_1] as Callable).call()
	talk.call(str(dd.get("intro", "")))
	var itw := layer.create_tween()
	itw.tween_interval(1.4)
	itw.tween_method(func(v: float): iris.set_shader_parameter("radius", v), 420.0, 300.0, 0.9).set_trans(Tween.TRANS_CUBIC)
	itw.tween_interval(0.5)
	itw.tween_callback(start)
	puzzle_tick = func(delta: float) -> void:
		if bool(st["over"]):
			return
		st["t"] = float(st["t"]) - delta
		var left := clampf(float(st["t"]) / total, 0.0, 1.0)
		st["hit"] = maxf(0.0, float(st["hit"]) - delta * 1.6)
		st["beat"] = float(st["beat"]) + delta * lerpf(2.1, 0.9, left)
		var thump := pow(maxf(0.0, sin(float(st["beat"]) * TAU)), 6.0)
		iris.set_shader_parameter("radius", lerpf(70.0, 300.0, left) - 70.0 * float(st["hit"]) - 9.0 * thump)
		iris.set_shader_parameter("rim", Color(0.75, 0.12, 0.05, clampf(0.15 + 0.6 * (1.0 - left) + float(st["hit"]), 0.0, 1.0) * (0.55 + 0.45 * thump)))
		if sfx.has("kalp") and left < 0.6 and not (sfx["kalp"] as AudioStreamPlayer).playing:
			_sfx("kalp")
		if float(st["t"]) <= 0.0:
			st["over"] = true
			_stop_sfx("kalp")
			_sfx("wrong")
			clear_opts.call()
			talk.call(str(dd.get("fail", "Süre doldu.")))
			var rtw := layer.create_tween()
			rtw.tween_method(func(v: float): iris.set_shader_parameter("radius", v), 70.0, 0.0, 0.5)
			rtw.tween_interval(1.9)
			rtw.tween_method(func(v: float): iris.set_shader_parameter("radius", v), 0.0, 300.0, 0.5)
			rtw.tween_callback(start)


# ---------------------------------------------------------------- Maya menüsü ve ipucu

## Maya'ya tıklanınca: o odaya ait işler (data "maya_actions"), "Ne yapsak?" ipucu ve "Boşver".
## maya_actions: [{text, room, requires, ...eylem}]; set_flag'i yapılmış iş bir daha çıkmaz ("repeat": true hariç).
func _talk_to_maya() -> void:
	_face(maya_x - player.position.x)
	if held_item != "":
		var mu: Dictionary = data.get("maya_use", {})
		var item := held_item
		_drop_item()
		if mu.has(item):
			used_item = item
			_run_action(mu[item], Callable())
		else:
			_use_wrong(item, [["Maya", "Penn. Bunu bana neden uzatıyorsun?"]])
		return
	var chs: Array = []
	for a in data.get("maya_actions", []):
		var ad: Dictionary = a
		if ad.has("room") and str(ad["room"]) != room_id:
			continue
		if ad.has("requires") and not _cond_ok(ad["requires"]):
			continue
		if ad.has("set_flag") and not bool(ad.get("repeat", false)) and _has_flags(ad["set_flag"]):
			continue
		chs.append(ad)
	chs.append({"text": "Ne yapsak?", "hint": true})
	chs.append({"text": "Boşver."})
	var greets: Array = data.get("maya_greets", ["Ne var, Penn?", "Dinliyorum.", "Kısa olsun."])
	play_lines([["Maya", str(greets[randi() % greets.size()])]], func(): _offer_choices(chs, Callable()))


## İki seviyeli ipucu: data "hints": [{requires, until, h1, h2}] sırayla; ilk açık olan.
## Yoksa eksik sonucun sorusu, sonra nerede aranacağı ("where").
## Maya'nın "Ne yapsak?" cevabının başı: sıradaki iş başka yerdeyse bulunduğumuz mekana göre.
const MAYA_HERE := {
	"oscar_ofis": "Ofiste kart karıştırarak çözemeyiz, Penn. Arabaya binelim, sonrasına bakarız.",
	"koridor": "Koridorda dikilmeyelim. Asansör, sonra araba.",
	"fcd": "Calloway'in gözü üstümüzde. Çıkalım, arabada konuşuruz.",
	"sokak": "Araba orada. Bin, haritaya bakalım.",
}


func _maya_hint() -> String:
	# Elde bağlanabilecek iki delil varsa önce o: ilk soruşta sezdirir, ikincide adlarını söyler.
	var pairs := _ready_pairs()
	if not pairs.is_empty():
		var d: Dictionary = pairs[0]
		for x in pairs:
			if _cur_required().has(x["id"]):
				d = x
				break
		var pk := "d:" + str(d["id"])
		maya_hint_asked[pk] = int(maya_hint_asked.get(pk, 0)) + 1
		if int(maya_hint_asked[pk]) == 1 and d.has("nudge"):
			return str(d["nudge"])
		return "Kafandaki soru şu: " + str(d.get("q", "")) + " Ben olsam şu ikisini yan yana koyardım: " + str(data["clues"][d["pair"][0]]["name"]) + " ve " + str(data["clues"][d["pair"][1]]["name"]) + "."
	var h1 := ""
	var h2 := ""
	var hkey := ""
	# Önce bulunduğumuz odanın ipuçları ("room"), sonra genel sıra.
	for pass_i in 2:
		for h in data.get("hints", []):
			var hd: Dictionary = h
			if pass_i == 0 and str(hd.get("room", "")) != room_id:
				continue
			if not _cond_ok(hd.get("requires", [])):
				continue
			if hd.has("until") and _cond_ok(hd["until"]):
				continue
			h1 = str(hd.get("h1", ""))
			h2 = str(hd.get("h2", h1))
			hkey = "h:" + h1
			# İş başka bir mekandaysa Maya önce bulunduğumuz yere göre yol gösterir (büro, koridor, sokak...).
			var hroom := str(hd.get("room", ""))
			if hroom != "" and hroom != room_id and not MAYA_HERE.has(hroom):
				var here := str(data.get("maya_here", {}).get(room_id, MAYA_HERE.get(room_id, "")))
				if here != "":
					h1 = here + " " + h1
			break
		if hkey != "":
			break
	if hkey == "":
		if _final_ready():
			return "Elimizdekiler tek bir kişiyi gösteriyor. Kim olduğunu bu sefer sen söyle, sonra yüzüne söyle."
		if not pending_lab.is_empty():
			return "Laboratuvar sonucunu bekliyoruz. Başka bir yere geçelim, telsizden haber verirler."
		for d in data["deductions"]:
			if _cur_required().has(d["id"]) and not deductions.has(d["id"]):
				h1 = "Hâlâ şunu bilmiyoruz: " + str(d.get("q", "")) + " Oradan devam et."
				h2 = str(d.get("where", h1))
				hkey = "w:" + str(d["id"])
				break
	if hkey == "":
		return "Bilmiyorum, Penn. Danışman olan sensin."
	var n: int = int(maya_hint_asked.get(hkey, 0)) + 1
	maya_hint_asked[hkey] = n
	return h1 if n == 1 else h2


# ================================================================ Oscar'ın notları

## Oscar önemli gördüğünü kendiliğinden yazar. data "notes": [{id, title, text, when: [şart], art?}].
## Konuşulan kişiler (söyledikleri, yalanları) ve bağlanan sonuçlar da buraya düşer.
## N tuşu ya da üst çubuktaki "Notlar" açar; şifre ekranında Tab ile de açılır.
var notes_got: Array = []   # yazılma sırasıyla not id'leri
var notes_panel: Control
var notes_button: Button
var notes_sel := 0
var notes_busy := false

func _check_notes() -> void:
	if in_menu or room_id == "" or in_cutscene:
		return
	for n in data.get("notes", []):
		var nd: Dictionary = n
		if notes_got.has(str(nd["id"])) or not _cond_ok(nd.get("when", [])):
			continue
		if busy or dialog_panel.visible:
			return   # konuşma bitince yazar
		notes_got.append(str(nd["id"]))
		_sfx("kagit" if sfx.has("kagit") else "book")
		_show_notice("Not aldım: " + str(nd["title"]))
		return


## Defterdeki bütün satırlar: [bölüm, başlık, metin, çizim].
func _note_entries() -> Array:
	var out: Array = []
	for id in notes_got:
		for n in data.get("notes", []):
			if str(n["id"]) == str(id):
				out.append(["OLAY", str(n["title"]), str(n["text"]), str(n.get("art", ""))])
	out.reverse()   # en yeni not üstte
	var done: Array = []
	for did in data["dialogues"]:
		var d: Dictionary = data["dialogues"][did]
		if not flags.has("seen_" + str(did)) or not d.has("claim") or done.has(str(d["name"])) or bool(d.get("no_note", false)):
			continue
		done.append(str(d["name"]))
		var t := "\"" + str(d["claim"]) + "\""
		if flags.has("pressed:" + str(did)):
			if d.has("lie") or str(d.get("read", {}).get("truth", "")) == "yalan":
				t += "\n\nYalandı. Yüzüne vurdum."
			elif flags.has("kizgin:" + str(did)):
				t += "\n\nÜstüne fazla gittim. Bana kırgın."
			elif str(d.get("read", {}).get("truth", "")) == "inan":
				t += "\n\nBuna inanıyorum."
			else:
				t += "\n\nBir şey saklıyordu."
		out.append(["KİŞİLER", str(d["name"]), t, _npc_art(str(did))])
	for dd in data["deductions"]:
		if deductions.has(dd["id"]):
			out.append(["SONUÇLAR", str(dd.get("q", "Sonuç")), str(dd["text"]), ""])
	return out


func open_notes() -> void:
	if in_menu or in_cutscene or (notes_panel != null and notes_panel.visible):
		return
	if busy and not puzzle_notes and not notebook_panel.visible:
		return
	notes_busy = busy
	busy = true
	notes_sel = 0
	_sfx("kagit" if sfx.has("kagit") else "book")
	if notes_panel == null:
		notes_panel = Control.new()
		notes_panel.size = Vector2(VIEW_W, VIEW_H)
		notes_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		ui_root.add_child(notes_panel)
	notes_panel.visible = true
	ui_root.move_child(notes_panel, ui_root.get_child_count() - 1)
	_draw_notes()


func _close_notes() -> void:
	notes_panel.visible = false
	busy = notes_busy
	_sfx("click")


func _notes_step(d: int) -> void:
	var n := _note_entries().size()
	if n == 0:
		return
	notes_sel = clampi(notes_sel + d, 0, n - 1)
	_sfx("click")
	_draw_notes()


func _draw_notes() -> void:
	for c in notes_panel.get_children():
		c.queue_free()
	_child_rect(notes_panel, Vector2.ZERO, Vector2(VIEW_W, VIEW_H), Color(0, 0, 0, 0.82))
	# İki sayfalık cep defteri: kahverengi kapak, çizgili sayfalar, ortada sırt.
	var ink := Color("#2b1d14")
	var red := Color("#8a2417")
	_child_rect(notes_panel, Vector2(52, 24), Vector2(536, 312), Color("#4a2d1b"))
	_child_rect(notes_panel, Vector2(60, 30), Vector2(258, 300), Color("#e9dcc0"))
	_child_rect(notes_panel, Vector2(322, 30), Vector2(258, 300), Color("#e9dcc0"))
	for px in [60, 322]:
		for i in 17:
			_child_rect(notes_panel, Vector2(px + 8, 62 + i * 15), Vector2(242, 1), Color(0.45, 0.35, 0.25, 0.18))
	for i in 9:
		_child_rect(notes_panel, Vector2(316, 44 + i * 32), Vector2(8, 5), Color("#8d8f92"))
	var tyf := _type_font()
	var write := func(pos: Vector2, text: String, size: int, col: Color, w: float) -> Label:
		var lb := Label.new()
		lb.position = pos
		_paper_label(lb, size, col)
		lb.add_theme_constant_override("outline_size", 0)
		if tyf:
			lb.add_theme_font_override("font", tyf)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size = Vector2(w, 0)
		lb.size = Vector2(w, 0)
		lb.text = text
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		notes_panel.add_child(lb)
		return lb
	write.call(Vector2(70, 36), "OSCAR'IN NOTLARI", 13, red, 240.0)
	var close := Button.new()
	close.text = "Kapat"
	_keycap_button(close, "esc")
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 10)
	close.position = Vector2(VIEW_W - 122, 336)
	close.pressed.connect(_close_notes)
	notes_panel.add_child(close)
	var all := _note_entries()
	if all.is_empty():
		write.call(Vector2(334, 66), "Sayfa boş. Etrafa bakıp insanlarla konuştukça burası dolar.", 12, ink, 234.0)
		return
	notes_sel = clampi(notes_sel, 0, all.size() - 1)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(66, 58)
	scroll.size = Vector2(248, 266)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes_panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.custom_minimum_size = Vector2(236, 0)
	scroll.add_child(list)
	var sec := ""
	var sel_row: Button = null
	for i in all.size():
		var en: Array = all[i]
		if str(en[0]) != sec:
			sec = str(en[0])
			var hl := Label.new()
			_paper_label(hl, 10, red)
			hl.add_theme_constant_override("outline_size", 0)
			hl.text = sec
			hl.custom_minimum_size = Vector2(0, 17)
			hl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			list.add_child(hl)
		var b := Button.new()
		b.text = str(en[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(232, 17)
		b.add_theme_font_size_override("font_size", 11)
		if tyf:
			b.add_theme_font_override("font", tyf)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.85, 0.7, 0.35, 0.55) if i == notes_sel else Color(0, 0, 0, 0)
		sb.content_margin_left = 6
		var hb := sb.duplicate() as StyleBoxFlat
		hb.bg_color = Color(0.85, 0.7, 0.35, 0.35 if i != notes_sel else 0.55)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hb)
		b.add_theme_stylebox_override("pressed", hb)
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(cn, ink)
		b.add_theme_constant_override("shadow_offset_x", 0)
		b.add_theme_constant_override("shadow_offset_y", 0)
		b.add_theme_constant_override("outline_size", 0)
		b.pressed.connect(func():
			notes_sel = i
			_sfx("click")
			_draw_notes())
		list.add_child(b)
		if i == notes_sel:
			sel_row = b
	if sel_row:
		scroll.ensure_control_visible.call_deferred(sel_row)
	var cur: Array = all[notes_sel]
	var head: Label = write.call(Vector2(334, 40), str(cur[1]), 13, red, 234.0)
	var y := 46.0 + head.get_combined_minimum_size().y
	var tex := _art(str(cur[3])) if str(cur[3]) != "" else null
	if tex:
		var im := TextureRect.new()
		if str(cur[0]) == "KİŞİLER":
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(0, 0, tex.get_width(), mini(BIG_PORTRAIT_ROWS, tex.get_height()))
			im.texture = at
			im.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			im.texture = tex
			im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.position = Vector2(334, y)
		im.size = Vector2(234, 102)
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		notes_panel.add_child(im)
		y += 110.0
	write.call(Vector2(334, y), str(cur[2]), 12, ink, 234.0)


## Şifre ekranlarının köşesindeki "Notlar" düğmesi.
func _notes_button(layer: Control) -> void:
	puzzle_notes = true
	var b := Button.new()
	b.text = "Notlarıma bak"
	_keycap_button(b, "tab")
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", C_PALE)
	b.add_theme_color_override("font_hover_color", C_YELLOW)
	b.position = Vector2(12, BAR_H + 4)
	b.pressed.connect(open_notes)
	layer.add_child(b)
