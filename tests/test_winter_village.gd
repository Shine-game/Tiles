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

		for p in corners:
			check(v.plots[p].is_empty()==reserved.has(p),"entrance %d"%layout)
			if not reserved.has(p): check(v.planner.edges.has(v.plots[p]),"orientation")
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
	var plan = v.planner
	plan.rng.seed=1234
	check(plan.edges["S0m"]==[1,0,0,2],"mirrored bend")
	check(plan.edges["N1"]==[0,2,0,1],"quarter turn")
	var a := Rules.empty_board(9)
	for p in corners: a[p.y][p.x]=2
	a[1][3]=2
	v.sync(a,false)
	var frozen := v.plots.duplicate()
	var doors := v.porches.duplicate()
	check(frozen[Vector2i(2,1)]=="","first entrance")
	a[2][3]=2
	v.sync(a,true)
	for p in frozen: check(v.plots[p]==frozen[p],"permanent original plots")
	for p in doors: check(v.porches[p]==doors[p],"permanent porch")
	var end := v.schedule({Vector2i(2,1):-100,Vector2i(3,1):-100,Vector2i(3,2):0.14})
	check(is_equal_approx(end,1.22+Village.ART_START),"Clockwork two-cell sweep duration")
	v.advance(Village.PRESS_SECONDS)
	check(v.stamp.visible and v.stamp_ink.get_shader_parameter("press")==1.0 and v.stamp_ink.get_shader_parameter("pigment")==1.0,"fully pressed before fading")
	v.advance(Village.FADE_END+0.05)
	check(v.stamp_ink.get_shader_parameter("pigment")==0.0 and v.material.get_shader_parameter("visual_clock")<0,"bare impression before reveal")
	v.advance(Village.ART_START+0.64)
	check(v.reveal.size()==1,"staggered reveal")
	check(v.material!=null and v.bulbs.use_parent_material,"lights share the artwork mask")
	v.advance(end)
	check(v.reveal.is_empty() and v.material==null and not v.stamp.visible,"finished reveal")
	v.schedule({Vector2i(3,2):0.0})
	v.advance(0.1)
	v.sync(a,true)
	check(not v.stamp.visible and v.reveal.is_empty() and v.material==null,"settled board cancels press")
	var saved := v.snapshot()
	v.restore(JSON.parse_string(JSON.stringify(saved)))
	v.sync(a,true)
	check(saved==v.snapshot(),"porches and flips round trip")
	var c := Vector2i(4,4)
	var house := {c:"N0",c+Vector2i.RIGHT:"",c+Vector2i.LEFT:"",c+2*Vector2i.LEFT:""}
	var mouths := {}
	for p in house: mouths[p]=0
	mouths[c+Vector2i.RIGHT]=2
	var porches := {}
	plan.plan(house,mouths,porches,[])
	check(porches[c]==1,"access bonus beats size")
	mouths[c+Vector2i.RIGHT]=0
	plan.plan(house,mouths,porches,[])
	check(porches[c]==1,"porch never moves")
	for trial in 12:
		var old := {}
		var merged := {}
		for y in 2:
			for x in 6:
				var p := Vector2i(x,y)
				merged[p]=0
				if x in [0,5]: old[p]=""
				if x in [1,4]: old[p]="N0"
		plan.plan(old,merged,{},[])
		for x in [2,3]:
			check(old[Vector2i(x,0)]!="" or old[Vector2i(x,1)]!="","no straight dividing yard")
		for x in 5:
			var cells := Village.T.support_cells(Vector2i(x,0))
			check(not cells.all(func(p): return old[p]!=""),"no solid expansion")
	var line := {c:true,c+Vector2i.RIGHT:true,c+2*Vector2i.RIGHT:true,c+3*Vector2i.RIGHT:true}
	check(plan._cost(line,c,false)<0 and plan._cost(line,c,true)==1,"bridge exception only")
	var prior := Rules.empty_board(9)
	prior[c.y][c.x]=2
	var counts := [0,0]
	for k in 2:
		for trial in 300:
			var state := {Vector2i(3,4):"S0",Vector2i(2,4):"",Vector2i(1,4):"S0"}
			var region := {c:0}
			for p in state: region[p]=0
			plan.plan(state,region,{},prior if k else [])
			if state[c]!="": counts[k]+=1
	check(counts[0]>170 and counts[1]<130,"ordinary versus former path weights")
	check_screenshot(v)
	print("Winter village failures: ",failures)
	quit(failures)

func check_screenshot(v):
	var rows=["00000020000","00000022200","02000022220","02000002222","02000000020","02220100020","02222222220","00000022000","00000222000","00000000000","00000000000"]
	var b=Rules.empty_board(11)
	for y in 11:
		for x in 11: b[y][x]=int(rows[y][x])
	for trial in 20:
		v.sync(b,false)
		check(v.plots.size()==22,"screenshot plot count")
		check(v.plots.values().count("")==8,"closest legal density across three villages")
		for tip in [Vector2i(6,0),Vector2i(10,3),Vector2i(5,8)]:
			check(not v.tier3.has(tip) and not v.plots.has(tip),"Tier 3 endpoint remains a path")
		check(not v.plots.has(Vector2i(1,2)),"long path retains endpoint")
	# A narrow connection opens both fences without merging the plots.
	for width in [2,3]:
		var board := Rules.empty_board(9)
		for y in [1,2]:
			for x in width:
				board[y][x]=2
				board[y][x+width+1]=2
		v.sync(board,false)
		var gap := Vector2i(width,2)
		board[2][width]=2
		v.sync(board,true)
		check(not v.plots.has(gap) and v.planner.groups(v.plots).size()==2,"single bridge stays a path")
		check(v.gates[gap+Vector2i.LEFT]==2 and v.gates[gap+Vector2i.RIGHT]==8,"both fences open")
		board[1][width]=2
		v.sync(board,true)
		check(v.plots.has(gap) and v.plots.has(gap+Vector2i.UP),"both cells absorbed together")
		check(v.planner.groups(v.plots).size()==1,"completed square merges villages")
		board[1][width]=0
		v.sync(board,true)
		check(not v.plots.has(gap),"undo restores the path")
