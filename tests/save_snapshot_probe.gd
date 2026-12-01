extends SceneTree
func _initialize() -> void:
	var c=preload("res://scripts/combat.gd").new()
	c.start_new()
	c.stage=7; c.wave=10; c.start_wave()
	c.levels.damage=164; c.levels.reload=101
	for i in range(8):
		c.owned[i]=true
		c.bodies[i]=(1<<c.BODIES[i].size())-1
	for i in range(80): c.spawn_enemy(10)
	c.automation=true
	for i in range(180):
		c.health=100
		c.advance(1.0/60,false)
	var store=preload("res://scripts/save_store.gd").new()
	var samples: Array=[]
	var payload: Dictionary
	for i in range(40):
		var t: int=Time.get_ticks_usec()
		payload=store.build(c,{"sound":true})
		samples.append((Time.get_ticks_usec()-t)/1000.0)
	samples.sort()
	print("SNAPSHOT median_ms=",samples[20]," p95_ms=",samples[38]," enemies=",c.enemies.size()," shots=",c.shots.size()," json_bytes=",JSON.stringify(payload,"",true,true).length())
	quit()
