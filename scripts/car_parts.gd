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
	"meteora_hf": { "streifen": ["#f4ead2", "#1d6b4f"], "zacken": ["#d9422c", "#f2b632"], "werksteam": ["#14171c", "#f2b632"], "abendrot": ["#4a1d3a", "#f7c948"] },
	"bavaro_m": { "streifen": ["#f4ead2", "#3fa7c9"], "zielflagge": ["#1c2f5c", "#f4ead2"], "werksteam": ["#2b2f36", "#3fb7a3"], "abendrot": ["#14171c", "#f2b632"] },
	"hayate_evo": { "zacken": ["#f4ead2", "#d9422c"], "streifen": ["#14171c", "#d9422c"], "zielflagge": ["#f2b632", "#14171c"], "werksteam": ["#1f4fa3", "#f4ead2"] },
	"zuffen_rs": { "streifen": ["#f4ead2", "#1c2f5c"], "werksteam": ["#e8742a", "#9ccbe0"], "zacken": ["#1c2f5c", "#f2b632"], "zielflagge": ["#8a8f98", "#14171c"] },
	"firth_rs2": { "werksteam": ["#f4ead2", "#1c2f5c"], "abendrot": ["#1b2230", "#3fb7a3"], "streifen": ["#1d5c3f", "#f2b632"], "zacken": ["#d9422c", "#f4ead2"] },
	"pixie_13": { "streifen": ["#d9422c", "#f4ead2"], "zielflagge": ["#1d5c3f", "#f4ead2"], "werksteam": ["#9ccbe0", "#1b2230"], "zacken": ["#f2b632", "#14171c"] },
	"falke_gt": { "streifen": ["#14171c", "#d9422c"], "werksteam": ["#f4ead2", "#1f4fa3"], "abendrot": ["#1c2f5c", "#f0743e"], "zielflagge": ["#d9422c", "#14171c"] },
	"lyonne": { "zacken": ["#1f4fa3", "#f2b632"], "werksteam": ["#f4ead2", "#d9422c"], "streifen": ["#8a8f98", "#1c2f5c"], "abendrot": ["#14171c", "#3fb7a3"] },
	"torino_37": { "streifen": ["#f4ead2", "#1c2f5c"], "abendrot": ["#1d5c3f", "#f2b632"], "werksteam": ["#1c2f5c", "#f2b632"], "zacken": ["#14171c", "#d9422c"] },
	"lyonne_t": { "werksteam": ["#f2b632", "#1c2f5c"], "streifen": ["#f4ead2", "#3fa7c9"], "zielflagge": ["#1b2230", "#d9422c"], "zacken": ["#2b7f6b", "#f4ead2"] },
}

## Names of the parts that a slot replaces, the same in all models of tools/make_cars.py
const STOCK := {
	"stripes": ["Stripe*", "Mould*"], "front": ["BumpF*"], "hood": ["Hood"], "hood_top": ["HoodTop*"], "roof": ["RoofTop*"], "skirt": ["Skirt*"],
	"rear": ["BumpR*"], "exhaust": ["Exh*"], "wing": ["Wing*"], "flares": ["Flare*"], "outer": ["Flap*", "Skirt*", "Intake*"],
}
const WIDER := 0.08 # m, how far the wide body goes out on each side

## --- Catalog, prices, saved builds ---

## Only cars with measures can be rebuilt in the workshop.
static func can_rebuild(car: String) -> bool:
	return CarDims.ALL.has(car)

## Options of a slot for this car, stock first: [id, title, price]
static func options(car: String, slot: String) -> Array:
	var out: Array = [["", "SERIE", 0]]
	match slot:
		"paint":
			for id: String in PAINTS.get(car, {}):
				out.append([id, PAINT_TITLES[id], PAINT_PRICE])
		"lamps":
			out.append(["four", "VIER VORN", 2])
			out.append(["roof", "AUF DEM DACH", 3])
		"exhaust":
			out.append(["twin", "DOPPELROHR", 2] if _has_single_pipe(car) else ["center", "MITTE", 2])
			out.append(["side", "SEITLICH", 3])
		_:
			for o: Array in OPTIONS[slot]:
				out.append(o)
	return out

static func _has_single_pipe(car: String) -> bool:
	return (CarDims.ALL[car]["pipes"] as Array).size() == 1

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
	return price(car, slot, id) == 0 or Career.all_open or save.parts.has(key(car, slot, id))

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

## After the dev mode: takes off everything that was never bought.
static func strip_unpaid(save: SaveGame) -> void:
	for car: String in save.builds:
		for slot: String in (save.builds[car] as Dictionary).keys():
			if not is_owned(car, slot, str(save.builds[car][slot]), save):
				(save.builds[car] as Dictionary).erase(slot)
	save.store()

## Look for a rival: nearly always a livery, some parts, now and then a wide body.
static func random_build(car: String) -> Dictionary:
	var out: Dictionary = {}
	if not can_rebuild(car):
		return out
	for slot: String in SLOTS:
		var chance: float = { "paint": 0.9, "wide": 0.2, "rims": 0.6, "wing": 0.3 }.get(slot, 0.35)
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
	return WIDER if can_rebuild(car) and str(build.get("wide", "")) == "wide" else 0.0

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
	var show: Array = []
	var out := { "hide": hide, "show": show, "grow": grow, "move": move, "carbon": carbon, "add": add, "out": 0.0, "outlets": [] }
	if not can_rebuild(car):
		return out
	var d: Dictionary = CarDims.ALL[car]
	var st: Dictionary = STOCK
	var o := wheel_out(car, build)
	out["out"] = o
	if (PAINTS[car] as Dictionary).has(str(build.get("paint", ""))):
		hide.append_array(st["stripes"])
	_front(str(build.get("front", "")), d, st, hide, show, add)
	_lamps(str(build.get("lamps", "")), d, add)
	_hood(str(build.get("hood", "")), d, st, hide, carbon, add)
	_roof(str(build.get("roof", "")), d, st, hide, add)
	if o > 0.0:
		grow.append_array(st["flares"])
		move.append_array(st["outer"])
	_skirt(str(build.get("skirt", "")), d, st, o, hide, add)
	_rear(str(build.get("rear", "")), d, st, hide, show, add)
	out["outlets"] = _exhaust(str(build.get("exhaust", "")), car, d, st, o, hide, add)
	_wing(str(build.get("wing", "")), d, st, hide, add)
	return out

static func _front(id: String, d: Dictionary, st: Dictionary, hide: Array, show: Array, add: Array[Dictionary]) -> void:
	if id == "rallye":
		hide.append_array(st["front"])
		show.append("Alt_front_rallye*")
	elif id == "bar":
		var f := -float(d["bump"]) - 0.10
		var top: float = float(d["hood"][1]) - 0.02
		add.append(_cyl(Vector3(0, top, f + 0.03), 0.028, 0.84, "Steel"))
		add.append(_cyl(Vector3(0, 0.34, f), 0.028, 1.24, "Steel"))
		add.append(_cyl(Vector3(0.36, (top + 0.34) * 0.5, f + 0.015), 0.028, top - 0.34, "Steel", Vector3(3, 0, 88), true))
		add.append(_cyl(Vector3(0.34, 0.34, f + 0.12), 0.026, 0.26, "Steel", BACK, true))
		add.append(_cyl(Vector3(0.36, top - 0.03, f + 0.15), 0.022, 0.26, "Steel", Vector3(0, 90, 0), true))

static func _lamp(add: Array[Dictionary], x: float, y: float, z: float, r: float) -> void:
	add.append(_cyl(Vector3(x, y, z + 0.03), r, 0.10, "Dark", BACK, true))
	add.append(_cyl(Vector3(x, y, z - 0.025), r * 0.84, 0.03, "Headlight", BACK, true))

static func _lamps(id: String, d: Dictionary, add: Array[Dictionary]) -> void:
	if id == "four":
		var z: float = -float(d["bump"]) - 0.05
		var y: float = float(d["hood"][1]) - 0.13
		for x: float in [0.13, 0.38]:
			_lamp(add, x, y, z, 0.100)
		add.append(_box(Vector3(0, y - 0.105, z + 0.05), Vector3(1.00, 0.04, 0.16), "Dark"))
	elif id == "roof":
		var roof: Array = d["roof"]
		var y: float = float(roof[2])
		var zf: float = float(roof[0]) + 0.10
		add.append(_box(Vector3(0, y + 0.025, zf + 0.03), Vector3(0.96, 0.045, 0.09), "Dark"))
		for x: float in [0.12, 0.36]:
			_lamp(add, x, y + 0.110, zf, 0.088)

static func _hood_y(d: Dictionary, z: float) -> float:
	var h: Array = d["hood"]
	return lerpf(float(h[1]), float(h[3]), inverse_lerp(float(h[0]), float(h[2]), z))

static func _hood(id: String, d: Dictionary, st: Dictionary, hide: Array, carbon: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	var h: Array = d["hood"]
	var tilt: float = -rad_to_deg(atan2(float(h[3]) - float(h[1]), float(h[2]) - float(h[0])))
	var mid: float = lerpf(float(h[0]), float(h[2]), 0.60)
	var l: float = float(h[2]) - float(h[0])
	if id == "scoop":
		hide.append_array(st["hood_top"])
		var y: float = _hood_y(d, mid)
		var ln: float = minf(0.56, l * 0.8)
		add.append(_box(Vector3(0, y + 0.035, mid), Vector3(0.56, 0.12, ln), "Body", Vector3(tilt + 4.0, 0, 0)))
		add.append(_box(Vector3(0, y + 0.050, mid - ln * 0.5 - 0.004), Vector3(0.46, 0.062, 0.03), "Dark", Vector3(tilt, 0, 0)))
		add.append(_box(Vector3(0, y + 0.098, mid - ln * 0.5 + 0.015), Vector3(0.57, 0.018, 0.06), "Accent", Vector3(tilt, 0, 0)))
	elif id == "louvres":
		hide.append_array(st["hood_top"])
		var ln: float = minf(0.58, l * 0.8)
		add.append(_box(Vector3(0.26, _hood_y(d, mid) + 0.002, mid), Vector3(0.30, 0.020, ln), "Dark", Vector3(tilt, 0, 0), true))
		for i in range(5):
			var z: float = mid + ln * (-0.39 + 0.195 * i)
			add.append(_box(Vector3(0.26, _hood_y(d, z) + 0.016, z), Vector3(0.27, 0.012, ln * 0.16), "Body", Vector3(tilt + 18.0, 0, 0), true))
	elif id == "carbon":
		carbon.append_array(st["hood"])
		for z: float in [float(h[0]) + 0.10, float(h[2]) - 0.12]:
			add.append(_cyl(Vector3(0.36, _hood_y(d, z) + 0.006, z), 0.024, 0.025, "Steel", UP, true))

static func _roof(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["roof"])
	var r: Array = d["roof"]
	var y: float = float(r[2])
	var z0: float = float(r[0])
	var z1: float = float(r[1])
	if id == "scoop":
		var z := lerpf(z0, z1, 0.5)
		add.append(_box(Vector3(0, y + 0.05, z), Vector3(0.44, 0.12, 0.42), "Carbon", Vector3(4, 0, 0)))
		add.append(_box(Vector3(0, y + 0.062, z - 0.208), Vector3(0.36, 0.060, 0.03), "Dark"))
	elif id == "spare":
		var z := lerpf(z0, z1, 0.56)
		add.append(_cyl(Vector3(0, y + 0.085, z), 0.300, 0.15, "Tire", UP))
		add.append(_cyl(Vector3(0, y + 0.085, z), 0.215, 0.165, "Steel", UP))
		add.append(_cyl(Vector3(0, y + 0.095, z), 0.170, 0.16, "Dark", UP))
		add.append(_cyl(Vector3(0, y + 0.095, z), 0.06, 0.17, "Steel", UP))
		for a: float in [-45.0, 45.0]:
			add.append(_box(Vector3(0, y + 0.18, z), Vector3(0.64, 0.014, 0.045), "Red", Vector3(0, a, 0)))
	elif id == "rack":
		var hw: float = float(r[3]) - 0.07
		var l := maxf(z1 - z0 - 0.16, 0.46)
		var a := (z0 + z1 - l) * 0.5
		z1 = a + l
		var m := (a + z1) * 0.5
		for h: float in [0.07, 0.17]:
			add.append(_cyl(Vector3(hw, y + h, m), 0.014, l, "Steel", BACK, true))
		for i in range(5):
			add.append(_cyl(Vector3(0, y + 0.07, a + l * i / 4.0), 0.016, hw * 2.0, "Steel"))
		for z: float in [a, z1]:
			add.append(_cyl(Vector3(0, y + 0.17, z), 0.018, hw * 2.0, "Steel"))
			add.append(_cyl(Vector3(hw, y + 0.08, z), 0.022, 0.18, "Steel", UP, true))
		add.append(_box(Vector3(-0.15, y + 0.165, m), Vector3(0.52, 0.17, minf(l * 0.62, 0.56)), "Steel"))
		add.append(_box(Vector3(0.28, y + 0.185, m), Vector3(0.17, 0.21, minf(l * 0.55, 0.40)), "Red"))

static func _skirt(id: String, d: Dictionary, st: Dictionary, o: float, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["skirt"])
	var x: float = float(d["hw"]) + o
	var r: float = 0.36 * float(d["wheel"][1]) + 0.05
	var a: float = float(d["arch"][0]) + r
	var b: float = float(d["arch"][1]) - r
	var m := (a + b) * 0.5
	add.append(_box(Vector3(x - 0.03 - o * 0.5, 0.235, m), Vector3(0.16 + o, 0.15, b - a), "Body", Vector3.ZERO, true))
	add.append(_box(Vector3(x + 0.01, 0.150, m), Vector3(0.18, 0.025, b - a + 0.02), "Carbon", Vector3.ZERO, true))
	if id == "duct":
		hide.append("Intake*")
		var y := 0.55
		var h := 0.26
		add.append(_box(Vector3(x - 0.01 - o * 0.5, y, b - 0.13), Vector3(0.13 + o, h, 0.34), "Body", Vector3(0, -7, 0), true))
		add.append(_box(Vector3(x + 0.010, y, b - 0.305), Vector3(0.07, h - 0.06, 0.03), "Dark", Vector3.ZERO, true))
		add.append(_box(Vector3(x + 0.005, y + h * 0.5, b - 0.13), Vector3(0.12, 0.018, 0.36), "Accent", Vector3(0, -7, 0), true))

static func _rear(id: String, d: Dictionary, st: Dictionary, hide: Array, show: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["rear"])
	var z: float = d["tail"]
	var w: float = d["bw"]
	if id == "diffuser":
		show.append("Alt_rear_diffuser*")
	elif id == "open":
		add.append(_box(Vector3(0, 0.36, z + 0.005), Vector3(w * 1.50, 0.14, 0.03), "Dark"))
		add.append(_cyl(Vector3(0, 0.40, z + 0.07), 0.028, w * 1.44, "Steel"))
		add.append(_cyl(Vector3(w * 0.60, 0.39, z + 0.03), 0.026, 0.12, "Steel", BACK, true))

## Returns the new pipe ends, or nothing if the stock exhaust stays.
static func _exhaust(id: String, car: String, d: Dictionary, st: Dictionary, o: float, hide: Array, add: Array[Dictionary]) -> Array:
	if id == "":
		return []
	hide.append_array(st["exhaust"])
	var z: float = float(d["bumpr"]) + 0.02
	if id == "twin" or id == "center":
		var cx: float = 0.0 if id == "center" else signf(float(d["pipes"][0][0])) * 0.46
		var out: Array = []
		for s: float in [-0.085, 0.085]:
			add.append(_cyl(Vector3(cx + s * 0.8, 0.235, z - 0.07), 0.050, 0.30, "Steel", BACK))
			add.append(_cyl(Vector3(cx + s * 0.8, 0.235, z + 0.082), 0.038, 0.01, "Dark", BACK))
			out.append(Vector3(cx + s * 0.8, 0.235, z + 0.08))
		return out
	var x: float = float(d["hw"]) + o + 0.13
	var zs: float = float(d["arch"][1]) - 0.66
	add.append(_cyl(Vector3(x - 0.12, 0.215, zs), 0.052, 0.36, "Steel", Vector3(0, -20, 0), true))
	add.append(_cyl(Vector3(x + 0.053, 0.215, zs + 0.063), 0.040, 0.01, "Dark", Vector3(0, -20, 0), true))
	return [Vector3(-x, 0.215, zs + 0.05), Vector3(x, 0.215, zs + 0.05)]

static func _wing(id: String, d: Dictionary, st: Dictionary, hide: Array, add: Array[Dictionary]) -> void:
	if id == "":
		return
	hide.append_array(st["wing"])
	var y: float = float(d["deck"][0])
	var z: float = float(d["deck"][1])
	var w: float = float(d["deck"][2])
	if id == "duck":
		if bool(d["hatch"]): # a hatchback carries it on the edge of the roof
			y = float(d["roof"][2]) - 0.02
			z = float(d["roof"][1]) + 0.12
			w = float(d["roof"][3])
		add.append(_box(Vector3(0, y + 0.06, z - 0.10), Vector3(w * 2.0, 0.07, 0.32), "Body", Vector3(-20, 0, 0)))
		add.append(_box(Vector3(0, y + 0.125, z + 0.045), Vector3(w * 2.0 + 0.02, 0.028, 0.06), "Accent", Vector3(-20, 0, 0)))
	elif id == "mid":
		z -= 0.02
		add.append(_box(Vector3(0, y + 0.27, z), Vector3(w * 2.0 + 0.06, 0.045, 0.31), "Body", Vector3(-9, 0, 0)))
		add.append(_box(Vector3(0, y + 0.302, z + 0.145), Vector3(w * 2.0 + 0.06, 0.05, 0.025), "Accent", Vector3(-9, 0, 0)))
		add.append(_box(Vector3(w + 0.035, y + 0.26, z), Vector3(0.03, 0.15, 0.36), "Accent", Vector3.ZERO, true))
		add.append(_box(Vector3(w * 0.55, y + 0.12, z - 0.03), Vector3(0.035, 0.30, 0.17), "Dark", Vector3(10, 0, 0), true))
	elif id == "high":
		z -= 0.02
		add.append(_box(Vector3(0, y + 0.46, z), Vector3(w * 2.0 + 0.10, 0.045, 0.32), "Accent", Vector3(-10, 0, 0)))
		add.append(_box(Vector3(0, y + 0.27, z - 0.02), Vector3(w * 2.0 + 0.10, 0.035, 0.24), "Carbon", Vector3(-7, 0, 0)))
		add.append(_box(Vector3(w + 0.055, y + 0.37, z), Vector3(0.03, 0.27, 0.38), "Body", Vector3.ZERO, true))
		add.append(_box(Vector3(w * 0.50, y + 0.20, z - 0.04), Vector3(0.035, 0.50, 0.16), "Dark", Vector3(6, 0, 0), true))

## Rims are added to both sides of the wheel: the shapes simply go through it.
static func rim_recipe(id: String) -> Dictionary:
	var add: Array[Dictionary] = []
	var out := { "hide": ["Hub*", "Rim_*", "Spoke*"], "add": add }
	match id:
		"star":
			_rim_ring(add, "White")
			for i in range(5):
				var a: float = TAU * i / 5.0
				add.append(_box(Vector3(0, cos(a) * 0.12, sin(a) * 0.12), Vector3(0.241, 0.22, 0.072), "White", Vector3(rad_to_deg(a), 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.062, 0.259, "Dark"))
		"fan":
			add.append(_cyl(Vector3.ZERO, 0.264, 0.234, "Accent"))
			for i in range(12):
				var a: float = TAU * i / 12.0
				add.append(_box(Vector3(0, cos(a) * 0.165, sin(a) * 0.165), Vector3(0.241, 0.10, 0.024), "Dark", Vector3(rad_to_deg(a) + 24.0, 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.075, 0.252, "Steel"))
		"cross":
			_rim_ring(add, "Gold")
			for i in range(10):
				var a: float = TAU * i / 10.0
				for s: float in [-12.0, 12.0]:
					add.append(_box(Vector3(0, cos(a) * 0.13, sin(a) * 0.13), Vector3(0.241, 0.19, 0.018), "Gold", Vector3(rad_to_deg(a) + s, 0, 0)))
			add.append(_cyl(Vector3.ZERO, 0.055, 0.256, "Gold"))
		"steel":
			add.append(_cyl(Vector3.ZERO, 0.264, 0.231, "White"))
			for i in range(8):
				var a: float = TAU * i / 8.0
				add.append(_cyl(Vector3(0, cos(a) * 0.165, sin(a) * 0.165), 0.034, 0.238, "Dark"))
			add.append(_cyl(Vector3.ZERO, 0.09, 0.252, "White"))
			add.append(_cyl(Vector3.ZERO, 0.035, 0.266, "Dark"))
		_:
			return {}
	return out

static func _rim_ring(add: Array[Dictionary], m: String) -> void:
	add.append(_cyl(Vector3.ZERO, 0.264, 0.234, m))
	add.append(_cyl(Vector3.ZERO, 0.226, 0.238, "Dark"))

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
