class_name CityTrack
extends TrackBuilder

## A stage of the Stadtmeisterschaft: asphalt only, houses on both sides all the way, and obstacles that the
## organisers have put on the road. Entry in the catalog, besides what every stage has:
## squares:   shares where the street opens into a square with a monument in its middle
## obstacles: how many barriers are set up; kinds and places come from the id, so they are always the same
## lanes:     half width of the narrow streets (m)
## river:     true = the Tejo lies east of everything

const HALF := 6.6
const PAVEMENT := 1.6 # between the road and the wall
const FIRST := 75.0 # no barrier before this distance
const MONUMENT := 2.5 # radius
const WATER_Y := -2.4
const BANK := 24.0 # from the easternmost bit of road to the water
const HOUSES: Array[String] = ["casa_a", "casa_b", "casa_c", "casa_d"]
const BACK: Array[String] = ["bloco_a", "bloco_b", "bloco_c"]

var setups: Array[Dictionary] = [] # { kind, s, side }: "chicane", "gate", "slalom", "square"
var _taken: PackedVector3Array = [] # x, z, radius of what is built already

## Street lamps: the asphalt is grey and warm at night, not blue from the moon.
func set_night(on: bool) -> void:
	super(on)
	var mats := _ground_mats.duplicate()
	for e: StageEnd in ends.filter(func(o: StageEnd) -> bool: return o.line != null):
		mats.append_array(e.line._ground_mats)
	for mat: ShaderMaterial in mats:
		mat.set_shader_parameter("night_tint", Vector3(0.085, 0.060, 0.030))

func _prepare_stage_rivers() -> void:
	super()
	_plan_setups()

func _is_straight(s: float, reach: float, limit: float) -> bool:
	for i in range(sample_n):
		if absf(cum_len[i] - s) < reach and absf(curvatures[i]) > limit:
			return false
	return true

func _plan_setups() -> void:
	setups.clear()
	var level: int = { "LEICHT": 0, "MITTEL": 1, "SCHWER": 2, "EXPERTE": 3 }[spec["difficulty"]]
	var gates: Array[float] = _checkpoint_fracs()
	var is_free := func(s: float, reach: float) -> bool:
		return s > FIRST + reach * 0.5 and s < total_length - 50.0 - reach and not gates.any(func(f: float) -> bool: return absf(f * total_length - s) < reach + 7.0) \
				and not setups.any(func(o: Dictionary) -> bool: return absf(float(o["s"]) - s) < float(o["reach"]) + reach + 14.0) and not crests.any(func(c: float) -> bool: return s - c > -reach - 6.0 and s - c < reach + 34.0)
	var find := func(around: float, span: float, reach: float, limit: float) -> float:
		for k in range(int(span / 2.0)):
			for dir: float in [1.0, -1.0]:
				var s: float = around + dir * float(k) * 2.0
				if is_free.call(s, reach) and _is_straight(s, reach, limit):
					return s
		return -1.0
	for f: float in spec["squares"]:
		var s: float = find.call(f * total_length, 110.0, 21.0, 0.012)
		if s > 0.0:
			setups.append({ "kind": "square", "s": s, "side": -1.0 if setups.size() % 2 == 0 else 1.0, "reach": 24.0 })
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("barriers" + str(spec["id"]))
	var n: int = spec["obstacles"]
	var kinds: Array = [["gate", "slalom", "gate", "chicane"], ["chicane", "slalom", "gate"], ["chicane", "gate", "chicane", "slalom"], ["chicane", "slalom", "chicane", "gate"]][level]
	for k in range(n):
		var want: float = lerpf(FIRST + 10.0, total_length - 75.0, (float(k) + rng.randf_range(0.2, 0.8)) / float(n))
		var kind: String = kinds[k % kinds.size()]
		for other: String in [kind, "gate"]: # a gate needs the least room
			var reach: float = { "chicane": 20.0, "slalom": 21.0, "gate": 8.0 }[other]
			var s: float = find.call(want, 70.0, reach, 0.016)
			if s > 0.0:
				setups.append({ "kind": other, "s": s, "side": -1.0 if rng.randf() < 0.5 else 1.0, "reach": reach })
				break
	setups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["s"] < b["s"])
	# The computer drivers keep away from these
	for o: Dictionary in setups:
		match o["kind"]:
			"chicane":
				blocks.append({ "s": float(o["s"]) - 13.0, "side": o["side"] })
				blocks.append({ "s": float(o["s"]) + 13.0, "side": -float(o["side"]) })
			"square":
				blocks.append({ "s": o["s"], "side": o["side"] })

func _plan_widths() -> void:
	open_parts.clear()
	narrows.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("streets" + str(spec["id"]))
	var full: Array[Vector2] = [Vector2(0.0, 32.0), Vector2(total_length, 24.0)] # arches and gates need the normal width
	for f: float in _checkpoint_fracs():
		full.append(Vector2(f * total_length, 7.0))
	var want: PackedFloat32Array = []
	var beside: PackedFloat32Array = []
	want.resize(sample_n)
	beside.resize(sample_n)
	beside.fill(PAVEMENT)
	var lane: float = spec["lanes"]
	var at := 0.0
	var narrow := false
	var w: float = HALF
	for i in range(sample_n):
		if cum_len[i] >= at:
			narrow = not narrow
			w = lane + rng.randf_range(0.0, 0.4) if narrow else HALF
			at += rng.randf_range(55.0, 110.0) if narrow else rng.randf_range(35.0, 70.0)
		want[i] = w
		for o: Dictionary in setups:
			var gap: float = absf(float(o["s"]) - cum_len[i])
			if o["kind"] == "square" and gap < 20.0:
				want[i] = 10.6
				beside[i] = 2.4
			elif gap < float(o["reach"]) + 5.0:
				want[i] = HALF
		if absf(curvatures[i]) > 0.045: # hairpins and street corners
			want[i] = maxf(want[i], HALF - 0.4)
		if full.any(func(v: Vector2) -> bool: return absf(v.x - cum_len[i]) < v.y):
			want[i] = HALF
			beside[i] = SHOULDER
	shoulder_w = _soften(_soften(beside, 5.0), 3.0)
	half_w = _soften(_soften(want, 5.0), 4.0)
	var i0 := -1
	for i in range(sample_n):
		var tight: bool = half_w[i] < 5.6
		if tight and i0 < 0:
			i0 = i
		elif not tight and i0 >= 0:
			if cum_len[i] - cum_len[i0] > 30.0:
				narrows.append(Vector2(cum_len[i0], cum_len[i]))
			i0 = -1

func _bank_x() -> float:
	return _bounds.end.x + BANK if bool(spec.get("river", false)) else INF

## Streets run over gentle hills, which rise a little around the town. By the river the ground ends at the quay.
func _terrain_height_from_info(x: float, z: float, d: float, base_y: float, from: float = 13.5) -> float:
	if d <= from:
		return base_y - 2.2
	var hill: float = (sin(x * 0.021 + 0.6) * cos(z * 0.024 - 0.3) + 1.0) * 2.2 + 13.0 * smoothstep(40.0, 120.0, d)
	var h: float = base_y - 2.2 + (1.7 + hill) * smoothstep(from, from + 24.0, d)
	var bank: float = _bank_x()
	return h if bank == INF else lerpf(h, WATER_Y - 4.0, smoothstep(bank - 10.0, bank, x))

# ------------------------------------------------------------------ what stands on the road

func _build_rally_obstacles() -> void:
	var mat_block := HazardLook.make_material(HazardLook.LIGHT, HazardLook.SIGNAL, 0.30, 0.72, 0.09)
	for o: Dictionary in setups:
		var s: float = o["s"]
		var side: float = o["side"]
		match o["kind"]:
			"chicane":
				for row: Array in [[s - 13.0, side], [s + 13.0, -side]]:
					_block_row(row[0], row[1], mat_block)
					var q := sample_at_s(float(row[0]) - 2.6)
					_add_knockable("cone", _beside(q, float(row[1]) * 0.6, 0.0), 0.0, 1) # marks the corner to drive around
			"gate":
				var q := sample_at_s(s)
				for lr: float in [-1.0, 1.0]:
					var k := 0
					var lat: float = 3.3
					while lat < float(q["hw"]) + 0.9:
						_add_knockable("tires" if k == 0 else "barrel", _beside(q, lr * lat, 0.0), 0.0, k * 4 if lr > 0.0 else k * 4 + 1)
						lat += 1.35
						k += 1
			"slalom":
				for k in range(4):
					var q := sample_at_s(s + (float(k) - 1.5) * 13.0)
					var lat: float = (1.0 if k % 2 == 0 else -1.0) * side * 1.9
					_add_knockable("tires", _beside(q, lat, 0.0), 0.0, k)
					_add_knockable("cone", _beside(q, lat + signf(lat) * 1.3, 0.0), 0.0, k)
			"square":
				_build_monument(s, side)

func _block_row(s: float, side: float, mat: Material) -> void:
	var sp := sample_at_s(s)
	var tan: Vector3 = sp["tan"]
	var lat: float = 2.2
	while lat < float(sp["hw"]) + PAVEMENT:
		var pos := _beside(sp, side * lat, 0.0)
		var bm := MeshInstance3D.new()
		bm.mesh = SceneryKit.mesh("block")
		bm.material_override = mat
		bm.position = pos + Vector3(0, ROAD_Y, 0)
		bm.rotation.y = atan2(tan.x, tan.z)
		add_child(bm)
		for e: float in [-0.62, 0.62]:
			collision_posts.append({ "pos": pos + (sp["normal"] as Vector3) * e, "radius": 0.58, "height": 1.15, "hit": "rock" })
		lat += 2.35

func _build_monument(s: float, _side: float) -> void:
	var sp := sample_at_s(s)
	var pos: Vector3 = sp["pos"]
	for part: Dictionary in SceneryKit.parts("estatua"):
		var mi := MeshInstance3D.new()
		mi.mesh = part["mesh"]
		mi.material_override = part["mat"]
		mi.position = pos + Vector3(0, ROAD_Y - 0.25, 0)
		mi.rotation.y = atan2(-(sp["tan"] as Vector3).x, -(sp["tan"] as Vector3).z)
		add_child(mi)
	collision_posts.append({ "pos": pos, "radius": MONUMENT, "height": 6.0, "hit": "rock" })
	for k in range(10):
		var a: float = TAU * (float(k) + 0.5) / 10.0
		_add_knockable("tires" if k % 2 == 0 else "cone", pos + ((sp["tan"] as Vector3) * cos(a) + (sp["normal"] as Vector3) * sin(a)) * (MONUMENT + 0.95), 0.0, k)

func _build_fixed_pacenotes() -> void:
	super()
	for o: Dictionary in setups:
		var s: float = o["s"]
		var right: bool = float(o["side"]) > 0.0
		match o["kind"]:
			"chicane":
				for row: Array in [[s - 13.0, right], [s + 13.0, not right]]:
					pacenotes.append({ "kind": "ROCK", "dir": 1 if row[1] else -1, "grade": 0, "label": "HINDERNIS RECHTS" if row[1] else "HINDERNIS LINKS", "s": row[0], "s_end": float(row[0]) + 4.0 })
			"gate":
				pacenotes.append({ "kind": "NARROW", "dir": 0, "grade": 0, "label": "REIFENTOR", "s": s, "s_end": s + 3.0 })
			"slalom":
				pacenotes.append({ "kind": "NARROW", "dir": 0, "grade": 0, "label": "SLALOM", "s": s - 20.0, "s_end": s - 14.0 })
			"square":
				pacenotes.append({ "kind": "NARROW", "dir": 0, "grade": 0, "label": "DENKMAL IN DER MITTE", "say": "hindernis_mitte", "s": s - MONUMENT, "s_end": s })
	pacenotes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))

# ------------------------------------------------------------------ the town

func _place_scenic_props() -> void:
	var prof: Dictionary = GraphicsSettings.get_profile()
	var rich: float = float(prof.get("tree_scale", 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("town" + str(spec["id"]))
	var sets: Dictionary = {}
	_keep_off.clear()
	fixed_crowds.clear()
	_taken.clear()
	for e: StageEnd in ends:
		e.furnish(sets)
	for side: float in [-1.0, 1.0]:
		_build_street(sets, side, rng)
	_fill_blocks(sets, rng, 46.0 if rich < 0.7 else 74.0)
	var s := 48.0
	while s < total_length - 40.0: # little flags from house to house
		if _is_straight(s, 6.0, 0.02) and setups.all(func(o: Dictionary) -> bool: return absf(float(o["s"]) - s) > float(o["reach"]) + 4.0) and checkpoints.all(func(c: Dictionary) -> bool: return absf(float(c["s"]) - s) > 14.0):
			var q := sample_at_s(s)
			var t: Vector3 = q["tan"]
			_put(sets, "bunting", q["pos"], atan2(t.x, t.z), Vector3((float(q["hw"]) + PAVEMENT + 0.6) / 6.0, 1.15, 1.0))
			s += 64.0
		else:
			s += 4.0
	for kind: String in sets:
		_add_in_slices(SceneryKit.parts(kind), sets[kind], bool(prof.get("veg_shadow", false)) or not kind.begins_with("bloco"))
	_build_rails()
	if bool(spec.get("river", false)):
		_build_river()
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup(self, scenario.id, [] as Array[Transform3D], clampf(rich, 0.6, 1.0), sets)

## True if a box fits there: no road, no yard and no other house in the way.
func _has_room(mid: Vector3, along: Vector3, away: Vector3, half: float, deep: float, gap: float) -> bool:
	for u: float in [-1.0, 0.0, 1.0]:
		for v: float in [-1.0, 0.0, 1.0]:
			var p: Vector3 = mid + along * half * u + away * deep * v
			if _min_dist_to_track(p.x, p.z) < WALL_HALF_WIDTH + gap or p.x > _bank_x() - 12.0:
				return false
	for o: Vector3 in _taken:
		if Vector2(mid.x - o.x, mid.z - o.y).length() < o.z + minf(half, deep) * 1.02:
			return false
	return true

## Houses wall to wall, now and then a garden, people on a terrace or a waiting tram.
func _build_street(sets: Dictionary, side: float, rng: RandomNumberGenerator) -> void:
	var s := 3.0
	var k: int = rng.randi() % 8
	while s < total_length - 3.0:
		var what: String = HOUSES[rng.randi() % HOUSES.size()]
		match k % 9:
			3: what = "people"
			6: what = "laranja"
			8: what = "tram" if k % 2 == 0 else what
		var box := AABB(Vector3(-3.0, 0, -1.6), Vector3(6.0, 1.0, 3.2)) if what == "people" else SceneryKit.mesh(what).get_aabb()
		var half: float = box.size.x * 0.5
		var deep: float = box.size.z * 0.5
		var q := sample_at_s(s + half)
		var away: Vector3 = (q["normal"] as Vector3) * side
		var along: Vector3 = q["tan"]
		var mid: Vector3 = (q["pos"] as Vector3) + away * (barrier_at(clampi(cum_len.bsearch(s + half), 0, sample_n - 1), side) + 0.95 + deep)
		if s + half > total_length - 2.0 or not _has_room(mid, along, away, half, deep, 0.5):
			s += 1.5
			continue
		var yaw: float = atan2(-away.x, -away.z)
		_put(sets, "plinth", mid + Vector3(0, -1.75, 0), yaw, Vector3(box.size.x + 0.5, 3.6, box.size.z + 0.5))
		if what == "people":
			var spots: Array[Vector3] = []
			for i in range(7):
				spots.append(mid + along * (float(i) * 0.85 - 2.55) + away * (0.8 * sin(float(i) * 2.3)) + Vector3(0, 0.07, 0))
			fixed_crowds.append(spots)
		else:
			var c: Vector3 = box.get_center()
			var right_of: Vector3 = Vector3.UP.cross(-away)
			_put(sets, what, mid - right_of * c.x + away * c.z + Vector3(0, 0.05, 0), yaw, Vector3.ONE)
		_taken.append(Vector3(mid.x, mid.z, minf(half, deep)))
		s += box.size.x * 0.96 + 0.3
		k += 1

## The rows behind, up the hills. They turn with the nearest street.
func _fill_blocks(sets: Dictionary, rng: RandomNumberGenerator, reach: float) -> void:
	const STEP := 12.5
	var area := _bounds.grow(reach - 8.0)
	var churches := 0
	for j in range(int(area.size.y / STEP)):
		for i in range(int(area.size.x / STEP)):
			var x: float = area.position.x + (float(i) + 0.5) * STEP + rng.randf_range(-1.2, 1.2)
			var z: float = area.position.y + (float(j) + 0.5) * STEP + rng.randf_range(-1.2, 1.2)
			var pick: float = rng.randf()
			var c := _line_closest(x, z)
			var d: float = sqrt(c.x)
			if d > reach or d < 15.0:
				continue
			var t: Vector3 = tangents[int(c.z) % sample_n]
			var away := Vector3(-t.z, 0.0, t.x) * c.w
			var kind: String = "laranja" if pick < 0.13 else BACK[int(pick * 97.0) % BACK.size()]
			if churches < 3 and d > 24.0 and d < 42.0 and i % 7 == 3 and j % 9 == 4:
				kind = "igreja"
			var box: AABB = SceneryKit.mesh(kind).get_aabb()
			var mid := Vector3(x, 0.0, z)
			if not _has_room(mid, Vector3(t.x, 0, t.z).normalized(), away, box.size.x * 0.5, box.size.z * 0.5, 2.0):
				continue
			churches += int(kind == "igreja")
			mid.y = terrain_height(x, z) - 0.3
			_put(sets, kind, mid, atan2(-away.x, -away.z), Vector3(1.0, rng.randf_range(0.9, 1.2), 1.0) if kind.begins_with("bloco") else Vector3.ONE)
			_taken.append(Vector3(x, z, minf(box.size.x, box.size.z) * 0.5))

## Tram rails in the middle of the street.
func _build_rails() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 30.0
	while s < total_length - 6.0:
		if not setups.any(func(o: Dictionary) -> bool: return o["kind"] == "square" and absf(float(o["s"]) - s - 2.0) < 7.0):
			for lat: float in [-0.78, 0.66]:
				st.set_color(Color("#8F959C"))
				_add_road_quad(st, s, s + 4.0, lat, lat + 0.12, ROAD_Y + 0.035)
		s += 4.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = 0.5
	mat.roughness = 0.35
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_river() -> void:
	var bank: float = _bank_x()
	var mid_z: float = _bounds.get_center().y
	var water := PlaneMesh.new()
	water.size = Vector2(900.0, _bounds.size.y + 900.0)
	var mi := MeshInstance3D.new()
	mi.mesh = water
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2F6E8C")
	mat.roughness = 0.22
	mat.metallic_specular = 0.6
	mi.material_override = mat
	mi.position = Vector3(bank - 8.0 + 450.0, WATER_Y, mid_z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var sets: Dictionary = { "ponte": [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(bank + 128.0, WATER_Y, _bounds.position.y - 20.0))] as Array[Transform3D], "barco": [] as Array[Transform3D] }
	for k in range(int(_bounds.size.y / 55.0)):
		(sets["barco"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, 0.5 * sin(float(k) * 2.3)), Vector3(bank + 12.0 + 22.0 * absf(sin(float(k) * 1.7)), WATER_Y + 0.05, _bounds.end.y - 40.0 - 55.0 * float(k))))
	for kind: String in sets:
		_add_in_slices(SceneryKit.parts(kind), sets[kind], false)
