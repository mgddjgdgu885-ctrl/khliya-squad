class_name Ctl

static var move := Vector2.ZERO
static var look := Vector2.ZERO
static var held := {}
static var flags := {}

static func press(n: String) -> void:
	flags[n] = true
	held[n] = true

static func release(n: String) -> void:
	held[n] = false

static func take(n: String) -> bool:
	var v: bool = flags.get(n, false)
	flags[n] = false
	return v

static func is_held(n: String) -> bool:
	var v: bool = held.get(n, false)
	return v

static func reset() -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	held.clear()
	flags.clear()
