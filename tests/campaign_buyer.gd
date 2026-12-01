extends RefCounted
# Supplementary immediate-DPS policy: it intentionally cannot value future elemental
# synergies. Use the balanced Circuit policy for the ordinary full-campaign regression.
const Circuit=preload("res://scripts/tech_tree_data.gd")

static func output(c: RefCounted) -> float:
	# Damage which can actually fit into a volley's coverage, rather than nominal DPS alone.
	var hp: float=100.0*c.hp_scale()/(c.WAVE_SCALE if c.stage>0 else 1)
	var crit: float=1.0+minf(1,c.crit_chance())*(c.crit_multiplier()-1)
	var total: float=0
	for i in range(c.STAGE_COUNT):
		if c.owned[i]: total+=minf(c.shot_damage(i)*crit,c.coverage(i)*hp)/c.shot_interval(i)
	return maxf(.001,total*(1.0+(.05+c.proto.fx("turret")+c.Growth.fold_sum(c,"turret"))*int(c.levels.turrets)+c.BODY_SHARE*c.proto.mult("body")*c.total_bodies()))

static func buy(c: RefCounted) -> void:
	if c.automation_available(): c.buy_automation()
	if c.stage>0 and not c.owned[c.stage] and not c.buy_weapon(): return
	for slot in range(c.BODIES[c.stage].size()):
		if not c.body_converted_at(c.stage,slot) and c.money>=c.body_cost(): c.convert_body(slot)
	var reserve: float=200 if c.stage==0 and not c.automation and c.wave>=5 else 0
	for purchase in range(60):
		var best: int=-1
		var best_chip: String=""
		var score: float=0
		var baseline: float=output(c)
		for i in range(c.catalog.upgrades.size()):
			var u: Resource=c.catalog.upgrades[i]
			if c.stage<int(u.unlock_stage) or bool(u.retired) or c.Growth.step_cost(c,i)>c.money-reserve: continue
			var old: int=int(c.levels[u.key])
			# Look ahead to the next launcher/warhead breakthrough, but buy one legal step.
			for steps in range(1,6):
				var cost: float=c.Growth.step_cost(c,i,steps)
				c.levels[u.key]=old+steps*c.Growth.LEVEL_STEP
				var benefit: float=log(maxf(1.0,output(c)/baseline))/cost
				if benefit>score: score=benefit; best=i; best_chip=""
			c.levels[u.key]=old
		for id in Circuit.all_chips():
			if Circuit.owned(c,id) or not Circuit.blockers(c,id).is_empty(): continue
			var cost: float=Circuit.price(c,id)
			if cost<=c.money-reserve and .4/cost>score:
				score=.4/cost; best_chip=id
		if best_chip!="":
			if not Circuit.buy(c,best_chip): break
		elif best>=0:
			if c.buy_upgrade(best)==0: break
		else: break
