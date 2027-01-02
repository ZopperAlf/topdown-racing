class_name Jukebox
extends Node

## The tunes that come with every unlocked mode and landscape. Each is a file of its own beside the game
## (export/web/music) and is fetched when it is first played, then kept on the device.

signal chosen_changed
signal arrived(id: String, ok: bool) # a download has ended

const MIX := "mix"
const STANDARD := "standard"
const FOLDER := "res://assets/music/extra/"
const STORE := "user://music/"
const VERSION := 1 # raise it when the files change
const PATIENCE := 8.0 # seconds the race waits for a download before the standard tune takes over

var open: Array[String] = [] # unlocked tunes
var choice: String = MIX
var current: String = "" # tune of this race, empty = standard
var preview: String = "" # heard in the menu right after unlocking or choosing
var _fresh: Array[String] = [] # just unlocked, played first
var _streams: Dictionary = {}
var _requests: Dictionary = {}
var _failed: Dictionary = {}
var _asked: Dictionary = {}

static func parse(data: PackedByteArray) -> AudioStreamWAV:
	if data.size() < 16 or data.slice(0, 4).get_string_from_ascii() != "qoaf":
		return null
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_QOA
	s.stereo = true
	s.mix_rate = 22050
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = (data[4] << 24) | (data[5] << 16) | (data[6] << 8) | data[7] # samples, from the header
	return s

func options() -> Array[String]:
	var out: Array[String] = [MIX, STANDARD]
	out.append_array(open)
	return out

func label() -> String:
	return "STÜCK: " + ({ MIX: "MIX", STANDARD: "STANDARD" }.get(choice, Career.TUNES.get(choice, "MIX")) as String)

func set_open(ids: Array[String]) -> void:
	open = ids
	if not options().has(choice):
		choice = MIX
	chosen_changed.emit()

func unlocked(id: String) -> void:
	if id != "":
		_fresh.append(id)
		preview = id
		fetch(id)

## The menu page was closed. A tune that has just been unlocked plays on until the next race, which starts with it.
func end_preview() -> void:
	if not _fresh.has(preview):
		preview = ""

## Next entry of the list; in a race it is heard at once, in the menu as a preview.
func step(in_menu: bool) -> void:
	var all := options()
	choice = all[(all.find(choice) + 1) % all.size()]
	if open.has(choice):
		current = choice
		fetch(choice)
	elif choice == STANDARD:
		current = ""
	preview = choice if in_menu and open.has(choice) else ""
	chosen_changed.emit()

## Called for every new race. The mix never plays the same tune twice in a row.
func pick() -> void:
	if choice == STANDARD or open.is_empty():
		current = ""
	elif not _fresh.is_empty():
		current = _fresh.pop_back() # the newest one, it is playing already
	elif choice != MIX:
		current = choice
	else:
		var pool: Array[String] = [""]
		pool.append_array(open)
		pool.erase(current)
		current = pool.pick_random()
	if current != "":
		fetch(current)
		if choice == MIX and _streams.is_empty(): # first race after the start: nobody waits for a download, the next race has it
			current = ""

## The stream, or null while it is on its way.
func stream(id: String) -> AudioStreamWAV:
	return _streams.get(id)

## False as long as waiting for the tune makes sense.
func gave_up(id: String) -> bool:
	return _failed.has(id) or Time.get_ticks_msec() - int(_asked.get(id, 0)) > int(PATIENCE * 1000.0)

func fetch(id: String) -> void:
	_asked[id] = Time.get_ticks_msec()
	if _streams.has(id) or _requests.has(id):
		return
	_failed.erase(id)
	for path: String in [FOLDER + id + ".qoa", _stored(id)]:
		if FileAccess.file_exists(path):
			var s := parse(FileAccess.get_file_as_bytes(path))
			if s != null:
				_streams[id] = s
				return
	if not OS.has_feature("web"):
		_failed[id] = true
		return
	var base: String = str(JavaScriptBridge.eval("new URL('music/', document.baseURI).href", true))
	var req := HTTPRequest.new()
	req.accept_gzip = false # the browser already unpacks what GitHub sends compressed, a second time fails
	add_child(req)
	_requests[id] = req
	req.request_completed.connect(_on_loaded.bind(id))
	if req.request("%s%s.qoa?v=%d" % [base, id, VERSION]) != OK:
		_on_loaded(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), id)

func _on_loaded(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, id: String) -> void:
	(_requests[id] as Node).queue_free()
	_requests.erase(id)
	var s: AudioStreamWAV = parse(body) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if s == null:
		_failed[id] = true # the next race tries again
		push_warning("Musikstück %s nicht geladen: Ergebnis %d, HTTP %d, %d Bytes" % [id, result, code, body.size()])
		arrived.emit(id, false)
		return
	_streams[id] = s
	DirAccess.make_dir_recursive_absolute(STORE)
	var f := FileAccess.open(_stored(id), FileAccess.WRITE)
	if f != null:
		f.store_buffer(body)
	arrived.emit(id, true)

static func _stored(id: String) -> String:
	return "%s%s_%d.qoa" % [STORE, id, VERSION]
