extends Node2D

const Navigation := preload("res://scripts/navigation.gd")
const Grenades := preload("res://scripts/grenades.gd")
const Visuals := preload("res://scripts/visuals.gd")
const Sounds := preload("res://scripts/sounds.gd")

const MAP_SIZE := Vector2(2000.0, 1600.0)
const MAP_BOUNDS := Vector2(1800.0, 900.0)
const MINIMAP_RECT := Rect2(1080.0, 560.0, 180.0, 100.0)
const SCENARIO_PATHS := ["res://data/first_battle.json", "res://data/second_battle.json", "res://data/third_battle.json", "res://data/fourth_battle.json"]
const PROGRESS_PATH := "user://galactic_front_progress.cfg"
const BLEEDOUT_SECONDS := 18.0
const FOG_CELL_SIZE := 100.0
# Un tireur collé à un couvert bas tire par-dessus : ce couvert ne gêne pas son tir.
const COVER_REACH := 36.0
const COVER_SEARCH := 160.0
const COVER_SEARCH_HOLDING := 60.0
const PINNED_SUPPRESSION := 0.48
const RECOVERED_SUPPRESSION := 0.25
const MIN_ZOOM := 0.65
const MAX_ZOOM := 2.5
const START_ZOOM := 1.6
const FORMATION_SPACING := 27.0
const ROW_DEPTH := 30.0
const SQUAD_SPACING := 135.0
# Deux soldats ne se tiennent pas plus près que cela.
const PERSONAL_SPACE := 14.0
# En avançant, un soldat s'arrête à cette distance d'un ennemi qu'il peut atteindre.
const ENGAGE_DISTANCE := 115.0
const COVER_ARRIVED := 18.0
# Les droïdes ne quittent pas le point pour des clones plus éloignés que cela du bord de la zone.
const GUARD_MARGIN := 110.0
const AID_SECONDS := 2.5
const CRAWL_SPEED := 9.0
# Ordres sous lesquels on avance sans s'arrêter ni chercher d'abri.
const MARCHING_COMMANDS := ["retreat", "move"]
const PLAYER := 0
const ENEMY := 1
const CLONE_COLOR := Color("#78c9db")
const DROID_COLOR := Color("#d58361")
const UNIT_PROFILES := {
	"medic": {"range": 0.0, "damage": 0.0, "close_damage": 0.0, "suppression": 0.0, "magazine": 0, "reload": 0.0, "cooldown": 0.0, "grenades": 0},
	"leader": {"range": 160.0, "damage": 12.0, "close_damage": 12.0, "suppression": 0.18, "magazine": 12, "reload": 2.0, "cooldown": 1.55, "grenades": 0},
	"rifle": {"range": 170.0, "damage": 13.0, "close_damage": 13.0, "suppression": 0.18, "magazine": 12, "reload": 2.0, "cooldown": 1.55, "grenades": 0},
	"long": {"range": 195.0, "damage": 15.0, "close_damage": 15.0, "suppression": 0.18, "magazine": 12, "reload": 2.0, "cooldown": 1.65, "grenades": 1},
	"scout": {"range": 180.0, "damage": 11.0, "close_damage": 11.0, "suppression": 0.14, "magazine": 14, "reload": 1.8, "cooldown": 1.5, "grenades": 0},
	"short": {"range": 130.0, "damage": 8.0, "close_damage": 16.0, "suppression": 0.18, "magazine": 12, "reload": 2.0, "cooldown": 1.35, "grenades": 1},
	"heavy": {"range": 205.0, "damage": 18.0, "close_damage": 18.0, "suppression": 0.28, "magazine": 8, "reload": 2.4, "cooldown": 1.15, "grenades": 0},
}
const UNIT_PROFILES_PATH := "res://data/unit_profiles.json"

var unit_profiles: Dictionary = UNIT_PROFILES.duplicate(true)
var squads: Array[Dictionary] = []
var cover: Array[Rect2] = []
var cover_types: Array[String] = []
var selected_squads: Array[int] = [0]
var control_groups: Dictionary = {}
var active_control_group := 0
var tracers: Array[Dictionary] = []
var reinforcement_waves: Array[Dictionary] = []
var reinforcement_notice := ""
var reinforcement_notice_timer := 0.0
var mission_select_open := false
var mission_preview_index := 0
var mission_preview: Dictionary = {}
var fog_cells: Array[Rect2] = []
var fog_cell_visible: Array[bool] = []
var fog_cell_explored: Array[bool] = []
var fog_refresh_timer := 0.0
var camera_offset := Vector2.ZERO
var camera_zoom := 1.0
var drag_origin := Vector2.ZERO
var drag_current := Vector2.ZERO
var is_selecting := false
var is_panning := false
var elapsed := 0.0
var battle_over := false
var paused := false
var help_open := false
var simulation_speed := 1.0
var result_text := ""
var font: Font
var objective_owner := -1
var objective_capturing_team := -1
var objective_contested := false
var objective_progress := 0.0
var objective_hold_time := 0.0
var objective_player_count := 0
var objective_enemy_count := 0
var objective_position := Vector2(650.0, 370.0)
var objective_capture_radius := 135.0
var objective_hold_seconds := 20.0
var scenario_title := "Relais de Kestrel"
var objective_name := "Relais"
var current_scenario_index := 0
var enemy_damage_multiplier := 1.0
var enemy_retreat_suppression := 0.68
var enemy_retreat_strength := 0.4
var progress_config := ConfigFile.new()
var mission_best_time := 0.0
var mission_victories := 0
var progress_path := PROGRESS_PATH
var navigator := Navigation.new()
var visuals := Visuals.new()
var grenade_config: Dictionary = Grenades.DEFAULTS.duplicate()
var grenades_in_flight: Array[Dictionary] = []
var blasts: Array[Dictionary] = []
var grenade_mode := false
var move_mode := false
var sounds := Sounds.new()
var show_states := false


func _ready() -> void:
	font = ThemeDB.fallback_font
	visuals.setup(self)
	_load_unit_profiles()
	grenade_config = Grenades.load_config()
	progress_config.load(progress_path)
	sounds.muted = bool(progress_config.get_value("audio", "muted", false))
	add_child(sounds)
	_start_scenario(0)


func _start_scenario(scenario_index: int) -> void:
	mission_select_open = false
	sounds.stop_all()
	current_scenario_index = posmod(scenario_index, SCENARIO_PATHS.size())
	var mission_section := "mission_" + str(current_scenario_index + 1)
	mission_best_time = float(progress_config.get_value(mission_section, "best_time", 0.0))
	mission_victories = int(progress_config.get_value(mission_section, "victories", 0))
	squads.clear()
	cover.clear()
	cover_types.clear()
	selected_squads.clear()
	control_groups.clear()
	tracers.clear()
	grenades_in_flight.clear()
	blasts.clear()
	grenade_mode = false
	move_mode = false
	reinforcement_waves.clear()
	reinforcement_notice = ""
	reinforcement_notice_timer = 0.0
	is_selecting = false
	is_panning = false
	objective_owner = -1
	objective_capturing_team = -1
	objective_contested = false
	objective_progress = 0.0
	objective_hold_time = 0.0
	objective_player_count = 0
	objective_enemy_count = 0
	elapsed = 0.0
	battle_over = false
	paused = false
	help_open = false
	simulation_speed = 1.0
	result_text = ""
	enemy_damage_multiplier = 1.0
	camera_offset = Vector2.ZERO
	camera_zoom = START_ZOOM
	if not _load_scenario():
		_load_default_scenario()
	navigator.setup(cover, MAP_SIZE)
	var first_player_squad := _player_squad_index(0)
	selected_squads.clear()
	if first_player_squad >= 0:
		selected_squads.append(first_player_squad)
	active_control_group = 1 if first_player_squad >= 0 else 0
	var default_group_number := 1
	for squad_index in range(squads.size()):
		if squads[squad_index].team != PLAYER:
			continue
		control_groups[default_group_number] = [squad_index]
		default_group_number += 1
		if default_group_number > 4:
			break
	_focus_camera((_selected_squads_center() + objective_position) * 0.5 if not selected_squads.is_empty() else objective_position)
	_refresh_player_visibility()
	_rebuild_fog_cells()


func _player_squad_index(ordinal: int) -> int:
	var player_index := 0
	for squad_index in range(squads.size()):
		if squads[squad_index].team != PLAYER:
			continue
		if player_index == ordinal:
			return squad_index
		player_index += 1
	return -1


func _select_all_player_squads() -> void:
	selected_squads.clear()
	for squad_index in range(squads.size()):
		if squads[squad_index].team == PLAYER:
			selected_squads.append(squad_index)
	active_control_group = 0


func _recall_control_group(group_number: int) -> void:
	var saved_group: Variant = control_groups.get(group_number, [])
	var valid_squads: Array[int] = []
	if saved_group is Array:
		for squad_index in saved_group:
			var index := int(squad_index)
			if index >= 0 and index < squads.size() and squads[index].team == PLAYER and not valid_squads.has(index):
				valid_squads.append(index)
	selected_squads = valid_squads
	active_control_group = group_number if not valid_squads.is_empty() else 0


func _reload_selected_squads() -> void:
	for squad_index in selected_squads:
		if squad_index < 0 or squad_index >= squads.size():
			continue
		var squad: Dictionary = squads[squad_index]
		for unit_index in range(squad.units.size()):
			var unit: Dictionary = squad.units[unit_index]
			if unit.alive and not unit.wounded and unit.max_ammo > 0 and unit.ammo < unit.max_ammo and unit.reload <= 0.0:
				unit.reload = _profile(unit.role).reload
				squad.units[unit_index] = unit
		squads[squad_index] = squad


func _load_default_scenario() -> void:
	squads.clear()
	reinforcement_waves.clear()
	enemy_damage_multiplier = 1.0
	scenario_title = "Relais de Kestrel"
	cover = [
		Rect2(290, 190, 130, 32), Rect2(500, 370, 150, 34),
		Rect2(760, 190, 120, 34), Rect2(990, 400, 145, 32),
		Rect2(590, 90, 34, 105), Rect2(870, 500, 34, 105),
	]
	cover_types = ["bunker", "wall", "sandbag", "crate", "wall", "bunker"]
	objective_position = Vector2(650.0, 370.0)
	objective_capture_radius = 135.0
	objective_hold_seconds = 20.0
	objective_name = "Relais"
	_add_squad(PLAYER, Vector2(180, 280), "Clones — ligne", 10, "rifle")
	_add_squad(PLAYER, Vector2(180, 455), "Clones — appui", 8, "heavy", ["leader", "heavy", "heavy", "heavy", "heavy", "heavy", "heavy", "heavy"])
	_add_squad(ENEMY, Vector2(1090, 280), "Droids — ligne", 10, "rifle")
	_add_squad(ENEMY, Vector2(1090, 455), "Droids — appui", 8, "heavy")


func _load_scenario_briefing(scenario_index: int) -> Dictionary:
	var fallback := {"title": "Mission tactique", "objective": "Point de contrôle", "hold_seconds": 20.0, "enemy_damage_multiplier": 1.0, "reinforcement_count": 0}
	if scenario_index < 0 or scenario_index >= SCENARIO_PATHS.size():
		return fallback
	var file := FileAccess.open(SCENARIO_PATHS[scenario_index], FileAccess.READ)
	if file == null:
		return fallback
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return fallback
	var objective_value: Variant = parsed.get("objective", {})
	var objective: Dictionary = objective_value if objective_value is Dictionary else {}
	var reinforcement_value: Variant = parsed.get("reinforcements", [])
	var reinforcement_count: int = reinforcement_value.size() if reinforcement_value is Array else 0
	return {
		"title": str(parsed.get("title", fallback.title)),
		"objective": str(objective.get("name", fallback.objective)),
		"hold_seconds": float(objective.get("hold_seconds", fallback.hold_seconds)),
		"enemy_damage_multiplier": float(parsed.get("enemy_damage_multiplier", fallback.enemy_damage_multiplier)),
		"reinforcement_count": reinforcement_count,
	}


func _load_scenario() -> bool:
	var scenario_path: String = SCENARIO_PATHS[current_scenario_index]
	if not FileAccess.file_exists(scenario_path):
		return false
	var file := FileAccess.open(scenario_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("cover") or not parsed.has("squads"):
		return false
	var cover_data: Variant = parsed.get("cover")
	var squads_data: Variant = parsed.get("squads")
	if not (cover_data is Array) or not (squads_data is Array):
		return false
	cover.clear()
	cover_types.clear()
	squads.clear()
	var objective_value: Variant = parsed.get("objective", {"x": 650.0, "y": 370.0})
	var objective: Dictionary = objective_value if objective_value is Dictionary else {"x": 650.0, "y": 370.0}
	scenario_title = str(parsed.get("title", "Mission tactique")).strip_edges().substr(0, 40)
	if scenario_title.is_empty():
		scenario_title = "Mission tactique"
	enemy_damage_multiplier = clampf(float(parsed.get("enemy_damage_multiplier", 1.0)), 0.5, 2.0)
	# Les droïdes décrochent au-delà de cette suppression, ou réduits à cette fraction de l'effectif.
	enemy_retreat_suppression = clampf(float(parsed.get("enemy_retreat_suppression", 0.68)), 0.4, 1.0)
	enemy_retreat_strength = clampf(float(parsed.get("enemy_retreat_strength", 0.4)), 0.0, 0.8)
	objective_name = str(objective.get("name", "Point de contrôle")).strip_edges().substr(0, 24)
	if objective_name.is_empty():
		objective_name = "Point de contrôle"
	objective_position = _clamp_world_position(Vector2(float(objective.get("x", 650.0)), float(objective.get("y", 370.0))))
	objective_capture_radius = clampf(float(objective.get("capture_radius", 135.0)), 40.0, 400.0)
	objective_hold_seconds = clampf(float(objective.get("hold_seconds", 20.0)), 1.0, 600.0)
	for rect_data in cover_data:
		if rect_data is Array and rect_data.size() >= 4:
			var rect_position := Vector2(float(rect_data[0]), float(rect_data[1]))
			var rect_size := Vector2(float(rect_data[2]), float(rect_data[3]))
			if rect_size.x <= 0.0 or rect_size.y <= 0.0:
				continue
			rect_position.x = clampf(rect_position.x, 0.0, MAP_SIZE.x - 8.0)
			rect_position.y = clampf(rect_position.y, 0.0, MAP_SIZE.y - 8.0)
			rect_size.x = clampf(rect_size.x, 8.0, MAP_SIZE.x - rect_position.x)
			rect_size.y = clampf(rect_size.y, 8.0, MAP_SIZE.y - rect_position.y)
			cover.append(Rect2(rect_position, rect_size))
			cover_types.append(str(rect_data[4]) if rect_data.size() >= 5 else "wall")
	for squad_data in squads_data:
		if not (squad_data is Dictionary):
			continue
		var team_name: String = str(squad_data.get("team", ""))
		if team_name != "player" and team_name != "enemy":
			continue
		var center_value: Variant = squad_data.get("center", [0.0, 0.0])
		if not (center_value is Array) or center_value.size() < 2:
			continue
		var center_data: Array = center_value
		var team := PLAYER if team_name == "player" else ENEMY
		var unit_roles_value: Variant = squad_data.get("unit_roles", [])
		var unit_roles: Array = unit_roles_value if unit_roles_value is Array else []
		var center := _clamp_world_position(Vector2(float(center_data[0]), float(center_data[1])))
		var count := clampi(int(squad_data.get("count", 10)), 1, 30)
		_add_squad(team, center, str(squad_data.get("name", "Escouade")), count, str(squad_data.get("role", "rifle")), unit_roles)
	_load_reinforcement_waves(parsed.get("reinforcements", []))
	var has_player_squad := false
	var has_enemy_squad := false
	for squad in squads:
		if squad.team == PLAYER:
			has_player_squad = true
		else:
			has_enemy_squad = true
	return not cover.is_empty() and has_player_squad and has_enemy_squad


func _load_reinforcement_waves(data: Variant) -> void:
	reinforcement_waves.clear()
	if not (data is Array):
		return
	for wave_data in data:
		if not (wave_data is Dictionary):
			continue
		var team_name := str(wave_data.get("team", "enemy"))
		if team_name != "player" and team_name != "enemy":
			continue
		var center_value: Variant = wave_data.get("center", [])
		if not (center_value is Array) or center_value.size() < 2:
			continue
		var arrival_time := float(wave_data.get("time", 0.0))
		if arrival_time <= 0.0:
			continue
		var center_data: Array = center_value
		var role := str(wave_data.get("role", "rifle"))
		if role != "rifle" and role != "heavy":
			role = "rifle"
		var unit_roles_value: Variant = wave_data.get("unit_roles", [])
		var unit_roles: Array = unit_roles_value if unit_roles_value is Array else []
		var squad_name := str(wave_data.get("name", "Renforts")).strip_edges().substr(0, 40)
		if squad_name.is_empty():
			squad_name = "Renforts"
		reinforcement_waves.append({
			"time": clampf(arrival_time, 1.0, 900.0),
			"team": PLAYER if team_name == "player" else ENEMY,
			"name": squad_name,
			"center": _clamp_world_position(Vector2(float(center_data[0]), float(center_data[1]))),
			"count": clampi(int(wave_data.get("count", 6)), 1, 30),
			"role": role,
			"unit_roles": unit_roles.duplicate(),
			"spawned": false,
		})


func _add_squad(team: int, center: Vector2, label: String, count: int, role: String, unit_roles: Array = []) -> void:
	var soldiers: Array[Dictionary] = []
	var clone_roles: Array[String] = ["leader", "medic", "long", "long", "long", "short", "short", "short", "heavy", "heavy"]
	for i in range(count):
		var row := i / 5
		var col := i % 5
		var soldier_role := "heavy" if role == "heavy" else "rifle"
		if i < unit_roles.size() and UNIT_PROFILES.has(str(unit_roles[i])):
			soldier_role = str(unit_roles[i])
		elif team == PLAYER and role == "rifle" and count == 10:
			soldier_role = clone_roles[i]
		var magazine := _magazine_size(soldier_role)
		soldiers.append({
			"pos": center + Vector2(col * FORMATION_SPACING - FORMATION_SPACING * 2.0, row * ROW_DEPTH - ROW_DEPTH * 0.5),
			"facing": (objective_position - center).normalized(),
			"hp": 100.0, "suppression": 0.0, "cooldown": randf_range(0.1, 0.8),
			"role": soldier_role, "fireteam": i % 2, "ammo": magazine, "max_ammo": magazine, "reload": 0.0, "alive": true,
			"visible_to_player": team == PLAYER,
			"last_seen_pos": Vector2.ZERO, "last_seen_time": -1.0,
			"wounded": false, "bleedout": 0.0,
			"grenades": int(_profile(soldier_role).grenades) if team == PLAYER else 0, "throw_cooldown": 0.0,
			"pinned": false, "cover_spot": Vector2.ZERO,
			"aid": 0.0, "aided_at": -10.0, "state": "en position",
		})
	var opening_order := objective_position if team == ENEMY else center
	if team == ENEMY:
		opening_order += Vector2(-36.0, -28.0) if role == "rifle" else Vector2(36.0, 28.0)
	squads.append({"team": team, "name": label, "units": soldiers, "order": opening_order,
		"home": center, "has_order": team == ENEMY, "role": role, "command": "attack_move",
		"formation": "line", "formation_facing": (objective_position - center).normalized(), "target_squad": -1, "target_offset": Vector2.ZERO,
		"waypoints": [], "fire_mode": "free", "ai_state": "advance", "retreat_timer": 0.0,
		"rally_cooldown": 0.0, "rally_flash": 0.0,
		"bound_team": 0, "bound_timer": 3.0, "bound_active": false})


func _process(delta: float) -> void:
	if help_open or mission_select_open:
		queue_redraw()
		return
	var camera_direction := Vector2.ZERO
	if not Input.is_key_pressed(KEY_CTRL):
		if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			camera_direction.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			camera_direction.x += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			camera_direction.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			camera_direction.y += 1.0
	if camera_direction != Vector2.ZERO:
		camera_offset += camera_direction.normalized() * 420.0 * delta / camera_zoom
		_clamp_camera()
	if battle_over or paused:
		queue_redraw()
		return
	delta *= simulation_speed
	elapsed += delta
	reinforcement_notice_timer = maxf(0.0, reinforcement_notice_timer - delta)
	_update_reinforcements()
	_update_tracers(delta)
	_update_grenades(delta)
	_update_objective(delta)
	for si in range(squads.size()):
		var squad: Dictionary = squads[si]
		squad.rally_cooldown = maxf(0.0, float(squad.get("rally_cooldown", 0.0)) - delta)
		squad.rally_flash = maxf(0.0, float(squad.get("rally_flash", 0.0)) - delta)
		var target_squad_index := int(squad.get("target_squad", -1))
		if target_squad_index >= 0 and target_squad_index < squads.size() and squads[target_squad_index].team != squad.team and _active_count(squads[target_squad_index]) > 0:
			var target_squad: Dictionary = squads[target_squad_index]
			if squad.team != PLAYER or target_squad.team != ENEMY or _squad_visible_to_player(target_squad):
				var target_center := _visible_squad_center_to_player(target_squad) if squad.team == PLAYER and target_squad.team == ENEMY else _squad_center(target_squad)
				squad.order = target_center + squad.get("target_offset", Vector2.ZERO)
				squad.has_order = true
		elif target_squad_index >= 0:
			squad.target_squad = -1
			squad.target_offset = Vector2.ZERO
			squad.order = _squad_center(squad)
			squad.has_order = true
			squad.command = "hold"
			squad.waypoints.clear()
		var visible_enemy_index := _visible_enemy_squad(si)
		if squad.team == ENEMY:
			var remaining_ratio := float(_active_count(squad)) / float(maxi(1, squad.units.size()))
			var suppression := _average_suppression(squad)
			if squad.ai_state == "retreat":
				squad.retreat_timer -= delta
				# Une escouade décimée reste repliée et défend sa position.
				if squad.retreat_timer <= 0.0 and remaining_ratio > enemy_retreat_strength and suppression < enemy_retreat_suppression * 0.55:
					squad.ai_state = "advance"
					squad.command = "attack_move"
					squad.has_order = false
			elif remaining_ratio <= enemy_retreat_strength or suppression >= enemy_retreat_suppression:
				squad.ai_state = "retreat"
				squad.retreat_timer = 4.5
				squad.command = "retreat"
				squad.order = squad.home
				squad.has_order = true
			if squad.ai_state == "advance":
				var player_center := _visible_squad_center_from(squad, squads[visible_enemy_index]) if visible_enemy_index >= 0 else Vector2.INF
				if player_center.distance_to(objective_position) <= objective_capture_radius + GUARD_MARGIN:
					if not squad.has_order or squad.order.distance_to(player_center) > 140.0:
						# S'arrêter à portée de tir, du côté d'où l'on vient.
						var approach := (_squad_center(squad) - player_center).normalized()
						squad.order = player_center + approach * 105.0 + Vector2(0.0, (si % 3 - 1) * 45.0)
						squad.command = "attack_move"
						squad.has_order = true
				elif not squad.has_order or squad.order.distance_to(objective_position) > 60.0:
					# Sinon ils tiennent le point, chaque escouade de son côté du mât.
					squad.order = objective_position + Vector2(0.0, (si % 3 - 1) * 50.0)
					squad.command = "attack_move"
					squad.has_order = true
			squads[si] = squad
		if not squad.waypoints.is_empty() and _squad_center(squad).distance_to(navigator.free_position(squad.order)) <= 45.0:
			squad.order = squad.waypoints.pop_front()
		if squad.command == "move" and squad.waypoints.is_empty() and _squad_center(squad).distance_to(navigator.free_position(squad.order)) <= 45.0:
			squad.command = "attack_move"
		var formation_direction: Vector2 = squad.order - _squad_center(squad)
		if formation_direction.length_squared() > 16.0:
			squad.formation_facing = formation_direction.normalized()
		var bounding_active: bool = squad.command == "attack_move" and visible_enemy_index >= 0
		squad.bound_active = bounding_active
		if bounding_active:
			squad.bound_timer -= delta
			if squad.bound_timer <= 0.0:
				squad.bound_team = 1 - squad.bound_team
				squad.bound_timer = 3.0
		else:
			squad.bound_timer = 0.0
		for ui in range(squad.units.size()):
			var unit: Dictionary = squad.units[ui]
			if not unit.alive:
				continue
			if unit.wounded:
				_update_wounded(squad, ui, unit, delta)
				squad.units[ui] = unit
				continue
			var suppression_recovery := 0.09
			if _has_nearby_leader(squad, unit.pos):
				suppression_recovery += 0.05
			unit.suppression = maxf(0.0, unit.suppression - delta * suppression_recovery)
			unit.cooldown -= delta
			unit.throw_cooldown = maxf(0.0, unit.throw_cooldown - delta)
			if unit.max_ammo > 0 and unit.reload > 0.0:
				unit.reload = maxf(0.0, unit.reload - delta)
				if unit.reload == 0.0:
					unit.ammo = unit.max_ammo
			elif unit.max_ammo > 0 and unit.ammo <= 0:
				unit.reload = _profile(unit.role).reload
			if unit.role == "medic":
				_process_medic(si, ui, squad, unit, delta)
				squad.units[ui] = unit
				continue
			var target := _nearest_visible_enemy(unit.pos, squad.team, int(squad.get("target_squad", -1)), _vision_range(str(unit.role)))
			if not target.is_empty():
				unit.facing = (target.pos - unit.pos).normalized()
			var target_range := _weapon_range(unit.role)
			var in_range: bool = target.size() > 0 and unit.pos.distance_to(target.pos) <= target_range and _has_line_of_sight(unit.pos, target.pos)
			var bounding_unit_advances: bool = bounding_active and unit.fireteam == squad.bound_team and not (in_range and unit.pos.distance_to(target.pos) <= ENGAGE_DISTANCE)
			var slot: Vector2 = navigator.free_position(_formation_point(squad, ui))
			_update_pinned(squad, ui, unit, slot)
			var has_cover: bool = unit.pinned and unit.cover_spot != Vector2.ZERO
			var running_to_cover: bool = has_cover and unit.pos.distance_to(unit.cover_spot) > COVER_ARRIVED
			# En repli ou en marche forcée on ne tire pas, sauf une fois arrivé.
			var may_fire: bool = squad.fire_mode == "free" and (not MARCHING_COMMANDS.has(squad.command) or unit.pos.distance_to(slot) <= 40.0)
			unit.state = _soldier_state(squad, unit, slot, in_range and may_fire and not bounding_unit_advances, running_to_cover)
			if in_range and may_fire and not bounding_unit_advances and not running_to_cover:
				if unit.reload <= 0.0 and unit.cooldown <= 0.0 and unit.ammo > 0:
					unit.cooldown = _profile(unit.role).cooldown
					unit.ammo -= 1
					var distance: float = unit.pos.distance_to(target.pos)
					var damage_multiplier := enemy_damage_multiplier if squad.team == ENEMY else 1.0
					var cover_multiplier := _cover_damage_multiplier(unit.pos, target.pos)
					target.hp -= _weapon_damage(unit.role, distance) * damage_multiplier * cover_multiplier
					target.suppression = minf(1.0, target.suppression + _profile(unit.role).suppression * damage_multiplier * cover_multiplier)
					tracers.append({"from": unit.pos, "to": target.pos, "color": CLONE_COLOR if squad.team == PLAYER else DROID_COLOR, "ttl": 0.12})
					_sound_at("shot_republic" if squad.team == PLAYER else "shot_droid", unit.pos, -9.0)
					if target.hp <= 0.0:
						target.hp = 1.0
						target.wounded = true
						target.bleedout = BLEEDOUT_SECONDS
						_sound_at("down", target.pos, -5.0)
			else:
				_move_unit(unit, unit.cover_spot if has_cover else slot, delta)
			squad.units[ui] = unit
		squads[si] = squad
	_separate_units(delta)
	_refresh_player_visibility()
	fog_refresh_timer += delta
	if fog_refresh_timer >= 0.25:
		fog_refresh_timer = 0.0
		_refresh_fog_cells()
	queue_redraw()


func _update_pinned(squad: Dictionary, unit_index: int, unit: Dictionary, slot: Vector2) -> void:
	if unit.suppression < RECOVERED_SUPPRESSION or MARCHING_COMMANDS.has(squad.command):
		unit.pinned = false
		unit.cover_spot = Vector2.ZERO
	elif not unit.pinned and unit.suppression > PINNED_SUPPRESSION:
		unit.pinned = true
		var threat := _nearest_enemy_unit(unit.pos, squad.team)
		if threat.is_empty():
			return
		var reach := COVER_SEARCH_HOLDING if squad.command == "hold" else COVER_SEARCH
		unit.cover_spot = _cover_position(unit.pos, slot, threat.pos, unit_index, reach)


func _soldier_state(squad: Dictionary, unit: Dictionary, slot: Vector2, shooting: bool, running_to_cover: bool) -> String:
	# La raison affichée suit les mêmes priorités que le comportement.
	if running_to_cover:
		return "cloué, court à l'abri"
	if unit.reload > 0.0:
		return "recharge"
	if shooting:
		return "tire à couvert" if unit.pinned and unit.cover_spot != Vector2.ZERO else "tire"
	if unit.pinned:
		return "cloué"
	if squad.command == "retreat":
		return "se replie"
	if squad.command == "move":
		return "marche"
	return "avance" if unit.pos.distance_to(slot) > 8.0 else "en position"


func _update_wounded(squad: Dictionary, unit_index: int, unit: Dictionary, delta: float) -> void:
	if elapsed - unit.aided_at < 0.2:
		unit.state = "soigné"
		return
	unit.aid = 0.0
	unit.bleedout -= delta
	if unit.bleedout <= 0.0:
		unit.alive = false
		unit.wounded = false
		_check_victory()
		return
	unit.state = "à terre"
	if squad.team != PLAYER:
		return
	# Un clone blessé rampe vers le médecin, sinon vers un abri.
	var medic := _nearest_active_medic(unit.pos, 260.0)
	var destination: Vector2 = medic.pos if not medic.is_empty() else unit.cover_spot
	if destination == Vector2.ZERO:
		var threat := _nearest_enemy_unit(unit.pos, squad.team)
		if threat.is_empty():
			return
		unit.cover_spot = _cover_position(unit.pos, unit.pos, threat.pos, unit_index, 110.0)
		destination = unit.cover_spot
	if destination != Vector2.ZERO and unit.pos.distance_to(destination) > 24.0:
		unit.state = "rampe vers un secours"
		unit.pos = _clamp_world_position(unit.pos.move_toward(navigator.next_waypoint(unit.pos, destination), CRAWL_SPEED * delta))


func _nearest_active_medic(from: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := reach
	for squad in squads:
		if squad.team != PLAYER:
			continue
		for unit in squad.units:
			if unit.alive and not unit.wounded and unit.role == "medic" and from.distance_to(unit.pos) < best_distance:
				best_distance = from.distance_to(unit.pos)
				best = unit
	return best


func _separate_units(delta: float) -> void:
	var standing: Array[Dictionary] = []
	for squad in squads:
		for unit in squad.units:
			if unit.alive and not unit.wounded:
				standing.append(unit)
	for i in standing.size():
		var first: Dictionary = standing[i]
		for j in range(i + 1, standing.size()):
			var second: Dictionary = standing[j]
			var apart: Vector2 = second.pos - first.pos
			if apart.length_squared() >= PERSONAL_SPACE * PERSONAL_SPACE:
				continue
			var distance := apart.length()
			var direction := apart / distance if distance > 0.01 else Vector2.from_angle(float(i * 7 + j))
			var push := direction * minf((PERSONAL_SPACE - distance) * 0.5, 30.0 * delta)
			first.pos = navigator.free_position(first.pos - push)
			second.pos = navigator.free_position(second.pos + push)


func _order_squads(target: Vector2, command: String, queue: bool = false, enemy_target: int = -1) -> void:
	# Les escouades se placent côte à côte, en travers de la marche, sans se croiser.
	var direction := target - _selected_squads_center()
	direction = direction.normalized() if direction.length_squared() > 1.0 else Vector2.RIGHT
	var lateral := Vector2(-direction.y, direction.x)
	if lateral.y < 0.0:
		lateral = -lateral
	var ordered := selected_squads.duplicate()
	ordered.sort_custom(func(a: int, b: int) -> bool: return lateral.dot(_squad_center(squads[a])) < lateral.dot(_squad_center(squads[b])))
	for i in ordered.size():
		var squad: Dictionary = squads[ordered[i]]
		var offset := lateral * ((float(i) - float(ordered.size() - 1) * 0.5) * SQUAD_SPACING)
		if queue and squad.has_order:
			squad.target_squad = -1
			squad.target_offset = Vector2.ZERO
			squad.waypoints.append(_clamp_world_position(target + offset))
		else:
			squad.target_squad = enemy_target
			squad.target_offset = offset if enemy_target >= 0 else Vector2.ZERO
			var center: Vector2 = _visible_squad_center_to_player(squads[enemy_target]) if enemy_target >= 0 else target
			squad.order = _clamp_world_position(center + offset)
			squad.has_order = true
			squad.waypoints.clear()
		squad.command = command
	_order_heard()


func _halt_selected_squads() -> void:
	for squad_index in selected_squads:
		var squad: Dictionary = squads[squad_index]
		squad.target_squad = -1
		squad.target_offset = Vector2.ZERO
		squad.order = _squad_center(squad)
		squad.has_order = false
		squad.command = "stop"
		squad.waypoints.clear()
	_order_heard()


func _move_unit(unit: Dictionary, destination: Vector2, delta: float) -> void:
	var waypoint: Vector2 = navigator.next_waypoint(unit.pos, destination)
	var movement: Vector2 = waypoint - unit.pos
	if movement.length_squared() > 0.01:
		unit.facing = movement.normalized()
	var speed: float = 58.0 * (1.0 - unit.suppression * 0.55)
	unit.pos = _clamp_world_position(unit.pos.move_toward(waypoint, speed * delta))


func _throw_grenade(target: Vector2) -> bool:
	var pick := Grenades.find_thrower(squads, selected_squads, target, grenade_config.range)
	if pick.is_empty():
		_show_notice("AUCUNE GRENADE DISPONIBLE")
		return false
	if not pick.in_range:
		_show_notice("CIBLE HORS DE PORTÉE DE GRENADE")
		return false
	var thrower: Dictionary = pick.unit
	thrower.grenades -= 1
	thrower.throw_cooldown = grenade_config.throw_cooldown
	thrower.cooldown = maxf(thrower.cooldown, grenade_config.throw_cooldown)
	thrower.facing = (target - thrower.pos).normalized()
	grenades_in_flight.append({"from": thrower.pos, "to": target, "time_left": grenade_config.flight_time, "duration": grenade_config.flight_time})
	_sound_at("throw", thrower.pos, -4.0)
	return true


func _update_grenades(delta: float) -> void:
	for i in range(blasts.size() - 1, -1, -1):
		blasts[i].ttl -= delta
		if blasts[i].ttl <= 0.0:
			blasts.remove_at(i)
	for i in range(grenades_in_flight.size() - 1, -1, -1):
		var grenade: Dictionary = grenades_in_flight[i]
		grenade.time_left -= delta
		if grenade.time_left > 0.0:
			continue
		Grenades.explode(squads, grenade.to, grenade_config, _blast_cover_factor, BLEEDOUT_SECONDS)
		blasts.append({"pos": grenade.to, "ttl": 0.45})
		_sound_at("explosion", grenade.to, -2.0)
		grenades_in_flight.remove_at(i)


func _blast_cover_factor(center: Vector2, position: Vector2) -> float:
	return _cover_damage_multiplier(center, position, 0.0)


func _sound_at(sound: String, world_position: Vector2, volume_db: float) -> void:
	# Ce qui se passe hors de l'écran s'entend moins fort.
	if not Rect2(0.0, 0.0, 1280.0, 720.0).grow(120.0).has_point(_world_to_screen(world_position)):
		volume_db -= 11.0
	sounds.play(sound, volume_db, 0.07)


func _order_heard() -> void:
	# Accusé de réception d'un ordre.
	if not selected_squads.is_empty():
		sounds.play("order", -8.0)


func _toggle_sound() -> void:
	sounds.muted = not sounds.muted
	if sounds.muted:
		sounds.stop_all()
	progress_config.set_value("audio", "muted", sounds.muted)
	progress_config.save(progress_path)
	_show_notice("SONS COUPÉS" if sounds.muted else "SONS ACTIVÉS")


func _show_notice(text: String) -> void:
	reinforcement_notice = text
	reinforcement_notice_timer = 3.0


func _update_reinforcements() -> void:
	for wave_index in range(reinforcement_waves.size()):
		var wave: Dictionary = reinforcement_waves[wave_index]
		if wave.spawned or elapsed < float(wave.time):
			continue
		var wave_roles: Variant = wave.get("unit_roles", [])
		var unit_roles: Array = wave_roles if wave_roles is Array else []
		_add_squad(int(wave.team), wave.center, str(wave.name), int(wave.count), str(wave.role), unit_roles)
		if int(wave.team) == PLAYER:
			var reinforcement_index := squads.size() - 1
			if not selected_squads.has(reinforcement_index):
				selected_squads.append(reinforcement_index)
			active_control_group = 0
		wave.spawned = true
		reinforcement_waves[wave_index] = wave
		reinforcement_notice = "RENFORTS DROÏDES DÉTECTÉS" if int(wave.team) == ENEMY else "RENFORTS CLONES DISPONIBLES"
		reinforcement_notice_timer = 4.5
		sounds.play("alert", -6.0)


func _has_pending_enemy_reinforcements() -> bool:
	for wave in reinforcement_waves:
		if int(wave.team) == ENEMY and not wave.spawned:
			return true
	return false


func _reinforcement_status() -> String:
	var next_arrival := INF
	var next_team := ENEMY
	for wave in reinforcement_waves:
		if not wave.spawned and float(wave.time) < next_arrival:
			next_arrival = float(wave.time)
			next_team = int(wave.team)
	if next_arrival == INF:
		return "Renforts déployés" if not reinforcement_waves.is_empty() else ""
	var team_label := "clones" if next_team == PLAYER else "droïdes"
	return "Renforts " + team_label + " dans " + str(ceili(maxf(0.0, next_arrival - elapsed))) + " s"


func _magazine_size(role: String) -> int:
	return _profile(role).magazine


func _weapon_range(role: String) -> float:
	return _profile(role).range


func _weapon_damage(role: String, distance: float) -> float:
	var profile: Dictionary = _profile(role)
	return profile.close_damage if role == "short" and distance <= 75.0 else profile.damage


func _profile(role: String) -> Dictionary:
	return unit_profiles.get(role, unit_profiles["rifle"])


func _has_nearby_leader(squad: Dictionary, position: Vector2) -> bool:
	for unit in squad.units:
		if unit.alive and not unit.wounded and unit.role == "leader" and position.distance_to(unit.pos) <= 150.0:
			return true
	return false


func _squad_has_active_leader(squad: Dictionary) -> bool:
	for unit in squad.units:
		if unit.alive and not unit.wounded and unit.role == "leader":
			return true
	return false


func _rally_status(squad: Dictionary) -> String:
	if not _squad_has_active_leader(squad):
		return "chef indisponible"
	var cooldown := float(squad.get("rally_cooldown", 0.0))
	if cooldown > 0.0:
		return "ralliement " + str(ceili(cooldown)) + " s"
	return "Y : rallier"


func _load_unit_profiles() -> void:
	if not FileAccess.file_exists(UNIT_PROFILES_PATH):
		return
	var file := FileAccess.open(UNIT_PROFILES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return
	var loaded: Dictionary = parsed
	for role in UNIT_PROFILES:
		if not loaded.has(role) or not (loaded[role] is Dictionary):
			loaded[role] = UNIT_PROFILES[role].duplicate(true)
			continue
		var profile: Dictionary = loaded[role]
		for key in UNIT_PROFILES[role]:
			var value: Variant = profile.get(key, UNIT_PROFILES[role][key])
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				value = UNIT_PROFILES[role][key]
			var numeric_value := float(value)
			match key:
				"range":
					profile[key] = clampf(numeric_value, 0.0, 400.0)
				"damage", "close_damage":
					profile[key] = clampf(numeric_value, 0.0, 100.0)
				"suppression":
					profile[key] = clampf(numeric_value, 0.0, 1.0)
				"magazine":
					profile[key] = clampi(roundi(numeric_value), 0, 100)
				"reload":
					profile[key] = clampf(numeric_value, 0.0, 30.0)
				"cooldown":
					profile[key] = clampf(numeric_value, 0.05, 30.0)
				"grenades":
					profile[key] = clampi(roundi(numeric_value), 0, 5)
		loaded[role] = profile
	unit_profiles = loaded


func _process_medic(squad_index: int, unit_index: int, squad: Dictionary, medic: Dictionary, delta: float) -> void:
	var patient := _nearest_wounded_ally(squad_index, medic.pos)
	var destination: Vector2 = navigator.free_position(_formation_point(squad, unit_index))
	medic.state = "suit l'escouade"
	if not patient.is_empty() and medic.pos.distance_to(patient.pos) < 210.0 and medic.suppression <= 0.8:
		medic.facing = (patient.pos - medic.pos).normalized()
		var patient_distance: float = medic.pos.distance_to(patient.pos)
		if patient_distance < 34.0:
			medic.state = "soigne"
			if patient.wounded:
				patient.aided_at = elapsed
				patient.aid += delta
				if patient.aid >= AID_SECONDS:
					patient.wounded = false
					patient.bleedout = 0.0
					patient.aid = 0.0
					patient.hp = 45.0
					patient.pinned = false
					patient.cover_spot = Vector2.ZERO
					_sound_at("revive", patient.pos, -6.0)
			else:
				patient.hp = minf(100.0, patient.hp + 16.0 * delta)
			medic.suppression = maxf(0.0, medic.suppression - delta * 0.16)
			return
		medic.state = "rejoint un blessé"
		destination = patient.pos
	if medic.suppression > 0.4:
		var threat := _nearest_enemy_unit(medic.pos, squad.team)
		var threat_position: Vector2 = threat.pos if not threat.is_empty() else medic.pos + Vector2(100, 0)
		var shelter := _cover_position(medic.pos, destination, threat_position, unit_index, COVER_SEARCH)
		if shelter != Vector2.ZERO:
			medic.state = "s'abrite"
			destination = shelter
	_move_unit(medic, destination, delta)


func _nearest_wounded_ally(squad_index: int, from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_score := INF
	for index in squads.size():
		if squads[index].team != squads[squad_index].team:
			continue
		for unit in squads[index].units:
			if not unit.alive or (not unit.wounded and unit.hp >= 99.0) or unit.role == "medic":
				continue
			# D'abord les blessés à terre, puis sa propre escouade, puis le plus proche.
			var score: float = from.distance_to(unit.pos) + (0.0 if unit.wounded else 1000.0) + (0.0 if index == squad_index else 100.0)
			if score < best_score:
				best_score = score
				best = unit
	return best


func _segment_hits_rect(from: Vector2, destination: Vector2, rect: Rect2) -> bool:
	return Navigation.segment_hits_rect(from, destination, rect)


func _formation_point(squad: Dictionary, index: int) -> Vector2:
	if not squad.has_order:
		return squad.units[index].pos
	var formation := str(squad.get("formation", "line"))
	var spread := FORMATION_SPACING - 2.0 if squad.role == "heavy" else FORMATION_SPACING
	var forward: Vector2 = squad.get("formation_facing", Vector2.RIGHT)
	if forward.length_squared() <= 0.01:
		forward = Vector2.RIGHT
	else:
		forward = forward.normalized()
	var lateral := Vector2(-forward.y, forward.x)
	var lateral_offset := 0.0
	var depth_offset := 0.0
	if formation == "wedge":
		var wedge_row := 0
		var wedge_row_start := 0
		while index >= wedge_row_start + wedge_row + 1:
			wedge_row_start += wedge_row + 1
			wedge_row += 1
		var wedge_col := index - wedge_row_start
		lateral_offset = float(wedge_col) * spread - float(wedge_row) * spread * 0.5
		depth_offset = -float(wedge_row) * ROW_DEPTH
	else:
		var columns := mini(squad.units.size(), 2) if formation == "column" else mini(squad.units.size(), 5)
		columns = maxi(1, columns)
		var grid_row := index / columns
		var grid_col := index % columns
		var grid_row_count := ceili(float(squad.units.size()) / float(columns))
		lateral_offset = float(grid_col) * spread - float(columns - 1) * spread * 0.5
		depth_offset = float(grid_row) * ROW_DEPTH - float(grid_row_count - 1) * ROW_DEPTH * 0.5
	return squad.order + lateral * lateral_offset + forward * depth_offset


func _cover_position(from: Vector2, destination: Vector2, threat: Vector2, slot: int, reach: float) -> Vector2:
	# Renvoie Vector2.ZERO s'il n'y a aucun poste abrité assez proche.
	var best := Vector2.ZERO
	var best_cost := INF
	var spread := float(slot % 5 - 2) * 14.0
	for rect in cover:
		var center := rect.get_center()
		var margin := 16.0
		var along_x := clampf(spread, -rect.size.x * 0.5, rect.size.x * 0.5)
		var along_y := clampf(spread, -rect.size.y * 0.5, rect.size.y * 0.5)
		var candidates := [
			Vector2(rect.position.x - margin, center.y + along_y),
			Vector2(rect.end.x + margin, center.y + along_y),
			Vector2(center.x + along_x, rect.position.y - margin),
			Vector2(center.x + along_x, rect.end.y + margin),
		]
		for point in candidates:
			var candidate: Vector2 = navigator.free_position(point)
			if from.distance_to(candidate) > reach:
				continue
			var exposure := _cover_damage_multiplier(threat, candidate)
			if exposure >= 1.0:
				continue
			# Un couvert bas est préférable : on peut encore riposter.
			var cost := from.distance_to(candidate) + candidate.distance_to(destination) * 0.18 + (60.0 if exposure <= 0.0 else 0.0)
			if cost < best_cost:
				best_cost = cost
				best = candidate
	return best


func _has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	for cover_index in range(cover.size()):
		var cover_type := cover_types[cover_index] if cover_index < cover_types.size() else "wall"
		if cover_type == "sandbag" or cover_type == "crate":
			continue
		if _segment_hits_rect(a, b, cover[cover_index]):
			return false
	return true


func _cover_damage_multiplier(a: Vector2, b: Vector2, shooter_reach: float = COVER_REACH) -> float:
	var multiplier := 1.0
	for cover_index in range(cover.size()):
		if not _segment_hits_rect(a, b, cover[cover_index]):
			continue
		var cover_type := cover_types[cover_index] if cover_index < cover_types.size() else "wall"
		if (cover_type == "sandbag" or cover_type == "crate") and cover[cover_index].grow(shooter_reach).has_point(a):
			continue
		match cover_type:
			"sandbag":
				multiplier *= 0.55
			"crate":
				multiplier *= 0.7
			_:
				return 0.0
	return multiplier


func _nearest_enemy_unit(from: Vector2, team: int) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for squad in squads:
		if squad.team == team:
			continue
		for unit in squad.units:
			if not unit.alive or unit.wounded:
				continue
			var distance: float = from.distance_to(unit.pos)
			if distance < best_distance:
				best_distance = distance
				best = unit
	return best


func _vision_range(role: String) -> float:
	if role == "scout":
		return 600.0
	if role == "long":
		return 500.0
	return 430.0


func _position_visible_to_player(position: Vector2) -> bool:
	for squad in squads:
		if squad.team != PLAYER:
			continue
		for observer in squad.units:
			if not observer.alive or observer.wounded:
				continue
			var distance: float = observer.pos.distance_to(position)
			if distance <= _vision_range(str(observer.role)) and _has_line_of_sight(observer.pos, position):
				return true
	return false


func _refresh_player_visibility() -> void:
	for squad_index in range(squads.size()):
		var squad: Dictionary = squads[squad_index]
		for unit_index in range(squad.units.size()):
			var unit: Dictionary = squad.units[unit_index]
			unit.visible_to_player = squad.team == PLAYER or _position_visible_to_player(unit.pos)
			if squad.team == ENEMY and unit.visible_to_player:
				unit.last_seen_pos = unit.pos
				unit.last_seen_time = elapsed
			squad.units[unit_index] = unit
		squads[squad_index] = squad


func _rebuild_fog_cells() -> void:
	fog_cells.clear()
	fog_cell_visible.clear()
	fog_cell_explored.clear()
	for x in range(0, int(MAP_SIZE.x), int(FOG_CELL_SIZE)):
		for y in range(0, int(MAP_SIZE.y), int(FOG_CELL_SIZE)):
			var cell := Rect2(Vector2(x, y), Vector2(FOG_CELL_SIZE, FOG_CELL_SIZE))
			var visible_now := _position_visible_to_player(cell.get_center())
			fog_cells.append(cell)
			fog_cell_visible.append(visible_now)
			fog_cell_explored.append(visible_now)
	fog_refresh_timer = 0.0


func _refresh_fog_cells() -> void:
	for fog_index in range(fog_cells.size()):
		var visible_now := _position_visible_to_player(fog_cells[fog_index].get_center())
		fog_cell_visible[fog_index] = visible_now
		if visible_now:
			fog_cell_explored[fog_index] = true


func _squad_visible_to_player(squad: Dictionary) -> bool:
	if squad.team == PLAYER:
		return true
	for unit in squad.units:
		if bool(unit.get("visible_to_player", false)):
			return true
	return false


func _visible_active_count(squad: Dictionary) -> int:
	var count := 0
	for unit in squad.units:
		if unit.alive and not unit.wounded and bool(unit.get("visible_to_player", false)):
			count += 1
	return count


func _visible_squad_center_to_player(squad: Dictionary) -> Vector2:
	var center := Vector2.ZERO
	var count := 0
	for unit in squad.units:
		if bool(unit.get("visible_to_player", false)):
			center += unit.pos
			count += 1
	return center / float(maxi(1, count))


func _visible_squad_center_from(observer_squad: Dictionary, target_squad: Dictionary) -> Vector2:
	var center := Vector2.ZERO
	var count := 0
	for target in target_squad.units:
		if not target.alive or target.wounded:
			continue
		for observer in observer_squad.units:
			if not observer.alive or observer.wounded:
				continue
			if observer.pos.distance_to(target.pos) <= _vision_range(str(observer.role)) and _has_line_of_sight(observer.pos, target.pos):
				center += target.pos
				count += 1
				break
	return center / float(maxi(1, count))


func _nearest_visible_enemy(from: Vector2, team: int, preferred_squad: int = -1, vision_range: float = 430.0) -> Dictionary:
	if preferred_squad >= 0 and preferred_squad < squads.size() and squads[preferred_squad].team != team:
		var preferred_target: Dictionary = {}
		var preferred_distance := INF
		for unit in squads[preferred_squad].units:
			if not unit.alive or unit.wounded:
				continue
			var distance: float = from.distance_to(unit.pos)
			if distance <= vision_range and distance < preferred_distance and bool(unit.get("visible_to_player", true)) and _has_line_of_sight(from, unit.pos):
				preferred_distance = distance
				preferred_target = unit
		return preferred_target
	var best: Dictionary = {}
	var best_distance := INF
	for squad in squads:
		if squad.team == team:
			continue
		for unit in squad.units:
			if not unit.alive or unit.wounded:
				continue
			var distance: float = from.distance_to(unit.pos)
			if distance <= vision_range and distance < best_distance and bool(unit.get("visible_to_player", true)) and _has_line_of_sight(from, unit.pos):
				best_distance = distance
				best = unit
	return best


func _visible_enemy_squad(index: int) -> int:
	var best_index := -1
	var best_distance := INF
	for i in range(squads.size()):
		if squads[i].team == squads[index].team or _living_count(squads[i]) == 0:
			continue
		for observer in squads[index].units:
			if not observer.alive or observer.wounded:
				continue
			for target in squads[i].units:
				if not target.alive or target.wounded:
					continue
				var distance: float = observer.pos.distance_to(target.pos)
				if distance <= _vision_range(str(observer.role)) and distance < best_distance and _has_line_of_sight(observer.pos, target.pos):
					best_distance = distance
					best_index = i
	return best_index


func _average_suppression(squad: Dictionary) -> float:
	var total := 0.0
	var count := 0
	for unit in squad.units:
		if unit.alive and not unit.wounded:
			total += unit.suppression
			count += 1
	return total / maxf(1.0, float(count))


func _squad_center(squad: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	for unit in squad.units:
		if unit.alive and not unit.wounded:
			sum += unit.pos
			count += 1
	if count == 0:
		for unit in squad.units:
			if unit.alive:
				sum += unit.pos
				count += 1
	return sum / maxf(1.0, float(count))


func _selected_squads_center() -> Vector2:
	var center := Vector2.ZERO
	var valid_count := 0
	for squad_index in selected_squads:
		if squad_index < 0 or squad_index >= squads.size():
			continue
		center += _squad_center(squads[squad_index])
		valid_count += 1
	return center / float(maxi(1, valid_count))


func _living_count(squad: Dictionary) -> int:
	var count := 0
	for unit in squad.units:
		if unit.alive:
			count += 1
	return count


func _active_count(squad: Dictionary) -> int:
	var count := 0
	for unit in squad.units:
		if unit.alive and not unit.wounded:
			count += 1
	return count


func _wounded_count(squad: Dictionary) -> int:
	var count := 0
	for unit in squad.units:
		if unit.alive and unit.wounded:
			count += 1
	return count


func _check_victory() -> void:
	var player_alive := false
	var enemy_alive := false
	for squad in squads:
		if _living_count(squad) > 0:
			if squad.team == PLAYER:
				player_alive = true
			else:
				enemy_alive = true
	if (not enemy_alive and not _has_pending_enemy_reinforcements()) or not player_alive:
		battle_over = true
		result_text = "Victoire de la République — droïdes neutralisés" if player_alive else "Défaite de la République — escouades neutralisées"
		sounds.play("victory" if player_alive else "defeat", -4.0)
		if player_alive:
			_record_mission_victory()


func _update_objective(delta: float) -> void:
	var nearby := [0, 0]
	for squad in squads:
		for unit in squad.units:
			if unit.alive and not unit.wounded and unit.pos.distance_to(objective_position) <= objective_capture_radius:
				nearby[squad.team] += 1
	objective_player_count = nearby[PLAYER]
	objective_enemy_count = nearby[ENEMY]
	if nearby[PLAYER] > 0 and nearby[ENEMY] > 0:
		objective_contested = true
		objective_hold_time = 0.0
		return
	objective_contested = false
	var team := PLAYER if nearby[PLAYER] > 0 else ENEMY if nearby[ENEMY] > 0 else -1
	if team < 0:
		objective_hold_time = 0.0
		return
	if objective_owner == team:
		objective_hold_time += delta
		if objective_hold_time >= objective_hold_seconds:
			battle_over = true
			result_text = "Victoire de la République — poste tenu" if team == PLAYER else "Défaite — les droïdes tiennent le poste"
			sounds.play("victory" if team == PLAYER else "defeat", -4.0)
			if team == PLAYER:
				_record_mission_victory()
		return
	objective_hold_time = 0.0
	if objective_capturing_team != team:
		objective_capturing_team = team
		objective_progress = 0.0
	var capture_speed := minf(nearby[team], 3.0) / 15.0
	objective_progress = minf(1.0, objective_progress + delta * capture_speed)
	if objective_progress >= 1.0:
		objective_owner = team
		objective_hold_time = 0.0
		sounds.play("capture" if team == PLAYER else "alert", -5.0)
		objective_capturing_team = -1


func _update_tracers(delta: float) -> void:
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i].ttl -= delta
		if tracers[i].ttl <= 0.0:
			tracers.remove_at(i)


func _objective_status() -> String:
	if objective_contested:
		return objective_name + " contesté"
	if objective_owner >= 0:
		var owner_name := "République" if objective_owner == PLAYER else "Droïdes"
		return objective_name + " · " + owner_name + " : " + str(int(objective_hold_time)) + "/" + str(int(objective_hold_seconds)) + " s"
	if objective_capturing_team >= 0:
		var team_name := "République" if objective_capturing_team == PLAYER else "Droïdes"
		return objective_name + " : " + team_name + " " + str(roundi(objective_progress * 100.0)) + "%"
	return objective_name + " : neutre"


func _battle_time_text() -> String:
	var total_seconds := int(elapsed)
	var minutes_text := str(floori(float(total_seconds) / 60.0))
	var seconds_text := str(total_seconds % 60)
	if minutes_text.length() < 2:
		minutes_text = "0" + minutes_text
	if seconds_text.length() < 2:
		seconds_text = "0" + seconds_text
	return "Temps " + minutes_text + ":" + seconds_text


func _battle_survivor_text() -> String:
	var player_survivors := 0
	var enemy_survivors := 0
	var player_wounded := 0
	var enemy_wounded := 0
	for squad in squads:
		if squad.team == PLAYER:
			player_survivors += _living_count(squad)
			player_wounded += _wounded_count(squad)
		else:
			enemy_survivors += _living_count(squad)
			enemy_wounded += _wounded_count(squad)
	return "Clones : " + str(player_survivors) + " (" + str(player_wounded) + " blessés)   ·   Droïdes : " + str(enemy_survivors) + " (" + str(enemy_wounded) + " blessés)"


func _battle_squad_result_text() -> String:
	var squad_results: Array[String] = []
	for squad in squads:
		if squad.team != PLAYER:
			continue
		var squad_name := str(squad.name).replace("Clones — ", "")
		squad_results.append(squad_name + " " + str(_living_count(squad)) + "/" + str(squad.units.size()) + " · blessés " + str(_wounded_count(squad)))
	return "Escouades : " + "   |   ".join(squad_results)


func _record_mission_victory() -> void:
	mission_victories += 1
	if mission_best_time <= 0.0 or elapsed < mission_best_time:
		mission_best_time = elapsed
	var mission_section := "mission_" + str(current_scenario_index + 1)
	progress_config.set_value(mission_section, "best_time", mission_best_time)
	progress_config.set_value(mission_section, "victories", mission_victories)
	progress_config.save(progress_path)


func _battle_record_text() -> String:
	if mission_best_time <= 0.0:
		return "Première victoire à inscrire"
	var best_seconds := int(mission_best_time)
	var best_minutes := str(floori(float(best_seconds) / 60.0))
	var best_remainder := str(best_seconds % 60)
	if best_minutes.length() < 2:
		best_minutes = "0" + best_minutes
	if best_remainder.length() < 2:
		best_remainder = "0" + best_remainder
	return "Meilleur temps : " + best_minutes + ":" + best_remainder + "   ·   Victoires : " + str(mission_victories)


func _campaign_record_text() -> String:
	var completed_missions := 0
	var total_victories := 0
	for mission_index in range(SCENARIO_PATHS.size()):
		var victories := int(progress_config.get_value("mission_" + str(mission_index + 1), "victories", 0))
		if victories > 0:
			completed_missions += 1
			total_victories += victories
	return "Campagne : " + str(completed_missions) + "/" + str(SCENARIO_PATHS.size()) + " missions gagnées   ·   " + str(total_victories) + " victoires"


func _unhandled_input(event: InputEvent) -> void:
	if mission_select_open:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_LEFT:
				mission_preview_index = posmod(mission_preview_index - 1, SCENARIO_PATHS.size())
				mission_preview = _load_scenario_briefing(mission_preview_index)
			elif event.keycode == KEY_RIGHT:
				mission_preview_index = posmod(mission_preview_index + 1, SCENARIO_PATHS.size())
				mission_preview = _load_scenario_briefing(mission_preview_index)
			elif event.keycode == KEY_ENTER:
				_start_scenario(mission_preview_index)
			elif event.keycode == KEY_F2 or event.keycode == KEY_ESCAPE:
				mission_select_open = false
			queue_redraw()
		return
	if help_open and not (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F1 or event.keycode == KEY_ESCAPE)):
		return
	if grenade_mode and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not MINIMAP_RECT.has_point(event.position):
			if _throw_grenade(_clamp_world_position(_screen_to_world(event.position))) and not event.shift_pressed:
				grenade_mode = false
			queue_redraw()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			grenade_mode = false
			queue_redraw()
			return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			move_mode = false
			if MINIMAP_RECT.has_point(event.position):
				camera_offset = _minimap_to_projected(event.position) - get_viewport_rect().size / (2.0 * camera_zoom)
				_clamp_camera()
				queue_redraw()
				return
			drag_origin = event.position
			drag_current = event.position
			is_selecting = true
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			is_panning = true
		elif event.button_index == MOUSE_BUTTON_RIGHT and not selected_squads.is_empty() and not battle_over:
			var world_target := _clamp_world_position(_screen_to_world(event.position))
			var enemy_target := _enemy_squad_at(world_target, PLAYER)
			if move_mode:
				_order_squads(world_target, "move", event.shift_pressed)
				move_mode = false
			elif event.shift_pressed:
				_order_squads(world_target, "attack_move", true)
			else:
				_order_squads(world_target, "attack_move", false, enemy_target)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(event.position, 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(event.position, 1.0 / 1.12)
	elif event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and is_selecting:
			is_selecting = false
			var additive_selection: bool = event.shift_pressed
			var toggle_selection: bool = event.ctrl_pressed
			if drag_origin.distance_to(event.position) > 10.0:
				_select_rectangle(drag_origin, event.position, additive_selection, toggle_selection)
			else:
				_select_at(_screen_to_world(event.position), additive_selection, toggle_selection)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			is_panning = false
	elif event is InputEventMouseMotion:
		if is_selecting:
			drag_current = event.position
		if is_panning:
			camera_offset -= event.relative / camera_zoom
			_clamp_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var group_number := 0
		# Touche physique : sur un clavier AZERTY la rangée du haut donne & é " '.
		match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
			KEY_1, KEY_KP_1:
				group_number = 1
			KEY_2, KEY_KP_2:
				group_number = 2
			KEY_3, KEY_KP_3:
				group_number = 3
			KEY_4, KEY_KP_4:
				group_number = 4
		if group_number > 0:
			if event.ctrl_pressed:
				if not selected_squads.is_empty():
					control_groups[group_number] = selected_squads.duplicate()
					active_control_group = group_number
			else:
				_recall_control_group(group_number)
		elif event.keycode == KEY_A and event.ctrl_pressed:
			_select_all_player_squads()
		elif event.keycode == KEY_F2:
			mission_select_open = true
			mission_preview_index = current_scenario_index
			mission_preview = _load_scenario_briefing(mission_preview_index)
			is_selecting = false
			is_panning = false
		elif event.keycode == KEY_F and not selected_squads.is_empty():
			_focus_camera(_selected_squads_center())
		elif event.keycode == KEY_H:
			for squad_index in selected_squads:
				squads[squad_index].target_squad = -1
				squads[squad_index].target_offset = Vector2.ZERO
				squads[squad_index].order = _squad_center(squads[squad_index])
				squads[squad_index].has_order = true
				squads[squad_index].command = "hold"
				squads[squad_index].waypoints.clear()
			_order_heard()
		elif event.keycode == KEY_T:
			for squad_index in selected_squads:
				squads[squad_index].target_squad = -1
				squads[squad_index].target_offset = Vector2.ZERO
				squads[squad_index].order = squads[squad_index].home
				squads[squad_index].has_order = true
				squads[squad_index].command = "retreat"
				squads[squad_index].waypoints.clear()
			_order_heard()
		elif event.keycode == KEY_O:
			_order_squads(objective_position, "attack_move")
		elif event.keycode == KEY_X:
			_halt_selected_squads()
		elif event.keycode == KEY_M and not battle_over:
			move_mode = not move_mode and not selected_squads.is_empty()
			grenade_mode = false
		elif event.keycode == KEY_F3:
			show_states = not show_states
		elif event.keycode == KEY_K:
			_toggle_sound()
		elif event.keycode == KEY_G:
			for squad_index in selected_squads:
				var next_mode := "hold_fire" if squads[squad_index].fire_mode == "free" else "free"
				squads[squad_index].fire_mode = next_mode
		elif event.keycode == KEY_L:
			_reload_selected_squads()
		elif event.keycode == KEY_Y:
			_order_heard()
			for squad_index in selected_squads:
				var rally_squad: Dictionary = squads[squad_index]
				if int(rally_squad.team) != PLAYER or not _squad_has_active_leader(rally_squad) or float(rally_squad.get("rally_cooldown", 0.0)) > 0.0:
					continue
				for unit_index in range(rally_squad.units.size()):
					var rally_unit: Dictionary = rally_squad.units[unit_index]
					if rally_unit.alive and not rally_unit.wounded:
						rally_unit.suppression = maxf(0.0, rally_unit.suppression - 0.32)
						rally_squad.units[unit_index] = rally_unit
				rally_squad.rally_cooldown = 24.0
				rally_squad.rally_flash = 1.0
				squads[squad_index] = rally_squad
		elif event.keycode == KEY_C:
			if not selected_squads.is_empty():
				var current_formation := str(squads[selected_squads[0]].get("formation", "line"))
				var next_formation := "line"
				if current_formation == "line":
					next_formation = "column"
				elif current_formation == "column":
					next_formation = "wedge"
				for squad_index in selected_squads:
					squads[squad_index].formation = next_formation
		elif event.keycode == KEY_E and not battle_over:
			grenade_mode = not grenade_mode and not selected_squads.is_empty()
			move_mode = false
		elif event.keycode == KEY_ESCAPE:
			if help_open:
				help_open = false
			elif grenade_mode or move_mode:
				grenade_mode = false
				move_mode = false
			else:
				selected_squads.clear()
				active_control_group = 0
				is_selecting = false
		elif event.keycode == KEY_F1:
			help_open = not help_open
			if help_open:
				is_selecting = false
				is_panning = false
		elif event.keycode == KEY_SPACE:
			paused = not paused
		elif event.keycode == KEY_V:
			simulation_speed = 2.0 if simulation_speed == 1.0 else 1.0
		elif event.keycode == KEY_R:
			_start_scenario(current_scenario_index)
		elif event.keycode == KEY_N and battle_over:
			_start_scenario(current_scenario_index + 1)
	queue_redraw()


func _screen_to_world(point: Vector2) -> Vector2:
	var projected := point / camera_zoom + camera_offset
	var x := projected.x - MAP_SIZE.y * 0.5
	var y := projected.y
	return Vector2(x + 2.0 * y, 2.0 * y - x)


func _clamp_world_position(point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, 0.0, MAP_SIZE.x), clampf(point.y, 0.0, MAP_SIZE.y))


func _zoom_at(point: Vector2, factor: float) -> void:
	var anchor := _world_to_projected(_screen_to_world(point))
	camera_zoom = clampf(camera_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	camera_offset = anchor - point / camera_zoom
	_clamp_camera()


func _clamp_camera() -> void:
	# Le centre de l'écran reste sur la carte.
	var half := get_viewport_rect().size / (2.0 * camera_zoom)
	camera_offset.x = clampf(camera_offset.x, -half.x, MAP_BOUNDS.x - half.x)
	camera_offset.y = clampf(camera_offset.y, -half.y, MAP_BOUNDS.y - half.y)


func _focus_camera(world_point: Vector2) -> void:
	camera_offset = _world_to_projected(world_point) - get_viewport_rect().size / (2.0 * camera_zoom)
	_clamp_camera()


func _select_at(point: Vector2, additive: bool = false, toggle: bool = false) -> void:
	active_control_group = 0
	var nearest := -1
	var clicked := _world_to_screen(point)
	var distance := 16.0 * camera_zoom
	for i in range(squads.size()):
		if squads[i].team != PLAYER:
			continue
		for unit in squads[i].units:
			if not unit.alive:
				continue
			var candidate := clicked.distance_to(visuals.body_center(unit.pos))
			if candidate < distance:
				distance = candidate
				nearest = i
	if nearest >= 0:
		if toggle:
			if selected_squads.has(nearest):
				selected_squads.erase(nearest)
			else:
				selected_squads.append(nearest)
		elif additive:
			if not selected_squads.has(nearest):
				selected_squads.append(nearest)
		else:
			selected_squads = [nearest]
	elif not additive and not toggle:
		selected_squads.clear()


func _enemy_squad_at(point: Vector2, team: int) -> int:
	var nearest := -1
	var clicked := _world_to_screen(point)
	var nearest_distance := 16.0 * camera_zoom
	for squad_index in range(squads.size()):
		if squads[squad_index].team == team:
			continue
		for unit in squads[squad_index].units:
			if not unit.alive or unit.wounded:
				continue
			if team == PLAYER and not bool(unit.get("visible_to_player", false)):
				continue
			var distance: float = clicked.distance_to(visuals.body_center(unit.pos))
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = squad_index
	return nearest


func _select_rectangle(screen_a: Vector2, screen_b: Vector2, additive: bool = false, toggle: bool = false) -> void:
	active_control_group = 0
	var selection := Rect2(screen_a, screen_b - screen_a).abs()
	var found: Array[int] = []
	for i in range(squads.size()):
		if squads[i].team != PLAYER:
			continue
		for unit in squads[i].units:
			if unit.alive and selection.has_point(_world_to_screen(unit.pos)):
				found.append(i)
				break
	if toggle:
		for squad_index in found:
			if selected_squads.has(squad_index):
				selected_squads.erase(squad_index)
			else:
				selected_squads.append(squad_index)
	elif additive:
		for squad_index in found:
			if not selected_squads.has(squad_index):
				selected_squads.append(squad_index)
	else:
		selected_squads = found


func _draw() -> void:
	draw_set_transform_matrix(_world_transform())
	var textured := visuals.draw_ground()
	if not textured:
		draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#27343a"))
		for x in range(20):
			for y in range(16):
				var tile_color := Color("#29373b") if (x + y) % 2 == 0 else Color("#2b393d")
				draw_rect(Rect2(Vector2(x * 100.0, y * 100.0), Vector2(100.0, 100.0)), tile_color)
	for x in range(0, 2000, 40):
		draw_line(Vector2(x, 0), Vector2(x, 1600), Color(0.75, 0.82, 0.8, 0.035), 1.0)
	for y in range(0, 1600, 40):
		draw_line(Vector2(0, y), Vector2(2000, y), Color(0.75, 0.82, 0.8, 0.035), 1.0)
	for fog_index in range(fog_cells.size()):
		if not fog_cell_visible[fog_index]:
			var fog_alpha := 0.42 if fog_cell_explored[fog_index] else 0.82
			draw_rect(fog_cells[fog_index], Color("#080d10", fog_alpha))
	var objective_color := Color("#d9d4a0")
	if objective_owner == PLAYER:
		objective_color = CLONE_COLOR
	elif objective_owner == ENEMY:
		objective_color = DROID_COLOR
	elif objective_capturing_team == PLAYER:
		objective_color = CLONE_COLOR
	elif objective_capturing_team == ENEMY:
		objective_color = DROID_COLOR
	if objective_contested:
		objective_color = Color("#d6b66f")
	draw_arc(objective_position, objective_capture_radius, 0.0, TAU, 48, Color(objective_color, 0.42), 2.0)
	if objective_progress > 0.0 and objective_owner < 0:
		draw_arc(objective_position, objective_capture_radius, -PI * 0.5, -PI * 0.5 + TAU * objective_progress, 48, objective_color, 4.0)
	draw_rect(Rect2(objective_position - Vector2(22, 22), Vector2(44, 44)), Color(objective_color, 0.55), false, 3.0)
	for remembered_squad in squads:
		if remembered_squad.team != ENEMY:
			continue
		for remembered_unit in remembered_squad.units:
			if bool(remembered_unit.get("visible_to_player", false)):
				continue
			var last_seen_time := float(remembered_unit.get("last_seen_time", -1.0))
			var memory_age := elapsed - last_seen_time
			if last_seen_time < 0.0 or memory_age > 9.0:
				continue
			var memory_alpha := clampf(1.0 - memory_age / 9.0, 0.0, 1.0) * 0.55
			var memory_position: Vector2 = remembered_unit.get("last_seen_pos", Vector2.ZERO)
			draw_arc(memory_position, 7.0, 0.0, TAU, 20, Color(DROID_COLOR, memory_alpha), 1.4)
			draw_line(memory_position + Vector2(-4.0, -4.0), memory_position + Vector2(4.0, 4.0), Color(DROID_COLOR, memory_alpha), 1.4)
			draw_line(memory_position + Vector2(-4.0, 4.0), memory_position + Vector2(4.0, -4.0), Color(DROID_COLOR, memory_alpha), 1.4)
	for i in range(squads.size()):
		var squad: Dictionary = squads[i]
		if squad.team == ENEMY and not _squad_visible_to_player(squad):
			continue
		var color := CLONE_COLOR if squad.team == PLAYER else DROID_COLOR
		var is_focused_target := false
		for selected_index in selected_squads:
			if selected_index >= 0 and selected_index < squads.size() and int(squads[selected_index].get("target_squad", -1)) == i:
				is_focused_target = true
				break
		if is_focused_target:
			var focused_center := _visible_squad_center_to_player(squad) if squad.team == ENEMY else _squad_center(squad)
			draw_arc(focused_center, 18.0, 0.0, TAU, 32, Color("#f28a3b"), 2.5)
		for unit in squad.units:
			if squad.team == ENEMY and not bool(unit.get("visible_to_player", false)):
				continue
			if not unit.alive or unit.wounded:
				continue
			# Disque d'équipe sous les pieds, pour distinguer les camps d'un coup d'œil.
			draw_circle(unit.pos, 7.5, Color(color.darkened(0.45), 0.8))
			if selected_squads.has(i):
				draw_arc(unit.pos, 10.0, 0, TAU, 28, Color(0.96, 0.9, 0.55, 0.78), 1.5)
				if unit.role == "scout":
					draw_arc(unit.pos, _vision_range("scout"), 0.0, TAU, 48, Color("#83e4b7", 0.16), 1.0)
			if unit.role == "leader" and squad.rally_flash > 0.0:
				var rally_ratio := clampf(squad.rally_flash, 0.0, 1.0)
				draw_arc(unit.pos, 10.0 + (1.0 - rally_ratio) * 13.0, 0.0, TAU, 28, Color("#f28a3b", rally_ratio), 2.0)
			if unit.suppression > 0.4:
				draw_arc(unit.pos, 11.0, -PI, PI * unit.suppression, 20, Color("#f0cf69"), 2.0)
	_draw_grenade_areas()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	visuals.draw_scene()
	visuals.draw_objective(objective_color)
	_draw_unit_gauges()
	visuals.draw_tracers()
	visuals.draw_sparks()
	_draw_grenades_in_flight()
	var objective_screen_position := _world_to_screen(objective_position)
	var objective_label_position := objective_screen_position + Vector2(-70.0, -52.0 * camera_zoom - 6.0)
	var used_labels: Array[Rect2] = [Rect2(objective_label_position, Vector2(140.0, 20.0))]
	for status_squad in squads:
		if _living_count(status_squad) <= 0:
			continue
		if status_squad.team == ENEMY and not _squad_visible_to_player(status_squad):
			continue
		var status_center := _visible_squad_center_to_player(status_squad) if status_squad.team == ENEMY else _squad_center(status_squad)
		var squad_screen_center := _world_to_screen(status_center)
		var team_color := CLONE_COLOR if status_squad.team == PLAYER else DROID_COLOR
		var status_text := ""
		var status_bar_color := team_color
		var status_bar_fill := 114.0
		if status_squad.team == PLAYER:
			var readiness_percent := _readiness(status_squad)
			status_bar_color = Color("#82c99a")
			if readiness_percent <= 35:
				status_bar_color = Color("#e57362")
			elif readiness_percent <= 65:
				status_bar_color = Color("#f0c45f")
			status_bar_fill = 114.0 * readiness_percent / 100.0
			status_text = str(status_squad.name) + " " + str(_living_count(status_squad)) + "/" + str(status_squad.units.size()) + " · " + str(readiness_percent) + "%"
		else:
			var visible_contacts := _visible_active_count(status_squad)
			if visible_contacts <= 0:
				continue
			status_text = "contacts repérés : " + str(visible_contacts)
		var status_banner := _free_label_rect(Rect2(squad_screen_center + Vector2(-62.0, -36.0 * camera_zoom - 26.0), Vector2(124.0, 26.0)), used_labels)
		used_labels.append(status_banner)
		draw_rect(status_banner, Color("#101719", 0.84))
		draw_rect(status_banner, Color(team_color, 0.72), false, 1.0)
		draw_string(font, status_banner.position + Vector2(5.0, 11.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, 114.0, 8, Color("#edf1e8"))
		draw_rect(Rect2(status_banner.position + Vector2(5.0, 17.0), Vector2(114.0, 4.0)), Color("#263238"))
		draw_rect(Rect2(status_banner.position + Vector2(5.0, 17.0), Vector2(status_bar_fill, 4.0)), status_bar_color)
	draw_rect(Rect2(objective_label_position, Vector2(140.0, 20.0)), Color("#101719", 0.78))
	draw_string(font, objective_label_position + Vector2(0.0, 15.0), objective_name, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 12, objective_color.lightened(0.25))
	_draw_order_preview()
	_draw_hud(objective_color)
	_draw_minimap()
	if is_selecting and drag_origin.distance_to(drag_current) > 4.0:
		draw_rect(Rect2(drag_origin, drag_current - drag_origin).abs(), Color(0.6, 0.85, 0.8, 0.12), true)
		draw_rect(Rect2(drag_origin, drag_current - drag_origin).abs(), Color("#9ad7d0"), false, 1.0)
	if reinforcement_notice_timer > 0.0:
		var notice_rect := Rect2(430.0, 626.0, 420.0, 30.0)
		draw_rect(notice_rect, Color("#101719", 0.9))
		draw_rect(notice_rect, Color("#f0c45f", 0.8), false, 1.0)
		draw_string(font, notice_rect.position + Vector2(0.0, 20.0), reinforcement_notice, HORIZONTAL_ALIGNMENT_CENTER, notice_rect.size.x, 14, Color("#f0c45f"))
	if help_open:
		draw_rect(Rect2(190, 90, 900, 550), Color("#11191d", 0.96))
		draw_rect(Rect2(190, 90, 900, 550), Color("#9ad7d0"), false, 1.5)
		draw_string(font, Vector2(230, 134), "COMMANDES TACTIQUES", HORIZONTAL_ALIGNMENT_LEFT, 820, 24, Color.WHITE)
		var help_lines := [
			"Clic gauche / glisser : sélectionner; Maj ajoute; Ctrl bascule la sélection",
			"1–4 : rappeler un groupe; Ctrl + 1–4 : mémoriser; Ctrl + A : tous les clones",
			"Clic droit sur le terrain : avancer et engager; sur un ennemi : concentrer le feu",
			"Maj + clic droit : ajouter un waypoint à l’ordre",
			"M puis clic droit : marche forcée, sans s’arrêter; X : halte sur place",
			"Blessés : ils rampent vers un secours; le médecin met 2,5 s à les relever; F3 : états",
			"E puis clic gauche : grenade (soldats à arme longue ou courte, une chacun)",
			"Une explosion blesse aussi les clones; murs et bunkers en protègent",
			"O : capturer le point; H : tenir; T : repli; C : formation du groupe",
			"G : feu libre / suspendu; L : recharger; Y : ralliement du chef",
			"Postes de formation translucides; poste du chef en orange",
			"Étiquettes de cohésion; contacts perdus : repère 9 s; éclaireurs voient loin",
			"Sous le feu, les soldats cherchent un couvert proche",
			"Sacs laissent passer 55% des dégâts; caisses 70%; murs/bunkers bloquent",
			"ZQSD (ou WASD) / flèches : caméra; clic milieu : glisser; molette : zoom; F : recentrer",
			"Espace : pause (les ordres restent possibles); V : vitesse double; R : rejouer",
			"F2 : choisir une mission (← / →, Entrée); N : mission suivante après résultat; K : son",
		]
		for i in range(help_lines.size()):
			draw_string(font, Vector2(230, 172 + i * 24), help_lines[i], HORIZONTAL_ALIGNMENT_LEFT, 820, 15, Color("#dce4df"))
		draw_string(font, Vector2(230, 615), "F1 ou Échap pour fermer", HORIZONTAL_ALIGNMENT_LEFT, 820, 13, Color("#9ad7d0"))
	if paused and not battle_over and not help_open:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.04, 0.28))
		draw_string(font, Vector2(0, 350), "PAUSE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color.WHITE)
		draw_string(font, Vector2(0, 380), "Appuie sur Espace pour reprendre", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))
	if battle_over:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.04, 0.55))
		draw_string(font, Vector2(0, 355), result_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color.WHITE)
		draw_string(font, Vector2(0, 389), _battle_time_text() + "   ·   " + _battle_survivor_text(), HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))
		draw_string(font, Vector2(0, 419), _battle_squad_result_text(), HORIZONTAL_ALIGNMENT_CENTER, 1280, 14, Color("#f0c45f"))
		draw_string(font, Vector2(0, 449), _battle_record_text(), HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))
		draw_string(font, Vector2(0, 479), _campaign_record_text(), HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))
		draw_string(font, Vector2(0, 509), "R : rejouer   ·   N : mission suivante", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))
	if mission_select_open:
		_draw_mission_selector()


func _draw_unit_gauges() -> void:
	# Jauges au-dessus des têtes, dessinées après les obstacles pour rester lisibles.
	for squad in squads:
		if squad.team == ENEMY and not _squad_visible_to_player(squad):
			continue
		for unit in squad.units:
			if not unit.alive or (squad.team == ENEMY and not bool(unit.get("visible_to_player", false))):
				continue
			var feet := _world_to_screen(unit.pos)
			var top := feet + Vector2(-8.0, -26.0 * camera_zoom - 4.0)
			if show_states and squad.team == PLAYER:
				draw_string(font, top + Vector2(-32.0, -3.0), str(unit.state), HORIZONTAL_ALIGNMENT_CENTER, 80.0, 8, Color("#f4f1d0"))
			if unit.wounded:
				var bleedout_ratio := clampf(unit.bleedout / BLEEDOUT_SECONDS, 0.0, 1.0)
				var cross := feet + Vector2(0.0, -14.0 * camera_zoom)
				draw_line(cross + Vector2(-4, -4), cross + Vector2(4, 4), Color("#f0d286"), 2.0)
				draw_line(cross + Vector2(4, -4), cross + Vector2(-4, 4), Color("#f0d286"), 2.0)
				draw_rect(Rect2(cross + Vector2(-8, 6), Vector2(16, 2)), Color("#1b2428"))
				draw_rect(Rect2(cross + Vector2(-8, 6), Vector2(16.0 * bleedout_ratio, 2)), Color("#f0b34a"))
				continue
			var health_ratio := clampf(unit.hp / 100.0, 0.0, 1.0)
			if health_ratio < 0.99:
				draw_rect(Rect2(top, Vector2(16, 3)), Color("#1b2428"))
				draw_rect(Rect2(top, Vector2(16.0 * health_ratio, 3)), Color(1.0 - health_ratio, health_ratio, 0.18))
			if unit.reload > 0.0:
				var reload_duration: float = _profile(unit.role).reload
				if reload_duration > 0.0:
					var reload_ratio := clampf(1.0 - unit.reload / reload_duration, 0.0, 1.0)
					draw_rect(Rect2(top + Vector2(0, 4), Vector2(16, 2)), Color("#1b2428"))
					draw_rect(Rect2(top + Vector2(0, 4), Vector2(16.0 * reload_ratio, 2)), Color("#f0b34a"))


func _free_label_rect(rect: Rect2, used: Array[Rect2]) -> Rect2:
	var result := rect
	for attempt in used.size():
		for other in used:
			if result.intersects(other):
				result.position.y = other.position.y - result.size.y - 2.0
	return result


func _draw_grenade_areas() -> void:
	var radius: float = grenade_config.radius
	for grenade in grenades_in_flight:
		draw_arc(grenade.to, radius, 0.0, TAU, 40, Color("#f28a3b", 0.7), 1.5)
	for blast in blasts:
		var ratio := clampf(blast.ttl / 0.45, 0.0, 1.0)
		draw_circle(blast.pos, radius * (1.0 - ratio * 0.6), Color(1.0, 0.62, 0.22, ratio * 0.6))
		draw_arc(blast.pos, radius, 0.0, TAU, 40, Color(1.0, 0.85, 0.5, ratio), 2.0)
	if not grenade_mode:
		return
	var aim := _clamp_world_position(_screen_to_world(get_viewport().get_mouse_position()))
	var pick := Grenades.find_thrower(squads, selected_squads, aim, grenade_config.range)
	var color := Color("#e57362")
	if not pick.is_empty():
		if pick.in_range:
			color = Color("#f0c45f")
		draw_arc(pick.unit.pos, grenade_config.range, 0.0, TAU, 64, Color(color, 0.35), 1.0)
		draw_line(pick.unit.pos, aim, Color(color, 0.6), 1.0)
	draw_circle(aim, radius, Color(color, 0.14))
	draw_arc(aim, radius, 0.0, TAU, 40, color, 1.5)


func _draw_grenades_in_flight() -> void:
	for grenade in grenades_in_flight:
		var progress := clampf(1.0 - grenade.time_left / grenade.duration, 0.0, 1.0)
		var point := _world_to_screen(grenade.from.lerp(grenade.to, progress))
		point.y -= sin(PI * progress) * 45.0 * camera_zoom
		draw_circle(point, 4.0, Color("#101719"))
		draw_circle(point, 2.5, Color("#f0c45f"))


func _draw_order_preview() -> void:
	for squad_index in selected_squads:
		var selected: Dictionary = squads[squad_index]
		if not selected.has_order:
			continue
		for unit_index in range(selected.units.size()):
			var preview_unit: Dictionary = selected.units[unit_index]
			if not preview_unit.alive or preview_unit.wounded:
				continue
			var slot_position := _world_to_screen(navigator.free_position(_formation_point(selected, unit_index)))
			var slot_color := Color("#f28a3b", 0.78) if preview_unit.role == "leader" else Color("#9ad7d0", 0.48)
			draw_circle(slot_position, 3.0, slot_color)
		var squad_center := _world_to_screen(_squad_center(selected))
		var order_point := _world_to_screen(selected.order)
		var order_color := Color("#d9e3a0")
		if int(selected.get("target_squad", -1)) >= 0:
			order_color = Color("#f28a3b")
		draw_line(squad_center, order_point, Color(order_color, 0.42), 1.0)
		draw_arc(order_point, 9.0, 0, TAU, 20, order_color, 1.5)
		var previous_point := order_point
		for waypoint in selected.waypoints:
			var waypoint_point := _world_to_screen(waypoint)
			draw_line(previous_point, waypoint_point, Color(0.7, 0.85, 0.6, 0.35), 1.0)
			draw_arc(waypoint_point, 6.0, 0, TAU, 16, Color("#d9e3a0"), 1.0)
			previous_point = waypoint_point


func _draw_hud(objective_color: Color) -> void:
	var light := Color("#edf1e8")
	var soft := Color("#c7d7d0")
	var panel := Color(0.04, 0.06, 0.07, 0.86)
	draw_rect(Rect2(0, 0, 1280, 134), panel)
	if not selected_squads.is_empty():
		var current: Dictionary = squads[selected_squads[0]]
		var selected_label: String = current.name + "  |  " + str(_living_count(current)) + "/" + str(current.units.size()) + " soldats"
		if active_control_group > 0:
			selected_label += "  |  groupe " + str(active_control_group)
		if selected_squads.size() > 1:
			selected_label += "  |  " + str(selected_squads.size()) + " escouades"
		selected_label += "   ·   blessés " + str(_wounded_count(current))
		draw_string(font, Vector2(24, 28), selected_label, HORIZONTAL_ALIGNMENT_LEFT, 820, 17, light)
		draw_string(font, Vector2(24, 49), _role_summary(current), HORIZONTAL_ALIGNMENT_LEFT, 820, 13, soft)
		var command_text := _command_label(current.command)
		var focused_target := int(current.get("target_squad", -1))
		if focused_target >= 0 and focused_target < squads.size() and _active_count(squads[focused_target]) > 0 and (squads[focused_target].team != ENEMY or _squad_visible_to_player(squads[focused_target])):
			command_text += " · cible " + str(squads[focused_target].name)
		if current.bound_active:
			command_text += "   ·   équipe mobile " + str(current.bound_team + 1)
		var fire_text := "feu libre" if current.fire_mode == "free" else "tir suspendu"
		var formation_text: String = {"line": "ligne", "column": "colonne", "wedge": "coin"}.get(str(current.get("formation", "line")), "ligne")
		draw_string(font, Vector2(24, 70), "Cohésion " + str(_readiness(current)) + "%   ·   " + command_text + "   ·   " + fire_text + "   ·   " + formation_text + "   ·   " + _rally_status(current), HORIZONTAL_ALIGNMENT_LEFT, 820, 13, soft)
		if selected_squads.size() > 1:
			for line in mini(selected_squads.size(), 3):
				var other: Dictionary = squads[selected_squads[line]]
				draw_string(font, Vector2(24, 91 + line * 17), str(other.name) + " " + str(_living_count(other)) + "/" + str(other.units.size()) + " · cohésion " + str(_readiness(other)) + "% · " + _ammo_summary(other), HORIZONTAL_ALIGNMENT_LEFT, 820, 12, soft)
		else:
			draw_string(font, Vector2(24, 91), _ammo_summary(current), HORIZONTAL_ALIGNMENT_LEFT, 820, 12, soft)
			draw_string(font, Vector2(24, 114), _state_summary(current), HORIZONTAL_ALIGNMENT_LEFT, 820, 12, soft)
	else:
		draw_string(font, Vector2(24, 28), "Aucune escouade sélectionnée", HORIZONTAL_ALIGNMENT_LEFT, 820, 17, light)
		draw_string(font, Vector2(24, 49), "Clic gauche sur un clone, ou Ctrl + A", HORIZONTAL_ALIGNMENT_LEFT, 820, 13, soft)
	var right := Vector2(860, 0)
	draw_string(font, right + Vector2(0, 24), "Mission " + str(current_scenario_index + 1) + "/" + str(SCENARIO_PATHS.size()) + " · " + scenario_title + " · Force ennemie " + str(roundi(enemy_damage_multiplier * 100.0)) + "%", HORIZONTAL_ALIGNMENT_RIGHT, 396, 13, light)
	draw_string(font, right + Vector2(0, 48), _objective_status(), HORIZONTAL_ALIGNMENT_RIGHT, 396, 16, objective_color)
	var speed_text := "PAUSE" if paused or help_open or mission_select_open else "Vitesse " + str(int(simulation_speed)) + "x"
	draw_string(font, right + Vector2(0, 70), speed_text + "   ·   " + _battle_time_text(), HORIZONTAL_ALIGNMENT_RIGHT, 396, 13, Color("#dce4df"))
	var reinforcement_text := _reinforcement_status()
	if not reinforcement_text.is_empty():
		draw_string(font, right + Vector2(0, 91), reinforcement_text, HORIZONTAL_ALIGNMENT_RIGHT, 396, 13, Color("#f0c45f"))
	draw_string(font, right + Vector2(0, 112), "Zone : clones " + str(objective_player_count) + " · droïdes " + str(objective_enemy_count), HORIZONTAL_ALIGNMENT_RIGHT, 396, 12, Color("#dce4df"))
	draw_rect(Rect2(0, 672, 1280, 48), panel)
	var first_line := "Clic : sélection   Clic droit : ordre   Maj + clic droit : waypoint   M : marche   X : halte   E : grenade   O : objectif   H : tenir   T : repli   C : formation   G : feu   L : recharger   Y : rallier"
	var second_line := "1–4 : groupe (Ctrl : mémoriser)   Ctrl + A : tous   ZQSD / WASD / milieu : caméra   Molette : zoom   F : recentrer   Espace : pause   V : vitesse   R : rejouer   F1 : aide   F2 : missions   F3 : états   K : son"
	if grenade_mode:
		first_line = "GRENADE — clic gauche : lancer (Maj : en enchaîner)   ·   clic droit ou Échap : annuler   ·   les explosions blessent aussi les clones"
	if move_mode:
		first_line = "MARCHE FORCÉE — clic droit : destination (sans s'arrêter pour tirer ni s'abriter)   ·   Échap : annuler"
	draw_string(font, Vector2(22, 692), first_line, HORIZONTAL_ALIGNMENT_LEFT, 1240, 11, Color("#f0c45f") if grenade_mode or move_mode else Color("#dce4df"))
	draw_string(font, Vector2(22, 710), second_line, HORIZONTAL_ALIGNMENT_LEFT, 1240, 11, Color("#dce4df"))


func _state_summary(squad: Dictionary) -> String:
	var counts := {}
	for unit in squad.units:
		if unit.alive:
			counts[unit.state] = int(counts.get(unit.state, 0)) + 1
	var parts: Array[String] = []
	for state in counts:
		parts.append(str(counts[state]) + " " + str(state))
	return "États : " + " · ".join(parts)


func _draw_mission_selector() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.02, 0.03, 0.04, 0.62))
	var panel := Rect2(320.0, 135.0, 640.0, 450.0)
	draw_rect(panel, Color("#11191d", 0.98))
	draw_rect(panel, Color("#9ad7d0"), false, 1.5)
	draw_string(font, Vector2(360.0, 182.0), "SÉLECTION DE MISSION", HORIZONTAL_ALIGNMENT_LEFT, 560.0, 24, Color.WHITE)
	draw_string(font, Vector2(360.0, 220.0), "Mission " + str(mission_preview_index + 1) + " / " + str(SCENARIO_PATHS.size()), HORIZONTAL_ALIGNMENT_LEFT, 560.0, 15, Color("#9ad7d0"))
	draw_string(font, Vector2(360.0, 275.0), str(mission_preview.get("title", "Mission tactique")), HORIZONTAL_ALIGNMENT_CENTER, 560.0, 24, Color("#edf1e8"))
	draw_string(font, Vector2(360.0, 325.0), "Objectif : " + str(mission_preview.get("objective", "Point de contrôle")) + " · tenir " + str(roundi(float(mission_preview.get("hold_seconds", 20.0)))) + " s", HORIZONTAL_ALIGNMENT_CENTER, 560.0, 15, Color("#dce4df"))
	draw_string(font, Vector2(360.0, 355.0), "Force ennemie : " + str(roundi(float(mission_preview.get("enemy_damage_multiplier", 1.0)) * 100.0)) + "%", HORIZONTAL_ALIGNMENT_CENTER, 560.0, 15, Color("#dce4df"))
	var reinforcement_count := int(mission_preview.get("reinforcement_count", 0))
	var reinforcement_summary := "Renforts programmés : " + str(reinforcement_count) if reinforcement_count > 0 else "Aucun renfort programmé"
	draw_string(font, Vector2(360.0, 385.0), reinforcement_summary, HORIZONTAL_ALIGNMENT_CENTER, 560.0, 15, Color("#f0c45f"))
	for index in range(SCENARIO_PATHS.size()):
		var marker := Rect2(587.0 + index * 36.0, 425.0, 26.0, 8.0)
		draw_rect(marker, Color("#9ad7d0") if index == mission_preview_index else Color("#344148"))
	draw_string(font, Vector2(360.0, 470.0), "Lancer une mission abandonne la bataille en cours.", HORIZONTAL_ALIGNMENT_CENTER, 560.0, 13, Color("#f0c45f"))
	draw_string(font, Vector2(360.0, 500.0), "← / → : parcourir les missions   ·   Entrée : lancer", HORIZONTAL_ALIGNMENT_CENTER, 560.0, 15, Color("#dce4df"))
	draw_string(font, Vector2(360.0, 545.0), "F2 ou Échap : revenir à la bataille", HORIZONTAL_ALIGNMENT_CENTER, 560.0, 13, Color("#9ad7d0"))


func _world_to_screen(point: Vector2) -> Vector2:
	return (_world_to_projected(point) - camera_offset) * camera_zoom


func _world_to_projected(point: Vector2) -> Vector2:
	return Vector2((point.x - point.y) * 0.5 + MAP_SIZE.y * 0.5, (point.x + point.y) * 0.25)


func _world_transform() -> Transform2D:
	var origin := (Vector2(MAP_SIZE.y * 0.5, 0.0) - camera_offset) * camera_zoom
	return Transform2D(Vector2(0.5, 0.25) * camera_zoom, Vector2(-0.5, 0.25) * camera_zoom, origin)


func _draw_minimap() -> void:
	draw_rect(MINIMAP_RECT, Color("#101719", 0.92))
	var corners := [
		Vector2(MAP_SIZE.y * 0.5, 0.0),
		Vector2(MAP_BOUNDS.x, MAP_SIZE.x * 0.25),
		Vector2(MAP_SIZE.x * 0.5, MAP_BOUNDS.y),
		Vector2(0.0, MAP_SIZE.y * 0.25),
	]
	var polygon := PackedVector2Array()
	for point in corners:
		polygon.append(_projected_to_minimap(point))
	draw_colored_polygon(polygon, Color("#39464a"))
	for cover_index in range(cover.size()):
		var rect := cover[cover_index]
		var center := _projected_to_minimap(_world_to_projected(rect.get_center()))
		var cover_type := cover_types[cover_index] if cover_index < cover_types.size() else "wall"
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), _cover_color(cover_type).lightened(0.25))
	for fog_index in range(fog_cells.size()):
		if fog_cell_visible[fog_index]:
			continue
		var cell := fog_cells[fog_index]
		var cell_polygon := PackedVector2Array()
		cell_polygon.append(_projected_to_minimap(_world_to_projected(cell.position)))
		cell_polygon.append(_projected_to_minimap(_world_to_projected(Vector2(cell.end.x, cell.position.y))))
		cell_polygon.append(_projected_to_minimap(_world_to_projected(cell.end)))
		cell_polygon.append(_projected_to_minimap(_world_to_projected(Vector2(cell.position.x, cell.end.y))))
		var fog_alpha := 0.48 if fog_cell_explored[fog_index] else 0.88
		draw_colored_polygon(cell_polygon, Color("#080d10", fog_alpha))
	for remembered_squad in squads:
		if remembered_squad.team != ENEMY:
			continue
		for remembered_unit in remembered_squad.units:
			if bool(remembered_unit.get("visible_to_player", false)):
				continue
			var last_seen_time := float(remembered_unit.get("last_seen_time", -1.0))
			var memory_age := elapsed - last_seen_time
			if last_seen_time < 0.0 or memory_age > 9.0:
				continue
			var memory_position: Vector2 = remembered_unit.get("last_seen_pos", Vector2.ZERO)
			var memory_dot := _projected_to_minimap(_world_to_projected(memory_position))
			var memory_alpha := clampf(1.0 - memory_age / 9.0, 0.0, 1.0) * 0.38
			draw_circle(memory_dot, 2.0, Color(DROID_COLOR, memory_alpha))
	for squad_index in range(squads.size()):
		var squad: Dictionary = squads[squad_index]
		if _living_count(squad) == 0:
			continue
		if squad.team == ENEMY and not _squad_visible_to_player(squad):
			continue
		var visible_center := _visible_squad_center_to_player(squad) if squad.team == ENEMY else _squad_center(squad)
		var dot := _projected_to_minimap(_world_to_projected(visible_center))
		var color := CLONE_COLOR if squad.team == PLAYER else DROID_COLOR
		draw_circle(dot, 3.0, color)
		for selected_index in selected_squads:
			if selected_index >= 0 and selected_index < squads.size() and int(squads[selected_index].get("target_squad", -1)) == squad_index:
				draw_arc(dot, 5.0, 0.0, TAU, 16, Color("#f28a3b"), 1.5)
				break
	var objective_dot := _projected_to_minimap(_world_to_projected(objective_position))
	var objective_dot_color := Color("#f0e5a5")
	if objective_owner == PLAYER or objective_capturing_team == PLAYER:
		objective_dot_color = CLONE_COLOR
	elif objective_owner == ENEMY or objective_capturing_team == ENEMY:
		objective_dot_color = DROID_COLOR
	draw_circle(objective_dot, 4.0, objective_dot_color)
	var viewport_origin := _projected_to_minimap(camera_offset)
	var viewport_size := get_viewport_rect().size / camera_zoom * Vector2(MINIMAP_RECT.size.x / MAP_BOUNDS.x, MINIMAP_RECT.size.y / MAP_BOUNDS.y)
	var view := Rect2(viewport_origin, viewport_size).intersection(MINIMAP_RECT)
	if view.has_area():
		draw_rect(view, Color("#dce4df", 0.75), false, 1.0)
	draw_rect(MINIMAP_RECT, Color("#dce4df", 0.7), false, 1.0)


func _projected_to_minimap(projected: Vector2) -> Vector2:
	return MINIMAP_RECT.position + Vector2(projected.x / MAP_BOUNDS.x * MINIMAP_RECT.size.x, projected.y / MAP_BOUNDS.y * MINIMAP_RECT.size.y)


func _cover_color(cover_type: String) -> Color:
	match cover_type:
		"bunker":
			return Color("#45565a")
		"crate":
			return Color("#665642")
		"sandbag":
			return Color("#68705a")
		_:
			return Color("#536254")


func _minimap_to_projected(point: Vector2) -> Vector2:
	var uv := (point - MINIMAP_RECT.position) / MINIMAP_RECT.size
	return Vector2(uv.x * MAP_BOUNDS.x, uv.y * MAP_BOUNDS.y)


func _role_summary(squad: Dictionary) -> String:
	var counts := {}
	for unit in squad.units:
		if unit.alive:
			counts[unit.role] = counts.get(unit.role, 0) + 1
	var labels := {"leader": "chef", "medic": "médecin", "scout": "éclaireurs", "long": "longue portée", "short": "courte portée", "rifle": "fusiliers", "heavy": "appui lourd"}
	var summary: Array[String] = []
	for role in ["leader", "medic", "scout", "long", "short", "rifle", "heavy"]:
		if counts.has(role):
			summary.append(labels[role] + " " + str(counts[role]))
	return "   ·   ".join(summary)


func _readiness(squad: Dictionary) -> int:
	var survivor_ratio := float(_active_count(squad)) / float(maxi(1, squad.units.size()))
	var morale_factor := 1.0 - _average_suppression(squad) * 0.5
	var leadership_factor := 0.85
	for unit in squad.units:
		if unit.alive and not unit.wounded and unit.role == "leader":
			leadership_factor = 1.0
			break
	return roundi(clampf(survivor_ratio * morale_factor * leadership_factor * 100.0, 0.0, 100.0))


func _ammo_summary(squad: Dictionary) -> String:
	var shooters := 0
	var reloading := 0
	var low_ammo := 0
	for unit in squad.units:
		if not unit.alive or unit.max_ammo <= 0:
			continue
		shooters += 1
		if unit.reload > 0.0:
			reloading += 1
		elif unit.ammo <= maxi(2, int(unit.max_ammo / 4)):
			low_ammo += 1
	if shooters == 0:
		return "Munitions : aucun tireur équipé"
	return "Munitions : " + str(reloading) + " en rechargement · " + str(low_ammo) + " faibles · Grenades : " + str(Grenades.remaining(squad))


func _command_label(command: String) -> String:
	match command:
		"hold":
			return "tenir"
		"stop":
			return "halte"
		"move":
			return "marche forcée"
		"retreat":
			return "repli"
		_:
			return "avancer / engager"
