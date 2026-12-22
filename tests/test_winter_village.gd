extends SceneTree

const Village = preload("res://scripts/winter_village.gd")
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
	var square := Rules.empty_board(9)
	var corners := [Vector2i(1,1),Vector2i(2,1),Vector2i(2,2),Vector2i(1,2)]
	for p in corners: square[p.y][p.x] = 2
	for layout in 81:
		var b := square.duplicate(true)
		var reserved := {}
		var code := layout
		for i in 4:
			var slot := code%3
			code = floori(code/3.0)
			if not slot: continue
			var p: Vector2i = corners[(i+slot-1)%4]
			reserved[p] = true
			var q: Vector2i = p+Village.D[i]
			b[q.y][q.x] = 2
		v.sync(b,false)
		check(v.plots.size()==4,"plot size")
		var pairs := 0
		for p in corners:
			check(v.plots[p].is_empty()==reserved.has(p),"entrance %d"%layout)
			if v.plots[p].begins_with("N"): pairs+=1
		var expected := 2 if reserved.is_empty() else 1
		if reserved.size()>2 or (reserved.size()==2 and reserved.keys()[0].distance_squared_to(reserved.keys()[1])==2): expected=0
		check(pairs==expected,"roof pairing %d"%layout)
	v.sync(square,false)
	await process_frame
	await process_frame
	check(v.lamps.is_empty(),"no tier 2 lights")
	var original := v.plots.duplicate()
	square[0][1] = 2
	v.sync(square,true)
	check(v.plots==original and v.gates[Vector2i.ONE]==1,"late access")
	v.restore(JSON.parse_string(JSON.stringify(v.snapshot())))
	v.sync(square,true)
	check(v.plots==original,"saved roofs")
	square[0][2] = 2
	v.sync(square,true)
	await process_frame
	await process_frame
	check(v.tier3.size()==6 and not v.lamps.is_empty(),"tier 3 lights")
	for y in 3:
		for x in 3: square[y][x+4]=1
	v.sync(square,true)
	check(v.green.size()==9 and v.tier3.size()==15,"green cluster")
	print("Winter village failures: ",failures)
	quit(failures)
