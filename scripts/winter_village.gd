extends Node2D

const Palette = preload("res://scripts/palette.gd")
const PRESS_SECONDS := 0.20
const FADE_END := PRESS_SECONDS + 0.12
const ART_START := FADE_END + 0.14
const Timing = preload("res://scripts/pattern/growth_schedule.gd")
const Ordinary = preload("res://scripts/clockwork_sets.gd")
const Renderer = preload("res://scripts/pattern/component_renderer.gd")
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
var forest := preload("res://scripts/winter_forest.gd").new()
var tier3 := {}
var lamps := []
var elapsed := 0.0
var stamp := ColorRect.new()
var stamp_ink := ShaderMaterial.new()
var banks := ColorRect.new()
var bank_ink := ShaderMaterial.new()
var masked_layers := [bank_ink,forest.fir_ink,forest.lake_ink]
var covered := {}
var ground_parts := Renderer.new()
var roof_parts := Renderer.new()
var floors := Node2D.new()
var fences := Node2D.new()
var buildings := Node2D.new()
var bulbs := Node2D.new()

func _init():
	set_notify_transform(true)
	z_index = 2
	banks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank_ink.shader = preload("res://shaders/winter_banks.gdshader")
	banks.material = bank_ink
	floors.use_parent_material = true
	add_child(floors)
	fences.use_parent_material = true
	add_child(fences)
	fences.draw.connect(_draw_fences)
	add_child(banks)
	buildings.use_parent_material = true
	add_child(buildings)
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
	for p: Vector2i in forest.trees: result.append([p.x,p.y,"tree"])
	for p: Vector2i in plots:
		result.append([p.x,p.y,plots[p],porches.get(p,-1),covered.get(p,-1)])
	return result

func restore(records: Array):
	forest.trees.clear()
	forest.surface.clear()
	forest.understory.clear()
	plots.clear()
	covered.clear()
	porches.clear()
	for row in records:
		if not row is Array or row.size() not in [3,4,5]: continue
		if typeof(row[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(row[1]) not in [TYPE_INT,TYPE_FLOAT]: continue
		var p := Vector2i(int(row[0]),int(row[1]))
		if not row[2] is String: continue
		if row[2]=="tree":
			forest.trees[p]=true
			continue
		if row[2]!="" and not planner.edges.has(row[2]): continue
		plots[p]=row[2]
		if row.size()==5 and typeof(row[4]) in [TYPE_INT,TYPE_FLOAT] and int(row[4]) in range(16):
			covered[p]=int(row[4])
		if row.size()>=4 and typeof(row[3]) in [TYPE_INT,TYPE_FLOAT] and int(row[3]) in [0,1,2,3]:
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
		covered.clear()
		plots.clear()
		porches.clear()
		previous=[]
	for p in plots.keys():
		if not yard.has(p):
			plots.erase(p)
			covered.erase(p)
	# Only exterior paths count. Shared plot edges are never entrances.
	for p: Vector2i in yard:
		var mask := 0
		for i in 4:
			var q: Vector2i = p + D[i]
			if not yard.has(q) and T.value(grid,q)==2: mask |= 1<<i
		gates[p] = mask
	forest.plan(features,green,preserve,previous if previous != grid else [])
	planner.plan(plots,gates,porches,previous)
	for p: Vector2i in planner.added:
		if T.value(previous,p)==2: covered[p]=T.neighbor_mask(previous,p)
	_sync_banks()
	_sync_parts()
	fences.queue_redraw()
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
	# Only the played cells press down. Older paths joining a formation
	# participate in the reveal without receiving a second colored stamp.
	var n := grid.size()
	var footprint := Image.create(n,n,false,Image.FORMAT_R8)
	var starts := arrivals.duplicate()
	for cell in planner.added: starts[cell] = 0.0
	for cell in forest.added: starts[cell] = 0.0
	for p in arrivals:
		if arrivals[p]<0: continue
		footprint.set_pixelv(p,Color(1.0 if T.value(grid,p)==2 else 0.65,0,0))
	var animation: Dictionary = Ordinary.vine().animation
	var sweep := Timing.fronts(grid,starts,animation,true)
	if sweep.is_empty(): return 0.0
	var field := Image.create(grid.size(),grid.size(),false,Image.FORMAT_RGBAF)
	field.fill(Color(-100,0,0,0))
	var finish := 0.0
	for cell: Vector2i in sweep:
		var front: Dictionary = sweep[cell]
		var d: Vector2i = front.direction
		field.set_pixelv(cell,Color(front.start,d.x,d.y,0 if d==Vector2i.ZERO else 1))
		reveal[cell]=front.end
		finish=maxf(finish,front.end)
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
	for layer in masked_layers + [ink,stamp_ink]:
		layer.set_shader_parameter("fronts",fronts)
		layer.set_shader_parameter("travel_seconds",animation.duration_seconds)
		layer.set_shader_parameter("reveal_tail_seconds",animation.tail_seconds)
	for layer in masked_layers: layer.set_shader_parameter("revealing",true)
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
		for layer in masked_layers: layer.set_shader_parameter("revealing",false)
		return
	for layer in masked_layers: layer.set_shader_parameter("visual_clock",clock)
	material.set_shader_parameter("visual_clock",clock)
	material.set_shader_parameter("world_to_grid",global_transform.scaled_local(Vector2.ONE*SIZE).affine_inverse())

# Omit cells without underlying paths. Covered paths retain their original
# geometry and never receive the new formation's reveal mask.
func path_cells() -> Dictionary:
	var cells := {}
	for y in grid.size():
		for x in grid[y].size():
			var p := Vector2i(x,y)
			if grid[y][x]==1:
				cells[p]={"mask":-1}
			elif plots.has(p):
				cells[p]={"mask":covered.get(p,-1),"material":null}
			elif grid[y][x]==2:
				cells[p]={"material":material if reveal.has(p) else null}
	return cells

func _draw_fences():
	for p: Vector2i in plots: _yard(p)

func _yard(p: Vector2i):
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
		fences.draw_set_transform(Vector2(vertex*SIZE),part[1]*PI/2)
		fences.draw_texture_rect_region(Art.TEXTURES[part[0]],Rect2(src.position-HALF,HALF),src)
		fences.draw_set_transform(Vector2.ZERO)

func _notification(what: int):
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		var inverse := global_transform.scaled_local(Vector2.ONE*SIZE).affine_inverse()
		forest.fir_ink.set_shader_parameter("world_to_grid",inverse)
		if material != null: material.set_shader_parameter("world_to_grid",inverse)

func _part(key: String, cell: Vector2i, turns: int = 0, mirror: bool = false) -> Dictionary:
	return {"asset":Art.TEXTURES[key],"position_cells":Vector2(cell)+Vector2.ONE*0.5,
		"pixels_per_cell":SIZE,"use_parent_material":true,"quarter_turns":turns,"flip_h":mirror,"lifecycle":"external"}

func _sync_parts():
	lamps.clear()
	var specs := {}
	var roofs := {}
	forest.parts(grid,specs,roofs,SIZE)
	for y in grid.size():
		for x in grid[y].size():
			var cell := Vector2i(x,y)
			if grid[y][x]!=2: continue
			var mask: int = covered.get(cell,-1) if plots.has(cell) else T.neighbor_mask(grid,cell)
			if mask==0:
				for turn in [1,3]:
					var bank := _part("woodpile_closed_half",cell,turn)
					bank.z_index=-2
					bank.use_parent_material=not covered.has(cell)
					specs["bank/%s/%d"%[cell,turn]]=bank
	for p: Vector2i in plots:
		specs["floor/"+str(p)]=_part("packed_yard_floor",p)
		for i in 4:
			if gates[p] & (1<<i): specs["gate/%s/%d"%[p,i]]=_part("path_half",p,i+1)
		var code: String = plots[p]
		if code.is_empty(): continue
		var center := Vector2(p*SIZE)+HALF
		if porches.has(p): roofs["porch/"+str(p)]=_part("porch",p,porches[p]+1)
		var key: String = {"N":"house_north","S":"house_south","C":"house_north_centered"}[code[0]]
		roofs["roof/"+str(p)]=_part(key,p,int(code[1]),code.ends_with("m"))
		if tier3.has(p):
			for i in 4:
				if plots.get(p+D[i],"")!="": continue
				for offset in [-72,0,72]:
					lamps.append(center+Vector2(D[i])*100+Vector2(D[(i+1)%4])*offset)
	if not ground_parts.sync(specs,floors): push_error(str(ground_parts.diagnostics))
	if not roof_parts.sync(roofs,buildings): push_error(str(roof_parts.diagnostics))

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
