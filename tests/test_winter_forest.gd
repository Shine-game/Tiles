extends SceneTree

const Village = preload("res://scripts/winter_village.gd")
const Forest = preload("res://scripts/winter_forest.gd")
const Rules = preload("res://scripts/rules.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failures += 1

func run():
	var v := Village.new()
	root.add_child(v)
	var grid := Rules.empty_board(9)
	for y in 9:
		for x in 9:
			var parts := {}
			v.forest._firs(Vector2i(x,y),parts,255)
			var big := 0
			for part in parts.values():
				var large: bool = part.asset == Forest.LARGE
				if large: big += 1
				var scale: float = part.scale.x
				check(scale>=0.95 and scale<=1.05 if large else scale>=0.70 and scale<=1.0,"Scale range")
			check(big in [1,2] and parts.size()-big in [0,1,2],"Fir counts per path cell")
	var a := Vector2i(4,3)
	var b := Vector2i(1,3)
	for p in Village.T.support_cells(a): grid[p.y][p.x]=1
	grid[3][3]=1
	v.sync(grid,false)
	check(v.forest.trees.keys()==[a] and v.forest.lake.is_empty(),"First square stays snow")
	var tree = v.roof_parts.nodes["tree/"+str(a)]
	var old := grid.duplicate(true)
	grid[4][3]=1
	v.sync(grid,true,old)
	check(v.forest.lake.size()==2 and v.forest.lake.has(Vector2i(3,3)),"Second protrusion makes a narrow lake")
	check(v.roof_parts.nodes["tree/"+str(a)]==tree,"Westward expansion keeps the original tree")
	check(v.forest.added.size()==2 and v.forest.understory.has(Vector2i(3,3)),"Original fir remains under the new shore")
	v.sync(old,true,grid)
	check(v.forest.lake.is_empty() and v.forest.understory.is_empty(),"Undo exposes the original forest path")
	grid=old.duplicate(true)
	for p in Village.T.support_cells(b): grid[p.y][p.x]=1
	v.sync(grid,true,old)
	check(v.forest.trees.size()==2,"Separate squares each receive a tree")
	old=grid.duplicate(true)
	grid[4][3]=1
	v.sync(grid,true,old)
	check(v.forest.trees.has(a) and v.forest.trees.has(b) and v.forest.lake.size()==2,"Merged trees retain both snow islands")
	var saved: Array = JSON.parse_string(JSON.stringify(v.snapshot()))
	v.sync([],false)
	v.restore(saved)
	v.sync(grid,true,grid)
	check(v.forest.trees.has(a) and v.forest.trees.has(b) and v.forest.lake.size()==2,"Save restores both trees")
	v.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await check_pixels()
	print("Forest failures: ",failures)
	quit(failures)

func check_pixels():
	var viewport := SubViewport.new()
	viewport.size=Vector2i(500,500)
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var v := Village.new()
	viewport.add_child(v)
	v.scale=Vector2.ONE*100.0/Village.SIZE
	var grid := Rules.empty_board(5)
	for y in [1,3]:
		for x in [1,3]: grid[y][x]=1
	v.sync(grid,false)
	await RenderingServer.frame_post_draw
	var open := viewport.get_texture().get_image()
	var old := grid.duplicate(true)
	for y in 5:
		for x in 5:
			if not grid[y][x]: grid[y][x]=2
	v.sync(grid,true,old)
	v.banks.hide()
	v.fences.hide()
	v.buildings.hide()
	v.bulbs.hide()
	for id: String in v.ground_parts.nodes:
		if not id.begins_with("fir/"): v.ground_parts.nodes[id].hide()
	await RenderingServer.frame_post_draw
	var clipped := viewport.get_texture().get_image()
	var overhang := 0
	var leaks := 0
	var changed := 0
	for y in 500:
		for x in 500:
			if old[y/100][x/100]:
				if open.get_pixel(x,y)!=clipped.get_pixel(x,y): changed+=1
			else:
				if open.get_pixel(x,y).a>0.1: overhang+=1
				if clipped.get_pixel(x,y).a>0.1: leaks+=1
	check(overhang>0 and leaks==0 and changed==0,"Overhang %d, occupied leaks %d, changed interior %d"%[overhang,leaks,changed])
	viewport.queue_free()
	await process_frame
