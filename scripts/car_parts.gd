class_name CarParts
extends RefCounted

## Everything the workshop sells. Looks and the horn only: no part changes how a car drives, so times stay comparable.
## A build is { slot: option id }, slots that are missing or "" are stock. Parts are bought per car, rims once for all.
## recipe() says what CarModel does to the car model: hide parts, widen or recolour them, add simple shapes.

const LIVERY_DIR := "res://assets/liveries/"
const SLOTS: Array[String] = ["paint", "front", "lamps", "hood", "roof", "skirt", "wide", "rear", "exhaust", "wing", "rims", "horn"]
const SLOT_TITLES := {
	"paint": "LACKIERUNG", "front": "STOSSSTANGE VORN", "lamps": "ZUSATZLAMPEN", "hood": "MOTORHAUBE", "roof": "DACH", "skirt": "SEITENSCHÜRZEN",
	"wide": "WIDE BODY", "rear": "STOSSSTANGE HINTEN", "exhaust": "AUSPUFF", "wing": "SPOILER", "rims": "FELGEN", "horn": "HUPE",
}
## [id, title, price]
const OPTIONS := {
	"front": [["rallye", "RALLYE-SCHÜRZE", 3], ["bar", "RAMMBÜGEL", 2]],
	"hood": [["scoop", "LUFTHUTZE", 2], ["louvres", "SCHLITZE", 2], ["carbon", "CARBON", 3]],
	"roof": [["scoop", "LUFTHUTZE", 2], ["spare", "ERSATZRAD", 3], ["rack", "DACHTRÄGER", 2]],
	"skirt": [["wide", "BREIT", 2], ["duct", "LUFTSCHACHT", 3]],
	"wide": [["wide", "WIDE BODY", 8]],
	"rear": [["diffuser", "DIFFUSOR", 3], ["open", "OHNE", 2]],
	"wing": [["none", "OHNE", 0], ["duck", "BÜRZEL", 3], ["mid", "FLÜGEL", 3], ["high", "DOPPELFLÜGEL", 3]],
	"rims": [["star", "FÜNFSTERN", 2], ["fan", "TURBOSCHEIBE", 2], ["cross", "GOLDSPEICHE", 2], ["steel", "STAHLFELGE", 2]],
	"horn": [["fanfare", "FANFARE", 2], ["truck", "LKW-HORN", 2], ["tatue", "TATÜTATA", 3], ["ente", "GUMMIENTE", 2], ["melodie", "MELODIE", 4]],
}
const PAINT_PRICE := 4
const PAINT_TITLES := { "streifen": "STREIFEN", "zielflagge": "ZIELFLAGGE", "abendrot": "ABENDROT", "werksteam": "WERKSTEAM", "zacken": "ZACKEN" }
## car: { design: [body, accent] }, the pictures come from tools/make_liveries.py
const PAINTS := {
	"firth_mk2": { "streifen": ["#f4ead2", "#e8742a"], "zielflagge": ["#1d5c3f", "#f2b632"], "abendrot": ["#1b2230", "#e8742a"], "werksteam": ["#f2b632", "#14171c"] },
	"valenza_hf": { "streifen": ["#1c2f5c", "#f4ead2"], "werksteam": ["#f4ead2", "#1d6b4f"], "zacken": ["#d9422c", "#f4ead2"], "abendrot": ["#3a1d4a", "#f0743e"] },
	"sapporo_b22": { "zacken": ["#f4ead2", "#1f4fa3"], "zielflagge": ["#14171c", "#3fb7a3"], "werksteam": ["#d9422c", "#f4ead2"], "streifen": ["#2b7f6b", "#f2b632"] },
	"alpen_4s": { "werksteam": ["#f2b632", "#1b2230"], "zacken": ["#1b2230", "#e8742a"], "streifen": ["#f4ead2", "#d9422c"], "zielflagge": ["#2a5988", "#f2b632"] },
	"monza_b4": { "abendrot": ["#14171c", "#e8742a"], "streifen": ["#1d5c8f", "#f2b632"], "zacken": ["#f4ead2", "#d9422c"], "zielflagge": ["#f2b632", "#14171c"] },
}

## Measures of the models in metres. hw: half width of the hull, nose/tail: its ends, bump: front face of the bumpers,
## bw: half width of the bumpers, hood: [z, y, z, y], roof: [z front, z rear, y, half width], deck: [y, z end, half width],
## arch: wheel centres, out: how far the wide body goes out, lou: place and width of the hood slits
const DIMS := {
	"firth_mk2": { "hw": 0.78, "nose": -1.87, "tail": 1.87, "bump": 1.99, "bw": 0.80, "hood": [-1.8, 0.83, -0.56, 0.89], "roof": [-0.30, 0.74, 1.39, 0.59], "deck": [0.83, 1.85, 0.70], "arch": [-1.18, 1.16], "out": 0.10, "lou": [0.49, 0.34], "hood_add": 0.0 },
	"valenza_hf": { "hw": 0.88, "nose": -1.86, "tail": 1.86, "bump": 1.98, "bw": 0.88, "hood": [-1.78, 0.84, -0.54, 0.91], "roof": [-0.24, 1.32, 1.42, 0.67], "deck": [0.84, 1.84, 0.78], "arch": [-1.14, 1.08], "out": 0.10, "lou": [0.60, 0.32], "hood_add": 0.05 },
	"sapporo_b22": { "hw": 0.91, "nose": -2.02, "tail": 2.02, "bump": 2.12, "bw": 0.91, "hood": [-1.95, 0.83, -0.57, 0.89], "roof": [-0.20, 0.80, 1.40, 0.65], "deck": [0.85, 1.98, 0.82], "arch": [-1.22, 1.20], "out": 0.10, "lou": [0.57, 0.36], "hood_add": 0.0 },
	"alpen_4s": { "hw": 0.96, "nose": -1.87, "tail": 1.87, "bump": 2.06, "bw": 1.03, "hood": [-1.78, 0.84, -0.50, 0.89], "roof": [-0.20, 0.80, 1.40, 0.65], "deck": [0.84, 1.84, 0.88], "arch": [-1.00, 1.00], "out": 0.08, "lou": [0.60, 0.36], "hood_add": 0.0 },
	"monza_b4": { "hw": 0.88, "nose": -1.89, "tail": 1.87, "bump": 2.00, "bw": 0.94, "hood": [-1.5, 0.66, -0.80, 0.75], "roof": [-0.18, 0.88, 1.29, 0.56], "deck": [0.70, 1.84, 0.84], "arch": [-1.14, 1.12], "out": 0.08, "lou": [0.48, 0.34], "hood_add": 0.0 },
}
## Names of the parts in the models that a slot replaces
const STOCK := {
	"firth_mk2": { "stripes": ["E_SideStripe*", "E_HoodStr*", "E_RoofStr*"], "front": ["E_BumpF"], "lamps": ["E_Spot*"], "hood": ["E_HoodSlope"], "hood_top": ["E_HoodStr*"], "roof": [], "skirt": [], "rear": ["E_BumpR"], "exhaust": ["E_Exhaust"], "wing": ["E_Ducktail"], "flares": ["E_Flare*"], "outer": ["E_Flap*"] },
	"valenza_hf": { "stripes": ["D_Stripe*", "D_RoofStripe"], "front": ["D_BumpF", "D_IntakeF"], "lamps": [], "hood": ["D_Hood", "D_Bulge"], "hood_top": ["D_HoodVent"], "roof": ["D_RoofVent"], "skirt": ["D_Skirt*"], "rear": ["D_BumpR"], "exhaust": ["D_Exh*"], "wing": ["D_RoofWing", "D_WingEnd*"], "flares": ["D_Flare*"], "outer": ["D_Flap*", "D_Skirt*"] },
	"sapporo_b22": { "stripes": ["I_SideLivery*"], "front": ["I_BumpF", "I_Mouth", "I_Fog*"], "lamps": [], "hood": ["I_Hood"], "hood_top": ["I_HoodScoop", "I_ScoopMouth", "I_HoodVent*"], "roof": ["I_RoofScoop"], "skirt": ["I_Skirt*"], "rear": ["I_BumpR"], "exhaust": ["I_CannonExh"], "wing": ["I_Wing*"], "flares": ["I_Flare*"], "outer": ["I_Flap*", "I_Skirt*"] },
	"alpen_4s": { "stripes": ["Q_Stripe*"], "front": ["Q_BumpF", "Q_Splitter", "Q_MouthF", "Q_Canard*"], "lamps": ["Q_LightBar", "Q_Pod*"], "hood": ["Q_Hood"], "hood_top": ["Q_HoodVent", "Q_NoseSlot*"], "roof": [], "skirt": ["Q_Skirt*"], "rear": ["Q_BumpR"], "exhaust": ["Q_Exh*"], "wing": ["Q_Wing*"], "flares": ["Q_Box*"], "outer": ["Q_Flap*", "Q_Skirt*", "Q_SideDuct*"] },
	"monza_b4": { "stripes": ["Hood_Stripe", "Roof_Stripe", "Side_Livery*"], "front": ["Front_Bumper", "Front_Splitter", "S4_Canard*", "S4_TowFront"], "lamps": ["LightPod_Bar", "Pod*"], "hood": ["Hood"], "hood_top": ["S4_HoodScoop", "S4_HoodVent*"], "roof": ["Roof_Vent"], "skirt": ["Skirt*"], "rear": ["Rear_Bumper", "S4_Diff*"], "exhaust": ["Exhaust*"], "wing": ["Wing_*", "S4_Upper*"], "flares": ["Fender*"], "outer": ["Mudflap*", "Skirt*", "Intake*", "S4_SidePod*"] },
}

## --- Catalog, prices, saved builds ---

## Only cars with measures can be rebuilt in the workshop.
static func can_rebuild(car: String) -> bool:
	return DIMS.has(car)

## Options of a slot for this car, stock first: [id, title, price]
static func options(car: String, slot: String) -> Array:
	var out: Array = [["", "SERIE", 0]]
	match slot:
		"paint":
			for id: String in PAINTS.get(car, {}):
				out.append([id, PAINT_TITLES[id], PAINT_PRICE])
		"lamps":
			if (STOCK[car]["lamps"] as Array).is_empty():
				out.append(["four", "VIER VORN", 2])
			else:
				out.append(["none", "OHNE", 0])
			out.append(["roof", "AUF DEM DACH", 3])
		"exhaust":
			out.append(["twin", "DOPPELROHR", 2] if _has_single_pipe(car) else ["center", "MITTE", 2])
			out.append(["side", "SEITLICH", 3])
		_:
			for o: Array in OPTIONS[slot]:
				out.append(o)
	return out

static func _has_single_pipe(car: String) -> bool:
	return car == "firth_mk2" or car == "sapporo_b22"

static func price(car: String, slot: String, id: String) -> int:
	for o: Array in options(car, slot):
		if o[0] == id:
			return int(o[2])
	return 0

static func title(car: String, slot: String, id: String) -> String:
	for o: Array in options(car, slot):
		if o[0] == id:
			return str(o[1])
	return ""

static func key(car: String, slot: String, id: String) -> String:
	return "rims/" + id if slot == "rims" else "%s/%s/%s" % [car, slot, id]

static func is_owned(car: String, slot: String, id: String, save: SaveGame) -> bool:
	return price(car, slot, id) == 0 or save.parts.has(key(car, slot, id))

## (bought, all) parts that cost something: of this car without rims, or the rims if no car is given.
static func owned_count(car: String, save: SaveGame) -> Vector2i:
	var n := Vector2i.ZERO
	for slot: String in (["rims"] if car == "" else SLOTS.filter(func(s: String) -> bool: return s != "rims")):
		for o: Array in (OPTIONS["rims"] if car == "" else options(car, slot)):
			if int(o[2]) > 0:
				n += Vector2i(1 if save.parts.has(key(car, slot, str(o[0]))) else 0, 1)
	return n

static func buy(car: String, slot: String, id: String, save: SaveGame) -> bool:
	var cost := price(car, slot, id)
	if is_owned(car, slot, id, save) or save.points < cost:
		return false
	save.points -= cost
	save.parts.append(key(car, slot, id))
	fit(car, slot, id, save)
	return true

static func fit(car: String, slot: String, id: String, save: SaveGame) -> void:
	var b: Dictionary = save.build(car)
	if id == "":
		b.erase(slot)
	else:
		b[slot] = id
	save.builds[car] = b
	save.store()

## Look for a rival: nearly always a livery, some parts, now and then a wide body.
static func random_build(car: String) -> Dictionary:
	var out: Dictionary = {}
	for slot: String in SLOTS:
		var chance: float = { "paint": 0.9, "wide": 0.3, "rims": 0.7 }.get(slot, 0.45)
		if randf() < chance:
			out[slot] = options(car, slot).slice(1).pick_random()[0]
	return out

## Body and accent colour of a car with this build.
static func colors(spec: Dictionary, build: Dictionary) -> Array[Color]:
	var p: Dictionary = PAINTS.get(str(spec.get("id", "")), {})
	var c: Array = p.get(str(build.get("paint", "")), [])
	if c.is_empty():
		return [spec.get("body", BauhausPalette.RED), spec.get("accent", BauhausPalette.CREAM)]
	return [Color(str(c[0])), Color(str(c[1]))]

static func livery(car: String, build: Dictionary) -> Texture2D:
	var id := str(build.get("paint", ""))
	return load("%s%s_%s.png" % [LIVERY_DIR, car, id]) as Texture2D if (PAINTS.get(car, {}) as Dictionary).has(id) else null

static func wheel_out(car: String, build: Dictionary) -> float:
	return float(DIMS[car]["out"]) if DIMS.has(car) and str(build.get("wide", "")) == "wide" else 0.0

## --- Shapes ---

## Box with the corners taken off. rot: degrees, mir: also on the other side of the car
static func _box(c: Vector3, s: Vector3, m: String, rot := Vector3.ZERO, mir := false) -> Dictionary:
	return { "c": c, "s": s, "m": m, "rot": rot, "mir": mir }

## Cylinder, lies along x. To point back turn it by 90 degrees around y, to stand up around z
static func _cyl(c: Vector3, r: float, l: float, m: String, rot := Vector3.ZERO, mir := false) -> Dictionary:
	return { "c": c, "r": r, "l": l, "m": m, "rot": rot, "mir": mir }

const BACK := Vector3(0, 90, 0)
const UP := Vector3(0, 0, 90)

static func recipe(car: String, build: Dictionary) -> Dictionary:
	var hide: Array = []
	var grow: Array = []
	var move: Array = []
	var carbon: Array = []
	var add: Array[Dictionary] = []
	var out := { "hide": hide, "grow": grow, "move": move, "carbon": carbon, "add": add, "out": 0.0, "outlets": [] }
	if not DIMS.has(car):
		return out
	var d: Dictionary = DIMS[car]
	var st: Dictionary = STOCK[car]
	var o := wheel_out(car, build)
	out["out"] = o
	if (PAINTS[car] as Dictionary).has(str(build.get("paint", ""))):
		hide.append_array(st["stripes"])
	_front(str(build.get("front", "")), d, st, hide, add)
	_lamps(str(build.get("lamps", "")), d, st, hide, add)
	_hood(str(build.get("hood", "")), car, d, st, hide, carbon, add)
	_roof(str(build.get("roof", "")), d, st, hide, add)
	if o > 0.0:
		grow.append_array(st["flares"])
		move.append_array(st["outer"])
	_skirt(str(build.get("skirt", "")), car, d, st, o, hide, add)
	_rear(str(build.get("rear", "")), d, st, hide, add)
	out["outlets"] = _exhaust(str(build.get("exhaust", "")), car, d, st, o, hide, add)
	_wing(str(build.get("wing", "")), car, d, st, hide, add)
	return out

static func _front(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	var z: float = -float(d["bump"])
	var w: float = d["bw"]
	if id == "rallye":
		hide.append_array(st["front"])
		add.append(_box(Vector3(0, 0.31, z + 0.13), Vector3(w * 2.0 + 0.06, 0.32, 0.34), "Body"))
		add.append(_box(Vector3(0, 0.29, z - 0.035), Vector3(0.82, 0.15, 0.04), "Dark"))
		for y: float in [0.25, 0.29, 0.33]:
			add.append(_box(Vector3(0, y, z - 0.055), Vector3(0.80, 0.012, 0.02), "Steel"))
		add.append(_cyl(Vector3(w - 0.20, 0.31, z - 0.03), 0.095, 0.05, "Dark", BACK, true))
		add.append(_cyl(Vector3(w - 0.20, 0.31, z - 0.045), 0.070, 0.05, "Amber", BACK, true))
		add.append(_box(Vector3(0, 0.135, z + 0.04), Vector3(w * 2.0 + 0.16, 0.035, 0.46), "Carbon"))
		add.append(_box(Vector3(w + 0.055, 0.22, z + 0.06), Vector3(0.03, 0.16, 0.36), "Accent", Vector3.ZERO, true))
		add.append(_box(Vector3(0.34, 0.20, z - 0.10), Vector3(0.018, 0.16, 0.018), "Steel", Vector3(-38, 0, 0), true))
	elif id == "bar":
		var f := z - 0.14
		add.append(_cyl(Vector3(0, 0.84, f + 0.03), 0.034, 0.84, "Steel"))
		add.append(_cyl(Vector3(0, 0.38, f), 0.034, 1.36, "Steel"))
		add.append(_cyl(Vector3(0.38, 0.61, f + 0.015), 0.034, 0.47, "Steel", Vector3(3, 0, 86), true))
		add.append(_cyl(Vector3(0.59, 0.53, f + 0.05), 0.026, 0.42, "Steel", Vector3(0, 18, -52), true))
		add.append(_cyl(Vector3(0.38, 0.38, f + 0.10), 0.03, 0.24, "Steel", BACK, true))
		add.append(_box(Vector3(0, 0.38, f - 0.005), Vector3(0.52, 0.13, 0.09), "Dark"))

static func _lamp(add: Array[Dictionary], x: float, y: float, z: float, r: float) -> void:
	add.append(_cyl(Vector3(x, y, z + 0.03), r, 0.10, "Dark", BACK, true))
	add.append(_cyl(Vector3(x, y, z - 0.025), r * 0.84, 0.03, "Headlight", BACK, true))

static func _lamps(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "four":
		var z: float = float(d["nose"]) - 0.12
		for x: float in [0.14, 0.42]:
			_lamp(add, x, 0.60, z, 0.115)
		add.append(_box(Vector3(0, 0.50, z + 0.07), Vector3(1.12, 0.05, 0.10), "Dark"))
	elif id == "none" or id == "roof":
		hide.append_array(st["lamps"])
	if id == "roof":
		var roof: Array = d["roof"]
		var y: float = float(roof[2])
		var zf: float = float(roof[0]) + 0.06
		add.append(_box(Vector3(0, y + 0.045, zf + 0.03), Vector3(1.04, 0.05, 0.10), "Dark"))
		for x: float in [0.13, 0.39]:
			_lamp(add, x, y + 0.14, zf, 0.105)

static func _hood_y(d: Dictionary, z: float) -> float:
	var h: Array = d["hood"]
	return lerpf(float(h[1]), float(h[3]), inverse_lerp(float(h[0]), float(h[2]), z))

static func _hood(id: String, car: String, d: Dictionary, st: Dictionary, hide: Array, carbon: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	var h: Array = d["hood"]
	var tilt: float = -rad_to_deg(atan2(float(h[3]) - float(h[1]), float(h[2]) - float(h[0])))
	var mid: float = -1.06
	if id == "scoop":
		hide.append_array(st["hood_top"])
		var y: float = _hood_y(d, mid) + float(d["hood_add"])
		var w: float = 0.84 if car == "sapporo_b22" else 0.64
		add.append(_box(Vector3(0, y + 0.065, mid), Vector3(w, 0.17, 0.66), "Body", Vector3(tilt + 5.0, 0, 0)))
		add.append(_box(Vector3(0, y + 0.085, mid - 0.335), Vector3(w - 0.12, 0.095, 0.03), "Dark", Vector3(tilt, 0, 0)))
		add.append(_box(Vector3(0, y + 0.160, mid - 0.315), Vector3(w + 0.02, 0.022, 0.07), "Accent", Vector3(tilt, 0, 0)))
	elif id == "louvres":
		if car != "valenza_hf":
			hide.append_array(st["hood_top"])
		var lx: float = float(d["lou"][0])
		var lw: float = float(d["lou"][1])
		add.append(_box(Vector3(lx, _hood_y(d, mid) + 0.004, mid), Vector3(lw + 0.04, 0.022, 0.62), "Dark", Vector3(tilt, 0, 0), true))
		for i in range(5):
			var z: float = mid - 0.24 + 0.12 * i
			add.append(_box(Vector3(lx, _hood_y(d, z) + 0.026, z), Vector3(lw, 0.014, 0.10), "Body", Vector3(tilt + 20.0, 0, 0), true))
	elif id == "carbon":
		carbon.append_array(st["hood"])
		if car == "firth_mk2":
			hide.append_array(st["hood_top"])
		for z: float in [float(h[0]) + 0.14, float(h[2]) - 0.16]:
			add.append(_cyl(Vector3(float(d["hw"]) - 0.20, _hood_y(d, z) + 0.008, z), 0.028, 0.03, "Steel", UP, true))

static func _roof(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["roof"])
	var r: Array = d["roof"]
	var y: float = float(r[2])
	var z0: float = float(r[0])
	var z1: float = float(r[1])
	if id == "scoop":
		var z := z0 + 0.42
		add.append(_box(Vector3(0, y + 0.05, z), Vector3(0.44, 0.14, 0.46), "Carbon", Vector3(6, 0, 0)))
		add.append(_box(Vector3(0, y + 0.085, z - 0.232), Vector3(0.36, 0.075, 0.03), "Dark"))
	elif id == "spare":
		var z := lerpf(z0, z1, 0.56)
		add.append(_cyl(Vector3(0, y + 0.10, z), 0.345, 0.17, "Tire", UP))
		add.append(_cyl(Vector3(0, y + 0.10, z), 0.235, 0.185, "Steel", UP))
		add.append(_cyl(Vector3(0, y + 0.11, z), 0.185, 0.18, "Dark", UP))
		add.append(_cyl(Vector3(0, y + 0.11, z), 0.07, 0.19, "Steel", UP))
		for a: float in [-45.0, 45.0]:
			add.append(_box(Vector3(0, y + 0.20, z), Vector3(0.74, 0.014, 0.045), "Red", Vector3(0, a, 0)))
	elif id == "rack":
		var hw: float = float(r[3]) - 0.07
		var a := z0 + 0.26
		var l := z1 - a
		var m := (a + z1) * 0.5
		for h: float in [0.07, 0.17]:
			add.append(_cyl(Vector3(hw, y + h, m), 0.018, l, "Steel", BACK, true))
		for i in range(5):
			add.append(_cyl(Vector3(0, y + 0.07, a + l * i / 4.0), 0.016, hw * 2.0, "Steel"))
		for z: float in [a, z1]:
			add.append(_cyl(Vector3(0, y + 0.17, z), 0.018, hw * 2.0, "Steel"))
			add.append(_cyl(Vector3(hw, y + 0.08, z), 0.022, 0.18, "Steel", UP, true))
		add.append(_box(Vector3(-0.15, y + 0.165, m), Vector3(0.52, 0.17, minf(l * 0.62, 0.56)), "Steel"))
		add.append(_box(Vector3(0.28, y + 0.185, m), Vector3(0.17, 0.21, minf(l * 0.55, 0.40)), "Red"))

static func _skirt(id: String, car: String, d: Dictionary, st: Dictionary, o: float, hide: Array, add: Array[Dictionary]) -> void:
	if id == "" and not (o > 0.0 and car == "firth_mk2"): # the only car without skirts gets some with the wide body
		return
	hide.append_array(st["skirt"])
	var x: float = float(d["hw"]) + o
	var a: float = float(d["arch"][0]) + 0.44
	var b: float = float(d["arch"][1]) - 0.44
	var m := (a + b) * 0.5
	add.append(_box(Vector3(x + 0.0 - o * 0.5, 0.25, m), Vector3(0.19 + o, 0.20, b - a), "Body", Vector3.ZERO, true))
	if id == "":
		return
	add.append(_box(Vector3(x + 0.05, 0.145, m), Vector3(0.24, 0.03, b - a + 0.04), "Carbon", Vector3.ZERO, true))
	if id == "duct":
		var low: bool = car == "monza_b4" # the side pods are above
		var y := 0.42 if low else 0.55
		var h := 0.16 if low else 0.32
		if car == "alpen_4s":
			hide.append("Q_SideDuct*")
		add.append(_box(Vector3(x + 0.03 - o * 0.5, y, b - 0.16), Vector3(0.20 + o, h, 0.42), "Body", Vector3(0, -6, 0), true))
		add.append(_box(Vector3(x + 0.055, y, b - 0.375), Vector3(0.10, h - 0.07, 0.03), "Dark", Vector3.ZERO, true))
		add.append(_box(Vector3(x + 0.05, y + h * 0.5, b - 0.16), Vector3(0.17, 0.02, 0.44), "Accent", Vector3(0, -6, 0), true))

static func _rear(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["rear"])
	var z: float = d["tail"]
	var w: float = d["bw"]
	if id == "diffuser":
		add.append(_box(Vector3(0, 0.40, z + 0.03), Vector3(w * 2.0 + 0.04, 0.20, 0.24), "Body"))
		add.append(_box(Vector3(0, 0.215, z + 0.02), Vector3(w * 2.0 - 0.10, 0.03, 0.44), "Carbon", Vector3(-14, 0, 0)))
		add.append(_box(Vector3(0, 0.30, z + 0.06), Vector3(w * 2.0 - 0.20, 0.10, 0.16), "Dark"))
		add.append(_box(Vector3(0, 0.21, z + 0.09), Vector3(0.028, 0.19, 0.36), "Carbon"))
		for x: float in [0.24, 0.66]:
			add.append(_box(Vector3(x, 0.21, z + 0.09), Vector3(0.028, 0.19, 0.36), "Carbon", Vector3.ZERO, true))
	elif id == "open":
		add.append(_box(Vector3(0, 0.36, z + 0.005), Vector3(w * 1.56, 0.18, 0.03), "Dark"))
		add.append(_cyl(Vector3(0, 0.41, z + 0.09), 0.034, w * 1.50, "Steel"))
		add.append(_cyl(Vector3(w * 0.62, 0.39, z + 0.03), 0.03, 0.14, "Steel", BACK, true))
		add.append(_cyl(Vector3(0, 0.25, z + 0.0), 0.085, 0.58, "Steel"))

## Returns the new pipe ends, or nothing if the stock exhaust stays.
static func _exhaust(id: String, car: String, d: Dictionary, st: Dictionary, o: float, hide: Array, add: Array[Dictionary]) -> Array:
	if id == "":
		return []
	hide.append_array(st["exhaust"])
	var z: float = float(d["bump"]) + 0.02
	if id == "twin" or id == "center":
		var cx: float = 0.0 if id == "center" else (-0.46 if car == "firth_mk2" else 0.46)
		var out: Array = []
		for s: float in [-0.085, 0.085]:
			add.append(_cyl(Vector3(cx + s, 0.25, z - 0.05), 0.066, 0.34, "Steel", BACK))
			add.append(_cyl(Vector3(cx + s, 0.25, z + 0.122), 0.050, 0.01, "Dark", BACK))
			out.append(Vector3(cx + s, 0.25, z + 0.10))
		return out
	var x: float = float(d["hw"]) + o + 0.17
	var zs: float = float(d["arch"][1]) - 0.66
	add.append(_cyl(Vector3(x - 0.12, 0.215, zs), 0.072, 0.40, "Steel", Vector3(0, -20, 0), true))
	add.append(_cyl(Vector3(x + 0.072, 0.215, zs + 0.070), 0.056, 0.01, "Dark", Vector3(0, -20, 0), true))
	return [Vector3(-x, 0.215, zs + 0.05), Vector3(x, 0.215, zs + 0.05)]

static func _wing(id: String, car: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["wing"])
	var y: float = float(d["deck"][0])
	var z: float = float(d["deck"][1])
	var w: float = float(d["deck"][2])
	if id == "duck":
		if car == "valenza_hf": # a hatchback carries it on the edge of the roof
			y = float(d["roof"][2]) - 0.02
			z = float(d["roof"][1]) + 0.20
			w = float(d["roof"][3])
		add.append(_box(Vector3(0, y + 0.06, z - 0.10), Vector3(w * 2.0, 0.07, 0.32), "Body", Vector3(-20, 0, 0)))
		add.append(_box(Vector3(0, y + 0.125, z + 0.045), Vector3(w * 2.0 + 0.02, 0.028, 0.06), "Accent", Vector3(-20, 0, 0)))
	elif id == "mid":
		z -= 0.02
		add.append(_box(Vector3(0, y + 0.36, z), Vector3(w * 2.0 + 0.06, 0.05, 0.36), "Body", Vector3(-9, 0, 0)))
		add.append(_box(Vector3(0, y + 0.395, z + 0.17), Vector3(w * 2.0 + 0.06, 0.05, 0.025), "Accent", Vector3(-9, 0, 0)))
		add.append(_box(Vector3(w + 0.035, y + 0.34, z), Vector3(0.03, 0.22, 0.44), "Accent", Vector3.ZERO, true))
		add.append(_box(Vector3(w * 0.55, y + 0.16, z - 0.03), Vector3(0.035, 0.40, 0.20), "Dark", Vector3(10, 0, 0), true))
	elif id == "high":
		z -= 0.02
		add.append(_box(Vector3(0, y + 0.70, z), Vector3(w * 2.0 + 0.10, 0.05, 0.40), "Accent", Vector3(-10, 0, 0)))
		add.append(_box(Vector3(0, y + 0.40, z - 0.02), Vector3(w * 2.0 + 0.10, 0.04, 0.30), "Carbon", Vector3(-7, 0, 0)))
		add.append(_box(Vector3(w + 0.055, y + 0.55, z), Vector3(0.03, 0.50, 0.50), "Body", Vector3.ZERO, true))
		add.append(_box(Vector3(w * 0.50, y + 0.32, z - 0.04), Vector3(0.035, 0.76, 0.18), "Dark", Vector3(6, 0, 0), true))

## Rims are added to both sides of the wheel: the shapes simply go through it.
static func rim_recipe(id: String) -> Dictionary:
	var add: Array[Dictionary] = []
	var out := { "hide": ["Hub", "Rim_Dish", "Spoke*"], "add": add }
	match id:
		"star":
			_rim_ring(add, "White")
			for i in range(5):
				var a: float = TAU * i / 5.0
				add.append(_box(Vector3(0, cos(a) * 0.12, sin(a) * 0.12), Vector3(0.345, 0.22, 0.072), "White", Vector3(rad_to_deg(a), 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.062, 0.37, "Dark"))
		"fan":
			add.append(_cyl(Vector3.ZERO, 0.245, 0.335, "Accent"))
			for i in range(12):
				var a: float = TAU * i / 12.0
				add.append(_box(Vector3(0, cos(a) * 0.165, sin(a) * 0.165), Vector3(0.345, 0.10, 0.024), "Dark", Vector3(rad_to_deg(a) + 24.0, 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.075, 0.36, "Steel"))
		"cross":
			_rim_ring(add, "Gold")
			for i in range(10):
				var a: float = TAU * i / 10.0
				for s: float in [-12.0, 12.0]:
					add.append(_box(Vector3(0, cos(a) * 0.13, sin(a) * 0.13), Vector3(0.345, 0.19, 0.018), "Gold", Vector3(rad_to_deg(a) + s, 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.055, 0.365, "Gold"))
		"steel":
			add.append(_cyl(Vector3.ZERO, 0.245, 0.33, "White"))
			for i in range(8):
				var a: float = TAU * i / 8.0
				add.append(_cyl(Vector3(0, cos(a) * 0.165, sin(a) * 0.165), 0.034, 0.34, "Dark"))
			add.append(_cyl(Vector3.ZERO, 0.09, 0.36, "White"))
			add.append(_cyl(Vector3.ZERO, 0.035, 0.38, "Dark"))
		_:
			return {}
	return out

static func _rim_ring(add: Array[Dictionary], m: String) -> void:
	add.append(_cyl(Vector3.ZERO, 0.245, 0.335, m))
	add.append(_cyl(Vector3.ZERO, 0.208, 0.340, "Dark"))

## --- Materials that the models do not have ---

static func material(m: String) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.resource_name = "Mat_Body" if m == "Body" else ("Mat_Accent" if m == "Accent" else "Extra_" + m)
	var look: Array = { "Carbon": ["#131519", 1.0, 0.55], "Gold": ["#C8983A", 0.45, 0.34], "White": ["#E9E5DC", 0.05, 0.36], "Steel": ["#A9AEB6", 0.65, 0.34],
		"Dark": ["#15171B", 0.0, 0.7], "Red": ["#B8341F", 0.0, 0.5], "Tire": ["#17181B", 0.0, 0.92], "Amber": ["#F0A020", 0.0, 0.4], "Headlight": ["#FFF4D8", 0.0, 0.2] }.get(m, ["#888888", 0.0, 0.5])
	out.albedo_color = Color(str(look[0]))
	out.metallic = float(look[1])
	out.roughness = float(look[2])
	return out
