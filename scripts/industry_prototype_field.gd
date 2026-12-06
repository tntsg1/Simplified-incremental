extends Control

const Model = preload("res://scripts/industry_prototype_model.gd")
const Battlefield = preload("res://scripts/battlefield.gd")
const Combat = preload("res://scripts/combat.gd")
const FIELD_SIZE := Vector2(1000.0, 650.0)
const ARMOR_BAR := Color("ffc94d")

var sim: Model
var reduced_effects := false
var battlefield := Battlefield.new()
# The renderer consumes the campaign's battle data. The trial feeds it display snapshots;
# the campaign simulation is never advanced and it has no access to the trial's wallet.
var display := Combat.new()
var impacts: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	display.start_new()
	display.paused = true
	battlefield.sim = display
	battlefield.reduced_effects = reduced_effects
	battlefield.quiet_text = true
	add_child(battlefield)
	battlefield.grid_rect.modulate.a = 0.62
	battlefield.show_behind_parent = true
	resized.connect(_fit_field)
	_fit_field()


func _fit_field() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var zoom := minf(size.x / FIELD_SIZE.x, size.y / FIELD_SIZE.y)
	battlefield.scale = Vector2.ONE * zoom
	battlefield.position = (size - FIELD_SIZE * zoom) * 0.5
	queue_redraw()


func bind(model: Model) -> void:
	if sim != null:
		sim.shot_fired.disconnect(_on_shot)
		sim.enemy_removed.disconnect(_on_enemy_removed)
	sim = model
	impacts.clear()
	sim.shot_fired.connect(_on_shot)
	sim.enemy_removed.connect(_on_enemy_removed)
	_sync_display()
	battlefield.queue_redraw()


func _stage() -> int:
	return 1 if sim.active == 1 or sim.cleared == Model.REGIONS.size() else 0


func _project(point: Vector2, stage: int) -> Vector2:
	var core := display.defense_position_at(stage)
	var height := (core.y - 55.0) / (Model.CORE.y - 0.13)
	return Vector2(point.x * FIELD_SIZE.x, core.y + (point.y - Model.CORE.y) * height)


func _prepare_stage(stage: int) -> void:
	if stage != display.stage:
		battlefield.reset_growth()
		display.stage = stage
	display.wave = 2 if stage == 1 else (9 if sim.active == 0 else 7)
	display.owned[1] = stage == 1


func _sync_display() -> void:
	var stage := _stage()
	_prepare_stage(stage)
	display.mode = "wave" if sim.active >= 0 else "intermission"
	display.health = sim.core_hp if sim.active >= 0 else 100.0
	display.levels.turrets = sim.volleys
	display.priority_id = sim.marked_id
	display.enemies.clear()
	display.enemies_by_id.clear()
	for enemy in sim.enemies:
		var armor := bool(enemy.armor)
		var id := int(enemy.id)
		var art := {
			"id": id, "pos": _project(enemy.position, stage), "start": _project(enemy.origin, stage),
			"end": display.defense_position(), "age": maxf(0.0, sim.encounter_time - float(enemy.born)),
			"lifetime": enemy.travel, "members": 1, "initial_members": 1, "unit_hp": enemy.max_hp,
			"hp": enemy.hp, "base_hp": enemy.max_hp, "radius": 35.0 if armor else 15.0,
			"kind": "elite_ship" if armor else ("ship" if stage == 1 else "rock"),
			"arch": "armored" if armor else "swarm", "art": "%d_%s" % [stage, "armored" if armor else "swarm"],
			"mat": "metal" if stage == 1 else "rock", "elite": armor, "boss": false,
			"seed": id * 71, "dead": false, "flash": impacts.get(id, 0.0),
		}
		display.enemies.append(art)
		display.enemies_by_id[id] = art


func _on_shot(point: Vector2, armor: bool, enemy_id: int) -> void:
	var stage := _stage()
	_prepare_stage(stage)
	var destination := _project(point, stage)
	if stage == 0:
		battlefield.on_fire(0, display.weapon_origin_at(0, 0), destination, false)
	else:
		var origin := display.weapon_origin_at(1, 1)
		battlefield.on_fire(1, origin, destination, armor)
		battlefield.spawn_barrage(1, origin, destination, armor, 2)
	battlefield.add_feedback("spark", destination, stage, 13.0 if armor else 7.0, 0.2)
	impacts[enemy_id] = 0.12


func _on_enemy_removed(point: Vector2, armor: bool, leaked: bool) -> void:
	var at := _project(point, _stage())
	if leaked:
		battlefield.add_feedback("spark", at, 0, 32.0, 0.35)
	else:
		battlefield.add_feedback("spark", at, 0, 45.0 if armor else 20.0, 0.35)
		battlefield.add_wave(at, 28.0 if armor else 9.0, 0.48)


func animate(delta: float) -> void:
	_sync_display()
	for id in impacts.keys():
		var remaining := float(impacts[id]) - delta
		if remaining <= 0.0:
			impacts.erase(id)
		else:
			impacts[id] = remaining
	battlefield.clock += minf(delta, 0.12)
	battlefield.animate(delta, delta)
	battlefield.queue_redraw()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if sim == null or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var point: Vector2 = battlefield.transform.affine_inverse() * event.position
	var best := INF
	sim.marked_id = -1
	for enemy in display.enemies:
		var distance: float = point.distance_to(enemy.pos)
		if distance < best and distance < maxf(30.0, float(enemy.radius) + 13.0):
			best = distance
			sim.marked_id = int(enemy.id)
	accept_event()


func _draw() -> void:
	if sim == null:
		return
	for enemy in display.enemies:
		if not bool(enemy.elite):
			continue
		var at: Vector2 = battlefield.transform * Vector2(enemy.pos)
		var width := 75.0 * battlefield.scale.x
		var box := Rect2(at + Vector2(-width / 2.0, -48.0 * battlefield.scale.y), Vector2(width, 4.0))
		draw_rect(box, Color("373328"))
		box.size.x *= float(enemy.hp) / float(enemy.unit_hp)
		draw_rect(box, ARMOR_BAR)
