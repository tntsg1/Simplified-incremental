extends RefCounted
# JSON-compatible, detached combat state. Older saves omit this optional section.
const ARRAYS := ["wells", "arsenal", "sweeps", "slugs", "lenses", "echoes", "frost_fields", "storm_calls", "pending_strikes"]
const MAPS := ["ult", "sling", "skill_cd", "breakdown", "wave_damage", "wave_kinds", "leaks", "reactions"]
const NUMBERS := ["spawn_hold", "topup_clock", "refill", "grace", "fold_last", "hair_trigger", "salvo_clock", "storm_clock", "late_kills", "ult_deaths"]
const REQUIRED := {
	"wells":["kind","pos","age","dur","radius","tick","step","damage","coverage","weapon"],
	"arsenal":["kind","age","w","slot","cap","amount"],
	"sweeps":["age","dur","from","to","origin","hit","reach","beams","primary","amount","share","cap","weapon","crit"],
	"slugs":["pos","from","dir","travelled","amount","cap","weapon","crit","hit","pierced"],
	"lenses":["pos","age","dur","amount","cap","weapon","crit","tick"],
	"echoes":["target","pos","age","amount","cap","weapon","crit"],
	"frost_fields":["pos","age"], "storm_calls":["pos","age","left","clock","dmg"],
	"pending_strikes":["kind","from","amount","weapon"]
}

static func encode(value: Variant) -> Variant:
	if value is int:
		return {"$int":str(value)}
	if value is float:
		var bytes:=PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0,value)
		return {"$float":Marshalls.raw_to_base64(bytes)}
	if value is Vector2:
		return {"$vector": [value.x,value.y]}
	if value is PackedVector2Array:
		var points: Array=[]
		for p in value: points.append([p.x,p.y])
		return {"$points":points}
	if value is Dictionary:
		for key in value:
			if not (key is String or key is StringName):
				var entries: Array=[]
				for k in value: entries.append([encode(k),encode(value[k])])
				return {"$entries":entries}
		var out: Dictionary={}
		for key in value: out[str(key)]=encode(value[key])
		return out
	if value is Array or value is PackedInt32Array or value is PackedFloat32Array or value is PackedFloat64Array:
		var out: Array=[]
		for item in value: out.append(encode(item))
		return out
	return value

static func decode(value: Variant) -> Variant:
	if value is Dictionary:
		if value.has("$int"): return int(value["$int"])
		if value.has("$float"): return Marshalls.base64_to_raw(value["$float"]).decode_double(0)
		if value.has("$entries"):
			var out: Dictionary={}
			for pair in value["$entries"]:
				var key: Variant=decode(pair[0])
				out[key]=decode(pair[1])
			return out
		if value.has("$vector"):
			return Vector2(float(value["$vector"][0]),float(value["$vector"][1]))
		if value.has("$points"):
			var points:=PackedVector2Array()
			for p in value["$points"]: points.append(Vector2(float(p[0]),float(p[1])))
			return points
		var out: Dictionary={}
		for key in value: out[key]=decode(value[key])
		return out
	if value is Array:
		var out: Array=[]
		for item in value: out.append(decode(item))
		return out
	return value

static func valid(value: Variant, depth: int=0) -> bool:
	if depth>20: return false
	if value is float: return is_finite(value)
	if value is Array:
		if value.size()>10000: return false
		for item in value:
			if not valid(item,depth+1): return false
	elif value is Dictionary:
		if value.size()>10000: return false
		if value.has("$int"): return value["$int"] is String and value["$int"].is_valid_int()
		if value.has("$float"):
			var text: Variant=value["$float"]
			if not text is String or text.length()!=12 or not text.ends_with("="): return false
			for c in text:
				if not c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=": return false
			var bytes:=Marshalls.base64_to_raw(text)
			return bytes.size()==8 and is_finite(bytes.decode_double(0))
		if value.has("$entries"):
			if not value["$entries"] is Array or value["$entries"].size()>10000: return false
			for pair in value["$entries"]:
				if not pair is Array or pair.size()!=2: return false
				if not (pair[0] is int or pair[0] is float or pair[0] is String or (pair[0] is Dictionary and pair[0].has("$int") and valid(pair[0],depth+1))): return false
				if not valid(pair[1],depth+1): return false
			return true
		if value.has("$vector"):
			var p: Variant=value["$vector"]
			return p is Array and p.size()==2 and (p[0] is float or p[0] is int) and (p[1] is float or p[1] is int) and is_finite(float(p[0])) and is_finite(float(p[1]))
		if value.has("$points"):
			var points: Variant=value["$points"]
			if not points is Array or points.size()>10000: return false
			for p in points:
				if not valid({"$vector":p},depth+1): return false
			return true
		for key in value:
			if not valid(value[key],depth+1): return false
	return true

static func capture(sim: RefCounted) -> Dictionary:
	var state: Dictionary={}
	for key in ARRAYS+MAPS+NUMBERS: state[key]=encode(sim.get(key))
	state["loot_batch"]=sim.reward_batches.find(sim.ult.get("loot",{}))
	return state

static func accepts(state: Variant) -> bool:
	if not state is Dictionary or not valid(state): return false
	if state.has("loot_batch") and not (state.loot_batch is int or state.loot_batch is float): return false
	for key in ARRAYS:
		if not state.get(key) is Array: return false
		for item in state[key]:
			if not item is Dictionary: return false
			for field in REQUIRED[key]:
				if not item.has(field): return false
			for field in ["pos","origin","dir","to","from"]:
				if key=="sweeps" and field in ["from","to"]: continue
				if item.has(field) and (not item[field] is Dictionary or not item[field].has("$vector")): return false
			for field in ["age","dur","tick","period","amount","damage","dmg","coverage","cap","weapon","w","slot","target","left","clock","travelled","pierced"]:
				if item.has(field):
					var number: Variant=decode(item[field])
					if not (number is float or number is int): return false
			if item.has("kind") and not item.kind is String: return false
	for key in MAPS:
		if not state.get(key) is Dictionary: return false
	for key in NUMBERS:
		var number: Variant=decode(state.get(key))
		if not (number is float or number is int): return false
	if not state.ult.is_empty():
		for key in ["kind","age","point","step","boss_hit"]:
			if not state.ult.has(key): return false
		if not state.ult.kind is String or not state.ult.kind in ["nuke","photoid","droplet","foil","fourier","prime","mandelbrot","lightspeed","pi","strings"]: return false
		var age: Variant=decode(state.ult.age)
		if not (age is float or age is int) or float(age)<0: return false
		if not state.ult.point is Dictionary or not state.ult.point.has("$vector"): return false
	if not state.sling.is_empty():
		for key in ["weapon","amount","crit","cap","age","period","release"]:
			if not state.sling.has(key): return false
	return true

static func apply(sim: RefCounted,state: Dictionary) -> void:
	for key in ARRAYS:
		var target: Array=sim.get(key)
		target.assign(decode(state[key]))
	for key in MAPS+NUMBERS: sim.set(key,decode(state[key]))
	var loot_index: int=int(state.get("loot_batch",-1))
	if loot_index>=0 and loot_index<sim.reward_batches.size() and not sim.ult.is_empty():
		sim.ult["loot"]=sim.reward_batches[loot_index]
