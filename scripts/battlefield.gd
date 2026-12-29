extends Node2D

const MAP_SIZE := Vector2(1280.0, 720.0)
const PLAYER := 0
const ENEMY := 1
const CLONE_COLOR := Color("#78c9db")
const DROID_COLOR := Color("#d58361")

var squads: Array[Dictionary] = []
var cover: Array[Rect2] = []
var selected_squad := -1
var next_shot := 0.0
var elapsed := 0.0
var battle_over := false
var result_text := ""
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	cover = [
		Rect2(290, 190, 130, 32), Rect2(500, 370, 150, 34),
		Rect2(760, 190, 120, 34), Rect2(990, 400, 145, 32),
		Rect2(590, 90, 34, 105), Rect2(870, 500, 34, 105),
	]
	_add_squad(PLAYER, Vector2(180, 280), "Clones â€” ligne", 10, "rifle")
	_add_squad(PLAYER, Vector2(180, 455), "Clones â€” appui", 8, "heavy")
	_add_squad(ENEMY, Vector2(1090, 280), "Droids â€” ligne", 10, "rifle")
	_add_squad(ENEMY, Vector2(1090, 455), "Droids â€” appui", 8, "heavy")
	selected_squad = 0


func _add_squad(team: int, center: Vector2, label: String, count: int, role: String) -> void:
	var soldiers: Array[Dictionary] = []
	for i in range(count):
		var row := i / 5
		var col := i % 5
		var magazine := 8 if role == "heavy" else 12
		soldiers.append({
			"pos": center + Vector2(col * 17.0 - 34.0, row * 22.0 - 11.0),
			"hp": 100.0, "suppression": 0.0, "cooldown": randf_range(0.1, 0.8),
			"ammo": magazine, "max_ammo": magazine, "reload": 0.0, "alive": true,
		})
	squads.append({"team": team, "name": label, "units": soldiers, "order": center,
		"has_order": false, "role": role})


func _process(delta: float) -> void:
	if battle_over:
		queue_redraw()
		return
	elapsed += delta
	next_shot -= delta
	for si in range(squads.size()):
		var squad: Dictionary = squads[si]
		var enemy_target := _nearest_enemy_squad(si)
		if squad.team == ENEMY and enemy_target >= 0:
			var player_center := _squad_center(squads[enemy_target])
			if not squad.has_order or squad.order.distance_to(player_center) > 90.0:
				squad.order = player_center + Vector2(-105, (si - 2) * 55)
				squad.has_order = true
			squads[si] = squad
		for ui in range(squad.units.size()):
			var unit: Dictionary = squad.units[ui]
			if not unit.alive:
				continue
			unit.suppression = maxf(0.0, unit.suppression - delta * 0.09)
			unit.cooldown -= delta
			if unit.reload > 0.0:
				unit.reload = maxf(0.0, unit.reload - delta)
				if unit.reload == 0.0:
					unit.ammo = unit.max_ammo
			elif unit.ammo <= 0:
				unit.reload = 2.4 if squad.role == "heavy" else 2.0
			var target := _nearest_enemy_unit(unit.pos, squad.team)
			var target_range := 205.0 if squad.role == "heavy" else 170.0
			var in_range := target.size() > 0 and unit.pos.distance_to(target.pos) <= target_range and _has_line_of_sight(unit.pos, target.pos)
			if in_range:
				if unit.reload <= 0.0 and unit.cooldown <= 0.0 and unit.ammo > 0:
					unit.cooldown = 1.15 if squad.role == "heavy" else 1.55
					unit.ammo -= 1
					target.hp -= 18.0 if squad.role == "heavy" else 13.0
					target.suppression = minf(1.0, target.suppression + 0.24)
					if target.hp <= 0.0:
						target.alive = false
						_check_victory()
			else:
				var destination := _formation_point(squad, ui)
				if unit.suppression > 0.48:
					destination = _cover_position(unit.pos, destination)
				destination = _navigation_waypoint(unit.pos, destination)
				var speed := 58.0 * (1.0 - unit.suppression * 0.55)
				unit.pos = unit.pos.move_toward(destination, speed * delta)
			squad.units[ui] = unit
		squads[si] = squad
	queue_redraw()


func _navigation_waypoint(from: Vector2, destination: Vector2) -> Vector2:
	for rect in cover:
		if not _segment_hits_rect(from, destination, rect):
			continue
		var margin := 20.0
		var corners := [
			rect.position + Vector2(-margin, -margin),
			Vector2(rect.end.x + margin, rect.position.y - margin),
			Vector2(rect.position.x - margin, rect.end.y + margin),
			rect.end + Vector2(margin, margin),
		]
		var best_point := destination
		var best_cost := INF
		for corner in corners:
			if _segment_hits_rect(from, corner, rect):
				continue
			var cost: float = from.distance_to(corner) + corner.distance_to(destination)
			if cost < best_cost:
				best_cost = cost
				best_point = corner
		return best_point
	return destination


func _segment_hits_rect(from: Vector2, destination: Vector2, rect: Rect2) -> bool:
	var steps := maxi(1, int(from.distance_to(destination) / 8.0))
	for step in range(1, steps):
		if rect.has_point(from.lerp(destination, float(step) / float(steps))):
			return true
	return false


func _formation_point(squad: Dictionary, index: int) -> Vector2:
	if not squad.has_order:
		return squad.units[index].pos
	var row := index / 5
	var col := index % 5
	var spread := 18.0 if squad.role == "heavy" else 20.0
	return squad.order + Vector2(col * spread - 2.0 * spread, row * 25.0 - 12.5)


func _cover_position(from: Vector2, destination: Vector2) -> Vector2:
	var best := destination
	var best_cost := INF
	for rect in cover:
		var edge := rect.get_closest_point(from)
		var away := (from - rect.get_center()).normalized()
		var candidate := edge + away * 18.0
		var cost := from.distance_to(candidate) + candidate.distance_to(destination) * 0.16
		if cost < best_cost:
			best_cost = cost
			best = candidate
	return best


func _has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	for rect in cover:
		var steps := int(a.distance_to(b) / 12.0)
		for step in range(1, steps):
			if rect.has_point(a.lerp(b, float(step) / float(steps))):
				return false
	return true


func _nearest_enemy_unit(from: Vector2, team: int) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for squad in squads:
		if squad.team == team:
			continue
		for unit in squad.units:
			if not unit.alive:
				continue
			var distance: float = from.distance_to(unit.pos)
			if distance < best_distance:
				best_distance = distance
				best = unit
	return best


func _nearest_enemy_squad(index: int) -> int:
	var best_index := -1
	var best_distance := INF
	var center := _squad_center(squads[index])
	for i in range(squads.size()):
		if squads[i].team == squads[index].team or _living_count(squads[i]) == 0:
			continue
		var distance := center.distance_to(_squad_center(squads[i]))
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index


func _squad_center(squad: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	for unit in squad.units:
		if unit.alive:
			sum += unit.pos
			count += 1
	return sum / maxf(1.0, float(count))


func _living_count(squad: Dictionary) -> int:
	var count := 0
	for unit in squad.units:
		if unit.alive:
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
	if not enemy_alive or not player_alive:
		battle_over = true
		result_text = "Victoire de la RÃ©publique" if player_alive else "La RÃ©publique a perdu le terrain"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_select_at(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and selected_squad >= 0 and not battle_over:
			squads[selected_squad].order = event.position
			squads[selected_squad].has_order = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			selected_squad = 0
		elif event.keycode == KEY_2:
			selected_squad = 1
		elif event.keycode == KEY_R:
			get_tree().reload_current_scene()


func _select_at(point: Vector2) -> void:
	var nearest := -1
	var distance := 28.0
	for i in range(squads.size()):
		if squads[i].team != PLAYER:
			continue
		for unit in squads[i].units:
			if not unit.alive:
				continue
			var candidate := point.distance_to(unit.pos)
			if candidate < distance:
				distance = candidate
				nearest = i
	if nearest >= 0:
		selected_squad = nearest


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#27343a"))
	for x in range(0, 1280, 40):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(0.75, 0.82, 0.8, 0.045), 1.0)
	for y in range(0, 720, 40):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.75, 0.82, 0.8, 0.045), 1.0)
	for rect in cover:
		draw_rect(rect, Color("#536254"))
		draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)), Color("#68755f"), false, 2.0)
	for i in range(squads.size()):
		var squad: Dictionary = squads[i]
		var color := CLONE_COLOR if squad.team == PLAYER else DROID_COLOR
		for unit in squad.units:
			if not unit.alive:
				# Downed soldiers remain visible as battlefield state.
				draw_circle(unit.pos, 5.0, Color("#453b3b"))
				continue
			if i == selected_squad:
				draw_arc(unit.pos, 10.0, 0, TAU, 28, Color(0.96, 0.9, 0.55, 0.78), 1.5)
			draw_circle(unit.pos, 6.0, color.darkened(0.35))
			draw_circle(unit.pos, 4.0, color)
			if unit.suppression > 0.4:
				draw_arc(unit.pos, 9.0, -PI, PI * unit.suppression, 20, Color("#f0cf69"), 2.0)
	if selected_squad >= 0:
		var current: Dictionary = squads[selected_squad]
		var center := _squad_center(current)
		draw_string(font, Vector2(24, 35), current.name + "  |  " + str(_living_count(current)) + "/" + str(current.units.size()) + " soldats", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#edf1e8"))
		draw_string(font, Vector2(24, 58), "Ordre : clic droit pour dÃ©placer / engager", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#b9c9c5"))
		if current.has_order:
			draw_line(center, current.order, Color(0.7, 0.85, 0.6, 0.35), 1.0)
			draw_arc(current.order, 9.0, 0, TAU, 20, Color("#d9e3a0"), 1.5)
	draw_rect(Rect2(0, 674, 1280, 46), Color(0.04, 0.06, 0.07, 0.9))
	draw_string(font, Vector2(22, 702), "1 / 2 : sÃ©lectionner une escouade     Clic gauche : sÃ©lectionner     Clic droit : ordre     R : recommencer", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#dce4df"))
	if battle_over:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.04, 0.55))
		draw_string(font, Vector2(0, 355), result_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color.WHITE)
		draw_string(font, Vector2(0, 389), "Appuie sur R pour rejouer", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color("#dce4df"))

