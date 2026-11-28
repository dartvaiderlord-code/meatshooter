class_name GameInterface extends Control

signal play(mode: String, address: String, bots: int, first: int, second: int, map_path: String)
signal leave
signal resume_game
const TITLE = preload("res://assets/type/OpenSans-CondBold.ttf")
const FONT = preload("res://assets/type/OpenSans-Semibold.ttf")
const INK := Color("#152427")
const PANEL := Color("#203135")
const PAPER := Color("#f0e9d7")
const MUTED := Color("#a9b6aa")
const ORANGE := Color("#ffae52")
var menu := Control.new()
var overlay := Control.new()
var settings := VBoxContainer.new()
var match_info: Label
var message: Label
var address := LineEdit.new()
var map_select := OptionButton.new()
var bot_select := OptionButton.new()
var first := OptionButton.new()
var second := OptionButton.new()
var picker := FileDialog.new()
var actor: Fighter
var roster := {}
var rules: Deathmatch
var arena_name := ""
var log_lines: Array[String] = []
var log_life := 0.0
var hit_time := 0.0
var hurt_time := 0.0
var live := false
var connecting := false

func style(bg: Color, line := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(1)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 16
	theme = t
	for kind in ["Button","OptionButton","LineEdit"]:
		t.set_stylebox("normal",kind,style(PANEL,Color("#506162")))
		t.set_stylebox("hover",kind,style(Color("#35494a"),ORANGE))
		t.set_stylebox("pressed",kind,style(Color("#455958"),ORANGE))
		t.set_color("font_color",kind,PAPER)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(settings)
	settings.position = Vector2(44,176)
	settings.size.x = 352
	settings.add_theme_constant_override("separation",7)
	caption(settings,"ПОЛИГОН")
	settings.add_child(map_select)
	map_select.add_item("Литейный двор")
	map_select.set_item_metadata(0,"")
	var maps := DirAccess.get_files_at("res://maps") if DirAccess.dir_exists_absolute("res://maps") else PackedStringArray()
	for file in maps:
		if file.get_extension().to_lower() in ["zip","bsp"]:
			add_map(ProjectSettings.globalize_path("res://maps/"+file))
	map_select.add_item("Открыть BSP / ZIP…")
	map_select.item_selected.connect(func(i):
		if map_select.get_item_metadata(i) == null:
			map_select.select(0)
			picker.popup_centered_ratio(0.75))
	add_child(picker)
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.filters = PackedStringArray(["*.zip, *.bsp ; Source map"])
	picker.file_selected.connect(func(path):
		var last := map_select.item_count-1
		map_select.remove_item(last)
		add_map(path)
		map_select.select(last)
		map_select.add_item("Открыть BSP / ZIP…"))
	caption(settings,"СНАРЯЖЕНИЕ")
	var row := HBoxContainer.new()
	settings.add_child(row)
	for field in [first,second]:
		row.add_child(field)
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		for weapon: WeaponSpec in Loadout.CATALOG:
			field.add_item(weapon.title + (" · 2Р" if weapon.hands == 2 else " · 1Р"))
	second.select(1)
	var bots_row := HBoxContainer.new()
	settings.add_child(bots_row)
	var bots_title := caption(bots_row,"БОТЫ")
	bots_title.size_flags_horizontal = SIZE_EXPAND_FILL
	bots_row.add_child(bot_select)
	for n in range(7):
		bot_select.add_item(str(n),n)
	bot_select.select(4)
	var primary := button(settings,"НАЧАТЬ ДЕЗМАТЧ    →",func(): launch("solo"))
	primary.custom_minimum_size.y = 48
	primary.add_theme_stylebox_override("normal",style(ORANGE))
	primary.add_theme_stylebox_override("hover",style(Color("#ffc67f")))
	primary.add_theme_color_override("font_color",INK)
	primary.add_theme_color_override("font_hover_color",INK)
	caption(settings,"ЛОКАЛЬНАЯ СЕТЬ")
	address.placeholder_text = "IP-адрес хоста"
	address.text = "127.0.0.1"
	settings.add_child(address)
	var net_row := HBoxContainer.new()
	settings.add_child(net_row)
	button(net_row,"Создать LAN",func(): launch("host"))
	button(net_row,"Подключиться",func(): launch("join"))
	message = caption(settings,"")
	message.add_theme_color_override("font_color",ORANGE)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 350
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.04,0.08,0.09,0.81)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pause_box := VBoxContainer.new()
	overlay.add_child(pause_box)
	pause_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_box.position -= Vector2(140,65)
	pause_box.custom_minimum_size.x = 280
	caption(pause_box,"МЕНЮ МАТЧА")
	match_info = caption(pause_box,"")
	button(pause_box,"Продолжить",func(): resume_game.emit())
	button(pause_box,"Выйти в главное меню",func(): leave.emit())
	overlay.hide()

func add_map(path: String):
	map_select.add_item(path.get_file().get_basename())
	map_select.set_item_metadata(map_select.item_count-1,path)

func caption(parent: Control, words: String) -> Label:
	var l := Label.new()
	parent.add_child(l)
	l.text = words
	l.add_theme_color_override("font_color",MUTED)
	l.add_theme_font_size_override("font_size",14)
	return l

func button(parent: Control, words: String, callback: Callable) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = words
	b.custom_minimum_size.y = 35
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	return b

func launch(mode: String):
	if not connecting:
		play.emit(mode,address.text.strip_edges(),bot_select.selected,first.selected,second.selected,str(map_select.get_selected_metadata()))

func set_live(value: bool):
	live = value
	connecting = false
	menu.visible = not value
	overlay.hide()
	log_lines.clear()
	hit_time = 0.0
	hurt_time = 0.0
	queue_redraw()

func notice(s: String):
	log_lines.push_front(s)
	log_lines.resize(mini(log_lines.size(),3))
	log_life = 5

func _process(dt: float):
	hit_time = maxf(0,hit_time-dt)
	hurt_time = maxf(0,hurt_time-dt)
	log_life = maxf(0,log_life-dt)
	queue_redraw()

func words(at: Vector2, value: String, px: int, color := PAPER, font: Font = FONT):
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func plate(rect: Rect2):
	draw_rect(rect,Color(0.045,0.10,0.11,0.90))
	draw_rect(Rect2(rect.position,Vector2(3,rect.size.y)),ORANGE)

func _draw():
	if not live:
		draw_rect(Rect2(0,0,436,size.y),INK)
		draw_rect(Rect2(432,0,4,size.y),ORANGE)
		words(Vector2(44,56),"MEATSHOOTER",61,PAPER,TITLE)
		draw_rect(Rect2(47,75,39,5),ORANGE)
		words(Vector2(44,122),"ДЕЗМАТЧ",33,ORANGE,TITLE)
		words(Vector2(45,148),"5 минут   /   до 15 фрагов",16,MUTED)
		var ox := 477.0
		plate(Rect2(ox,size.y-138,374,94))
		words(Vector2(ox+19,size.y-106),"АРЕНА   /   01",14,ORANGE)
		words(Vector2(ox+17,size.y-57),"ЛИТЕЙНЫЙ ДВОР",42,PAPER,TITLE)
		words(Vector2(44,size.y-67),"WASD   движение     Shift   бег     Space   прыжок",14,MUTED)
		words(Vector2(44,size.y-42),"ЛКМ   огонь     R   магазин     1 / 2   оружие",14,MUTED)
		return
	if not is_instance_valid(actor) or rules == null:
		return
	var mid := size/2
	if hurt_time > 0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.65,0.06,0.09,hurt_time*0.5))
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(mid+dir*3,mid+dir*12,INK,4)
		draw_line(mid+dir*4,mid+dir*11,PAPER,2)
		if hit_time > 0:
			var d: Vector2 = dir.rotated(PI/4)
			draw_line(mid+d*9,mid+d*16,ORANGE,3)
	plate(Rect2(mid.x-112,18,224,42))
	var sec := ceili(rules.remaining)
	words(Vector2(mid.x-92,47),"%02d:%02d" % [sec/60,sec%60],24,PAPER,TITLE)
	words(Vector2(mid.x+1,45),"%d / 15  ФРАГИ" % actor.kills,15,ORANGE)
	plate(Rect2(26,size.y-109,277,85))
	words(Vector2(41,size.y-77),"ЗДОРОВЬЕ",13,MUTED)
	words(Vector2(40,size.y-36),str(ceili(actor.wounds.hp)),40,PAPER,TITLE)
	var icon_base := Vector2(183,size.y-99)
	for part in FighterRig.PARTS:
		var p: Vector3 = FighterRig.PARTS[part][0]
		var extent: Vector3 = FighterRig.PARTS[part][1]
		var box_size := Vector2(extent.x,extent.y)*36
		var fraction := float(actor.wounds.integrity[part])/float(Injury.LIMIT[part])
		var col := Color("#803e43") if fraction==0 else ORANGE.lerp(PAPER,fraction)
		draw_rect(Rect2(icon_base+Vector2(p.x,1.95-p.y)*36-box_size/2,box_size-Vector2.ONE),col)
	var pairs := [["head","torso"],["arm_l","arm_r"],["leg_l","leg_r"]]
	for row in pairs.size():
		var base := Vector2(218,size.y-87+row*19)
		words(base+Vector2(0,8),["Г / Т","РУКИ","НОГИ"][row],10,MUTED)
		for col in 2:
			var key: String = pairs[row][col]
			var fraction := float(actor.wounds.integrity[key])/float(Injury.LIMIT[key])
			var at := base+Vector2(34+col*20,2)
			draw_rect(Rect2(at,Vector2(16,5)),Color("#59464a"))
			draw_rect(Rect2(at,Vector2(16*fraction,5)),ORANGE if fraction<1 else MUTED)
	if actor.wounds.speed(true) < 5:
		words(Vector2(31,size.y-120),"Бег недоступен",16,ORANGE)
	var gun := actor.kit.weapon()
	plate(Rect2(size.x-290,size.y-109,264,85))
	words(Vector2(size.x-274,size.y-78),gun.title.to_upper() if gun else "ОРУЖИЕ НЕДОСТУПНО",17,MUTED)
	if gun:
		var ammo := "%02d  /  %02d" % [actor.kit.rounds[actor.kit.active],gun.magazine]
		words(Vector2(size.x-274,size.y-38),"ПЕРЕЗАРЯДКА" if actor.kit.reloading>0 else ammo,30,PAPER,TITLE)
	if log_life > 0:
		for i in log_lines.size():
			words(Vector2(30,48+i*25),log_lines[i],16,PAPER)
	if rules.winner != "" or Input.is_key_pressed(KEY_TAB):
		draw_board(mid)
	elif actor.wounds.hp <= 0:
		plate(Rect2(mid-Vector2(175,83),Vector2(350,50)))
		words(mid+Vector2(-155,-50),"Возрождение через %.1f с" % maxf(0,actor.spawn_delay),21)

func draw_board(mid: Vector2):
	var list := roster.values()
	list.sort_custom(func(a,b): return a.kills>b.kills)
	var top := Vector2(mid.x-240,maxf(70,mid.y-230))
	plate(Rect2(top,Vector2(480,100+28*list.size())))
	words(top+Vector2(22,40),"ТАБЛИЦА МАТЧА" if rules.winner=="" else "Итог · "+rules.winner,27,ORANGE,TITLE)
	words(top+Vector2(22,73),"ИГРОК                              ФРАГИ       СМЕРТИ",14,MUTED)
	for i in list.size():
		var at := top+Vector2(22,103+i*28)
		words(at,list[i].callsign,17)
		words(at+Vector2(210,0),str(list[i].kills),17)
		words(at+Vector2(300,0),str(list[i].deaths),17)
