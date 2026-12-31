extends SceneTree
## Tests sans écran : godot --headless --path . -s tests/run_tests.gd

const Grenades := preload("res://scripts/grenades.gd")
const TEST_PROGRESS := "user://test_progress.cfg"

var game: Node2D
var frame := 0
var checks := 0
var failures: Array[String] = []
var broken := false


func _initialize() -> void:
	game = load("res://scenes/battlefield.tscn").instantiate()
	if not game.has_method("_start_scenario"):
		printerr("ÉCHEC : le script du jeu ne se charge pas")
		broken = true
		quit(1)
		return
	# Ne pas toucher aux records du joueur.
	game.progress_path = TEST_PROGRESS
	root.add_child(game)


func _process(_delta: float) -> bool:
	if broken:
		return true
	frame += 1
	if frame < 3:
		return false
	game.set_process(false)
	for test in [_test_scenarios_load, _test_navigation, _test_cover, _test_pinned_soldiers_take_cover,
			_test_retreat_fires_back, _test_textures, _test_click_selection, _test_grenade_rules, _test_grenade_damage, _test_input, _test_full_battles]:
		test.call()
	DirAccess.remove_absolute(TEST_PROGRESS)
	for failure in failures:
		printerr("ÉCHEC : ", failure)
	print("%d vérifications, %d échec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
	return true


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _start(mission: int) -> void:
	seed(1000 + mission)
	game._start_scenario(mission)


func _run(seconds: float) -> void:
	var until: float = game.elapsed + seconds
	while game.elapsed < until and not game.battle_over:
		game._process(0.05)


## Ne garde qu'un soldat par camp, sur une carte aux couverts choisis.
func _duel(rects: Array, types: Array, player_at: Vector2, enemy_at: Vector2, player_role := "rifle") -> Array:
	_start(0)
	game.cover.clear()
	game.cover_types.clear()
	for i in rects.size():
		game.cover.append(rects[i])
		game.cover_types.append(types[i])
	game.navigator.setup(game.cover, game.MAP_SIZE)
	game.squads.clear()
	game.selected_squads.clear()
	game.reinforcement_waves.clear()
	game.objective_position = Vector2(1900, 1500)
	game._add_squad(game.PLAYER, player_at, "Test clone", 1, "rifle", [player_role])
	game._add_squad(game.ENEMY, enemy_at, "Test droïde", 1, "rifle", ["rifle"])
	game.selected_squads.append(0)
	var clone: Dictionary = game.squads[0].units[0]
	var droid: Dictionary = game.squads[1].units[0]
	clone.pos = player_at
	droid.pos = enemy_at
	game._refresh_player_visibility()
	return [clone, droid]


func _test_scenarios_load() -> void:
	for mission in game.SCENARIO_PATHS.size():
		_start(mission)
		var briefing: Dictionary = game._load_scenario_briefing(mission)
		_check(game.scenario_title == briefing.title, "mission %d : le fichier n'est pas chargé" % (mission + 1))
		var teams := {}
		for squad in game.squads:
			teams[squad.team] = true
		_check(teams.size() == 2, "mission %d : il faut deux camps" % (mission + 1))


func _test_navigation() -> void:
	# Cas qui bloquait : un soldat restait collé au coin du mur de la mission 1.
	_start(0)
	_check(_walk(Vector2(480, 320), Vector2(640, 470)), "contournement du mur de la mission 1")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for mission in game.SCENARIO_PATHS.size():
		_start(mission)
		var stuck := 0
		for attempt in 150:
			var from: Vector2 = game.navigator.free_position(Vector2(random.randf_range(0, 2000), random.randf_range(0, 1600)))
			var goal: Vector2 = game.navigator.free_position(Vector2(random.randf_range(0, 2000), random.randf_range(0, 1600)))
			if not _walk(from, goal):
				stuck += 1
		_check(stuck == 0, "mission %d : %d trajets sur 150 n'aboutissent pas" % [mission + 1, stuck])


## Marche par pas de 3 px ; échoue si bloqué ou si un obstacle est traversé.
func _walk(from: Vector2, goal: Vector2) -> bool:
	var position := from
	for step in 2000:
		if position.distance_to(goal) < 2.0:
			return true
		var next := position.move_toward(game.navigator.next_waypoint(position, goal), 3.0)
		for rect in game.cover:
			if rect.has_point(next):
				return false
		position = next
	return false


func _test_cover() -> void:
	_start(0)
	var sandbag := Rect2(760, 190, 120, 34)
	var behind := Vector2(820, 174)
	var far_side := Vector2(820, 330)
	_check(game._cover_damage_multiplier(far_side, behind) < 1.0, "les sacs protègent le soldat derrière")
	_check(is_equal_approx(game._cover_damage_multiplier(behind, far_side), 1.0), "on tire par-dessus son propre couvert")
	_check(game._cover_damage_multiplier(Vector2(575, 330), Vector2(575, 440)) == 0.0, "un mur bloque les tirs")
	var spot: Vector2 = game._cover_position(Vector2(820, 130), Vector2(820, 130), far_side, 2, 160.0)
	_check(spot != Vector2.ZERO and spot.y < sandbag.position.y, "les sacs de sable comptent comme abri")


func _test_pinned_soldiers_take_cover() -> void:
	var units := _duel([Rect2(500, 560, 120, 34)], ["sandbag"], Vector2(560, 480), Vector2(560, 660))
	var clone: Dictionary = units[0]
	clone.suppression = 0.9
	_run(1.0)
	_check(clone.cover_spot != Vector2.ZERO, "un soldat cloué cherche un abri")
	_check(clone.cover_spot.y < 560.0, "l'abri est du bon côté des sacs")


func _test_retreat_fires_back() -> void:
	var units := _duel([], [], Vector2(500, 500), Vector2(600, 500))
	var clone: Dictionary = units[0]
	var ammo: int = clone.ammo
	game.squads[0].command = "retreat"
	game.squads[0].order = Vector2(500, 500)
	game.squads[0].has_order = true
	_run(2.0)
	_check(clone.ammo < ammo, "une escouade repliée et arrivée riposte")


func _test_textures() -> void:
	_start(0)
	for type in ["sandbag", "crate", "wall", "bunker"]:
		_check(game.visuals.texture(type + "_top") != null and game.visuals.texture(type + "_side") != null, "textures de l'obstacle " + type)
	for role in ["leader", "medic", "long", "short", "heavy", "scout", "rifle"]:
		_check(game.visuals.unit_texture(game.PLAYER, role) != null, "image du clone " + role)
		_check(game.visuals.unit_texture(game.ENEMY, role) != null, "image du droïde " + role)
	_check(game.visuals.texture("ground") != null and game.visuals.texture("relay") != null, "sol et relais")
	_check(game.visuals.texture("absente") == null, "une image manquante ne provoque pas d'erreur")


func _test_click_selection() -> void:
	_start(0)
	game.selected_squads.clear()
	var head: Vector2 = game._world_to_screen(game.squads[1].units[0].pos) + Vector2(0.0, -20.0 * game.camera_zoom)
	game._select_at(game._screen_to_world(head))
	_check(game.selected_squads.size() == 1 and game.selected_squads[0] == 1, "un clic sur la tête sélectionne l'escouade")


func _test_grenade_rules() -> void:
	_start(0)
	var roles := {}
	var carriers := 0
	for unit in game.squads[0].units:
		if unit.grenades > 0:
			carriers += 1
			roles[unit.role] = true
	_check(carriers == 6, "escouade standard : 6 porteurs de grenade, obtenu %d" % carriers)
	_check(roles.keys().size() == 2 and roles.has("long") and roles.has("short"), "seuls les rôles long et short en portent")
	for squad in game.squads:
		if squad.team == game.ENEMY:
			_check(Grenades.remaining(squad) == 0, "les droïdes n'ont pas de grenades")
	var units := _duel([], [], Vector2(500, 500), Vector2(900, 500), "long")
	var clone: Dictionary = units[0]
	_check(not game._throw_grenade(Vector2(900, 500)) and clone.grenades == 1, "hors de portée : refus sans perte")
	_check(game._throw_grenade(Vector2(600, 500)) and clone.grenades == 0, "un lancer consomme la grenade")
	_check(not game._throw_grenade(Vector2(600, 500)), "plus de grenade après le lancer")


func _test_grenade_damage() -> void:
	var units := _duel([], [], Vector2(500, 500), Vector2(600, 500), "long")
	var droid: Dictionary = units[1]
	game.squads[0].fire_mode = "hold_fire"
	game._throw_grenade(Vector2(600, 500))
	_check(droid.hp == 100.0, "pas de dégâts avant l'impact")
	game._update_grenades(2.0)
	_check(droid.wounded, "un tir direct met hors de combat")
	_check(game.grenades_in_flight.is_empty(), "la grenade disparaît après l'explosion")
	units = _duel([Rect2(570, 470, 12, 60)], ["wall"], Vector2(490, 500), Vector2(600, 500), "long")
	game._throw_grenade(Vector2(550, 500))
	game._update_grenades(2.0)
	_check(units[1].hp == 100.0, "un mur arrête le souffle")
	_check(units[0].hp == 100.0, "hors du rayon, le lanceur n'est pas touché")


func _test_input() -> void:
	_start(0)
	game.selected_squads.clear()
	var digit := InputEventKey.new()
	digit.pressed = true
	# Rangée de chiffres d'un clavier AZERTY.
	digit.keycode = KEY_AMPERSAND
	digit.physical_keycode = KEY_1
	game._unhandled_input(digit)
	_check(game.selected_squads.size() == 1, "groupe 1 sur clavier AZERTY")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_E
	game._unhandled_input(key)
	_check(game.grenade_mode, "E active la visée de grenade")
	key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	game._unhandled_input(key)
	_check(not game.grenade_mode and game.selected_squads.size() == 1, "Échap annule sans désélectionner")
	key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_E
	game._unhandled_input(key)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	var thrower: Vector2 = game.squads[game.selected_squads[0]].units[2].pos
	click.position = game._world_to_screen(thrower + Vector2(60, 0))
	game._unhandled_input(click)
	_check(game.grenades_in_flight.size() == 1 and not game.grenade_mode, "clic gauche : lance puis quitte la visée")


func _test_full_battles() -> void:
	for mission in game.SCENARIO_PATHS.size():
		_start(mission)
		game._select_all_player_squads()
		var order := 0
		for index in game.selected_squads:
			game.squads[index].order = game.objective_position + Vector2(0, order * 55.0)
			game.squads[index].has_order = true
			order += 1
		var inside := 0
		var since_grenade := 0.0
		while not game.battle_over and game.elapsed < 400.0:
			game._process(0.05)
			since_grenade += 0.05
			if since_grenade > 2.0:
				since_grenade = 0.0
				for squad in game.squads:
					if squad.team == game.ENEMY and game._squad_visible_to_player(squad) and game._active_count(squad) > 0:
						game._throw_grenade(game._visible_squad_center_to_player(squad))
						break
			for squad in game.squads:
				for unit in squad.units:
					for rect in game.cover:
						if unit.alive and rect.grow(-1.0).has_point(unit.pos):
							inside += 1
		_check(game.battle_over, "mission %d : la bataille se termine" % (mission + 1))
		_check(inside == 0, "mission %d : des soldats traversent des obstacles" % (mission + 1))
		print("mission %d : %.0f s · %s · %s" % [mission + 1, game.elapsed, game.result_text, game._battle_survivor_text()])
