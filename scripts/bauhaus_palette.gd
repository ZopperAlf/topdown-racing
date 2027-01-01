class_name BauhausPalette
extends RefCounted

## Harmonized Art of Rally / Nordic Golden-Hour palette & material helpers.

const RED        := Color("#C9422C") # warm terracotta rally red
const BLUE       := Color("#2A5988") # nordic fjord slate blue
const YELLOW     := Color("#E09F26") # golden mustard ochre
const TEAL       := Color("#2D6B59") # alpine sage pine
const CREAM      := Color("#EFE6D4") # warm linen paper cream
const CREAM_DARK := Color("#CFC3AC") # weathered sand cream
const INK        := Color("#191C21") # soft deep charcoal
const ASPHALT    := Color("#30343C") # weathered tarmac
const ASPHALT_HI := Color("#3B404A")
const GRAVEL     := Color("#B69C76") # warm sunlit gravel
const BOOST_CYAN := Color("#3AD0E8") # crisp sky cyan accent
const GHOST_COL  := Color("#7BE8FF")
const ORANGE     := Color("#D97A26") # autumn birch amber

const RACER_CONFIGS := [
	{ "name": "DU",        "body": Color("#C9422C"), "accent": Color("#EFE6D4"), "number": "01" },
	{ "name": "VALTTERI",  "body": Color("#2A5988"), "accent": Color("#E09F26"), "number": "02" },
	{ "name": "MICHELE",   "body": Color("#E09F26"), "accent": Color("#191C21"), "number": "03" },
	{ "name": "STIG",      "body": Color("#386E5C"), "accent": Color("#EFE6D4"), "number": "04" },
]

static func make_matte(col: Color, roughness: float = 0.72, metallic: float = 0.02) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	return m

## Viewport units per CSS/density-independent pixel (phones shrink the 1600x900 canvas a lot).
static var ui_scale_override: float = 0.0 # > 0 simulates a device pixel ratio for layout tests

static func ui_unit(vp: Viewport) -> float:
	var ratio: float = ui_scale_override if ui_scale_override > 0.0 else maxf(DisplayServer.screen_get_scale(), 1.0)
	var win_w: float = maxf(float(vp.get_window().size.x), 1.0)
	return clampf(vp.get_visible_rect().size.x * ratio / win_w, 0.5, 5.0)

static func make_emissive(col: Color, strength: float = 2.4, roughness: float = 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = strength
	return m

static func make_stylebox(bg: Color, border: Color = Color(1, 1, 1, 0.14), border_w: int = 1, shadow_off: Vector2 = Vector2(0, 6), radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow_off != Vector2.ZERO:
		sb.shadow_color = Color(0.05, 0.06, 0.08, 0.28)
		sb.shadow_offset = shadow_off
		sb.shadow_size = 12
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func recolor_car_model(root: Node, body_col: Color, accent_col: Color) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat == null:
					continue
				var mname := mat.resource_name
				if mname.contains("Mat_Body"):
					var dup := mat.duplicate() as StandardMaterial3D
					if dup:
						dup.albedo_color = body_col
						dup.roughness = 0.28
						dup.metallic = 0.16
						dup.clearcoat_enabled = true
						dup.clearcoat = 0.65
						dup.clearcoat_roughness = 0.14
						mi.set_surface_override_material(s, dup)
				elif mname.contains("Mat_Accent"):
					var dup := mat.duplicate() as StandardMaterial3D
					if dup:
						dup.albedo_color = accent_col
						dup.roughness = 0.34
						dup.metallic = 0.05
						mi.set_surface_override_material(s, dup)
				elif mname.contains("Mat_Mudflap"):
					var dup := mat.duplicate() as StandardMaterial3D
					if dup:
						dup.albedo_color = body_col.darkened(0.18)
						mi.set_surface_override_material(s, dup)
				elif mname.contains("Mat_Taillight"):
					var dup := mat.duplicate() as StandardMaterial3D
					if dup:
						dup.emission_enabled = true
						dup.emission = Color("#FF2A18")
						dup.emission_energy_multiplier = 2.8
						mi.set_surface_override_material(s, dup)
		recolor_car_model(child, body_col, accent_col)

static func apply_ghost_material(root: Node) -> void:
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(GHOST_COL.r, GHOST_COL.g, GHOST_COL.b, 0.32)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.emission_enabled = true
	gmat.emission = GHOST_COL
	gmat.emission_energy_multiplier = 1.4
	gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_override_all_meshes(root, gmat)

static func _override_all_meshes(node: Node, mat: Material) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = mat
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_override_all_meshes(child, mat)
