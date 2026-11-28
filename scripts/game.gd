extends Node2D

# Neon Hunters: Ultimate — playable vertical-slice foundation.
# All visuals are drawn with hard-edged rectangles for a crisp pixel-art look.

const VIEW_W := 960.0
const VIEW_H := 540.0
const WORLD_W := 4200.0
const FLOOR_Y := 438.0
const GRAVITY := 1500.0
const PLAYER_SPEED := 270.0
const JUMP_SPEED := -590.0

var player := {"x": 100.0, "y": FLOOR_Y - 58.0, "vx": 0.0, "vy": 0.0, "hp": 100, "face": 1, "grounded": true, "cooldown": 0.0, "invuln": 0.0}
var bullets: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var camera_x := 0.0
var score := 0
var mission := 1
var mission_complete := false
var game_over := false
var fire_held := false
var jump_held := false
var grenade_count := 3
var grenade_cooldown := 0.0
var touch_points: Dictionary = {}
var level_banner := 2.5
var boss_spawned := false

func _ready() -> void:
	get_window().size_changed.connect(queue_redraw)
	_spawn_wave()
	queue_redraw()

func _process(delta: float) -> void:
	if game_over or mission_complete:
		queue_redraw()
		return
	level_banner = maxf(0.0, level_banner - delta)
	player.cooldown = maxf(0.0, player.cooldown - delta)
	player.invuln = maxf(0.0, player.invuln - delta)
	grenade_cooldown = maxf(0.0, grenade_cooldown - delta)
	_update_player(delta)
	_update_bullets(delta)
	_update_enemies(delta)
	_update_particles(delta)
	touch_points["grenade_just"] = false
	camera_x = clampf(player.x - VIEW_W * 0.36, 0.0, WORLD_W - VIEW_W)
	if player.x > WORLD_W - 180.0 and enemies.is_empty():
		mission_complete = true
	queue_redraw()

func _update_player(delta: float) -> void:
	var axis := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _touch("left"):
		axis -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _touch("right"):
		axis += 1.0
	player.vx = axis * PLAYER_SPEED
	if axis != 0.0:
		player.face = int(signf(axis))
	if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _touch("jump")) and player.grounded:
		player.vy = JUMP_SPEED
		player.grounded = false
	player.vy += GRAVITY * delta
	player.x = clampf(player.x + player.vx * delta, 24.0, WORLD_W - 40.0)
	player.y += player.vy * delta
	if player.y >= FLOOR_Y - 58.0:
		player.y = FLOOR_Y - 58.0
		player.vy = 0.0
		player.grounded = true
	if Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_CTRL) or _touch("fire"):
		_fire()
	if _touch_just("grenade"):
		_throw_grenade()

func _fire() -> void:
	if player.cooldown > 0.0:
		return
	player.cooldown = 0.18
	bullets.append({"x": player.x + player.face * 25.0, "y": player.y + 24.0, "vx": player.face * 780.0, "damage": 25, "grenade": false})
	_add_particles(player.x + player.face * 25.0, player.y + 24.0, Color(0.2, 0.95, 1.0), 3)

func _throw_grenade() -> void:
	if grenade_count <= 0 or grenade_cooldown > 0.0:
		return
	grenade_count -= 1
	grenade_cooldown = 0.5
	bullets.append({"x": player.x, "y": player.y + 10.0, "vx": player.face * 370.0, "vy": -390.0, "damage": 100, "grenade": true, "timer": 0.85})

func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b = bullets[i]
		if b.get("enemy", false):
			continue
		b.x += b.vx * delta
		if b.grenade:
			b.vy += GRAVITY * 0.55 * delta
			b.y += b.vy * delta
			b.timer -= delta
			if b.y >= FLOOR_Y - 5.0 or b.timer <= 0.0:
				_explode(b.x, b.y, b.damage)
				bullets.remove_at(i)
				continue
		else:
			var hit := false
			for e in enemies:
				if not e.dead and absf(e.x - b.x) < 25.0 and absf((e.y + 25.0) - b.y) < 30.0:
					e.hp -= b.damage
					_add_particles(b.x, b.y, Color(1.0, 0.35, 0.24), 5)
					if e.hp <= 0:
						e.dead = true
						score += 100 if not e.boss else 1000
						_add_particles(e.x, e.y, Color(1.0, 0.2, 0.55), 14)
					hit = true
					break
			if hit or absf(b.x - player.x) > VIEW_W + 100.0:
				bullets.remove_at(i)
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].dead:
			enemies.remove_at(i)

func _explode(x: float, y: float, damage: int) -> void:
	_add_particles(x, y, Color(1.0, 0.55, 0.12), 24)
	for e in enemies:
		if absf(e.x - x) < 125.0:
			e.hp -= damage
			if e.hp <= 0 and not e.dead:
				e.dead = true
				score += 100 if not e.boss else 1000

func _update_enemies(delta: float) -> void:
	for e in enemies:
		if e.dead:
			continue
		var dx: float = player.x - e.x
		if absf(dx) < 620.0:
			e.x += signf(dx) * (65.0 if not e.boss else 28.0) * delta
			e.face = int(signf(dx))
			e.attack -= delta
			if e.attack <= 0.0 and absf(dx) < 430.0:
				e.attack = 1.1 if not e.boss else 0.65
				bullets.append({"x": e.x, "y": e.y + 27.0, "vx": signf(dx) * (420.0 if e.boss else 340.0), "enemy": true, "damage": 9 if not e.boss else 16})
			if absf(dx) < 38.0 and absf(player.y - e.y) < 65.0 and player.invuln <= 0.0:
				player.hp -= 12 if not e.boss else 22
				player.invuln = 0.75
	for i in range(bullets.size() - 1, -1, -1):
		var b = bullets[i]
		if b.get("enemy", false):
			b.x += b.vx * delta
			if absf(b.x - player.x) < 22.0 and absf(b.y - (player.y + 25.0)) < 25.0:
				if player.invuln <= 0.0:
					player.hp -= b.damage
					player.invuln = 0.65
				_add_particles(player.x, player.y + 20.0, Color(1.0, 0.2, 0.3), 8)
				bullets.remove_at(i)
			elif absf(b.x - player.x) > VIEW_W + 150.0:
				bullets.remove_at(i)
	if player.hp <= 0:
		game_over = true

func _spawn_wave() -> void:
	enemies.clear()
	var base := 650.0
	for i in range(7):
		enemies.append({"x": base + i * 450.0, "y": FLOOR_Y - 52.0, "hp": 50 + mission * 5, "attack": 1.0 + i * 0.13, "face": -1, "dead": false, "boss": false})
	# A heavy enforcer guards the end of each mission.
	enemies.append({"x": WORLD_W - 420.0, "y": FLOOR_Y - 76.0, "hp": 500 + mission * 80, "attack": 1.0, "face": -1, "dead": false, "boss": true})

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		particles[i].life -= delta
		particles[i].x += particles[i].vx * delta
		particles[i].y += particles[i].vy * delta
		if particles[i].life <= 0.0:
			particles.remove_at(i)

func _add_particles(x: float, y: float, color: Color, amount: int) -> void:
	for i in range(amount):
		particles.append({"x": x, "y": y, "vx": randf_range(-120, 120), "vy": randf_range(-160, 80), "life": randf_range(0.12, 0.42), "color": color})

func _touch(name: String) -> bool:
	return touch_points.has(name) and touch_points[name]

func _touch_just(name: String) -> bool:
	return touch_points.has(name + "_just") and touch_points[name + "_just"]

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position * Vector2(VIEW_W, VIEW_H) / get_viewport_rect().size
		if event.pressed:
			var action := _button_at(p)
			if action != "":
				touch_points[action] = true
				if action == "grenade": touch_points["grenade_just"] = true
		else:
			for k in ["left", "right", "jump", "fire", "grenade"]: touch_points[k] = false
	elif event is InputEventScreenDrag:
		var p: Vector2 = event.position * Vector2(VIEW_W, VIEW_H) / get_viewport_rect().size
		for k in ["left", "right", "jump", "fire"]: touch_points[k] = false
		var action := _button_at(p)
		if action != "": touch_points[action] = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_K: _throw_grenade()
		if game_over and event.keycode == KEY_ENTER: _restart()
		if mission_complete and event.keycode == KEY_ENTER: _next_mission()

func _button_at(p: Vector2) -> String:
	if p.y > 410.0 and p.x < 180.0: return "left"
	if p.y > 410.0 and p.x < 340.0: return "right"
	if p.y > 410.0 and p.x > 790.0: return "fire"
	if p.y > 320.0 and p.x > 650.0 and p.x <= 790.0: return "jump"
	if p.y > 320.0 and p.x > 820.0 and p.x < 940.0: return "grenade"
	return ""

func _restart() -> void:
	player.hp = 100
	player.x = 100.0
	player.y = FLOOR_Y - 58.0
	score = 0
	mission = 1
	game_over = false
	mission_complete = false
	bullets.clear()
	_spawn_wave()

func _next_mission() -> void:
	mission += 1
	WORLD_W # keep world dimensions fixed for this vertical slice
	player.hp = mini(100, player.hp + 30)
	player.x = 100.0
	player.y = FLOOR_Y - 58.0
	camera_x = 0.0
	mission_complete = false
	level_banner = 2.5
	bullets.clear()
	_spawn_wave()

func _draw() -> void:
	_draw_background()
	_draw_world()
	_draw_player()
	_draw_bullets()
	_draw_enemies()
	_draw_particles()
	_draw_hud()
	_draw_touch_controls()
	if level_banner > 0.0:
		draw_rect(Rect2(0, 178, VIEW_W, 92), Color(0.02, 0.02, 0.07, 0.78))
		draw_string(ThemeDB.fallback_font, Vector2(0, 218), "MISSION %02d  //  NEON DISTRICT" % mission, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 25, Color(0.2, 0.95, 1.0))
	if game_over: _draw_overlay("SYSTEM FAILURE", "TAP ENTER TO RESTART")
	if mission_complete: _draw_overlay("DISTRICT CLEARED", "TAP ENTER FOR NEXT MISSION")

func _draw_background() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("080b20"))
	# Distant skyline, deliberately chunky for pixel-art readability.
	for i in range(18):
		var x := float(i * 76) - fmod(camera_x * 0.22, 76.0)
		var h := 90.0 + float((i * 37) % 150)
		draw_rect(Rect2(x, FLOOR_Y - h - 25, 58, h), Color("111a38"))
		for wy in range(3):
			for wx in range(2):
				if (i + wx + wy) % 3 != 0:
					draw_rect(Rect2(x + 10 + wx * 23, FLOOR_Y - h + 8 + wy * 27, 7, 11), Color(0.1, 0.7, 0.9, 0.5))
	# Neon signs and moon glow.
	draw_circle(Vector2(790, 105), 52, Color(0.3, 0.1, 0.45, 0.24))
	draw_circle(Vector2(790, 105), 34, Color(0.7, 0.2, 0.5, 0.5))
	draw_rect(Rect2(0, FLOOR_Y, VIEW_W, VIEW_H - FLOOR_Y), Color("111322"))
	for i in range(26):
		var x := float(i * 42) - fmod(camera_x, 42.0)
		draw_line(Vector2(x, FLOOR_Y + 18), Vector2(x - 18, VIEW_H), Color(0.08, 0.28, 0.42, 0.35), 2)

func _draw_world() -> void:
	var start := int(camera_x / 120.0) * 120
	for wx in range(start, int(camera_x + VIEW_W + 120), 120):
		var sx := float(wx) - camera_x
		draw_rect(Rect2(sx, FLOOR_Y - 10, 120, 10), Color("26344b"))
		draw_rect(Rect2(sx, FLOOR_Y, 120, 5), Color("1a8b9b"))
	# Exit beacon
	var exit_x := WORLD_W - camera_x - 90.0
	draw_rect(Rect2(exit_x, FLOOR_Y - 105, 12, 105), Color(0.1, 0.85, 0.95, 0.6))
	draw_rect(Rect2(exit_x - 16, FLOOR_Y - 110, 44, 8), Color("31efff"))

func _draw_player() -> void:
	var x: float = player.x - camera_x
	var y: float = player.y
	if player.invuln > 0.0 and int(Time.get_ticks_msec() / 90) % 2 == 0: return
	# Original compact bounty-hunter sprite assembled from pixel blocks.
	draw_rect(Rect2(x - 13, y + 8, 26, 28), Color("1c263c"))
	draw_rect(Rect2(x - 12, y + 11, 24, 12), Color("27a7b7"))
	draw_rect(Rect2(x - 10, y - 4, 20, 18), Color("e6b18a"))
	draw_rect(Rect2(x - 12, y - 8, 24, 8), Color("252b46"))
	draw_rect(Rect2(x - 11, y + 2, 22, 4), Color("101727"))
	draw_rect(Rect2(x + (12 if player.face > 0 else -26), y + 15, 18, 6), Color("a5c8d5"))
	draw_rect(Rect2(x - 10, y + 34, 8, 21), Color("35435c"))
	draw_rect(Rect2(x + 2, y + 34, 8, 21), Color("35435c"))
	draw_rect(Rect2(x - 12, y + 53, 11, 5), Color("e0e6ef"))
	draw_rect(Rect2(x + 1, y + 53, 11, 5), Color("e0e6ef"))

func _draw_bullets() -> void:
	for b in bullets:
		var x: float = b.x - camera_x
		if b.get("grenade", false):
			draw_rect(Rect2(x - 5, b.y - 5, 10, 10), Color("ff9b38"))
		elif b.get("enemy", false):
			draw_rect(Rect2(x - 5, b.y - 3, 12, 6), Color("ff4e78"))
		else:
			draw_rect(Rect2(x - 8, b.y - 2, 17, 4), Color("67f7ff"))

func _draw_enemies() -> void:
	for e in enemies:
		if e.dead: continue
		var x: float = e.x - camera_x
		if x < -70 or x > VIEW_W + 70: continue
		var boss: bool = e.boss
		var w := 52.0 if boss else 30.0
		var h := 72.0 if boss else 50.0
		var body := Color("713b70") if boss else Color("a33f53")
		draw_rect(Rect2(x - w/2, e.y + 8, w, h - 8), body)
		draw_rect(Rect2(x - w/2 - 2, e.y, w + 4, 17), Color("30334c"))
		draw_rect(Rect2(x - w/2 + 5, e.y + 5, w - 10, 5), Color("ff4e91"))
		draw_rect(Rect2(x - w/2, e.y + h - 8, 12, 8), Color("20283d"))
		draw_rect(Rect2(x + w/2 - 12, e.y + h - 8, 12, 8), Color("20283d"))
		var max_hp := 500.0 + mission * 80.0 if boss else 50.0 + mission * 5.0
		draw_rect(Rect2(x - w/2, e.y - 12, w, 5), Color("371d32"))
		draw_rect(Rect2(x - w/2, e.y - 12, w * clampf(float(e.hp) / max_hp, 0.0, 1.0), 5), Color("ff477e"))

func _draw_particles() -> void:
	for p in particles:
		draw_rect(Rect2(p.x - camera_x, p.y, 4, 4), p.color)

func _draw_hud() -> void:
	draw_rect(Rect2(16, 14, 250, 54), Color(0.02, 0.03, 0.09, 0.82))
	draw_string(ThemeDB.fallback_font, Vector2(28, 34), "NEON HUNTERS // %02d" % mission, HORIZONTAL_ALIGNMENT_LEFT, 240, 15, Color("6ef6ff"))
	draw_rect(Rect2(28, 43, 180, 12), Color("401f38"))
	draw_rect(Rect2(28, 43, 180.0 * clampf(float(player.hp) / 100.0, 0.0, 1.0), 12), Color("ff477e"))
	draw_string(ThemeDB.fallback_font, Vector2(286, 34), "SCORE  %07d" % score, HORIZONTAL_ALIGNMENT_LEFT, 190, 16, Color("f4e7bb"))
	draw_string(ThemeDB.fallback_font, Vector2(286, 55), "GRENADES  %d" % grenade_count, HORIZONTAL_ALIGNMENT_LEFT, 190, 13, Color("ffbd65"))
	draw_rect(Rect2(720, 18, 224, 34), Color(0.02, 0.03, 0.09, 0.82))
	draw_string(ThemeDB.fallback_font, Vector2(730, 41), "CYBER DISTRICT  //  %d%%" % int(100.0 * player.x / WORLD_W), HORIZONTAL_ALIGNMENT_LEFT, 220, 13, Color("6ef6ff"))

func _draw_touch_controls() -> void:
	# Large translucent controls sized for thumbs; keyboard remains available for desktop testing.
	for item in [{"r": Rect2(20, 440, 76, 76), "t": "◀"}, {"r": Rect2(106, 440, 76, 76), "t": "▶"}, {"r": Rect2(700, 440, 76, 76), "t": "JUMP"}, {"r": Rect2(790, 420, 78, 96), "t": "FIRE"}, {"r": Rect2(876, 440, 68, 76), "t": "BOMB"}]:
		draw_rect(item.r, Color(0.08, 0.18, 0.28, 0.7), true)
		draw_rect(item.r, Color(0.15, 0.85, 0.95, 0.85), false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(item.r.position.x, item.r.position.y + item.r.size.y / 2 + 5), item.t, HORIZONTAL_ALIGNMENT_CENTER, item.r.size.x, 15, Color("e8fbff"))

func _draw_overlay(title: String, subtitle: String) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.01, 0.02, 0.06, 0.82))
	draw_string(ThemeDB.fallback_font, Vector2(0, 238), title, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 34, Color("6ef6ff"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 282), subtitle, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 18, Color("f4e7bb"))
