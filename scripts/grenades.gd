extends RefCounted
## Règles des grenades. Qui en porte vient des profils d'unité ("grenades") ;
## les valeurs de l'explosion viennent de data/grenade.json (provisoires).

const CONFIG_PATH := "res://data/grenade.json"
const DEFAULTS := {"range": 130.0, "radius": 50.0, "damage": 130.0, "edge_damage_ratio": 0.4, "suppression": 0.6, "flight_time": 0.9, "throw_cooldown": 1.2}


static func load_config() -> Dictionary:
	var config: Dictionary = DEFAULTS.duplicate()
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return config
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for key in DEFAULTS:
			var value: Variant = parsed.get(key, DEFAULTS[key])
			if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
				config[key] = clampf(float(value), 0.0, 1000.0)
	config.radius = maxf(1.0, config.radius)
	config.flight_time = maxf(0.05, config.flight_time)
	return config


static func can_throw(unit: Dictionary) -> bool:
	return unit.alive and not unit.wounded and int(unit.get("grenades", 0)) > 0 and float(unit.get("throw_cooldown", 0.0)) <= 0.0


## Le porteur disponible le plus proche de la cible parmi les escouades données.
## Renvoie {} si personne ne peut lancer ; "in_range" indique si la cible est atteignable.
static func find_thrower(squads: Array[Dictionary], squad_indices: Array[int], target: Vector2, throw_range: float) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for squad_index in squad_indices:
		if squad_index < 0 or squad_index >= squads.size():
			continue
		for unit in squads[squad_index].units:
			if not can_throw(unit):
				continue
			var distance: float = unit.pos.distance_to(target)
			if distance < best_distance:
				best_distance = distance
				best = {"unit": unit, "distance": distance, "in_range": distance <= throw_range}
	return best


static func remaining(squad: Dictionary) -> int:
	var total := 0
	for unit in squad.units:
		if unit.alive and not unit.wounded:
			total += int(unit.get("grenades", 0))
	return total


## Dégâts et suppression autour du point d'impact, alliés compris.
## `cover_factor(centre, position)` : 0 derrière un mur, réduit derrière un couvert bas.
static func explode(squads: Array[Dictionary], center: Vector2, config: Dictionary, cover_factor: Callable, bleedout_seconds: float) -> void:
	var radius: float = config.radius
	for squad in squads:
		for unit in squad.units:
			if not unit.alive:
				continue
			var distance: float = center.distance_to(unit.pos)
			if distance > radius * 1.8:
				continue
			var factor: float = cover_factor.call(center, unit.pos)
			if factor <= 0.0:
				continue
			unit.suppression = minf(1.0, unit.suppression + float(config.suppression) * factor)
			if distance > radius or unit.wounded:
				continue
			var falloff := lerpf(1.0, float(config.edge_damage_ratio), distance / radius)
			unit.hp -= float(config.damage) * falloff * factor
			if unit.hp <= 0.0:
				unit.hp = 1.0
				unit.wounded = true
				unit.bleedout = bleedout_seconds
