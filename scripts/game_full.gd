extends Node2D

const Data = preload("res://scripts/game_data.gd")
const AudioSynth = preload("res://scripts/audio_synth.gd")

const VIEW_W := 960.0
const VIEW_H := 540.0
const FLOOR_Y := 432.0
const GRAVITY := 1520.0
const MAX_PROJECTILES := 220
const MAX_PARTICLES := 420
const MAX_PICKUPS := 80
const SAVE_PATH := "user://neon_hunters.save"
const BACKGROUND_PATHS := [
	"res://art/backgrounds/neon_district.jpg",
	"res://art/backgrounds/sunken_harbor.jpg",
	"res://art/backgrounds/dustfall_badlands.jpg",
	"res://art/backgrounds/frostline_labs.jpg",
	"res://art/backgrounds/verdant_ruins.jpg",
	"res://art/backgrounds/skyrail_heights.jpg",
	"res://art/backgrounds/blacksite_zero.jpg",
	"res://art/backgrounds/orbital_core.jpg"
]
const PRIVACY_POLICY_URL := "https://github.com/Sat0007/NeonHunters-Ultimate/blob/main/docs/privacy-policy.html"

enum Screens { TITLE, CHARACTER, BRIEFING, PLAY, PAUSE, UPGRADE, CLEAR, GAME_OVER, CONTROLS, PRIVACY }

const TUTORIAL_STEPS := [
	{"action":"move", "title":"MOVE", "detail":"Hold LEFT or RIGHT to move through the district."},
	{"action":"jump", "title":"JUMP", "detail":"Tap JUMP to clear hazards and reach platforms."},
	{"action":"fire", "title":"FIRE", "detail":"Tap or hold FIRE to keep shooting at hostiles."},
	{"action":"weapon", "title":"SWAP WEAPON", "detail":"Tap WEAPON to cycle through your loadout."},
	{"action":"ability", "title":"HUNTER SKILL", "detail":"Tap SKILL to use your hunter's unique ability."}
]

var screen: int = Screens.TITLE
var run_mode := "STORY"
var selected_character := 0
var campaign_mission := 1
var boss_rush_index := 0
var mission_data: Dictionary = {}
var environment_data: Dictionary = {}
var character_data: Dictionary = {}
var player: Dictionary = {}
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var platforms: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var touch_points: Dictionary = {}
var audio: Node
var character_textures: Array[Texture2D] = []
var background_texture: Texture2D
var background_texture_index := -1
var boss_texture: Texture2D
var enemy_texture: Texture2D

var world_width := 3600.0
var camera_x := 0.0
var score := 0
var best_score := 0
var shards := 0
var wave_number := 0
var run_time := 0.0
var survival_spawn_timer := 0.0
var level_banner := 0.0
var weapon_switch_cooldown := 0.0
var jump_was_down := false
var boss_spawned := false
var combo_kills := 0
var combo_timer := 0.0
var ultimate_charge := 0.0
var ultimate_flash := 0.0
var current_upgrade := 0
var unlocked_mission := 1
var music_on := true
var pickup_notice := ""
var pickup_notice_time := 0.0
var tutorial_active := false
var tutorial_completed := false
var tutorial_step := 0
var control_left_handed := false
var control_opacity := 0.7
var control_rect_overrides: Dictionary = {}
var control_edit_selected := "fire"
var control_drag_action := ""
var control_drag_pointer := -1
var control_drag_offset := Vector2.ZERO

func _ready() -> void:
	_load_art()
	audio = AudioSynth.new()
	audio.name = "AudioSynth"
	add_child(audio)
	_load_save()
	get_window().size_changed.connect(queue_redraw)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen == Screens.PLAY:
			_pause_run()
		elif screen == Screens.PAUSE:
			_resume_run()

func _load_art() -> void:
	for path in [
		"res://art/characters/shadow.png",
		"res://art/characters/titan.png",
		"res://art/characters/rex9.png"
	]:
		var texture := load(path) as Texture2D
		if texture != null:
			character_textures.append(texture)
	boss_texture = load("res://art/bosses/iron_warden.png") as Texture2D
	enemy_texture = load("res://art/enemies/enemy_sheet.png") as Texture2D

func _process(delta: float) -> void:
	if screen == Screens.PLAY:
		_update_run(delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p := _local_event_position(event)
		if screen == Screens.CONTROLS:
			if event.pressed:
				_control_editor_press(p, event.index)
			else:
				_control_editor_release(event.index)
			return
		if event.pressed:
			if screen == Screens.PLAY:
				if tutorial_active and _tutorial_skip_rect().has_point(p):
					_finish_tutorial()
					return
				var action := _button_at(p)
				if action != "":
					touch_points[event.index] = action
					if action == "pause":
						_pause_run()
					elif action in ["grenade", "ability", "weapon"]:
						_perform_action(action)

				else:
					touch_points.erase(event.index)
			else:
				_handle_menu_tap(p)
		else:
			touch_points.erase(event.index)
	elif event is InputEventScreenDrag:
		var p := _local_event_position(event)
		if screen == Screens.CONTROLS:
			if event.index == control_drag_pointer:
				_control_editor_move(p)
			return
		var action := _button_at(p)
		if action == "":
			touch_points.erase(event.index)
		else:
			touch_points[event.index] = action
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _local_event_position(event)
		if screen == Screens.CONTROLS:
			if event.pressed:
				_control_editor_press(p, -2)
			else:
				_control_editor_release(-2)
		elif event.pressed and screen == Screens.PLAY:
			if tutorial_active and _tutorial_skip_rect().has_point(p):
				_finish_tutorial()
				return
			var action := _button_at(p)
			if action == "pause":
				_pause_run()
			elif action in ["grenade", "ability", "weapon"]:
				_perform_action(action)
			elif action == "fire":
				_fire_weapon(float(player.ability_time) > 0.0 and str(character_data.get("ability_kind", "")) == "overdrive")
		elif event.pressed:
			_handle_menu_tap(p)
	elif event is InputEventMouseMotion and screen == Screens.CONTROLS and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		if control_drag_pointer == -2:
			_control_editor_move(_local_event_position(event))
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if screen == Screens.PLAY:
				_pause_run()
			elif screen == Screens.PAUSE:
				_resume_run()
			elif screen == Screens.CONTROLS or screen == Screens.PRIVACY:
				screen = Screens.TITLE
		elif screen == Screens.PLAY and event.keycode == KEY_K:
			_perform_action("grenade")
		elif screen == Screens.PLAY and event.keycode == KEY_SHIFT:
			_perform_action("ability")
		elif screen == Screens.PLAY and event.keycode == KEY_Q:
			_perform_action("weapon", -1)
		elif screen == Screens.PLAY and event.keycode == KEY_E:
			_perform_action("weapon", 1)
		elif event.keycode == KEY_LEFT or event.keycode == KEY_A:
			if screen == Screens.CHARACTER: selected_character = posmod(selected_character - 1, Data.CHARACTERS.size())
			elif screen == Screens.UPGRADE: current_upgrade = posmod(current_upgrade - 1, 3)
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			if screen == Screens.CHARACTER: selected_character = posmod(selected_character + 1, Data.CHARACTERS.size())
			elif screen == Screens.UPGRADE: current_upgrade = posmod(current_upgrade + 1, 3)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_handle_confirm()
		elif event.keycode == KEY_1 and screen == Screens.TITLE:
			_choose_mode("STORY")
		elif event.keycode == KEY_2 and screen == Screens.TITLE:
			_choose_mode("SURVIVAL")
		elif event.keycode == KEY_3 and screen == Screens.TITLE:
			_choose_mode("BOSS RUSH")
	elif event is InputEventJoypadButton and event.pressed:
		if screen == Screens.PLAY:
			match event.button_index:
				JOY_BUTTON_START:
					_pause_run()
				JOY_BUTTON_B:
					_perform_action("grenade")
				JOY_BUTTON_Y:
					_perform_action("ability")
				JOY_BUTTON_LEFT_SHOULDER:
					_perform_action("weapon", -1)
				JOY_BUTTON_RIGHT_SHOULDER:
					_perform_action("weapon", 1)
				JOY_BUTTON_A:
					_fire_weapon(float(player.ability_time) > 0.0 and str(character_data.get("ability_kind", "")) == "overdrive")
		elif event.button_index == JOY_BUTTON_A:
			_handle_confirm()
		elif event.button_index == JOY_BUTTON_DPAD_LEFT and screen == Screens.CHARACTER:
			selected_character = posmod(selected_character - 1, Data.CHARACTERS.size())
		elif event.button_index == JOY_BUTTON_DPAD_RIGHT and screen == Screens.CHARACTER:
			selected_character = posmod(selected_character + 1, Data.CHARACTERS.size())
		elif event.button_index == JOY_BUTTON_DPAD_LEFT and screen == Screens.UPGRADE:
			current_upgrade = posmod(current_upgrade - 1, 3)
		elif event.button_index == JOY_BUTTON_DPAD_RIGHT and screen == Screens.UPGRADE:
			current_upgrade = posmod(current_upgrade + 1, 3)

func _local_event_position(event: InputEvent) -> Vector2:
	return make_input_local(event).position

func _handle_confirm() -> void:
	match screen:
		Screens.TITLE:
			_choose_mode("STORY")
		Screens.CHARACTER:
			_start_selected_mode()
		Screens.BRIEFING:
			_begin_mission()
		Screens.PAUSE:
			_resume_run()
		Screens.UPGRADE:
			_apply_upgrade(current_upgrade)
		Screens.CLEAR:
			if run_mode == "STORY": _advance_after_clear()
			else: _return_to_title()
		Screens.GAME_OVER:
			_return_to_title()
		Screens.CONTROLS, Screens.PRIVACY:
			screen = Screens.TITLE

func _handle_menu_tap(p: Vector2) -> void:
	match screen:
		Screens.TITLE:
			if _controls_entry_rect().has_point(p): screen = Screens.CONTROLS
			elif _privacy_entry_rect().has_point(p): screen = Screens.PRIVACY
			elif p.y >= 260.0 and p.y < 340.0: _choose_mode("STORY")
			elif p.y >= 340.0 and p.y < 414.0: _choose_mode("SURVIVAL")
			elif p.y >= 414.0 and p.y < 490.0: _choose_mode("BOSS RUSH")
		Screens.CHARACTER:
			if p.y >= 170.0 and p.y < 390.0:
				selected_character = clampi(int(p.x / (VIEW_W / 3.0)), 0, 2)
			elif p.y >= 428.0:
				_start_selected_mode()
		Screens.BRIEFING:
			_begin_mission()
		Screens.PAUSE:
			if _pause_button_rect().has_point(p):
				_resume_run()
				return
			for option in _pause_menu_layout():
				var rect: Rect2 = option.rect
				if rect.has_point(p):
					match str(option.action):
						"resume": _resume_run()
						"restart": _restart_current()
						"title": _return_to_title()
					return
		Screens.UPGRADE:
			_apply_upgrade(clampi(int(p.x / (VIEW_W / 3.0)), 0, 2))
		Screens.CLEAR:
			if run_mode == "STORY": _advance_after_clear()
			else: _return_to_title()
		Screens.GAME_OVER:
			if p.y > 330.0: _restart_current()
			else: _return_to_title()
		Screens.CONTROLS:
			_handle_control_editor_tap(p)
		Screens.PRIVACY:
			if _privacy_open_rect().has_point(p): OS.shell_open(PRIVACY_POLICY_URL)
			elif _privacy_back_rect().has_point(p): screen = Screens.TITLE

func _choose_mode(mode_name: String) -> void:
	run_mode = mode_name
	screen = Screens.CHARACTER
	if audio: audio.play_sfx("menu")

func _start_selected_mode() -> void:
	_start_tutorial_if_needed()
	character_data = Data.character(selected_character)
	score = 0
	run_time = 0.0
	player = {"upgrades":{"damage":1.0, "max_hp":0, "speed":0.0}}
	if run_mode == "STORY":
		campaign_mission = clampi(unlocked_mission, 1, Data.CAMPAIGN_MISSIONS)
		if unlocked_mission > Data.CAMPAIGN_MISSIONS:
			campaign_mission = Data.CAMPAIGN_MISSIONS
			_finish_run(true)
			return
		_prepare_story_mission()
	elif run_mode == "SURVIVAL":
		wave_number = 1
		mission_data = {"number": 1, "title": "ENDLESS NIGHT // WAVE 01", "environment": 0, "boss_index": -1, "enemy_count": 0, "reward": 0}
		environment_data = Data.environment(0)
		world_width = VIEW_W
		_spawn_player()
		_spawn_survival_wave()
		screen = Screens.PLAY
	else:
		boss_rush_index = 0
		mission_data = {"number": 1, "title": "BOSS RUSH // TARGET 01", "environment": 0, "boss_index": 0, "enemy_count": 0, "reward": 0}
		environment_data = Data.environment(0)
		world_width = VIEW_W
		_spawn_player()
		_spawn_boss_rush_target()
		screen = Screens.PLAY

func _prepare_story_mission() -> void:
	mission_data = Data.mission(campaign_mission)
	environment_data = Data.environment(int(mission_data.environment))
	world_width = float(mission_data.world_width)
	_spawn_player()
	_spawn_story_enemies()
	screen = Screens.BRIEFING

func _spawn_player() -> void:
	var existing_upgrades: Dictionary = player.get("upgrades", {"damage":1.0, "max_hp":0, "speed":0.0})
	var max_hp: int = int(character_data.hp) + int(existing_upgrades.get("max_hp", 0))
	player = {
		"x": 105.0 if run_mode == "STORY" else VIEW_W * 0.32,
		"y": FLOOR_Y - 58.0,
		"vx": 0.0,
		"vy": 0.0,
		"w": 28.0,
		"h": 58.0,
		"hp": max_hp,
		"max_hp": max_hp,
		"face": 1,
		"grounded": true,
		"cooldown": 0.0,
		"grenade_cd": 0.0,
		"invuln": 0.0,
		"ability_cd": 0.0,
		"ability_time": 0.0,
		"damage_boost_time": 0.0,
		"rapid_fire_time": 0.0,
		"shield_time": 0.0,
		"magnet_time": 0.0,
		"grenades": 3,
		"weapon": 0,
		"weapon_level": 0,
		"damage_mult": float(existing_upgrades.get("damage", 1.0)),
		"speed_bonus": float(existing_upgrades.get("speed", 0.0)),
		"upgrades": existing_upgrades.duplicate(true)
	}
	pickup_notice = ""
	pickup_notice_time = 0.0
	combo_kills = 0
	combo_timer = 0.0
	ultimate_charge = 0.0
	ultimate_flash = 0.0
	projectiles.clear()
	pickups.clear()
	particles.clear()
	platforms.clear()
	hazards.clear()
	camera_x = 0.0
	jump_was_down = false
	level_banner = 2.1

func _spawn_story_enemies() -> void:
	enemies.clear()
	var count: int = int(mission_data.enemy_count)
	var margin := 440.0
	var spacing := (world_width - margin * 1.5) / float(maxi(1, count - 1))
	for i in range(count):
		var x := margin + spacing * i
		var type_index := (campaign_mission * 3 + i * 7 + int(i / 3)) % Data.ENEMY_NAMES.size()
		_spawn_enemy(x, type_index, false)
	var boss_index: int = int(mission_data.boss_index)
	if boss_index >= 0:
		_spawn_boss(world_width - 250.0, boss_index)
		boss_spawned = true
	else:
		boss_spawned = false
	for i in range(3):
		var px := 820.0 + float(i) * (world_width - 1100.0) / 3.0
		platforms.append({"x":px, "y":FLOOR_Y - 78.0 - float((i + campaign_mission) % 3) * 30.0, "w":120.0 + float(i % 2) * 40.0})
	for i in range(3 + campaign_mission % 3):
		hazards.append({"x":760.0 + float(i) * (world_width - 1100.0) / 4.0, "w":54.0 + float(i % 2) * 18.0, "kind":str(environment_data.hazard)})

func _spawn_enemy(x: float, type_index: int, boss_enemy: bool = false) -> void:
	var spec: Dictionary = Data.enemy(type_index, int(mission_data.get("number", 1)))
	enemies.append({
		"x": x,
		"y": FLOOR_Y - (68.0 if boss_enemy else 52.0),
		"start_y": FLOOR_Y - (68.0 if boss_enemy else 52.0),
		"hp": int(spec.hp),
		"max_hp": int(spec.hp),
		"speed": float(spec.speed),
		"damage": int(spec.damage),
		"name": str(spec.name),
		"archetype": str(spec.archetype),
		"color": str(spec.color),
		"score": int(spec.score),
		"fire_rate": float(spec.fire_rate),
		"attack_timer": randf_range(0.5, 1.4),
		"face": -1,
		"boss": false,
		"dead": false,
		"phase": randf_range(0.0, TAU),
		"shield": str(spec.archetype) == "shield"
	})

func _spawn_boss(x: float, boss_index: int) -> void:
	var spec: Dictionary = Data.boss(boss_index, int(mission_data.get("number", 1)))
	enemies.append({
		"x": x,
		"y": FLOOR_Y - 112.0,
		"start_y": FLOOR_Y - 112.0,
		"hp": int(spec.hp),
		"max_hp": int(spec.hp),
		"speed": float(spec.speed),
		"damage": int(spec.damage),
		"name": str(spec.name),
		"archetype": "boss",
		"color": str(spec.color),
		"score": 2500,
		"fire_rate": float(spec.fire_rate),
		"attack_style": str(spec.attack),
		"attack_timer": 1.4,
		"face": -1,
		"boss": true,
		"dead": false,
		"phase": 0.0,
		"shield": false
	})

func _spawn_survival_wave() -> void:
	enemies.clear()
	projectiles.clear()
	var env_index := int((wave_number - 1) / 3) % Data.ENVIRONMENTS.size()
	environment_data = Data.environment(env_index)
	mission_data.environment = env_index
	var count: int = mini(18, 4 + wave_number * 2)
	for i in range(count):
		var side := 40.0 if i % 2 == 0 else VIEW_W - 70.0
		var type_index := (wave_number * 5 + i * 3) % Data.ENEMY_NAMES.size()
		_spawn_enemy(side + randf_range(-12.0, 12.0), type_index)
		if i % 2 == 0:
			enemies.back().y -= randf_range(0.0, 120.0) if str(enemies.back().archetype) == "flyer" else 0.0
	survival_spawn_timer = 2.0
	mission_data.title = "ENDLESS NIGHT // WAVE %02d" % wave_number

func _spawn_boss_rush_target() -> void:
	enemies.clear()
	projectiles.clear()
	var boss_index: int = boss_rush_index % Data.BOSS_NAMES.size()
	var env_index := posmod(boss_index, Data.ENVIRONMENTS.size())
	environment_data = Data.environment(env_index)
	mission_data.environment = env_index
	mission_data.boss_index = boss_index
	mission_data.title = "BOSS RUSH // TARGET %02d" % (boss_rush_index + 1)
	_spawn_boss(VIEW_W - 190.0, boss_index)
	boss_spawned = true

func _begin_mission() -> void:
	screen = Screens.PLAY
	level_banner = 1.5
	if audio:
		audio.play_voice_cue("mission")
		audio.play_sfx("menu")

func _start_tutorial_if_needed() -> void:
	tutorial_active = not tutorial_completed
	tutorial_step = 0

func _tutorial_action_seen(action: String) -> void:
	if not tutorial_active or tutorial_step >= TUTORIAL_STEPS.size():
		return
	if str(TUTORIAL_STEPS[tutorial_step].action) != action:
		return
	tutorial_step += 1
	if tutorial_step >= TUTORIAL_STEPS.size():
		_finish_tutorial()
	elif audio:
		audio.play_sfx("menu")
	queue_redraw()

func _finish_tutorial() -> void:
	tutorial_active = false
	tutorial_completed = true
	_save_progress()
	if audio:
		audio.play_voice_cue("clear")
	queue_redraw()

func _update_run(delta: float) -> void:
	run_time += delta
	level_banner = maxf(0.0, level_banner - delta)
	weapon_switch_cooldown = maxf(0.0, weapon_switch_cooldown - delta)
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer <= 0.0:
		combo_kills = 0
	ultimate_flash = maxf(0.0, ultimate_flash - delta)
	player.cooldown = maxf(0.0, float(player.cooldown) - delta)
	player.grenade_cd = maxf(0.0, float(player.grenade_cd) - delta)
	player.invuln = maxf(0.0, float(player.invuln) - delta)
	player.ability_cd = maxf(0.0, float(player.ability_cd) - delta)
	player.ability_time = maxf(0.0, float(player.ability_time) - delta)
	player.damage_boost_time = maxf(0.0, float(player.get("damage_boost_time", 0.0)) - delta)
	player.rapid_fire_time = maxf(0.0, float(player.get("rapid_fire_time", 0.0)) - delta)
	player.shield_time = maxf(0.0, float(player.get("shield_time", 0.0)) - delta)
	player.magnet_time = maxf(0.0, float(player.get("magnet_time", 0.0)) - delta)
	pickup_notice_time = maxf(0.0, pickup_notice_time - delta)
	_update_player(delta)
	_update_projectiles(delta)
	_update_enemies(delta)
	_update_pickups(delta)
	_update_particles(delta)
	_update_hazards(delta)
	if run_mode == "SURVIVAL" and enemies.is_empty():
		survival_spawn_timer -= delta
		if survival_spawn_timer <= 0.0:
			wave_number += 1
			_spawn_survival_wave()
	if run_mode == "BOSS RUSH" and enemies.is_empty():
		survival_spawn_timer -= delta
		if survival_spawn_timer <= 0.0:
			boss_rush_index += 1
			if boss_rush_index >= Data.BOSS_NAMES.size():
				_finish_run(true)
			else:
				_spawn_boss_rush_target()
				survival_spawn_timer = 1.25
	if player.hp <= 0:
		_finish_run(false)
	if run_mode == "STORY" and float(player.x) >= world_width - 110.0 and enemies.is_empty():
		_complete_story_mission()
	if run_mode == "SURVIVAL" and score > best_score:
		best_score = score
	if run_mode == "STORY":
		camera_x = clampf(float(player.x) - VIEW_W * 0.36, 0.0, world_width - VIEW_W)
	else:
		camera_x = 0.0

func _update_player(delta: float) -> void:
	var axis := _read_axis()
	var jump_down := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _touch("jump") or _joy_button(JOY_BUTTON_A)
	var fire_down := Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_CTRL) or _touch("fire") or _joy_button(JOY_BUTTON_X)
	if axis != 0.0:
		player.face = int(signf(axis))
		_tutorial_action_seen("move")
	var speed := float(character_data.speed) + float(player.speed_bonus)
	player.vx = axis * speed
	player.x = clampf(float(player.x) + float(player.vx) * delta, 28.0, world_width - 32.0)
	var previous_bottom: float = float(player.y) + float(player.h)
	player.vy = float(player.vy) + GRAVITY * delta
	player.y = float(player.y) + float(player.vy) * delta
	player.grounded = false
	if float(player.y) + float(player.h) >= FLOOR_Y:
		player.y = FLOOR_Y - float(player.h)
		player.vy = 0.0
		player.grounded = true
	for platform in platforms:
		var px: float = float(platform.x) - camera_x
		if float(player.vy) >= 0.0 and previous_bottom <= float(platform.y) + 5.0 and float(player.y) + float(player.h) >= float(platform.y):
			if float(player.x) + float(player.w) > float(platform.x) and float(player.x) < float(platform.x) + float(platform.w):
				player.y = float(platform.y) - float(player.h)
				player.vy = 0.0
				player.grounded = true
	if jump_down and not jump_was_down and bool(player.grounded):
		player.vy = float(character_data.jump)
		player.grounded = false
		_tutorial_action_seen("jump")
		if audio: audio.play_sfx("jump")
	jump_was_down = jump_down
	if fire_down:
		var overdrive := float(player.ability_time) > 0.0 and str(character_data.ability_kind) == "overdrive"
		_fire_weapon(overdrive)
	if player.hp <= 0:
		player.hp = 0

func _read_axis() -> float:
	var axis := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _touch("left") or _joy_button(JOY_BUTTON_DPAD_LEFT): axis -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _touch("right") or _joy_button(JOY_BUTTON_DPAD_RIGHT): axis += 1.0
	for joy in Input.get_connected_joypads():
		var joy_axis := Input.get_joy_axis(joy, JOY_AXIS_LEFT_X)
		if absf(joy_axis) > 0.18: axis = joy_axis
	return clampf(axis, -1.0, 1.0)

func _joy_button(button: int) -> bool:
	for joy in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(joy, button): return true
	return false

func _fire_weapon(overdrive: bool = false) -> void:
	if player.is_empty() or Data.WEAPON_NAMES.is_empty():
		return
	if float(player.get("cooldown", 0.0)) > 0.0 or projectiles.size() >= MAX_PROJECTILES:
		return
	var weapon_index := posmod(int(player.get("weapon", 0)), Data.WEAPON_NAMES.size())
	player["weapon"] = weapon_index
	var weapon: Dictionary = Data.weapon(weapon_index, int(player.get("weapon_level", 0)))
	if weapon.is_empty():
		return
	var rapid_multiplier := 0.58 if float(player.get("rapid_fire_time", 0.0)) > 0.0 else 1.0
	var ability_multiplier := 0.58 if overdrive else 1.0
	player["cooldown"] = maxf(0.065, float(weapon.get("rate", 0.25)) * rapid_multiplier * ability_multiplier)
	var pellet_count: int = maxi(1, int(weapon.get("pellets", 1)))
	var firing_direction := float(player.get("face", 1))
	var damage_multiplier := float(player.get("damage_mult", 1.0))
	if float(player.get("damage_boost_time", 0.0)) > 0.0:
		damage_multiplier *= 1.75
	for i in range(pellet_count):
		if projectiles.size() >= MAX_PROJECTILES:
			break
		var centered := float(i) - float(pellet_count - 1) * 0.5
		var angle := centered * float(weapon.get("spread", 0.0))
		var speed := float(weapon.get("speed", 820.0))
		var vx := firing_direction * speed * cos(angle)
		var vy := speed * sin(angle)
		projectiles.append({"x":float(player.get("x", 0.0)) + firing_direction * 23.0, "y":float(player.get("y", 0.0)) + 23.0, "vx":vx, "vy":vy, "owner":"player", "damage":float(weapon.get("damage", 18.0)) * damage_multiplier * 1.25, "color":str(weapon.get("color", "#67f7ff")), "pierce":int(weapon.get("pierce", 0)), "splash":float(weapon.get("splash", 0.0)), "life":1.6, "grenade":false})
	_add_particles(float(player.get("x", 0.0)) + firing_direction * 28.0, float(player.get("y", 0.0)) + 24.0, str(weapon.get("color", "#67f7ff")), 8)
	_tutorial_action_seen("fire")
	if audio:
		audio.call_deferred("play_sfx", "shot")

func _throw_grenade() -> void:
	if int(player.grenades) <= 0 or float(player.grenade_cd) > 0.0 or projectiles.size() >= MAX_PROJECTILES:
		return
	player.grenades = int(player.grenades) - 1
	player.grenade_cd = 0.65
	projectiles.append({"x":float(player.x), "y":float(player.y) + 18.0, "vx":float(player.face) * 330.0, "vy":-430.0, "owner":"player", "damage":156.25 * float(player.damage_mult), "color":"#ff9b38", "pierce":0, "splash":150.0, "life":0.82, "grenade":true})
	if audio: audio.play_sfx("shot")

func _use_ability() -> void:
	if ultimate_charge >= 100.0:
		_tutorial_action_seen("ability")
		_trigger_ultimate()
		return
	if float(player.ability_cd) > 0.0:
		return
	_tutorial_action_seen("ability")
	var kind: String = str(character_data.ability_kind)
	match kind:
		"dash":
			player.x = clampf(float(player.x) + float(player.face) * 195.0, 28.0, world_width - 32.0)
			player.invuln = 0.42
			player.ability_cd = 3.8
			_add_particles(float(player.x), float(player.y) + 25.0, str(character_data.color), 16)
		"shield":
			player.ability_time = 3.2
			player.invuln = 0.25
			player.ability_cd = 8.0
		"overdrive":
			player.ability_time = 4.0
			player.ability_cd = 9.0
	if audio: audio.play_sfx("pickup")

func _trigger_ultimate() -> void:
	ultimate_charge = 0.0
	ultimate_flash = 0.24
	player["ability_cd"] = 1.25
	player["shield_time"] = maxf(float(player.get("shield_time", 0.0)), 3.5)
	player["damage_boost_time"] = maxf(float(player.get("damage_boost_time", 0.0)), 6.0)
	player["invuln"] = maxf(float(player.get("invuln", 0.0)), 0.9)
	player["hp"] = mini(int(player.get("max_hp", 100)), int(player.get("hp", 0)) + 25)
	player["grenades"] = mini(9, int(player.get("grenades", 0)) + 1)
	for i in range(projectiles.size() - 1, -1, -1):
		if str(projectiles[i].get("owner", "")) == "enemy":
			projectiles.remove_at(i)
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		if bool(enemy.get("dead", false)):
			continue
		if float(enemy.x) < camera_x - 36.0 or float(enemy.x) > camera_x + VIEW_W + 36.0:
			continue
		if absf(float(enemy.y) - float(player.y)) > VIEW_H * 0.65:
			continue
		_damage_enemy(i, 260.0 * float(player.get("damage_mult", 1.0)), float(player.get("face", 1)))
	ultimate_charge = 0.0
	_add_particles(float(player.x), float(player.y) + 26.0, "#fff071", 36)
	pickup_notice = "NEON NOVA // SHIELD + OVERCHARGE"
	pickup_notice_time = 1.6
	if audio:
		audio.play_sfx("explosion")

func _equip_weapon(index: int) -> Dictionary:
	if player.is_empty() or Data.WEAPON_NAMES.is_empty():
		return {}
	var safe_index := posmod(index, Data.WEAPON_NAMES.size())
	if safe_index != int(player.get("weapon", 0)):
		player["weapon_level"] = 0
	player["weapon"] = safe_index
	return Data.weapon(safe_index, int(player.get("weapon_level", 0)))

func _cycle_weapon(direction: int = 1) -> void:
	if player.is_empty() or Data.WEAPON_NAMES.is_empty() or weapon_switch_cooldown > 0.0:
		return
	var current_index := posmod(int(player.get("weapon", 0)), Data.WEAPON_NAMES.size())
	var step := 1 if direction >= 0 else -1
	var next_index := posmod(current_index + step, Data.WEAPON_NAMES.size())
	var weapon := _equip_weapon(next_index)
	if weapon.is_empty():
		return
	weapon_switch_cooldown = 0.18
	pickup_notice = "EQUIPPED // " + str(weapon.get("name", "WEAPON"))
	pickup_notice_time = 0.85
	_tutorial_action_seen("weapon")
	queue_redraw()

func _perform_action(action: String, direction: int = 1) -> void:
	if screen != Screens.PLAY or player.is_empty():
		return
	match action:
		"grenade": _throw_grenade()
		"ability": _use_ability()
		"pause": _pause_run()
		"weapon": _cycle_weapon(direction)

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var bullet: Dictionary = projectiles[i]
		bullet.x = float(bullet.x) + float(bullet.vx) * delta
		bullet.y = float(bullet.y) + float(bullet.vy) * delta
		bullet.life = float(bullet.life) - delta
		if bool(bullet.grenade):
			bullet.vy = float(bullet.vy) + GRAVITY * 0.58 * delta
			if float(bullet.life) <= 0.0 or float(bullet.y) >= FLOOR_Y - 3.0:
				_explode(float(bullet.x), float(bullet.y), float(bullet.splash), float(bullet.damage))
				projectiles.remove_at(i)
				continue
		if str(bullet.owner) == "player":
			var hit_index := -1
			for j in range(enemies.size() - 1, -1, -1):
				var enemy: Dictionary = enemies[j]
				if bool(enemy.dead): continue
				var half_w := 34.0 if bool(enemy.boss) else 20.0
				var half_h := 48.0 if bool(enemy.boss) else 30.0
				if absf(float(enemy.x) - float(bullet.x)) < half_w and absf(float(enemy.y) + half_h - float(bullet.y)) < half_h:
					_damage_enemy(j, float(bullet.damage), signf(float(bullet.vx)))
					hit_index = j
					break
			if hit_index >= 0:
				if float(bullet.splash) > 0.0:
					_explode(float(bullet.x), float(bullet.y), float(bullet.splash), float(bullet.damage) * 0.55)
				if int(bullet.pierce) > 0:
					bullet.pierce = int(bullet.pierce) - 1
				else:
					projectiles.remove_at(i)
				continue
		else:
			if absf(float(bullet.x) - float(player.x) - float(player.w) * 0.5) < 18.0 and absf(float(bullet.y) - float(player.y) - float(player.h) * 0.5) < 24.0:
				_damage_player(float(bullet.damage))
				projectiles.remove_at(i)
				continue
		if float(bullet.life) <= 0.0 or float(bullet.x) < camera_x - 150.0 or float(bullet.x) > camera_x + VIEW_W + 150.0:
			projectiles.remove_at(i)

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		if bool(enemy.dead):
			enemies.remove_at(i)
			continue
		var dx: float = float(player.x) - float(enemy.x)
		var archetype: String = str(enemy.archetype)
		enemy.phase = float(enemy.phase) + delta * (2.5 if archetype == "flyer" else 1.1)
		if bool(enemy.boss):
			_update_boss(enemy, dx, delta)
		else:
			if archetype in ["runner", "brute", "shield"] and absf(dx) > 44.0:
				enemy.x = float(enemy.x) + signf(dx) * float(enemy.speed) * delta
			if archetype == "flyer":
				enemy.x = float(enemy.x) + signf(dx) * float(enemy.speed) * 0.42 * delta
				enemy.y = float(enemy.start_y) - 65.0 + sin(float(enemy.phase)) * 22.0
			enemy.face = int(signf(dx))
			if archetype in ["gunner", "sniper", "shield", "flyer"]:
				enemy.attack_timer = float(enemy.attack_timer) - delta
				if float(enemy.attack_timer) <= 0.0 and absf(dx) < 560.0:
					_enemy_shoot(enemy, 1)
					enemy.attack_timer = float(enemy.fire_rate) + randf_range(0.12, 0.52)
			if absf(dx) < 38.0 and absf(float(player.y) - float(enemy.y)) < 58.0:
				_damage_player(float(enemy.damage) * delta * 2.4)
	if player.hp > int(player.max_hp): player.hp = int(player.max_hp)

func _update_boss(boss: Dictionary, dx: float, delta: float) -> void:
	var phase_two := float(boss.hp) < float(boss.max_hp) * 0.48
	var hover := 20.0 if phase_two else 0.0
	var boss_speed := float(boss.speed) * (1.6 if phase_two else 1.0)
	if str(boss.get("attack_style", "")) == "charge" and float(boss.get("dash_time", 0.0)) > 0.0:
		boss_speed *= 4.5
		boss.dash_time = maxf(0.0, float(boss.dash_time) - delta)
	boss.x = float(boss.x) + signf(dx) * boss_speed * delta
	boss.x = clampf(float(boss.x), camera_x + 120.0, camera_x + VIEW_W - 70.0) if run_mode != "STORY" else clampf(float(boss.x), world_width * 0.48, world_width - 160.0)
	boss.y = float(boss.start_y) - hover + sin(float(boss.phase) * (1.3 if phase_two else 0.8)) * (14.0 if phase_two else 8.0)
	boss.face = int(signf(dx))
	boss.attack_timer = float(boss.attack_timer) - delta
	if float(boss.attack_timer) <= 0.0:
		if str(boss.get("attack_style", "")) == "charge": boss.dash_time = 0.38
		_enemy_shoot(boss, 3 if phase_two else 2)
		boss.attack_timer = float(boss.fire_rate) * (0.68 if phase_two else 1.0)
	if absf(dx) < 58.0 and absf(float(player.y) - float(boss.y)) < 100.0:
		_damage_player(float(boss.damage) * delta * 1.8)

func _enemy_shoot(enemy: Dictionary, volley: int) -> void:
	var origin_x: float = float(enemy.x) + (25.0 if int(enemy.face) > 0 else -25.0)
	var origin_y: float = float(enemy.y) + (43.0 if bool(enemy.boss) else 25.0)
	var dx := float(player.x) + 14.0 - origin_x
	var dy := float(player.y) + 25.0 - origin_y
	var angle := atan2(dy, dx)
	var speed := 370.0 if bool(enemy.boss) else (440.0 if str(enemy.archetype) == "sniper" else 320.0)
	var shot_count := volley
	var shot_spread := 0.16 if bool(enemy.boss) else 0.1
	if bool(enemy.boss):
		match str(enemy.get("attack_style", "")):
			"fan":
				shot_count = 5 if volley > 2 else 3
				shot_spread = 0.24
			"crossfire":
				shot_count = 4
				shot_spread = 0.43
			"burst":
				shot_count = 6 if volley > 2 else 4
				shot_spread = 0.075
			"charge":
				shot_count = 1
	for i in range(shot_count):
		if projectiles.size() >= MAX_PROJECTILES:
			break
		var offset := (float(i) - float(shot_count - 1) * 0.5) * shot_spread
		projectiles.append({"x":origin_x, "y":origin_y, "vx":cos(angle + offset) * speed, "vy":sin(angle + offset) * speed, "owner":"enemy", "damage":float(enemy.damage), "color":"#ff4e78", "pierce":0, "splash":0.0, "life":2.7, "grenade":false})

func _damage_enemy(index: int, amount: float, shot_direction: float) -> void:
	if index < 0 or index >= enemies.size(): return
	var enemy: Dictionary = enemies[index]
	var damage := amount
	if bool(enemy.shield) and int(enemy.face) == int(signf(shot_direction)):
		damage *= 0.42
	enemy.hp = float(enemy.hp) - damage
	ultimate_charge = minf(100.0, ultimate_charge + maxf(0.0, damage) * 0.012)
	_add_particles(float(enemy.x), float(enemy.y) + 24.0, str(enemy.color), 4)
	if float(enemy.hp) <= 0.0 and not bool(enemy.dead):
		enemy.dead = true
		combo_kills += 1
		combo_timer = 3.0
		var score_multiplier := mini(5, 1 + floori(float(combo_kills - 1) / 3.0))
		score += int(enemy.score) * score_multiplier
		ultimate_charge = minf(100.0, ultimate_charge + (30.0 if bool(enemy.boss) else 14.0))
		shards += 1 if bool(enemy.boss) else (1 if randf() < 0.28 else 0)
		_add_particles(float(enemy.x), float(enemy.y) + 24.0, str(enemy.color), 15 if not bool(enemy.boss) else 36)
		if bool(enemy.boss):
			_spawn_pickup(float(enemy.x) - 24.0, float(enemy.y), true)
			_spawn_pickup(float(enemy.x) + 24.0, float(enemy.y), false)
			boss_spawned = false
			if audio: audio.play_voice_cue("clear")
		elif randf() < 0.18:
			_spawn_pickup(float(enemy.x), float(enemy.y))
		if audio: audio.play_sfx("explosion")

func _damage_player(amount: float) -> void:
	if player.is_empty():
		return
	if float(player.get("invuln", 0.0)) > 0.0 or float(player.get("shield_time", 0.0)) > 0.0 or (float(player.get("ability_time", 0.0)) > 0.0 and str(character_data.get("ability_kind", "")) == "shield"):
		return
	player["hp"] = float(player.get("hp", 0.0)) - amount
	player["invuln"] = 0.48
	_add_particles(float(player.get("x", 0.0)) + 12.0, float(player.get("y", 0.0)) + 24.0, "#ff365f", 8)
	if audio: audio.play_sfx("hit")

func _explode(x: float, y: float, radius: float, damage: float) -> void:
	_add_particles(x, y, "#ff9b38", 32)
	for i in range(enemies.size()):
		var enemy: Dictionary = enemies[i]
		if not bool(enemy.dead) and absf(float(enemy.x) - x) <= radius:
			_damage_enemy(i, damage * (1.0 - absf(float(enemy.x) - x) / maxf(1.0, radius)), signf(float(enemy.x) - x))
	if audio: audio.play_sfx("explosion")

func _spawn_pickup(x: float, y: float, boss_reward: bool = false) -> void:
	if pickups.size() >= MAX_PICKUPS:
		return
	var roll := randf()
	var kind := "weapon"
	if boss_reward:
		if roll < 0.48: kind = "weapon"
		elif roll < 0.70: kind = "damage"
		elif roll < 0.86: kind = "shield"
		else: kind = "magnet"
	else:
		if roll < 0.23: kind = "weapon"
		elif roll < 0.42: kind = "health"
		elif roll < 0.58: kind = "shard"
		elif roll < 0.70: kind = "rapid"
		elif roll < 0.81: kind = "damage"
		elif roll < 0.90: kind = "shield"
		elif roll < 0.96: kind = "grenade"
		else: kind = "magnet"
	var weapon_count := maxi(1, Data.WEAPON_NAMES.size())
	var current_weapon := clampi(int(player.get("weapon", 0)), 0, weapon_count - 1) if not player.is_empty() else 0
	var first_upgrade := mini(current_weapon + 1, weapon_count - 1)
	var weapon_index := current_weapon if randf() < 0.28 else randi_range(first_upgrade, weapon_count - 1)
	pickups.append({"x":x, "y":y, "base_y":y, "kind":kind, "weapon":weapon_index, "phase":randf_range(0.0, TAU)})

func _collect_pickup(item: Dictionary) -> void:
	var kind := str(item.get("kind", "shard"))
	var title := "FIELD CACHE"
	match kind:
		"weapon":
			var dropped_index := posmod(int(item.get("weapon", player.get("weapon", 0))), Data.WEAPON_NAMES.size())
			if dropped_index == int(player.get("weapon", 0)):
				var current_level := int(player.get("weapon_level", 0))
				if current_level < 3:
					player["weapon_level"] = current_level + 1
					var upgraded_weapon: Dictionary = Data.weapon(dropped_index, int(player.weapon_level))
					title = "WEAPON OVERCLOCK // %s MK.%d" % [str(upgraded_weapon.get("name", "GUN")), int(player.weapon_level)]
				else:
					ultimate_charge = minf(100.0, ultimate_charge + 18.0)
					title = "MAX MK.III // ULTIMATE +18%"
			else:
				var weapon := _equip_weapon(dropped_index)
				title = "WEAPON // " + str(weapon.get("name", "EQUIPPED"))
		"health":
			player["hp"] = mini(int(player.get("max_hp", 100)), int(player.get("hp", 0)) + 50)
			title = "MED KIT // +50 HP"
		"shard":
			shards += 5
			ultimate_charge = minf(100.0, ultimate_charge + 10.0)
			title = "SHARD CACHE // +5  ULT +10%"
		"rapid":
			player["rapid_fire_time"] = minf(30.0, float(player.get("rapid_fire_time", 0.0)) + 12.0)
			title = "RAPID FIRE // +12 SEC"
		"damage":
			player["damage_boost_time"] = minf(30.0, float(player.get("damage_boost_time", 0.0)) + 12.0)
			title = "OVERCHARGE // +12 SEC"
		"shield":
			player["shield_time"] = minf(24.0, float(player.get("shield_time", 0.0)) + 9.0)
			player["invuln"] = 0.4
			title = "AEGIS CORE // +9 SEC"
		"grenade":
			player["grenades"] = mini(9, int(player.get("grenades", 0)) + 3)
			title = "GRENADE KIT // +3"
		"magnet":
			player["magnet_time"] = minf(30.0, float(player.get("magnet_time", 0.0)) + 12.0)
			title = "SHARD MAGNET // +12 SEC"
	pickup_notice = title
	pickup_notice_time = 1.35
	if audio: audio.play_sfx("pickup")

func _update_pickups(delta: float) -> void:
	if player.is_empty():
		return
	var player_center := Vector2(float(player.get("x", 0.0)) + float(player.get("w", 28.0)) * 0.5, float(player.get("y", 0.0)) + float(player.get("h", 58.0)) * 0.5)
	for i in range(pickups.size() - 1, -1, -1):
		var item: Dictionary = pickups[i]
		var phase := float(item.get("phase", 0.0)) + delta * 3.0
		item["phase"] = phase
		item["y"] = float(item.get("base_y", item.get("y", 0.0))) + sin(phase) * 9.0
		if float(player.get("magnet_time", 0.0)) > 0.0:
			var dx := player_center.x - float(item.get("x", 0.0))
			var dy := player_center.y - float(item.get("y", 0.0))
			if absf(dx) < 360.0 and absf(dy) < 220.0:
				item["x"] = move_toward(float(item.get("x", 0.0)), player_center.x, delta * 520.0)
				item["base_y"] = move_toward(float(item.get("base_y", player_center.y)), player_center.y, delta * 520.0)
				item["y"] = float(item.get("base_y", player_center.y)) + sin(phase) * 9.0
		if Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0))).distance_to(player_center) < 42.0:
			_collect_pickup(item)
			pickups.remove_at(i)

func _update_hazards(delta: float) -> void:
	for hazard in hazards:
		if float(player.x) + float(player.w) * 0.5 >= float(hazard.x) and float(player.x) <= float(hazard.x) + float(hazard.w):
			if float(player.y) + float(player.h) >= FLOOR_Y - 2.0:
				_damage_player(12.0 * delta)

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life = float(p.life) - delta
		p.x = float(p.x) + float(p.vx) * delta
		p.y = float(p.y) + float(p.vy) * delta
		p.vy = float(p.vy) + 280.0 * delta
		if float(p.life) <= 0.0: particles.remove_at(i)

func _add_particles(x: float, y: float, color: String, amount: int) -> void:
	for i in range(amount):
		if particles.size() >= MAX_PARTICLES:
			break
		particles.append({"x":x, "y":y, "vx":randf_range(-145.0, 145.0), "vy":randf_range(-180.0, 35.0), "life":randf_range(0.14, 0.46), "color":color, "size":randi_range(2, 5)})

func _complete_story_mission() -> void:
	score += int(mission_data.reward)
	unlocked_mission = maxi(unlocked_mission, campaign_mission + 1)
	if campaign_mission >= Data.CAMPAIGN_MISSIONS:
		screen = Screens.CLEAR
		if audio: audio.play_voice_cue("clear")
	else:
		current_upgrade = 0
		screen = Screens.UPGRADE
	_save_progress()

func _apply_upgrade(index: int) -> void:
	if not player.has("upgrades"): player.upgrades = {"damage":1.0, "max_hp":0, "speed":0.0}
	match index:
		0:
			player.upgrades.damage = minf(2.5, float(player.upgrades.damage) + 0.12)
		1:
			player.upgrades.max_hp = int(player.upgrades.max_hp) + 12
			player.max_hp = int(player.max_hp) + 12
			player.hp = int(player.max_hp)
		2:
			player.upgrades.speed = minf(80.0, float(player.upgrades.speed) + 12.0)
	_save_progress()
	_advance_after_clear()

func _advance_after_clear() -> void:
	if campaign_mission >= Data.CAMPAIGN_MISSIONS:
		_return_to_title()
		return
	campaign_mission += 1
	_prepare_story_mission()

func _finish_run(victory: bool) -> void:
	best_score = maxi(best_score, score)
	_save_progress()
	if victory:
		screen = Screens.CLEAR
	else:
		screen = Screens.GAME_OVER
	if audio:
		audio.play_voice_cue("clear" if victory else "danger")
		audio.set_paused(true)

func _pause_run() -> void:
	if screen != Screens.PLAY: return
	screen = Screens.PAUSE
	touch_points.clear()
	audio.set_paused(true)
	audio.play_sfx("menu")

func _resume_run() -> void:
	if screen != Screens.PAUSE: return
	screen = Screens.PLAY
	audio.set_paused(false)
	audio.play_sfx("menu")

func _restart_current() -> void:
	if run_mode == "STORY":
		_prepare_story_mission()
		screen = Screens.BRIEFING
	elif run_mode == "SURVIVAL":
		wave_number = 1
		world_width = VIEW_W
		_spawn_player()
		_spawn_survival_wave()
		screen = Screens.PLAY
	else:
		boss_rush_index = 0
		_spawn_player()
		_spawn_boss_rush_target()
		screen = Screens.PLAY
	audio.set_paused(false)

func _return_to_title() -> void:
	screen = Screens.TITLE
	audio.set_paused(false)
	touch_points.clear()

func _load_save() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK: return
	unlocked_mission = clampi(int(config.get_value("campaign", "unlocked", 1)), 1, Data.CAMPAIGN_MISSIONS + 1)
	best_score = int(config.get_value("scores", "best", 0))
	shards = int(config.get_value("wallet", "shards", 0))
	music_on = bool(config.get_value("settings", "music", true))
	tutorial_completed = bool(config.get_value("settings", "tutorial_completed", false))
	control_left_handed = bool(config.get_value("settings", "control_left_handed", false))
	control_opacity = clampf(float(config.get_value("settings", "control_opacity", 0.7)), 0.35, 0.95)
	var saved_layout: Variant = config.get_value("settings", "touch_layout", {})
	if saved_layout is Dictionary:
		control_rect_overrides = saved_layout
	if audio: audio.set_music_enabled(music_on)

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("campaign", "unlocked", unlocked_mission)
	config.set_value("scores", "best", best_score)
	config.set_value("wallet", "shards", shards)
	config.set_value("settings", "music", music_on)
	config.set_value("settings", "tutorial_completed", tutorial_completed)
	config.set_value("settings", "control_left_handed", control_left_handed)
	config.set_value("settings", "control_opacity", control_opacity)
	config.set_value("settings", "touch_layout", control_rect_overrides)
	config.save(SAVE_PATH)

func _touch(action: String) -> bool:
	for key in touch_points:
		if str(touch_points[key]) == action: return true
	return false

func _touch_control_layout() -> Array:
	var defaults := [
		{"rect":Rect2(20, 440, 72, 74), "label":"◀", "action":"left"},
		{"rect":Rect2(99, 440, 72, 74), "label":"▶", "action":"right"},
		{"rect":Rect2(552, 452, 66, 62), "label":"BOMB", "action":"grenade"},
		{"rect":Rect2(624, 432, 78, 82), "label":"JUMP", "action":"jump"},
		{"rect":Rect2(710, 420, 91, 94), "label":"FIRE", "action":"fire"},
		{"rect":Rect2(809, 440, 89, 74), "label":"WEAPON", "action":"weapon"},
		{"rect":Rect2(906, 440, 42, 74), "label":"SKILL", "action":"ability"}
	]
	var layout: Array = []
	for item in defaults:
		var action := str(item.action)
		var rect: Rect2 = item.rect
		if control_rect_overrides.has(action):
			var saved: Dictionary = control_rect_overrides[action]
			rect = Rect2(
				Vector2(float(saved.get("x", rect.position.x)), float(saved.get("y", rect.position.y))),
				Vector2(float(saved.get("w", rect.size.x)), float(saved.get("h", rect.size.y)))
			)
		if control_left_handed:
			rect.position.x = VIEW_W - rect.position.x - rect.size.x
		rect = _clamp_control_rect(rect)
		layout.append({"rect":rect, "label":str(item.label), "action":action})
	return layout

func _controls_entry_rect() -> Rect2:
	return Rect2(350, 226, 260, 36)

func _privacy_entry_rect() -> Rect2:
	return Rect2(793, 484, 145, 36)

func _privacy_open_rect() -> Rect2:
	return Rect2(315, 361, 330, 44)

func _privacy_back_rect() -> Rect2:
	return Rect2(355, 427, 250, 40)

func _tutorial_skip_rect() -> Rect2:
	return Rect2(785, 102, 153, 38)

func _control_editor_buttons() -> Array:
	return [
		{"rect":Rect2(20, 142, 180, 42), "label":"SWAP HANDS", "action":"handed"},
		{"rect":Rect2(210, 142, 92, 42), "label":"− SIZE", "action":"smaller"},
		{"rect":Rect2(312, 142, 92, 42), "label":"+ SIZE", "action":"larger"},
		{"rect":Rect2(414, 142, 108, 42), "label":"DIMMER", "action":"dimmer"},
		{"rect":Rect2(532, 142, 108, 42), "label":"BRIGHTER", "action":"brighter"},
		{"rect":Rect2(650, 142, 108, 42), "label":"RESET", "action":"reset"},
		{"rect":Rect2(772, 142, 168, 42), "label":"DONE", "action":"done"}
	]

func _control_at_position(p: Vector2) -> String:
	for control in _touch_control_layout():
		if control.rect.has_point(p):
			return str(control.action)
	return ""

func _control_rect_for_action(action: String) -> Rect2:
	for control in _touch_control_layout():
		if str(control.action) == action:
			return control.rect
	return Rect2()

func _clamp_control_rect(rect: Rect2) -> Rect2:
	rect.size.x = clampf(rect.size.x, 40.0, 160.0)
	rect.size.y = clampf(rect.size.y, 40.0, 150.0)
	rect.position.x = clampf(rect.position.x, 0.0, VIEW_W - rect.size.x)
	rect.position.y = clampf(rect.position.y, 0.0, VIEW_H - rect.size.y)
	return rect

func _store_control_rect(action: String, rect: Rect2) -> void:
	var stored := rect
	if control_left_handed:
		stored.position.x = VIEW_W - stored.position.x - stored.size.x
	control_rect_overrides[action] = {"x":stored.position.x, "y":stored.position.y, "w":stored.size.x, "h":stored.size.y}

func _control_editor_press(p: Vector2, pointer_id: int) -> void:
	for option in _control_editor_buttons():
		if option.rect.has_point(p):
			_handle_control_editor_tap(p)
			return
	var action := _control_at_position(p)
	if action == "":
		return
	control_edit_selected = action
	control_drag_action = action
	control_drag_pointer = pointer_id
	control_drag_offset = p - _control_rect_for_action(action).position
	queue_redraw()

func _control_editor_move(p: Vector2) -> void:
	if control_drag_action == "":
		return
	var rect := _control_rect_for_action(control_drag_action)
	rect.position = p - control_drag_offset
	_store_control_rect(control_drag_action, _clamp_control_rect(rect))
	queue_redraw()

func _control_editor_release(pointer_id: int) -> void:
	if pointer_id != control_drag_pointer:
		return
	if control_drag_action != "":
		_save_progress()
	control_drag_action = ""
	control_drag_pointer = -1
	queue_redraw()

func _handle_control_editor_tap(p: Vector2) -> void:
	for option in _control_editor_buttons():
		if not option.rect.has_point(p):
			continue
		match str(option.action):
			"handed": control_left_handed = not control_left_handed
			"smaller": _resize_selected_control(0.9)
			"larger": _resize_selected_control(1.1)
			"dimmer": control_opacity = maxf(0.35, control_opacity - 0.1)
			"brighter": control_opacity = minf(0.95, control_opacity + 0.1)
			"reset":
				control_rect_overrides.clear()
				control_left_handed = false
				control_opacity = 0.7
				control_edit_selected = "fire"
			"done":
				_save_progress()
				screen = Screens.TITLE
		if str(option.action) != "done":
			_save_progress()
		queue_redraw()
		return
	var action := _control_at_position(p)
	if action != "":
		control_edit_selected = action
		queue_redraw()

func _resize_selected_control(factor: float) -> void:
	if control_edit_selected == "":
		return
	var rect := _control_rect_for_action(control_edit_selected)
	var center := rect.get_center()
	rect.size *= factor
	rect = _clamp_control_rect(rect)
	rect.position = center - rect.size * 0.5
	rect = _clamp_control_rect(rect)
	_store_control_rect(control_edit_selected, rect)

func _button_at(p: Vector2) -> String:
	if _pause_button_rect().has_point(p):
		return "pause"
	for control in _touch_control_layout():
		var rect: Rect2 = control.rect
		if rect.has_point(p):
			return str(control.action)
	return ""

func _pause_button_rect() -> Rect2:
	return Rect2(VIEW_W - 96.0, 8.0, 88.0, 56.0)

func _pause_menu_layout() -> Array:
	return [
		{"rect":Rect2(320, 218, 320, 48), "label":"RESUME  //  BACK TO ACTION", "action":"resume"},
		{"rect":Rect2(320, 276, 320, 48), "label":"RESTART MISSION", "action":"restart"},
		{"rect":Rect2(320, 334, 320, 48), "label":"EXIT TO TITLE", "action":"title"}
	]

func _draw() -> void:
	if screen == Screens.PLAY or screen == Screens.PAUSE:
		_draw_stage()
	else:
		_draw_menu_backdrop()
	match screen:
		Screens.TITLE: _draw_title_screen()
		Screens.CHARACTER: _draw_character_screen()
		Screens.BRIEFING: _draw_briefing_screen()
		Screens.PLAY: pass
		Screens.PAUSE: _draw_pause_screen()
		Screens.UPGRADE: _draw_upgrade_screen()
		Screens.CLEAR: _draw_clear_screen()
		Screens.GAME_OVER: _draw_game_over_screen()
		Screens.CONTROLS: _draw_controls_screen()
		Screens.PRIVACY: _draw_privacy_screen()

func _draw_stage() -> void:
	_draw_background()
	_draw_world()
	_draw_pickups()
	_draw_projectiles()
	_draw_enemies()
	_draw_player()
	_draw_particles()
	if ultimate_flash > 0.0:
		var flash_alpha := clampf(ultimate_flash / 0.24, 0.0, 1.0) * 0.24
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1.0, 0.95, 0.70, flash_alpha))
	_draw_hud()
	_draw_pickup_notice()
	_draw_touch_controls()
	if level_banner > 0.0:
		var alpha := minf(0.86, level_banner)
		draw_rect(Rect2(130, 175, 700, 94), Color(0.015, 0.025, 0.075, alpha))
		_draw_label(str(mission_data.get("title", "NEON HUNTERS")), 145, 210, 23, Color(environment_data.get("neon", "#31efff")), 670)
		_draw_label(str(environment_data.get("name", "NEON DISTRICT")) + "  //  OPERATION %02d" % int(mission_data.get("number", 1)), 145, 241, 14, Color("#d7eaff"), 670)
	_draw_tutorial_hint()

func _draw_menu_backdrop() -> void:
	var env_index := int(mission_data.get("environment", 0))
	_draw_environment_plate(env_index, 0.24)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.015, 0.022, 0.06, 0.42))
	var neon := Color(str(environment_data.get("neon", "#31efff"))) if not environment_data.is_empty() else Color("#31efff")
	for i in range(28):
		var x := float((i * 173 + 61) % 950)
		var y := float((i * 89 + 27) % 350)
		draw_rect(Rect2(x, y, 2, 2), Color(neon, 0.26 + float(i % 4) * 0.1))
	for i in range(13):
		var y := float(392 + i * 13)
		draw_line(Vector2(0, y), Vector2(VIEW_W, y), Color(neon, 0.055), 1.0)

func _draw_background() -> void:
	var max_scroll := maxf(1.0, world_width - VIEW_W)
	_draw_environment_plate(int(mission_data.get("environment", 0)), camera_x / max_scroll)

func _draw_environment_plate(environment_index: int, scroll_fraction: float) -> void:
	var sky := Color(str(environment_data.get("sky", "#080b20"))) if not environment_data.is_empty() else Color("#080b20")
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), sky)
	var selected_environment := posmod(environment_index, BACKGROUND_PATHS.size())
	if background_texture_index != selected_environment or background_texture == null:
		background_texture = load(BACKGROUND_PATHS[selected_environment]) as Texture2D
		background_texture_index = selected_environment if background_texture != null else -1
	if background_texture == null:
		return
	var texture: Texture2D = background_texture
	var source_size := texture.get_size()
	var draw_height := VIEW_H + 60.0
	var source_width := minf(source_size.x, source_size.y * VIEW_W / draw_height)
	var source_range := maxf(0.0, source_size.x - source_width)
	var source_x := source_range * clampf(scroll_fraction, 0.0, 1.0)
	draw_texture_rect_region(texture, Rect2(0, 0, VIEW_W, draw_height), Rect2(source_x, 0, source_width, source_size.y))

func _draw_world() -> void:
	var ground := Color(str(environment_data.get("ground", "#111322")))
	var neon := Color(str(environment_data.get("neon", "#31efff")))
	var accent := Color(str(environment_data.get("accent", "#ff477e")))
	draw_rect(Rect2(0, FLOOR_Y, VIEW_W, VIEW_H - FLOOR_Y), ground)
	draw_rect(Rect2(0, FLOOR_Y - 11, VIEW_W, 11), Color("#202d44"))
	draw_rect(Rect2(0, FLOOR_Y - 4, VIEW_W, 3), neon)
	for i in range(28):
		var x := float(i * 42) - fposmod(camera_x, 42.0)
		draw_line(Vector2(x, FLOOR_Y + 12), Vector2(x - 48, VIEW_H), Color(neon, 0.21), 2.0)
	for i in range(13):
		var x := float(i * 84) - fposmod(camera_x * 0.74, 84.0)
		draw_rect(Rect2(x, FLOOR_Y + 27, 42, 3), Color(accent, 0.3))
	for platform in platforms:
		var x: float = float(platform.x) - camera_x
		var y: float = float(platform.y)
		if x > -200 and x < VIEW_W + 100:
			draw_rect(Rect2(x, y, float(platform.w), 12), Color("#26364c"))
			draw_rect(Rect2(x, y, float(platform.w), 3), neon)
	for hazard in hazards:
		var x: float = float(hazard.x) - camera_x
		var w: float = float(hazard.w)
		if x > -100 and x < VIEW_W + 100:
			draw_rect(Rect2(x, FLOOR_Y - 8, w, 8), accent)
			for stripe in range(4):
				draw_line(Vector2(x + stripe * 16, FLOOR_Y), Vector2(x + stripe * 16 + 8, FLOOR_Y - 8), Color("#fff1c9"), 2.0)
	if run_mode == "STORY":
		var exit_x := world_width - camera_x - 88.0
		if exit_x > -40.0 and exit_x < VIEW_W + 40.0:
			draw_rect(Rect2(exit_x - 8, FLOOR_Y - 109, 38, 108), Color(neon, 0.13))
			draw_rect(Rect2(exit_x + 5, FLOOR_Y - 105, 8, 105), Color(neon, 0.8))
			draw_rect(Rect2(exit_x - 9, FLOOR_Y - 111, 37, 7), neon)

func _draw_player() -> void:
	if player.is_empty(): return
	var x: float = float(player.x) - camera_x
	var y: float = float(player.y)
	if x < -60 or x > VIEW_W + 60: return
	if float(player.invuln) > 0.0 and int(Time.get_ticks_msec() / 90) % 2 == 0: return
	var suit := Color(str(character_data.get("color", "#35e8ff")))
	var face := int(player.face)
	if selected_character < character_textures.size():
		var sprite_size := 112.0
		var sprite_y := y + float(player.get("h", 58.0)) - sprite_size
		var sprite_rect := Rect2(x - sprite_size * 0.5, sprite_y, sprite_size, sprite_size)
		if face < 0:
			draw_set_transform(Vector2(x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(character_textures[selected_character], sprite_rect, false)
		if face < 0:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var accent := Color(str(character_data.get("accent", "#e8fbff")))
		draw_rect(Rect2(x - 13, y + 7, 26, 29), Color("#182237"))
		draw_rect(Rect2(x - 11, y + 13, 22, 19), suit)
		draw_rect(Rect2(x - 9, y - 8, 19, 21), Color("#dba981"))
		draw_rect(Rect2(x - 13, y - 12, 27, 9), Color("#222b43"))
		draw_rect(Rect2(x - 10, y - 2, 20, 5), accent)
		draw_rect(Rect2(x - 15, y + 10, 30, 5), Color("#29354b"))
		draw_rect(Rect2(x - 9, y + 37, 7, 17), Color("#38465f"))
		draw_rect(Rect2(x + 2, y + 37, 7, 17), Color("#38465f"))
		draw_rect(Rect2(x - 12, y + 52, 13, 6), accent)
		draw_rect(Rect2(x + 1, y + 52, 13, 6), accent)
		draw_rect(Rect2(x + (10 if face > 0 else -28), y + 18, 23, 5), Color("#9eafc4"))
		draw_rect(Rect2(x + (29 if face > 0 else -31), y + 17, 7, 7), Color("#d8faff"))
	if float(player.ability_time) > 0.0 and str(character_data.get("ability_kind", "")) == "shield":
		draw_arc(Vector2(x, y + 28), 31.0, 0.0, TAU, 28, Color(suit, 0.85), 3.0)

func _draw_enemies() -> void:
	for enemy in enemies:
		if bool(enemy.dead): continue
		var x: float = float(enemy.x) - camera_x
		if x < -100 or x > VIEW_W + 100: continue
		var y: float = float(enemy.y)
		var boss: bool = bool(enemy.boss)
		var color := Color(str(enemy.color))
		var phase := sin(float(enemy.phase)) * 2.0
		var w := 150.0 if boss else 30.0
		var h := 90.0 if boss else 50.0
		var body_y := y + (15.0 if boss else 8.0)
		if boss:
			if boss_texture != null:
				var boss_size := 194.0
				var boss_top := FLOOR_Y - boss_size + phase
				draw_texture_rect(boss_texture, Rect2(x - boss_size * 0.5, boss_top, boss_size, boss_size), false)
				_draw_label(str(enemy.name), x - 130, boss_top - 8.0, 12, Color("#ffe5a6"), 260)
			else:
				draw_rect(Rect2(x - 45, y + 18 + phase, 90, 75), Color("#202136"))
				draw_rect(Rect2(x - 50, y + 6 + phase, 100, 26), color)
				draw_rect(Rect2(x - 34, y - 2 + phase, 68, 18), Color("#39415a"))
				draw_rect(Rect2(x - 24, y + 35 + phase, 48, 8), Color("#ffdf80"))
				draw_rect(Rect2(x - 46, y + 83 + phase, 30, 10), Color("#35394f"))
				draw_rect(Rect2(x + 16, y + 83 + phase, 30, 10), Color("#35394f"))
				draw_rect(Rect2(x - 59, y + 35, 14, 34), color)
				draw_rect(Rect2(x + 45, y + 35, 14, 34), color)
		else:
			if enemy_texture != null:
				var sprite_index := 1 if str(enemy.archetype) == "flyer" else (2 if str(enemy.archetype) in ["brute", "shield"] else 0)
				var source_width := float(enemy_texture.get_width()) / 3.0
				var sprite_size := 66.0 if sprite_index == 1 else (64.0 if sprite_index == 2 else 60.0)
				var sprite_bottom := y + 52.0 + (phase if sprite_index == 1 else 0.0)
				draw_texture_rect_region(enemy_texture, Rect2(x - sprite_size * 0.5, sprite_bottom - sprite_size, sprite_size, sprite_size), Rect2(float(sprite_index) * source_width, 0, source_width, enemy_texture.get_height()))
			else:
				match str(enemy.archetype):
					"flyer":
						draw_rect(Rect2(x - 15, body_y + phase, 30, 24), color)
						draw_rect(Rect2(x - 25, body_y + 4 + phase, 11, 7), Color("#9feeff"))
						draw_rect(Rect2(x + 14, body_y + 4 + phase, 11, 7), Color("#9feeff"))
					"brute":
						draw_rect(Rect2(x - 20, body_y - 3, 40, 45), color)
						draw_rect(Rect2(x - 25, body_y + 7, 50, 12), Color("#384256"))
					"shield":
						draw_rect(Rect2(x - 15, body_y, 30, 42), color)
						draw_rect(Rect2(x - 23, body_y + 3, 9, 37), Color("#b7cbd9"))
					_:
						draw_rect(Rect2(x - 14, body_y, 28, 40), color)
						draw_rect(Rect2(x - 17, body_y - 8, 34, 16), Color("#34374f"))
				draw_rect(Rect2(x - 10, body_y - 3, 20, 4), Color("#ffd6e5"))
				draw_rect(Rect2(x - 13, body_y + 37, 9, 12), Color("#262d42"))
				draw_rect(Rect2(x + 4, body_y + 37, 9, 12), Color("#262d42"))
		var hp_y := FLOOR_Y - 210.0 if boss and boss_texture != null else y - 13.0
		draw_rect(Rect2(x - w * 0.5, hp_y, w, 5), Color("#371d32"))
		draw_rect(Rect2(x - w * 0.5, hp_y, w * clampf(float(enemy.hp) / maxf(1.0, float(enemy.max_hp)), 0.0, 1.0), 5), Color("#ff477e"))

func _draw_projectiles() -> void:
	for bullet in projectiles:
		var x: float = float(bullet.x) - camera_x
		var y: float = float(bullet.y)
		var tint := Color(str(bullet.color))
		if bool(bullet.grenade):
			draw_circle(Vector2(x, y), 7, tint)
			draw_circle(Vector2(x, y), 12, Color(tint, 0.22))
		else:
			var width := 12.0 if str(bullet.owner) == "enemy" else 18.0
			draw_rect(Rect2(x - width * 0.5, y - 3, width, 6), tint)
			draw_rect(Rect2(x - width * 0.5 - 5, y - 1, width + 8, 2), Color(tint, 0.3))

func _draw_pickups() -> void:
	var icons := {"weapon":"WPN", "health":"HP", "shard":"SHD", "rapid":"RAP", "damage":"DMG", "shield":"AEG", "grenade":"BMB", "magnet":"MAG"}
	for item in pickups:
		var x: float = float(item.get("x", 0.0)) - camera_x
		var y: float = float(item.get("y", 0.0))
		if x < -32.0 or x > VIEW_W + 32.0:
			continue
		var kind := str(item.get("kind", "shard"))
		var tint := Color("#67f7ff")
		match kind:
			"health": tint = Color("#7dff9c")
			"shard": tint = Color("#ffcf61")
			"rapid": tint = Color("#ffe66d")
			"damage": tint = Color("#ff5a91")
			"shield": tint = Color("#7c9dff")
			"grenade": tint = Color("#ff9b38")
			"magnet": tint = Color("#b47bff")
		draw_circle(Vector2(x, y), 16.0, Color(tint, 0.17))
		draw_rect(Rect2(x - 10.0, y - 10.0, 20.0, 20.0), Color("#11172d", 0.94))
		draw_rect(Rect2(x - 10.0, y - 10.0, 20.0, 20.0), tint, false, 2.0)
		_draw_label(str(icons.get(kind, "?")), x - 14.0, y + 4.0, 8, Color("#f5fbff"), 28.0)

func _draw_particles() -> void:
	for p in particles:
		var tint := Color(str(p.color))
		draw_rect(Rect2(float(p.x) - camera_x, float(p.y), float(p.size), float(p.size)), Color(tint, clampf(float(p.life) * 2.5, 0.0, 1.0)))

func _draw_hud() -> void:
	var neon := Color(str(environment_data.get("neon", "#31efff")))
	var hp := int(player.get("hp", 0))
	var max_hp := maxi(1, int(player.get("max_hp", 1)))
	var hp_ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(13, 12, 300, 76), Color(0.015, 0.025, 0.07, 0.88))
	_draw_label("%s  //  %03d / %03d HP" % [str(character_data.get("name", "HUNTER")), hp, max_hp], 25, 34, 13, Color("#eafaff"), 275)
	draw_rect(Rect2(25, 43, 268, 12), Color("#382439"))
	draw_rect(Rect2(25, 43, 268.0 * hp_ratio, 12), Color("#ff477e"))
	draw_rect(Rect2(25, 43, 268.0 * hp_ratio, 3), Color("#ff9cae"))
	_draw_label("SCORE %07d" % score, 25, 75, 13, Color("#ffe7ae"), 140)
	_draw_label("SHARDS %03d" % shards, 170, 75, 13, Color("#ffc65e"), 125)
	draw_rect(Rect2(326, 12, 310, 48), Color(0.015, 0.025, 0.07, 0.82))
	var weapon_count := Data.WEAPON_NAMES.size()
	if weapon_count > 0:
		var weapon_index := posmod(int(player.get("weapon", 0)), weapon_count)
		player["weapon"] = weapon_index
		var weapon: Dictionary = Data.weapon(weapon_index, int(player.get("weapon_level", 0)))
		_draw_label(str(weapon.get("name", "VOLT PISTOL")), 340, 33, 15, Color(str(weapon.get("color", "#67f7ff"))), 280)
		_draw_label("TIER %d  •  MK.%d  •  %02d / %02d" % [int(weapon.get("tier", 1)), int(player.get("weapon_level", 0)), weapon_index + 1, weapon_count], 340, 52, 11, Color("#c5d5e6"), 280)
	else:
		_draw_label("WEAPON SYSTEM OFFLINE", 340, 40, 13, Color("#ff5a91"), 280)
	draw_rect(Rect2(326, 66, 310, 29), Color(0.015, 0.025, 0.07, 0.88))
	var ult_color := Color("#ffdc69") if ultimate_charge >= 100.0 else neon
	var ult_text := "ULTIMATE READY // TAP SKILL" if ultimate_charge >= 100.0 else "ULTIMATE CHARGE  %03d%%" % int(ultimate_charge)
	_draw_label(ult_text, 340, 79, 11, ult_color, 282)
	draw_rect(Rect2(340, 84, 282, 6), Color("#302a43"))
	draw_rect(Rect2(340, 84, 282.0 * clampf(ultimate_charge / 100.0, 0.0, 1.0), 6), ult_color)
	draw_rect(Rect2(660, 12, 205, 48), Color(0.015, 0.025, 0.07, 0.82))
	_draw_label(str(environment_data.get("name", "NEON DISTRICT")), 671, 32, 12, neon, 182)
	var mission_hint := "WAVE %02d" % wave_number if run_mode == "SURVIVAL" else ("BOSS %02d / 12" % (boss_rush_index + 1) if run_mode == "BOSS RUSH" else "OP %02d / 24" % campaign_mission)
	_draw_label(mission_hint, 671, 51, 12, Color("#fff0c6"), 180)
	var pause_rect := _pause_button_rect()
	draw_rect(pause_rect, Color(0.015, 0.025, 0.07, 0.92))
	draw_rect(Rect2(pause_rect.position.x + 4.0, pause_rect.position.y + 4.0, pause_rect.size.x - 8.0, pause_rect.size.y - 8.0), Color("#1b2940"))
	_draw_label("Ⅱ", pause_rect.position.x + 4.0, pause_rect.position.y + 35.0, 24, neon, pause_rect.size.x - 8.0)
	_draw_label("GRENADES %d" % int(player.get("grenades", 0)), 18, 109, 12, Color("#ffbd65"), 150)
	if combo_kills > 0 and combo_timer > 0.0:
		var combo_multiplier := mini(5, 1 + floori(float(combo_kills - 1) / 3.0))
		_draw_label("KILL STREAK %02d  //  x%d" % [combo_kills, combo_multiplier], 18, 137, 11, Color("#ffe18a"), 190)
		draw_rect(Rect2(18, 144, 150.0 * clampf(combo_timer / 3.0, 0.0, 1.0), 4), Color("#ffb957"))
	var buffs := PackedStringArray()
	if float(player.get("damage_boost_time", 0.0)) > 0.0: buffs.append("DMG %d" % int(ceil(float(player.damage_boost_time))))
	if float(player.get("rapid_fire_time", 0.0)) > 0.0: buffs.append("RAPID %d" % int(ceil(float(player.rapid_fire_time))))
	if float(player.get("shield_time", 0.0)) > 0.0: buffs.append("SHIELD %d" % int(ceil(float(player.shield_time))))
	if float(player.get("magnet_time", 0.0)) > 0.0: buffs.append("MAGNET %d" % int(ceil(float(player.magnet_time))))
	if not buffs.is_empty():
		_draw_label("BUFFS  •  " + "  ".join(buffs), 180, 110, 10, Color("#b8f5ff"), 680)
	if run_mode == "STORY":
		var progress := clampf(float(player.get("x", 0.0)) / maxf(1.0, world_width), 0.0, 1.0)
		draw_rect(Rect2(735, 66, 210, 7), Color("#35253c"))
		draw_rect(Rect2(735, 66, 210.0 * progress, 7), neon)
		_draw_label("DISTRICT %d%%" % int(progress * 100), 735, 89, 11, Color("#d8e7f5"), 210)
	for enemy in enemies:
		if bool(enemy.boss) and not bool(enemy.dead):
			draw_rect(Rect2(285, 99, 390, 9), Color("#3b2435"))
			draw_rect(Rect2(285, 99, 390.0 * clampf(float(enemy.hp) / maxf(1.0, float(enemy.max_hp)), 0.0, 1.0), 9), Color("#ff477e"))
			_draw_label(str(enemy.name), 285, 94, 11, Color("#ffe7ae"), 390)
			break

func _draw_pickup_notice() -> void:
	if pickup_notice_time <= 0.0 or pickup_notice == "":
		return
	var box := Rect2(333, 372, 294, 34)
	draw_rect(box, Color(0.015, 0.025, 0.07, 0.9))
	draw_rect(box, Color("#31efff", 0.62), false, 1.5)
	_draw_label(pickup_notice, box.position.x + 4.0, box.position.y + 22.0, 12, Color("#f1fbff"), box.size.x - 8.0)

func _draw_touch_controls() -> void:
	for control in _touch_control_layout():
		var rect: Rect2 = control.rect
		var active := _touch(str(control.action))
		var selected := screen == Screens.CONTROLS and str(control.action) == control_edit_selected
		var tint := Color(str(character_data.get("color", "#35e8ff")))
		var ultimate_ready := str(control.action) == "ability" and ultimate_charge >= 100.0
		var button_tint := Color("#ffcf57") if ultimate_ready else tint
		draw_rect(rect, Color(button_tint, control_opacity * (0.5 if active else 0.28)))
		draw_rect(rect, Color(button_tint, 0.95 if selected or ultimate_ready else control_opacity), false, 2.0 if selected or ultimate_ready else 1.5)
		if selected:
			draw_rect(rect.grow(4.0), Color("#fff3b0", 0.85), false, 2.0)
		if ultimate_ready:
			draw_rect(rect.grow(3.0), Color(button_tint, 0.72), false, 2.0)
		var button_label := "ULT!" if ultimate_ready else str(control.label)
		_draw_label(button_label, rect.position.x, rect.position.y + rect.size.y * 0.57, 11 if button_label.length() > 4 else 16, Color("#f1fbff"), rect.size.x)

func _draw_title_screen() -> void:
	_draw_logo(58)
	_draw_label("OFFLINE CYBERPUNK RUN // GUN", 110, 165, 15, Color("#b6cde1"), 740)
	_draw_label("24 OPERATIONS  •  3 HUNTERS  •  12 BOSS TARGETS", 96, 204, 16, Color("#f8d998"), 768)
	var controls_rect := _controls_entry_rect()
	draw_rect(controls_rect, Color("#14283d", 0.96))
	draw_rect(controls_rect, Color("#31efff", 0.72), false, 1.5)
	_draw_label("TOUCH CONTROL SETUP", controls_rect.position.x, controls_rect.position.y + 24.0, 13, Color("#eafaff"), controls_rect.size.x)
	var modes := [
		{"y":276.0, "title":"STORY CAMPAIGN", "detail":"24 OPERATIONS  •  SAVE BETWEEN MISSIONS", "color":"#31efff"},
		{"y":350.0, "title":"ENDLESS SURVIVAL", "detail":"HOLD THE DISTRICT  •  BEAT YOUR HIGH SCORE", "color":"#ffbf62"},
		{"y":424.0, "title":"BOSS RUSH", "detail":"12 UNIQUE TARGETS  •  NO BREATHERS", "color":"#ff5a91"}
	]
	for i in range(modes.size()):
		var card: Dictionary = modes[i]
		var y: float = float(card.y)
		var tint := Color(str(card.color))
		draw_rect(Rect2(205, y, 550, 58), Color(0.015, 0.025, 0.07, 0.9))
		draw_rect(Rect2(205, y, 5, 58), tint)
		draw_rect(Rect2(205, y, 550, 58), Color(tint, 0.55), false, 2.0)
		_draw_label(str(card.title), 220, y + 24, 17, tint, 520)
		_draw_label(str(card.detail), 220, y + 45, 11, Color("#d4e2ef"), 520)
	_draw_label("TAP A MODE  •  KEYBOARD 1 / 2 / 3", 0, 511, 12, Color("#8fa5bd"), 760)
	var privacy_rect := _privacy_entry_rect()
	draw_rect(privacy_rect, Color("#14283d", 0.96))
	draw_rect(privacy_rect, Color("#ff6a91", 0.72), false, 1.5)
	_draw_label("PRIVACY", privacy_rect.position.x, privacy_rect.position.y + 23.0, 12, Color("#f6eefa"), privacy_rect.size.x)

func _draw_controls_screen() -> void:
	_draw_menu_backdrop()
	_draw_label("TOUCH CONTROLS", 100, 70, 25, Color("#31efff"), 760)
	_draw_label("DRAG A BUTTON TO MOVE IT  •  SELECT THEN USE SIZE BUTTONS", 80, 104, 13, Color("#d8e7f5"), 800)
	for option in _control_editor_buttons():
		var rect: Rect2 = option.rect
		var active := (str(option.action) == "handed" and control_left_handed) or (str(option.action) == "done")
		var tint := Color("#31efff") if active else Color("#8da8c3")
		draw_rect(rect, Color(tint, 0.16))
		draw_rect(rect, Color(tint, 0.7), false, 1.5)
		var label := "LEFT-HAND ON" if str(option.action) == "handed" and control_left_handed else str(option.label)
		_draw_label(label, rect.position.x + 4.0, rect.position.y + 26.0, 12, Color("#f1fbff"), rect.size.x - 8.0)
	_draw_label("SELECTED: %s    BUTTON VISIBILITY: %d%%" % [control_edit_selected.to_upper(), int(control_opacity * 100.0)], 80, 223, 14, Color("#ffdf93"), 800)
	_draw_label("CHANGES SAVE AUTOMATICALLY", 80, 250, 12, Color("#aebfd3"), 800)
	_draw_touch_controls()
	_draw_label("TAP DONE TO RETURN", 80, 408, 12, Color("#8fa5bd"), 800)

func _draw_privacy_screen() -> void:
	_draw_label("PRIVACY & LOCAL DATA", 100, 75, 26, Color("#31efff"), 760)
	var panel := Rect2(100, 103, 760, 300)
	draw_rect(panel, Color(0.015, 0.025, 0.07, 0.94))
	draw_rect(panel, Color("#31efff", 0.75), false, 2.0)
	_draw_label("OFFLINE SINGLE-PLAYER GAME", 130, 143, 16, Color("#ffcf78"), 700)
	_draw_label("No account, ads, analytics, or online multiplayer.", 130, 190, 17, Color("#eafaff"), 700)
	_draw_label("The game does not collect or send personal information.", 130, 222, 15, Color("#d8e7f5"), 700)
	_draw_label("LOCAL SAVE", 130, 265, 13, Color("#31efff"), 700)
	_draw_label("Progress, scores, shards, preferences, and touch layout stay in private app storage on this device.", 130, 290, 13, Color("#d8e7f5"), 700)
	_draw_label("To erase the save, clear this app's storage or uninstall the game.", 130, 321, 13, Color("#d8e7f5"), 700)
	var open_rect := _privacy_open_rect()
	draw_rect(open_rect, Color("#14283d"))
	draw_rect(open_rect, Color("#ff6a91", 0.8), false, 1.5)
	_draw_label("VIEW FULL PRIVACY POLICY DRAFT", open_rect.position.x + 4.0, open_rect.position.y + 27.0, 13, Color("#f6eefa"), open_rect.size.x - 8.0)
	var back_rect := _privacy_back_rect()
	draw_rect(back_rect, Color("#14283d"))
	draw_rect(back_rect, Color("#31efff", 0.72), false, 1.5)
	_draw_label("BACK TO TITLE", back_rect.position.x, back_rect.position.y + 26.0, 13, Color("#eafaff"), back_rect.size.x)
	_draw_label("The linked policy still needs final publisher and contact details.", 100, 495, 12, Color("#9aabc0"), 760)

func _draw_tutorial_hint() -> void:
	if not tutorial_active or tutorial_step >= TUTORIAL_STEPS.size():
		return
	var prompt: Dictionary = TUTORIAL_STEPS[tutorial_step]
	var panel := Rect2(258, 125, 444, 104)
	draw_rect(panel, Color(0.012, 0.022, 0.065, 0.94))
	draw_rect(panel, Color("#31efff", 0.88), false, 2.0)
	_draw_label("FIELD TRAINING  //  STEP %d OF %d" % [tutorial_step + 1, TUTORIAL_STEPS.size()], panel.position.x + 8.0, panel.position.y + 23.0, 12, Color("#ffcf78"), panel.size.x - 16.0)
	_draw_label(str(prompt.title), panel.position.x + 10.0, panel.position.y + 52.0, 20, Color("#31efff"), panel.size.x - 20.0)
	_draw_label(str(prompt.detail), panel.position.x + 10.0, panel.position.y + 79.0, 13, Color("#e5eff8"), panel.size.x - 20.0)
	var skip_rect := _tutorial_skip_rect()
	draw_rect(skip_rect, Color("#18283c", 0.95))
	draw_rect(skip_rect, Color("#ff668e", 0.82), false, 1.5)
	_draw_label("SKIP TUTORIAL", skip_rect.position.x + 2.0, skip_rect.position.y + 24.0, 12, Color("#fff3f7"), skip_rect.size.x - 4.0)

func _draw_character_screen() -> void:
	_draw_logo(42)
	_draw_label("CHOOSE YOUR HUNTER  //  %s MODE" % run_mode, 120, 135, 16, Color("#d8e7f5"), 720)
	for i in range(Data.CHARACTERS.size()):
		var spec: Dictionary = Data.character(i)
		var x := 66.0 + float(i) * 281.0
		var selected := i == selected_character
		var tint := Color(str(spec.color))
		draw_rect(Rect2(x, 171, 260, 224), Color(0.02, 0.03, 0.085, 0.92))
		draw_rect(Rect2(x, 171, 260, 224), Color(tint, 0.95 if selected else 0.4), false, 2.0 if selected else 1.0)
		_draw_character_sprite(x + 130, 207, tint, Color(str(spec.accent)), i)
		_draw_label(str(spec.name), x + 8, 310, 22, tint, 244)
		_draw_label(str(spec.role), x + 8, 337, 11, Color("#d8e7f5"), 244)
		_draw_label(str(spec.ability), x + 8, 366, 13, Color("#ffdf93"), 244)
		_draw_label("HP %d     SPEED %d" % [int(spec.hp), int(float(spec.speed))], x + 8, 386, 12, Color("#adbed0"), 244)
	_draw_label("TAP A HUNTER TO SELECT  •  TAP DEPLOY TO START", 80, 451, 14, Color("#d8e7f5"), 800)
	draw_rect(Rect2(335, 465, 290, 47), Color("#13253b"))
	draw_rect(Rect2(335, 465, 290, 47), Color("#31efff", 0.76), false, 2.0)
	_draw_label("DEPLOY  //  ENTER", 335, 495, 16, Color("#eafaff"), 290)

func _draw_briefing_screen() -> void:
	_draw_stage()
	draw_rect(Rect2(88, 114, 784, 316), Color(0.015, 0.025, 0.07, 0.94))
	draw_rect(Rect2(88, 114, 784, 316), Color(str(environment_data.get("neon", "#31efff")), 0.8), false, 2.0)
	_draw_label("MISSION BRIEF  //  %02d OF 24" % campaign_mission, 125, 159, 16, Color("#ffcf78"), 710)
	_draw_label(str(mission_data.title), 125, 204, 27, Color(str(environment_data.get("neon", "#31efff"))), 710)
	_draw_label(str(environment_data.name) + "  •  " + str(environment_data.hazard.to_upper()) + " HAZARD ZONE", 125, 239, 14, Color("#d8e7f5"), 710)
	_draw_label("Recover the signal core. Leave no hunter behind.", 125, 284, 17, Color("#f4e7c8"), 710)
	_draw_label("HOSTILES  %02d      BOSS  %s" % [int(mission_data.enemy_count), str(Data.BOSS_NAMES[int(mission_data.boss_index)]) if int(mission_data.boss_index) >= 0 else "NONE"], 125, 328, 13, Color("#ff779a"), 710)
	_draw_label("MOVE  •  JUMP  •  FIRE  •  SWAP WEAPONS  •  USE YOUR HUNTER SKILL", 125, 359, 12, Color("#aebfd3"), 710)
	draw_rect(Rect2(342, 378, 276, 36), Color("#14283d"))
	_draw_label("TAP TO DROP IN", 342, 402, 14, Color("#e9fbff"), 276)

func _draw_pause_screen() -> void:
	draw_rect(Rect2(280, 130, 400, 300), Color(0.015, 0.025, 0.07, 0.96))
	draw_rect(Rect2(280, 130, 400, 300), Color("#31efff", 0.85), false, 2.0)
	_draw_label("RUN PAUSED", 300, 194, 28, Color("#31efff"), 360)
	for option in _pause_menu_layout():
		var rect: Rect2 = option.rect
		var tint := Color("#ffcf78") if str(option.action) == "restart" else Color("#31efff")
		if str(option.action) == "title": tint = Color("#ff668e")
		draw_rect(rect, Color(tint, 0.12))
		draw_rect(rect, Color(tint, 0.75), false, 2.0)
		_draw_label(str(option.label), rect.position.x + 8.0, rect.position.y + 30.0, 15, Color("#f1fbff"), rect.size.x - 16.0)

func _draw_upgrade_screen() -> void:
	_draw_menu_backdrop()
	_draw_label("DISTRICT SECURED", 120, 94, 28, Color("#31efff"), 720)
	_draw_label("MISSION %02d COMPLETE  •  CHOOSE ONE FIELD UPGRADE" % campaign_mission, 110, 135, 15, Color("#f4e7c8"), 740)
	var upgrades := [
		{"title":"OVERCHARGE", "detail":"Weapon damage +12%", "icon":"DMG", "color":"#ff6a91"},
		{"title":"HARDENED CORE", "detail":"Maximum HP +12", "icon":"HP+", "color":"#66f0ff"},
		{"title":"AFTERBURNER", "detail":"Movement speed +12", "icon":"SPD", "color":"#ffd068"}
	]
	for i in range(upgrades.size()):
		var card: Dictionary = upgrades[i]
		var x := 61.0 + float(i) * 282.0
		var tint := Color(str(card.color))
		draw_rect(Rect2(x, 190, 268, 194), Color(0.015, 0.025, 0.07, 0.92))
		draw_rect(Rect2(x, 190, 268, 194), Color(tint, 0.9 if i == current_upgrade else 0.38), false, 2.0 if i == current_upgrade else 1.0)
		_draw_label(str(card.icon), x + 8, 263, 32, tint, 252)
		_draw_label(str(card.title), x + 8, 307, 16, tint, 252)
		_draw_label(str(card.detail), x + 8, 337, 13, Color("#d8e7f5"), 252)
		_draw_label("TAP TO TAKE", x + 8, 365, 11, Color("#aebfd3"), 252)
	_draw_label("CHOOSE ONE  •  PROGRESS SAVES AUTOMATICALLY", 80, 437, 13, Color("#d8e7f5"), 800)

func _draw_clear_screen() -> void:
	_draw_menu_backdrop()
	if run_mode == "STORY" and campaign_mission >= Data.CAMPAIGN_MISSIONS:
		_draw_logo(91)
		_draw_label("ALL 24 OPERATIONS CLEARED", 110, 223, 23, Color("#ffcf78"), 740)
		_draw_label("THE NEON DISTRICT IS YOURS.  HUNTERS, STAND DOWN.", 90, 270, 15, Color("#d8e7f5"), 780)
		_draw_label("TAP TO RETURN TO BASE", 100, 365, 16, Color("#31efff"), 760)
	else:
		_draw_logo(99)
		_draw_label("BOSS RUSH COMPLETE", 100, 226, 25, Color("#ffcf78"), 760)
		_draw_label("12 TARGETS DOWN  •  FINAL SCORE %07d" % score, 100, 275, 16, Color("#d8e7f5"), 760)
		_draw_label("TAP TO RETURN TO BASE", 100, 365, 16, Color("#31efff"), 760)

func _draw_game_over_screen() -> void:
	_draw_menu_backdrop()
	_draw_label("HUNTER SIGNAL LOST", 110, 175, 29, Color("#ff557b"), 740)
	_draw_label("%s  //  SCORE %07d" % [run_mode, score], 100, 229, 17, Color("#f4e7c8"), 760)
	_draw_label("BEST FIELD SCORE  %07d" % best_score, 100, 267, 14, Color("#aebfd3"), 760)
	_draw_label("TAP UPPER PANEL TO RETURN  •  TAP LOWER PANEL TO RETRY", 80, 363, 13, Color("#31efff"), 800)

func _draw_character_sprite(center_x: float, top_y: float, tint: Color, accent: Color, variant: int) -> void:
	if variant < character_textures.size():
		draw_texture_rect(character_textures[variant], Rect2(center_x - 58, top_y - 19, 116, 116), false)
		return
	draw_rect(Rect2(center_x - 30, top_y + 32, 60, 62), Color("#192439"))
	draw_rect(Rect2(center_x - 26, top_y + 43, 52, 39), tint)
	draw_rect(Rect2(center_x - 22, top_y + 4, 44, 40), Color("#dca982"))
	draw_rect(Rect2(center_x - 30, top_y, 60, 16), Color("#29344c"))
	draw_rect(Rect2(center_x - 23, top_y + 25, 46, 8), accent)
	draw_rect(Rect2(center_x - 37, top_y + 44, 12, 40), Color("#34435c"))
	draw_rect(Rect2(center_x + 25, top_y + 44, 12, 40), Color("#34435c"))
	draw_rect(Rect2(center_x - 26, top_y + 81, 18, 24), Color("#303e56"))
	draw_rect(Rect2(center_x + 8, top_y + 81, 18, 24), Color("#303e56"))
	if variant == 1:
		draw_rect(Rect2(center_x - 42, top_y + 37, 10, 61), accent)
	elif variant == 2:
		draw_rect(Rect2(center_x - 12, top_y + 12, 24, 15), accent)
	draw_rect(Rect2(center_x + 26, top_y + 54, 53, 11), Color("#a6b9cb"))
	draw_rect(Rect2(center_x + 68, top_y + 52, 15, 15), accent)

func _draw_logo(y: float) -> void:
	draw_rect(Rect2(102, y - 32, 756, 88), Color(0.015, 0.025, 0.07, 0.88))
	draw_rect(Rect2(102, y - 32, 756, 4), Color("#31efff"))
	draw_rect(Rect2(102, y + 52, 756, 3), Color("#ff477e"))
	_draw_label("NEON HUNTERS", 118, y + 8, 37, Color("#e7fbff"), 724)
	_draw_label("ULTIMATE", 118, y + 43, 15, Color("#ff6a91"), 724)

func _draw_label(text: String, x: float, y: float, size: int, color: Color, width: float = 900.0) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)

