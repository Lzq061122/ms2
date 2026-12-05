extends CanvasLayer

var card := Control.new()
var rows := VBoxContainer.new()
var title: Label
var footer: Label
var tag: Label
var font := SystemFont.new()
var paused_card := false
var lines := [
	["平移与制动", "W / S 前后　 A / D 横移　 空格 / Ctrl 升降　 Shift 主动制动"],
	["改变航向", "← / → 左右转　 PgUp / PgDn 抬头低头　 Q / E 滚转；松键保持新方向"],
	["飞控模式", "Tab 切换　耦合松杆会反推，解耦松杆会继续漂移"],
	["鼠标与航向", "常规模式随鼠标转向　按住右键独立环顾，松开回正"],
	["独立枪口", "按 G 切换　鼠标 / IJKL 只动武器　菱形是期望，白色短线是实际枪轴"],
	["训练射击", "左键单发　 T 举枪 / 收束　 M 切换辅助模式　 Home 重开训练"],
	["仪表", "Z / X / C 选择左中右屏　 1–4 调页　 ↑ ↓ 选行　 Enter 确认　 退格返回"],
	["实体操作", "R 自动伸手换页　 按住 F 点屏或面板，再松开回握"],
	["短时查询", "按住 V 借左屏、松手归还　按住 Y 读回视线内身份，松开确认"],
	["训练故障", "F5 推进故障　 F6 右臂故障　 F7 修复　 F9 切移动靶数据链"],
	["观察机位", "F2 顶镜 / 右臂 / 归舱　 F3 机外　 F4 座椅　 F8 快捷操作"],
	["实验与告警", "P 切换随推力调整 / 稳定战斗姿态　 F10 飞行矢量　 B 确认提示"]
]

func _ready() -> void:
	layer = 12
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ColorRect.new()
	shade.color = Color("#091520ee")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	card.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(rows)
	rows.add_theme_constant_override("separation", 8)
	title = line_label("FT–01    /    驾驶操作卡",28, Color("#f0d7a0"))
	rows.add_child(title)
	for item in lines:
		var row := HBoxContainer.new()
		rows.add_child(row)
		var category := line_label(item[0],16,Color("#90d3c1"))
		category.custom_minimum_size.x = 132
		row.add_child(category)
		row.add_child(line_label(item[1],17,Color("#e1e7df")))
	footer = line_label("H / Esc 收起　·　Q 退出　　先打固定靶，再改指移动靶；可随时注入故障。",17,Color("#e6c385"))
	rows.add_child(footer)
	card.hide()
	tag = line_label("H  操作卡    /    F3  机外观察",15,Color("#cfdfd8"))
	add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tag.position = Vector2(16,9)
	tag.add_theme_constant_override("outline_size",4)
	tag.add_theme_color_override("font_outline_color",Color("#0b1920"))

func line_label(value:String,px:int,tone:Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tone)
	return label

func show_card(open:bool) -> void:
	card.visible = open
	tag.visible = not open
	paused_card = open
