extends Node2D

const Palette = preload("res://scripts/palette.gd")
const PRESS_SECONDS := 0.20
const FADE_END := PRESS_SECONDS + 0.12
const ART_START := FADE_END + 0.14
const Clock = preload("res://scripts/clockwork_growth.gd")
const REVEAL = preload("res://shaders/winter_reveal.gdshader")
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
var stamp := ColorRect.new()
var stamp_ink := ShaderMaterial.new()
var banks := ColorRect.new()
var bank_ink := ShaderMaterial.new()
var buildings := Node2D.new()
var bulbs := Node2D.new()

func _init():
	z_index = 2
	banks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank_ink.shader = preload("res://shaders/winter_banks.gdshader")
	banks.material = bank_ink
	add_child(banks)
	buildings.use_parent_material = true
	add_child(buildings)
	buildings.draw.connect(_draw_buildings)
	bulbs.use_parent_material = true
	add_child(bulbs)
	bulbs.draw.connect(_draw_lights)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_ink.shader = preload("res://shaders/winter_stamp.gdshader")
	stamp.material = stamp_ink
	stamp.hide()
	add_child(stamp)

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
	stamp.hide()
	material=null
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
	_sync_banks()
	buildings.queue_redraw()
	queue_redraw()
	bulbs.queue_redraw()
	set_process(not tier3.is_empty())

# Encode the same ports and corner quadrants used by the fence artwork.
# Only red cells have coverage. No neighboring cell receives a shadow.
func _sync_banks():
	var n := grid.size()
	bank_ink.set_shader_parameter("revealing",false)
	banks.visible = n>0
	if n==0: return
	var shapes := Image.create(n,n,false,Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			if grid[y][x]!=2: continue
			var p := Vector2i(x,y)
			var sides := T.neighbor_mask(grid,p)
			if T.shape(sides)=="endpoint": sides |= T.rotate_mask(sides,2)
			var corners := 0
			for i in 4:
				if T.value(grid,p+D[i]+D[(i+3)%4])==2: corners |= 1<<i
			shapes.set_pixelv(p,Color8(sides,corners,255 if sides==0 else 0,255))
	banks.size = Vector2.ONE*n*SIZE
	bank_ink.set_shader_parameter("shapes",ImageTexture.create_from_image(shapes))

# The board clock drives both the shader and the completion signal.
func schedule(arrivals: Dictionary) -> float:
	# Only the played cells press down. Older paths joining a village
	# participate in the reveal without receiving a second colored stamp.
	var n := grid.size()
	var footprint := Image.create(n,n,false,Image.FORMAT_R8)
	var pending: Dictionary = planner.added.duplicate()
	for p in arrivals:
		if arrivals[p]<0: continue
		pending[p]=true
		footprint.set_pixelv(p,Color(1.0 if T.value(grid,p)==2 else 0.65,0,0))
	if pending.is_empty(): return 0.0
	var field := Image.create(grid.size(),grid.size(),false,Image.FORMAT_RGBAF)
	field.fill(Color(-100,0,0,0))
	var queue := []
	# Start at the boundary with an existing same-color neighbor.
	for p: Vector2i in pending.keys():
		for d in D:
			var q: Vector2i = p-d
			if arrivals.get(q,INF)<0 and not planner.added.has(q) and T.value(grid,q)==T.value(grid,p):
				queue.append([p,Clock.HALF_TRAVEL,d])
				pending.erase(p)
				break
	var finish := 0.0
	var cursor := 0
	while cursor<queue.size() or not pending.is_empty():
		if cursor==queue.size():
			# A disconnected group starts from a single center.
			var root: Vector2i = pending.keys()[0]
			queue.append([root,0.0,Vector2i.ZERO])
			pending.erase(root)
		var entry: Array = queue[cursor]
		cursor+=1
		var cell: Vector2i = entry[0]
		var start: float = entry[1]
		var direction: Vector2i = entry[2]
		var incoming := direction!=Vector2i.ZERO
		field.set_pixelv(cell,Color(start,direction.x,direction.y,1 if incoming else 0))
		var center := start+Clock.HALF_TRAVEL+Clock.REVEAL_TAIL if incoming else start
		reveal[cell]=start+(2 if incoming else 1)*Clock.HALF_TRAVEL+Clock.REVEAL_TAIL
		finish=maxf(finish,reveal[cell])
		for d in D:
			var neighbor: Vector2i = cell+d
			if pending.has(neighbor) and T.value(grid,neighbor)==T.value(grid,cell):
				queue.append([neighbor,center+Clock.CORE_EMIT_DELAY+Clock.HALF_TRAVEL,d])
				pending.erase(neighbor)
	var ink := ShaderMaterial.new()
	ink.shader=REVEAL
	var fronts := ImageTexture.create_from_image(field)
	stamp.size = banks.size
	stamp_ink.set_shader_parameter("occupancy_mask",ImageTexture.create_from_image(footprint))
	stamp_ink.set_shader_parameter("grid_size",n)
	stamp_ink.set_shader_parameter("cell_pixels",1.0)
	stamp_ink.set_shader_parameter("first",Palette.tile(1))
	stamp_ink.set_shader_parameter("second",Palette.tile(2))
	stamp.show()
	for layer in [ink,bank_ink,stamp_ink]:
		layer.set_shader_parameter("fronts",fronts)
		layer.set_shader_parameter("travel_seconds",Clock.HALF_TRAVEL)
		layer.set_shader_parameter("reveal_tail_seconds",Clock.REVEAL_TAIL)
	bank_ink.set_shader_parameter("revealing",true)
	material=ink
	advance(0.0)
	return ART_START+finish

func advance(clock: float):
	if reveal.is_empty(): return
	stamp_ink.set_shader_parameter("press",smoothstep(0.0,PRESS_SECONDS,clock))
	stamp_ink.set_shader_parameter("pigment",1.0-smoothstep(PRESS_SECONDS,FADE_END,clock))
	clock -= ART_START
	stamp_ink.set_shader_parameter("visual_clock",clock)
	for p in reveal.keys():
		if reveal[p]<=clock: reveal.erase(p)
	if reveal.is_empty():
		stamp.hide()
		material=null
		bank_ink.set_shader_parameter("revealing",false)
		return
	bank_ink.set_shader_parameter("visual_clock",clock)
	material.set_shader_parameter("visual_clock",clock)
	material.set_shader_parameter("world_to_grid",global_transform.scaled_local(Vector2.ONE*SIZE).affine_inverse())

func _stamp(key: String, center: Vector2, turns: int = 0, mirror: bool = false, layer: Node2D = self):
	layer.draw_set_transform(center,turns*PI/2,Vector2(-1,1) if mirror else Vector2.ONE)
	layer.draw_texture(Art.TEXTURES[key],-HALF)
	layer.draw_set_transform(Vector2.ZERO)

func _path(center: Vector2, mask: int):
	var spec := T.canonical(mask)
	var r: int = spec.turns
	if mask == 0:
		_stamp("woodpile_closed_half",center,r+1)
		_stamp("woodpile_closed_half",center,r+3)
		return
	for i in [3,0,1,2]:
		if spec.mask & (1<<i): _stamp("path_half",center,r+i+1)
	# Extend the canonical north endpoint south without adding a logical link.
	if spec.mask == 1: _stamp("path_half",center,r+3)
	if spec.mask in [3,11,15]: _stamp({3:"path_bend",11:"path_tee",15:"path_cross"}[spec.mask],center,r)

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
	for y in grid.size():
		for x in grid[y].size():
			var p := Vector2i(x,y)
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

func _draw_buildings():
	lamps.clear()
	for y in grid.size():
		for x in grid[y].size():
			var cell := Vector2i(x,y)
			if grid[y][x]==2 and T.neighbor_mask(grid,cell)==0:
				_stamp("woodpile",Vector2(cell*SIZE)+HALF,0,false,buildings)
	for p: Vector2i in plots:
		var code: String = plots[p]
		if code.is_empty(): continue
		var center := Vector2(p*SIZE)+HALF
		if porches.has(p): _stamp("porch",center,porches[p]+1,false,buildings)
		_stamp({"N":"house_north","S":"house_south","C":"house_north_centered"}[code[0]],center,int(code[1]),code.ends_with("m"),buildings)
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
