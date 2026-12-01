extends SceneTree
const Art=preload("res://scripts/art_canvas.gd")
func _initialize() -> void:
	var cached=Art.new()
	var reference=Art.new()
	var failures: int=0
	var checks: int=0
	for sample in range(400):
		var center:=Vector2(sample%41-20,sample%37-18)
		var radius: float=2.0+sample%40
		var start: float=sample*.071
		var span: float=[TAU,PI,PI*.5,1.2,-2.5][sample%5]
		var segments: int=4+sample%29
		cached.tris.clear(); cached.cols.clear()
		reference.tris.clear(); reference.cols.clear()
		cached.arc_line(center,radius,start,start+span,segments,Color.WHITE,1.5)
		var pts:=PackedVector2Array()
		for i in range(segments+1): pts.append(center+Vector2.from_angle(lerpf(start,start+span,float(i)/segments))*radius)
		reference.strip(pts,Color.WHITE,1.5)
		checks+=1
		if cached.tris.size()!=reference.tris.size(): failures+=1; continue
		for i in range(cached.tris.size()):
			if cached.tris[i].distance_to(reference.tris[i])>.001:
				failures+=1
		if cached.cols!=reference.cols: failures+=1
	print("ARC_CACHE checks=",checks," failures=",failures," cached=",Art.arc_units.size())
	var t0: int=Time.get_ticks_usec()
	for sample in range(4000):
		cached.tris.clear(); cached.cols.clear()
		cached.arc_line(Vector2(12,20),20.0,sample*.01,sample*.01+1.2,18,Color.WHITE,1.5)
	var cached_us: int=Time.get_ticks_usec()-t0
	t0=Time.get_ticks_usec()
	for sample in range(4000):
		reference.tris.clear(); reference.cols.clear()
		var pts:=PackedVector2Array()
		for i in range(19): pts.append(Vector2(12,20)+Vector2.from_angle(lerpf(sample*.01,sample*.01+1.2,float(i)/18))*20)
		reference.strip(pts,Color.WHITE,1.5)
	print("ARC_BENCH cached_us=",cached_us," original_us=",Time.get_ticks_usec()-t0)
	cached.free(); reference.free()
	quit(0 if failures==0 else 1)
