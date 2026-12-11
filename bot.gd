extends CharacterBody3D
class_name Bot

# team: 0 = blue (allies of the player), 1 = red (enemies)
var team := 1
var hp := 100.0
var dead := false
var world: World
var player: Player
var target: Node3D = null
var tgt_is_player := false
var seeing := false
var wp := Vector3.ZERO
var has_wp := false
var think_t := 0.0
var next_shot := 0.0
var burst := 0
var burst_pause := 0.0
var seen_t := -99.0
var react_start := 0.0
var accuracy := 0.38
var dmg := 8.0
var reaction := 0.7
var anim := 0.0
var last_pos := Vector3.ZERO
var avoid_until := 0.0
var avoid_dir := 1.0
var alert_pos := Vector3.ZERO
var alert_until := 0.0
var strafe_seed := 0.0
var target_point := Vector3.ZERO
var parts := {}
var shapes := {}
var variant := 0
static var corpses: Array = []
const VIEW := 70.0

func setup(t: int, diff: int, w: World, p: Player) -> void:
	team = t
	world = w
	player = p
	variant = randi() % 6
	match diff:
		0:
			accuracy = 0.22
			dmg = 6.0
			reaction = 1.2
		2:
			accuracy = 0.55
			dmg = 10.0
			reaction = 0.35
		_:
			accuracy = 0.38
			dmg = 8.0
			reaction = 0.7
	strafe_seed = randf() * 10.0

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _ready() -> void:
	add_to_group("bots")
	collision_layer = 4 if team == 1 else 8
	collision_mask = 1
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	rotation.y = randf() * TAU
	_build()
	last_pos = global_position

func _pivot(n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	add_child(p)
	return p

func _box(parent: Node3D, size: Vector3, off: Vector3, col: Color, rough: float = 0.8, metal: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = FX.mat(col, rough, metal)
	mi.mesh = bm
	mi.position = off
	parent.add_child(mi)

func _build() -> void:
	var uni: Color
	var vest: Color
	var hel: Color
	if team == 0:
		uni = Color(0.16 + 0.04 * (variant % 2), 0.26, 0.38)
		vest = Color(0.10, 0.14, 0.20)
		hel = Color(0.12, 0.20, 0.30)
	else:
		uni = Color(0.45, 0.36 + 0.05 * (variant % 2), 0.20)
		vest = Color(0.25, 0.20, 0.12)
		hel = Color(0.30, 0.24, 0.14)
	var skin := Color(0.78, 0.60, 0.46)
	var blk := Color(0.08, 0.08, 0.08)

	var torso := _pivot("torso", Vector3(0, 1.2, 0))
	_box(torso, Vector3(0.42, 0.56, 0.24), Vector3.ZERO, uni)
	_box(torso, Vector3(0.46, 0.40, 0.28), Vector3(0, 0.04, 0), vest)
	if variant % 2 == 0:
		_box(torso, Vector3(0.30, 0.40, 0.15), Vector3(0, 0.06, 0.2), vest)
	_box(torso, Vector3(0.07, 0.10, 0.80), Vector3(0.05, 0.02, -0.45), blk, 0.4, 0.5)
	_box(torso, Vector3(0.03, 0.03, 0.25), Vector3(0.05, 0.0, -0.95), blk, 0.4, 0.5)
	parts["torso"] = torso
	shapes["torso"] = [Vector3(0.42, 0.56, 0.24), Vector3.ZERO]

	var head := _pivot("head", Vector3(0, 1.58, 0))
	var hm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = FX.mat(skin, 0.8)
	hm.mesh = sm
	head.add_child(hm)
	_box(head, Vector3(0.27, 0.16, 0.29), Vector3(0, 0.07, 0), hel, 0.35, 0.1)
	if variant % 3 != 0:
		_box(head, Vector3(0.20, 0.08, 0.04), Vector3(0, -0.03, -0.1), blk)
	parts["head"] = head
	shapes["head"] = [Vector3(0.24, 0.3, 0.26), Vector3(0, 0.03, 0)]

	for side in [-1, 1]:
		var n: String = "armL" if side < 0 else "armR"
		var a := _pivot(n, Vector3(0.29 * side, 1.42, 0))
		a.rotation_degrees = Vector3(65.0 if side < 0 else 72.0, -14.0 * side, 0)
		_box(a, Vector3(0.12, 0.5, 0.12), Vector3(0, -0.24, 0), uni)
		_box(a, Vector3(0.10, 0.10, 0.10), Vector3(0, -0.52, 0), blk)
		parts[n] = a
		shapes[n] = [Vector3(0.12, 0.58, 0.12), Vector3(0, -0.28, 0)]
	for side in [-1, 1]:
		var n2: String = "legL" if side < 0 else "legR"
		var l := _pivot(n2, Vector3(0.11 * side, 0.86, 0))
		_box(l, Vector3(0.16, 0.8, 0.18), Vector3(0, -0.4, 0), uni)
		_box(l, Vector3(0.17, 0.14, 0.27), Vector3(0, -0.77, -0.04), blk)
		parts[n2] = l
		shapes[n2] = [Vector3(0.17, 0.84, 0.2), Vector3(0, -0.42, 0)]

func _physics_process(delta: float) -> void:
	if dead:
		return
	var now: float = _now()
	if now >= think_t:
		think_t = now + 0.25 + randf() * 0.1
		_think(now)
	_move(delta, now)
	_shoot(now)
	var d: Vector3 = global_position - last_pos
	d.y = 0
	var spd: float = d.length() / maxf(0.0001, delta)
	last_pos = global_position
	anim += spd * delta * 3.2
	var s01: float = clampf(spd / 4.0, 0.0, 1.0)
	var a: float = sin(anim) * 38.0 * s01
	var ll: Node3D = parts["legL"]
	var lr: Node3D = parts["legR"]
	ll.rotation_degrees.x = a
	lr.rotation_degrees.x = -a

func _eye() -> Vector3:
	return global_position + Vector3(0, 1.55, 0)

func _clear(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_eye(), p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _think(now: float) -> void:
	var best: float = VIEW * VIEW
	var found := false
	var nb: Node3D = null
	var is_pl := false
	var tp := Vector3.ZERO
	if team == 1 and player != null and not player.dead:
		var p: Vector3 = player.global_position + Vector3(0, 1.3, 0)
		var d2: float = (p - _eye()).length_squared()
		if d2 < best and _clear(p):
			best = d2
			found = true
			is_pl = true
			tp = p
	for o in get_tree().get_nodes_in_group("bots"):
		var ob: Bot = o
		if ob == self or ob.dead or ob.team == team:
			continue
		var p2: Vector3 = ob.global_position + Vector3(0, 1.3, 0)
		var d3: float = (p2 - _eye()).length_squared()
		if d3 < best and _clear(p2):
			best = d3
			found = true
			is_pl = false
			nb = ob
			tp = p2
	if found:
		if not seeing:
			react_start = now
		seeing = true
		tgt_is_player = is_pl
		target = nb
		target_point = tp
		seen_t = now
	elif now - seen_t > 2.5:
		seeing = false
	if not seeing:
		if now < alert_until:
			wp = alert_pos
			has_wp = true
		elif not has_wp or Vector2(global_position.x - wp.x, global_position.z - wp.z).length() < 3.0:
			wp = world.next_waypoint(global_position)
			has_wp = true

func _face(to: Vector3, delta: float, rate: float) -> void:
	to.y = 0
	if to.length_squared() < 0.001:
		return
	var ang: float = atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, ang, clampf(delta * rate, 0.0, 1.0))

func _move(delta: float, now: float) -> void:
	var dir := Vector3.ZERO
	var speed := 3.3
	if seeing and now - seen_t < 1.5:
		var to: Vector3 = target_point - global_position
		to.y = 0
		var dist: float = to.length()
		if dist > 0.1:
			_face(to, delta, 9.0)
		var right: Vector3 = to.normalized().cross(Vector3.UP)
		var strafe: float = sin(now * 0.8 + strafe_seed) * 0.8
		if dist > 28.0:
			dir = to.normalized()
		elif dist < 10.0:
			dir = -to.normalized() * 0.8
		dir += right * strafe
		speed = 3.6
	elif has_wp:
		var to2: Vector3 = wp - global_position
		to2.y = 0
		if to2.length() > 0.5:
			dir = to2.normalized()
			_face(to2, delta, 6.0)
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
		if now < avoid_until:
			dir = dir.rotated(Vector3.UP, deg_to_rad(60.0 * avoid_dir))
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	if get_slide_collision_count() > 0 and dir.length_squared() > 0.01:
		for i in get_slide_collision_count():
			var n: Vector3 = get_slide_collision(i).get_normal()
			if absf(n.y) < 0.5:
				avoid_until = now + 0.8
				avoid_dir = -1.0 if randf() < 0.5 else 1.0
				if not seeing:
					has_wp = false
				break
	if global_position.y < -8.0:
		global_position = world.random_spawn(global_position, 20.0)
		velocity = Vector3.ZERO

func _shoot(now: float) -> void:
	if not seeing or now - seen_t > 0.6:
		burst = 0
		return
	if now - react_start < reaction:
		return
	if burst <= 0:
		if now >= burst_pause:
			burst = randi_range(3, 5)
		return
	if now < next_shot:
		return
	next_shot = now + 0.12
	burst -= 1
	if burst == 0:
		burst_pause = now + randf_range(0.6, 1.4)
	_fire_once()

func _fire_once() -> void:
	var muzzle: Vector3 = global_position + Vector3(0, 1.3, 0) + (-global_transform.basis.z) * 1.0
	var tp: Vector3 = target_point
	if tgt_is_player and player != null:
		tp = player.global_position + Vector3(0, 1.3, 0)
	elif target != null and is_instance_valid(target):
		var tb: Bot = target
		if tb.dead:
			seeing = false
			return
		tp = tb.global_position + Vector3(0, 1.3, 0)
	var dist: float = muzzle.distance_to(tp)
	var chance: float = accuracy * clampf(1.15 - dist / VIEW * 0.7, 0.0, 1.0)
	var hit: bool = randf() < chance
	var end: Vector3 = tp if hit else tp + Vector3(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8), randf_range(-1.8, 1.8))
	var root: Node = get_parent()
	FX.tracer(root, muzzle, end)
	Sfx.play3d(root, "shot", muzzle, -6.0, 0.95)
	var dirv: Vector3 = (tp - muzzle).normalized()
	if hit:
		if tgt_is_player and player != null:
			player.take_damage(dmg, global_position)
		elif target != null and is_instance_valid(target):
			var tb2: Bot = target
			tb2.take_damage(dmg, tp, dirv, false, false)
	else:
		FX.impact(root, end, -dirv)

func take_damage(d: float, point: Vector3, dir: Vector3, head: bool, from_player: bool) -> void:
	if dead:
		return
	hp -= d
	FX.blood(get_parent(), point)
	if not seeing:
		alert_pos = point - dir.normalized() * 12.0
		alert_pos.y = global_position.y
		alert_until = _now() + 5.0
	if hp <= 0.0:
		_die(d, point, dir, head, from_player)

func _die(d: float, point: Vector3, dir: Vector3, head: bool, from_player: bool) -> void:
	dead = true
	remove_from_group("bots")
	collision_layer = 0
	var holder := Node3D.new()
	holder.name = "Ragdoll"
	var root: Node = get_parent()
	root.add_child(holder)
	var bodies := {}
	for n in ["torso", "head", "armL", "armR", "legL", "legR"]:
		var node: Node3D = parts[n]
		var xf: Transform3D = node.global_transform
		var rb := RigidBody3D.new()
		rb.mass = 14.0 if n == "torso" else (4.0 if n == "head" else (3.0 if n.begins_with("arm") else 8.0))
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.linear_damp = 0.3
		rb.angular_damp = 0.6
		holder.add_child(rb)
		rb.global_transform = xf
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sh: Array = shapes[n]
		bs.size = sh[0]
		cs.shape = bs
		cs.position = sh[1]
		rb.add_child(cs)
		node.reparent(rb)
		bodies[n] = rb
	var trb: RigidBody3D = bodies["torso"]
	for n in ["head", "armL", "armR", "legL", "legR"]:
		var rb2: RigidBody3D = bodies[n]
		var j := PinJoint3D.new()
		holder.add_child(j)
		j.global_position = rb2.global_position
		j.node_a = trb.get_path()
		j.node_b = rb2.get_path()
	var all: Array = bodies.values()
	for i in all.size():
		for k in range(i + 1, all.size()):
			var ra: RigidBody3D = all[i]
			var rbk: RigidBody3D = all[k]
			ra.add_collision_exception_with(rbk)
	var imp: Vector3 = dir.normalized() * clampf(4.0 + d * 0.12, 4.0, 22.0) + Vector3.UP * 2.5
	trb.apply_central_impulse(imp)
	trb.apply_impulse(imp * 0.3, point - trb.global_position)
	corpses.append(holder)
	while corpses.size() > maxi(1, int(Settings.prof().ragdolls)):
		var old: Node = corpses.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	root.get_tree().create_timer(12.0).timeout.connect(holder.queue_free)
	var main: Node = get_tree().current_scene
	if main != null and main.has_method("on_bot_killed"):
		main.call("on_bot_killed", team, from_player, head)
	queue_free()
