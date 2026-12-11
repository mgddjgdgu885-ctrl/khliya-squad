extends CharacterBody3D
class_name Player

signal died
signal hit_marker(head: bool)
signal damaged
signal ammo_changed(wname: String, mag: int, reserve: int, reloading: bool)
signal scoped(on: bool)

const GRAV := 20.0

var cam: Camera3D
var view: Node3D
var model: Node3D
var muzzle: Node3D
var flash: MeshInstance3D
var shape: CollisionShape3D
var cap: CapsuleShape3D
var hp := 100.0
var max_hp := 100.0
var dead := false
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var crouching := false
var aiming := false
var cur := 2
var mags: Array = []
var reserves: Array = []
var next_fire := 0.0
var reloading := false
var reload_end := 0.0
var reload_start := 0.0
var kick := 0.0
var swap_t := 1.0
var last_hit := -10.0
var shake := 0.0
var speed01 := 0.0
var bob := 0.0
var flash_off := 0.0
var was_scoped := false

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	cap = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	shape = CollisionShape3D.new()
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	cam = Camera3D.new()
	cam.position = Vector3(0, 1.62, 0)
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = float(Settings.prof().far)
	add_child(cam)
	cam.make_current()
	view = Node3D.new()
	view.position = Vector3(0.2, -0.22, -0.4)
	cam.add_child(view)
	reset_ammo()
	_build_model()
	_emit_ammo()

func reset_ammo() -> void:
	mags.clear()
	reserves.clear()
	for w in Weapons.ALL:
		mags.append(int(w.mag))
		reserves.append(int(w.reserve))
	reloading = false

func add_kill_ammo() -> void:
	var w: Dictionary = Weapons.ALL[cur]
	reserves[cur] = int(reserves[cur]) + maxi(1, int(w.mag) / 3)
	_emit_ammo()

func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	hp = max_hp
	dead = false
	cam.rotation.z = 0.0
	cam.position.y = 1.62
	reset_ammo()
	_emit_ammo()

func take_damage(d: float, _from: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - d)
	last_hit = Time.get_ticks_msec() / 1000.0
	shake = maxf(shake, 0.05)
	damaged.emit()
	if hp <= 0.0:
		dead = true
		Ctl.reset()
		died.emit()

func _physics_process(delta: float) -> void:
	if dead:
		cam.rotation.z = lerpf(cam.rotation.z, deg_to_rad(70.0), delta * 3.0)
		cam.position.y = lerpf(cam.position.y, 0.35, delta * 3.0)
		return
	var zoom: float = cam.fov / 70.0
	yaw -= Ctl.look.x * zoom
	pitch = clampf(pitch - Ctl.look.y * zoom, -80.0, 80.0)
	Ctl.look = Vector2.ZERO
	recoil = lerpf(recoil, 0.0, delta * 7.0)
	rotation.y = deg_to_rad(yaw)

	if Ctl.take("crouch"):
		crouching = not crouching
	var mv: Vector2 = Ctl.move
	var sprint: bool = mv.length() > 0.92 and mv.y > 0.5 and not crouching and not aiming
	var spd: float = 2.2 if crouching else (6.4 if sprint else 4.2)
	if aiming:
		spd *= 0.6
	var wd: Dictionary = Weapons.ALL[cur]
	spd *= float(wd.move)
	var dir: Vector3 = transform.basis * Vector3(mv.x, 0, -mv.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if is_on_floor():
		velocity.y = -0.5
		if Ctl.take("jump") and not crouching:
			velocity.y = 5.4
	else:
		velocity.y -= GRAV * delta
		Ctl.take("jump")
	move_and_slide()
	speed01 = lerpf(speed01, clampf(mv.length() * (1.0 if sprint else 0.6), 0.0, 1.0), delta * 10.0)

	var h: float = 1.2 if crouching else 1.8
	cap.height = lerpf(cap.height, h, delta * 10.0)
	shape.position.y = cap.height * 0.5
	bob += delta * speed01 * 10.0
	shake = lerpf(shake, 0.0, delta * 6.0)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.3
	cam.position = Vector3(sin(bob) * 0.015 * speed01, cap.height - 0.18 + sin(bob * 2.0) * 0.02 * speed01, 0) + sh
	cam.rotation.x = deg_to_rad(pitch + recoil)
	if global_position.y < -8.0:
		take_damage(999.0)

func _process(delta: float) -> void:
	if dead:
		view.visible = false
		return
	view.visible = true
	var now: float = Time.get_ticks_msec() / 1000.0
	var w: Dictionary = Weapons.ALL[cur]
	if Ctl.take("swap"):
		_switch((cur + 1) % Weapons.ALL.size())
		w = Weapons.ALL[cur]
	if Ctl.take("reload"):
		_start_reload(now)
	if Ctl.take("aim") and not reloading:
		aiming = not aiming
	if reloading and now >= reload_end:
		var take: int = mini(int(w.mag) - int(mags[cur]), int(reserves[cur]))
		mags[cur] = int(mags[cur]) + take
		reserves[cur] = int(reserves[cur]) - take
		reloading = false
		_emit_ammo()
	swap_t = minf(1.0, swap_t + delta * 3.5)

	var pressed: bool = Ctl.take("fire")
	var want: bool = Ctl.is_held("fire") if bool(w.auto) else pressed
	if want and not reloading and swap_t >= 1.0 and now >= next_fire:
		if int(mags[cur]) > 0:
			_fire(w, now)
		else:
			_start_reload(now)

	var tf: float = float(w.fov) if aiming else 70.0
	cam.fov = lerpf(cam.fov, tf, delta * 12.0)
	var sc: bool = aiming and str(w.cls) == "sniper" and absf(cam.fov - tf) < 4.0
	if sc != was_scoped:
		was_scoped = sc
		scoped.emit(sc)
	model.visible = not sc
	if flash.visible and now > flash_off:
		flash.visible = false
	_animate(delta, w)

func _emit_ammo() -> void:
	var w: Dictionary = Weapons.ALL[cur]
	ammo_changed.emit(str(w.name), int(mags[cur]), int(reserves[cur]), reloading)

func _switch(i: int) -> void:
	cur = i
	reloading = false
	swap_t = 0.0
	aiming = false
	_build_model()
	_emit_ammo()
	Sfx.play(self, "click", -6.0)

func _start_reload(now: float) -> void:
	var w: Dictionary = Weapons.ALL[cur]
	if reloading or int(mags[cur]) >= int(w.mag) or int(reserves[cur]) <= 0:
		return
	reloading = true
	aiming = false
	reload_start = now
	reload_end = now + float(w.reload)
	_emit_ammo()
	Sfx.play(self, "click", -3.0, 0.8)

func _animate(delta: float, w: Dictionary) -> void:
	kick = lerpf(kick, 0.0, delta * 12.0)
	var base: Vector3 = Vector3(0.0, -0.15, -0.33) if aiming else Vector3(0.2, -0.22, -0.4)
	var p: Vector3 = base
	p.x += sin(bob) * 0.012 * speed01
	p.y += absf(cos(bob)) * 0.012 * speed01 - (1.0 - swap_t) * 0.3
	p.z += kick * 0.06
	var rx: float = kick * 6.0
	if reloading:
		var pr: float = clampf((Time.get_ticks_msec() / 1000.0 - reload_start) / float(w.reload), 0.0, 1.0)
		var s: float = sin(pr * PI)
		p.y -= 0.18 * s
		rx -= 28.0 * s
	view.position = view.position.lerp(p, delta * 14.0)
	view.rotation.x = lerpf(view.rotation.x, deg_to_rad(rx), delta * 14.0)

func _fire(w: Dictionary, now: float) -> void:
	mags[cur] = int(mags[cur]) - 1
	next_fire = now + 60.0 / float(w.rpm)
	kick += 1.0
	recoil += float(w.recoil) * (0.6 if aiming else 1.0) * randf_range(0.7, 1.0)
	yaw += randf_range(-0.3, 0.3) * float(w.recoil) * 0.4
	var cls: String = str(w.cls)
	var clip := "shot"
	if cls == "pistol": clip = "small"
	elif cls == "lmg" or cls == "sniper" or cls == "shotgun": clip = "heavy"
	elif cls == "launcher": clip = "boom"
	Sfx.play(self, clip, -4.0)
	flash.visible = true
	var fs: float = randf_range(0.06, 0.12)
	flash.scale = Vector3(fs, fs, fs) / 0.08
	flash_off = now + 0.04
	_emit_ammo()
	var mp: Vector3 = muzzle.global_position
	var root: Node = get_parent()
	var fwd: Vector3 = -cam.global_transform.basis.z
	if cls == "launcher":
		var r := Rocket.new()
		root.add_child(r)
		r.global_position = mp
		r.vel = fwd * 55.0
		r.dmg = float(w.dmg)
		r.radius = float(w.radius)
		r.look_at(mp + fwd, Vector3.UP)
		return
	var spread: float = float(w.spread) * (0.35 if aiming else 1.0) * (1.4 if speed01 > 0.6 else 1.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = cam.global_position
	for i in int(w.pellets):
		var eb := Basis.from_euler(Vector3(deg_to_rad(randf_range(-spread, spread)), deg_to_rad(randf_range(-spread, spread)), 0.0))
		var d: Vector3 = cam.global_transform.basis * eb * Vector3(0, 0, -1)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * float(w.range), 5)
		var res: Dictionary = space.intersect_ray(q)
		var end: Vector3 = from + d * minf(float(w.range), 150.0)
		if not res.is_empty():
			end = res.position
			var col: Object = res.collider
			if col is Bot:
				var bot: Bot = col
				var head: bool = (end.y - bot.global_position.y) > 1.45
				bot.take_damage(float(w.dmg) * (2.2 if head else 1.0), end, d, head, true)
				hit_marker.emit(head)
				Sfx.play(self, "hit", -8.0, 1.5 if head else 1.0)
			else:
				FX.impact(root, end, res.normal)
		if i < 3:
			FX.tracer(root, mp, end)

# ---------------------------------------------------------------- view model
func _bx(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rough: float = 0.5, metal: float = 0.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = FX.mat(col, rough, metal)
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_model() -> void:
	if model != null:
		model.queue_free()
	model = Node3D.new()
	view.add_child(model)
	var w: Dictionary = Weapons.ALL[cur]
	var cls: String = str(w.cls)
	var L: float = float(w.len)
	var body: Color = w.color
	var dark := Color(0.07, 0.07, 0.08)
	var skin := Color(0.78, 0.60, 0.46)
	var sleeve := Color(0.20, 0.27, 0.18)
	_bx(model, Vector3(0.06, 0.09, L * 0.8), Vector3(0, 0, -L * 0.4), body, 0.4, 0.5)
	if cls == "launcher":
		var t := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = L * 1.1
		cm.material = FX.mat(dark, 0.4, 0.6)
		t.mesh = cm
		t.rotation_degrees = Vector3(90, 0, 0)
		t.position = Vector3(0, 0.03, -L * 0.5)
		model.add_child(t)
	else:
		var br := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.014
		cm2.bottom_radius = 0.014
		cm2.height = L * 0.5
		cm2.material = FX.mat(dark, 0.3, 0.6)
		br.mesh = cm2
		br.rotation_degrees = Vector3(90, 0, 0)
		br.position = Vector3(0, 0.012, -L * 1.05)
		model.add_child(br)
	_bx(model, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.09, -L * 0.18), dark, 0.5, 0.3, Vector3(15, 0, 0))
	if cls != "launcher" and cls != "shotgun":
		_bx(model, Vector3(0.05, 0.14, 0.07), Vector3(0, -0.1, -L * 0.45), dark, 0.5, 0.3)
	if cls != "pistol":
		_bx(model, Vector3(0.05, 0.1, 0.25), Vector3(0, -0.01, 0.1), body, 0.6)
	if cls == "sniper":
		var sc := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.02
		sm.bottom_radius = 0.02
		sm.height = 0.32
		sm.material = FX.mat(dark, 0.3, 0.6)
		sc.mesh = sm
		sc.rotation_degrees = Vector3(90, 0, 0)
		sc.position = Vector3(0, 0.085, -L * 0.45)
		model.add_child(sc)
	elif cls == "rifle" or cls == "smg":
		_bx(model, Vector3(0.03, 0.04, 0.05), Vector3(0, 0.075, -L * 0.45), dark, 0.3, 0.5)
	_bx(model, Vector3(0.07, 0.07, 0.09), Vector3(0, -0.09, -L * 0.2), skin, 0.8)
	_bx(model, Vector3(0.07, 0.07, 0.10), Vector3(0, -0.055, -L * 0.72), skin, 0.8)
	_bx(model, Vector3(0.085, 0.085, 0.5), Vector3(0.05, -0.15, -L * 0.2 + 0.3), sleeve, 0.9, 0.0, Vector3(6, 8, 0))
	_bx(model, Vector3(0.085, 0.085, 0.55), Vector3(-0.07, -0.14, -L * 0.72 + 0.3), sleeve, 0.9, 0.0, Vector3(4, -10, 0))
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.012, -L * 1.32)
	model.add_child(muzzle)
	flash = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.04
	fm.height = 0.08
	fm.radial_segments = 8
	fm.rings = 4
	fm.material = FX.unlit(Color(1.0, 0.8, 0.35))
	flash.mesh = fm
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(flash)

# ---------------------------------------------------------------- rocket
class Rocket extends Node3D:
	var vel := Vector3.ZERO
	var dmg := 140.0
	var radius := 6.0
	var life := 6.0
	var smoke_t := 0.0

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.06
		cm.height = 0.5
		cm.material = FX.mat(Color(0.3, 0.3, 0.28), 0.4, 0.5)
		mi.mesh = cm
		mi.rotation_degrees = Vector3(90, 0, 0)
		add_child(mi)

	func _physics_process(delta: float) -> void:
		life -= delta
		var from: Vector3 = global_position
		var to: Vector3 = from + vel * delta
		var q := PhysicsRayQueryParameters3D.create(from, to + vel.normalized() * 0.2, 1 | 4 | 8)
		var r: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			_explode(r.position)
			return
		global_position = to
		if life <= 0.0:
			_explode(global_position)
			return
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.06
			FX.burst(get_parent(), global_position, Color(0.7, 0.7, 0.7, 0.6), 2, 0.4, 0.3, 0.6, 0.0)

	func _explode(p: Vector3) -> void:
		var parent: Node = get_parent()
		FX.explosion(parent, p)
		Sfx.play3d(parent, "boom", p, 2.0)
		for b in get_tree().get_nodes_in_group("bots"):
			var bot: Bot = b
			if bot.dead or bot.team == 0:
				continue
			var dist: float = bot.global_position.distance_to(p)
			if dist < radius:
				var f: float = 1.0 - dist / radius
				bot.take_damage(dmg * f + 10.0, bot.global_position + Vector3.UP, (bot.global_position - p).normalized(), false, true)
		var pl: Node = get_tree().get_first_node_in_group("player")
		if pl != null:
			var pp: Player = pl
			var pd: float = pp.global_position.distance_to(p)
			if pd < radius:
				pp.take_damage(dmg * (1.0 - pd / radius) * 0.5)
			pp.shake = maxf(pp.shake, clampf(1.0 - pd / 40.0, 0.0, 1.0) * 0.4)
		queue_free()
