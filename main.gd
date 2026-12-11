extends Node

# Game flow + all UI (built in code): splash -> menu -> loading -> match -> result.
const TARGET_KILLS := 25
const OLIVE := Color(0.18, 0.24, 0.14, 0.95)
const OLIVE_HI := Color(0.30, 0.42, 0.22, 1.0)
const SAND := Color(0.86, 0.78, 0.55)

var ui: CanvasLayer
var screens := {}
var bound: Array = []
var toast: Label
var toast_until := 0.0

var world: World
var player: Player
var playing := false
var blue_kills := 0
var red_kills := 0
var player_kills := 0
var want_enemies := 0
var want_allies := 0
var check_t := 0.0

# HUD
var hp_bar: ProgressBar
var hp_lbl: Label
var ammo_lbl: Label
var weapon_lbl: Label
var score_lbl: Label
var feed_lbl: Label
var fps_lbl: Label
var flash_rect: ColorRect
var hit_rect: ColorRect
var scope_ctl: Control
var load_bar: ProgressBar
var res_title: Label
var res_body: Label
var stick_base: Panel
var stick_knob: Panel
var btn_rects := {}
var btn_vis := {}
var feed_until := 0.0
var hit_until := 0.0
var flash_a := 0.0
var diff_btns: Array = []
var qual_btns: Array = []
var fps_btns: Array = []
var lang_btns: Array = []
var coins_lbl: Label

# touch state
var stick_id := -1
var stick_origin := Vector2.ZERO
var look_id := -1
var btn_touch := {}

func _ready() -> void:
	Settings.load_all()
	randomize()
	ui = CanvasLayer.new()
	add_child(ui)
	toast = _lbl(ui, "", 26, Color(1, 0.9, 0.5))
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.position.y -= 120
	toast.z_index = 100
	_build_splash()
	_build_menu()
	_build_offline()
	_build_settings()
	_build_loading()
	_build_death()
	_build_result()
	_show("splash")
	await get_tree().create_timer(1.8).timeout
	_show("menu")

# ------------------------------------------------------------------ ui helpers
func _lbl(parent: Node, text: String, size: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _klbl(parent: Node, key: String, size: int, col: Color = Color.WHITE) -> Label:
	var l := _lbl(parent, Loc.t(key), size, col)
	bound.append([l, key])
	return l

func _sb(col: Color, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.border_color = Color(1, 1, 1, 0.15)
	s.set_border_width_all(2)
	return s

func _style_btn(b: Button, col: Color) -> void:
	b.add_theme_stylebox_override("normal", _sb(col))
	b.add_theme_stylebox_override("hover", _sb(col.lightened(0.1)))
	b.add_theme_stylebox_override("pressed", _sb(col.lightened(0.25)))
	b.add_theme_stylebox_override("focus", _sb(col))
	b.add_theme_color_override("font_color", Color.WHITE)

func _btn(parent: Node, key: String, size: Vector2, col: Color, cb: Callable, fs: int = 26, raw: String = "") -> Button:
	var b := Button.new()
	b.text = raw if raw != "" else Loc.t(key)
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", fs)
	_style_btn(b, col)
	b.pressed.connect(cb)
	parent.add_child(b)
	if raw == "":
		bound.append([b, key])
	return b

func _screen(name: String, bg: Color) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP if bg.a > 0.0 else Control.MOUSE_FILTER_IGNORE
	ui.add_child(c)
	if bg.a > 0.0:
		var r := ColorRect.new()
		r.color = bg
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(r)
	c.visible = false
	screens[name] = c
	return c

func _show(name: String) -> void:
	for k in screens:
		var c: Control = screens[k]
		c.visible = (k == name)
	if name == "menu":
		coins_lbl.text = "%s: %d    %s: %d" % [Loc.t("coins"), Settings.coins, Loc.t("kills"), Settings.kills_total]
	_refresh_sel()

func _set_diff(i: int) -> void:
	Settings.diff = i
	Settings.save_all()
	_refresh_sel()

func _set_lang(i: int) -> void:
	Loc.idx = i
	Settings.save_all()
	_relocalize()

func _set_q(q: int) -> void:
	Settings.set_quality(q)
	_refresh_sel()

func _set_fps(f: int) -> void:
	Settings.set_fps(f)
	_refresh_sel()

func _toast(s: String) -> void:
	toast.text = s
	toast_until = Time.get_ticks_msec() / 1000.0 + 2.5

func _relocalize() -> void:
	for e in bound:
		var n: Node = e[0]
		if is_instance_valid(n):
			n.set("text", Loc.t(e[1]))
	for i in lang_btns.size():
		var lb: Button = lang_btns[i]
		lb.text = Loc.NAMES[i]
	_refresh_sel()

func _refresh_sel() -> void:
	for i in diff_btns.size():
		var b: Button = diff_btns[i]
		_style_btn(b, OLIVE_HI if i == Settings.diff else OLIVE)
	for i in qual_btns.size():
		var b2: Button = qual_btns[i]
		var sel: bool = (i == 0) if Settings.auto else (i - 1 == Settings.level)
		_style_btn(b2, OLIVE_HI if sel else OLIVE)
	var fp := [30, 45, 60]
	for i in fps_btns.size():
		var b3: Button = fps_btns[i]
		_style_btn(b3, OLIVE_HI if Settings.fps == fp[i] else OLIVE)
	for i in lang_btns.size():
		var b4: Button = lang_btns[i]
		_style_btn(b4, OLIVE_HI if i == Loc.idx else OLIVE)

# ------------------------------------------------------------------ screens
func _build_splash() -> void:
	var s := _screen("splash", Color(0.03, 0.05, 0.03))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	s.add_child(v)
	_lbl(v, "KHLIYA", 96, SAND)
	_lbl(v, "SQUAD MOBILE", 64, Color.WHITE)
	_lbl(v, "خلية سكواد موبايل", 46, SAND)

func _build_menu() -> void:
	var s := _screen("menu", Color(0.05, 0.08, 0.05))
	var t := VBoxContainer.new()
	t.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	t.position.y = 20
	s.add_child(t)
	_lbl(t, "KHLIYA SQUAD MOBILE", 58, SAND)
	_lbl(t, "خلية سكواد موبايل", 36, Color.WHITE)
	coins_lbl = _lbl(s, "", 24, SAND)
	coins_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	coins_lbl.position.x -= 420
	coins_lbl.position.y += 20
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.offset_top = 150
	s.add_child(cc)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 16)
	cc.add_child(g)
	var sz := Vector2(400, 72)
	_btn(g, "play_offline", sz, OLIVE_HI, func(): _show("offline"))
	_btn(g, "play_online", sz, OLIVE, func(): _toast(Loc.t("online_na")))
	_btn(g, "store", sz, OLIVE, func(): _toast(Loc.t("soon")))
	_btn(g, "market", sz, OLIVE, func(): _toast(Loc.t("soon")))
	_btn(g, "inventory", sz, OLIVE, func(): _toast(Loc.t("soon")))
	_btn(g, "garage", sz, OLIVE, func(): _toast(Loc.t("soon")))
	_btn(g, "customize", sz, OLIVE, func(): _toast(Loc.t("soon")), 22)
	_btn(g, "settings", sz, OLIVE, func(): _show("settings"))

func _build_offline() -> void:
	var s := _screen("offline", Color(0.05, 0.08, 0.05))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	cc.add_child(v)
	_klbl(v, "map_city", 44, SAND)
	_klbl(v, "difficulty", 30)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	var keys := ["easy", "normal", "hard"]
	for i in 3:
		var di: int = i
		var b := _btn(h, keys[i], Vector2(240, 70), OLIVE, _set_diff.bind(di))
		diff_btns.append(b)
	_btn(v, "start", Vector2(420, 84), Color(0.35, 0.5, 0.2), func(): start_match(), 32)
	_btn(v, "back", Vector2(300, 60), OLIVE, func(): _show("menu"), 24)

func _build_settings() -> void:
	var s := _screen("settings", Color(0.05, 0.08, 0.05))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	cc.add_child(v)
	_klbl(v, "language", 28, SAND)
	var g := GridContainer.new()
	g.columns = 4
	v.add_child(g)
	for i in Loc.CODES.size():
		var li: int = i
		var b := _btn(g, "", Vector2(300, 54), OLIVE, _set_lang.bind(li), 22, Loc.NAMES[i])
		lang_btns.append(b)
	_klbl(v, "graphics", 28, SAND)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var qn := ["", "LOW", "MEDIUM", "HIGH", "ULTRA"]
	for i in 5:
		var q: int = i - 1
		var b2: Button
		if i == 0:
			b2 = _btn(h, "auto", Vector2(220, 54), OLIVE, _set_q.bind(-1), 22)
		else:
			b2 = _btn(h, "", Vector2(220, 54), OLIVE, _set_q.bind(q), 22, qn[i])
		qual_btns.append(b2)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 12)
	v.add_child(h2)
	for f in [30, 45, 60]:
		var fv: int = f
		var b3 := _btn(h2, "", Vector2(240, 54), OLIVE, _set_fps.bind(fv), 22, "%d FPS" % f)
		fps_btns.append(b3)
	_btn(v, "back", Vector2(300, 60), OLIVE, func(): _show("menu"), 24)

func _build_loading() -> void:
	var s := _screen("loading", Color(0.03, 0.05, 0.03))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	cc.add_child(v)
	_lbl(v, "KHLIYA SQUAD MOBILE", 48, SAND)
	_klbl(v, "loading", 28)
	load_bar = ProgressBar.new()
	load_bar.custom_minimum_size = Vector2(600, 18)
	load_bar.show_percentage = false
	load_bar.max_value = 1.0
	v.add_child(load_bar)

func _build_death() -> void:
	var s := _screen("death", Color(0.3, 0.0, 0.0, 0.55))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	cc.add_child(v)
	_klbl(v, "died", 68)
	_btn(v, "respawn", Vector2(380, 80), OLIVE_HI, func(): respawn_player(), 30)

func _build_result() -> void:
	var s := _screen("result", Color(0, 0, 0, 0.8))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	cc.add_child(v)
	res_title = _lbl(v, "", 72, SAND)
	res_body = _lbl(v, "", 30)
	_btn(v, "menu", Vector2(340, 70), OLIVE_HI, func(): quit_to_menu(), 28)

# ------------------------------------------------------------------ HUD
func _circle(parent: Node, pos: Vector2, size: float, col: Color) -> Panel:
	var p := Panel.new()
	p.position = pos - Vector2(size, size) * 0.5
	p.size = Vector2(size, size)
	p.add_theme_stylebox_override("panel", _sb(col, int(size)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _touch_btn(parent: Node, id: String, key: String, pos: Vector2, size: float, col: Color) -> void:
	var p := _circle(parent, pos, size, col)
	var l := _klbl(p, key, 28 if size > 110 else 18)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn_rects[id] = Rect2(pos - Vector2(size, size) * 0.5 - Vector2(8, 8), Vector2(size + 16, size + 16))
	btn_vis[id] = p

func _build_hud() -> Control:
	var S: Vector2 = get_viewport().get_visible_rect().size
	var h := _screen("hud", Color(0, 0, 0, 0))
	btn_rects.clear()
	btn_vis.clear()
	# crosshair
	var c := Color(1, 1, 1, 0.8)
	for r in [Rect2(-1.5, 8, 3, 12), Rect2(-1.5, -20, 3, 12), Rect2(8, -1.5, 12, 3), Rect2(-20, -1.5, 12, 3)]:
		var cr := ColorRect.new()
		cr.color = c
		cr.position = S * 0.5 + r.position
		cr.size = r.size
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(cr)
	hit_rect = ColorRect.new()
	hit_rect.color = Color(1, 0.2, 0.2, 0)
	hit_rect.size = Vector2(30, 30)
	hit_rect.position = S * 0.5 - Vector2(15, 15)
	hit_rect.pivot_offset = Vector2(15, 15)
	hit_rect.rotation = PI / 4
	hit_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(hit_rect)
	# health
	hp_bar = ProgressBar.new()
	hp_bar.position = Vector2(30, 30)
	hp_bar.size = Vector2(280, 22)
	hp_bar.show_percentage = false
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.add_theme_stylebox_override("fill", _sb(Color(0.35, 0.75, 0.3), 6))
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(hp_bar)
	hp_lbl = _lbl(h, "100", 20)
	hp_lbl.position = Vector2(30, 28)
	hp_lbl.size = Vector2(280, 26)
	score_lbl = _lbl(h, "", 24, SAND)
	score_lbl.position = Vector2(S.x * 0.5 - 300, 14)
	score_lbl.size = Vector2(600, 36)
	feed_lbl = _lbl(h, "", 24)
	feed_lbl.position = Vector2(S.x * 0.5 - 350, 56)
	feed_lbl.size = Vector2(700, 32)
	fps_lbl = _lbl(h, "", 18, Color(1, 1, 1, 0.7))
	fps_lbl.position = Vector2(S.x - 230, 90)
	fps_lbl.size = Vector2(200, 24)
	weapon_lbl = _lbl(h, "", 20, SAND)
	weapon_lbl.position = Vector2(S.x - 330, S.y - 400)
	weapon_lbl.size = Vector2(300, 30)
	ammo_lbl = _lbl(h, "", 40)
	ammo_lbl.position = Vector2(S.x - 330, S.y - 365)
	ammo_lbl.size = Vector2(300, 50)
	var mb := _btn(h, "menu", Vector2(150, 48), Color(0, 0, 0, 0.5), func(): quit_to_menu(), 20)
	mb.position = Vector2(S.x - 190, 24)
	# stick
	stick_base = _circle(h, Vector2(160, S.y - 160), 200, Color(1, 1, 1, 0.12))
	stick_knob = _circle(h, Vector2(160, S.y - 160), 90, Color(1, 1, 1, 0.3))
	# buttons
	_touch_btn(h, "fire", "fire", Vector2(S.x - 170, S.y - 170), 150, Color(0.8, 0.2, 0.15, 0.45))
	_touch_btn(h, "jump", "jump", Vector2(S.x - 110, S.y - 350), 96, Color(1, 1, 1, 0.22))
	_touch_btn(h, "aim", "aim", Vector2(S.x - 330, S.y - 250), 96, Color(1, 1, 1, 0.22))
	_touch_btn(h, "crouch", "crouch", Vector2(S.x - 330, S.y - 370), 88, Color(1, 1, 1, 0.22))
	_touch_btn(h, "reload", "reload", Vector2(S.x - 340, S.y - 130), 88, Color(1, 1, 1, 0.22))
	_touch_btn(h, "swap", "swap", Vector2(S.x - 110, S.y - 480), 80, Color(1, 1, 1, 0.22))
	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.8, 0, 0, 0)
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(flash_rect)
	scope_ctl = Control.new()
	scope_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(0, 0, 420, S.y), Rect2(S.x - 420, 0, 420, S.y)]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = r.position
		bar.size = r.size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scope_ctl.add_child(bar)
	var hl := ColorRect.new()
	hl.color = Color(0, 0, 0, 0.8)
	hl.position = Vector2(420, S.y * 0.5 - 1)
	hl.size = Vector2(S.x - 840, 2)
	scope_ctl.add_child(hl)
	var vl := ColorRect.new()
	vl.color = Color(0, 0, 0, 0.8)
	vl.position = Vector2(S.x * 0.5 - 1, 0)
	vl.size = Vector2(2, S.y)
	scope_ctl.add_child(vl)
	scope_ctl.visible = false
	h.add_child(scope_ctl)
	return h

func _on_ammo(wname: String, mag: int, reserve: int, reloading: bool) -> void:
	weapon_lbl.text = wname
	ammo_lbl.text = Loc.t("reload") if reloading else "%d / %d" % [mag, reserve]

func _on_hit(head: bool) -> void:
	hit_rect.color = Color(1, 0.85, 0.2, 1) if head else Color(1, 0.25, 0.2, 1)
	hit_until = Time.get_ticks_msec() / 1000.0 + 0.15

func _feed(s: String) -> void:
	feed_lbl.text = s
	feed_until = Time.get_ticks_msec() / 1000.0 + 2.0

func _score() -> void:
	score_lbl.text = "BLUE %d  -  %d RED  (%d)" % [blue_kills, red_kills, TARGET_KILLS]

# ------------------------------------------------------------------ touch input
func _btn_at(p: Vector2) -> String:
	for k in btn_rects:
		var r: Rect2 = btn_rects[k]
		if r.has_point(p):
			return k
	return ""

func _input(e: InputEvent) -> void:
	if not playing or player == null or player.dead:
		return
	var S: Vector2 = get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		var t: InputEventScreenTouch = e
		if t.pressed:
			var b: String = _btn_at(t.position)
			if b != "":
				btn_touch[t.index] = b
				Ctl.press(b)
			elif t.position.x < S.x * 0.5 and stick_id < 0 and t.position.y > 90:
				stick_id = t.index
				stick_origin = t.position
			elif look_id < 0 and t.position.x >= S.x * 0.5:
				look_id = t.index
		else:
			if btn_touch.has(t.index):
				Ctl.release(btn_touch[t.index])
				btn_touch.erase(t.index)
			elif t.index == stick_id:
				stick_id = -1
				Ctl.move = Vector2.ZERO
			elif t.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		var d: InputEventScreenDrag = e
		if d.index == stick_id:
			var v: Vector2 = ((d.position - stick_origin) / (S.y * 0.13)).limit_length(1.0)
			if v.length() < 0.12:
				v = Vector2.ZERO
			Ctl.move = Vector2(v.x, -v.y)
		elif d.index == look_id:
			Ctl.look += d.relative / S.y * 130.0
		elif btn_touch.get(d.index, "") == "fire":
			Ctl.look += d.relative / S.y * 130.0

# ------------------------------------------------------------------ match flow
func start_match() -> void:
	if playing:
		return
	_show("loading")
	load_bar.value = 0.0
	await get_tree().process_frame
	var prof: Dictionary = Settings.prof()
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = float(prof.scale)
	world = World.new()
	add_child(world)
	await world.build(func(p: float): load_bar.value = p)
	blue_kills = 0
	red_kills = 0
	player_kills = 0
	Ctl.reset()
	player = Player.new()
	add_child(player)
	player.global_position = world.player_spawn()
	player.ammo_changed.connect(_on_ammo)
	player.hit_marker.connect(_on_hit)
	player.damaged.connect(func(): flash_a = 0.5)
	player.scoped.connect(func(on: bool): scope_ctl.visible = on)
	player.died.connect(on_player_died)
	want_enemies = int(prof.enemies)
	want_allies = int(prof.allies)
	for i in want_enemies:
		_spawn_bot(1)
	for i in want_allies:
		_spawn_bot(0)
	if screens.has("hud"):
		(screens["hud"] as Control).queue_free()
		screens.erase("hud")
	_build_hud()
	_show("hud")
	_score()
	playing = true
	player._emit_ammo()

func _spawn_bot(team: int) -> void:
	var bot := Bot.new()
	bot.setup(team, Settings.diff, world, player)
	add_child(bot)
	if team == 1:
		bot.global_position = world.random_spawn(player.global_position, 90.0)
	else:
		bot.global_position = world.player_spawn() + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))

func on_bot_killed(team: int, from_player: bool, head: bool) -> void:
	if not playing:
		return
	if team == 1:
		blue_kills += 1
	else:
		red_kills += 1
	if from_player and team == 1:
		player_kills += 1
		player.add_kill_ammo()
		_feed("HEADSHOT +1" if head else "+1")
	_score()
	_check_end()

func on_player_died() -> void:
	red_kills += 1
	_score()
	(screens["death"] as Control).visible = true
	_check_end()

func respawn_player() -> void:
	if not playing:
		return
	(screens["death"] as Control).visible = false
	player.respawn(world.player_spawn() + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))

func _check_end() -> void:
	if not playing:
		return
	if blue_kills >= TARGET_KILLS:
		_end_match(true)
	elif red_kills >= TARGET_KILLS:
		_end_match(false)

func _end_match(win: bool) -> void:
	playing = false
	Ctl.reset()
	var coins: int = (300 if win else 100) + player_kills * (10 if win else 5)
	Settings.add_reward(coins, player_kills)
	(screens["death"] as Control).visible = false
	res_title.text = Loc.t("victory") if win else Loc.t("defeat")
	res_body.text = "%s: %d\n%s: +%d" % [Loc.t("kills"), player_kills, Loc.t("reward"), coins]
	(screens["result"] as Control).visible = true

func quit_to_menu() -> void:
	playing = false
	Ctl.reset()
	stick_id = -1
	look_id = -1
	btn_touch.clear()
	for b in get_tree().get_nodes_in_group("bots"):
		b.queue_free()
	for c in Bot.corpses:
		if is_instance_valid(c):
			c.queue_free()
	Bot.corpses.clear()
	if player != null:
		player.queue_free()
		player = null
	if world != null:
		world.queue_free()
		world = null
	get_viewport().scaling_3d_scale = 1.0
	_show("menu")

func _process(delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if toast.text != "" and now > toast_until:
		toast.text = ""
	if not playing or player == null:
		return
	fps_lbl.text = "%d FPS" % Engine.get_frames_per_second()
	hp_bar.value = player.hp
	hp_lbl.text = str(ceili(player.hp))
	if now > hit_until and hit_rect.color.a > 0.0:
		hit_rect.color.a = 0.0
	if now > feed_until:
		feed_lbl.text = ""
	flash_a = maxf(0.0, flash_a - delta * 1.5)
	flash_rect.color = Color(0.8, 0, 0, flash_a)
	for k in btn_vis:
		var p: Panel = btn_vis[k]
		p.modulate.a = 1.6 if Ctl.is_held(k) else 1.0
	if stick_id >= 0:
		var S: Vector2 = get_viewport().get_visible_rect().size
		stick_base.position = stick_origin - stick_base.size * 0.5
		stick_knob.position = stick_origin + Vector2(Ctl.move.x, -Ctl.move.y) * (S.y * 0.13) - stick_knob.size * 0.5
	else:
		var S2: Vector2 = get_viewport().get_visible_rect().size
		stick_base.position = Vector2(160, S2.y - 160) - stick_base.size * 0.5
		stick_knob.position = Vector2(160, S2.y - 160) - stick_knob.size * 0.5
	check_t -= delta
	if check_t <= 0.0:
		check_t = 3.0
		var red := 0
		var blue := 0
		for b in get_tree().get_nodes_in_group("bots"):
			var bt: Bot = b
			if bt.dead:
				continue
			if bt.team == 1:
				red += 1
			else:
				blue += 1
		if red < want_enemies:
			_spawn_bot(1)
		if blue < want_allies:
			_spawn_bot(0)
