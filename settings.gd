class_name Settings

static var level := 0
static var auto := true
static var fps := 30
static var diff := 1
static var coins := 0
static var kills_total := 0

const PROFILES := [
	{"name": "LOW", "shadows": true, "shadow_size": 1024, "shadow_dist": 22.0, "splits": 1, "far": 130.0, "grass_dist": 38.0, "fog": 0.009, "enemies": 5, "allies": 2, "park_tufts": 120, "out_tufts": 40, "forest_trees": 4, "ragdolls": 4, "lamps": 2, "cars": 1, "scale": 0.7},
	{"name": "MEDIUM", "shadows": true, "shadow_size": 2048, "shadow_dist": 40.0, "splits": 2, "far": 220.0, "grass_dist": 55.0, "fog": 0.007, "enemies": 8, "allies": 3, "park_tufts": 300, "out_tufts": 110, "forest_trees": 8, "ragdolls": 8, "lamps": 4, "cars": 2, "scale": 0.85},
	{"name": "HIGH", "shadows": true, "shadow_size": 4096, "shadow_dist": 70.0, "splits": 2, "far": 320.0, "grass_dist": 80.0, "fog": 0.005, "enemies": 12, "allies": 5, "park_tufts": 700, "out_tufts": 260, "forest_trees": 14, "ragdolls": 14, "lamps": 4, "cars": 3, "scale": 1.0},
	{"name": "ULTRA", "shadows": true, "shadow_size": 4096, "shadow_dist": 110.0, "splits": 4, "far": 450.0, "grass_dist": 120.0, "fog": 0.004, "enemies": 18, "allies": 6, "park_tufts": 1400, "out_tufts": 520, "forest_trees": 22, "ragdolls": 24, "lamps": 4, "cars": 4, "scale": 1.0},
]

static func prof() -> Dictionary:
	var p: Dictionary = PROFILES[level]
	return p

static func detect() -> int:
	if OS.has_feature("android"):
		var info: Dictionary = OS.get_memory_info()
		var phys: int = int(info.get("physical", -1))
		if phys <= 0:
			return 0
		var mb: int = phys / 1048576
		if mb <= 3300:
			return 0
		if mb <= 6000:
			return 1
		if mb <= 10000:
			return 2
		return 3
	return 2

static func load_all() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		var q: int = int(cf.get_value("g", "q", -1))
		auto = q < 0
		level = q if q >= 0 else 0
		fps = int(cf.get_value("g", "fps", 30))
		diff = int(cf.get_value("g", "diff", 1))
		coins = int(cf.get_value("g", "coins", 0))
		kills_total = int(cf.get_value("g", "kills", 0))
		Loc.idx = int(cf.get_value("g", "lang", Loc.default_lang()))
	else:
		Loc.idx = Loc.default_lang()
	if auto:
		level = detect()
	Engine.max_fps = fps

static func save_all() -> void:
	var cf := ConfigFile.new()
	cf.set_value("g", "q", -1 if auto else level)
	cf.set_value("g", "fps", fps)
	cf.set_value("g", "diff", diff)
	cf.set_value("g", "coins", coins)
	cf.set_value("g", "kills", kills_total)
	cf.set_value("g", "lang", Loc.idx)
	cf.save("user://save.cfg")

static func set_quality(q: int) -> void:
	auto = q < 0
	level = detect() if auto else q
	save_all()

static func set_fps(f: int) -> void:
	fps = f
	Engine.max_fps = f
	save_all()

static func add_reward(c: int, k: int) -> void:
	coins += c
	kills_total += k
	save_all()
