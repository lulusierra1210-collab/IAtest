extends RefCounted
## Géométrie et contournement d'obstacles rectangulaires.
## Les trajets passent par les coins des obstacles (graphe de visibilité) :
## la distance entre coins est calculée une fois par carte.

const CLEARANCE := 6.0
const CORNER_MARGIN := 12.0
const REACHED := 2.0
const CACHE_LIMIT := 1024

var _blocks: Array[Rect2] = []
var _corners: Array[Vector2] = []
var _distances: Array[PackedFloat32Array] = []
var _goal_costs: Dictionary = {}
var _map_size := Vector2.ZERO


static func segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var direction := b - a
	var t_min := 0.0
	var t_max := 1.0
	for axis in 2:
		var origin: float = a[axis]
		var delta: float = direction[axis]
		var low: float = rect.position[axis]
		var high: float = rect.end[axis]
		if is_zero_approx(delta):
			if origin <= low or origin >= high:
				return false
			continue
		var t1 := (low - origin) / delta
		var t2 := (high - origin) / delta
		t_min = maxf(t_min, minf(t1, t2))
		t_max = minf(t_max, maxf(t1, t2))
		if t_min >= t_max:
			return false
	return true


func setup(obstacles: Array[Rect2], map_size: Vector2) -> void:
	_map_size = map_size
	_blocks.clear()
	_corners.clear()
	_distances.clear()
	_goal_costs.clear()
	for rect in obstacles:
		_blocks.append(rect.grow(CLEARANCE))
	for rect in obstacles:
		var outer := rect.grow(CORNER_MARGIN)
		for corner in [outer.position, Vector2(outer.end.x, outer.position.y), Vector2(outer.position.x, outer.end.y), outer.end]:
			var point: Vector2 = corner
			if point.x < 0.0 or point.y < 0.0 or point.x > map_size.x or point.y > map_size.y:
				continue
			if not _is_blocked(point):
				_corners.append(point)
	var count := _corners.size()
	for i in count:
		var row := PackedFloat32Array()
		row.resize(count)
		row.fill(INF)
		for j in count:
			if i == j:
				row[j] = 0.0
			elif _is_clear(_corners[i], _corners[j]):
				row[j] = _corners[i].distance_to(_corners[j])
		_distances.append(row)
	for k in count:
		for i in count:
			for j in count:
				var through: float = _distances[i][k] + _distances[k][j]
				if through < _distances[i][j]:
					_distances[i][j] = through


## Point praticable le plus proche (un poste de formation peut tomber dans un mur).
func free_position(point: Vector2) -> Vector2:
	var result := point.clamp(Vector2.ZERO, _map_size)
	for attempt in 4:
		var moved := false
		for block in _blocks:
			if block.has_point(result):
				result = _push_out(result, block)
				moved = true
		if not moved:
			break
	return result


## Prochain point à viser pour aller de `from` à `destination`.
func next_waypoint(from: Vector2, destination: Vector2) -> Vector2:
	for block in _blocks:
		if block.grow(-0.5).has_point(from):
			return _push_out(from, block)
	var goal := free_position(destination)
	if _is_clear(from, goal):
		return goal
	var costs := _costs_to(goal)
	var best := goal
	var best_cost := INF
	for i in _corners.size():
		var distance := from.distance_to(_corners[i])
		if distance < REACHED:
			continue
		var cost: float = distance + costs[i]
		if cost < best_cost and _is_clear(from, _corners[i]):
			best_cost = cost
			best = _corners[i]
	return best


func _costs_to(goal: Vector2) -> PackedFloat32Array:
	var key := Vector2i(goal.round())
	if _goal_costs.has(key):
		return _goal_costs[key]
	var costs := PackedFloat32Array()
	costs.resize(_corners.size())
	costs.fill(INF)
	for j in _corners.size():
		if not _is_clear(_corners[j], goal):
			continue
		var last_leg := _corners[j].distance_to(goal)
		for i in _corners.size():
			costs[i] = minf(costs[i], _distances[i][j] + last_leg)
	if _goal_costs.size() >= CACHE_LIMIT:
		_goal_costs.clear()
	_goal_costs[key] = costs
	return costs


func _is_clear(a: Vector2, b: Vector2) -> bool:
	for block in _blocks:
		if segment_hits_rect(a, b, block):
			return false
	return true


func _is_blocked(point: Vector2) -> bool:
	for block in _blocks:
		if block.has_point(point):
			return true
	return false


func _push_out(point: Vector2, block: Rect2) -> Vector2:
	var exits := [
		Vector2(block.position.x - 1.0, point.y),
		Vector2(block.end.x + 1.0, point.y),
		Vector2(point.x, block.position.y - 1.0),
		Vector2(point.x, block.end.y + 1.0),
	]
	var best := point
	var best_distance := INF
	for exit_point in exits:
		var candidate: Vector2 = exit_point
		if candidate.x < 0.0 or candidate.y < 0.0 or candidate.x > _map_size.x or candidate.y > _map_size.y:
			continue
		if point.distance_to(candidate) < best_distance:
			best_distance = point.distance_to(candidate)
			best = candidate
	return best
