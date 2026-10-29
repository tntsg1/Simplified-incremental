extends SceneTree

func _initialize() -> void:
	var atlas = preload("res://scripts/cosmic_atlas.gd").new()
	var cursor: int = 0
	for flow in atlas.flows:
		for i in range(flow.size() - 1):
			if atlas.flow_segments[cursor * 2] != flow[i] or atlas.flow_segments[cursor * 2 + 1] != flow[i + 1] or atlas.flow_colors[cursor] != Color(atlas.WHITE, .07):
				push_error("Cached supercluster streamline differs at segment %d" % cursor)
				quit(1)
				return
			cursor += 1
	if atlas.flow_segments.size() != cursor * 2 or atlas.flow_colors.size() != cursor:
		push_error("Cached supercluster streamline count differs")
		quit(1)
		return
	print("COSMIC_FLOW_CACHE segments=", cursor, " failures=0")
	quit()
