extends RefCounted

signal shot_fired(at: Vector2, armor: bool, enemy_id: int)
signal enemy_removed(at: Vector2, armor: bool, leaked: bool)
signal encounter_ended(won: bool)

const REGIONS := ["城市外缘", "地球轨道"]
const REWARDS := [50.0, 110.0]
const CORE := Vector2(0.5, 0.83)
const NOSE := [0.16, 0.33, 0.50, 0.67, 0.84]
const FACTORY_RATE := 1.0
const CENTER_RATE := 0.05
const FACTORY_BASE := 10.0
const CENTER_BASE := 60.0
const VOLLEY_PRICE := 20.0
const ARMOR_PRICE := 65.0
const DUEL_STEP := 1.0 / 60.0

var money := 30.0
var factories_bought := 0
var factories_generated := 0.0
var centers_bought := 0
var volleys := 0
var piercing := 0
var cleared := 0
var active := -1
var auto_push := false
var auto_delay := 0.0
var core_hp := 100.0
var elapsed := 0.0
var encounter_time := 0.0
var shots_wait := 0.0
var next_spawn := 0
var next_enemy_id := 0
var marked_id := -1
var enemies: Array[Dictionary] = []
var result := ""
var stats := {"industrial": 0.0, "bounties": 0.0, "retreats": 0}


func factory_count() -> float:
	return float(factories_bought) + factories_generated


func factory_output() -> float:
	return FACTORY_RATE * _purchase_multiplier(factories_bought)


func income() -> float:
	return factory_count() * factory_output()


func center_output() -> float:
	return float(centers_bought) * CENTER_RATE * _purchase_multiplier(centers_bought)


func _purchase_multiplier(bought: int) -> float:
	return pow(2.0, floorf(float(bought) / 10.0))


func price(item: String) -> float:
	match item:
		"factory": return FACTORY_BASE * pow(5.0, floorf(float(factories_bought) / 10.0))
		"center": return CENTER_BASE * pow(3.0, floorf(float(centers_bought) / 10.0))
		"volley": return VOLLEY_PRICE * pow(2.8, volleys)
		"armor": return ARMOR_PRICE * pow(3.0, piercing)
	return INF


func can_buy(item: String) -> bool:
	if cleared == REGIONS.size():
		return false
	if item in ["center", "armor"] and cleared == 0:
		return false
	if item == "volley" and volleys >= 3 or item == "armor" and piercing >= 3:
		return false
	return money + 0.000001 >= price(item)


func buy(item: String) -> bool:
	if not can_buy(item):
		return false
	money = maxf(0.0, money - price(item))
	match item:
		"factory": factories_bought += 1
		"center": centers_bought += 1
		"volley": volleys += 1
		"armor": piercing += 1
	return true


func can_advance() -> bool:
	return active < 0 and cleared < REGIONS.size() and factories_bought > 0 and (cleared == 0 or centers_bought > 0)


func advance() -> bool:
	if not can_advance():
		return false
	active = cleared
	core_hp = 100.0
	encounter_time = 0.0
	shots_wait = 0.18
	next_spawn = 0
	marked_id = -1
	enemies.clear()
	result = ""
	return true


func retreat() -> void:
	if active >= 0:
		_finish(false, true)


func step(delta: float) -> void:
	if cleared == REGIONS.size():
		return
	elapsed += delta
	# Integrate the new factories' output from the moment they start being produced.
	var generated := center_output() * delta
	var produced_cash := (factory_count() + generated * 0.5) * factory_output() * delta
	factories_generated += generated
	money += produced_cash
	stats.industrial += produced_cash
	if active < 0:
		if auto_push and can_advance():
			auto_delay -= delta
			if auto_delay <= 0.0:
				advance()
		return
	encounter_time += delta
	_spawn_due()
	shots_wait -= delta
	if shots_wait <= 0.0 and not enemies.is_empty():
		_fire()
		shots_wait += 0.45
		shots_wait = maxf(shots_wait, 0.08)
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		if float(enemy.hp) <= 0.0:
			enemy_removed.emit(enemy.position, enemy.armor, false)
			enemies.remove_at(index)
			continue
		var progress := (encounter_time - float(enemy.born)) / float(enemy.travel)
		var start: Vector2 = enemy.origin
		enemy.position = start.lerp(CORE, clampf(progress, 0.0, 1.0))
		if progress >= 1.0:
			core_hp = maxf(0.0, core_hp - (100.0 if enemy.armor else 24.0))
			enemy_removed.emit(enemy.position, enemy.armor, true)
			enemies.remove_at(index)
	if core_hp <= 0.0:
		_finish(false)
	elif next_spawn >= _spawn_count() and enemies.is_empty():
		_finish(true)


func _spawn_count() -> int:
	return 18 if active == 0 else 9


func _spawn_due() -> void:
	while next_spawn < _spawn_count():
		var group := floori(next_spawn / 3.0)
		var at: float = 0.6 + group * 1.19 + (next_spawn % 3) * 0.04 if active == 0 else 0.8 + next_spawn * 1.55
		if encounter_time < at:
			return
		var armor := active == 1 and next_spawn == 0
		var hp := 565.0 if armor else (14.0 if active == 0 else 19.0)
		var origin := Vector2(0.5 if armor else NOSE[(next_spawn * 3 + group) % NOSE.size()], 0.13)
		next_enemy_id += 1
		enemies.append({"id": next_enemy_id, "hp": hp, "max_hp": hp, "armor": armor, "born": at, "travel": 21.0 if armor else (5.1 if active == 0 else 7.5), "origin": origin, "position": origin})
		next_spawn += 1


func _fire() -> void:
	var chosen: Array[Dictionary] = []
	var threat_order := enemies.duplicate()
	threat_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.id) == marked_id or int(b.id) == marked_id:
			return int(a.id) == marked_id and int(b.id) != marked_id
		return float(a.born) + float(a.travel) < float(b.born) + float(b.travel))
	for enemy in threat_order:
		if float(enemy.hp) > 0.0:
			chosen.append(enemy)
			if chosen.size() >= 1 + volleys:
				break
	for enemy in chosen:
		var damage := 5.0 if not enemy.armor else (1.75 if piercing == 0 else 9.0 + 12.0 * piercing)
		enemy.hp = float(enemy.hp) - damage
		shot_fired.emit(enemy.position, piercing > 0 and enemy.armor, int(enemy.id))


func _finish(won: bool, withdrew: bool = false) -> void:
	var region := active
	active = -1
	marked_id = -1
	enemies.clear()
	if won:
		cleared += 1
		money += REWARDS[region]
		stats.bounties += REWARDS[region]
		auto_delay = 2.5
		result = "orbit_clear" if cleared == REGIONS.size() else "city_clear"
	else:
		auto_push = false
		stats.retreats += 1
		if withdrew:
			result = "withdrew"
		else:
			result = "orbit_fail" if region == 1 else "city_fail"
	encounter_ended.emit(won)
