class_name FeedbackPage
extends CanvasLayer

## Dev mode: a small button on every screen opens a page for notes while playing. Each note remembers where it was written
## (track, position, car, build), so the spot can be found again. Notes stay on the device until they are copied or shared.
## Switched on and off with the code DEV. While it is on, every finish is written down with its time and the goals,
## and F9 or a button saves notes and runs as one text file.

const PATH := "user://feedback.json"
const TEXT_PATH := "user://feedback.txt" # the same as readable text, for the desktop
const KINDS: Array[String] = ["FEHLER", "GRAFIK", "STRECKE", "FAHRGEFÜHL", "ZU SCHWER", "ZU LEICHT", "SOUND", "MENÜ", "IDEE", "GEFÄLLT MIR"]
const ON := Color("#9A6A14")
const OFF := Color(0.18, 0.22, 0.28)

signal opening # before the picture freezes: a race goes into its pause page

var context: Callable # -> Dictionary with everything about the moment
var in_race: Callable # -> bool, the button moves out of the way of the menus
var more_text: Callable # -> String, goes to the end of the text
var enabled: bool = false
var notes: Array = []
var runs: Array = [] # see add_run()
var tries: Dictionary = {} # "track" and "track|car" -> starts since the dev mode came on, unfinished ones too
const MAX_RUNS := 400

var _tab: Button
var _root: ColorRect
var _box: VBoxContainer
var _where: Label
var _grid: GridContainer
var _kind_btns: Array[Button] = []
var _edit: TextEdit
var _text_btn: Button
var _save_btn: Button
var _share_btn: Button
var _clear_btn: Button
var _file_btn: Button
var _back_btn: Button
var _info: Label
var _now: Dictionary = {}
var _focus_before: Control
var _clear_armed: bool = false
var _racing: bool = false
var _js_done: JavaScriptObject # must be kept, else the browser calls into nothing
var _web: bool = OS.has_feature("web")

func setup(make_button: Callable, make_label: Callable) -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tab = make_button.call("FEEDBACK", Color(0.55, 0.16, 0.12, 0.72), BauhausPalette.CREAM, 13)
	_tab.focus_mode = Control.FOCUS_NONE
	_tab.pressed.connect(open)
	add_child(_tab)
	_root = ColorRect.new()
	_root.color = Color(0.05, 0.06, 0.08, 0.94)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(cc)
	_box = VBoxContainer.new()
	cc.add_child(_box)
	_where = make_label.call("", 15, BauhausPalette.YELLOW)
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_where)
	_grid = GridContainer.new()
	_box.add_child(_grid)
	for k: String in KINDS:
		var b: Button = make_button.call(k, OFF, BauhausPalette.CREAM, 15)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool): _paint(b, on))
		_grid.add_child(b)
		_kind_btns.append(b)
	_edit = TextEdit.new()
	_edit.placeholder_text = "Was ist dir aufgefallen?"
	_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_edit.visible = not _web # the browser has a better text field of its own, with the keyboard of the phone
	_box.add_child(_edit)
	_text_btn = make_button.call("TEXT SCHREIBEN", Color(0.20, 0.34, 0.46), BauhausPalette.CREAM, 15)
	_text_btn.visible = _web
	_text_btn.clip_text = true
	_text_btn.pressed.connect(_write_in_browser)
	_box.add_child(_text_btn)
	var row := HBoxContainer.new()
	_box.add_child(row)
	_save_btn = make_button.call("SPEICHERN", BauhausPalette.TEAL, BauhausPalette.CREAM, 16)
	_save_btn.pressed.connect(save_note)
	_back_btn = make_button.call("ZURÜCK", Color(0.22, 0.25, 0.30), BauhausPalette.CREAM, 16)
	_back_btn.pressed.connect(close)
	var row2 := HBoxContainer.new()
	_box.add_child(row2)
	_share_btn = make_button.call("", BauhausPalette.YELLOW, BauhausPalette.INK, 15)
	_share_btn.pressed.connect(share)
	_file_btn = make_button.call("ALS DATEI", BauhausPalette.YELLOW, BauhausPalette.INK, 15)
	_file_btn.pressed.connect(save_file)
	_clear_btn = make_button.call("", OFF, BauhausPalette.CREAM, 15)
	_clear_btn.pressed.connect(_on_clear)
	for b: Button in [_save_btn, _back_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	for b: Button in [_file_btn, _share_btn, _clear_btn]:
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(b)
	_info = make_label.call("", 14, BauhausPalette.CREAM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_info)
	_load()
	_tab.visible = enabled
	get_viewport().size_changed.connect(_layout)
	_layout()

func _process(_delta: float) -> void:
	if enabled and not is_open() and in_race.is_valid() and bool(in_race.call()) != _racing:
		_racing = not _racing
		_layout()

## Asked at the start of the game, before this page exists.
static func is_on() -> bool:
	return bool(_read().get("on", false))

static func _read() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	return d if d is Dictionary else {}

## The light is green. Only kept in memory until the finish, writing now could make the start stutter.
func count_start(track: String, car: String) -> void:
	if enabled:
		for k: String in [track, track + "|" + car]:
			tries[k] = int(tries.get(k, 0)) + 1

func add_run(run: Dictionary) -> void:
	if not enabled:
		return
	run["at"] = Time.get_datetime_string_from_system(false, true)
	run["try_track"] = int(tries.get(run["track"], 1))
	run["try_car"] = int(tries.get("%s|%s" % [run["track"], run["car"]], 1))
	runs.append(run)
	if runs.size() > MAX_RUNS:
		runs = runs.slice(-MAX_RUNS)
	_store()

func is_open() -> bool:
	return _root.visible

## The code DEV: switches the button on or off.
func toggle() -> bool:
	enabled = not enabled
	_tab.visible = enabled
	_store()
	return enabled

func open() -> void:
	if not enabled or is_open():
		return
	_now = context.call() # before the pause changes anything
	_focus_before = get_viewport().gui_get_focus_owner()
	opening.emit()
	get_tree().paused = true
	_root.visible = true
	_tab.visible = false
	_edit.text = ""
	for b: Button in _kind_btns:
		b.button_pressed = false
	_where.text = where(_now)
	_say("")
	_refresh()
	_kind_btns[0].grab_focus()

func close() -> void:
	_close_browser()
	_root.visible = false
	_tab.visible = enabled
	get_tree().paused = false
	if _focus_before != null and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()

func save_note() -> void:
	var kinds: Array = _kind_btns.filter(func(b: Button) -> bool: return b.button_pressed).map(func(b: Button) -> String: return b.text)
	var text := _edit.text.strip_edges()
	if kinds.is_empty() and text.is_empty():
		_say("Wähle mindestens ein Thema oder schreibe etwas.")
		return
	var note := _now.duplicate()
	note["kinds"] = kinds
	note["text"] = text
	note["at"] = Time.get_datetime_string_from_system(false, true)
	notes.append(note)
	_store()
	close()

## "nordic_valley, 312 m (43 %)"
static func where(c: Dictionary) -> String:
	var out: String = str(c.get("page", ""))
	if c.has("track"):
		out += "  ·  %s, %d m (%d %%)" % [c["track"], int(c["s"]), int(c["percent"])]
	return out + "  ·  %s, Klasse %s" % [c.get("car", "?"), c.get("class", "?")]

func as_text() -> String:
	var out := "TURBO GRAVEL FEEDBACK: %d Notizen, %d Fahrten, gespeichert %s\n" % [notes.size(), runs.size(), Time.get_datetime_string_from_system(false, true)]
	if not notes.is_empty():
		out += "\nNOTIZEN\n"
	for i in range(notes.size()):
		var n: Dictionary = notes[i]
		out += "\n%d. [%s] %s\n   %s\n" % [i + 1, ", ".join(PackedStringArray(n["kinds"])), str(n["text"]).replace("\n", " / "), where(n)]
		var rest := PackedStringArray()
		for k: String in n:
			if not k in ["kinds", "text", "page", "track", "s", "percent", "car", "class"]:
				rest.append("%s=%s" % [k, n[k]])
		out += "   " + " ".join(rest) + "\n"
	if not runs.is_empty():
		out += "\nFAHRTEN\n"
		for i in range(runs.size()):
			out += "%d. %s\n" % [i + 1, run_text(runs[i])]
	return out + (str(more_text.call()) if more_text.is_valid() else "")

## "Hügelland (huegelland)  Klasse B, valenza_hf  33.80 s  Gold 37.0 s: 3.20 s schneller  GOLD  Versuch 1 ..."
static func run_text(r: Dictionary) -> String:
	var out := "%s (%s)  Klasse %s, %s  %.2f s" % [r["name"], r["track"], r["class"], r["car"], float(r["time"])]
	var goals: Array = r["goals"]
	if goals.size() == 3:
		var gap: float = float(r["time"]) - float(goals[2])
		out += "  Gold %.1f s: %.2f s %s (%+.1f %%)" % [float(goals[2]), absf(gap), "langsamer" if gap > 0.0 else "schneller", 100.0 * gap / float(goals[2])]
	if int(r["place"]) > 0:
		out += "  Platz %d" % int(r["place"])
	out += "  %s  Versuch %d auf der Strecke, %d mit diesem Auto" % [RallyProgress.MEDAL_NAMES[int(r["medal"])] if int(r["medal"]) > 0 else "ohne Medaille", int(r["try_track"]), int(r["try_car"])]
	if int(r["stage"]) > 0:
		out += "  Meisterschaft, Etappe %d" % int(r["stage"])
	return out + "\n   splits=%s assist=%s touch=%s weather=%s tod=%s fps=%s gfx=%s build=%s at=%s" % [r["splits"], r["assist"], r.get("touch"), r.get("weather"), r.get("tod"), r.get("fps"), r.get("gfx"), r.get("build"), r["at"]]

func _has_something() -> bool:
	return not notes.is_empty() or not runs.is_empty() or (more_text.is_valid() and str(more_text.call()) != "")

## Everything as one text file: a download in the browser, on the desktop it goes to the downloads folder.
func save_file() -> void:
	if not _has_something():
		_say("Noch nichts gespeichert. Fahre eine Strecke bis ins Ziel oder schreibe eine Notiz.")
		return
	var file := "turbo-gravel-feedback-%s.txt" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var bytes := ("\uFEFF" + as_text()).to_utf8_buffer() # the mark at the start keeps umlauts right in simple editors
	if _web:
		JavaScriptBridge.download_buffer(bytes, file, "text/plain")
		_report("Datei gespeichert: %s. Hänge sie im Chat mit Claude an." % file)
		return
	for dir: String in [OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_user_data_dir()]:
		var f := FileAccess.open(dir.path_join(file), FileAccess.WRITE) if dir != "" else null
		if f != null:
			f.store_buffer(bytes)
			f.close()
			_report("Datei gespeichert: " + dir.path_join(file))
			return
	_report("Die Datei ließ sich nicht speichern.")

## On the page if it is open, otherwise for a moment on the button: F9 works everywhere.
func _report(text: String) -> void:
	_say(text)
	if not is_open():
		_tab.text = "GESPEICHERT" if text.begins_with("Datei gespeichert") else "FEHLER"
		get_tree().create_timer(1.6, true).timeout.connect(func(): _tab.text = "FEEDBACK")

func share() -> void:
	if not _has_something():
		_say("Noch nichts gespeichert. Fahre eine Strecke bis ins Ziel oder schreibe eine Notiz.")
		return
	if _web: # copying needs a real tap on a button of the page
		_browser_sheet(as_text(), true)
		return
	DisplayServer.clipboard_set(as_text())
	_say("Kopiert. Füge den Text in den Chat mit Claude ein.")

func _on_clear() -> void:
	if notes.is_empty() and runs.is_empty():
		return
	if not _clear_armed:
		_clear_armed = true
		_clear_btn.text = "WIRKLICH?"
		return
	notes.clear()
	runs.clear() # the tries go on counting, a second drive does not become a first one
	_store()
	_refresh()
	_say("Alle Notizen und Fahrten gelöscht.")

func _write_in_browser() -> void:
	_browser_sheet(_edit.text, false)

## A text field of the web page above the game. Writing: the text comes back. Sharing: buttons to copy or send it.
func _browser_sheet(text: String, sharing: bool) -> void:
	_js_done = JavaScriptBridge.create_callback(_on_browser_text)
	JavaScriptBridge.get_interface("window").tgFeedbackDone = _js_done
	JavaScriptBridge.eval("""(function(text, sharing) {
		const old = document.getElementById('tg-feedback'); if (old) old.remove();
		const el = (tag, css, parent, label) => { const e = document.createElement(tag); e.style.cssText = css; if (label) e.textContent = label; parent.appendChild(e); return e; };
		const host = document.fullscreenElement && document.fullscreenElement.tagName !== 'CANVAS' ? document.fullscreenElement : document.body;
		const root = el('div', 'position:fixed;inset:0;z-index:9999;background:#0d1016;display:flex;flex-direction:column;gap:10px;padding:max(14px,env(safe-area-inset-top)) max(14px,env(safe-area-inset-right)) max(14px,env(safe-area-inset-bottom)) max(14px,env(safe-area-inset-left));box-sizing:border-box;font:16px sans-serif;touch-action:auto', host);
		root.id = 'tg-feedback';
		const row = el('div', 'display:flex;gap:10px;flex:none', root);
		const area = el('textarea', 'flex:0 1 260px;min-height:60px;width:100%;box-sizing:border-box;font:16px sans-serif;padding:12px;border-radius:8px;border:1px solid #556;background:#1a2029;color:#f4ead5;user-select:text;-webkit-user-select:text;touch-action:auto', root);
		area.value = text; area.readOnly = sharing; area.placeholder = 'Was ist dir aufgefallen?';
		if (sharing) area.style.flex = '1 1 auto';
		const button = (label, col, fn) => { const b = el('button', 'flex:1;padding:14px 6px;border:0;border-radius:8px;font:bold 15px sans-serif;color:#fff;background:' + col, row, label); b.onclick = () => fn(b); return b; };
		const done = ok => { const v = area.value; root.remove(); const c = document.querySelector('canvas'); if (c) c.focus(); window.tgFeedbackDone(ok && !sharing ? 1 : 0, v); };
		if (sharing) {
			button('KOPIEREN', '#b07a18', async b => { let ok = false; try { await navigator.clipboard.writeText(text); ok = true; } catch (e) { area.focus(); area.select(); area.setSelectionRange(0, text.length); ok = document.execCommand('copy'); } b.textContent = ok ? 'KOPIERT' : 'BITTE MARKIEREN'; });
			if (navigator.share) button('TEILEN', '#2f5f86', () => navigator.share({ text: text }).catch(() => {}));
		} else button('FERTIG', '#2b6b57', () => done(true));
		button(sharing ? 'ZURÜCK' : 'ABBRECHEN', '#39414d', () => done(false));
		for (const t of ['keydown', 'keyup', 'keypress', 'touchstart', 'touchmove', 'touchend', 'pointerdown', 'pointerup', 'mousedown', 'mouseup', 'wheel']) root.addEventListener(t, e => e.stopPropagation());
		if (!sharing) area.focus();
	})(""" + JSON.stringify(text) + (", true)" if sharing else ", false)"), true)

func _on_browser_text(args: Array) -> void:
	if args.size() > 1 and int(args[0]) == 1:
		_edit.text = str(args[1])
	_refresh()

func _close_browser() -> void:
	if _web:
		JavaScriptBridge.eval("(function(){const e=document.getElementById('tg-feedback');if(e)e.remove()})()", true)

func _say(text: String) -> void:
	_info.text = text if text != "" else "%d Notizen und %d Fahrten gespeichert. ALS DATEI (F9) oder KOPIEREN gibt dir alles für den Chat mit Claude." % [notes.size(), runs.size()]

func _refresh() -> void:
	_clear_armed = false
	_share_btn.text = "KOPIEREN"
	_clear_btn.text = "LÖSCHEN"
	_text_btn.text = "TEXT SCHREIBEN" if _edit.text.strip_edges() == "" else _edit.text.replace("\n", " ")

func _paint(b: Button, on: bool) -> void:
	for s: String in ["normal", "pressed", "hover", "hover_pressed"]:
		b.add_theme_stylebox_override(s, BauhausPalette.make_stylebox(ON if on else OFF, Color(1, 1, 1, 0.42 if on else 0.18), 1, Vector2(0, 4), 6))

func _load() -> void:
	var d := _read()
	enabled = bool(d.get("on", false))
	notes = d.get("notes", [])
	runs = d.get("runs", [])
	tries = d.get("tries", {})

func _store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({ "on": enabled, "notes": notes, "runs": runs, "tries": tries }))
	if not _web:
		f = FileAccess.open(TEXT_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(as_text())

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F8:
			if is_open():
				close()
			else:
				open()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F9:
			save_file()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and is_open():
			close()
			get_viewport().set_input_as_handled()
	elif is_open() and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		close()
		get_viewport().set_input_as_handled()

## u: size of one point on the screen, a finger needs about 44 of them.
func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var win: Vector2 = Vector2(get_window().size)
	var port: bool = vp.y > vp.x
	var short_css: float = minf(win.x, win.y) / (maxf(DisplayServer.screen_get_scale(), 1.0) if _web else 1.0)
	var u: float = clampf(minf(vp.x, vp.y) / clampf(short_css, 300.0, 620.0), 1.0, 4.0)
	_tab.add_theme_font_size_override("font_size", int((11.0 if _racing else 9.0) * u))
	_tab.custom_minimum_size = (Vector2(78.0, 30.0) if _racing else Vector2(62.0, 22.0)) * u
	_tab.size = _tab.custom_minimum_size
	_tab.position = Vector2(vp.x - _tab.size.x - 8.0 * u, vp.y * (0.30 if port else 0.34)) if _racing else Vector2((vp.x - _tab.size.x) * 0.5, 2.0 * u)
	var wide: float = minf(vp.x - 28.0 * u, (360.0 if port else 620.0) * u)
	var h: float = minf(42.0 * u, vp.y * 0.105)
	_box.custom_minimum_size.x = wide
	_box.add_theme_constant_override("separation", int(7.0 * u))
	_grid.columns = 2 if port else 5
	for g: String in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(g, int(6.0 * u))
	for b: Button in _kind_btns + ([_text_btn, _save_btn, _file_btn, _share_btn, _clear_btn, _back_btn] as Array[Button]):
		b.custom_minimum_size = Vector2(0.0, h)
		b.add_theme_font_size_override("font_size", int(13.0 * u))
	_edit.custom_minimum_size = Vector2(0.0, h * 1.8)
	_edit.add_theme_font_size_override("font_size", int(14.0 * u))
	_where.add_theme_font_size_override("font_size", int(12.0 * u))
	_info.add_theme_font_size_override("font_size", int(12.0 * u))
