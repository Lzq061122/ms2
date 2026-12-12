extends Node

const BERTH = Vector3(0,0,112)
const GATE = Vector3(0,0,19)
const CARRIER = {"name":"拉·凯拉姆","hull":"RA CAILUM","frame":"RX-93"}
const NAMES = ["林  /  LIN","岚  /  LAN"]
const SUITS = ["云白","赤橙"]
const OPS = ["自由训练","武器测试","舰船歼灭"]
const ACTIONS = ["光束步枪","超级火箭筒","实体盾牌","光束军刀"]
const CAPACITY = [36,6,12]
const TIMES = {"cross":2.5,"walk":3.1,"board":5.0,"voyage":6.4,"launch":7.0,"recover":6.0}
const SAVE = "user://sortie_03_%d.json"
var g
var sim
var deck = preload("res://integration/sortie/deck.gd").new()
var fleet=preload("res://integration/sortie/fleet.gd").new()
var kit = preload("res://integration/sortie/loadout.gd").new()
var menu = preload("res://integration/sortie/menu.gd").new()
var phase := ""
var elapsed := 0.0
var slot := 0
var records := [{},{}]
var person := {}
var task := 0
var stats := {}
var monitor := false
var returning := false
var failure := false
var notice := ""
var until := 0
var committed := false
var arm := -1
var arm_clock := 0.0
var arm_queue := []
var from_gate := Transform3D.IDENTITY
var request_exit := false
var write_failed := false
var abort_until := 0
var arrival := false
var damage_timer := 0.0

func start(game):
	g=game
	sim=g.sim
	for i in 2:
		var file := SAVE%i
		if FileAccess.file_exists(file):
			var record = JSON.parse_string(FileAccess.get_file_as_string(file))
			if record is Dictionary and record.get("version")==1:
				records[i]=record
	person=fresh()
	kit.setup(self)
	sim.kit=kit
	sim.fleet=fleet
	fleet.setup(self)
	sim.sim_event.connect(observe)
	sim.body.contact_monitor=true
	sim.body.max_contacts_reported=6
	sim.body.body_entered.connect(bump)
	deck.build(self)
	add_child(menu)
	menu.setup(self)
	change("bunks")
	g.proof.event("deck_ready",{"ms":Time.get_ticks_msec(),"slots":[not records[0].is_empty(),not records[1].is_empty()]})

func fresh()->Dictionary:
	return {"version":1,"pilot":0,"suit":0,"load":[true,true,true],"ammo":CAPACITY.duplicate(),"history":[],"prefs":{}}

func save():
	if not committed: return
	person.prefs={"support":sim.frame.two_handed,"advanced":g.av.overlay.advanced,"toggle":g.toggle_focus,"focus":g.focus_gain,
		"x":g.pointer_sensitivity.x,"y":g.pointer_sensitivity.y,"gun":g.independent_sensitivity,"look":g.look_sensitivity}
	var path:=SAVE%slot
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:
		write_failed=true
		tip("存档写入失败")
		return
	f.store_string(JSON.stringify(person))
	f.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK:
		write_failed=true
		tip("无法替换存档")
		return
	write_failed=false
	records[slot]=person.duplicate(true)
	g.proof.event("saved",{"bed":slot,"sorties":person.history.size(),"ammo":person.ammo})

func select(new_game:bool,quick:=false):
	person=fresh() if new_game else records[slot].duplicate(true)
	committed=true
	var p:Dictionary=person.prefs
	sim.frame.two_handed=p.get("support",false)
	g.av.overlay.advanced=p.get("advanced",true)
	g.toggle_focus=p.get("toggle",false)
	g.focus_gain=p.get("focus",1.)
	g.pointer_sensitivity=Vector2(p.get("x",1.2),p.get("y",1.2))
	g.independent_sensitivity=p.get("gun",1.)
	g.look_sensitivity=p.get("look",1.)
	task=0
	stats={}
	deck.dress()
	save()
	if quick:
		kit.install(person.load)
		change("panel")
	else: change("cross")

func close():
	if flying(): finish("中止")
	elif phase=="recover":finish("中止")
	elif committed and phase!="locker":save()

func flying()->bool:
	return phase=="flight"

func change(next:String):
	phase=next
	elapsed=0
	until=0
	request_exit=false
	g.clear_inputs()
	g.reset_pointer()
	g.guide.tag.visible=flying()
	sim.set_physics_process(flying())
	sim.body.freeze=not flying()
	g.av.set_cockpit_visible(flying())
	if phase in ["bunks","brief","reveal","fit","panel","results","locker"]:
		sim.body.transform=Transform3D(Basis.IDENTITY,BERTH)
		sim.body.linear_velocity=Vector3.ZERO
		sim.body.angular_velocity=Vector3.ZERO
	match phase:
		"bunks":
			committed=false
			monitor=false
			arm_queue.clear()
			arm=-1
		"reveal":
			kit.install([false,false,false])
		"fit":
			for i in 3:
				if kit.loaded[i]!=person.load[i]: arm_queue.append(i)
		"panel":
			monitor=false
			save()
		"voyage":
			monitor=false
			if task==2:fleet.start()
			deck.prepare_range()
			save()
		"launch":
			kit.reset()
			arrival=false
		"flight":
			stats={"mission":OPS[task],"fired":[0,0,0],"hits":[0,0,0],"damaged":[],"sections":[],"outcome":"进行中"}
			stats.merge({"kills":[],"disabled":[],"damage_dealt":0.,"swings":0,"cuts":0})
			abort_until=0
			failure=false
			returning=false
			damage_timer=0
			g.hit_ids.clear()
			sim.hits=0
			sim.shots=0
			sim.next_shot=0
			sim.next_scan=0
			sim.body.transform=Transform3D.IDENTITY
			# Positions and velocities use the co-moving training fleet as their origin.
			var carrier_velocity:=Vector3.ZERO
			sim.body.linear_velocity=carrier_velocity+Vector3.FORWARD*14.
			sim.last_velocity=sim.body.linear_velocity
			sim.weapon_raised=true
			g.proof.event("release",{"velocity":sim.body.linear_velocity,"load":kit.loaded,"bed":slot})
		"recover":
			from_gate=sim.body.global_transform
			sim.body.linear_velocity=Vector3.ZERO
			sim.body.angular_velocity=Vector3.ZERO
			kit.recall()
			g.switch_view(false)
			g.av.set_cockpit_visible(false)
		"results":
			fleet.clear()
			kit.reset()
			sim.set_faults(false,false)
			sim.set_feed(true)
			reset_controls()
			save()
	deck.enter(next)
	g.proof.event("phase",{"phase":phase,"slot":slot,"pilot":person.pilot,"suit":person.suit,"mission":task})

func reset_controls():
	g.switch_view(false)
	g.av.set_cockpit_visible(false)
	sim.flight_reference=Basis.IDENTITY
	sim.attitude_goal=Basis.IDENTITY
	sim.normal_gun_trim=Vector3.FORWARD
	sim.gun_local=Vector3.FORWARD
	sim.independent_gun=false
	sim.weapon_mode="AREA"
	sim.coupled=true
	sim.reference_id=""
	sim.change_lock("")
	sim.frame.head_angles=Vector2.ZERO
	sim.frame.steer_angles=Vector2.ZERO
	sim.frame.view_request=Vector2.ZERO
	sim.frame.support_blend=0.
	sim.frame.aim_direction=Vector3.FORWARD
	sim.speed_limit=sim.frame.profile.flight.limit_default_mps
	sim.raise_weight=0.
	sim.thrust=Vector3.ZERO
	sim.braking=false
	sim.boost_active=false
	g.optics.looking=Vector2.ZERO
	g.optics.zoom=1.
	g.optics.focus_progress=0.
	for row in sim.returns.values():row.seen=false
	sim.refresh_contacts()

func tip(text:String):
	notice=text
	until=Time.get_ticks_msec()+2300
	g.proof.event("notice",{"text":text})

func busy()->bool:
	return arm>=0 or not arm_queue.is_empty()

func handle(k:int,down:bool)->bool:
	if flying():
		if task==2 and k in [KEY_F5,KEY_F6,KEY_F7,KEY_F9]:return true
		if not down or not k in [KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_L,KEY_HOME,KEY_COMMA,KEY_PERIOD,KEY_SLASH,KEY_END]:return false
		if g.look or g.av.pointer_active or not g.device_keys.is_empty() or g.optics.inspection!="":return true
		match k:
			KEY_5,KEY_6:kit.swap(k-KEY_5)
			KEY_9:kit.swap(3)
			KEY_COMMA:
				if fleet.active:fleet.choose()
			KEY_SLASH:
				if fleet.active:fleet.select_part()
			KEY_PERIOD:
				if fleet.active and not returning:
					fleet.follow=not fleet.follow
					tip("航向跟踪" if fleet.follow else "手动航向")
			KEY_END:
				if fleet.active:fleet.guidemode()
			KEY_7:kit.dispatch()
			KEY_8:kit.recall()
			KEY_L:
				if not returning:
					returning=true
					fleet.follow=false
					fleet.assist=false
					kit.recall()
					g.sound.event("confirm","nav")
				elif eligible():
					g.proof.event("dock",nav())
					change("recover")
				else: tip("未满足回收条件　按航标提示修正")
			KEY_HOME:
				if abort_until>Time.get_ticks_msec():
					abort_until=0
					finish("中止")
					change("results")
				else:
					abort_until=Time.get_ticks_msec()+2400
					tip("再按 Home 确认中止，保留消耗")
		return true
	if not down:return true
	var ok:=k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
	var back:=k in [KEY_ESCAPE,KEY_BACKSPACE]
	var flip:=k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_A,KEY_D]
	if busy():
		tip("机械臂作业中")
		return true
	g.sound.event("tap","deck")
	match phase:
		"bunks":
			if request_exit:
				if ok:g.close_game()
				else:request_exit=false
			elif flip:slot=1-slot
			elif k==KEY_N and not records[slot].is_empty():change("overwrite")
			elif ok or k in [KEY_N,KEY_Q]: select(records[slot].is_empty(),k==KEY_Q)
			elif back:request_exit=true
		"overwrite":
			if ok:select(true)
			elif back:change("bunks")
		"locker":
			if flip:person.pilot=1-int(person.pilot)
			elif k==KEY_C:person.suit=1-int(person.suit)
			elif ok:
				save()
				change("walk")
			elif back:change("bunks")
			deck.dress()
		"brief":
			if flip:task=posmod(task+(-1 if k in [KEY_LEFT,KEY_UP,KEY_A] else 1),OPS.size())
			elif task==2 and k==KEY_C:fleet.count=fleet.count%3+1
			elif task==2 and k==KEY_F:fleet.difficulty=(fleet.difficulty+1)%3
			elif ok:change("reveal")
			elif back:change("locker")
		"reveal":
			if back:change("brief")
			elif ok:change("fit")
		"fit","panel":
			if k in [KEY_1,KEY_2,KEY_3]:arm_queue.append(k-KEY_1)
			elif k==KEY_R:
				person.ammo=CAPACITY.duplicate()
				save()
				g.sound.event("latch","supply")
				tip("弹药与浮游炮电池已补满")
			elif k==KEY_M and phase=="panel": monitor=not monitor
			elif back:change("brief" if phase=="fit" else "fit")
			elif ok:
				if not kit.loaded[0] and not kit.loaded[1]:
					tip("请先安装一种手持装备")
				elif task==1 and (not kit.loaded[0] or not kit.loaded[1]):
					tip("武器测试需要同时携带步枪和火箭筒")
				elif task==1 and person.ammo.min()<=0:
					tip("武器测试前请按 R 补给")
				else:
					save()
					change("board" if phase=="fit" else "voyage")
		"voyage":
			if ok:elapsed=TIMES.voyage
		"results":
			if back:change("bunks")
			elif ok:
				if task<2:task=1-task
				change("brief")
			elif k==KEY_Q:change("panel")
	return true

func nav()->Dictionary:
	var offset:Vector3=GATE-sim.body.position
	var angle:=rad_to_deg(Vector3.FORWARD.angle_to(-sim.body.global_basis.z))
	return {"distance":offset.length(),"speed":sim.body.linear_velocity.length(),"angle":angle,"offset":offset}

func eligible()->bool:
	var n=nav()
	return n.distance<=14. and n.speed<=5. and n.angle<=25. and kit.parked()

func objectives()->bool:
	if task==2:return fleet.stage>=3
	return task==0 or (stats.hits.min()>0 and not stats.sections.is_empty())

func finish(result:String):
	if stats.is_empty() or stats.outcome!="进行中":return
	if fleet.active:
		if result=="完成":fleet.progress("recover")
		stats.merge({"seconds":snappedf(fleet.time,.01),"stage":fleet.stage,"difficulty":fleet.difficulty,"escorts":fleet.count,"own":fleet.pilot.snapshot().hp})
	stats.outcome=result
	stats.remaining=person.ammo.duplicate()
	stats.equipment=person.load.duplicate()
	person.history.append(stats.duplicate(true))
	g.proof.event("result",stats)
	save()

func observe(kind:String,data:Dictionary):
	if not flying():return
	if kind=="shot":
		var i:int=kit.active
		stats.fired[i]+=1
		person.ammo[i]-=1
	elif kind=="hit":
		var i:int=data.get("channel",0)
		if i==3:stats.cuts+=1
		else:stats.hits[i]+=1
		if fleet.active:
			fleet.damage(fleet.actors[data.id],data.part,data.position,[23.,61.,11.,86.][i],["rifle","launcher","fin","saber"][i])
		else:kit.impact(data.id,data.position,i)
	elif kind=="fault" and not data.id in stats.damaged:stats.damaged.append(data.id)

func bump(other:Node):
	if not flying() or sim.sim_time<damage_timer:return
	var speed:float=sim.last_velocity.length()
	if speed<8:return
	damage_timer=sim.sim_time+1
	var local:Vector3=sim.body.to_local(other.global_position)
	if fleet.active:
		var part="shield" if kit.loaded[2] and not kit.broken and local.x<0 else "core"
		fleet.damage(fleet.pilot,part,sim.body.position,minf(220.,speed*1.65),"collision")
		return
	if kit.loaded[2] and local.x<0 and not "shield" in stats.damaged:
		stats.damaged.append("shield")
		kit.broken=true
		tip("左侧接触　盾牌脱落")
	else:
		sim.set_faults(sim.thruster_fault or local.x<0,sim.arm_fault or local.x>=0)
		if speed>50 or (sim.arm_fault and sim.thruster_fault):
			failure=true
			returning=true
			tip("训练失败　请返航")
	g.sound.event("impact","collision")

func render(delta:float):
	elapsed+=delta
	if flying() and fleet.active and failure:
		finish("失败")
		change("results")
	if phase in TIMES and elapsed>=TIMES[phase]:
		match phase:
			"cross":change("locker")
			"walk":change("brief")
			"board":change("panel")
			"voyage":change("launch")
			"launch":change("flight")
			"recover":
				finish("失败" if failure else ("完成" if objectives() else "提前返航"))
				change("results")
	if not flying():
		if phase=="results":sim.body.transform=Transform3D(Basis.IDENTITY,BERTH)
		if arm<0 and not arm_queue.is_empty():
			arm=arm_queue.pop_front()
			arm_clock=0.
			g.sound.event("servo","arm")
		if arm>=0:
			var old:=arm_clock
			arm_clock+=delta
			if old<.68 and arm_clock>=.68:
				kit.loaded[arm]=not kit.loaded[arm]
				if arm_queue.is_empty():person.load=kit.loaded.duplicate()
				g.sound.event("latch","arm")
				g.proof.event("mount",{"id":arm,"installed":kit.loaded[arm]})
			if arm_clock>=1.36:arm=-1
		if phase=="launch":
			var u:=clampf((elapsed-3.)/4.,0.,1.)
			var z:=lerpf(112.,52.,smoothstep(0.,3.,elapsed)) if elapsed<3. else 52.-u*u*(100.-48.*u)
			sim.body.position=Vector3(0,0,z)
			if not arrival and elapsed>=3.:
				arrival=true
				g.sound.event("rail","catapult")
		elif phase=="recover":
			sim.body.transform=from_gate.interpolate_with(Transform3D(Basis.IDENTITY,BERTH),smoothstep(0.,5.8,elapsed))
			kit.step_units(delta)
		kit.park_pose(delta)
		deck.render(delta)
	menu.queue_redraw()

func flight_text()->String:
	var n:=nav()
	if fleet.active:return fleet.hud(n)
	var msg:="L 结束训练并返航" if task==0 else "命中 步枪 %d  火箭筒 %d  浮游炮 %d  破甲 %d  ·  L 返航"%[stats.hits[0],stats.hits[1],stats.hits[2],stats.sections.size()]
	if returning:
		var d:Vector3=sim.flight_reference.transposed()*Vector3(n.offset)
		msg="L 确认回收" if eligible() else "回收区  右%+.0f 上%+.0f 后%+.0f m   距离≤14  速度≤5  航向≤25°"%[d.x,d.y,d.z]
		if not objectives():msg+="  · 提前返航"
	var note:="  "+notice if Time.get_ticks_msec()<until else ""
	if failure:note+="  ·  训练失败"
	if kit.active<2 and person.ammo[kit.active]==0:note+="  ·  弹药用尽"
	return "RX-93   /   %s    %s    H 帮助\n母舰  A1   %.1f m    %.1f m/s    %.0f°    %s%s\n5 / 6 / 9   %s     7 出动   8 召回    %s"%[OPS[task],msg,n.distance,n.speed,n.angle,"S 倒飞靠近 · 松键减速" if returning and n.offset.z>14 and n.angle<10 and sim.coupled else "",note,kit.readout(),kit.summary()]

func snapshot()->Dictionary:
	return {"phase":phase,"seconds":elapsed,"bed":slot,"pilot":person.pilot,"suit":person.suit,"mission":task,"runs":person.history.size(),
		"ammo":person.ammo,"loaded":kit.loaded,"active":kit.active,"progress":stats,"returning":returning,"gate":nav(),"eligible":eligible(),
		"battle":fleet.snapshot(),"monitor":monitor,"arm":arm,"busy":busy(),"fin":kit.status(),"exchange":kit.exchange,"failure":failure,"quit":request_exit}
