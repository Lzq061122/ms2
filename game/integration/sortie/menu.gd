extends Control

const GOLD=Color("ffba69")
const MINT=Color("76e3d7")
const PAPER=Color("f1f5f0")
const DIM=Color("abbdc8")
const STEPS=["bunks","locker","brief","reveal","fit","panel","launch","flight","results"]
var d
var font:Font
var digits=preload("res://integration/avionics/art/BarlowCondensed-SemiBold.ttf")

func setup(director):
	d=director
	font=d.g.guide.font
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func txt(x:float,y:float,value:String,px:=17,tone:=PAPER,face:Font=null):
	draw_string_outline(face if face else font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("05111bbe"))
	draw_string(face if face else font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func info(i:int)->String:
	var p:Dictionary=d.records[i]
	if p.is_empty():return "空床位     /     建立新档"
	var n:int=p.history.size()
	return "%s    %s   ·   %02d 次    %s"%[d.NAMES[p.pilot],d.SUITS[p.suit],n,p.history.back().outcome if n>0 else "新档"]

func band(y:int,h:int):
	draw_rect(Rect2(0,y,1280,h),Color("071520e8"))
	draw_rect(Rect2(0,y,1280,1),Color("477486"))

func _draw():
	if not d:return
	if d.flying():
		if d.fleet.active:combat()
		return
	var stage:String=d.phase
	var title:=""
	var line:=""
	var keys:=""
	var heading:=""
	var i:=STEPS.find(stage)
	match stage:
		"bunks":
			title="选择床位"
			heading="CREW QUARTERS"
			for j in 2:
				var x=153+j*514
				var selected=j==d.slot
				draw_rect(Rect2(x,474,459,61),Color("081723ef"))
				draw_rect(Rect2(x,474,5,61),GOLD if selected else DIM)
				txt(x+22,517,"%02d"%(j+1),36,GOLD if selected else DIM,digits)
				txt(x+83,512,info(j),18,PAPER if selected else DIM)
			line="当前床位   /   0%d      %s"%[d.slot+1,info(d.slot)]
			keys="← →   切换床位        ENTER   继续        N   新建        Q   快速训练        ESC   退出"
			if d.request_exit:
				line="退出至桌面？"
				keys="ENTER   确认退出       ESC   取消"
		"overwrite":
			title="覆盖已有存档？"
			heading="REPLACE RECORD"
			line="床位 0%d    %s     ·     本床位原有训练记录将被清除"%[d.slot+1,info(d.slot)]
			keys="ENTER   确认覆盖       ESC   放弃"
		"locker":
			title="更换驾驶服"
			heading="SUIT ROOM"
			line="驾驶员    %s           /           驾驶服    %s"%[d.NAMES[d.person.pilot],d.SUITS[d.person.suit]]
			keys="← →   选择驾驶员       C   换装       ENTER   前往简报室       ESC   返回"
		"brief":
			title=d.OPS[d.task]
			heading="ORBITAL RANGE    /    07"
			line="自由驾驶、固定与移动靶、高速通道。按 L 申请返航。" if d.task==0 else "步枪、火箭筒、浮游炮各命中一次，击落靶板并返舰。"
			if d.task==2:
				heading="FLEET STRIKE    /    01"
				line="搜索巡洋舰，突破或绕过护卫，击毁核心后返舰。    护卫 %d 台    ·    %s"%[d.fleet.count,["新手","标准","强敌"][d.fleet.difficulty]]
			keys="← →   切换任务       ENTER   确认星图       ESC   返回"
			if d.task==2:keys+="        C   护卫数     F   难度"
		"reveal":
			title=d.CARRIER.frame
			heading="HANGAR    /    A1"
			line="机体确认     /     %s      ·      %s"%[d.CARRIER.name,d.OPS[d.task]]
			keys="ENTER   开始整备       ESC   返回"
		"fit":
			title="出击整备"
			heading="SERVICE BAY    /    A1"
			line=d.deck.load_text()+"      ·      固定   光束军刀  /  六枚浮游炮"
			keys="1   步枪     2   火箭筒     3   盾牌     R   补给     ENTER   登机     ESC   返回"
		"panel":
			heading="PREFLIGHT"
			title="任务板" if not d.monitor else "主监视器"
			line=d.deck.load_text()+"     军刀 9     浮游炮电量   %d / 12"%d.person.ammo[2]
			keys="1–3   装卸       M   开关外景       R   补给       ENTER   出击       ESC   返回"
		"results":
			heading="DEBRIEF    /    %02d"%d.person.history.size()
			title=d.stats.mission+"    ·    "+d.stats.outcome
			line="命中 / 消耗    步枪 %d/%d    火箭筒 %d/%d    浮游炮 %d/%d      装甲脱落 %d      受损 %d     ·    %s"%[d.stats.hits[0],d.stats.fired[0],d.stats.hits[1],d.stats.fired[1],d.stats.hits[2],d.stats.fired[2],d.stats.sections.size(),d.stats.damaged.size(),"未保存" if d.write_failed else "已存档"]
			if d.task==2:
				line="%.1f 秒   击毁 %d   破甲 %d   失能 %d   受损 %d   /   消耗  步枪 %d  火箭筒 %d  浮游炮 %d   斩中 %d    %s"%[d.stats.seconds,d.stats.kills.size(),d.stats.sections.size(),d.stats.disabled.size(),d.stats.damaged.size(),d.stats.fired[0],d.stats.fired[1],d.stats.fired[2],d.stats.cuts,"未保存" if d.write_failed else "已存档"]
			keys="ENTER   选择下次任务       Q   同任务再出击       ESC   返回生活区"
		_:
			var travel={"cross":"生活区    →    更衣室","walk":"更衣室    →    作战简报","board":"廊桥   /   登机就位","voyage":"拉·凯拉姆    /    前往第 07 训练区        ENTER   跳过航行","launch":"A1    /    轨道弹射      ·      出口交接飞控","recover":"A1    /    辅助回收"}
			if d.task==2:travel.voyage="拉·凯拉姆    /    前往截击空域        ENTER   跳过航行"
			if stage=="voyage":
				draw_rect(Rect2(0,0,1280,64),Color.BLACK)
				draw_rect(Rect2(0,656,1280,64),Color.BLACK)
			txt(48,696,travel.get(stage,""),19,PAPER)
			return
	draw_rect(Rect2(38,32,4,53),GOLD)
	txt(57,54,"REGZ    /    "+d.CARRIER.hull+"     +     "+heading,25,MINT,digits)
	txt(57,85,d.CARRIER.name+("      /      截击空域" if d.task==2 else "      /      第 07 宇宙训练区"),16)
	for j in STEPS.size():
		draw_rect(Rect2(978+j*29,47,22,4),GOLD if i==j else Color("7f949c"))
	band(573,147)
	txt(49,620,title,30,PAPER)
	txt(49,657,line,19,MINT)
	txt(49,697,keys,17,DIM)
	if d.write_failed:
		txt(846,619,"存档失败，请检查写入权限",18,GOLD)
	elif d.busy():txt(847,619,"作业中   /   "+d.ACTIONS[maxi(0,d.arm)],18,GOLD)
	elif Time.get_ticks_msec()<d.until:txt(768,619,d.notice,18,GOLD)

func combat():
	var f=d.fleet
	if f.hit_flash>0:
		draw_rect(Rect2(0,0,1280,720),Color(1.,.23,.08,f.hit_flash),false,14.)
		draw_rect(Rect2(0,0,1280,720),Color(1.,.23,.08,f.hit_flash*.13))
	if d.g.guide.paused_card:return
	var p=Vector2(1028,18)
	draw_rect(Rect2(p,Vector2(239,76)),Color("07151fca"))
	draw_rect(Rect2(p,Vector2(3,76)),GOLD)
	txt(1041,39,"5 步枪   6 火箭筒   9 军刀",15)
	txt(1041,61,", 换目标   . 跟踪   / 选部位",15,MINT)
	txt(1041,82,"End 引导    L 返航    H 帮助",15,DIM)
	if f.stage>=2 and f.stage<3 and d.sim.returns[f.TARGET].seen and d.sim.sim_time-d.sim.returns[f.TARGET].time<.18:
		draw_rect(Rect2(1028,98,239,52),Color("07151fc8"))
		for i in f.POINTS.size():
			var tag=f.POINTS.keys()[i]
			var tone=GOLD if tag==f.subsystem else PAPER
			var hp=f.vessel.capacity(tag)
			txt(1037+i%4*54,117+int(i/4)*25,f.LABEL[tag],14,tone if hp>0 else Color("ed6c65"))
			draw_rect(Rect2(1037+i%4*54,121+int(i/4)*25,42*hp,2),MINT)
