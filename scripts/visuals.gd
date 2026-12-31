extends RefCounted
## Textures et dessin en volume. Chaque image est un PNG de assets/textures/ :
## la remplacer change le visuel. Si elle manque, un dessin simple la remplace.

const DIRECTORY := "res://assets/textures/"
# Hauteurs à l'écran (zoom 1) : assez basses pour qu'un soldat dépasse.
const HEIGHTS := {"sandbag": 9.0, "crate": 14.0, "wall": 19.0, "bunker": 17.0}
# Unités de terrain couvertes par une répétition d'une texture d'obstacle.
const TILE := 64.0
# Taille d'un personnage à l'écran (zoom 1) et position de ses pieds dans l'image.
const SPRITE_SIZE := Vector2(19.5, 26.0)
const SPRITE_FEET := Vector2(0.5, 0.9375)

var game: Node2D
var _cache: Dictionary = {}


func setup(owner: Node2D) -> void:
	game = owner
	game.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	game.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func texture(texture_name: String) -> Texture2D:
	if not _cache.has(texture_name):
		var path := DIRECTORY + texture_name + ".png"
		_cache[texture_name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[texture_name]


func unit_texture(team: int, role: String) -> Texture2D:
	var base := "units/republic" if team == game.PLAYER else "units/droid"
	var specific := texture(base + "_" + role)
	return specific if specific != null else texture(base)


## Point touché par la souris : le buste du personnage, pas seulement ses pieds.
func body_center(world_position: Vector2) -> Vector2:
	return game._world_to_screen(world_position) + Vector2(0.0, -SPRITE_SIZE.y * 0.4 * game.camera_zoom)


## À appeler avec la transformation isométrique active. Renvoie false sans texture.
func draw_ground() -> bool:
	var ground := texture("ground")
	if ground == null:
		return false
	game.draw_texture_rect(ground, Rect2(Vector2.ZERO, game.MAP_SIZE), true)
	return true


## Obstacles et personnages, du fond vers l'avant. En coordonnées écran.
func draw_scene() -> void:
	var order := _sorted_boxes()
	var slots: Array = []
	for i in order.size() + 1:
		slots.append([])
	for squad_index in game.squads.size():
		var squad: Dictionary = game.squads[squad_index]
		if squad.team == game.ENEMY and not game._squad_visible_to_player(squad):
			continue
		for unit in squad.units:
			if squad.team == game.ENEMY and not bool(unit.get("visible_to_player", false)):
				continue
			var slot := order.size()
			for i in order.size():
				if not _is_in_front(unit.pos, game.cover[order[i]]):
					slot = i
					break
			slots[slot].append({"depth": unit.pos.x + unit.pos.y, "team": squad.team, "unit": unit})
	for i in slots.size():
		slots[i].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth < b.depth)
		for entry in slots[i]:
			_draw_character(entry.team, entry.unit)
		if i < order.size():
			_draw_box(order[i])


## Mât du point d'objectif, teinté de la couleur de son propriétaire.
func draw_objective(color: Color) -> void:
	var mast := texture("relay")
	if mast == null:
		return
	var size: Vector2 = Vector2(30.0, 45.0) * game.camera_zoom
	var foot: Vector2 = game._world_to_screen(game.objective_position)
	game.draw_texture_rect(mast, Rect2(foot - Vector2(size.x * 0.5, size.y * 0.9), size), false, color.lightened(0.45))


func draw_tracers() -> void:
	var lift := Vector2(0.0, -11.0 * game.camera_zoom)
	for tracer in game.tracers:
		var from: Vector2 = game._world_to_screen(tracer.from) + lift
		var to: Vector2 = game._world_to_screen(tracer.to) + lift
		var progress := clampf(1.0 - tracer.ttl / 0.12, 0.0, 1.0)
		var head := from.lerp(to, progress)
		var tail := from.lerp(to, maxf(0.0, progress - 0.4))
		game.draw_line(tail, head, Color(tracer.color, 0.55), 4.0)
		game.draw_line(tail.lerp(head, 0.4), head, Color(1.0, 0.98, 0.88), 1.6)
		if progress < 0.35:
			game.draw_circle(from, 3.0 * game.camera_zoom, Color(tracer.color.lightened(0.5), 0.8))


func draw_sparks() -> void:
	for blast in game.blasts:
		var age := 1.0 - clampf(blast.ttl / 0.45, 0.0, 1.0)
		var origin: Vector2 = game._world_to_screen(blast.pos)
		for i in 14:
			var angle: float = TAU * i / 14.0 + blast.pos.x
			var reach: float = (26.0 + float((i * 37) % 23)) * game.camera_zoom * age
			var point: Vector2 = origin + Vector2(cos(angle), sin(angle) * 0.5) * reach
			point.y -= sin(PI * age) * (12.0 + float((i * 13) % 17)) * game.camera_zoom
			game.draw_circle(point, 2.6 * (1.0 - age) * game.camera_zoom, Color(1.0, 0.75 - age * 0.35, 0.3, 1.0 - age))


func _draw_character(team: int, unit: Dictionary) -> void:
	var zoom: float = game.camera_zoom
	var feet: Vector2 = game._world_to_screen(unit.pos)
	var size := SPRITE_SIZE * zoom
	var rect := Rect2(-size * SPRITE_FEET, size)
	var sprite := unit_texture(team, unit.role)
	var facing: Vector2 = unit.get("facing", Vector2.RIGHT)
	# Les images regardent vers la droite ; on les retourne au besoin.
	var mirror := -1.0 if facing.x - facing.y < 0.0 else 1.0
	var angle := 0.0
	var tint := Color.WHITE
	if not unit.alive:
		angle = -PI * 0.5
		tint = Color(0.34, 0.30, 0.30)
	elif unit.wounded:
		angle = PI * 0.5
		tint = Color(1.0, 0.82, 0.55)
	if angle != 0.0:
		# Couché : l'image pivote autour de son milieu, posé au sol.
		rect = Rect2(-size * 0.5, size)
		feet.y -= size.x * 0.2
	game.draw_set_transform(feet, angle, Vector2(mirror, 1.0))
	if sprite != null:
		game.draw_texture_rect(sprite, rect, false, tint)
	else:
		var color: Color = game.CLONE_COLOR if team == game.PLAYER else game.DROID_COLOR
		game.draw_rect(Rect2(rect.position + size * Vector2(0.28, 0.3), size * Vector2(0.44, 0.62)), color * tint)
	game.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_box(cover_index: int) -> void:
	var rect: Rect2 = game.cover[cover_index]
	var type: String = game.cover_types[cover_index] if cover_index < game.cover_types.size() else "wall"
	var up := Vector2(0.0, -float(HEIGHTS.get(type, 19.0)) * game.camera_zoom)
	var a: Vector2 = game._world_to_screen(rect.position)
	var b: Vector2 = game._world_to_screen(Vector2(rect.end.x, rect.position.y))
	var c: Vector2 = game._world_to_screen(rect.end)
	var d: Vector2 = game._world_to_screen(Vector2(rect.position.x, rect.end.y))
	var light := _box_light(rect)
	var top := texture(type + "_top")
	var side := texture(type + "_side")
	var flat: Color = game._cover_color(type)
	var u := rect.size.x / TILE
	var v := rect.size.y / TILE
	_quad([d + up, c + up, c, d], [Vector2(0, 0), Vector2(u, 0), Vector2(u, 1), Vector2(0, 1)], side, flat, light * 0.82)
	_quad([c + up, b + up, b, c], [Vector2(0, 0), Vector2(v, 0), Vector2(v, 1), Vector2(0, 1)], side, flat, light * 0.6)
	_quad([a + up, b + up, c + up, d + up], [Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, v)], top, flat.lightened(0.12), light)
	var edge := Color(0.04, 0.05, 0.06, 0.75 * light)
	game.draw_polyline(PackedVector2Array([a + up, b + up, c + up, d + up, a + up]), edge, 1.2)
	game.draw_polyline(PackedVector2Array([d + up, d, c, b, b + up]), edge, 1.2)
	game.draw_line(c + up, c, edge, 1.2)


func _quad(points: Array, uvs: Array, image: Texture2D, flat: Color, light: float) -> void:
	var color := Color.WHITE if image != null else flat
	color = Color(color.r * light, color.g * light, color.b * light)
	if image != null:
		game.draw_polygon(PackedVector2Array(points), PackedColorArray([color]), PackedVector2Array(uvs), image)
	else:
		game.draw_colored_polygon(PackedVector2Array(points), color)


## Un obstacle suit le brouillard : clair s'il est vu, sombre sinon.
func _box_light(rect: Rect2) -> float:
	var rows := int(game.MAP_SIZE.y / game.FOG_CELL_SIZE)
	var light := 0.22
	for point in [rect.get_center(), rect.position, rect.end, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y)]:
		var index: int = int(point.x / game.FOG_CELL_SIZE) * rows + int(point.y / game.FOG_CELL_SIZE)
		if index < 0 or index >= game.fog_cells.size():
			continue
		if game.fog_cell_visible[index]:
			return 1.0
		if game.fog_cell_explored[index]:
			light = 0.58
	return light


func _is_in_front(point: Vector2, rect: Rect2) -> bool:
	return point.x >= rect.end.x or point.y >= rect.end.y


func _sorted_boxes() -> Array[int]:
	var waiting: Array[int] = []
	for i in game.cover.size():
		waiting.append(i)
	var order: Array[int] = []
	while not waiting.is_empty():
		var pick := waiting[0]
		for candidate in waiting:
			var blocked := false
			for other in waiting:
				if other != candidate and _box_before(game.cover[other], game.cover[candidate]):
					blocked = true
					break
			if not blocked:
				pick = candidate
				break
		waiting.erase(pick)
		order.append(pick)
	return order


## Vrai si `behind` doit être dessiné avant `front`.
func _box_before(behind: Rect2, front: Rect2) -> bool:
	var after_x := front.position.x >= behind.end.x
	var after_y := front.position.y >= behind.end.y
	var before_x := behind.position.x >= front.end.x
	var before_y := behind.position.y >= front.end.y
	return (after_x or after_y) and not (before_x or before_y)
