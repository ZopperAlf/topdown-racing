class_name RunShare
extends Node

## Sends finished runs to the collector in server/, so that the medal times can follow what people really drive.
## Only after the player has agreed. A run has no name and no device in it. Without a connection it waits here.

const PATH := "user://turbo_gravel_share.json"
const TIMEOUT := 12.0
const MAX_WAITING := 60
const MAX_SEND := 30 # the collector takes no more at once

signal changed

static var url: String = "https://turbo-gravel.turbogravel.workers.dev/runs" # empty: nothing is collected and nobody is asked
static var _choice: int = -2 # -2 not loaded, -1 not asked yet, 0 no, 1 yes

var waiting: Array = [] # runs still to be sent
var _tries: Dictionary = {} # track -> starts on this device, a number of its own run each
var _held: Dictionary = {} # the run that made the game ask
var _asked: bool = false # once per start of the game is enough
var _http: HTTPRequest
var _sending: Array = [] # ids on their way

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	_http.request_completed.connect(_on_answer)
	add_child(_http)
	var d := _read()
	waiting = d.get("waiting", [])
	_tries = d.get("tries", {})
	if not waiting.is_empty():
		get_tree().create_timer(6.0).timeout.connect(send)

static func _read() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	d = d if d is Dictionary else {}
	_choice = int(d.get("choice", -1))
	return d

static func is_possible() -> bool:
	return url != ""

static func is_on() -> bool:
	if _choice == -2:
		_read()
	return is_possible() and _choice == 1

func should_ask() -> bool:
	return is_possible() and _choice == -1 and not _asked and not _held.is_empty()

func was_asked() -> void:
	_asked = true

func decide(yes: bool) -> void:
	_choice = int(yes)
	if yes and not _held.is_empty():
		waiting.append(_held)
	elif not yes:
		_http.cancel_request()
		_sending = []
		waiting = []
		_tries = {}
	_held = {}
	_store()
	changed.emit()
	send()

## The light is green. Only kept in memory until the finish, writing now could make the start stutter.
func count_start(track: String) -> void:
	if is_possible() and _choice != 0:
		_tries[track] = int(_tries.get(track, 0)) + 1

func add_run(run: Dictionary) -> void:
	if not is_possible() or _choice == 0:
		return
	run["id"] = Crypto.new().generate_random_bytes(16).hex_encode() # of this run alone, so that it counts once
	run["try"] = maxi(int(_tries.get(run["track"], 1)), 1)
	if _choice == -1:
		_held = run
		return
	waiting.append(run)
	waiting = waiting.slice(-MAX_WAITING)
	_store()
	send()

func send() -> void:
	if not is_on() or waiting.is_empty() or not _sending.is_empty():
		return
	var part: Array = waiting.slice(0, MAX_SEND)
	# Numbers come back from the file as floats, the collector wants whole ones
	for r: Dictionary in part:
		for k: String in ["try", "stage", "place"]:
			r[k] = int(r[k])
	# text/plain: the browser sends it at once, without asking the other side first
	if _http.request(url, ["Content-Type: text/plain"], HTTPClient.METHOD_POST, JSON.stringify({ "runs": part })) == OK:
		_sending = part.map(func(r: Dictionary) -> String: return r["id"])

func _on_answer(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var ids := _sending
	_sending = []
	# Stored, or refused for good: both are done. Anything else is tried again after the next finish.
	if result != HTTPRequest.RESULT_SUCCESS or not (code == 200 or code == 400 or code == 413):
		return
	waiting = waiting.filter(func(r: Dictionary) -> bool: return not r["id"] in ids)
	_store()
	send()

func _store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({ "choice": _choice, "waiting": waiting, "tries": _tries }))
