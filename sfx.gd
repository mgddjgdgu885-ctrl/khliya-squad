class_name Sfx

const RATE := 22050
static var _c := {}

static func _noise(dur: float, alpha: float, decay: float, thump_hz: float, thump_mix: float) -> AudioStreamWAV:
	var n: int = int(RATE * dur)
	var d := PackedByteArray()
	d.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var y := 0.0
	for i in n:
		var t: float = float(i) / RATE
		var x: float = rng.randf() * 2.0 - 1.0
		y += alpha * (x - y)
		var env: float = exp(-t * decay)
		var th := 0.0
		if thump_hz > 0.0:
			th = sin(TAU * thump_hz * t * (1.0 - t * 0.6)) * exp(-t * decay * 0.6) * thump_mix
		var v: float = clampf((y * 1.6 + th) * env, -1.0, 1.0)
		d.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = d
	return w

static func get_clip(name: String) -> AudioStreamWAV:
	if _c.has(name):
		var cached: AudioStreamWAV = _c[name]
		return cached
	var w: AudioStreamWAV
	match name:
		"shot": w = _noise(0.30, 0.55, 14.0, 95.0, 0.6)
		"heavy": w = _noise(0.45, 0.35, 9.0, 70.0, 0.9)
		"small": w = _noise(0.18, 0.75, 22.0, 140.0, 0.4)
		"hit": w = _noise(0.07, 0.9, 45.0, 900.0, 0.3)
		"click": w = _noise(0.05, 0.95, 80.0, 0.0, 0.0)
		_: w = _noise(1.2, 0.12, 3.2, 45.0, 1.2)
	_c[name] = w
	return w

static func play(parent: Node, name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = get_clip(name)
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

static func play3d(parent: Node, name: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = get_clip(name)
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.max_distance = 90.0
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
