class_name TitleCards
extends Control

## Two things in the style of the old home computers: the title card when a country is driven for the first time,
## and the small "MUSIK" banner when another tune begins. Both are drawn by hand over the HUD.

const REVEAL_TIME := 4.6
const BANNER_TIME := 4.8
const LANDS := {
	"sonnenwald": ["Rote Häuser, tiefe Wälder und Elche auf der Strecke", ["#1F5FA8", "#F7CB2D", "#1F5FA8"]],
	"regenwald": ["Regen, Schlamm und Schafe zwischen Steinmauern", ["#E8ECE8", "#D33A35", "#2F8F55"]],
	"wueste": ["Staub, Dünen und Lehmburgen unter heißer Sonne", ["#C8313A", "#2C8A57", "#C8313A"]],
	"schneenacht": ["Eis, Fjorde und lange Nächte", ["#CF3540", "#F2F2F2", "#24468A"]],
	"lissabon": ["Steile Gassen, gelbe Trams und der Tejo", ["#1F7A4D", "#F2C230", "#C8313A"]],
}

var touch: bool = false
var in_menu: bool = true
var tune_top: float = 0.0 # below the height profile of a hill climb, 0 = there is none
var _land: String = ""
var _name: String = ""
var _t: float = -1.0 # s since the card began, < 0: no card
var _tune: String = ""
var _tune_t: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func _scale() -> float:
	return 2.0 if size.y > size.x else (1.3 if touch else 1.0)

## The race owns the clock, so that the card stands still in the pause menu.
func show_land(biome: String, t: float) -> void:
	_land = biome
	_name = ScenarioCatalog.get_by_id(biome).display_name.to_upper()
	_t = t
	queue_redraw()

## Draws the card once behind the loading screen: big letters take the web browser a moment the first time.
func warm_up(biome: String) -> void:
	show_land(biome, 2.5)

func hide_land() -> void:
	if _t >= 0.0:
		_t = -1.0
		queue_redraw()

func now_playing(title: String) -> void:
	_tune = title
	_tune_t = 0.0
	set_process(title != "")
	queue_redraw()

func _process(delta: float) -> void:
	if _t >= 0.0:
		return # one after the other
	_tune_t += delta
	if _tune_t > BANNER_TIME:
		_tune = ""
		set_process(false)
	queue_redraw()

static func ease_out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)

func _draw() -> void:
	if _t >= 0.0:
		_draw_land()
	elif _tune != "":
		_draw_tune()

func _draw_land() -> void:
	var font := get_theme_default_font()
	var k := _scale()
	var leave: float = clampf((REVEAL_TIME - _t) / 0.45, 0.0, 1.0)
	var bar: float = size.y * (0.10 if size.y > size.x else 0.13) * ease_out(_t / 0.5) * ease_out(leave)
	draw_rect(Rect2(0, 0, size.x, bar), Color(0.03, 0.035, 0.05))
	draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0.03, 0.035, 0.05))
	if _t < 0.35: # out of the dark
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.05, 1.0 - _t / 0.35))
	var mid: float = size.y * (0.36 if size.y > size.x else 0.47)
	var cols: Array[Color] = []
	for c: String in LANDS[_land][1]:
		cols.append(Color(c))
	draw_title(self, font, { "head": "NEUE STADT" if _land == "lissabon" else "NEUES LAND", "name": _name, "say": str(LANDS[_land][0]), "cols": cols }, _t - 0.35, mid, 150.0 * k, k, leave)

## The title itself: small line above, letters that drop in one after the other, three stripes, a sentence below.
## t: seconds since the first letter, mid: base line of the letters. Also used for new cars.
static func draw_title(ci: Control, font: Font, card: Dictionary, t: float, mid: float, letter: float, k: float, leave: float) -> void:
	var title: String = card["name"]
	var wide: float = ci.size.x
	var fs: int = int(letter)
	var full: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	fs = int(float(fs) * minf(1.0, wide * 0.84 / full))
	full = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# A dark band keeps the letters readable on sand and snow
	var band: float = float(fs) * 1.05 + 92.0 * k
	ci.draw_rect(Rect2(0, mid - float(fs) * 0.86 - 26.0 * k, wide, band * ease_out((t + 0.35) / 0.4)), Color(0.05, 0.06, 0.09, 0.62 * leave))
	# The letters drop in one after the other, bright at first
	var x: float = (wide - full) * 0.5
	for i in range(title.length()):
		var u: float = clampf((t - 0.075 * float(i)) / 0.42, 0.0, 1.0)
		if u > 0.0:
			var pos := Vector2(x, mid - (1.0 - ease_out(u)) * 70.0 * k + 4.0 * k * sin((t + 0.35) * 5.0 - float(i) * 0.6) * u)
			ci.draw_string(font, pos + Vector2(5, 6) * k, title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.55 * u * leave))
			ci.draw_string(font, pos, title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BauhausPalette.YELLOW.lerp(BauhausPalette.CREAM, u), u * leave))
		x += font.get_string_size(title.substr(0, i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - font.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# Three stripes in the colors of the country or the car, like raster bars
	var cols: Array[Color] = card["cols"]
	for i in range(3):
		var w: float = full * ease_out((t - 0.4 - 0.12 * float(i)) / 0.6)
		var y: float = mid + (18.0 + 8.0 * float(i)) * k
		var from: float = (wide - full) * 0.5 if i % 2 == 0 else (wide + full) * 0.5 - w
		ci.draw_rect(Rect2(from, y, w, 6.0 * k), Color(cols[i], leave))
		ci.draw_rect(Rect2(from, y + 1.0 * k, w, 2.0 * k), Color(cols[i].lightened(0.45), leave))
	_centered(ci, font, card["head"], mid - float(fs) * 0.86, int(22.0 * k), Color(BauhausPalette.YELLOW, clampf((t + 0.35) / 0.4, 0.0, 1.0) * leave))
	_centered(ci, font, card["say"], mid + 72.0 * k, int(22.0 * k), Color(BauhausPalette.CREAM, clampf((t - 1.15) / 0.5, 0.0, 1.0) * leave))

static func _centered(ci: Control, font: Font, text: String, y: float, fs: int, col: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	fs = int(float(fs) * minf(1.0, ci.size.x * 0.92 / w))
	w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, Vector2((ci.size.x - w) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_tune() -> void:
	var font := get_theme_default_font()
	var k := _scale()
	var big: int = int(22.0 * k)
	var small: int = int(12.0 * k)
	var w: float = maxf(font.get_string_size(_tune, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x, font.get_string_size("MUSIK", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x) + 66.0 * k
	var h: float = 56.0 * k
	var show: float = ease_out(_tune_t / 0.45) * ease_out((BANNER_TIME - _tune_t) / 0.35)
	# Race: from the left edge, below the checkpoints. Menu: from above, between title and buttons
	var at := Vector2(lerpf(-w - 8.0, 16.0, show), maxf((80.0 if touch else 92.0) * k, tune_top))
	if in_menu:
		at = Vector2((size.x - w) * 0.5, lerpf(-h - 8.0, 14.0, show))
	draw_style_box(BauhausPalette.make_stylebox(Color(0.07, 0.085, 0.12, 0.90), BauhausPalette.YELLOW, 2, Vector2.ZERO, 6), Rect2(at, Vector2(w, h)))
	for i in range(4): # dancing level meter in steps, like 8 bit
		var level: int = 1 + int(absf(sin(_tune_t * (5.3 + 1.7 * float(i)) + float(i) * 1.9)) * 4.99)
		for s in range(level):
			draw_rect(Rect2(at + Vector2(14.0 + 8.0 * float(i), 40.0 - 6.5 * float(s)) * k, Vector2(6.0, 4.5) * k), BauhausPalette.RED if s == 4 else (BauhausPalette.YELLOW if s == 3 else BauhausPalette.TEAL))
	draw_string(font, at + Vector2(54.0, 19.0) * k, "MUSIK", HORIZONTAL_ALIGNMENT_LEFT, -1, small, BauhausPalette.YELLOW)
	draw_string(font, at + Vector2(54.0, 43.0) * k, _tune, HORIZONTAL_ALIGNMENT_LEFT, -1, big, BauhausPalette.CREAM)
