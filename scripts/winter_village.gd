extends Node2D

const T = preload("res://scripts/pattern/topology.gd")
const Art = preload("res://scripts/winter_art.gd")
const D = T.DIRECTIONS
const SIZE = 255
const HALF = Vector2(127.5,127.5)
const QUADS = [Vector2i(-1,-1), Vector2i.UP, Vector2i.ZERO, Vector2i.LEFT]

var planner = preload("res://scripts/winter_plan.gd").new()
var porches := {}
var reveal := {}
var grid: Array
var plots := {}
var gates := {}
var green := {}
var tier3 := {}
var lamps := []
var elapsed := 0.0
var bulbs := Node2D.new()

func _init():
	z_index = 2
	add_child(bulbs)
	bulbs.draw.connect(_draw_lights)

func snapshot() -> Array:
	var result := []
	for p: Vector2i in plots:
		result.append([p.x,p.y,plots[p],porches.get(p,-1)])
	return result

func restore(records: Array):
	plots.clear()
	porches.clear()
	for row in records:
		if not row is Array or row.size() not in [3,4]: continue
		if not row[2] is String or (row[2]!="" and not planner.edges.has(row[2])): continue
		if typeof(row[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(row[1]) not in [TYPE_INT,TYPE_FLOAT]: continue
		var p := Vector2i(int(row[0]),int(row[1]))
		plots[p]=row[2]
		if row.size()==4 and typeof(row[3]) in [TYPE_INT,TYPE_FLOAT] and int(row[3]) in [0,1,2,3]:
			porches[p]=int(row[3])

func sync(board: Array, preserve: bool, before: Array = []):
	var previous := before if not before.is_empty() else grid
	reveal.clear()
	grid = board
	var features := T.formations(grid)
	var yard := {}
	green.clear()
	tier3.clear()
	gates.clear()
	for f in features.values():
		for p in f.cells:
			if f.color == 2: yard[p] = true
			else: green[p] = true
	for group in T.connected_formations(features,0,2):
		for p in group.cells: tier3[p] = true
	if not preserve:
		plots.clear()
		porches.clear()
		previous=[]
	# Extend only one cell from the actual Tier 3 footprint. Keep an existing
	# annex if a later path reaches it, without consuming that path as well.
	var footprint := tier3.keys()
	for p: Vector2i in footprint:
		if not yard.has(p): continue
		for d in D:
			var q: Vector2i = p+d
			if yard.has(q) or T.value(board,q)!=2: continue
			if plots.has(q) or T.shape(T.neighbor_mask(board,q))=="endpoint":
				yard[q]=true
				tier3[q]=true
	for p in plots.keys():
		if not yard.has(p): plots.erase(p)
	# Only exterior paths count. Shared plot edges are never entrances.
	for p: Vector2i in yard:
		var mask := 0
		for i in 4:
			var q: Vector2i = p + D[i]
			if not yard.has(q) and T.value(grid,q)==2: mask |= 1<<i
		gates[p] = mask
	planner.plan(plots,gates,porches,previous)
	queue_redraw()
	bulbs.queue_redraw()
	set_process(not tier3.is_empty())

func schedule(arrivals: Dictionary, duration: float):
	var order: Array = planner.added.keys()
	for p in arrivals:
		if arrivals[p]>=0 and not planner.added.has(p): order.append(p)
	order.sort_custom(func(a,b): return arrivals.get(a,-1)<arrivals.get(b,-1))
	for i in order.size():
		reveal[order[i]] = duration*0.9*i/order.size()
	advance(0.0)

func advance(clock: float):
	if reveal.is_empty(): return
	for p in reveal.keys():
		if reveal[p]<=clock: reveal.erase(p)
	queue_redraw()

func _stamp(key: String, center: Vector2, turns: int = 0, mirror: bool = false):
	draw_set_transform(center,turns*PI/2,Vector2(-1,1) if mirror else Vector2.ONE)
	draw_texture(Art.TEXTURES[key],-HALF)
	draw_set_transform(Vector2.ZERO)

func _path(center: Vector2, mask: int):
	var spec := T.canonical(mask)
	var r: int = spec.turns
	if mask in [0,1,2,4,8]:
		_stamp("woodpile_open_half" if mask else "woodpile_closed_half",center,r+1)
		_stamp("woodpile_closed_half",center,r+3)
		_stamp("woodpile",center)
		return
	for i in [3,0,1,2]:
		if spec.mask & (1<<i): _stamp("path_half",center,r+i+1)
	if spec.mask!=5: _stamp({3:"path_bend",11:"path_tee",15:"path_cross"}[spec.mask],center,r)

func _yard(p: Vector2i, center: Vector2):
	_stamp("packed_yard_floor",center)
	for i in 4:
		if gates[p] & (1<<i): _stamp("path_half",center,i+1)
	# Clip each rotated fence vertex to the quadrant belonging to this cell.
	for j in 4:
		var vertex: Vector2i = p - QUADS[j]
		var mask := 0
		for k in 4:
			if T.value(grid,vertex+QUADS[k])==2: mask |= 1<<k
		if mask==15: continue
		var part: Array = Art.VERTICES[mask]
		var corner: Vector2i = QUADS[posmod(j-part[1],4)]
		var src := Rect2(Vector2(corner+Vector2i.ONE)*127.5,HALF)
		draw_set_transform(Vector2(vertex*SIZE),part[1]*PI/2)
		draw_texture_rect_region(Art.TEXTURES[part[0]],Rect2(src.position-HALF,HALF),src)
		draw_set_transform(Vector2.ZERO)

func _draw():
	lamps.clear()
	for y in grid.size():
		for x in grid[y].size():
			var p := Vector2i(x,y)
			if reveal.has(p): continue
			var center := Vector2(p*SIZE)+HALF
			var mask := T.neighbor_mask(grid,p)
			if grid[y][x]==1:
				var radius := 110 if green.has(p) else 82
				var ink := Color("27705a") if not tier3.has(p) else Color("185143")
				for i in 4:
					if mask & (1<<i): draw_line(center,center+Vector2(D[i])*128,ink,radius*1.6)
				draw_rect(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),ink)
				draw_rect(Rect2(center-Vector2.ONE*(radius-10),Vector2.ONE*(radius-10)*2),Color("71ae89"),false,5)
			elif plots.has(p): _yard(p,center)
			elif grid[y][x]==2: _path(center,mask)
	for p: Vector2i in plots:
		var code: String = plots[p]
		if code.is_empty() or reveal.has(p): continue
		var center := Vector2(p*SIZE)+HALF
		if porches.has(p): _stamp("porch",center,porches[p]+1)
		_stamp({"N":"house_north","S":"house_south","C":"house_north_centered"}[code[0]],center,int(code[1]),code.ends_with("m"))
		if tier3.has(p):
			for i in 4:
				if plots.get(p+D[i],"")!="": continue
				for offset in [-72,0,72]:
					lamps.append(center+Vector2(D[i])*100+Vector2(D[(i+1)%4])*offset)
	bulbs.queue_redraw()

func _process(delta: float):
	if not is_visible_in_tree() or lamps.is_empty(): return
	elapsed += delta
	bulbs.queue_redraw()

func _draw_lights():
	for i in lamps.size():
		var tint := Color.from_hsv(fposmod(i*0.381966+elapsed*0.09,1.0),0.84,1)
		var pulse := 0.68+0.32*sin(elapsed*3+i*2.4)
		var pos: Vector2 = lamps[i]-Vector2(24,24)
		bulbs.draw_texture(Art.TEXTURES.bulb_glow,pos,Color(tint,pulse))
		bulbs.draw_texture(Art.TEXTURES.bulb_fill,pos,tint*pulse)
		bulbs.draw_texture(Art.TEXTURES.bulb_housing,pos)
