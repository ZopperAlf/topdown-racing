class_name TestGround
extends RefCounted

## Proving ground for the workshop: one long road made of areas. Lanes on the start square lead into them (the game
## puts the car there), the end of every area leads back to the start. Pays nothing and keeps no times.

const ID := "test_ground"
const START := 0
const GATE_AT := 112.0 # m, end of the lanes on the start square
const LANES_HALF := 13.2 # m, half width of the square
const COLORS: Array[Color] = [Color("#D9422C"), Color("#E09F26"), Color("#38A882"), Color("#4A85B5")]

## name: on the lane and in the race display; path, surf and the spots are given in metres from the start of the area
const AREAS: Array[Dictionary] = [
	{ "name": "START", "path": [["S", 150]], "surf": [[0, "A"]] },
	{ "name": "SPEED", "path": [["S", 430], ["R", 24, 320], ["S", 200], ["L", 24, 320], ["S", 300]], "surf": [] },
	{
		"name": "DRIFT",
		"path": [["S", 70], ["R", 180, 60], ["S", 45], ["L", 70, 60], ["R", 140, 60], ["L", 140, 60], ["R", 140, 60], ["L", 70, 60], ["S", 45], ["L", 180, 75], ["S", 30]],
		"surf": [[0, "K"], [590, "A"]],
	},
	{
		"name": "BELÄGE",
		"path": [["S", 20], ["R", 35, 45], ["S", 50], ["L", 70, 45], ["S", 50], ["R", 70, 45], ["S", 50], ["L", 70, 45], ["S", 50], ["R", 70, 45], ["S", 50], ["L", 70, 45], ["S", 50], ["R", 70, 45], ["S", 50], ["L", 70, 45], ["S", 50], ["R", 35, 45], ["S", 30]],
		"surf": [[0, "K"], [115, "E"], [220, "S"], [325, "M"], [430, "W"], [535, "N"], [640, "I"], [745, "A"]], "boards": true,
	},
	{
		"name": "WASSER", "path": [["S", 20], ["R", 180, 60], ["S", 560]], "surf": [[0, "K"]],
		"puddles": [[225, -2.4], [240, 2.2], [255, -0.6]], "ditches": [300, 335],
		"soft": [[375, 6, 2.0], [400, 10, -2.0], [425, 11, 2.0], [450, 8, -2.0]], # mud hole, sand drift, snow drift, ice plate
		"crests": [[520, 1.6], [590, 2.0], [660, 2.4]],
	},
]

static var _spec: Dictionary = {}

static func _length(path: Array) -> float:
	return path.reduce(func(sum: float, m: Array) -> float: return sum + (float(m[1]) if str(m[0]) == "S" else deg_to_rad(float(m[1])) * float(m[2])), 0.0)

static func spec() -> Dictionary:
	if not _spec.is_empty():
		return _spec
	var out := {
		"id": ID, "name": "Teststrecke", "kind": "test", "biome": "sonnenwald", "difficulty": "LEICHT", "time": "day", "weather": "clear",
		"path": [], "h": [[0, 0], [1, 0]], "max_slope": 0.2, "streams": [], "boulders": 0, "props": 0, "patches": 0,
		"surf": [], "crests": [], "puddles": 8, "puddle_at": [], "ditches": [], "soft": [], "areas": [], "boards": [],
	}
	var total := 0.0
	for a: Dictionary in AREAS:
		total += _length(a["path"])
	var at := 0.0
	for a: Dictionary in AREAS:
		var place := func(m: float) -> float: return (at + m) / total
		(out["path"] as Array).append_array(a["path"])
		for e: Array in a["surf"]:
			out["surf"].append([place.call(float(e[0])), e[1]])
			if a.has("boards"):
				out["boards"].append([place.call(float(e[0]) + 6.0), e[1]])
		for e: Array in a.get("crests", []):
			out["crests"].append([place.call(float(e[0])), e[1]])
		for e: Array in a.get("puddles", []):
			out["puddle_at"].append([place.call(float(e[0])), e[1]])
		for m: float in a.get("ditches", []):
			out["ditches"].append(place.call(m))
		for e: Array in a.get("soft", []):
			out["soft"].append([place.call(float(e[0])), e[1], e[2]])
		out["areas"].append([place.call(0.0), place.call(_length(a["path"]))])
		at += _length(a["path"])
	_spec = out
	return out

## Where an area begins and ends on the road (m).
static func span(area: int, track: TrackBuilder) -> Vector2:
	var e: Array = spec()["areas"][area]
	return Vector2(float(e[0]), float(e[1])) * track.total_length

static func lane_width() -> float:
	return 2.0 * LANES_HALF / float(AREAS.size() - 1)

## Area behind the lane of the start square.
static func area_at(lateral: float) -> int:
	return clampi(int(floorf((lateral + LANES_HALF) / lane_width())) + 1, 1, AREAS.size() - 1)

## Paint and names on the lanes, name boards beside the surfaces.
static func decorate(track: TrackBuilder) -> void:
	var w: float = lane_width()
	for i in range(1, AREAS.size()):
		var col: Color = COLORS[i - 1]
		var left: float = -LANES_HALF + w * float(i - 1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s: float in [52.0, 60.0, 68.0, 76.0, 84.0, 92.0]: # both edges of the lane
			for lat: float in [left + 0.15, left + w - 0.45]:
				track._add_road_quad(st, s, s + 8.0, lat, lat + 0.3, TrackBuilder.ROAD_Y + 0.05)
		track._add_road_quad(st, GATE_AT - 12.0, GATE_AT, left + 0.15, left + w - 0.15, TrackBuilder.ROAD_Y + 0.05)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = BauhausPalette.make_matte(col, 0.7, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mi)
		_floor_text(track, AREAS[i]["name"], GATE_AT - 6.0, left + w * 0.5, BauhausPalette.INK)
		_floor_text(track, AREAS[i]["name"], 72.0, left + w * 0.5, col.lightened(0.35))
	for b: Array in spec()["boards"]:
		var sp := track.sample_at_s(float(b[0]) * track.total_length)
		var off: float = float(sp["hw"]) + TrackBuilder.SHOULDER + 2.4
		if track.is_open_near(float(b[0]) * track.total_length, -1.0, 6.0):
			off += TrackBuilder.RUN_OFF
		var surface: SurfaceTuning = SurfaceCatalog.get_surface(TrackBuilder.SURFACE_CODES[b[1]])
		track.add_sign_board((sp["pos"] as Vector3) - (sp["normal"] as Vector3) * off, sp["tan"], surface.display_name)

static func _floor_text(track: TrackBuilder, text: String, s: float, lat: float, col: Color) -> void:
	var sp := track.sample_at_s(s)
	var t: Vector3 = sp["tan"]
	var l := Label3D.new()
	l.text = text
	l.font_size = 160
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = 0.0100
	l.position = (sp["pos"] as Vector3) + (sp["normal"] as Vector3) * lat + Vector3(0, TrackBuilder.ROAD_Y + 0.12, 0)
	l.rotation = Vector3(-PI * 0.5, atan2(-t.x, -t.z), 0.0)
	track.add_child(l)
