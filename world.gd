extends Node3D
class_name World

# Procedural military city with day/night, shadows, fog, wind-swayed grass and trees.
const P := 60.0
const B := 46.0
const R := 14.0
const N := 8
const OUT := 2
const RIVER := 3
const OFF := Vector3(-240.0, 0.0, -240.0)
const ROAD_TOP := 0.1
const SIDE_TOP := 0.16

var prof: Dictionary = {}
var rng := RandomNumberGenerator.new()
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hour := 14.0
var hours_per_sec := 0.02
var m := {}
var facades: Array = []
var leaf_mat: ShaderMaterial
var grass_mat: ShaderMaterial
var grass_mesh: ArrayMesh
var water_mi: MeshInstance3D

static func cell_c(ix: int, iy: int) -> Vector3:
	return Vector3((ix + 0.5) * P, 0.0, (iy + 0.5) * P) + OFF

static func inter(kx: int, ky: int) -> Vector3:
	return Vector3(kx * P, ROAD_TOP, ky * P) + OFF

func player_spawn() -> Vector3:
	return inter(4, 5) + Vector3(0, 0.4, 0)

func next_waypoint(from: Vector3) -> Vector3:
	var kx: int = clampi(roundi((from.x - OFF.x) / P), 0, N)
	var ky: int = clampi(roundi((from.z - OFF.z) / P), 0, N)
	var opts: Array = []
	if kx > 0: opts.append(Vector2i(kx - 1, ky))
	if kx < N: opts.append(Vector2i(kx + 1, ky))
	if ky > 0: opts.append(Vector2i(kx, ky - 1))
	if ky < N: opts.append(Vector2i(kx, ky + 1))
	var o: Vector2i = opts[randi() % opts.size()]
	return inter(o.x, o.y) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))

func random_spawn(away: Vector3, min_dist: float) -> Vector3:
	var best: Vector3 = inter(randi() % (N + 1), randi() % (N + 1))
	for i in 14:
		var p: Vector3 = inter(randi() % (N + 1), randi() % (N + 1))
		best = p
		if Vector2(p.x - away.x, p.z - away.z).length() > min_dist:
			break
	return best + Vector3(randf_range(-3, 3), 0.4, randf_range(-3, 3))

# ------------------------------------------------------------------ batching
class Batch:
	var tools := {}
	var cols: Array = []
	const ICO_V := [Vector3(-1, 1.618, 0), Vector3(1, 1.618, 0), Vector3(-1, -1.618, 0), Vector3(1, -1.618, 0),
		Vector3(0, -1, 1.618), Vector3(0, 1, 1.618), Vector3(0, -1, -1.618), Vector3(0, 1, -1.618),
		Vector3(1.618, 0, -1), Vector3(1.618, 0, 1), Vector3(-1.618, 0, -1), Vector3(-1.618, 0, 1)]
	const ICO_F := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]

	func _st(mat: Material) -> SurfaceTool:
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(mat)
			tools[mat] = st
		var r: SurfaceTool = tools[mat]
		return r

	func _quad(st: SurfaceTool, bl: Vector3, br: Vector3, upv: Vector3, n: Vector3, uw: float, uh: float) -> void:
		var tl: Vector3 = bl + upv
		var tr: Vector3 = br + upv
		var vs: Array = [bl, tl, tr, bl, tr, br]
		var us: Array = [Vector2(0, uh), Vector2(0, 0), Vector2(uw, 0), Vector2(0, uh), Vector2(uw, 0), Vector2(uw, uh)]
		for i in 6:
			st.set_normal(n)
			st.set_uv(us[i])
			st.add_vertex(vs[i])

	func box(c: Vector3, s: Vector3, mat: Material, b: Basis = Basis.IDENTITY, collide: bool = true, sides_only: bool = false) -> void:
		var st: SurfaceTool = _st(mat)
		var hx: float = s.x * 0.5
		var hy: float = s.y * 0.5
		var hz: float = s.z * 0.5
		var up := Vector3(0, s.y, 0)
		_quad(st, c + b * Vector3(-hx, -hy, hz), c + b * Vector3(hx, -hy, hz), b * up, b * Vector3(0, 0, 1), s.x / 3.0, s.y / 3.2)
		_quad(st, c + b * Vector3(hx, -hy, -hz), c + b * Vector3(-hx, -hy, -hz), b * up, b * Vector3(0, 0, -1), s.x / 3.0, s.y / 3.2)
		_quad(st, c + b * Vector3(hx, -hy, hz), c + b * Vector3(hx, -hy, -hz), b * up, b * Vector3(1, 0, 0), s.z / 3.0, s.y / 3.2)
		_quad(st, c + b * Vector3(-hx, -hy, -hz), c + b * Vector3(-hx, -hy, hz), b * up, b * Vector3(-1, 0, 0), s.z / 3.0, s.y / 3.2)
		if not sides_only:
			_quad(st, c + b * Vector3(-hx, hy, hz), c + b * Vector3(hx, hy, hz), b * Vector3(0, 0, -s.z), b * Vector3(0, 1, 0), s.x / 3.0, s.z / 3.0)
		if collide:
			cols.append([c, s, b])

	func _h3(p: Vector3, sd: int) -> float:
		var n: int = (int(p.x * 1000.0) * 73856093) ^ (int(p.y * 1000.0) * 19349663) ^ (int(p.z * 1000.0) * 83492791) ^ (sd * 374761393)
		return float(n & 0xffff) / 65535.0

	func ico(c: Vector3, sc: Vector3, mat: Material, sd: int, jitter: float = 0.35) -> void:
		var st: SurfaceTool = _st(mat)
		var vs: Array = []
		for v in ICO_V:
			var base: Vector3 = v
			var p: Vector3 = base.normalized() * 0.5
			p *= 1.0 + jitter * (_h3(p, sd) - 0.5)
			vs.append(p)
		for i in range(0, ICO_F.size(), 3):
			var a: Vector3 = vs[ICO_F[i]]
			var b2: Vector3 = vs[ICO_F[i + 1]]
			var c2: Vector3 = vs[ICO_F[i + 2]]
			var n: Vector3 = (c2 - a).cross(b2 - a)
			if n.dot(a + b2 + c2) < 0.0:
				var t: Vector3 = b2
				b2 = c2
				c2 = t
				n = -n
			n = Vector3(n.x / sc.x, n.y / sc.y, n.z / sc.z).normalized()
			for q in [a, b2, c2]:
				var pv: Vector3 = q
				st.set_normal(n)
				st.set_uv(Vector2(0.5, clampf(pv.y + 0.5, 0.0, 1.0)))
				st.add_vertex(c + pv * sc)

	func commit(parent: Node3D) -> void:
		if tools.is_empty():
			return
		var mesh := ArrayMesh.new()
		for k in tools:
			var st: SurfaceTool = tools[k]
			st.commit(mesh)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
		if cols.size() > 0:
			var sb := StaticBody3D.new()
			parent.add_child(sb)
			for cc in cols:
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				var sz: Vector3 = cc[1]
				bs.size = sz
				cs.shape = bs
				cs.transform = Transform3D(cc[2], cc[0])
				sb.add_child(cs)

# ------------------------------------------------------------------ materials
func _h(x: int, y: int) -> float:
	var n: int = x * 374761393 + y * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

func _facade(wall: Color, glass: Color, style: int) -> StandardMaterial3D:
	var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	var em := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var n: float = 0.9 + 0.1 * _h(x >> 1, y >> 1)
			var c := Color(wall.r * n, wall.g * n, wall.b * n, 1.0)
			var e := Color(0, 0, 0, 1)
			if style == 1 and (y % 8 == 0 or (x + ((y / 8) % 2) * 8) % 16 == 0):
				c = c * 0.8
				c.a = 1.0
			var win: bool = x >= 14 and x < 50 and y >= 18 and y < 52
			if style == 2:
				win = x >= 3 and x < 61 and y >= 3 and y < 61
			if win:
				var g: float = 0.7 + 0.5 * (1.0 - y / 64.0) + 0.1 * _h(x, y)
				c = Color(glass.r * g, glass.g * g, glass.b * g, 1.0)
				e = Color(1.0, 0.85, 0.55, 1.0)
			elif (x == 13 or x == 50 or y == 17 or y == 52) and style != 2:
				c = wall * 0.55
				c.a = 1.0
			img.set_pixel(x, y, c)
			em.set_pixel(x, y, e)
	img.generate_mipmaps()
	em.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.75
	mat.metallic_specular = 0.4
	mat.emission_enabled = true
	mat.emission_texture = ImageTexture.create_from_image(em)
	mat.emission_energy_multiplier = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if Settings.level == 0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	return mat

func _wind_mat(base: Color, tip: Color, strength: float, speed: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://wind.gdshader")
	sm.set_shader_parameter("base_color", base)
	sm.set_shader_parameter("tip_color", tip)
	sm.set_shader_parameter("strength", strength)
	sm.set_shader_parameter("speed", speed)
	return sm

func _make_mats() -> void:
	m["asphalt"] = FX.mat(Color(0.15, 0.15, 0.16), 0.55)
	m["side"] = FX.mat(Color(0.55, 0.55, 0.53), 0.9)
	m["sand"] = FX.mat(Color(0.76, 0.66, 0.45), 1.0)
	m["grass"] = FX.mat(Color(0.20, 0.34, 0.12), 1.0)
	m["line"] = FX.mat(Color(0.9, 0.75, 0.2), 0.6)
	m["roof"] = FX.mat(Color(0.30, 0.30, 0.30), 0.9)
	m["trunk"] = FX.mat(Color(0.30, 0.20, 0.10), 1.0)
	m["rock"] = FX.mat(Color(0.45, 0.43, 0.40), 1.0)
	m["metal"] = FX.mat(Color(0.25, 0.27, 0.30), 0.4, 0.7)
	m["crate"] = FX.mat(Color(0.40, 0.32, 0.20), 0.9)
	m["concrete"] = FX.mat(Color(0.60, 0.60, 0.58), 0.9)
	m["bed"] = FX.mat(Color(0.20, 0.18, 0.15), 1.0)
	m["mount"] = FX.mat(Color(0.38, 0.34, 0.30), 1.0)
	m["bulb"] = FX.unlit(Color(1.0, 0.92, 0.6))
	facades = [
		_facade(Color(0.72, 0.70, 0.66), Color(0.25, 0.35, 0.45), 0),
		_facade(Color(0.55, 0.30, 0.22), Color(0.20, 0.28, 0.35), 1),
		_facade(Color(0.30, 0.40, 0.50), Color(0.35, 0.50, 0.62), 2),
		_facade(Color(0.72, 0.60, 0.42), Color(0.20, 0.20, 0.20), 0),
		_facade(Color(0.30, 0.34, 0.24), Color(0.12, 0.15, 0.15), 0),
	]
	leaf_mat = _wind_mat(Color(0.08, 0.20, 0.05), Color(0.33, 0.50, 0.14), 0.08, 1.2)
	grass_mat = _wind_mat(Color(0.10, 0.24, 0.06), Color(0.45, 0.62, 0.20), 0.22, 1.6)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.10, 0.28, 0.36, 0.85)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.08
	wm.metallic = 0.3
	m["water"] = wm

func _make_grass_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 9:
		var ang: float = r.randf() * TAU
		var rad: float = r.randf() * 0.30
		var b := Vector3(cos(ang) * rad, 0, sin(ang) * rad)
		var h: float = 0.35 + r.randf() * 0.5
		var face: float = r.randf() * TAU
		var side := Vector3(-sin(face), 0, cos(face)) * 0.05
		var lean := Vector3(cos(face), 0, sin(face)) * 0.12
		var pts: Array = [b - side, b + side, b + lean + Vector3(0, h, 0)]
		var uvs: Array = [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)]
		for k in 3:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[k])
			st.add_vertex(pts[k])
	grass_mesh = st.commit()

# ------------------------------------------------------------------ environment
func _setup_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.56)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_density = float(prof.fog)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	if Settings.level >= 2:
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = bool(prof.shadows)
	sun.directional_shadow_max_distance = float(prof.shadow_dist)
	var splits: int = int(prof.splits)
	if splits <= 1:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	elif splits == 2:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.5
	add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(int(prof.shadow_size), true)
	_apply_time()

func _apply_time() -> void:
	var day: bool = hour >= 6.0 and hour < 18.0
	var t: float
	if day:
		t = (hour - 6.0) / 12.0
	else:
		t = ((hour - 18.0) if hour >= 18.0 else (hour + 6.0)) / 12.0
	var s: float = sin(t * PI)
	var elev: float = lerpf(8.0, 172.0, t)
	sun.rotation_degrees = Vector3(-elev, 30.0, 0.0)
	var day_f: float = clampf(s * 2.2, 0.0, 1.0) if day else 0.0
	if day:
		sun.light_energy = 0.35 + s * 1.0
		sun.light_color = Color(1.0, 0.55, 0.3).lerp(Color(1.0, 0.96, 0.88), clampf(s * 2.0, 0.0, 1.0))
	else:
		sun.light_energy = 0.12 + s * 0.25
		sun.light_color = Color(0.55, 0.65, 1.0)
	env.ambient_light_color = Color(0.10, 0.12, 0.20).lerp(Color(0.46, 0.50, 0.56), day_f)
	env.ambient_light_energy = lerpf(0.6, 1.0, day_f)
	var fog_c: Color = Color(0.05, 0.06, 0.10).lerp(Color(0.62, 0.70, 0.78), day_f)
	env.fog_light_color = fog_c
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.08).lerp(Color(0.22, 0.45, 0.80), day_f)
	sky_mat.sky_horizon_color = Color(0.05, 0.06, 0.12).lerp(Color(0.70, 0.78, 0.88), day_f)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color(0.04, 0.05, 0.05).lerp(Color(0.25, 0.30, 0.25), day_f)
	var night_f: float = 1.0 - day_f
	for f in facades:
		var fm: StandardMaterial3D = f
		fm.emission_energy_multiplier = night_f * 0.9

func _process(delta: float) -> void:
	hour += hours_per_sec * delta
	if hour >= 24.0:
		hour -= 24.0
	if sun != null:
		_apply_time()

# ------------------------------------------------------------------ build
func build(cb: Callable) -> void:
	prof = Settings.prof()
	rng.seed = 1337
	_make_mats()
	_make_grass_mesh()
	_setup_environment()
	var span: int = N + 2 * OUT
	var total: int = span * span
	var done := 0
	for iy in range(-OUT, N + OUT):
		for ix in range(-OUT, N + OUT):
			_build_cell(ix, iy)
			done += 1
			if done % 6 == 0:
				cb.call(float(done) / total * 0.85)
				await get_tree().process_frame
	_roads_and_river()
	cb.call(0.92)
	await get_tree().process_frame
	_mountains()
	_walls()
	cb.call(1.0)
	await get_tree().process_frame

func _build_cell(ix: int, iy: int) -> void:
	var in_city: bool = ix >= 0 and ix < N and iy >= 0 and iy < N
	var c: Vector3 = cell_c(ix, iy)
	var b := Batch.new()
	if iy == RIVER:
		if not in_city:
			var bm: Material = m["sand"] if ix < 0 else m["grass"]
			b.box(c + Vector3(0, -1.6, -(P / 2 - 3.5)), Vector3(P, 3.2, 7.0), bm)
			b.box(c + Vector3(0, -1.6, (P / 2 - 3.5)), Vector3(P, 3.2, 7.0), bm)
		b.commit(self)
		return
	if not in_city:
		_outskirt(b, ix, iy, c)
	else:
		_city_block(b, ix, iy, c)
	b.commit(self)

func _rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func _ri(a: int, b: int) -> int:
	return rng.randi_range(a, b)

# ---- outskirts
func _outskirt(b: Batch, ix: int, iy: int, c: Vector3) -> void:
	var desert: bool = ix < 0
	var gm: Material = m["sand"] if desert else m["grass"]
	b.box(c + Vector3(0, -1.6, 0), Vector3(P, 3.2, P), gm)
	if desert:
		for i in _ri(2, 4):
			_rock(b, c + Vector3(_rf(-26, 26), 0, _rf(-26, 26)), _rf(1.5, 4.0))
		for i in 2:
			b.ico(c + Vector3(_rf(-20, 20), -0.3, _rf(-20, 20)), Vector3(_rf(18, 32), _rf(2.5, 4.5), _rf(18, 32)), m["sand"], _ri(0, 9), 0.25)
	else:
		var n: int = int(prof.forest_trees) + _ri(0, 2)
		for i in n:
			_tree(b, c + Vector3(_rf(-27, 27), 0, _rf(-27, 27)), _rf(0.8, 1.5))
		_grass(c, P / 2 - 3, P / 2 - 3, int(prof.out_tufts), 0.0)
		if _ri(0, 2) == 0:
			_rock(b, c + Vector3(_rf(-20, 20), 0, _rf(-20, 20)), _rf(2.0, 4.0))

func _tree(b: Batch, p: Vector3, s: float) -> void:
	b.box(p + Vector3(0, 1.2 * s, 0), Vector3(0.4 * s, 2.4 * s, 0.4 * s), m["trunk"])
	b.ico(p + Vector3(0, 3.2 * s, 0), Vector3(2.6 * s, 2.2 * s, 2.6 * s), leaf_mat, _ri(0, 9), 0.4)
	b.ico(p + Vector3(0.2 * s, 4.4 * s, 0), Vector3(1.7 * s, 1.5 * s, 1.7 * s), leaf_mat, _ri(0, 9), 0.35)

func _rock(b: Batch, p: Vector3, s: float) -> void:
	b.ico(p + Vector3(0, s * 0.2, 0), Vector3(s * 1.4, s * 0.9, s * 1.2), m["rock"], _ri(0, 9), 0.5)
	b.box(p + Vector3(0, s * 0.2, 0), Vector3(s * 0.9, s * 0.6, s * 0.8), m["rock"], Basis.IDENTITY, true, true)

func _grass(c: Vector3, hx: float, hz: float, count: int, y: float) -> void:
	if count <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = count
	for i in count:
		var pos := Vector3(c.x + _rf(-hx, hx), y, c.z + _rf(-hz, hz))
		var bas := Basis(Vector3.UP, _rf(0.0, TAU)).scaled(Vector3.ONE * _rf(0.7, 1.35))
		mm.set_instance_transform(i, Transform3D(bas, pos))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = grass_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(prof.grass_dist)
	add_child(mi)

# ---- city
func _zone(ix: int, iy: int) -> String:
	if ix >= 6 and iy >= 5: return "military"
	if ix <= 1: return "desert"
	if (ix * 7 + iy * 3) % 9 == 0: return "park"
	if iy >= 4 and ix >= 2 and ix <= 5: return "downtown"
	return "residential"

func _city_block(b: Batch, ix: int, iy: int, c: Vector3) -> void:
	var z: String = _zone(ix, iy)
	var gm: Material = m["side"]
	if z == "desert": gm = m["sand"]
	elif z == "park": gm = m["grass"]
	b.box(c + Vector3(0, SIDE_TOP - 1.6, 0), Vector3(B, 3.2, B), gm)
	match z:
		"downtown": _lots(b, c, 5, 12, 1.0, false, 2)
		"residential": _lots(b, c, 1, 3, 0.95, true, _ri(0, 1))
		"desert":
			_lots(b, c, 1, 1, 0.6, true, 3)
			for i in 3:
				_rock(b, c + Vector3(_rf(-20, 20), SIDE_TOP, _rf(-20, 20)), _rf(1.2, 3.0))
		"park": _park(b, c)
		"military": _military(b, c)
	_lamps(b, c)
	for i in int(prof.cars):
		_car(b, c)
	for i in 4:
		_cover(b, c)

func _lots(b: Batch, c: Vector3, min_f: int, max_f: int, fill: float, ramps: bool, fac: int) -> void:
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			if rng.randf() > fill:
				continue
			var p: Vector3 = c + Vector3(sx * 11.5 + _rf(-1, 1), 0, sz * 11.5 + _rf(-1, 1))
			var floors: int = _ri(min_f, max_f)
			var rp: bool = ramps and floors <= 2 and rng.randf() < 0.5
			_building(b, p, _rf(13, 18), _rf(13, 18), floors, facades[fac], rp)

func _building(b: Batch, pos: Vector3, w: float, d: float, floors: int, fac: Material, ramp: bool) -> void:
	var h: float = floors * 3.2
	b.box(Vector3(pos.x, SIDE_TOP + h * 0.5, pos.z), Vector3(w, h, d), fac, Basis.IDENTITY, true, true)
	b.box(Vector3(pos.x, SIDE_TOP + h + 0.15, pos.z), Vector3(w + 0.3, 0.3, d + 0.3), m["roof"])
	if ramp:
		_ramp(b, pos, w, d, h + 0.3)
	elif floors >= 3:
		b.box(Vector3(pos.x + _rf(-w / 3, w / 3), SIDE_TOP + h + 0.9, pos.z + _rf(-d / 3, d / 3)), Vector3(2, 1.2, 2), m["metal"])

func _ramp(b: Batch, pos: Vector3, w: float, d: float, top_h: float) -> void:
	var ang: float = deg_to_rad(28.0)
	var length: float = top_h / sin(ang)
	var bas := Basis(Vector3.RIGHT, -ang)
	var zend: float = pos.z + d * 0.5 - 0.4
	var zmid: float = zend - length * cos(ang) * 0.5
	var x: float = pos.x + w * 0.5 + 1.1
	var top_mid := Vector3(x, SIDE_TOP + top_h * 0.5, zmid)
	var n: Vector3 = bas * Vector3.UP
	b.box(top_mid - n * 0.15, Vector3(2.0, 0.3, length), m["concrete"], bas)

func _park(b: Batch, c: Vector3) -> void:
	_grass(c, B / 2 - 1, B / 2 - 1, int(prof.park_tufts), SIDE_TOP)
	var n: int = mini(_ri(6, 10), int(prof.forest_trees) * 2 + 2)
	for i in n:
		_tree(b, c + Vector3(_rf(-20, 20), SIDE_TOP, _rf(-20, 20)), _rf(0.9, 1.4))
	for i in 2:
		b.box(c + Vector3(_rf(-12, 12), SIDE_TOP + 0.4, _rf(-12, 12)), Vector3(2.0, 0.5, 0.6), m["metal"])

func _military(b: Batch, c: Vector3) -> void:
	for s in [-1, 1]:
		for k in [-1, 1]:
			b.box(Vector3(c.x + k * 14.5, SIDE_TOP + 1.3, c.z + s * 22.5), Vector3(17, 2.6, 0.8), m["concrete"])
			b.box(Vector3(c.x + s * 22.5, SIDE_TOP + 1.3, c.z + k * 14.5), Vector3(0.8, 2.6, 17), m["concrete"])
	_building(b, c + Vector3(0, 0, -6), 28.0, 12.0, 2, facades[4], false)
	_building(b, c + Vector3(-9, 0, 12), 14.0, 8.0, 1, facades[4], true)
	_building(b, c + Vector3(16, 0, 16), 4.0, 4.0, 4, facades[4], false)
	b.box(c + Vector3(16, SIDE_TOP + 12.8 + 0.55, 16), Vector3(6.5, 0.4, 6.5), m["roof"])
	for i in _ri(5, 8):
		var s: float = _rf(1.1, 1.7)
		b.box(c + Vector3(_rf(-18, 18), SIDE_TOP + s / 2, _rf(-18, 18)), Vector3(s, s, s), m["crate"], Basis(Vector3.UP, _rf(0, 1.5)))
	for i in 3:
		b.box(c + Vector3(_rf(-16, 16), SIDE_TOP + 0.5, _rf(-16, 16)), Vector3(3, 1, 1.2), m["sand"], Basis(Vector3.UP, _rf(0, 3.1)))

func _lamps(b: Batch, c: Vector3) -> void:
	var n: int = int(prof.lamps)
	for i in n:
		var sx: float = 1.0 if (i % 2 == 0) else -1.0
		var sz: float = 1.0 if i < 2 else -1.0
		if n == 2:
			sz = sx
		var p := Vector3(c.x + sx * 21.5, 0, c.z + sz * 21.5)
		b.box(Vector3(p.x, SIDE_TOP + 2.0, p.z), Vector3(0.14, 4.0, 0.14), m["metal"])
		b.box(Vector3(p.x, SIDE_TOP + 4.1, p.z), Vector3(0.45, 0.25, 0.45), m["bulb"], Basis.IDENTITY, false)

const CAR_COLS := [Color(0.7, 0.7, 0.72), Color(0.15, 0.2, 0.35), Color(0.5, 0.1, 0.1), Color(0.2, 0.25, 0.2), Color(0.8, 0.75, 0.6)]

func _car(b: Batch, c: Vector3) -> void:
	var side: int = _ri(0, 3)
	var along: float = _rf(-17, 17)
	var p: Vector3
	var yaw: float = 0.0
	match side:
		0: p = c + Vector3(25.2, 0, along)
		1: p = c + Vector3(-25.2, 0, along)
		2:
			p = c + Vector3(along, 0, 25.2)
			yaw = PI / 2
		_:
			p = c + Vector3(along, 0, -25.2)
			yaw = PI / 2
	var bas := Basis(Vector3.UP, yaw)
	var col: Color = CAR_COLS[_ri(0, CAR_COLS.size() - 1)]
	b.box(p + Vector3(0, ROAD_TOP + 0.65, 0), Vector3(1.9, 0.7, 4.2), FX.mat(col, 0.25, 0.5), bas)
	b.box(p + bas * Vector3(0, ROAD_TOP + 1.25, 0.2), Vector3(1.7, 0.6, 2.2), FX.mat(Color(0.12, 0.16, 0.2), 0.1, 0.3), bas, false)

func _cover(b: Batch, c: Vector3) -> void:
	var p: Vector3
	if rng.randf() < 0.5:
		p = Vector3(c.x + _rf(-20, 20), 0, c.z + (1.0 if rng.randf() < 0.5 else -1.0) * _rf(19.5, 22))
	else:
		p = Vector3(c.x + (1.0 if rng.randf() < 0.5 else -1.0) * _rf(19.5, 22), 0, c.z + _rf(-20, 20))
	var bas := Basis(Vector3.UP, _rf(0, 3.1))
	if rng.randf() < 0.5:
		b.box(Vector3(p.x, SIDE_TOP + 0.45, p.z), Vector3(3, 0.9, 0.7), m["concrete"], bas)
	else:
		b.box(Vector3(p.x, SIDE_TOP + 0.6, p.z), Vector3(1.2, 1.2, 1.2), m["crate"], bas)

# ---- roads / river
func _roads_and_river() -> void:
	var b := Batch.new()
	var len: float = N * P + R
	var cx: float = OFF.x + N * P * 0.5
	for ky in range(0, N + 1):
		var z: float = ky * P + OFF.z
		b.box(Vector3(cx, ROAD_TOP - 1.6, z), Vector3(len, 3.2, R), m["asphalt"])
		for sx in N:
			b.box(Vector3((sx + 0.5) * P + OFF.x, ROAD_TOP + 0.015, z), Vector3(P - R, 0.03, 0.25), m["line"], Basis.IDENTITY, false)
	for kx in range(0, N + 1):
		for sy in N:
			var x: float = kx * P + OFF.x
			var z: float = (sy + 0.5) * P + OFF.z
			if sy == RIVER:
				_bridge(b, x, z)
				continue
			b.box(Vector3(x, ROAD_TOP - 1.6, z), Vector3(R, 3.2, P), m["asphalt"])
			b.box(Vector3(x, ROAD_TOP + 0.015, z), Vector3(0.25, 0.03, P - R), m["line"], Basis.IDENTITY, false)
	var w: float = (N + 2 * OUT) * P
	var rz: float = (RIVER + 0.5) * P + OFF.z
	b.box(Vector3(cx, -3.2, rz), Vector3(w, 0.4, B), m["bed"])
	b.commit(self)
	water_mi = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, 0.1, B)
	bm.material = m["water"]
	water_mi.mesh = bm
	water_mi.position = Vector3(cx, -1.05, rz)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mi)

func _bridge(b: Batch, x: float, z: float) -> void:
	b.box(Vector3(x, ROAD_TOP - 0.4, z), Vector3(R, 0.8, B), m["asphalt"])
	for s in [-1, 1]:
		b.box(Vector3(x + s * (R / 2 - 0.15), ROAD_TOP + 0.55, z), Vector3(0.3, 1.1, B), m["concrete"])
		b.box(Vector3(x + s * 4.0, -1.5, z), Vector3(2, 3, 2), m["concrete"])

func _mountains() -> void:
	var b := Batch.new()
	var n := 22
	for i in n:
		var a: float = i * TAU / n + _rf(-0.1, 0.1)
		var r: float = _rf(400, 470)
		var sc := Vector3(_rf(110, 180), _rf(60, 130), _rf(110, 180))
		b.ico(Vector3(cos(a) * r, sc.y * 0.1, sin(a) * r), sc, m["mount"], i % 5, 0.5)
	b.commit(self)

func _walls() -> void:
	var h: float = (N * 0.5 + OUT) * P
	var sb := StaticBody3D.new()
	add_child(sb)
	for i in 4:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var ns: bool = i < 2
		var s: float = 1.0 if i % 2 == 0 else -1.0
		bs.size = Vector3(h * 2 + 4, 50, 2) if ns else Vector3(2, 50, h * 2 + 4)
		cs.shape = bs
		cs.position = Vector3(0, 25, s * h) if ns else Vector3(s * h, 25, 0)
		sb.add_child(cs)
