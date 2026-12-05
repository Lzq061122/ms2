extends RefCounted
# The alternative uses a paper-coloured strip chart and a separate channel register.
static func draw(f,s,selected):
	var paper=Color("#c7c9ac")
	var ink=Color("#223632")
	var muted=Color("#51625a")
	f.box(0,58,480,248,paper)
	for i in 3:
		var y=92+i*62
		var value=[s.energy,s.propellant,s.temp][i]
		f.label(18,y,["ENERGY","PROPELLANT","THERMAL"][i],17,muted)
		f.label(168,y+4,"%d%s"%[int(value),"°C" if i==2 else "%"],27,ink)
		f.rule(18,y+14,238,y+14,muted)
		f.box(18,y+11,2.2*float(value),5,ink)
		for j in 11:f.rule(18+j*22,y+17,18+j*22,y+21,muted)
	f.label(18,291,"THROTTLE   %d%%"%f.deck.throttle,20,ink)
	f.rule(259,66,259,297,muted)
	for i in 2:
		var y=84+i*89
		var bad=(s.parts.r_arm.value<100 if i==0 else s.parts.fin4.status!="ok")
		if selected==i:f.box(278,y,5,67,ink)
		f.label(294,y+21,"RIGHT ARM OUTPUT" if i==0 else "04 / REMOTE LINK",18,muted)
		f.label(294,y+55,("%d%%"%int(s.parts.r_arm.value)) if i==0 else ("OFFLINE" if bad else "ONLINE"),33,Color("#7f3423") if bad else ink)
	if f.accepts_keyboard():f.label(282,276,"↑ ↓  Row  /  ↵  Inspect",18,ink)

