class_name HudManager
extends CanvasLayer

## Sleek, understated editorial HUD in the spirit of Art of Rally.
## Frosted dark charcoal / warm linen surfaces, hairline borders, soft drop shadows,
## clean typography and unobstructed vista over the golden-hour circuit.

signal start_pressed
signal endurance_diff_selected(diff_idx: int)
signal biome_selected(index: int)
signal weather_cycle_requested
signal night_toggled
signal stage_selected(index: int)
signal menu_mode_opened(mode: int)
signal car_selected(index: int)
signal class_selected(cls: String)
signal unlock_requested(id: String)
signal workshop_event(kind: String)
signal workshop_closed(car_idx: int, changed: bool)
signal test_drive(car_idx: int)
signal ai_car_cycle_requested(slot: int)
signal ai_cars_randomize_requested
signal music_toggled
signal tune_stepped
signal tune_tried(id: String)
signal tune_preview_ended
signal unlock_armed(id: String)
signal restart_pressed
signal menu_pressed
signal next_pressed
signal resume_pressed
signal mute_toggled
signal touch_toggled
signal graphics_quality_selected(quality: int)

const CarCatalogScript := preload("res://scripts/car_catalog.gd")

var _menu_root: Control
var _fullscreen_btn: Button
var _fullscreen_hint_lbl: Label
var _web_fs_supported: bool = false
var _web_fs_active: bool = false
var _web_fs_poll_timer: float = 0.0
var _last_layout_profile: String = ""
var _sel_car_idx: int = 1
var _car_panel: PanelContainer
var _class_row: HBoxContainer
var _desert_row: HBoxContainer
var _desert_btns: Dictionary = {} # car index -> button
var _class_btns: Dictionary = {} # class -> Button
var _class_medals: Dictionary = {} # class -> best medal on the chosen track
var _garage_btn: Button
var _garage: Garage
var _shop_from_garage: bool = false
var _car_name_lbl: Label
var _car_tag_lbl: Label
var _car_kmh_lbl: Label
var _car_stat_labels: Array[Label] = []
var _car_stat_bars: Array[ProgressBar] = []
var _car_stats_grid: GridContainer
var _car_main_row: BoxContainer
var _preview_svc: SubViewportContainer
var _preview_vp: SubViewport
var _preview_pivot: Node3D
var _preview_car_holder: Node3D
var _preview_car_id: String = ""
var _ai_panel: PanelContainer
var _ai_hdr_lbl: Label
var _ai_rand_btn: Button
var _ai_row: BoxContainer
var _ai_car_btns: Array[Button] = []
var _ai_car_indices: Array[int] = [0, 2, 3]
var _stage_panel: PanelContainer
var _stage_desc_lbl: Label
var _stage_best_lbl: Label
var _stage_hdr_lbl: Label
var _medal_row: HBoxContainer
var _medal_discs: Array[Panel] = []
var _medal_lbls: Array[Label] = []
var _finish_medal: Panel
var _tile_grid: GridContainer
var _tiles: Array[TrackTile] = []
var _tile_items: Array[Dictionary] = []
var _stage_top_hdr: HBoxContainer
var _car_strip_lbl: Label
var _car_medal_lbl: Label
var _finish_note: Label
var _vib_btn: Button
var _music_btn: Button
var _tune_btn: Button
var _save: SaveGame = SaveGame.new() # points and unlocks, see set_career()
var _unlocks_open_btn: Button
var _shop_open_btn: Button
var _career_row: HBoxContainer
var _shop: Workshop
var _unlock_root: ColorRect
var _unlock_title: Label
var _unlock_info: Label
var _unlock_grid: GridContainer
var _unlock_scroll: ScrollContainer
var _unlock_tab: int = 0
var _unlock_tabs: GridContainer
var _unlock_tab_btns: Array[Button] = []
var _unlock_bars: Array[ColorRect] = [] # how much of the category is open
var _unlock_entries: Array[Dictionary] = [] # what the buttons show, see Career.entries()
var _unlock_btns: Array[Button] = []
var _unlock_lbls: Array[Array] = [] # per item: title, description, price
var _unlock_back_btn: Button
var _unlock_armed: int = -1 # pressed once, the second press buys
var _unlock_return_focus: Control
var _finish_coins: HBoxContainer
var _stage_row: BoxContainer
var _start_btn: Button
var _menu_back_btn: Button

## Menu step 1 picks the mode, step 2 shows only the options of that mode. "mode" = Main.GameMode value.
const MENU_MODES: Array[Dictionary] = [
	{ "mode": 0, "title": "RALLYE", "desc": "", "lock": "", "options": "LAND & ETAPPE", "col": BauhausPalette.YELLOW, "fg": BauhausPalette.INK },
	{ "mode": 1, "title": "RALLYE-CROSS", "lock": "mode_cross", "desc": "4 Rundkurse, 3 Gegner, Pflicht: eine Joker-Runde", "options": "RUNDKURS & GEGNER", "col": BauhausPalette.RED, "fg": BauhausPalette.CREAM },
	{ "mode": 2, "title": "BERGRENNEN", "lock": "mode_hill", "desc": "4 Pässe, nur bergauf", "options": "PASS", "col": Color("#2F5878"), "fg": BauhausPalette.CREAM },
	{ "mode": 3, "title": "ZUFALLSMODUS", "lock": "mode_random", "desc": "Auf Zeit, mit Tagesstrecke", "options": "STRECKE", "col": Color("#2E755C"), "fg": BauhausPalette.CREAM },
	{ "mode": 4, "title": "WÜSTENTOUR", "lock": "mode_desert", "desc": "Freie Fahrt von Tor zu Tor, eigene Fahrzeuge", "options": "ETAPPE", "col": Color("#B8742A"), "fg": BauhausPalette.CREAM },
	{ "mode": 5, "title": "STADTMEISTERSCHAFT", "lock": "mode_city", "desc": "Lissabon: nur Asphalt, Schikanen und enge Gassen", "options": "ETAPPE", "col": Color("#1F6E8C"), "fg": BauhausPalette.CREAM },
]
const LOCKED_COL := Color(0.19, 0.205, 0.235)
const BIOME_COLORS: Array[Color] = [Color("#3D5836"), Color("#1F4F48"), Color("#7A5226"), Color("#24395E")]
var _mode_page: GridContainer
var _mode_tiles: Array[Button] = []
var _mode_titles: Array[Label] = []
var _mode_descs: Array[Label] = []
var _menu_sel: int = 0 # index into MENU_MODES
var _menu_setup_open: bool = false
var _card: Dictionary = {} # track shown in the menu, see Main._sync_menu_track()
var _record_text: String = ""
var _biome_row: GridContainer
var _biome_btns: Array[Button] = []
var _random_note: Label
var _endurance_diff_idx: int = 1
var _weather_btn: Button
var _night_btn: Button
var _env_row: HBoxContainer
var _cta_row: HBoxContainer
var _menu_cols: BoxContainer
var _menu_left_col: VBoxContainer
var _menu_hdr_row: HBoxContainer
var _menu_rule: ColorRect
var _car_name_row: HBoxContainer
var _car_top_row: HBoxContainer
var _hud_root: Control
var _pos_card: PanelContainer
var _pos_big: Label
var _pos_sub: Label
var _lap_lbl: Label
var _climb_profile: ClimbProfile
var guide: GateGuide # Wüstentour: arrow and map
var _time_lbl: Label
var _best_lbl: Label
var _delta_lbl: Label
var _speed_lbl: Label
var _surface_lbl: Label
var _boost_bar: ProgressBar
var _boost_tag: Label
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _wrong_way_panel: PanelContainer
var _countdown_panel: PanelContainer
class PaceNoteIcon extends Control:
	var kind: String = "TURN" # TURN, WATER, JUMP
	var dir_sign: int = 1     # -1 left, +1 right
	var grade: int = 3        # 1 hairpin .. 6 flat-out
	var stroke_col: Color = Color("#F5EFE0")

	func _ready() -> void:
		custom_minimum_size = Vector2(62, 54)

	func update_icon(p_kind: String, p_dir: int, p_grade: int, p_col: Color) -> void:
		kind = p_kind
		dir_sign = p_dir
		grade = p_grade
		stroke_col = p_col
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(62.0, 54.0))
		var cx: float = 31.0
		if kind == "WATER":
			for row in range(3):
				var y: float = 15.0 + float(row) * 12.0
				var wpts := PackedVector2Array()
				for k in range(13):
					var u: float = float(k) / 12.0
					wpts.append(Vector2(8.0 + u * 46.0, y + sin(u * TAU * 1.5) * 4.0))
				draw_polyline(wpts, stroke_col, 4.0, true)
			return
		if kind == "UP":
			draw_colored_polygon(PackedVector2Array([Vector2(6, 46), Vector2(56, 46), Vector2(56, 12)]), Color(stroke_col, 0.35))
			draw_line(Vector2(6, 46), Vector2(56, 12), stroke_col, 5.0, true)
			draw_line(Vector2(6, 46), Vector2(56, 46), stroke_col, 3.0, true)
			return
		if kind == "CREST" or kind == "DOWN":
			var road := PackedVector2Array()
			for k in range(17):
				var u: float = float(k) / 16.0
				road.append(Vector2(6.0 + u * 50.0, 42.0 - sin(u * PI) * 20.0 if kind == "CREST" else 14.0 + u * 30.0))
			draw_polyline(road, stroke_col, 4.0, true)
			var tip := Vector2(31.0, 6.0) if kind == "CREST" else Vector2(52.0, 27.0)
			var back := Vector2(0.0, 1.0) if kind == "CREST" else Vector2(-0.86, -0.51)
			draw_colored_polygon(PackedVector2Array([tip, tip + back * 11.0 + back.orthogonal() * 7.0, tip + back * 11.0 - back.orthogonal() * 7.0]), stroke_col)
			return
		if kind == "NARROW":
			for side: float in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([Vector2(31.0 + side * 21.0, 47.0), Vector2(31.0 + side * 21.0, 34.0), Vector2(31.0 + side * 9.0, 22.0), Vector2(31.0 + side * 9.0, 6.0)]), stroke_col, 4.5, true)
			return
		if kind == "ROCK":
			# Clean lane diagram: hazard block on RIGHT (dir_sign > 0) or LEFT (dir_sign < 0) + dodge line!
			var cx_r: float = 31.0
			draw_line(Vector2(14.0, 48.0), Vector2(14.0, 6.0), Color(stroke_col.r, stroke_col.g, stroke_col.b, 0.35), 2.5, true)
			draw_line(Vector2(48.0, 48.0), Vector2(48.0, 6.0), Color(stroke_col.r, stroke_col.g, stroke_col.b, 0.35), 2.5, true)
			var block_x: float = 33.0 if dir_sign > 0 else 15.0
			draw_rect(Rect2(block_x, 18.0, 14.0, 16.0), Color("#FF5533"), true)
			draw_rect(Rect2(block_x, 18.0, 14.0, 16.0), stroke_col, false, 2.0)
			# Crisp arrow showing the CLEAR side to pass on!
			var pass_x: float = 22.0 if dir_sign > 0 else 40.0
			draw_line(Vector2(cx_r, 48.0), Vector2(pass_x, 34.0), stroke_col, 3.8, true)
			draw_line(Vector2(pass_x, 34.0), Vector2(pass_x, 12.0), stroke_col, 3.8, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(pass_x, 6.0),
				Vector2(pass_x - 6.0, 16.0),
				Vector2(pass_x + 6.0, 16.0),
			]), stroke_col)
			return
		if kind == "JUMP":
			var jpts := PackedVector2Array([
				Vector2(8.0, 42.0), Vector2(24.0, 22.0), Vector2(36.0, 16.0),
				Vector2(44.0, 22.0), Vector2(54.0, 42.0)
			])
			draw_polyline(jpts, stroke_col, 4.5, true)
			draw_line(Vector2(8.0, 46.0), Vector2(54.0, 46.0), stroke_col, 2.0, true)
			return

		var sx: float = float(dir_sign)
		var pts := PackedVector2Array()
		if grade <= 1:
			pts.append(Vector2(cx - sx * 10.0, 46.0))
			pts.append(Vector2(cx - sx * 10.0, 18.0))
			pts.append(Vector2(cx, 10.0))
			pts.append(Vector2(cx + sx * 10.0, 18.0))
			pts.append(Vector2(cx + sx * 10.0, 38.0))
		elif grade == 2:
			pts.append(Vector2(cx - sx * 8.0, 46.0))
			pts.append(Vector2(cx - sx * 8.0, 22.0))
			pts.append(Vector2(cx, 14.0))
			pts.append(Vector2(cx + sx * 18.0, 18.0))
		elif grade <= 4:
			pts.append(Vector2(cx - sx * 8.0, 46.0))
			pts.append(Vector2(cx - sx * 4.0, 26.0))
			pts.append(Vector2(cx + sx * 14.0, 12.0))
		else:
			pts.append(Vector2(cx - sx * 4.0, 46.0))
			pts.append(Vector2(cx + sx * 2.0, 26.0))
			pts.append(Vector2(cx + sx * 10.0, 10.0))

		draw_polyline(pts, stroke_col, 5.0, true)
		var tip: Vector2 = pts[pts.size() - 1]
		var prev: Vector2 = pts[pts.size() - 2]
		var d: Vector2 = (tip - prev).normalized()
		var n: Vector2 = Vector2(-d.y, d.x)
		var head := PackedVector2Array([
			tip + d * 4.0,
			tip - d * 9.0 + n * 7.5,
			tip - d * 9.0 - n * 7.5,
		])
		draw_colored_polygon(head, stroke_col)

## Side view of a mountain road: driven part filled, car as a dot, height gained in metres.
class ClimbProfile extends Control:
	var heights: PackedFloat32Array = []
	var done: float = 0.0
	var metres: int = 0
	var unit: float = 1.0

	func _draw() -> void:
		if heights.is_empty():
			return
		draw_style_box(BauhausPalette.make_stylebox(Color(0.07, 0.085, 0.11, 0.72), Color(1, 1, 1, 0.14), 1, Vector2.ZERO, 6), Rect2(Vector2.ZERO, size))
		var area := Rect2(10.0 * unit, 28.0 * unit, size.x - 20.0 * unit, size.y - 38.0 * unit)
		var n: int = heights.size()
		var line: PackedVector2Array = []
		var fill: PackedVector2Array = []
		var car := Vector2.ZERO
		for i in range(n):
			var u: float = float(i) / float(n - 1)
			var p := area.position + Vector2(u * area.size.x, (1.0 - heights[i]) * area.size.y)
			line.append(p)
			if u <= done:
				fill.append(p)
				car = p
		if fill.size() > 2 and car.y < area.end.y - 1.0:
			fill.append(Vector2(car.x, area.end.y + 1.0))
			fill.append(Vector2(area.position.x, area.end.y + 1.0))
			draw_colored_polygon(fill, Color(BauhausPalette.YELLOW, 0.55))
		draw_polyline(line, BauhausPalette.CREAM, 2.5 * unit, true)
		draw_circle(car, 5.0 * unit, BauhausPalette.RED)
		draw_arc(car, 5.0 * unit, 0.0, TAU, 20, BauhausPalette.CREAM, 1.5 * unit, true)
		draw_string(get_theme_default_font(), Vector2(10.0, 20.0) * unit, "HÖHE  +%d m" % metres, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * unit), BauhausPalette.CREAM)

class RallyStartLights extends Control:
	var lit_count: int = 0 # 0..3 top stages: ROT, ROT, GELB
	var is_go: bool = false

	func set_state(p_lit: int, p_go: bool) -> void:
		lit_count = clampi(p_lit, 0, 3)
		is_go = p_go
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var pad_x: float = w * 0.04
		var inner_w: float = w - pad_x * 2.0
		var bay_w: float = inner_w / 3.0
		var r: float = minf(bay_w * 0.28, h * 0.175)
		var top_y: float = h * 0.30
		var bot_y: float = h * 0.72

		# Brushed metallic top rail accent
		draw_rect(Rect2(0.0, 0.0, w, maxf(3.0, h * 0.045)), Color(0.24, 0.27, 0.32, 0.92), true)

		for i in range(3):
			var bx: float = pad_x + bay_w * float(i)
			var cx: float = bx + bay_w * 0.5
			var bay_rect := Rect2(bx + bay_w * 0.08, h * 0.09, bay_w * 0.84, h * 0.82)
			# Individual recessed lamp bay
			draw_rect(bay_rect, Color(0.045, 0.052, 0.065, 0.96), true)
			draw_rect(bay_rect, Color(1.0, 1.0, 1.0, 0.09), false, maxf(1.0, r * 0.06))

			# Sun visor hoods over upper & lower lenses
			var vw: float = r * 2.18
			var vh: float = maxf(3.0, r * 0.26)
			draw_rect(Rect2(cx - vw * 0.5, top_y - r * 1.18, vw, vh), Color(0.16, 0.18, 0.22, 1.0), true)
			draw_rect(Rect2(cx - vw * 0.5, bot_y - r * 1.18, vw, vh), Color(0.16, 0.18, 0.22, 1.0), true)

			# Upper lens: columns 0 & 1 = ROT, column 2 = GELB!
			var is_yellow_bay: bool = (i == 2)
			var top_on: bool = (not is_go) and (i < lit_count)
			draw_circle(Vector2(cx, top_y), r * 1.08, Color(0.03, 0.035, 0.045, 1.0))
			if top_on:
				if is_yellow_bay:
					draw_circle(Vector2(cx, top_y), r * 1.48, Color(1.0, 0.78, 0.12, 0.26))
					draw_circle(Vector2(cx, top_y), r * 1.24, Color(1.0, 0.82, 0.16, 0.36))
					draw_circle(Vector2(cx, top_y), r, Color("#FFC226"))
					draw_circle(Vector2(cx - r * 0.24, top_y - r * 0.24), r * 0.30, Color(1.0, 0.96, 0.80, 0.76))
				else:
					draw_circle(Vector2(cx, top_y), r * 1.48, Color(1.0, 0.16, 0.08, 0.24))
					draw_circle(Vector2(cx, top_y), r * 1.24, Color(1.0, 0.22, 0.10, 0.34))
					draw_circle(Vector2(cx, top_y), r, Color("#FF2B1C"))
					draw_circle(Vector2(cx - r * 0.24, top_y - r * 0.24), r * 0.30, Color(1.0, 0.84, 0.76, 0.72))
			else:
				var off_col := Color("#2B2410") if is_yellow_bay else Color("#291314")
				draw_circle(Vector2(cx, top_y), r, off_col)
				draw_circle(Vector2(cx - r * 0.22, top_y - r * 0.22), r * 0.18, Color(1.0, 1.0, 1.0, 0.06))

			# Lower lens (GREEN — ALL 3 light up on stage 4!)
			draw_circle(Vector2(cx, bot_y), r * 1.08, Color(0.03, 0.035, 0.045, 1.0))
			if is_go:
				draw_circle(Vector2(cx, bot_y), r * 1.52, Color(0.16, 0.96, 0.48, 0.26))
				draw_circle(Vector2(cx, bot_y), r * 1.26, Color(0.22, 0.96, 0.52, 0.38))
				draw_circle(Vector2(cx, bot_y), r, Color("#27EE7A"))
				draw_circle(Vector2(cx - r * 0.24, bot_y - r * 0.24), r * 0.30, Color(0.84, 1.0, 0.90, 0.74))
			else:
				draw_circle(Vector2(cx, bot_y), r, Color("#11261B"))
				draw_circle(Vector2(cx - r * 0.22, bot_y - r * 0.22), r * 0.18, Color(1.0, 1.0, 1.0, 0.06))

class LaunchRpmGauge extends Control:
	var rpm: float = 0.08 # 0.0 .. 1.0
	var sweet_min: float = 0.66
	var sweet_max: float = 0.85
	var style: String = "analog_italy" # analog_classic, analog_italy, analog_wrc, analog_turbo, digital_groupb

	func set_style(p_style: String) -> void:
		style = p_style
		queue_redraw()

	func set_rpm(p_rpm: float, p_smin: float = 0.66, p_smax: float = 0.85) -> void:
		rpm = clampf(p_rpm, 0.0, 1.0)
		sweet_min = p_smin
		sweet_max = p_smax
		queue_redraw()

	func _draw() -> void:
		if style == "digital_groupb":
			_draw_digital_groupb()
		else:
			_draw_analog_round()

	func _draw_analog_round() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.54)
		var r: float = minf(size.x * 0.44, size.y * 0.44)
		var a0: float = deg_to_rad(135.0)
		var span: float = deg_to_rad(270.0)

		# Era-specific dial theme
		var face_col := Color(0.06, 0.07, 0.085, 0.98)
		var bezel_col := Color(0.70, 0.72, 0.76, 1.0)
		var needle_col := Color("#FF5B26")
		var tick_col := Color(0.94, 0.90, 0.82, 0.88)
		var ticks_n := 8
		var show_shift_led := false

		match style:
			"analog_classic":
				face_col = Color(0.06, 0.065, 0.07, 0.98)
				bezel_col = Color(0.78, 0.77, 0.74, 1.0) # brushed chrome 70s rim
				needle_col = Color("#FF6A22")
				tick_col = Color(0.95, 0.91, 0.80, 0.92)
				ticks_n = 7
			"analog_italy":
				face_col = Color(0.11, 0.115, 0.13, 0.98)
				bezel_col = Color("#C9422C") # terracotta ring
				needle_col = Color("#FAF4E8")
				tick_col = Color(0.96, 0.92, 0.84, 0.90)
				ticks_n = 8
				show_shift_led = true
			"analog_wrc":
				face_col = Color(0.06, 0.10, 0.18, 0.98) # midnight rally blue
				bezel_col = Color("#E6B325") # golden ochre bezel
				needle_col = Color("#FFD438")
				tick_col = Color(0.92, 0.95, 1.0, 0.90)
				ticks_n = 9
				show_shift_led = true
			"analog_turbo":
				face_col = Color(0.045, 0.048, 0.056, 0.99)
				bezel_col = Color(0.42, 0.44, 0.48, 1.0) # chunky motorsport steel pod
				needle_col = Color("#FF2D1E")
				tick_col = Color(0.96, 0.94, 0.90, 0.92)
				ticks_n = 8
				show_shift_led = true

		# Outer bezel & face
		draw_circle(c, r * 1.11, Color(0.02, 0.025, 0.032, 0.95))
		draw_circle(c, r * 1.05, bezel_col)
		draw_circle(c, r * 0.97, face_col)
		draw_arc(c, r * 0.97, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.12), maxf(1.2, r * 0.03), true)

		# Subtle colored scale ring + Sweet Spot arc + Redline arc
		var arc_r: float = r * 0.82
		var arc_w: float = maxf(4.0, r * 0.13)
		draw_arc(c, arc_r, a0, a0 + span, 44, Color(1.0, 1.0, 1.0, 0.08), arc_w, true)
		var sw_a0: float = a0 + span * sweet_min
		var sw_a1: float = a0 + span * sweet_max
		draw_arc(c, arc_r, sw_a0, sw_a1, 20, Color("#27EE7A"), arc_w * 1.08, true)
		draw_arc(c, arc_r, sw_a1, a0 + span, 16, Color("#FF2E1E"), arc_w, true)

		# Crisp radial tick marks
		for k in range(ticks_n + 1):
			var u: float = float(k) / float(ticks_n)
			var ang: float = a0 + span * u
			var d := Vector2(cos(ang), sin(ang))
			var col_t := Color("#FF5544") if u > sweet_max else (Color("#27EE7A") if u >= sweet_min else tick_col)
			draw_line(c + d * (r * 0.66), c + d * (r * 0.90), col_t, maxf(2.0, r * 0.045), true)
			if k < ticks_n:
				var ang_m: float = a0 + span * (u + 0.5 / float(ticks_n))
				var dm := Vector2(cos(ang_m), sin(ang_m))
				draw_line(c + dm * (r * 0.76), c + dm * (r * 0.89), Color(tick_col.r, tick_col.g, tick_col.b, 0.50), maxf(1.0, r * 0.025), true)

		# Optional top shift-light LED
		if show_shift_led:
			var led_pos := Vector2(c.x, c.y - r * 0.44)
			var in_sweet: bool = rpm >= sweet_min and rpm <= sweet_max
			var over: bool = rpm > sweet_max
			var led_col := Color("#FF2B1C") if over else (Color("#27EE7A") if in_sweet else Color(0.18, 0.20, 0.24, 0.9))
			if in_sweet or over:
				draw_circle(led_pos, r * 0.16, Color(led_col.r, led_col.g, led_col.b, 0.30))
			draw_circle(led_pos, r * 0.095, led_col)

		# Sweeping live analog needle with counterbalance tail!
		var na: float = a0 + span * rpm
		var nd := Vector2(cos(na), sin(na))
		draw_line(c - nd * (r * 0.18), c + nd * (r * 0.85), Color(0, 0, 0, 0.45), maxf(3.0, r * 0.085), true)
		draw_line(c - nd * (r * 0.18), c + nd * (r * 0.85), needle_col, maxf(2.4, r * 0.062), true)
		draw_circle(c, r * 0.14, Color(0.20, 0.22, 0.26, 1.0))
		draw_circle(c, r * 0.075, bezel_col)

	func _draw_digital_groupb() -> void:
		# Iconic 80s Group-B stepped LED arc dash (Monza B4 signature!)
		var w: float = size.x
		var h: float = size.y
		var segs := 18
		var pad_x: float = w * 0.04
		var inner_w: float = w - pad_x * 2.0
		var gap: float = maxf(2.0, inner_w * 0.012)
		var sw: float = (inner_w - gap * float(segs - 1)) / float(segs)

		# Sleek dark digital frame
		draw_rect(Rect2(0.0, h * 0.10, w, h * 0.80), Color(0.04, 0.045, 0.058, 0.96), true)
		draw_rect(Rect2(0.0, h * 0.10, w, h * 0.80), Color(0.85, 0.26, 0.18, 0.42), false, maxf(1.5, h * 0.025))

		for i in range(segs):
			var u: float = (float(i) + 0.5) / float(segs)
			var bh: float = h * lerpf(0.26, 0.62, pow(u, 0.75))
			var x: float = pad_x + float(i) * (sw + gap)
			var y: float = h * 0.82 - bh
			var is_sweet: bool = (u >= sweet_min and u <= sweet_max)
			var is_red: bool = (u > sweet_max)
			var lit: bool = (u <= rpm + 0.02)
			var base_col := Color("#FF2D1E") if is_red else (Color("#27EE7A") if is_sweet else Color("#E69E24"))
			var col := base_col if lit else Color(base_col.r * 0.22, base_col.g * 0.22, base_col.b * 0.22, 0.65)
			draw_rect(Rect2(x, y, sw, bh), col, true)
			if is_sweet:
				draw_rect(Rect2(x, h * 0.84, sw, maxf(2.5, h * 0.045)), Color("#27EE7A"), true)
			elif is_red:
				draw_rect(Rect2(x, h * 0.84, sw, maxf(2.5, h * 0.045)), Color("#FF2D1E"), true)

# Longest texts of the start light panel
const COUNTDOWN_TITLES: Array[String] = ["ACHTUNG!", "ÜBERDREHT!", "PERFEKT!"]
const COUNTDOWN_HINTS: Array[String] = ["BELIEBIGE TASTE / TIPPEN", "ÜBERDREHT · KURZ LOSLASSEN!", "OPTIMAL · TIPPEN ZUM HALTEN", "LOSLASSEN & NEU GAS!"]
var _countdown_center: CenterContainer
var _countdown_lights: RallyStartLights
var _countdown_rpm: LaunchRpmGauge
var _countdown_lbl: Label
var _countdown_sub_lbl: Label
var _countdown_fading: bool = false
var _countdown_alpha: float = 1.0
var _finish_root: Control
var _finish_title: Label
var _finish_sub: Label
var _finish_rows: VBoxContainer
var _pause_root: Control
var _mute_btn: Button
var _touch_btn: Button
var _assist_btn: Button
var _copilot_btn: Button
var _ghost_btn: Button
var _touch_ui_on: bool = false
var _menu_box: PanelContainer
var _menu_kicker: Label
var _menu_title: Label
var _menu_ctrl_lbl: Label
var _speed_unit_lbl: Label
var _banner_center: CenterContainer
var _wrong_way_center: CenterContainer
var _wrong_way_lbl: Label
var _pacenote_center: CenterContainer
var _finish_card: PanelContainer
var _pause_title_lbl: Label
var _tr_box: VBoxContainer
var _tl_box: HBoxContainer
var _br_box: VBoxContainer
var _min_font: int = 0 # smallest readable font on phones (viewport units)
var _min_tap: float = 0.0 # smallest comfortable touch target (viewport units)
var _finish_buttons: Array[Button] = []
var cards := TitleCards.new()
var share_page := SharePage.new()
var service_page := ServicePage.new()
var damage_view := DamageView.new()
var _share_btn: Button
var car_reveal := CarReveal.new()
var _car_page := CarPage.new()
var _pause_buttons: Array[Button] = []
var _pacenote_panel: PanelContainer
var _pacenote_icon: PaceNoteIcon
var _pacenote_grade: Label
var _pacenote_dist: Label
var _last_pacenote_key: String = ""

var _is_muted := false
var _joy_nav_cd: float = 0.0
var _joy_nav_dir: Vector2 = Vector2.ZERO
# Left stick in the menu: one push is one step. Pushed counts late, let go counts early, so trembling does nothing.
const STICK_ON := 0.65
const STICK_OFF := 0.35
const STICK_FIRST := 0.55 # s until a held stick goes on
const STICK_NEXT := 0.30 # s between further steps
var _joy_sticks: Dictionary = {} # device -> position
var _joy_nav_dev: int = -1
var _joy_nav_wait: bool = false # the stick has to go back to the middle first
var _joy_nav_page: Button # first button of the page where the push began
var _joy_r2_held: bool = false
var _menu_input_guard: float = 0.0

const GLASS_DARK := Color(0.09, 0.105, 0.13, 0.74)
const GLASS_CREAM := Color(0.94, 0.90, 0.83, 0.92)
const HAIRLINE := Color(1.0, 1.0, 1.0, 0.16)

func _ready() -> void:
	layer = 10
	_build_menu()
	_build_hud()
	_build_countdown()
	_build_finish()
	_build_pause()
	_build_settings()
	add_child(cards)
	add_child(car_reveal)
	_build_loading()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	show_menu()

func _make_label(text: String, font_size: int, color: Color = BauhausPalette.CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	return l

func _make_button(text: String, bg: Color, fg: Color = BauhausPalette.CREAM, font_size: int = 19) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 52)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(bg, Color(1, 1, 1, 0.18), 1, Vector2(0, 6), 6))
	b.add_theme_stylebox_override("hover", BauhausPalette.make_stylebox(bg.lightened(0.12), Color(1, 1, 1, 0.42), 2, Vector2(0, 8), 6))
	b.add_theme_stylebox_override("pressed", BauhausPalette.make_stylebox(bg.darkened(0.10), Color(1, 1, 1, 0.12), 1, Vector2(0, 2), 6))
	b.add_theme_stylebox_override("focus", BauhausPalette.make_stylebox(bg.lightened(0.14), BauhausPalette.CREAM, 3, Vector2(0, 8), 6))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

func _make_medal_disc() -> Panel:
	var p := Panel.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _style_medal_disc(p: Panel, medal: int, px: float) -> void:
	p.custom_minimum_size = Vector2(px, px)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RallyProgress.MEDAL_COLORS[medal]
	sb.border_color = sb.bg_color.lightened(0.45)
	sb.set_border_width_all(maxi(int(px * 0.10), 1))
	sb.set_corner_radius_all(int(px * 0.5))
	p.add_theme_stylebox_override("panel", sb)

func _build_menu() -> void:
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_root)

	# Sleek Art-of-Rally bottom-anchored editorial card: Rallye is the undisputed hero CTA,
	# 2-column low profile on Desktop/Landscape & crisp single-column sheet on Mobile Portrait!
	var box := PanelContainer.new()
	_menu_box = box
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 44
	box.offset_bottom = -36
	box.offset_top = -36
	box.offset_right = 1120
	var csb := BauhausPalette.make_stylebox(Color(0.075, 0.088, 0.11, 0.78), HAIRLINE, 1, Vector2(0, 14), 14)
	csb.content_margin_left = 28
	csb.content_margin_right = 28
	csb.content_margin_top = 22
	csb.content_margin_bottom = 20
	box.add_theme_stylebox_override("panel", csb)
	_menu_root.add_child(box)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 12)
	box.add_child(outer_vb)

	# Top editorial header row (kicker + title on left, subtle Time-Trial record on right)
	var hdr_row := HBoxContainer.new()
	_menu_hdr_row = hdr_row
	hdr_row.add_theme_constant_override("separation", 16)
	hdr_row.alignment = BoxContainer.ALIGNMENT_END
	outer_vb.add_child(hdr_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	hdr_row.add_child(title_vb)

	var kicker := _make_label("MODUS WÄHLEN", 12, BauhausPalette.YELLOW)
	_menu_kicker = kicker
	title_vb.add_child(kicker)

	var title := _make_label("BAUHAUS GP", 44, BauhausPalette.CREAM)
	_menu_title = title
	title_vb.add_child(title)

	var rule := ColorRect.new()
	_menu_rule = rule
	rule.color = BauhausPalette.YELLOW
	rule.custom_minimum_size = Vector2(76, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_vb.add_child(rule)

	var hdr_right_vb := VBoxContainer.new()
	hdr_right_vb.alignment = BoxContainer.ALIGNMENT_END
	hdr_right_vb.add_theme_constant_override("separation", 6)
	hdr_row.add_child(hdr_right_vb)

	_fullscreen_btn = _make_button("VOLLBILD", Color(0.18, 0.22, 0.28, 0.92), BauhausPalette.YELLOW, 12)
	_fullscreen_btn.custom_minimum_size = Vector2(118, 36)
	_fullscreen_btn.visible = false
	_fullscreen_btn.pressed.connect(_on_fullscreen_pressed)
	# Side by side: stacked they would push the menu off flat phone screens
	var hdr_btns := HBoxContainer.new()
	hdr_btns.alignment = BoxContainer.ALIGNMENT_END
	hdr_btns.add_theme_constant_override("separation", 8)
	hdr_right_vb.add_child(hdr_btns)
	hdr_btns.add_child(_fullscreen_btn)

	_fullscreen_hint_lbl = _make_label("Vollbild hier nicht verfügbar · Tipp: Zum Home-Bildschirm", 11, Color(0.95, 0.84, 0.56, 0.86), HORIZONTAL_ALIGNMENT_RIGHT)
	_fullscreen_hint_lbl.visible = false
	hdr_right_vb.add_child(_fullscreen_hint_lbl)

	_settings_open_btn = _make_button("EINSTELLUNGEN", Color(0.18, 0.22, 0.28, 0.92), BauhausPalette.CREAM, 13)
	_settings_open_btn.custom_minimum_size = Vector2(150, 36)
	_settings_open_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_settings_open_btn.pressed.connect(open_settings)
	hdr_btns.add_child(_settings_open_btn)
	_init_web_fullscreen()

	# --- STEP 1: MODE TILES ---
	_mode_page = GridContainer.new()
	_mode_page.add_theme_constant_override("h_separation", 14)
	_mode_page.add_theme_constant_override("v_separation", 14)
	outer_vb.add_child(_mode_page)
	for i in range(MENU_MODES.size()):
		_add_mode_tile(i)
	_unlocks_open_btn = _make_button("FREISCHALTUNGEN", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.YELLOW, 15)
	_unlocks_open_btn.pressed.connect(open_unlocks)
	_shop_open_btn = _make_button("GARAGE & WERKSTATT", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.YELLOW, 15)
	_shop_open_btn.pressed.connect(open_garage)
	_career_row = HBoxContainer.new()
	_career_row.add_theme_constant_override("separation", 12)
	for cb: Button in [_unlocks_open_btn, _shop_open_btn]:
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_career_row.add_child(cb)
	_unlocks_open_btn.size_flags_stretch_ratio = 1.25
	outer_vb.add_child(_career_row)

	# --- STEP 2: OPTIONS OF THE CHOSEN MODE + CAR ---
	# Responsive 2-column content area (stacks cleanly vertically in Mobile Portrait!)
	var cols := BoxContainer.new()
	_menu_cols = cols
	cols.add_theme_constant_override("separation", 18)
	outer_vb.add_child(cols)

	# --- LEFT COLUMN: OPTIONS + START ---
	var left_col := VBoxContainer.new()
	_menu_left_col = left_col
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.28
	left_col.add_theme_constant_override("separation", 10)
	cols.add_child(left_col)

	_stage_panel = PanelContainer.new()
	var st_sb := BauhausPalette.make_stylebox(Color(0.10, 0.11, 0.14, 0.76), HAIRLINE, 1, Vector2.ZERO, 10)
	st_sb.content_margin_left = 14
	st_sb.content_margin_right = 14
	st_sb.content_margin_top = 12
	st_sb.content_margin_bottom = 12
	_stage_panel.add_theme_stylebox_override("panel", st_sb)
	_stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(_stage_panel)

	var st_card_vb := VBoxContainer.new()
	st_card_vb.add_theme_constant_override("separation", 10)
	_stage_panel.add_child(st_card_vb)

	var st_top_hdr := HBoxContainer.new()
	_stage_top_hdr = st_top_hdr
	st_top_hdr.add_theme_constant_override("separation", 8)
	st_card_vb.add_child(st_top_hdr)
	_stage_hdr_lbl = _make_label("", 11, BauhausPalette.YELLOW)
	_stage_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_top_hdr.add_child(_stage_hdr_lbl)
	_stage_best_lbl = _make_label("BEST --:--.--", 11, Color(0.95, 0.88, 0.68, 0.90), HORIZONTAL_ALIGNMENT_RIGHT)
	st_top_hdr.add_child(_stage_best_lbl)

	_biome_row = GridContainer.new()
	_biome_row.columns = 4
	_biome_row.add_theme_constant_override("h_separation", 6)
	_biome_row.add_theme_constant_override("v_separation", 6)
	st_card_vb.add_child(_biome_row)
	for bi in range(TrackCatalog.BIOMES.size()):
		var bb := _make_button(ScenarioCatalog.get_scenario(bi).display_name.to_upper(), BIOME_COLORS[bi], BauhausPalette.CREAM, 12)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.pressed.connect(func():
			if Career.is_open(_biome_lock(bi), _save):
				biome_selected.emit(bi)
			else:
				open_unlocks(_biome_lock(bi))
		)
		_biome_row.add_child(bb)
		_biome_btns.append(bb)

	# All tracks of the page at a glance, with their best medal
	_tile_grid = GridContainer.new()
	for k: String in ["h_separation", "v_separation"]:
		_tile_grid.add_theme_constant_override(k, 6)
	st_card_vb.add_child(_tile_grid)
	for ti in range(6):
		var tile := TrackTile.new()
		tile.pressed.connect(func():
			if int(MENU_MODES[_menu_sel]["mode"]) == 3:
				endurance_diff_selected.emit(ti)
			else:
				stage_selected.emit(ti)
		)
		_tile_grid.add_child(tile)
		_tiles.append(tile)

	var st_row := BoxContainer.new()
	_stage_row = st_row
	st_row.add_theme_constant_override("separation", 10)
	st_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_card_vb.add_child(st_row)

	var st_mid_vb := VBoxContainer.new()
	st_mid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_mid_vb.add_theme_constant_override("separation", 2)
	st_row.add_child(st_mid_vb)

	_stage_desc_lbl = _make_label("Weites Tal · Sanfte Hügel · 2 Bäche", 11, Color(0.94, 0.90, 0.82, 0.78))
	_stage_desc_lbl.clip_text = true
	_stage_desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	st_mid_vb.add_child(_stage_desc_lbl)

	# Target times; reached medals are bright, missing ones dimmed
	_medal_row = HBoxContainer.new()
	_medal_row.add_theme_constant_override("separation", 6)
	st_mid_vb.add_child(_medal_row)
	for mi in range(3):
		var disc := _make_medal_disc()
		_medal_row.add_child(disc)
		_medal_discs.append(disc)
		var ml := _make_label("", 12, BauhausPalette.CREAM)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_medal_row.add_child(ml)
		_medal_lbls.append(ml)

	_random_note = _make_label("", 12, Color(0.94, 0.90, 0.82, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_random_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_card_vb.add_child(_random_note)

	_ai_panel = PanelContainer.new()
	_ai_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	st_card_vb.add_child(_ai_panel)
	var ap_vb := VBoxContainer.new()
	ap_vb.add_theme_constant_override("separation", 6)
	_ai_panel.add_child(ap_vb)
	var ai_hdr := HBoxContainer.new()
	ai_hdr.add_theme_constant_override("separation", 8)
	ap_vb.add_child(ai_hdr)
	_ai_hdr_lbl = _make_label("GEGNER  ·  ANTIPPEN WECHSELT DAS AUTO", 11, Color(0.92, 0.88, 0.80, 0.78))
	_ai_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ai_hdr.add_child(_ai_hdr_lbl)
	_ai_rand_btn = _make_button("ZUFALL", Color(0.22, 0.27, 0.34, 0.90), BauhausPalette.YELLOW, 12)
	_ai_rand_btn.pressed.connect(func(): ai_cars_randomize_requested.emit())
	ai_hdr.add_child(_ai_rand_btn)
	_ai_row = BoxContainer.new()
	_ai_row.add_theme_constant_override("separation", 8)
	ap_vb.add_child(_ai_row)
	_ai_car_btns.clear()
	for slot_i in range(3):
		var slot_cap: int = slot_i
		var ab := _make_button("KI %d" % (slot_i + 1), Color(0.14, 0.16, 0.20, 0.92), BauhausPalette.CREAM, 12)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.clip_text = true
		ab.pressed.connect(func(): ai_car_cycle_requested.emit(slot_cap))
		_ai_row.add_child(ab)
		_ai_car_btns.append(ab)
	set_ai_cars(_ai_car_indices)

	# Biome, allowed weather & night apply to every mode
	_env_row = HBoxContainer.new()
	_env_row.add_theme_constant_override("separation", 6)
	st_card_vb.add_child(_env_row)

	_weather_btn = _make_button("WETTER: KLAR", Color(0.16, 0.26, 0.30, 0.92), BauhausPalette.YELLOW, 12)
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.size_flags_stretch_ratio = 0.95
	_weather_btn.custom_minimum_size = Vector2(0, 38)
	_weather_btn.pressed.connect(func(): weather_cycle_requested.emit())
	_env_row.add_child(_weather_btn)

	_night_btn = _make_button("TAG", Color(0.24, 0.28, 0.34, 0.92), BauhausPalette.CREAM, 12)
	_night_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_night_btn.size_flags_stretch_ratio = 0.62
	_night_btn.custom_minimum_size = Vector2(0, 38)
	_night_btn.pressed.connect(func(): night_toggled.emit())
	_env_row.add_child(_night_btn)

	# Empty space instead of stretched rows when the car card is taller
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	st_card_vb.add_child(gap)

	var cta_row := HBoxContainer.new()
	_cta_row = cta_row
	cta_row.add_theme_constant_override("separation", 10)
	st_card_vb.add_child(cta_row)

	_menu_back_btn = _make_button("‹ ZURÜCK", Color(0.20, 0.23, 0.28, 0.92), BauhausPalette.CREAM, 14)
	_menu_back_btn.pressed.connect(close_menu_setup)
	cta_row.add_child(_menu_back_btn)

	_start_btn = _make_button("STARTEN", BauhausPalette.YELLOW, BauhausPalette.INK, 22)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_emit_start)
	cta_row.add_child(_start_btn)


	# --- RIGHT COLUMN: COMPACT 3D VEHICLE SHOWCASE CARD ---
	_car_panel = PanelContainer.new()
	_car_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_panel.size_flags_stretch_ratio = 0.96
	var cp_sb := BauhausPalette.make_stylebox(Color(1.0, 1.0, 1.0, 0.06), HAIRLINE, 1, Vector2.ZERO, 10)
	cp_sb.content_margin_left = 14
	cp_sb.content_margin_right = 14
	cp_sb.content_margin_top = 12
	cp_sb.content_margin_bottom = 12
	_car_panel.add_theme_stylebox_override("panel", cp_sb)
	cols.add_child(_car_panel)

	var cp_main_row := VBoxContainer.new()
	_car_main_row = cp_main_row
	cp_main_row.add_theme_constant_override("separation", 8)
	cp_main_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_car_panel.add_child(cp_main_row)

	# Only the class is chosen here, it is driven with the favourite car of that class
	_class_row = HBoxContainer.new()
	_class_row.add_theme_constant_override("separation", 6)
	cp_main_row.add_child(_class_row)
	for cls: String in CarCatalogScript.CLASSES + ([CarCatalogScript.FUN] as Array[String]):
		var cb := _make_button(cls, LOCKED_COL, BauhausPalette.CREAM, 15)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_theme_constant_override("line_spacing", -2)
		cb.pressed.connect(_on_class_pressed.bind(cls))
		_class_row.add_child(cb)
		_class_btns[cls] = cb
	# In the Wüstentour its own vehicles take the place of the classes
	_desert_row = HBoxContainer.new()
	_desert_row.add_theme_constant_override("separation", 6)
	_desert_row.visible = false
	cp_main_row.add_child(_desert_row)
	for i: int in CarCatalogScript.in_class(CarCatalogScript.DESERT):
		var db := _make_button(CarCatalogScript.get_car_resource(i).tag.get_slice(" · ", 0).to_upper(), LOCKED_COL, BauhausPalette.CREAM, 12)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.clip_text = true
		db.pressed.connect(func(): car_selected.emit(i))
		_desert_row.add_child(db)
		_desert_btns[i] = db

	_build_car_preview(cp_main_row)

	var top_car_row := HBoxContainer.new()
	_car_top_row = top_car_row
	top_car_row.add_theme_constant_override("separation", 8)
	top_car_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_main_row.add_child(top_car_row)

	var name_vb := VBoxContainer.new()
	name_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_vb.add_theme_constant_override("separation", 0)
	top_car_row.add_child(name_vb)

	var name_top := HBoxContainer.new()
	_car_name_row = name_top
	name_top.add_theme_constant_override("separation", 6)
	name_vb.add_child(name_top)
	_car_name_lbl = _make_label("Valenza HF", 17, BauhausPalette.CREAM)
	_car_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_kmh_lbl = _make_label("172 KM/H", 12, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	name_top.add_child(_car_name_lbl)
	name_top.add_child(_car_kmh_lbl)
	_car_tag_lbl = _make_label("Gruppe A · Präziser Allrounder", 11, Color(0.92, 0.88, 0.80, 0.72))
	name_vb.add_child(_car_tag_lbl)

	_garage_btn = _make_button("AUTO\nWECHSELN", Color(0.18, 0.21, 0.26, 0.90), BauhausPalette.YELLOW, 13)
	_garage_btn.pressed.connect(open_garage)
	top_car_row.add_child(_garage_btn)

	var medal_hdr := HBoxContainer.new()
	cp_main_row.add_child(medal_hdr)
	_car_strip_lbl = _make_label("MEDAILLE MIT DIESEM AUTO", 11, Color(0.92, 0.88, 0.80, 0.78))
	_car_strip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_strip_lbl.clip_text = true
	medal_hdr.add_child(_car_strip_lbl)
	_car_medal_lbl = _make_label("", 11, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	medal_hdr.add_child(_car_medal_lbl)
	_car_stats_grid = GridContainer.new()
	_car_stats_grid.columns = 2
	_car_stats_grid.add_theme_constant_override("h_separation", 12)
	_car_stats_grid.add_theme_constant_override("v_separation", 5)
	cp_main_row.add_child(_car_stats_grid)

	_car_stat_labels.clear()
	_car_stat_bars.clear()
	var stat_names: Array[String] = ["TEMPO", "BESCHLEUNIGUNG", "LENKUNG", "GELÄNDE"]
	for sn: String in stat_names:
		var svb := VBoxContainer.new()
		svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		svb.add_theme_constant_override("separation", 3)
		var sl := _make_label(sn, 12, Color(0.92, 0.88, 0.80, 0.72))
		var sb_bar := ProgressBar.new()
		sb_bar.max_value = 100.0
		sb_bar.show_percentage = false
		sb_bar.custom_minimum_size = Vector2(0.0, 8.0)
		var bg_st := StyleBoxFlat.new()
		bg_st.bg_color = Color(0.06, 0.07, 0.09, 0.78)
		bg_st.set_corner_radius_all(4)
		var fg_st := StyleBoxFlat.new()
		fg_st.bg_color = BauhausPalette.YELLOW
		fg_st.set_corner_radius_all(4)
		sb_bar.add_theme_stylebox_override("background", bg_st)
		sb_bar.add_theme_stylebox_override("fill", fg_st)
		svb.add_child(sl)
		svb.add_child(sb_bar)
		_car_stats_grid.add_child(svb)
		_car_stat_labels.append(sl)
		_car_stat_bars.append(sb_bar)

	set_selected_car(_sel_car_idx)

	var ctrl_lbl := _make_label("WASD / Pfeile / Stick / Steuerkreuz  ·  Enter / A / R2  OK  ·  Q/E / L1/R1  Klasse  ·  R  Zurücksetzen", 11, Color(0.92, 0.88, 0.80, 0.56))
	_menu_ctrl_lbl = ctrl_lbl
	outer_vb.add_child(ctrl_lbl)

func _add_mode_tile(i: int) -> void:
	var cfg: Dictionary = MENU_MODES[i]
	var tile := _make_button("", cfg["col"])
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.accessibility_name = str(cfg["title"])
	tile.pressed.connect(func():
		if Career.is_open(cfg["lock"], _save):
			open_menu_setup(i)
		else:
			open_unlocks(cfg["lock"])
	)
	_mode_page.add_child(tile)
	_mode_tiles.append(tile)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)
	var fg: Color = cfg["fg"]
	var t := _make_label(str(cfg["title"]), 24, fg)
	var d := _make_label(str(cfg["desc"]), 14, Color(fg, 0.88))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [t, d]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
	_mode_titles.append(t)
	_mode_descs.append(d)

func open_menu_setup(i: int) -> void:
	_menu_sel = i
	_menu_setup_open = true
	var cfg: Dictionary = MENU_MODES[i]
	for st: Array in [["normal", 0.0], ["hover", 0.12], ["focus", 0.14], ["pressed", -0.10]]:
		var sb := (_start_btn.get_theme_stylebox(st[0]) as StyleBoxFlat).duplicate() as StyleBoxFlat
		var c: Color = cfg["col"]
		sb.bg_color = c.lightened(st[1]) if st[1] >= 0.0 else c.darkened(-st[1])
		_start_btn.add_theme_stylebox_override(st[0], sb)
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_start_btn.add_theme_color_override(fc, cfg["fg"])
	_refresh_menu_step()
	menu_mode_opened.emit(int(cfg["mode"]))
	_start_btn.grab_focus()

func _refresh_start_btn() -> void:
	var locked: bool = _is_car_locked()
	var title: String = "MEISTERSCHAFT" if _is_champ_shown() else str(MENU_MODES[_menu_sel]["title"])
	_start_btn.text = "AUTO FREISCHALTEN" if locked else ("STARTEN" if _cta_row == _env_row.get_parent() and _env_row.visible else title + " STARTEN")

func _is_car_locked() -> bool:
	return not Career.is_open(_car_lock(), _save)

func _car_lock() -> String:
	return "car_" + CarCatalogScript.get_car_resource(_sel_car_idx).id

func _on_class_pressed(cls: String) -> void:
	if Career.favourite(cls, _save) < 0:
		open_unlocks(Career.class_key(cls))
	else:
		class_selected.emit(cls)

## Next open class in this direction, round and round.
func _step_class(dir: int) -> void:
	if _is_desert():
		var cars := CarCatalogScript.in_class(CarCatalogScript.DESERT)
		car_selected.emit(cars[posmod(cars.find(_sel_car_idx) + dir, cars.size())])
		return
	var open: Array[String] = CarCatalogScript.CLASSES + ([CarCatalogScript.FUN] as Array[String])
	open = open.filter(func(c: String) -> bool: return Career.favourite(c, _save) >= 0)
	class_selected.emit(open[posmod(open.find(CarCatalogScript.class_of(_sel_car_idx)) + dir, open.size())])

func _is_desert() -> bool:
	return int(MENU_MODES[_menu_sel]["mode"]) == 4

func _refresh_classes() -> void:
	_class_row.visible = not _is_desert()
	_desert_row.visible = _is_desert()
	_garage_btn.visible = not _is_desert() # no others to choose from
	for i: int in _desert_btns:
		var bg: Color = CarCatalogScript.get_car_resource(i).tier_col if i == _sel_car_idx else Color(0.14, 0.17, 0.21)
		for st: Array in [["normal", 0.0], ["hover", 0.12], ["focus", 0.10], ["pressed", 0.0]]:
			var sb := BauhausPalette.make_stylebox(bg.lightened(st[1]), BauhausPalette.YELLOW if st[0] == "focus" else (BauhausPalette.CREAM if i == _sel_car_idx else Color(1, 1, 1, 0.18)), 3 if i == _sel_car_idx or st[0] == "focus" else 1, Vector2.ZERO, 6)
			sb.content_margin_left = 4
			sb.content_margin_right = 4
			(_desert_btns[i] as Button).add_theme_stylebox_override(st[0], sb)
	for cls: String in _class_btns:
		var b: Button = _class_btns[cls]
		var fav: int = Career.favourite(cls, _save)
		b.visible = cls != CarCatalogScript.FUN or fav >= 0
		if not b.visible:
			continue
		var on: bool = cls == CarCatalogScript.class_of(_sel_car_idx)
		var medal: int = _class_medals.get(cls, RallyProgress.NONE)
		var col: Color = CarCatalogScript.get_car_resource(CarCatalogScript.in_class(cls)[0]).tier_col
		var bg: Color = LOCKED_COL if fav < 0 else (col if on else Color(0.14, 0.17, 0.21).lerp(col, 0.28))
		var fg: Color = Color(0.72, 0.74, 0.78) if fav < 0 else BauhausPalette.CREAM
		b.text = "%s\n%d P" % [cls, Career.price(Career.class_key(cls))] if fav < 0 else cls
		b.accessibility_name = "Klasse " + cls
		for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, fg)
		for st: Array in [["normal", 0.0], ["hover", 0.12], ["focus", 0.10], ["pressed", -0.10]]:
			var c := bg.lightened(st[1]) if st[1] >= 0.0 else bg.darkened(-st[1])
			var frame: Color = BauhausPalette.YELLOW if st[0] == "focus" else (BauhausPalette.CREAM if on else Color(1, 1, 1, 0.18))
			var sb := BauhausPalette.make_stylebox(c, frame, 3 if on or st[0] == "focus" else 1, Vector2.ZERO, 6)
			if medal > RallyProgress.NONE and st[0] != "focus": # best medal of this class on the chosen track
				sb.border_color = RallyProgress.MEDAL_COLORS[medal].lightened(0.35 if on else 0.0)
				sb.border_width_bottom = 6
			sb.content_margin_left = 4
			sb.content_margin_right = 4
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			b.add_theme_stylebox_override(st[0], sb)

func _biome_lock(idx: int) -> String:
	return "biome_" + TrackCatalog.BIOMES[idx]

func _is_champ_shown() -> bool:
	return int(MENU_MODES[_menu_sel]["mode"]) in [0, 4, 5] and bool(_card.get("champ", false))

## Shows points and locks everywhere in the menu.
func set_career(save: SaveGame) -> void:
	_save = save
	_rebuild_preview_car(CarCatalogScript.get_car(_sel_car_idx))
	var open_biomes := 0
	for i in range(_biome_btns.size()):
		open_biomes += int(Career.is_open(_biome_lock(i), save))
	for i in range(_mode_tiles.size()):
		var cfg: Dictionary = MENU_MODES[i]
		var locked: bool = not Career.is_open(cfg["lock"], save)
		var col: Color = LOCKED_COL if locked else cfg["col"]
		var fg: Color = Color(0.72, 0.74, 0.78) if locked else cfg["fg"]
		for st: Array in [["normal", 0.0], ["hover", 0.12], ["focus", 0.14], ["pressed", -0.10]]:
			var sb := (_mode_tiles[i].get_theme_stylebox(st[0]) as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.bg_color = col.lightened(st[1]) if st[1] >= 0.0 else col.darkened(-st[1])
			_mode_tiles[i].add_theme_stylebox_override(st[0], sb)
		_mode_titles[i].add_theme_color_override("font_color", fg)
		_mode_descs[i].add_theme_color_override("font_color", Color(fg, 0.88))
		var desc: String = str(cfg["desc"])
		if i == 0:
			desc = "%d Etappen, %d Meisterschaft%s" % [open_biomes * 5, open_biomes, "en" if open_biomes > 1 else ""]
		_mode_descs[i].text = "GESPERRT · %d PUNKTE" % Career.price(cfg["lock"]) if locked else desc
	_unlocks_open_btn.text = "FREISCHALTUNGEN  ·  %d PUNKTE" % save.points
	_refresh_car_lock()
	_refresh_unlocks()
	if _garage.visible:
		_garage.refresh(_sel_car_idx)
	_refresh_menu_step()

func _refresh_car_lock() -> void:
	var spec: Dictionary = CarCatalogScript.get_car(_sel_car_idx)
	var locked: bool = _is_car_locked()
	_car_tag_lbl.text = "GESPERRT · %d PUNKTE" % Career.price(_car_lock()) if locked else str(spec.get("tag", ""))
	_car_tag_lbl.add_theme_color_override("font_color", BauhausPalette.YELLOW if locked else Color(0.92, 0.88, 0.80, 0.72))
	if _preview_svc:
		_preview_svc.modulate = Color(0.30, 0.32, 0.38) if locked else Color.WHITE
	_refresh_classes()
	_refresh_start_btn()

func close_menu_setup() -> void:
	_menu_setup_open = false
	_refresh_menu_step()
	_mode_tiles[_menu_sel].grab_focus()

func _refresh_menu_step() -> void:
	var cfg: Dictionary = MENU_MODES[_menu_sel]
	var mode: int = int(cfg["mode"])
	_mode_page.visible = not _menu_setup_open
	_career_row.visible = not _menu_setup_open
	_menu_cols.visible = _menu_setup_open
	_menu_kicker.text = "TURBO GRAVEL  ·  %d PUNKTE" % _save.points if _menu_setup_open else "MODUS WÄHLEN"
	_menu_title.text = str(cfg["title"]) if _menu_setup_open else "TURBO GRAVEL"
	_stage_hdr_lbl.text = str(cfg["options"])
	var is_daily: bool = mode == 3 and _endurance_diff_idx == TrackBuilder.ENDURANCE_DIFFICULTIES.size()
	_stage_row.visible = mode != 3
	_biome_row.visible = mode == 0 or (mode == 3 and not is_daily)
	_ai_panel.visible = mode == 1
	_env_row.visible = not _is_champ_shown() and not is_daily # both have fixed conditions
	# Flat phone screens: weather and night sit beside the start button
	var flat: bool = _last_layout_profile == "mobile_landscape"
	var env_home: Control = _cta_row if flat else _cta_row.get_parent() as Control
	if _env_row.get_parent() != env_home:
		_env_row.reparent(env_home, false)
		env_home.move_child(_env_row, 1 if flat else _ai_panel.get_index() + 1)
	_env_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_tiles()
	_random_note.visible = mode == 3 and _random_note.text != ""
	_stage_best_lbl.text = _record_text
	_refresh_start_btn()
	_fit_menu()

## Small screens: what is only nice to have steps back until everything fits, the least important first.
func _fit_menu() -> void:
	var extras: Array[Control] = [_car_stats_grid, _preview_svc, _car_strip_lbl.get_parent(), _menu_kicker, _ai_row, _stage_desc_lbl, _ai_hdr_lbl.get_parent()]
	for c: Control in extras:
		c.visible = true
	_ai_hdr_lbl.text = "GEGNER  ·  ANTIPPEN WECHSELT DAS AUTO"
	if _min_font == 0 or not _menu_setup_open:
		return
	var room: float = get_viewport().get_visible_rect().size.y - (56.0 if _last_layout_profile == "mobile_portrait" else 30.0)
	for c: Control in extras:
		if _menu_box.get_combined_minimum_size().y <= room:
			break
		c.visible = false
	extras.reverse()
	for c: Control in extras: # in the other column there may have been no need for it
		if not c.visible:
			c.visible = true
			c.visible = _menu_box.get_combined_minimum_size().y <= room
	if not _ai_row.visible:
		_ai_hdr_lbl.text = "GEGNER AUS DEINER KLASSE"

func _emit_start() -> void:
	if _is_car_locked():
		open_unlocks(_car_lock())
		return
	start_pressed.emit()

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# TOP-LEFT: Position + Lap
	var tl := HBoxContainer.new()
	_tl_box = tl
	tl.position = Vector2(28, 24)
	tl.add_theme_constant_override("separation", 10)
	_hud_root.add_child(tl)

	_pos_card = PanelContainer.new()
	_pos_card.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(BauhausPalette.RED, HAIRLINE, 1, Vector2(0, 6), 6))
	tl.add_child(_pos_card)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 3)
	_pos_card.add_child(ph)
	_pos_big = _make_label("1", 34, BauhausPalette.CREAM)
	_pos_sub = _make_label("/4", 16, Color(1, 0.92, 0.76, 0.82))
	_pos_sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ph.add_child(_pos_big)
	ph.add_child(_pos_sub)

	var lap_card := PanelContainer.new()
	lap_card.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(GLASS_DARK, HAIRLINE, 1, Vector2(0, 6), 6))
	tl.add_child(lap_card)
	_lap_lbl = _make_label("RUNDE  1 / 3", 17, BauhausPalette.CREAM)
	lap_card.add_child(_lap_lbl)

	_climb_profile = ClimbProfile.new()
	_climb_profile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climb_profile.visible = false
	_hud_root.add_child(_climb_profile)
	guide = GateGuide.new()
	_hud_root.add_child(guide)

	# TOP-RIGHT: Timer + Best
	var tr_box := VBoxContainer.new()
	_tr_box = tr_box
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -246
	tr_box.offset_right = -28
	tr_box.offset_top = 24
	tr_box.add_theme_constant_override("separation", 6)
	_hud_root.add_child(tr_box)

	var time_card := PanelContainer.new()
	time_card.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(GLASS_DARK, HAIRLINE, 1, Vector2(0, 6), 6))
	tr_box.add_child(time_card)
	_time_lbl = _make_label("00:00.00", 28, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	time_card.add_child(_time_lbl)

	var best_card := PanelContainer.new()
	var bsb := BauhausPalette.make_stylebox(Color(0.09, 0.105, 0.13, 0.56), HAIRLINE, 1, Vector2.ZERO, 6)
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	best_card.add_theme_stylebox_override("panel", bsb)
	tr_box.add_child(best_card)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	best_card.add_child(bh)
	_best_lbl = _make_label("BEST  --:--.--", 12, BauhausPalette.YELLOW)
	_best_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delta_lbl = _make_label("", 12, BauhausPalette.BOOST_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	bh.add_child(_best_lbl)
	bh.add_child(_delta_lbl)

	# BOTTOM-RIGHT: Minimal Speedometer + Drift Boost Gauge
	var br := VBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -238
	br.offset_right = -28
	br.offset_top = -114
	br.offset_bottom = -24
	br.add_theme_constant_override("separation", 7)
	_hud_root.add_child(br)
	_br_box = br
	br.grow_horizontal = Control.GROW_DIRECTION_BEGIN # the slope reading makes it wider

	br.add_child(damage_view)
	var spd_card := PanelContainer.new()
	spd_card.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(GLASS_DARK, HAIRLINE, 1, Vector2(0, 6), 6))
	br.add_child(spd_card)
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_END
	sh.add_theme_constant_override("separation", 8)
	spd_card.add_child(sh)
	_surface_lbl = _make_label("ASPHALT", 11, Color(0.76, 0.80, 0.86, 0.9))
	_surface_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surface_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speed_lbl = _make_label("000", 34, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var unit := _make_label("KM/H", 12, BauhausPalette.YELLOW)
	_speed_unit_lbl = unit
	unit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sh.add_child(_surface_lbl)
	sh.add_child(_speed_lbl)
	sh.add_child(unit)

	var boost_box := HBoxContainer.new()
	boost_box.add_theme_constant_override("separation", 8)
	br.add_child(boost_box)
	_boost_tag = _make_label("DRIFT", 11, BauhausPalette.CREAM)
	_boost_bar = ProgressBar.new()
	_boost_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boost_bar.custom_minimum_size = Vector2(0, 10)
	_boost_bar.max_value = 100.0
	_boost_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.09, 0.11, 0.72)
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = BauhausPalette.YELLOW
	bar_fill.set_corner_radius_all(5)
	_boost_bar.add_theme_stylebox_override("background", bar_bg)
	_boost_bar.add_theme_stylebox_override("fill", bar_fill)
	boost_box.add_child(_boost_tag)
	boost_box.add_child(_boost_bar)

	# TOP-CENTER: Transient event banner
	var bc := CenterContainer.new()
	_banner_center = bc
	bc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bc.offset_top = 24
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bc)
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(GLASS_DARK, HAIRLINE, 1, Vector2(0, 6), 6))
	_banner_lbl = _make_label("", 18, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_panel.add_child(_banner_lbl)
	_banner_panel.visible = false
	bc.add_child(_banner_panel)

	# Wrong way indicator
	var wc := CenterContainer.new()
	_wrong_way_center = wc
	wc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wc.offset_top = 80
	wc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(wc)
	_wrong_way_panel = PanelContainer.new()
	_wrong_way_panel.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(BauhausPalette.RED, HAIRLINE, 1, Vector2(0, 6), 6))
	_wrong_way_lbl = _make_label("‹ FALSCHE RICHTUNG ›", 18, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_wrong_way_panel.add_child(_wrong_way_lbl)
	_wrong_way_panel.visible = false
	wc.add_child(_wrong_way_panel)

	# Rally Co-Driver Pace-Note Card (authentic WRC / Art of Rally turn callout!)
	var pc := CenterContainer.new()
	_pacenote_center = pc
	pc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pc.offset_top = 84
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(pc)
	_pacenote_panel = PanelContainer.new()
	var psb := BauhausPalette.make_stylebox(GLASS_DARK, HAIRLINE, 1, Vector2(0, 8), 10)
	psb.content_margin_left = 16
	psb.content_margin_right = 18
	psb.content_margin_top = 8
	psb.content_margin_bottom = 8
	_pacenote_panel.add_theme_stylebox_override("panel", psb)
	_pacenote_panel.visible = false
	pc.add_child(_pacenote_panel)

	var pn_row := HBoxContainer.new()
	pn_row.add_theme_constant_override("separation", 12)
	pn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pacenote_panel.add_child(pn_row)

	_pacenote_icon = PaceNoteIcon.new()
	pn_row.add_child(_pacenote_icon)

	var ptxt := VBoxContainer.new()
	ptxt.add_theme_constant_override("separation", 0)
	ptxt.alignment = BoxContainer.ALIGNMENT_CENTER
	pn_row.add_child(ptxt)
	_pacenote_grade = _make_label("R 3", 28, BauhausPalette.CREAM)
	_pacenote_dist = _make_label("45m", 13, Color(0.95, 0.90, 0.78, 0.85))
	ptxt.add_child(_pacenote_grade)
	ptxt.add_child(_pacenote_dist)

func _build_countdown() -> void:
	var cc := CenterContainer.new()
	_countdown_center = cc
	cc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cc.offset_top = 128
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_countdown_panel = PanelContainer.new()
	var gsb := BauhausPalette.make_stylebox(Color(0.08, 0.09, 0.11, 0.94), Color(1, 1, 1, 0.20), 2, Vector2(0, 12), 14)
	gsb.content_margin_left = 20
	gsb.content_margin_right = 20
	gsb.content_margin_top = 16
	gsb.content_margin_bottom = 14
	_countdown_panel.add_theme_stylebox_override("panel", gsb)

	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 8)
	gvb.alignment = BoxContainer.ALIGNMENT_CENTER
	_countdown_panel.add_child(gvb)

	_countdown_lights = RallyStartLights.new()
	_countdown_lights.custom_minimum_size = Vector2(288, 128)
	gvb.add_child(_countdown_lights)

	_countdown_rpm = LaunchRpmGauge.new()
	_countdown_rpm.custom_minimum_size = Vector2(288, 128)
	gvb.add_child(_countdown_rpm)

	_countdown_lbl = _make_label("BEREIT", 20, Color(0.95, 0.90, 0.80, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	gvb.add_child(_countdown_lbl)

	_countdown_sub_lbl = _make_label("GAS HALTEN & TIPPEN", 12, Color(0.92, 0.88, 0.80, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
	gvb.add_child(_countdown_sub_lbl)

	_countdown_panel.visible = false
	cc.add_child(_countdown_panel)

func _build_finish() -> void:
	_finish_root = Control.new()
	_finish_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.visible = false
	add_child(_finish_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.08, 0.34)
	_finish_root.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.add_child(cc)

	var card := PanelContainer.new()
	_finish_card = card
	var sb := BauhausPalette.make_stylebox(Color(0.09, 0.105, 0.13, 0.88), HAIRLINE, 1, Vector2(0, 14), 10)
	sb.content_margin_left = 38
	sb.content_margin_right = 38
	sb.content_margin_top = 30
	sb.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(540, 0)
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	_finish_title = _make_label("ZIEL", 38, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_finish_sub = _make_label("", 14, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 16)
	vb.add_child(title_row)
	_finish_medal = _make_medal_disc()
	title_row.add_child(_finish_medal)
	title_row.add_child(_finish_title)
	vb.add_child(_finish_sub)
	_finish_coins = HBoxContainer.new()
	_finish_coins.alignment = BoxContainer.ALIGNMENT_CENTER
	_finish_coins.add_theme_constant_override("separation", 10)
	vb.add_child(_finish_coins)
	_finish_note = _make_label("", 18, BauhausPalette.BOOST_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_finish_note)

	_finish_rows = VBoxContainer.new()
	_finish_rows.add_theme_constant_override("separation", 7)
	vb.add_child(_finish_rows)

	var row_btns := HBoxContainer.new()
	row_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	row_btns.add_theme_constant_override("separation", 14)
	vb.add_child(row_btns)
	var b_again := _make_button("NOCHMAL", BauhausPalette.RED, BauhausPalette.CREAM, 17)
	b_again.custom_minimum_size = Vector2(200, 48)
	b_again.pressed.connect(func(): restart_pressed.emit())
	var b_menu := _make_button("MENÜ", Color(0.22, 0.25, 0.30, 0.92), BauhausPalette.CREAM, 17)
	b_menu.custom_minimum_size = Vector2(200, 48)
	b_menu.pressed.connect(func(): menu_pressed.emit())
	var b_next := _make_button("NÄCHSTE ETAPPE", BauhausPalette.YELLOW, BauhausPalette.INK, 17)
	b_next.pressed.connect(func(): next_pressed.emit())
	row_btns.add_child(b_next)
	row_btns.add_child(b_again)
	row_btns.add_child(b_menu)
	_finish_buttons = [b_again, b_menu, b_next]

## Button for the next track on the result screen; empty text: there is none.
func set_next(text: String) -> void:
	_finish_buttons[2].visible = text != ""
	_finish_buttons[2].text = text

func _build_pause() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.visible = false
	add_child(_pause_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.08, 0.38)
	_pause_root.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(cc)

	var card := PanelContainer.new()
	var sb := BauhausPalette.make_stylebox(Color(0.09, 0.105, 0.13, 0.88), HAIRLINE, 1, Vector2(0, 12), 10)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	_pause_title_lbl = _make_label("PAUSE", 34, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_pause_title_lbl)

	var b_res := _make_button("WEITER", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	b_res.pressed.connect(func(): resume_pressed.emit())
	var b_rst := _make_button("NEUSTART", BauhausPalette.YELLOW, BauhausPalette.INK, 17)
	b_rst.pressed.connect(func(): restart_pressed.emit())
	var b_mnu := _make_button("MENÜ", Color(0.22, 0.25, 0.30, 0.92), BauhausPalette.CREAM, 17)
	b_mnu.pressed.connect(func(): menu_pressed.emit())
	vb.add_child(b_res)
	vb.add_child(b_rst)
	var b_set := _make_button("EINSTELLUNGEN", Color(0.20, 0.34, 0.46, 0.92), BauhausPalette.CREAM, 17)
	b_set.pressed.connect(open_settings)
	vb.add_child(b_set)
	vb.add_child(b_mnu)


	_pause_buttons = [b_res, b_rst, b_set, b_mnu]
	for i in range(_pause_buttons.size()):
		var prev_p := _pause_buttons[(i - 1 + _pause_buttons.size()) % _pause_buttons.size()]
		var next_p := _pause_buttons[(i + 1) % _pause_buttons.size()]
		_pause_buttons[i].focus_neighbor_top = prev_p.get_path()
		_pause_buttons[i].focus_neighbor_bottom = next_p.get_path()

## Shared settings overlay (sound, touch buttons, graphics tier) for the main menu & pause menu.
func _build_settings() -> void:
	_settings_root = Control.new()
	_settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_root.visible = false
	add_child(_settings_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.08, 0.62)
	_settings_root.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_root.add_child(cc)

	var card := PanelContainer.new()
	var sb := BauhausPalette.make_stylebox(Color(0.09, 0.105, 0.13, 0.96), HAIRLINE, 1, Vector2(0, 12), 10)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 24
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	_settings_title_lbl = _make_label("EINSTELLUNGEN", 30, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_settings_title_lbl)

	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 10)
	vb.add_child(toggles)
	var toggles2 := HBoxContainer.new()
	toggles2.add_theme_constant_override("separation", 10)
	vb.add_child(toggles2)
	_music_btn = _make_button("MUSIK: AN", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_music_btn.pressed.connect(func(): music_toggled.emit())
	_tune_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_tune_btn.pressed.connect(func(): tune_stepped.emit())
	_mute_btn = _make_button("TON: AN", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	_touch_btn = _make_button("TOUCH: AUS", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_touch_btn.pressed.connect(func(): touch_toggled.emit())
	_vib_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_vib_btn.pressed.connect(func():
		Haptics.set_enabled(not Haptics.is_enabled())
		_refresh_vibration_btn()
		Haptics.pulse(0.7, 0.15)
	)
	_refresh_vibration_btn()
	_assist_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_assist_btn.pressed.connect(func():
		DriveAssist.set_enabled(not DriveAssist.is_enabled())
		_refresh_assist_btn()
	)
	_refresh_assist_btn()
	_copilot_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_copilot_btn.pressed.connect(func():
		CoPilot.set_enabled(not CoPilot.is_enabled())
		_refresh_copilot_btn()
	)
	_refresh_copilot_btn()
	_ghost_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_ghost_btn.pressed.connect(func():
		GhostRecorder.set_shown(not GhostRecorder.is_shown())
		_refresh_ghost_btn()
	)
	_refresh_ghost_btn()
	for tb: Button in [_mute_btn, _music_btn, _tune_btn, _copilot_btn, _touch_btn, _assist_btn, _ghost_btn, _vib_btn]:
		tb.custom_minimum_size = Vector2(124, 48)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(toggles if tb in [_mute_btn, _music_btn, _tune_btn, _copilot_btn] else toggles2).add_child(tb)

	_gfx_lbl = _make_label("GRAFIKSTUFE", 12, Color(0.92, 0.88, 0.80, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_gfx_lbl)
	var gfx_row := HBoxContainer.new()
	gfx_row.add_theme_constant_override("separation", 10)
	vb.add_child(gfx_row)
	_gfx_btns.clear()
	for qi in range(GraphicsSettings.LABELS.size()):
		var q_btn := _make_button(GraphicsSettings.LABELS[qi], Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
		q_btn.custom_minimum_size = Vector2(124, 48)
		q_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_btn.pressed.connect(func():
			set_graphics_quality(qi)
			graphics_quality_selected.emit(qi)
		)
		gfx_row.add_child(q_btn)
		_gfx_btns.append(q_btn)
	set_graphics_quality(GraphicsSettings.get_quality())
	_share_btn = _make_button("", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
	_share_btn.visible = RunShare.is_possible()
	_share_btn.pressed.connect(func():
		if RunShare.is_on():
			share_page.decided.emit(false)
		else:
			open_share()
	)
	refresh_share_btn()
	vb.add_child(_share_btn)

	_help_btn = _make_button("SO GEHT'S", BauhausPalette.YELLOW, BauhausPalette.INK, 17)
	_help_btn.pressed.connect(open_help)
	_help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_btn.size_flags_stretch_ratio = 2.0
	_code_btn = _make_button("CODE", Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 17)
	_code_btn.pressed.connect(open_code)
	_code_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var help_row := HBoxContainer.new()
	help_row.add_theme_constant_override("separation", 10)
	help_row.add_child(_help_btn)
	help_row.add_child(_code_btn)
	vb.add_child(help_row)

	_settings_back_btn = _make_button("ZURÜCK", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_settings_back_btn.pressed.connect(close_settings)
	vb.add_child(_settings_back_btn)
	_build_help()
	_build_code()
	_build_unlocks()
	_shop = Workshop.new()
	add_child(_shop)
	_shop.setup(_make_button, _make_label, _make_car_stage)
	_shop.event.connect(func(kind: String): workshop_event.emit(kind))
	_shop.horn_tried.connect(func(car: String, id: String): workshop_horn.emit(car, id))
	_shop.closed.connect(_on_workshop_closed)
	_shop.armed.connect(func(id: String): unlock_armed.emit(id))
	_shop.unlock_wanted.connect(func(id: String): unlock_requested.emit(id))
	_shop.test_wanted.connect(func(i: int):
		_shop.leave()
		_shop_from_garage = false
		_garage.visible = false
		_unlock_root.visible = false
		test_drive.emit(i)
	)
	_garage = Garage.new()
	add_child(_garage)
	move_child(_garage, _unlock_root.get_index()) # both other pages can open on top of it
	_garage.setup(_make_button, _make_label, _make_car_stage)
	_garage.picked.connect(func(i: int):
		car_selected.emit(i)
		_garage.refresh(_sel_car_idx)
	)
	_garage.workshop_wanted.connect(func(i: int):
		_menu_input_guard = 0.25
		_garage.visible = false
		_shop_from_garage = true
		_shop.open(_save, i)
	)
	_garage.unlocks_wanted.connect(func(): open_unlocks("car_sapporo_b22"))
	_garage.closed.connect(func():
		_menu_input_guard = 0.25
		var back: Button = _garage_btn if _menu_setup_open else _shop_open_btn
		back.call_deferred("grab_focus")
	)
	add_child(_car_page)
	_car_page.setup(_make_button, _make_label, _make_car_stage)
	_car_page.armed.connect(func(id: String): unlock_armed.emit(id))
	_car_page.bought.connect(func(id: String): unlock_requested.emit(id))
	_car_page.picked.connect(func(i: int): car_selected.emit(i))
	_car_page.closed.connect(func():
		_menu_input_guard = 0.25
		_refresh_unlocks()
		_unlock_btns[_car_page_from].call_deferred("grab_focus")
	)
	add_child(share_page)
	share_page.setup(_make_button, _make_label)
	share_page.closed.connect(func():
		_menu_input_guard = 0.25
		if _share_from != null and is_instance_valid(_share_from) and _share_from.is_visible_in_tree():
			_share_from.call_deferred("grab_focus")
	)
	add_child(service_page)
	service_page.setup(_make_button, _make_label, format_time)
	service_page.visibility_changed.connect(func(): cards.visible = not service_page.visible) # the music banner would cover the text
	service_page.closed.connect(func():
		_menu_input_guard = 0.25
		_finish_buttons[0].call_deferred("grab_focus"))
	car_reveal.setup(_make_car_stage)
	car_reveal.closed.connect(func(): _menu_input_guard = 0.25)

## Page for secret codes. Own letter keys: the keyboard of a phone is unreliable in a browser game.
func _build_code() -> void:
	_code_root = ColorRect.new()
	_code_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_code_root.color = Color(0.075, 0.09, 0.115)
	_code_root.visible = false
	add_child(_code_root)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_code_root.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	cc.add_child(vb)
	_code_title = _make_label("CODE EINGEBEN", 30, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_code_title)
	_code_lbl = _make_label("", 34, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_code_lbl)
	_code_info = _make_label("", 16, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_code_info)
	_code_grid = GridContainer.new()
	_code_grid.add_theme_constant_override("h_separation", 8)
	_code_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(_code_grid)
	for i in range(28):
		var key := "<" if i == 26 else ("OK" if i == 27 else char(65 + i))
		var b := _make_button(key, BauhausPalette.RED if i == 27 else Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 17)
		if i == 26:
			b.accessibility_name = "Buchstaben löschen"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_code_key.bind(key))
		_code_grid.add_child(b)
		_code_btns.append(b)
	_code_back_btn = _make_button("ZURÜCK", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_code_back_btn.pressed.connect(close_code)
	vb.add_child(_code_back_btn)

func open_code() -> void:
	_code = ""
	_code_info.text = "Kennst du einen Geheimcode?"
	_code_info.add_theme_color_override("font_color", BauhausPalette.CREAM)
	_show_code()
	_code_root.visible = true
	_menu_input_guard = 0.25
	_code_btns[0].call_deferred("grab_focus")

func close_code() -> void:
	_code_root.visible = false
	_menu_input_guard = 0.25
	_code_btn.call_deferred("grab_focus")

func _on_code_key(key: String) -> void:
	if key == "OK":
		if _code != "":
			code_entered.emit(_code)
			_code = "" # the letters stay readable until the next key
		return
	code_typed.emit()
	_code = _code.left(-1) if key == "<" else (_code + key).left(CODE_MAX)
	_show_code()

func _show_code() -> void:
	_code_lbl.text = " ".join(_code.rpad(CODE_MAX, "_").split(""))

func show_code_result(text: String, good: bool) -> void:
	_code_info.text = text
	_code_info.add_theme_color_override("font_color", Color("#5BD6A0") if good else Color("#FF8A70"))

## Explains the game: topics as buttons, every page fits without scrolling. The focused topic is shown, so it works with a gamepad too.
func _build_help() -> void:
	_help_root = ColorRect.new()
	_help_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_root.color = Color(0.075, 0.09, 0.115)
	_help_root.visible = false
	add_child(_help_root)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_root.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	cc.add_child(vb)
	_help_title = _make_label("SO GEHT'S", 30)
	vb.add_child(_help_title)
	_help_cols = BoxContainer.new()
	_help_cols.add_theme_constant_override("separation", 28)
	vb.add_child(_help_cols)
	_help_topics = GridContainer.new()
	_help_topics.add_theme_constant_override("h_separation", 10)
	_help_topics.add_theme_constant_override("v_separation", 10)
	_help_cols.add_child(_help_topics)
	_help_page = VBoxContainer.new()
	_help_cols.add_child(_help_page)
	var pages := HelpTexts.pages()
	for i in range(pages.size()):
		var b := _make_button(str(pages[i][0]), Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_show_help_page.bind(i))
		b.focus_entered.connect(_show_help_page.bind(i))
		_help_topics.add_child(b)
		_help_btns.append(b)
	_help_back_btn = _make_button("ZURÜCK", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_help_back_btn.pressed.connect(close_help)
	vb.add_child(_help_back_btn)

func _show_help_page(idx: int) -> void:
	_help_idx = idx
	for i in range(_help_btns.size()):
		var on: bool = i == idx
		_help_btns[i].add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(Color("#C98A1A") if on else Color(0.16, 0.19, 0.24, 0.92), BauhausPalette.CREAM if on else Color(1, 1, 1, 0.16), 2 if on else 1, Vector2.ZERO, 6))
	for old: Node in _help_page.get_children():
		_help_page.remove_child(old)
		old.queue_free()
	for part: Array in HelpTexts.pages()[idx][1]:
		_help_page.add_child(_make_label(str(part[0]), int(_help_fs * 1.15), BauhausPalette.YELLOW))
		var txt := _make_label(str(part[1]), _help_fs, BauhausPalette.CREAM)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size.x = _help_page.custom_minimum_size.x
		_help_page.add_child(txt)
		var gap := Control.new()
		gap.custom_minimum_size.y = _help_fs * 0.55
		_help_page.add_child(gap)

func open_help() -> void:
	_help_root.visible = true
	_menu_input_guard = 0.25
	_show_help_page(0)
	_help_btns[0].call_deferred("grab_focus")

func close_help() -> void:
	_help_root.visible = false
	_menu_input_guard = 0.25
	_help_btn.call_deferred("grab_focus")

func _build_unlocks() -> void:
	_unlock_root = ColorRect.new()
	_unlock_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unlock_root.color = Color(0.075, 0.09, 0.115)
	_unlock_root.visible = false
	add_child(_unlock_root)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unlock_root.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	cc.add_child(vb)
	_unlock_title = _make_label("", 30)
	vb.add_child(_unlock_title)
	_unlock_tabs = GridContainer.new()
	vb.add_child(_unlock_tabs)
	for i in range(Career.CATEGORIES.size()):
		var tb := _make_button("", LOCKED_COL)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_show_unlock_tab.bind(i))
		_unlock_tabs.add_child(tb)
		_unlock_tab_btns.append(tb)
		var groove := ColorRect.new()
		groove.color = Color(1, 1, 1, 0.16)
		groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
		groove.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tb.add_child(groove)
		var bar := ColorRect.new()
		bar.color = BauhausPalette.YELLOW
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_bottom = 1.0
		groove.add_child(bar)
		_unlock_bars.append(bar)
	_unlock_info = _make_label("", 15, BauhausPalette.YELLOW)
	_unlock_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_unlock_info)
	_unlock_grid = GridContainer.new()
	_unlock_grid.add_theme_constant_override("h_separation", 12)
	_unlock_grid.add_theme_constant_override("v_separation", 12)
	_unlock_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unlock_scroll = ScrollContainer.new()
	_unlock_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_unlock_scroll.follow_focus = true
	_unlock_scroll.add_child(_unlock_grid)
	vb.add_child(_unlock_scroll)
	for i in range(Career.MAX_ENTRIES):
		var b := _make_button("", LOCKED_COL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS # a finger on a row can scroll too
		b.pressed.connect(_on_unlock_pressed.bind(i))
		_unlock_grid.add_child(b)
		_unlock_btns.append(b)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var txt := VBoxContainer.new()
		txt.alignment = BoxContainer.ALIGNMENT_CENTER
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_theme_constant_override("separation", 0)
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(txt)
		var t := _make_label("", 18)
		var d := _make_label("", 13, Color(0.94, 0.90, 0.82, 0.80))
		var p := _make_label("", 18, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt.add_child(t)
		txt.add_child(d)
		row.add_child(p)
		_unlock_lbls.append([t, d, p])
	_unlock_back_btn = _make_button("ZURÜCK", BauhausPalette.TEAL, BauhausPalette.CREAM, 17)
	_unlock_back_btn.pressed.connect(close_unlocks)
	vb.add_child(_unlock_back_btn)

func open_garage() -> void:
	_menu_input_guard = 0.25
	_garage.open(_save, _sel_car_idx)

## Back from the test track.
func open_workshop(car_idx: int) -> void:
	_shop.open(_save, car_idx)

func _on_workshop_closed(car_idx: int, changed: bool) -> void:
	_menu_input_guard = 0.25
	workshop_closed.emit(car_idx, changed)
	if _unlock_root.visible: # came from there
		_refresh_unlocks()
		_unlock_tab_btns[_unlock_tab].call_deferred("grab_focus")
	elif _shop_from_garage:
		_garage.open(_save, _sel_car_idx)
	_shop_from_garage = false

func _show_unlock_tab(i: int) -> void:
	_unlock_tab = i
	_unlock_armed = -1
	_unlock_scroll.scroll_vertical = 0
	_unlock_info.text = str(Career.CATEGORIES[i]["info"]).format(Career.COIN_VALUES)
	_refresh_unlocks()

func _on_unlock_pressed(i: int) -> void:
	var e: Dictionary = _unlock_entries[i]
	match str(e["kind"]):
		"item" when str(e["id"]).begins_with("car_"):
			_menu_input_guard = 0.25
			_car_page_from = i
			_car_page.open(_save, CarCatalogScript.index_of(str(e["id"]).trim_prefix("car_")), _sel_car_idx)
		"item":
			_press_item(i, e["id"], e["title"])
		"parts":
			if e["open"]:
				_menu_input_guard = 0.25
				_shop.open(_save, _sel_car_idx if int(e["car"]) < 0 else int(e["car"]))
				if int(e["car"]) < 0:
					_shop.show_tab(Workshop.TABS.size() - 1) # rims
			else:
				_unlock_info.text = "%s musst du erst unter FAHRZEUGE freischalten." % e["title"]
		"tune":
			if e["open"]:
				_unlock_info.text = "%s wird geladen …" % e["title"]
				tune_tried.emit(e["id"]) # answers with show_tune_state()
			else:
				_unlock_info.text = "%s: %s" % [e["title"], e["desc"]]

var _car_page_from: int = 0 # row it was opened from

## Two presses buy, so that nobody spends points by accident.
func _press_item(i: int, id: String, title: String) -> void:
	if _unlock_armed == i:
		_unlock_armed = -1
		unlock_requested.emit(id)
		var tune: String = Career.TUNES.get(Career.tune_of(id), "")
		_unlock_info.text = "%s ist jetzt frei!" % title + (" Neues Musikstück: %s" % tune if tune != "" else "")
		return
	_unlock_armed = i if Career.can_buy(id, _save) else -1
	if Career.is_open(id, _save):
		_unlock_info.text = "%s ist schon frei." % title
	elif _unlock_armed == i:
		unlock_armed.emit(id)
		_unlock_info.text = "Noch einmal drücken: %s für %d Punkte freischalten." % [title, Career.price(id)]
	else:
		_unlock_info.text = "Für %s fehlen dir noch %d Punkte." % [title, Career.price(id) - _save.points]
	_refresh_unlocks()

func _paint_unlock(b: Button, col: Color, marked: bool = false) -> void:
	b.add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(col, BauhausPalette.YELLOW if marked else Color(1, 1, 1, 0.18), 2 if marked else 1, Vector2.ZERO, 6))
	b.add_theme_stylebox_override("hover", BauhausPalette.make_stylebox(col.lightened(0.10), Color(1, 1, 1, 0.42), 2, Vector2.ZERO, 6))
	b.add_theme_stylebox_override("focus", BauhausPalette.make_stylebox(col.lightened(0.10), BauhausPalette.CREAM, 3, Vector2.ZERO, 6))

func _refresh_unlocks() -> void:
	_unlock_title.text = "FREISCHALTUNGEN  ·  %d PUNKTE" % _save.points
	for i in range(_unlock_tab_btns.size()):
		var pct := Career.percent(Career.progress(Career.CATEGORIES[i]["id"], _save))
		_unlock_tab_btns[i].text = "%s\n%d %%" % [Career.CATEGORIES[i]["title"], pct]
		_unlock_bars[i].anchor_right = pct / 100.0
		_paint_unlock(_unlock_tab_btns[i], Color("#2F4A66") if i == _unlock_tab else LOCKED_COL, i == _unlock_tab)
	_unlock_entries = Career.entries(Career.CATEGORIES[_unlock_tab]["id"], _save)
	for i in range(_unlock_btns.size()):
		_unlock_btns[i].visible = i < _unlock_entries.size()
		if i >= _unlock_entries.size():
			continue
		var e: Dictionary = _unlock_entries[i]
		var is_free: bool = e["open"]
		var armed: bool = _unlock_armed == i
		var can: bool = e["kind"] == "item" and Career.can_buy(e["id"], _save)
		var side: String = str(e["side"])
		var col: Color = Color("#24594A") if is_free else (Color("#9A6A14") if armed else (Color("#2F4A66") if can else LOCKED_COL))
		if e["kind"] == "parts" and is_free and side != "100 %":
			col = Color("#2F4A66") # something left to buy
		_paint_unlock(_unlock_btns[i], col)
		_unlock_btns[i].accessibility_name = "%s, %s, %s" % [e["title"], e["desc"], side]
		(_unlock_lbls[i][0] as Label).text = e["title"]
		(_unlock_lbls[i][1] as Label).text = e["desc"]
		var price_lbl: Label = _unlock_lbls[i][2]
		price_lbl.text = "KAUFEN?" if armed else side
		price_lbl.add_theme_color_override("font_color", BauhausPalette.CREAM if armed or is_free else BauhausPalette.YELLOW)
		for l: Label in _unlock_lbls[i]:
			l.modulate.a = 1.0 if is_free or can else 0.62

func open_unlocks(focus_id: String = "") -> void:
	_unlock_return_focus = get_viewport().gui_get_focus_owner()
	if focus_id != "":
		_unlock_tab = Career.category_of(focus_id)
	_show_unlock_tab(_unlock_tab)
	_unlock_root.visible = true
	_menu_input_guard = 0.25
	var target: Button = _unlock_tab_btns[_unlock_tab]
	for i in range(_unlock_entries.size()):
		if _unlock_entries[i]["id"] == focus_id:
			target = _unlock_btns[i]
	target.call_deferred("grab_focus")

func close_unlocks() -> void:
	tune_preview_ended.emit()
	_unlock_root.visible = false
	_menu_input_guard = 0.25
	if _unlock_return_focus != null and is_instance_valid(_unlock_return_focus) and _unlock_return_focus.is_visible_in_tree():
		_unlock_return_focus.call_deferred("grab_focus")

## ok: it can be heard now, otherwise the download failed
func show_tune_state(id: String, ok: bool) -> void:
	if _unlock_root.visible and Career.CATEGORIES[_unlock_tab]["id"] == "tune":
		_unlock_info.text = ("Du hörst: %s" if ok else "%s konnte nicht geladen werden. Prüfe die Internetverbindung.") % Career.TUNES[id]

func set_tune_label(text: String, shown: bool) -> void:
	_tune_btn.text = text
	_tune_btn.visible = shown

func set_music_label(text: String) -> void:
	_music_btn.text = text

func _refresh_ghost_btn() -> void:
	_ghost_btn.text = "GEIST: AN" if GhostRecorder.is_shown() else "GEIST: AUS"

func _refresh_copilot_btn() -> void:
	_copilot_btn.text = "CO-PILOT: AN" if CoPilot.is_enabled() else "CO-PILOT: AUS"

func _refresh_assist_btn() -> void:
	_assist_btn.text = "FAHRHILFE: AN" if DriveAssist.is_enabled() else "FAHRHILFE: AUS"

func refresh_share_btn() -> void:
	_share_btn.text = "ZEITEN ANONYM TEILEN: AN" if RunShare.is_on() else "ZEITEN ANONYM TEILEN: AUS"

var _share_from: Control

func open_share() -> void:
	_share_from = get_viewport().gui_get_focus_owner()
	_menu_input_guard = 0.4 # nobody should agree with the key press meant for the next race
	share_page.open()

func _refresh_vibration_btn() -> void:
	_vib_btn.text = "VIBRATION: AN" if Haptics.is_enabled() else "VIBRATION: AUS"
	_vib_btn.visible = Haptics.is_supported()

func open_settings() -> void:
	_refresh_vibration_btn()
	_code_btn.visible = not _pause_root.visible # a new car in the middle of a race would be confusing
	_settings_return_focus = get_viewport().gui_get_focus_owner()
	_settings_root.visible = true
	_menu_input_guard = 0.25
	_mute_btn.call_deferred("grab_focus")

func close_settings() -> void:
	tune_preview_ended.emit()
	_settings_root.visible = false
	_menu_input_guard = 0.25
	if _settings_return_focus != null and is_instance_valid(_settings_return_focus) and _settings_return_focus.is_visible_in_tree():
		_settings_return_focus.call_deferred("grab_focus")

const CODE_MAX := 10
signal code_entered(code: String)
signal code_typed
signal workshop_horn(car: String, id: String)
var _code: String = ""
var _code_root: ColorRect
var _code_title: Label
var _code_lbl: Label
var _code_info: Label
var _code_grid: GridContainer
var _code_btns: Array[Button] = []
var _code_back_btn: Button
var _code_btn: Button
var _help_root: ColorRect
var _help_title: Label
var _help_cols: BoxContainer
var _help_topics: GridContainer
var _help_page: VBoxContainer
var _help_btns: Array[Button] = []
var _help_back_btn: Button
var _help_btn: Button
var _help_idx: int = 0
var _help_fs: int = 17
var _settings_root: Control
var _settings_title_lbl: Label
var _settings_back_btn: Button
var _settings_open_btn: Button
var _settings_return_focus: Control
var _gfx_lbl: Label
var _gfx_btns: Array[Button] = []
var _loading_root: Control
var _loading_copper: Control
var _loading_card: PanelContainer
var _loading_logo: TextureRect
var _loading_title: Label
var _loading_sub: Label
var _loading_bar: ProgressBar
var _loading_pct: Label

func set_graphics_quality(q: int) -> void:
	for i in range(_gfx_btns.size()):
		var active: bool = (i == q)
		var bg: Color = Color("#C98A1A") if active else Color(0.16, 0.19, 0.24, 0.92)
		var bdr: Color = BauhausPalette.CREAM if active else Color(1, 1, 1, 0.16)
		_gfx_btns[i].add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(bg, bdr, 2 if active else 1, Vector2.ZERO, 6))

func _build_loading() -> void:
	_loading_root = Control.new()
	_loading_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_root.visible = false
	_loading_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loading_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#1b2230") # same as the start picture
	_loading_root.add_child(bg)
	_loading_copper = Control.new()
	_loading_copper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_copper.draw.connect(_draw_copper_bars)
	_loading_root.add_child(_loading_copper)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_root.add_child(cc)

	var card := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	_loading_card = card

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var logo := TextureRect.new()
	logo.texture = preload("res://assets/ui/logo.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_loading_logo = logo
	vb.add_child(logo)

	_loading_title = _make_label("LÄDT…", 26, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_loading_title)

	_loading_bar = ProgressBar.new()
	_loading_bar.max_value = 100.0
	_loading_bar.value = 0.0
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(0, 16)
	var l_bg := StyleBoxFlat.new()
	l_bg.bg_color = Color(0.04, 0.05, 0.07, 0.88)
	l_bg.set_border_width_all(2)
	l_bg.border_color = Color("#fff3d6")
	var l_fg := StyleBoxFlat.new()
	l_fg.bg_color = BauhausPalette.YELLOW
	l_fg.border_width_bottom = 5
	l_fg.border_color = Color("#d9422c")
	l_fg.set_expand_margin_all(-2.0)
	_loading_bar.add_theme_stylebox_override("background", l_bg)
	_loading_bar.add_theme_stylebox_override("fill", l_fg)
	vb.add_child(_loading_bar)

	var bot := HBoxContainer.new()
	_loading_sub = _make_label("Vorbereitung…", 13, Color(0.92, 0.88, 0.80, 0.78))
	_loading_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loading_pct = _make_label("0%", 13, BauhausPalette.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	bot.add_child(_loading_sub)
	bot.add_child(_loading_pct)
	vb.add_child(bot)

## Raster bars above and below, like on the home computers of the eighties; they drift a little with every loading step.
func _draw_copper_bars() -> void:
	var area := _loading_copper.size
	var k := clampf(area.y / 900.0, 1.0, 2.6)
	var shift := float(_loading_bar.value) * 0.01 * 36.0 * k
	var cols: Array[Color] = [Color("#7a1f2b"), Color("#d9422c"), Color("#e8742a"), Color("#f2b632"), Color("#e8742a"), Color("#d9422c"), Color("#7a1f2b")]
	for i in range(cols.size()):
		var h := (4.0 + 2.0 * (3.0 - absf(float(i) - 3.0))) * k
		var y := (26.0 + float(i) * 14.0) * k - h * 0.5
		_loading_copper.draw_rect(Rect2(0.0, y + shift, area.x, h), cols[i])
		_loading_copper.draw_rect(Rect2(0.0, area.y - y - h - shift, area.x, h), cols[i])

func show_loading(title: String, subtitle: String = "Vorbereitung…") -> void:
	if _loading_root == null:
		return
	_loading_title.text = title
	_loading_sub.text = subtitle
	_loading_bar.value = 0.0
	_loading_pct.text = "0%"
	_loading_root.visible = true
	# nearly the full width on an upright phone, about half the height in landscape
	var area := _loading_root.get_viewport_rect().size
	var k := clampf(minf(area.x * 0.86 / 460.0, area.y * 0.58 / 340.0), 0.8, 3.0)
	_loading_card.custom_minimum_size = Vector2(460.0 * k, 0.0)
	_loading_logo.custom_minimum_size = Vector2(392.0, 184.0) * k
	_loading_bar.custom_minimum_size = Vector2(0.0, 16.0 * k)
	_loading_title.add_theme_font_size_override("font_size", int(26.0 * k))
	_loading_sub.add_theme_font_size_override("font_size", int(13.0 * k))
	_loading_pct.add_theme_font_size_override("font_size", int(13.0 * k))

func update_loading(progress_01: float, subtitle: String = "") -> void:
	if _loading_root == null:
		return
	var pct: float = clampf(progress_01, 0.0, 1.0) * 100.0
	_loading_bar.value = pct
	_loading_copper.queue_redraw()
	_loading_pct.text = "%d%%" % int(roundf(pct))
	if not subtitle.is_empty():
		_loading_sub.text = subtitle

func hide_loading() -> void:
	if _loading_root != null:
		_loading_root.visible = false

## Name of the page on top, for notes in the dev mode.
func page_name() -> String:
	for p: Array in [[share_page, "Zeiten teilen"], [service_page, "Service"], [_help_root, "Hilfe"], [_code_root, "Code"], [_shop, "Werkstatt"], [_car_page, "Autoseite"], [_unlock_root, "Freischaltungen"], [_garage, "Garage"], [_settings_root, "Einstellungen"], [_pause_root, "Pause"], [_finish_root, "Ergebnis"]]:
		if p[0] != null and (p[0] as Control).visible:
			return p[1]
	if _menu_root != null and _menu_root.visible:
		return "Streckenwahl" if _menu_setup_open else "Menü"
	return "Fahrt"

func _get_active_nav_buttons() -> Array[Button]:
	var out: Array[Button] = []
	if car_reveal.is_on():
		return out
	if share_page.visible:
		out.append_array(share_page.nav_buttons())
	elif service_page.visible:
		out.append_array(service_page.nav_buttons())
	elif _help_root and _help_root.visible:
		out.append_array(_help_btns)
		out.append(_help_back_btn)
	elif _code_root and _code_root.visible:
		out.append_array(_code_btns)
		out.append(_code_back_btn)
	elif _shop and _shop.visible:
		out.append_array(_shop.nav_buttons())
	elif _car_page.visible:
		out.append_array(_car_page.nav_buttons())
	elif _unlock_root and _unlock_root.visible:
		out.append_array(_unlock_tab_btns)
		out.append_array(_unlock_btns.filter(func(ub: Button) -> bool: return ub.visible))
		out.append(_unlock_back_btn)
	elif _garage and _garage.visible:
		out.append_array(_garage.nav_buttons())
	elif _settings_root and _settings_root.visible:
		out.append_array([_mute_btn, _music_btn])
		if _tune_btn.visible:
			out.append(_tune_btn)
		out.append_array([_copilot_btn, _touch_btn, _assist_btn, _ghost_btn])
		if _vib_btn.visible:
			out.append(_vib_btn)
		out.append_array(_gfx_btns)
		if _share_btn.visible:
			out.append(_share_btn)
		out.append(_help_btn)
		if _code_btn.visible:
			out.append(_code_btn)
		out.append(_settings_back_btn)
	elif _pause_root and _pause_root.visible:
		for pb: Button in _pause_buttons:
			if pb != null and pb.is_visible_in_tree():
				out.append(pb)
	elif _finish_root and _finish_root.visible:
		for fb: Button in _finish_buttons:
			if fb != null and fb.is_visible_in_tree():
				out.append(fb)
	elif _menu_root and _menu_root.visible:
		var menu_btns: Array[Button] = []
		if _menu_setup_open:
			menu_btns.append_array([_start_btn, _menu_back_btn, _weather_btn, _night_btn, _ai_rand_btn, _garage_btn])
			menu_btns.append_array(_biome_btns)
			menu_btns.append_array(_tiles)
			menu_btns.append_array(_class_btns.values())
			menu_btns.append_array(_desert_btns.values())
			menu_btns.append_array(_ai_car_btns)
		else:
			menu_btns.append_array(_mode_tiles)
			menu_btns.append_array([_unlocks_open_btn, _shop_open_btn])
		menu_btns.append_array([_settings_open_btn, _fullscreen_btn])
		for b: Button in menu_btns:
			if b != null and b.is_visible_in_tree():
				out.append(b)
	return out

func _move_focus_dir(dir: Vector2) -> void:
	var btns := _get_active_nav_buttons()
	if btns.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	if focused == null or not btns.has(focused):
		btns[0].grab_focus()
		return
	if _shop.visible and dir.x != 0.0 and _shop.takes_side(focused, 1 if dir.x > 0.0 else -1):
		return
	var cur_r: Rect2 = focused.get_global_rect()
	var cur_c: Vector2 = cur_r.get_center()
	var nd: Vector2 = dir.normalized()
	var perp := Vector2(-nd.y, nd.x)
	var best_b: Button = null
	var best_score := INF
	var wrap_b: Button = null
	var wrap_score := -INF

	for b: Button in btns:
		if b == focused:
			continue
		var delta_v: Vector2 = b.get_global_rect().get_center() - cur_c
		var fwd: float = delta_v.dot(nd)
		var side: float = absf(delta_v.dot(perp))
		if nd.y != 0.0: # up and down: buttons that overlap count as straight above each other, wide ones too
			var br: Rect2 = b.get_global_rect()
			side = side * 0.05 + maxf(0.0, maxf(br.position.x - cur_r.end.x, cur_r.position.x - br.end.x))
		if fwd > 8.0:
			var score: float = fwd + side * 2.2
			var r: Rect2 = b.get_global_rect()
			if nd.x != 0.0 and (r.end.y <= cur_r.position.y or r.position.y >= cur_r.end.y):
				score += 4000.0 # sideways first along the same row, however wide the buttons are
			if score < best_score:
				best_score = score
				best_b = b
		else:
			var w_sc: float = -fwd - side * 0.5
			if w_sc > wrap_score:
				wrap_score = w_sc
				wrap_b = b

	var target: Button = best_b if best_b != null else wrap_b
	if target != null:
		target.grab_focus()

func _confirm_focused() -> void:
	if _menu_input_guard > 0.0:
		return
	var btns := _get_active_nav_buttons()
	if btns.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	if focused != null and btns.has(focused):
		focused.pressed.emit()
	else:
		btns[0].grab_focus()

func _is_any_r2_pressed() -> bool:
	for dev: int in Input.get_connected_joypads():
		if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.25:
			return true
	return false

func _handle_menu_back() -> void:
	if _menu_input_guard > 0.0:
		return
	if share_page.visible:
		share_page.close()
	elif service_page.visible:
		service_page.close()
	elif _help_root and _help_root.visible:
		close_help()
	elif _code_root and _code_root.visible:
		close_code()
	elif _shop and _shop.visible:
		_shop.close()
	elif _car_page.visible:
		_car_page.close()
	elif _unlock_root and _unlock_root.visible:
		close_unlocks()
	elif _garage and _garage.visible:
		_garage.close()
	elif _settings_root and _settings_root.visible:
		close_settings()
	elif _pause_root and _pause_root.visible:
		resume_pressed.emit()
	elif _finish_root and _finish_root.visible:
		menu_pressed.emit()
	elif _menu_root and _menu_root.visible:
		if _menu_setup_open:
			close_menu_setup()

func _input(event: InputEvent) -> void:
	# Full Keyboard (WASD/Arrows/Q/E/Enter) + Controller (D-Pad/Stick/L1/R1/A-Cross/R2-Gas/B-Circle)!
	if event is InputEventJoypadMotion: # also while driving: a menu has to know whether the stick is held
		var mo := event as InputEventJoypadMotion
		if mo.axis == JOY_AXIS_LEFT_X or mo.axis == JOY_AXIS_LEFT_Y:
			var st: Vector2 = _joy_sticks.get(mo.device, Vector2.ZERO)
			st[0 if mo.axis == JOY_AXIS_LEFT_X else 1] = mo.axis_value
			_joy_sticks[mo.device] = st
	if car_reveal.is_on():
		if (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() and not event.is_echo():
			car_reveal.skip()
		if not event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	var active_list := _get_active_nav_buttons()
	if active_list.is_empty():
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if _code_root.visible: # letters are typed here, they do not steer the focus
			if ke.keycode >= KEY_A and ke.keycode <= KEY_Z:
				_on_code_key(char(ke.keycode))
			elif ke.keycode == KEY_BACKSPACE:
				_on_code_key("<")
			elif (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER) and _code != "":
				_on_code_key("OK")
			if (ke.keycode >= KEY_A and ke.keycode <= KEY_Z) or ke.keycode in [KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				return
		if (share_page.visible or service_page.visible or _settings_root.visible or _unlock_root.visible or _shop.visible or _garage.visible) and ke.keycode == KEY_ESCAPE:
			_handle_menu_back()
			get_viewport().set_input_as_handled()
			return
		if _shop.visible and (ke.keycode == KEY_Q or ke.keycode == KEY_E):
			_shop.step_car(-1 if ke.keycode == KEY_Q else 1)
			get_viewport().set_input_as_handled()
			return
		if _menu_root.visible and _menu_setup_open and not _settings_root.visible and not _unlock_root.visible and not _garage.visible:
			if ke.keycode == KEY_Q:
				_step_class(-1)
				get_viewport().set_input_as_handled()
				return
			elif ke.keycode == KEY_E:
				_step_class(1)
				get_viewport().set_input_as_handled()
				return
		if ke.keycode == KEY_A or ke.keycode == KEY_LEFT:
			_move_focus_dir(Vector2.LEFT); get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_D or ke.keycode == KEY_RIGHT:
			_move_focus_dir(Vector2.RIGHT); get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_W or ke.keycode == KEY_UP:
			_move_focus_dir(Vector2.UP); get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_S or ke.keycode == KEY_DOWN:
			_move_focus_dir(Vector2.DOWN); get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			_confirm_focused(); get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE and _menu_root.visible and _menu_setup_open:
			_handle_menu_back(); get_viewport().set_input_as_handled()
		return

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		if (share_page.visible or service_page.visible or _settings_root.visible or _unlock_root.visible or _shop.visible or _garage.visible) and jb.button_index == JOY_BUTTON_START:
			_handle_menu_back()
			get_viewport().set_input_as_handled()
			return
		if _shop.visible and (jb.button_index == JOY_BUTTON_LEFT_SHOULDER or jb.button_index == JOY_BUTTON_RIGHT_SHOULDER):
			_shop.step_car(-1 if jb.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
			get_viewport().set_input_as_handled()
			return
		if _menu_root.visible and _menu_setup_open and not _settings_root.visible and not _unlock_root.visible and not _garage.visible:
			if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				_step_class(-1)
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_step_class(1)
				get_viewport().set_input_as_handled()
				return
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT:
				_move_focus_dir(Vector2.LEFT); get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_RIGHT:
				_move_focus_dir(Vector2.RIGHT); get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_UP:
				_move_focus_dir(Vector2.UP); get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				_move_focus_dir(Vector2.DOWN); get_viewport().set_input_as_handled()
			JOY_BUTTON_A: # PlayStation Cross (X) / Xbox A
				_confirm_focused(); get_viewport().set_input_as_handled()
			JOY_BUTTON_B: # PlayStation Circle / Xbox B
				_handle_menu_back(); get_viewport().set_input_as_handled()
		return

	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		# Confirm with Gas trigger (R2 / RT) on fresh press only!
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			if jm.axis_value >= 0.62 and not _joy_r2_held:
				_joy_r2_held = true
				_confirm_focused()
				get_viewport().set_input_as_handled()
			elif jm.axis_value < 0.25:
				_joy_r2_held = false
			return
		# Left analog stick ("Knob") menu navigation with deadzone + clean repeat in _process()!
		if jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled() # always: otherwise Godot's own menu navigation makes a second step
			_on_menu_stick(jm.device)

func _on_menu_stick(dev: int) -> void:
	var st: Vector2 = _joy_sticks[dev]
	var push: float = maxf(absf(st.x), absf(st.y))
	if _joy_nav_wait:
		_joy_nav_wait = _is_any_stick_out()
		return
	if _joy_nav_dir != Vector2.ZERO:
		if dev == _joy_nav_dev and push < STICK_OFF:
			_joy_nav_dir = Vector2.ZERO
		return # the direction stays until the stick is let go
	if push < STICK_ON:
		return
	if absf(st.x) >= absf(st.y):
		_joy_nav_dir = Vector2.RIGHT if st.x > 0.0 else Vector2.LEFT
	else:
		_joy_nav_dir = Vector2.DOWN if st.y > 0.0 else Vector2.UP
	_joy_nav_dev = dev
	_joy_nav_page = _get_active_nav_buttons()[0]
	_joy_nav_cd = STICK_FIRST
	_move_focus_dir(_joy_nav_dir)

func _is_any_stick_out() -> bool:
	return _joy_sticks.values().any(func(st: Vector2) -> bool: return maxf(absf(st.x), absf(st.y)) >= STICK_OFF)

## A stick that is still held, for example from steering, does nothing in the new page.
func _reset_joy_nav() -> void:
	_joy_nav_dir = Vector2.ZERO
	_joy_nav_wait = _is_any_stick_out()

func _build_car_preview(parent: Control) -> void:
	_preview_svc = SubViewportContainer.new()
	_preview_svc.stretch = true
	_preview_svc.custom_minimum_size = Vector2(182, 114)
	_preview_svc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preview_svc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_preview_svc)
	_preview_vp = _make_car_stage(_preview_svc)
	_preview_vp.msaa_3d = Viewport.MSAA_DISABLED
	var pcam: Camera3D = _preview_vp.get_node("Cam")
	pcam.position = Vector3(3.3, 2.1, 4.25)
	pcam.look_at(Vector3(0.0, 0.56, 0.0), Vector3.UP)

	_preview_pivot = Node3D.new()
	_preview_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # turned every frame in _process
	_preview_pivot.rotation.y = 0.45
	_preview_vp.add_child(_preview_pivot)
	_preview_car_holder = Node3D.new()
	_preview_pivot.add_child(_preview_car_holder)

## Little studio for showing a car: light, turntable and a camera called "Cam".
func _make_car_stage(parent: Control) -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.msaa_3d = Viewport.MSAA_2X
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(vp)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.90, 0.86)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var key_l := DirectionalLight3D.new()
	key_l.light_color = Color("#FFE6BC")
	key_l.light_energy = 1.65
	key_l.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	vp.add_child(key_l)

	var fill_l := DirectionalLight3D.new()
	fill_l.light_color = Color("#B8D4F5")
	fill_l.light_energy = 0.72
	fill_l.rotation_degrees = Vector3(-24.0, 145.0, 0.0)
	vp.add_child(fill_l)

	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.fov = 34.0
	vp.add_child(cam)

	# Sleek turntable disc beneath the preview car
	var disc_m := CylinderMesh.new()
	disc_m.top_radius = 2.45
	disc_m.bottom_radius = 2.55
	disc_m.height = 0.08
	disc_m.radial_segments = 32
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.14, 0.16, 0.20, 0.88)
	disc_mat.roughness = 0.65
	disc_mat.metallic = 0.18
	disc_m.material = disc_mat
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc_m
	disc_mi.position = Vector3(0.0, -0.04, 0.0)
	vp.add_child(disc_mi)
	return vp

func _rebuild_preview_car(spec: Dictionary) -> void:
	if _preview_car_holder == null:
		return
	var build := _save.build(str(spec.get("id", "")))
	var next_id: String = "%s %s" % [spec.get("id", ""), build]
	if next_id == _preview_car_id and _preview_car_holder.get_child_count() > 0:
		return
	_preview_car_id = next_id
	for ch in _preview_car_holder.get_children():
		_preview_car_holder.remove_child(ch)
		ch.queue_free()
	var car := CarModel.create_car(spec, build)
	if car != null:
		car.scale = Vector3.ONE * CarModel.show_scale(spec)
		_preview_car_holder.add_child(car)

func _process(delta: float) -> void:
	cards.in_menu = _menu_root != null and _menu_root.visible
	cards.tune_top = _climb_profile.position.y + _climb_profile.size.y + 10.0 if _climb_profile.visible else 0.0
	if guide.visible:
		guide.map_at = _tl_box.position + Vector2(3.0, _tl_box.size.y + 13.0)
		cards.tune_top = guide.map_at.y + guide.map_size().y + 14.0
	if _menu_input_guard > 0.0:
		_menu_input_guard = maxf(_menu_input_guard - delta, 0.0)
	if _joy_nav_dir != Vector2.ZERO:
		var nav := _get_active_nav_buttons()
		if nav.is_empty() or nav[0] != _joy_nav_page:
			_reset_joy_nav()
		else:
			_joy_nav_cd -= delta
			if _joy_nav_cd <= 0.0:
				_move_focus_dir(_joy_nav_dir)
				_joy_nav_cd = STICK_NEXT
	if _menu_root and _menu_root.visible and _preview_pivot != null:
		_preview_pivot.rotation.y += delta * 0.72
	if OS.has_feature("web") and _menu_root and _menu_root.visible and _web_fs_supported:
		_web_fs_poll_timer -= delta
		if _web_fs_poll_timer <= 0.0:
			_web_fs_poll_timer = 0.5
			var is_fs = JavaScriptBridge.eval("!!(document.fullscreenElement || document.webkitFullscreenElement)", true)
			var active_now: bool = bool(is_fs)
			if active_now != _web_fs_active:
				_web_fs_active = active_now
				_update_web_fullscreen_ui()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_panel.visible = false
	if _countdown_fading and _countdown_panel.visible:
		_countdown_alpha = maxf(_countdown_alpha - delta * 3.2, 0.0)
		_countdown_panel.modulate.a = _countdown_alpha
		if _countdown_alpha <= 0.01:
			_countdown_panel.visible = false
			_countdown_fading = false
			_countdown_alpha = 1.0
			_countdown_panel.modulate.a = 1.0

func format_time(t: float) -> String:
	if is_inf(t) or t < 0.0:
		return "--:--.--"
	var mins := int(t / 60.0)
	var secs := int(fmod(t, 60.0))
	var cs := int(fmod(t * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, cs]

## While the title card of a new country is on, everything else steps back.
func set_reveal(on: bool) -> void:
	# Not hidden but invisible: drawing all of it for the first time takes web browsers a moment, better now than later
	_hud_root.modulate.a = 0.004 if on else 1.0
	_countdown_panel.modulate.a = 0.004 if on else 1.0
	if not on:
		cards.hide_land()

func show_menu() -> void:
	set_reveal(false)
	_menu_root.visible = true
	_hud_root.visible = false
	_finish_root.visible = false
	_pause_root.visible = false
	_countdown_panel.visible = false
	_pacenote_panel.visible = false
	_last_pacenote_key = ""
	_menu_input_guard = 0.30
	_joy_r2_held = _is_any_r2_pressed()
	_reset_joy_nav()
	_menu_setup_open = false
	_refresh_menu_step()
	_mode_tiles[_menu_sel].call_deferred("grab_focus")

func update_pacenote(note: Dictionary) -> void:
	if not bool(note.get("active", false)):
		_pacenote_panel.visible = false
		_last_pacenote_key = ""
		return
	var kind: String = str(note.get("kind", "TURN"))
	var dir_sign: int = int(note.get("dir", 1))
	var grade: int = int(note.get("grade", 4))
	var dist: int = int(note.get("dist", 50))
	_pacenote_dist.text = "%dm" % dist if dist > 14 else "JETZT!"
	var key: String = "%s|%d|%d|%s" % [kind, dir_sign, grade, str(note.get("label", ""))]
	if key == _last_pacenote_key and _pacenote_panel.visible:
		return
	_last_pacenote_key = key

	var bg := Color(0.09, 0.105, 0.13, 0.84)
	var accent := BauhausPalette.CREAM
	var label_txt := ""
	if kind == "WATER":
		bg = Color(0.08, 0.30, 0.38, 0.90)
		accent = Color("#7BE8FF")
		label_txt = str(note.get("label", "BACH!"))
	elif kind == "ROCK":
		bg = Color(0.46, 0.24, 0.12, 0.92)
		accent = Color("#FFCF82")
		label_txt = str(note.get("label", "HINDERNIS"))
	elif kind == "JOKER":
		bg = Color(0.55, 0.13, 0.10, 0.94) if grade <= 1 else Color(0.48, 0.34, 0.02, 0.94)
		accent = BauhausPalette.YELLOW
		label_txt = str(note["label"])
	elif kind == "JUMP" or kind == "CREST" or kind == "DOWN" or kind == "UP" or kind == "NARROW":
		bg = Color(0.46, 0.30, 0.06, 0.90)
		accent = BauhausPalette.YELLOW
		label_txt = str(note.get("label", "SPRUNG"))
	else:
		# Use the FIXED immutable label baked from track geometry (never flickers!)
		label_txt = str(note.get("label", ("RECHTS" if dir_sign > 0 else "LINKS")))
		if grade <= 2:
			bg = Color(0.58, 0.14, 0.10, 0.92)
			accent = Color("#FFD699")
		elif grade <= 3:
			bg = Color(0.56, 0.34, 0.08, 0.90)
			accent = Color("#FFF0C2")
		else:
			bg = Color(0.14, 0.30, 0.22, 0.88)
			accent = BauhausPalette.CREAM

	var sb := BauhausPalette.make_stylebox(bg, HAIRLINE, 1, Vector2(0, 8), 10)
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_pacenote_panel.add_theme_stylebox_override("panel", sb)
	_pacenote_icon.update_icon(kind, dir_sign, grade, accent)
	_pacenote_grade.text = label_txt
	_pacenote_grade.add_theme_color_override("font_color", accent)
	_pacenote_panel.visible = true

func set_climb_profile(points: Array) -> void:
	_climb_profile.visible = not points.is_empty()
	_climb_profile.heights.clear()
	if points.is_empty():
		return
	var low: float = points[0].y
	var span: float = maxf(points[-1].y - low, 1.0)
	for i in range(61):
		_climb_profile.heights.append(clampf((points[int(float(i) / 60.0 * (points.size() - 1))].y - low) / span, 0.0, 1.0))
	update_climb(0.0, 0.0)

func update_climb(done: float, metres: float) -> void:
	_climb_profile.size = Vector2(210.0, 96.0) * _climb_profile.unit
	_climb_profile.position = _tl_box.position + Vector2(0.0, _tl_box.size.y + 10.0)
	if absf(done - _climb_profile.done) > 0.004 or int(metres) != _climb_profile.metres:
		_climb_profile.done = done
		_climb_profile.metres = maxi(int(metres), 0)
		_climb_profile.queue_redraw()

func add_to_race(c: Control) -> void:
	_hud_root.add_child(c)

func show_hud(is_time_trial: bool, laps: int = 1) -> void:
	_lap_lbl.text = "RUNDE  1 / %d" % laps if not is_time_trial else "START"
	_menu_root.visible = false
	_hud_root.visible = true
	_finish_root.visible = false
	_pause_root.visible = false
	_pos_card.visible = not is_time_trial

func show_countdown_lights(lit_count: int, is_go: bool, status_override: String = "") -> void:
	_countdown_fading = false
	_countdown_alpha = 1.0
	_countdown_panel.modulate.a = 1.0
	_countdown_panel.visible = true
	if _countdown_lights:
		_countdown_lights.set_state(lit_count, is_go)
	if status_override != "":
		_countdown_lbl.text = status_override
		_countdown_lbl.add_theme_color_override("font_color", BauhausPalette.YELLOW)
	elif is_go:
		_countdown_lbl.text = "LOS!"
		_countdown_lbl.add_theme_color_override("font_color", Color("#27EE7A"))
	else:
		_countdown_lbl.text = "ACHTUNG!" if lit_count >= 3 else "BEREIT"
		_countdown_lbl.add_theme_color_override("font_color", Color("#FFC226") if lit_count >= 3 else Color(0.95, 0.90, 0.80, 0.85))

## Keeps the label as wide as its longest text, so that the panel around it never changes its size.
func _reserve_width(lbl: Label, texts: Array[String]) -> void:
	var w := 0.0
	for txt: String in texts:
		w = maxf(w, lbl.get_theme_font("font").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x)
	lbl.custom_minimum_size.x = ceilf(w) + 2.0

func set_launch_rpm_style(p_style: String) -> void:
	if _countdown_rpm:
		_countdown_rpm.set_style(p_style)
	_apply_responsive_layout()

func update_launch_rpm(rpm: float, smin: float, smax: float, hint_txt: String = "", hint_col: Color = Color(0.92, 0.88, 0.80, 0.76)) -> void:
	if _countdown_rpm:
		_countdown_rpm.set_rpm(rpm, smin, smax)
	if _countdown_sub_lbl:
		if hint_txt != "":
			_countdown_sub_lbl.text = hint_txt
			_countdown_sub_lbl.add_theme_color_override("font_color", hint_col)
		elif rpm > smax:
			_countdown_sub_lbl.text = "ÜBERDREHT · KURZ LOSLASSEN!"
			_countdown_sub_lbl.add_theme_color_override("font_color", Color("#FF6655"))
		elif rpm >= smin:
			_countdown_sub_lbl.text = "OPTIMAL · TIPPEN ZUM HALTEN"
			_countdown_sub_lbl.add_theme_color_override("font_color", Color("#27EE7A"))
		else:
			_countdown_sub_lbl.text = "GAS HALTEN & TIPPEN"
			_countdown_sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80, 0.78))

func fade_out_countdown() -> void:
	if _countdown_panel and _countdown_panel.visible:
		_countdown_fading = true

func set_conditions_ui(wx_key: String, is_night: bool) -> void:
	if _weather_btn:
		var wx_label := "KLAR"
		match wx_key:
			"fog": wx_label = "NEBEL"
			"rain": wx_label = "REGEN"
			"storm": wx_label = "UNWETTER"
			"snow": wx_label = "SCHNEE"
			"sand": wx_label = "SANDSTURM"
		_weather_btn.text = wx_label
	if _night_btn:
		_night_btn.text = "NACHT" if is_night else "TAG"
		var nbg: Color = Color("#1A2A4F") if is_night else Color("#5A4A28")
		var nfg: Color = Color("#9EC5FF") if is_night else BauhausPalette.YELLOW
		_night_btn.add_theme_color_override("font_color", nfg)
		_night_btn.add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(nbg, nfg, 2 if is_night else 1, Vector2(0, 3), 6))

func set_endurance_difficulty(diff_idx: int) -> void:
	_endurance_diff_idx = clampi(diff_idx, 0, TrackBuilder.ENDURANCE_DIFFICULTIES.size())

func update_endurance_hud(time_left: float, distance_m: float, best_dist_m: float, cp_done: int, cp_total: int, seed_code: int = 0) -> void:
	var seed_txt: String = ("  ·  #%d" % seed_code) if seed_code > 0 else ""
	_lap_lbl.text = "CP  %d / %d  ·  %d m%s" % [cp_done, cp_total, int(roundf(distance_m)), seed_txt]
	var t_clamped: float = maxf(time_left, 0.0)
	_time_lbl.text = "%05.1f s" % t_clamped
	if t_clamped <= 5.0:
		var pulse: float = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.012))
		_time_lbl.add_theme_color_override("font_color", Color(1.0, 0.30 * pulse, 0.25 * pulse))
	elif t_clamped <= 10.0:
		_time_lbl.add_theme_color_override("font_color", BauhausPalette.YELLOW)
	else:
		_time_lbl.add_theme_color_override("font_color", Color("#7BF2B0"))
	_best_lbl.text = "BEST  %d m" % int(roundf(best_dist_m))
	_delta_lbl.text = "%d m" % int(roundf(distance_m))

func show_time_bonus(bonus_sec: float) -> void:
	show_banner("+%.1f SEKUNDEN!" % bonus_sec, Color("#279A60"), 1.35)

func show_countdown(text: String, bg: Color) -> void:
	var is_go: bool = (text == "LOS!" or bg == BauhausPalette.TEAL)
	show_countdown_lights(3 if is_go else 2, is_go)

func hide_countdown() -> void:
	_countdown_fading = false
	_countdown_alpha = 1.0
	if _countdown_panel:
		_countdown_panel.modulate.a = 1.0
		_countdown_panel.visible = false

func show_banner(text: String, bg: Color = BauhausPalette.BLUE, duration: float = 1.5) -> void:
	_banner_lbl.text = text
	var fg := BauhausPalette.INK if bg == BauhausPalette.YELLOW else BauhausPalette.CREAM
	_banner_lbl.add_theme_color_override("font_color", fg)
	_banner_panel.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(Color(bg.r, bg.g, bg.b, 0.88), HAIRLINE, 1, Vector2(0, 6), 6))
	_banner_panel.visible = true
	_banner_timer = duration

## Also called before the start, when nothing else of the race display moves yet.
func show_surface(surface_level: int, grade: float = 0.0) -> void:
	var surf: SurfaceTuning = SurfaceCatalog.get_surface(surface_level)
	_surface_lbl.text = surf.display_name
	_surface_lbl.add_theme_color_override("font_color", surf.hud_color)
	if absf(grade) >= 0.06:
		_surface_lbl.text += "  %+d%%" % int(roundf(grade * 100.0))

func update_hud(rank: int, total_racers: int, lap: int, total_laps: int, race_time: float, best_lap: float, speed_kmh: int, drift_charge: float, drift_tier: int, boost_active: bool, wrong_way: bool, is_tt: bool, tt_record: float, surface_level: int = 0, is_rally: bool = false, cp_done: int = 0, cp_total: int = 6, goal_text: String = "", grade: float = 0.0) -> void:
	_pos_big.text = str(rank)
	_pos_sub.text = "/" + str(total_racers)
	if is_rally:
		_lap_lbl.text = "CP  %d / %d" % [cp_done, cp_total]
	else:
		_lap_lbl.text = "RUNDE  %d / %d" % [mini(lap, total_laps), total_laps]
	_time_lbl.text = format_time(race_time)
	_time_lbl.add_theme_color_override("font_color", BauhausPalette.CREAM)
	_best_lbl.text = "BEST  " + format_time(best_lap if not is_inf(best_lap) else (tt_record if (is_tt or is_rally) else INF))
	_delta_lbl.text = goal_text
	_speed_lbl.text = "%03d" % speed_kmh
	show_surface(surface_level, grade)
	_wrong_way_panel.visible = wrong_way

	var fill_sb := _boost_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if boost_active:
		_boost_bar.value = 100.0
		_boost_tag.text = "SCHUB"
		fill_sb.bg_color = BauhausPalette.BOOST_CYAN
	else:
		_boost_bar.value = clampf(drift_charge / CarController.TIER2_TIME, 0.0, 1.0) * 100.0
		_boost_tag.text = "DRIFT"
		fill_sb.bg_color = BauhausPalette.BOOST_CYAN if drift_tier >= 2 else (BauhausPalette.YELLOW if drift_tier >= 1 else BauhausPalette.RED)

func show_finish(title: String, subtitle: String, standings: Array[Dictionary], is_tt: bool, medal: int = 0, again_text: String = "NOCHMAL") -> void:
	_finish_root.visible = true
	_countdown_panel.visible = false
	_wrong_way_panel.visible = false
	_finish_title.text = title
	_finish_sub.text = subtitle
	_finish_medal.visible = medal > 0
	_style_medal_disc(_finish_medal, medal, _finish_title.get_theme_font_size("font_size") * 0.9)
	_finish_note.visible = false
	_finish_coins.visible = false
	_finish_buttons[0].text = again_text
	fill_finish_rows(standings, is_tt)
	_menu_input_guard = 0.32
	_joy_r2_held = _is_any_r2_pressed() # only block if player is still holding R2 across finish!
	_reset_joy_nav()
	if not _finish_buttons.is_empty():
		_finish_buttons[2 if _finish_buttons[2].visible else 0].call_deferred("grab_focus")

## Also called again while the table is open, each time a rival arrives.
func fill_finish_rows(standings: Array[Dictionary], is_tt: bool) -> void:
	for c in _finish_rows.get_children():
		_finish_rows.remove_child(c)
		c.queue_free()

	var vp_f: Vector2 = get_viewport().get_visible_rect().size
	var is_port_f: bool = vp_f.y > vp_f.x * 1.02
	var is_mob_f: bool = _is_mobile_mode()
	var row_font_sz: int = maxi(38 if is_port_f else (28 if is_mob_f else 18), _min_font)
	var sw_sz := Vector2(20, 44) if is_port_f else (Vector2(16, 34) if is_mob_f else Vector2(12, 24))
	var rank_w: float = (300.0 if is_tt else 72.0) if is_port_f else ((230.0 if is_tt else 56.0) if is_mob_f else (170.0 if is_tt else 40.0))

	for idx in range(standings.size()):
		var row_d: Dictionary = standings[idx]
		var is_p: bool = row_d.get("is_player", false)
		var rp := PanelContainer.new()
		var bg := Color(BauhausPalette.RED.r, BauhausPalette.RED.g, BauhausPalette.RED.b, 0.85) if is_p else Color(1, 1, 1, 0.08)
		rp.add_theme_stylebox_override("panel", BauhausPalette.make_stylebox(bg, HAIRLINE, 1, Vector2.ZERO, 6))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 18 if is_mob_f else 14)
		rp.add_child(hb)

		var swatch := ColorRect.new()
		swatch.color = row_d.get("color", BauhausPalette.RED)
		swatch.custom_minimum_size = sw_sz
		hb.add_child(swatch)

		var lbl_rank := _make_label(row_d.get("label", str(idx + 1) + "."), row_font_sz, BauhausPalette.CREAM)
		lbl_rank.custom_minimum_size = Vector2(rank_w, 0)
		hb.add_child(lbl_rank)

		if not is_tt:
			var lbl_name := _make_label(row_d.get("name", ""), row_font_sz, BauhausPalette.CREAM)
			lbl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(lbl_name)
		else:
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(spacer)

		var lbl_time := _make_label(row_d.get("time_str", "--:--.--"), row_font_sz, BauhausPalette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		hb.add_child(lbl_time)
		_finish_rows.add_child(rp)

## Coins earned with the result as [0, bronze, silver, gold], empty = none. Call after show_finish().
func show_coins(coins: Array[int], save: SaveGame) -> void:
	for c in _finish_coins.get_children():
		_finish_coins.remove_child(c)
		c.queue_free()
	var fs: int = _finish_note.get_theme_font_size("font_size")
	for m in range(1, coins.size()):
		if coins[m] > 0:
			var disc := _make_medal_disc()
			_style_medal_disc(disc, m, fs * 1.1)
			_finish_coins.add_child(disc)
			_finish_coins.add_child(_make_label("× %d  " % coins[m], fs))
	var gain: int = Career.value(coins)
	_finish_coins.add_child(_make_label(("+%d  ·  " % gain if gain > 0 else "") + "KONTO %d PUNKTE" % save.points, fs, BauhausPalette.YELLOW))
	_finish_coins.visible = true
	var can: PackedStringArray = Career.affordable(save)
	_finish_note.text = "FREISCHALTBAR: " + ", ".join(can.slice(0, 2)) + (" …" if can.size() > 2 else "")
	_finish_note.visible = not can.is_empty()

## Race display on the test track: the area instead of checkpoints, the top speed instead of the best time.
func update_test(area: String, top_kmh: int) -> void:
	_lap_lbl.text = area
	_best_lbl.text = "TOP  %d km/h" % top_kmh

func set_menu_label(text: String) -> void:
	_pause_buttons[3].text = text

func set_restart_label(text: String, allowed: bool = true) -> void:
	_pause_buttons[1].text = text
	_pause_buttons[1].modulate.a = 1.0 if allowed else 0.45

func set_paused(paused: bool) -> void:
	_help_root.visible = false
	_settings_root.visible = false
	_pause_root.visible = paused
	if paused:
		_menu_input_guard = 0.25
		_joy_r2_held = _is_any_r2_pressed()
		_reset_joy_nav()
		if not _pause_buttons.is_empty():
			_pause_buttons[0].call_deferred("grab_focus")

func set_muted(m: bool) -> void:
	_is_muted = m
	_mute_btn.text = "TON: AUS" if m else "TON: AN"

func set_selected_car(idx: int) -> void:
	_sel_car_idx = idx if CarCatalogScript.is_listed(idx) else 1
	var spec: Dictionary = CarCatalogScript.get_car(_sel_car_idx)
	var tier_col: Color = spec.get("tier_col", BauhausPalette.BLUE) as Color
	if _car_name_lbl:
		_car_name_lbl.text = str(spec.get("name", ""))
	if _car_kmh_lbl:
		var kmh: int = int(roundf(float(spec.get("max_speed", 36.2)) * 4.9))
		_car_kmh_lbl.text = "%d KM/H" % kmh

	var ratios: Dictionary = CarCatalogScript.stat_ratios(spec)
	var vals: Array[float] = [
		float(ratios["speed"]),
		float(ratios["accel"]),
		float(ratios["grip"]),
		float(ratios["offroad"]),
	]
	for i in range(mini(vals.size(), _car_stat_bars.size())):
		var pb := _car_stat_bars[i]
		pb.value = vals[i] * 100.0
		var fill_sb := pb.get_theme_stylebox("fill") as StyleBoxFlat
		if fill_sb:
			fill_sb.bg_color = tier_col

	_rebuild_preview_car(spec)
	_refresh_car_lock()
	set_ai_cars(_ai_car_indices) # rivals drive in the same class

func show_track_card(card: Dictionary) -> void:
	_card = card
	for mi in range(3):
		_medal_lbls[mi].text = str(card["goals"][mi])
		for c: Control in [_medal_discs[mi], _medal_lbls[mi]]:
			c.modulate.a = 1.0 if mi < int(card["medal"]) else 0.42
	_stage_desc_lbl.text = str(card["desc"])
	_record_text = str(card["record"])
	_refresh_menu_step()

## tracks: one tile each, see TrackTile; classes: class -> best medal on the chosen track; medal: the one of the chosen car
func show_medals(tracks: Array[Dictionary], chosen: int, classes: Dictionary, medal: int) -> void:
	_tile_items = tracks
	for i in range(_tiles.size()):
		_tiles[i].visible = i < tracks.size()
		if i < tracks.size():
			_tiles[i].show_item(tracks[i], i == chosen)
	_class_medals = classes
	_car_medal_lbl.text = "NUR ZUM SPASS" if CarCatalogScript.is_pony(_sel_car_idx) else RallyProgress.MEDAL_NAMES[medal] if medal > RallyProgress.NONE else "NOCH KEINE"
	_car_medal_lbl.add_theme_color_override("font_color", RallyProgress.MEDAL_COLORS[medal] if medal > RallyProgress.NONE else Color(1, 1, 1, 0.6))
	_refresh_classes()
	_layout_tiles()

func _layout_tiles() -> void:
	var port: bool = _last_layout_profile == "mobile_portrait"
	var flat: bool = _last_layout_profile == "mobile_landscape"
	var many: bool = _tile_items.size() > 4
	var u: float = BauhausPalette.ui_unit(get_viewport()) if _min_font > 0 else 1.0
	_tile_grid.columns = 2 if port else (3 if many else (4 if flat and _ai_panel.visible else 2))
	var h: float = 50.0 * u if port else (maxf(minf(40.0 * u, 76.0), _min_tap) if flat else 52.0)
	for t: TrackTile in _tiles:
		t.layout(h, maxi(int((13.5 if port else 11.5) * u), _min_font) if _min_font > 0 else 15, maxi(int(11.0 * u), _min_font) if _min_font > 0 else 11, (24.0 if port else 17.0) * u if _min_font > 0 else 25.0, flat and not many and _ai_panel.visible)

## choice: 0-2 = difficulty, 3 = track of the day
func show_random_options(choice: int, record: String, note: String, medal: int) -> void:
	note += ("\n" if note != "" else "") + "Bronze ab 1/3 der Strecke, Silber ab 2/3, Gold im Ziel"
	if medal > RallyProgress.NONE:
		note += "  ·  geschafft: " + str(RallyProgress.MEDAL_NAMES[medal]).capitalize()
	set_endurance_difficulty(choice)
	_record_text = record
	_random_note.text = note
	_refresh_menu_step()

func set_biome(idx: int) -> void:
	for i in range(_biome_btns.size()):
		var on: bool = i == idx
		var is_free: bool = Career.is_open(_biome_lock(i), _save)
		_biome_btns[i].text = ScenarioCatalog.get_scenario(i).display_name.to_upper() + ("" if is_free else ("\n%d P" if _last_layout_profile == "mobile_landscape" else " · %d P") % Career.price(_biome_lock(i)))
		_biome_btns[i].modulate.a = 1.0 if is_free else 0.80
		var col: Color = BIOME_COLORS[i].lightened(0.16) if on else Color(0.14, 0.17, 0.21, 0.90)
		_biome_btns[i].add_theme_color_override("font_color", BauhausPalette.CREAM if on else Color(0.86, 0.84, 0.78, 0.78))
		_biome_btns[i].add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(col, BauhausPalette.CREAM if on else Color(1, 1, 1, 0.14), 2 if on else 1, Vector2(0, 3), 6))

func set_ai_cars(indices: Array[int]) -> void:
	_ai_car_indices = indices.duplicate()
	for i in range(mini(_ai_car_btns.size(), indices.size())):
		var spec: Dictionary = CarCatalogScript.get_car_in_class_of(indices[i], _sel_car_idx)
		var tier_col: Color = spec.get("tier_col", BauhausPalette.BLUE) as Color
		var tier_str: String = str(spec.get("tier", "B"))
		var short_name: String = str(spec.get("short", "AUTO"))
		var ab := _ai_car_btns[i]
		ab.text = "%s · %s\n[%s] %s" % [BauhausPalette.RACER_CONFIGS[i + 1]["name"], AiStyle.DRIVERS[i]["label"], tier_str, short_name]
		var bg := Color(tier_col.r * 0.24 + 0.08, tier_col.g * 0.24 + 0.09, tier_col.b * 0.24 + 0.11, 0.92)
		ab.add_theme_stylebox_override("normal", BauhausPalette.make_stylebox(bg, tier_col, 2, Vector2.ZERO, 6))
		ab.add_theme_stylebox_override("hover", BauhausPalette.make_stylebox(bg.lightened(0.14), BauhausPalette.CREAM, 2, Vector2.ZERO, 6))
		ab.add_theme_stylebox_override("pressed", BauhausPalette.make_stylebox(bg.darkened(0.08), tier_col, 2, Vector2.ZERO, 6))

func set_touch_ui_state(touch_on: bool) -> void:
	_touch_ui_on = touch_on
	cards.touch = touch_on
	if _touch_btn:
		_touch_btn.text = "TOUCH: AN" if touch_on else "TOUCH: AUS"
	DriveAssist.touch_on = touch_on
	if _assist_btn:
		_refresh_assist_btn()
	_apply_responsive_layout()

func _is_mobile_mode() -> bool:
	return (
		_touch_ui_on
		or DisplayServer.is_touchscreen_available()
		or OS.has_feature("android")
		or OS.has_feature("ios")
		or OS.has_feature("mobile")
	)

func _set_fs(node: Control, sz: int) -> void:
	if node:
		node.add_theme_font_size_override("font_size", maxi(sz, _min_font))

## Font size given directly in CSS px on phones, in viewport units on desktop.
func _set_css(node: Control, desktop_px: int, phone_css: float, unit: float) -> void:
	_set_fs(node, desktop_px if _min_font == 0 else int(phone_css * unit))

## Phones: no button smaller than a fingertip (44 CSS px), whatever its base layout size is.
func _apply_touch_targets(node: Node) -> void:
	if node is Button:
		var b := node as Button
		b.custom_minimum_size = b.custom_minimum_size.max(Vector2(_min_tap, _min_tap))
	for ch in node.get_children():
		_apply_touch_targets(ch)

func _init_web_fullscreen() -> void:
	if not OS.has_feature("web"):
		if _fullscreen_btn: _fullscreen_btn.visible = false
		if _fullscreen_hint_lbl: _fullscreen_hint_lbl.visible = false
		return
	var ok = JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true)
	_web_fs_supported = bool(ok)
	_update_web_fullscreen_ui()

func _on_fullscreen_pressed() -> void:
	if not OS.has_feature("web") or not _web_fs_supported:
		return
	JavaScriptBridge.eval("(function(){var d=document;var el=d.documentElement;if(d.fullscreenElement||d.webkitFullscreenElement){if(d.exitFullscreen){d.exitFullscreen().catch(function(){});}else if(d.webkitExitFullscreen){d.webkitExitFullscreen();}}else{if(el.requestFullscreen){el.requestFullscreen().catch(function(){});}else if(el.webkitRequestFullscreen){el.webkitRequestFullscreen();}}})()", true)
	_web_fs_poll_timer = 0.15

func _set_web_fullscreen_state(supported: bool, active: bool) -> void:
	_web_fs_supported = supported
	_web_fs_active = active
	_update_web_fullscreen_ui(true)

func _update_web_fullscreen_ui(force_show_web: bool = false) -> void:
	var is_web: bool = force_show_web or OS.has_feature("web")
	if not is_web:
		if _fullscreen_btn: _fullscreen_btn.visible = false
		if _fullscreen_hint_lbl: _fullscreen_hint_lbl.visible = false
		return
	if _web_fs_supported:
		if _fullscreen_btn:
			_fullscreen_btn.visible = true
			_fullscreen_btn.text = "FENSTER" if _web_fs_active else "VOLLBILD"
		if _fullscreen_hint_lbl:
			_fullscreen_hint_lbl.visible = false
	else:
		if _fullscreen_btn:
			_fullscreen_btn.visible = false
		if _fullscreen_hint_lbl:
			_fullscreen_hint_lbl.visible = true

func _get_safe_margins(vp: Vector2) -> Dictionary:
	var out := { "left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0 }
	# Only phones/tablets have notches; on desktop the "safe area" is the taskbar/monitor work area
	if not OS.has_feature("mobile"):
		return out
	var scr_sz: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if scr_sz.x <= 0 or scr_sz.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return out
	var sx: float = vp.x / float(scr_sz.x)
	var sy: float = vp.y / float(scr_sz.y)
	out["left"] = clampf(float(safe.position.x) * sx, 0.0, 120.0)
	out["top"] = clampf(float(safe.position.y) * sy, 0.0, 120.0)
	out["right"] = clampf(float(scr_sz.x - (safe.position.x + safe.size.x)) * sx, 0.0, 120.0)
	out["bottom"] = clampf(float(scr_sz.y - (safe.position.y + safe.size.y)) * sy, 0.0, 120.0)
	return out

func get_active_layout_profile() -> String:
	return _last_layout_profile

func _apply_responsive_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var is_port: bool = vp.y > vp.x * 1.02
	var is_mob: bool = _is_mobile_mode() or is_port
	var profile: String = "mobile_portrait" if is_port else ("mobile_landscape" if is_mob else "desktop")
	_last_layout_profile = profile
	var unit: float = BauhausPalette.ui_unit(get_viewport())
	_min_font = int(ceilf(11.0 * unit)) if is_mob else 0
	_min_tap = 44.0 * unit if is_mob else 0.0
	if profile == "mobile_landscape":
		_min_tap = minf(_min_tap, vp.y * 0.115) # very flat browser windows: keep the whole menu on screen
	var sm := _get_safe_margins(vp)
	var sa_l: float = float(sm["left"])
	var sa_r: float = float(sm["right"])
	var sa_t: float = float(sm["top"])
	var sa_b: float = float(sm["bottom"])

	# 1. Dedicated Menu Layouts: PC (desktop), Mobile Portrait, Mobile Landscape (all Safe-Area aware!)
	if _menu_box:
		if profile == "mobile_portrait":
			_menu_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			_menu_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_menu_box.offset_left = 28.0 + sa_l
			_menu_box.offset_right = -(28.0 + sa_r)
			_menu_box.offset_bottom = -(36.0 + sa_b)
			_menu_box.offset_top = -(36.0 + sa_b)
		elif profile == "mobile_landscape":
			_menu_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			_menu_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_menu_box.offset_left = 28.0 + sa_l
			_menu_box.offset_right = -(28.0 + sa_r)
			_menu_box.offset_bottom = -(20.0 + sa_b)
			_menu_box.offset_top = -(20.0 + sa_b)
		else:
			_menu_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			_menu_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_menu_box.offset_left = 44.0
			_menu_box.offset_right = minf(1120.0, vp.x - 44.0)
			_menu_box.offset_bottom = -36.0
			_menu_box.offset_top = -36.0

	if _fullscreen_btn:
		_set_fs(_fullscreen_btn, 28 if is_port else (19 if is_mob else 13))
		_fullscreen_btn.custom_minimum_size = Vector2(0.0, 74.0) if is_port else (Vector2(154.0, 52.0) if is_mob else Vector2(118.0, 36.0))
	if _fullscreen_hint_lbl:
		_set_fs(_fullscreen_hint_lbl, 22 if is_port else (15 if is_mob else 11))
		_fullscreen_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if _tl_box:
		_tl_box.position = Vector2(28.0 + sa_l, 24.0 + sa_t)
	if _tr_box:
		_tr_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN # long texts must not run off the right edge
		_tr_box.offset_top = 24.0 + sa_t
		_tr_box.offset_right = -(28.0 + sa_r)
	if _menu_cols:
		_menu_cols.vertical = is_port
		_menu_cols.add_theme_constant_override("separation", 24 if is_port else (20 if is_mob else 18))
	if _menu_hdr_row:
		_menu_hdr_row.alignment = BoxContainer.ALIGNMENT_END
	if _menu_rule:
		_menu_rule.custom_minimum_size = Vector2(140.0 if is_port else 76.0, 6.0 if is_port else 3.0)

	_set_fs(_menu_kicker, 30 if is_port else (18 if is_mob else 12))
	_set_fs(_menu_title, 86 if is_port else (58 if is_mob else 44))
	_set_fs(_menu_ctrl_lbl, 26 if is_port else (16 if is_mob else 11))

	# Step 1: mode tiles
	_mode_page.columns = 1 if is_port else 3
	for i in range(_mode_tiles.size()):
		var pad: float = 14.0 * unit if is_mob else 20.0
		var tile_box := _mode_titles[i].get_parent() as Control
		tile_box.offset_left = pad
		tile_box.offset_right = -pad
		_set_css(_mode_titles[i], 24, 20.0, unit)
		_set_css(_mode_descs[i], 14, 12.0, unit)
		_mode_tiles[i].custom_minimum_size = Vector2(0.0, 60.0 * unit if is_port else (minf(74.0 * unit, vp.y * 0.205) if is_mob else 104.0))

	_set_css(_unlocks_open_btn, 15, 14.0, unit)
	_unlocks_open_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_set_css(_shop_open_btn, 15, 14.0, unit)
	_shop_open_btn.text = "GARAGE" if is_port else "GARAGE & WERKSTATT"
	_unlocks_open_btn.size_flags_stretch_ratio = 2.0 if is_port else 1.25
	_shop_open_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_shop.layout(vp, is_port, is_mob, unit, _min_font, sm)
	_garage.layout(vp, is_port, is_mob, unit, _min_font, sm)
	car_reveal.layout(sm)
	_car_page.layout(vp, is_port, unit, _min_font, sm)
	_unlock_grid.columns = 1 if is_port else 3
	_set_fs(_unlock_title, 60 if is_port else (40 if is_mob else 32))
	_set_css(_unlock_info, 15, 13.0, unit)
	var unlock_w: float = vp.x * 0.9 if is_port else minf(vp.x * 0.88, 1500.0 if is_mob else 1080.0)
	_unlock_info.custom_minimum_size.x = unlock_w
	_unlock_tabs.columns = 3 if is_port else 5
	for tb: Button in _unlock_tab_btns:
		_set_css(tb, 15, 12.0, unit)
		tb.custom_minimum_size = Vector2(0.0, 54.0 * unit if is_mob else 72.0)
	for bar: ColorRect in _unlock_bars:
		var groove := bar.get_parent() as ColorRect
		var u: float = unit if is_mob else 1.0
		groove.offset_left = 10.0 * u
		groove.offset_right = -10.0 * u
		groove.offset_top = -8.0 * u
		groove.offset_bottom = -5.0 * u
	var unlock_h: float = 58.0 * unit if is_port else (minf(68.0 * unit, vp.y * 0.18) if is_mob else 84.0)
	var unlock_rows: int = mini(ceili(float(_unlock_btns.size()) / _unlock_grid.columns), 6 if is_port else (3 if is_mob else 4)) # the rest scrolls
	_unlock_scroll.custom_minimum_size = Vector2(unlock_w, minf(unlock_h * unlock_rows + 12.0 * (unlock_rows - 1), vp.y * (0.44 if is_mob else 0.6))) # every category takes the same room
	for i in range(_unlock_btns.size()):
		_unlock_btns[i].custom_minimum_size = Vector2(0.0, unlock_h)
		var pad_u: float = 10.0 * unit if is_mob else 14.0
		var row_u := _unlock_btns[i].get_child(0) as Control
		row_u.offset_left = pad_u
		row_u.offset_right = -pad_u
		_set_css(_unlock_lbls[i][0], 18, 15.0, unit)
		_set_css(_unlock_lbls[i][1], 13, 11.0, unit)
		_set_css(_unlock_lbls[i][2], 18, 16.0, unit)
	_set_fs(_unlock_back_btn, 44 if is_port else (28 if is_mob else 17))
	_unlock_back_btn.custom_minimum_size = Vector2(0.0, 114.0 if is_port else (70.0 if is_mob else 52.0))

	# Step 2: options card
	_set_fs(_stage_hdr_lbl, 26 if is_port else (16 if is_mob else 11))
	_set_fs(_stage_best_lbl, 26 if is_port else (16 if is_mob else 14))
	_set_fs(_stage_desc_lbl, 25 if is_port else (16 if is_mob else 11))
	for mi in range(3):
		_set_fs(_medal_lbls[mi], 27 if is_port else (17 if is_mob else 12))
		_style_medal_disc(_medal_discs[mi], mi + 1, 30.0 if is_port else (19.0 if is_mob else 14.0))
	_set_css(_car_strip_lbl, 11, 11.0, unit)
	_set_css(_car_medal_lbl, 13, 12.0, unit)
	_set_css(_start_btn, 22, 19.0 if is_port else 16.0, unit)
	_start_btn.custom_minimum_size = Vector2(0.0, 52.0 * unit if is_port else 58.0)
	_set_css(_menu_back_btn, 14, 14.0, unit)
	_menu_back_btn.custom_minimum_size = Vector2(0.0, 58.0)
	_biome_row.columns = 2 if is_port else 4
	_set_css(_random_note, 12, 12.0, unit)
	for bb: Button in _biome_btns:
		_set_css(bb, 13, 13.0 if is_port else 11.5, unit)
		bb.clip_text = true
		bb.add_theme_constant_override("line_spacing", -2)
		bb.custom_minimum_size = Vector2(0.0, 82.0 if is_port else (54.0 if is_mob else 38.0))
	if _weather_btn:
		_set_css(_weather_btn, 13, 13.0, unit)
		_weather_btn.custom_minimum_size = Vector2(0.0, 82.0 if is_port else (54.0 if is_mob else 38.0))
	if _night_btn:
		_set_css(_night_btn, 13, 13.0, unit)
		_night_btn.custom_minimum_size = Vector2(0.0, 82.0 if is_port else (54.0 if is_mob else 38.0))
	# AI opponents
	_set_fs(_ai_hdr_lbl, 24 if is_port else (15 if is_mob else 11))
	if _ai_rand_btn:
		_set_fs(_ai_rand_btn, 28 if is_port else (18 if is_mob else 12))
		_ai_rand_btn.custom_minimum_size = Vector2(190.0, 62.0) if is_port else (Vector2(130.0, 42.0) if is_mob else Vector2(96.0, 30.0))
	if _ai_row:
		_ai_row.vertical = is_port
	for ab: Button in _ai_car_btns:
		_set_fs(ab, 28 if is_port else (17 if is_mob else 12))
		ab.custom_minimum_size = Vector2(0.0, 74.0 if is_port else (46.0 if is_mob else 34.0))

	# Vehicle showcase card
	_set_css(_car_name_lbl, 17, 16.0, unit)
	_set_fs(_car_tag_lbl, 24 if is_port else (15 if is_mob else 11))
	_set_fs(_car_kmh_lbl, 30 if is_port else (19 if is_mob else 12))
	_set_css(_garage_btn, 13, 12.0, unit)
	_garage_btn.custom_minimum_size = Vector2(82.0 * unit if is_mob else 104.0, 44.0)
	for cb: Button in _class_btns.values():
		_set_css(cb, 15, 13.0, unit)
		cb.custom_minimum_size = Vector2(0.0, 44.0 * unit if is_port else (40.0 * unit if is_mob else 46.0))
	for db: Button in _desert_btns.values():
		_set_css(db, 13, 11.5, unit)
		db.custom_minimum_size = Vector2(0.0, 44.0 * unit if is_port else (40.0 * unit if is_mob else 46.0))
	if _preview_svc:
		var pv_sz := Vector2(540.0, 290.0) if is_port else (Vector2(290.0, 166.0) if is_mob else Vector2(280.0, 162.0))
		_preview_svc.custom_minimum_size = pv_sz
	if _car_stats_grid:
		_car_stats_grid.columns = 2
	for sl: Label in _car_stat_labels:
		_set_fs(sl, 22 if is_port else (14 if is_mob else 12))
	for sbar: ProgressBar in _car_stat_bars:
		sbar.custom_minimum_size = Vector2(0.0, 18.0 if is_port else (11.0 if is_mob else 8.0))

	if _menu_ctrl_lbl:
		_menu_ctrl_lbl.visible = not is_mob
		_menu_ctrl_lbl.text = "WASD / Pfeile / Controller  ·  Enter / A / R2  OK  ·  Esc / B  Zurück  ·  Q/E  Klasse  ·  R  Zurücksetzen"
		_menu_ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 2. Active HUD typography
	_set_fs(_pos_big, 64 if is_port else (48 if is_mob else 34))
	_set_fs(_pos_sub, 34 if is_port else (24 if is_mob else 16))
	_set_fs(_lap_lbl, 40 if is_port else (28 if is_mob else 17))
	_set_fs(_time_lbl, 52 if is_port else (40 if is_mob else 28))
	_set_fs(_best_lbl, 28 if is_port else (20 if is_mob else 16))
	_set_fs(_delta_lbl, 28 if is_port else (20 if is_mob else 16))
	(_delta_lbl.get_parent() as BoxContainer).add_theme_constant_override("separation", 22 if is_port else 14)
	_set_fs(_surface_lbl, 28 if is_port else (20 if is_mob else 16))
	damage_view.set_unit(unit if is_mob else 1.25)
	_set_fs(_speed_lbl, 66 if is_port else (50 if is_mob else 34))
	_set_fs(_speed_unit_lbl, 28 if is_port else (20 if is_mob else 15))
	_set_fs(_boost_tag, 26 if is_port else (19 if is_mob else 14))
	_climb_profile.unit = 2.1 if is_port else (1.5 if is_mob else 1.0)
	guide.unit = 1.9 if is_port else (1.35 if is_mob else 1.0)
	if _boost_bar:
		_boost_bar.custom_minimum_size = Vector2(0.0, 22.0 if is_port else (16.0 if is_mob else 10.0))

	if _tr_box:
		_tr_box.offset_left = -520.0 if is_port else (-390.0 if is_mob else -318.0)
	if _br_box:
		_br_box.grow_vertical = Control.GROW_DIRECTION_BEGIN

	# 3. Banner, Wrong Way, Pace-Note & Countdown
	_set_fs(_banner_lbl, 40 if is_port else (28 if is_mob else 18))
	_set_fs(_wrong_way_lbl, 40 if is_port else (28 if is_mob else 18))
	if _wrong_way_center:
		_wrong_way_center.offset_top = 430.0 if is_port else (112.0 if is_mob else 80.0)
	if _pacenote_center:
		_pacenote_center.offset_top = 430.0 if is_port else (112.0 if is_mob else 84.0)
	if _pacenote_icon:
		_pacenote_icon.custom_minimum_size = Vector2(114.0, 100.0) if is_port else (Vector2(86.0, 75.0) if is_mob else Vector2(62.0, 54.0))
	_set_fs(_pacenote_grade, 54 if is_port else (40 if is_mob else 28))
	_set_fs(_pacenote_dist, 32 if is_port else (22 if is_mob else 13))
	if _countdown_center:
		_countdown_center.offset_top = 430.0 if is_port else (142.0 if is_mob else 128.0)
		# Landscape: beside the road, in the middle it would cover the own car
		_countdown_center.offset_right = 0.0 if is_port else -vp.x * 0.46
	_set_fs(_countdown_lbl, 40 if is_port else (30 if is_mob else 20))
	if _countdown_lights:
		_countdown_lights.custom_minimum_size = Vector2(600.0, 248.0) if is_port else (Vector2(380.0, 158.0) if is_mob else Vector2(288.0, 128.0))
	if _countdown_rpm:
		var is_dig: bool = (_countdown_rpm.style == "digital_groupb")
		if is_dig:
			_countdown_rpm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_countdown_rpm.custom_minimum_size = Vector2(600.0, 124.0) if is_port else (Vector2(380.0, 82.0) if is_mob else Vector2(288.0, 68.0))
		else:
			_countdown_rpm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_countdown_rpm.custom_minimum_size = Vector2(280.0, 240.0) if is_port else (Vector2(210.0, 178.0) if is_mob else Vector2(158.0, 134.0))
	_set_fs(_countdown_sub_lbl, 24 if is_port else (18 if is_mob else 12))
	_reserve_width(_countdown_lbl, COUNTDOWN_TITLES)
	_reserve_width(_countdown_sub_lbl, COUNTDOWN_HINTS)

	# 4. Finish & Pause overlays
	if _finish_card:
		_finish_card.custom_minimum_size = Vector2(1340.0, 0.0) if is_port else (Vector2(820.0, 0.0) if is_mob else Vector2(540.0, 0.0))
	_set_fs(_finish_title, 68 if is_port else (52 if is_mob else 38))
	_set_fs(_finish_sub, 34 if is_port else (24 if is_mob else 14))
	_set_fs(_finish_note, 42 if is_port else (28 if is_mob else 18))
	for fb: Button in _finish_buttons:
		_set_fs(fb, 42 if is_port else (27 if is_mob else 17))
		fb.custom_minimum_size = Vector2(430.0, 112.0) if is_port else (Vector2(300.0, 74.0) if is_mob else Vector2(200.0, 48.0))

	_set_fs(_pause_title_lbl, 66 if is_port else (50 if is_mob else 34))
	for pb: Button in _pause_buttons:
		_set_fs(pb, 44 if is_port else (28 if is_mob else 17))
		pb.custom_minimum_size = Vector2(640.0, 114.0) if is_port else (Vector2(380.0, 78.0) if is_mob else Vector2(240.0, 52.0))

	# 5. Settings overlay
	_set_fs(_settings_title_lbl, 60 if is_port else (44 if is_mob else 30))
	_set_fs(_gfx_lbl, 28 if is_port else (18 if is_mob else 12))
	_set_fs(_settings_open_btn, 28 if is_port else (19 if is_mob else 13))
	_settings_open_btn.custom_minimum_size = Vector2(0.0, 74.0 if is_port else (52.0 if is_mob else 36.0))
	for tb: Button in [_mute_btn, _music_btn, _tune_btn, _copilot_btn, _touch_btn, _assist_btn, _ghost_btn, _vib_btn]:
		_set_fs(tb, 38 if is_port else (26 if is_mob else 15))
		tb.custom_minimum_size = Vector2(300.0, 112.0) if is_port else (Vector2(190.0, 74.0) if is_mob else Vector2(124.0, 48.0))
	for gb: Button in _gfx_btns:
		_set_fs(gb, 42 if is_port else (26 if is_mob else 15))
		gb.custom_minimum_size = Vector2(300.0, 112.0) if is_port else (Vector2(190.0, 74.0) if is_mob else Vector2(124.0, 48.0))
	_set_fs(_share_btn, 38 if is_port else (26 if is_mob else 15))
	_share_btn.custom_minimum_size = Vector2(0.0, 112.0 if is_port else (74.0 if is_mob else 48.0))
	_set_fs(_settings_back_btn, 44 if is_port else (28 if is_mob else 17))
	_settings_back_btn.custom_minimum_size = Vector2(0.0, 114.0 if is_port else (78.0 if is_mob else 52.0))

	_set_fs(_help_btn, 44 if is_port else (28 if is_mob else 17))
	_help_btn.custom_minimum_size = _settings_back_btn.custom_minimum_size
	_set_fs(_code_btn, 44 if is_port else (28 if is_mob else 17))
	_code_btn.custom_minimum_size = _settings_back_btn.custom_minimum_size
	_set_fs(_code_title, 60 if is_port else (40 if is_mob else 30))
	_set_fs(_code_lbl, 72 if is_port else (46 if is_mob else 34))
	_set_fs(_code_info, 36 if is_port else (25 if is_mob else 16))
	_code_grid.columns = 7 if is_port else 10
	for kb: Button in _code_btns:
		_set_fs(kb, 48 if is_port else (32 if is_mob else 18))
		kb.custom_minimum_size = Vector2(vp.x * 0.115, 128.0) if is_port else (Vector2(96.0, 82.0) if is_mob else Vector2(62.0, 50.0))
	_set_fs(_code_back_btn, 44 if is_port else (28 if is_mob else 17))
	_code_back_btn.custom_minimum_size = Vector2(0.0, 114.0 if is_port else (70.0 if is_mob else 52.0))
	# Help: topics above the text on an upright phone, beside it otherwise
	_help_fs = maxi(38 if is_port else (25 if is_mob else 19), _min_font)
	_help_cols.vertical = is_port
	_help_topics.columns = 2 if is_port or is_mob else 1
	_help_page.custom_minimum_size = Vector2(vp.x * 0.9, vp.y * 0.36) if is_port else Vector2(minf(vp.x * 0.66, 1300.0) if is_mob else minf(vp.x * 0.60, 980.0), vp.y * (0.66 if is_mob else 0.50))
	_set_fs(_help_title, 60 if is_port else (40 if is_mob else 32))
	for hb: Button in _help_btns:
		_set_fs(hb, 36 if is_port else (24 if is_mob else 15))
		hb.custom_minimum_size = Vector2(0.0, 100.0) if is_port else (Vector2(230.0, 66.0) if is_mob else Vector2(200.0, 46.0))
	_set_fs(_help_back_btn, 44 if is_port else (28 if is_mob else 17))
	_help_back_btn.custom_minimum_size = Vector2(0.0, 114.0 if is_port else (70.0 if is_mob else 52.0))
	if _help_root.visible:
		_show_help_page(_help_idx)

	if is_mob:
		for root: Control in [_menu_root, _pause_root, _finish_root, _settings_root, _help_root, _code_root, _unlock_root]:
			_apply_touch_targets(root)
	_relayout_bottom_hud()

func _relayout_bottom_hud() -> void:
	if _br_box == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var is_port: bool = vp.y > vp.x * 1.02
	var is_mob: bool = _is_mobile_mode() or is_port
	var sm := _get_safe_margins(vp)
	var h: float = maxf(160.0 if is_port else (126.0 if is_mob else 90.0), _br_box.get_combined_minimum_size().y)
	var bottom: float = -(24.0 + float(sm["bottom"]))
	if _touch_ui_on and not is_port:
		# Landscape touch: free gap between the steering and pedal buttons
		_br_box.anchor_left = 0.5
		_br_box.anchor_right = 0.5
		_br_box.offset_left = -190.0
		_br_box.offset_right = 190.0
	else:
		_br_box.anchor_left = 1.0
		_br_box.anchor_right = 1.0
		_br_box.offset_right = -(28.0 + float(sm["right"]))
		_br_box.offset_left = -500.0 if is_port else (-380.0 if is_mob else -238.0)
		if _touch_ui_on:
			bottom -= 36.0 + clampf(vp.y * 0.12, 220.0, 420.0)
	_br_box.offset_top = bottom - h
	_br_box.offset_bottom = bottom
	if _garage != null:
		_refresh_menu_step()
