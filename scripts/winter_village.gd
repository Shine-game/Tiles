extends Node2D

const T = preload("res://scripts/pattern/topology.gd")
const Art = preload("res://scripts/winter_art.gd")
const D = T.DIRECTIONS
const SIZE = 255
const HALF = Vector2(127.5,127.5)
const QUADS = [Vector2i(-1,-1), Vector2i.UP, Vector2i.ZERO, Vector2i.LEFT]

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
		result.append([p.x,p.y,plots[p]])
	return result

func restore(records: Array):
	plots.clear()
	for row in records:
		if row is Array and row.size()==3 and row[2] is String and row[2] in ["", "N0","N1","N2","N3","S0","S1","S2","S3","C0","C1","C2","C3"]:
			if typeof(row[0]) in [TYPE_INT,TYPE_FLOAT] and typeof(row[1]) in [TYPE_INT,TYPE_FLOAT]:
				plots[Vector2i(int(row[0]),int(row[1]))] = row[2]

func sync(board: Array, preserve: bool):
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
	if not preserve: plots.clear()
	for p in plots.keys():
		if not yard.has(p): plots.erase(p)
	# Erasing part of a larger yard may remove the far half of a roof.
	for p: Vector2i in plots:
		var code: String = plots[p]
		if code.is_empty() or code[0]=="C": continue
		var axis := posmod(int(code[1]) + (2 if code[0]=="N" else 0),4)
		var partner := ("S" if code[0]=="N" else "N") + code[1]
		if plots.get(p+D[axis],"")!=partner: plots[p] = "C"+code[1]
	# Only exterior paths count. Shared plot edges are never entrances.
	for p: Vector2i in yard:
		var mask := 0
		for i in 4:
			var q: Vector2i = p + D[i]
			if not yard.has(q) and T.value(grid,q)==2: mask |= 1<<i
		gates[p] = mask
	for f in features.values():
		if f.color == 2: _place(f.cells)
	queue_redraw()
	bulbs.queue_redraw()
	set_process(not tier3.is_empty())

func _place(cells: Array):
	# A corner with two gates reserves only one cell. Never reassign an old roof.
	var free := {}
	var approaches := 0
	for p in cells:
		if plots.has(p): continue
		approaches |= gates[p]
		if gates[p]: plots[p] = ""
		else: free[p] = true
	# Pair full eaves parallel to the entrance side. In an L only one pair fits.
	var axes := [1,2] if approaches & 5 else [2,1]
	if free.size()==3 and approaches in [3,6,12,9]:
		axes = [2,1] if approaches in [3,12] else [1,2]
	for axis in axes:
		for p: Vector2i in cells:
			var q: Vector2i = p + D[axis]
			if free.has(p) and free.has(q):
				plots[p] = "N" + str(posmod(axis-2,4))
				plots[q] = "S" + str(posmod(axis-2,4))
				free.erase(p)
				free.erase(q)
	for p in free:
		plots[p] = "C" + str(0 if p.y==cells[0].y else 2)

func _stamp(key: String, center: Vector2, turns: int = 0):
	draw_set_transform(center,turns*PI/2)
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
		if code.is_empty(): continue
		var center := Vector2(p*SIZE)+HALF
		_stamp({"N":"house_north","S":"house_south","C":"house_north_centered"}[code[0]],center,int(code[1]))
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
