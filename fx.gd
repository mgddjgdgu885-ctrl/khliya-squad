class_name FX

static var _mats := {}

static func mat(c: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [c.to_html(true), rough, metal]
	if _mats.has(key):
		var cached: StandardMaterial3D = _mats[key]
		return cached
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if Settings.level == 0:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_mats[key] = m
	return m

static func unlit(c: Color) -> StandardMaterial3D:
	var key := "U_%s" % c.to_html(true)
	if _mats.has(key):
		var cached: StandardMaterial3D = _mats[key]
		return cached
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m

static func burst(parent: Node, pos: Vector3, color: Color, amount: int, speed: float, size: float, life: float, grav: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -9.8 * grav, 0.0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = unlit(color)
	p.mesh = sm
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

static func impact(parent: Node, pos: Vector3, normal: Vector3) -> void:
	burst(parent, pos + normal * 0.03, Color(0.7, 0.68, 0.62), 6, 2.2, 0.07, 0.45, 0.6)

static func blood(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.5, 0.08, 0.06), 6, 2.5, 0.06, 0.4, 1.5)

static func explosion(parent: Node, pos: Vector3) -> void:
	burst(parent, pos + Vector3.UP * 0.3, Color(1.0, 0.55, 0.15), 28, 7.0, 0.7, 0.55, 0.0)
	burst(parent, pos + Vector3.UP * 0.6, Color(0.25, 0.25, 0.25, 0.85), 22, 3.0, 1.4, 1.8, -0.05)
	burst(parent, pos, Color(0.25, 0.2, 0.15), 18, 9.0, 0.18, 1.0, 1.2)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 6.0
	l.omni_range = 18.0
	parent.add_child(l)
	l.global_position = pos + Vector3.UP
	parent.get_tree().create_timer(0.15).timeout.connect(l.queue_free)

static func tracer(parent: Node, a: Vector3, b: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var d: float = a.distance_to(b)
	if d < 0.5:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, d)
	bm.material = unlit(Color(1.0, 0.85, 0.5))
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var up := Vector3.UP
	if absf((b - a).normalized().dot(Vector3.UP)) > 0.95:
		up = Vector3.RIGHT
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, up)
	parent.get_tree().create_timer(0.05).timeout.connect(mi.queue_free)
