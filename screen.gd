extends CanvasLayer

const DATA = preload("economy.gd").DATA
const Edge = preload("edge.gd")
const NAMES = preload("workshop.gd").NAMES
const PAPER = "f8f8f5"
const MUTE = "c9ced0"
const GOLD = "ffd38c"
const MINT = "8ee6be"
const RED = "ffad96"
const BG = "172023e8"
const LINE = "394548"
var game
var app
var root: Control
var flash: ColorRect
var banner: Label
var hint: Label
var wallet: Label
var toast: Label
var toast_timer: Timer
var quality_label: Label
var contact_label: Label
var angle_label: Label
var balance_label: Label
var inspect_panel: PanelContainer
var readout: Label
var money_label: Label
var charge_meter: ProgressBar
var menu_body: VBoxContainer
var tab := 0
var confirm_reset := false
var scroll: ScrollContainer
var font := SystemFont.new()
var bold := SystemFont.new()
var tabs: HBoxContainer
var menu_panel: PanelContainer

func setup(owner_app):
	app = owner_app
	game = app.game
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans KR","Arial"])
	bold.font_names = font.font_names
	bold.font_weight = 700
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.resized.connect(resize_menu)
	flash = ColorRect.new()
	flash.color = Color.TRANSPARENT
	root.add_child(flash)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast_timer = Timer.new()
	add_child(toast_timer)
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast.hide())
	toast = text(root,"",21,GOLD)
	toast.z_index = 10
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -360
	toast.offset_right = 360
	toast.offset_top = 16
	toast.add_theme_stylebox_override("normal",style(BG,3,14))
	toast.hide()

func notify(message: String):
	toast.text = message
	toast.show()
	toast_timer.start(2.2)

func clear():
	inspect_panel = null
	charge_meter = null
	menu_panel = null
	tabs = null
	for node in root.get_children():
		if node != toast and node != flash:
			node.hide()
			node.queue_free()
	flash.color = Color.TRANSPARENT

func style(color: String, radius: int, padding: int) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(padding)
	return box

func text(parent: Control, words: String, size := 18, color := PAPER) -> Label:
	var label = Label.new()
	parent.add_child(label)
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",bold if size >= 21 else font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	return label

func stack(parent: Control, horizontal := false, gap := 10) -> BoxContainer:
	var container = HBoxContainer.new() if horizontal else VBoxContainer.new()
	parent.add_child(container)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_theme_constant_override("separation",gap)
	return container

func panel(parent: Control, color := BG, padding := 20) -> PanelContainer:
	var block = PanelContainer.new()
	parent.add_child(block)
	block.add_theme_stylebox_override("panel",style(color,3,padding))
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return block

func place(block: Control, anchor: Vector2, offset: Vector2, size: Vector2):
	block.anchor_left = anchor.x
	block.anchor_right = anchor.x
	block.anchor_top = anchor.y
	block.anchor_bottom = anchor.y
	block.offset_left = offset.x
	block.offset_right = offset.x+size.x
	block.offset_top = offset.y
	block.offset_bottom = offset.y+size.y

func button(parent: Control, words: String, call: Callable, enabled := true, primary := false) -> Button:
	var b = Button.new()
	parent.add_child(b)
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_stylebox_override("normal",style("efbc6d" if primary else LINE,3,10))
	b.add_theme_stylebox_override("pressed",style("657878",3,10))
	b.add_theme_stylebox_override("hover",style("ffdc99" if primary else "566a6d",3,10))
	b.add_theme_stylebox_override("disabled",style("283335",3,10))
	b.add_theme_color_override("font_disabled_color",Color("a5b3b3"))
	if primary:
		for key in ["font_color","font_hover_color","font_pressed_color"]:
			b.add_theme_color_override(key,Color("24211b"))
	b.pressed.connect(call)
	return b

func spacer(parent: Control):
	var space = Control.new()
	parent.add_child(space)
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func balance() -> String:
	return "%d G   ·   경험치 %d   ·   %d P" % [game.state.cash,game.state.xp,game.points()]

func walk():
	clear()
	var left = panel(root,BG,14)
	place(left,Vector2.ZERO,Vector2(22,22),Vector2(0,0))
	var info = stack(left,false,4)
	var k = game.active()
	if k:
		var name = game.spec(k).name + ("   /   의뢰" if k.job >= 0 else "   /   소장")
		text(info,name,21)
		var status = "파손" if k.broken else "절삭력  %.1f   ·   품질  %d" % [game.cutting_power(k),k.sharp]
		text(info,status,18,RED if k.broken else MUTE)
	else:
		text(info,"빈손   ·   I  보관함",21)
	var right = panel(root,BG,14)
	place(right,Vector2.RIGHT,Vector2(-405,22),Vector2(383,0))
	wallet = text(right,balance(),19,GOLD)
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center = panel(root,"182221ac",3)
	place(center,Vector2(0.5,0.5),Vector2(-5,-5),Vector2(10,10))
	var dot = ColorRect.new()
	center.add_child(dot)
	dot.color = Color(PAPER)
	var bottom = panel(root,BG,13)
	place(bottom,Vector2(0.5,1),Vector2(-430,-110),Vector2(860,0))
	var column = stack(bottom,false,5)
	banner = text(column,"",22,GOLD)
	hint = text(column,"WASD  이동    E  사용    F  집기    좌클릭  휘두르기    우클릭  던지기    Tab  기술    I  보관함",18,MUTE)
	for label in [banner,hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gauge = panel(root,BG,10)
	place(gauge,Vector2(0.5,1),Vector2(-155,-190),Vector2(310,0))
	charge_meter = ProgressBar.new()
	gauge.add_child(charge_meter)
	charge_meter.max_value = 1.0
	charge_meter.show_percentage = false
	charge_meter.custom_minimum_size = Vector2(0,12)
	charge_meter.add_theme_stylebox_override("background",style(LINE,1,0))
	charge_meter.add_theme_stylebox_override("fill",style(GOLD,1,0))
	gauge.hide()
	prompt(app.target)

func show_charge(power: float):
	charge_meter.get_parent().show()
	charge_meter.value = power
	banner.text = "손을 떼면 놓기" if power < app.DROP_TIME else "던지기   %d%%" % int(power*100)
	if power >= 1.0:
		banner.text = "최대 강도   ·   손을 떼면 꽂힙니다" if not app.carried else "최대 강도   ·   손을 떼면 던집니다"

func prompt(id: int):
	if app.charge >= 0:
		return
	if app.carried:
		banner.text = "F  놓기    휠  거리    R + 마우스  회전    우클릭  던지기"
		if app.carried == app.parcel:
			banner.text = "E  열기    "+banner.text
	elif app.focus_item and app.focus_item.has_meta("stone_id"):
		var stone = DATA.stones[app.focus_item.get_meta("stone_id")]
		banner.text = "%s    E  연마    F  옮기기" % stone.name if app.held else stone.name+"    F  옮기기"
	elif app.focus_item and app.focus_item.has_meta("piece"):
		var item = DATA.materials[app.focus_item.get_meta("piece").kind]
		banner.text = "%s   ·   기준 %d     F  옮기기     좌클릭  자르기" % [item.name,item.need] if app.held else item.name+"   ·   F  옮기기"
	elif app.parcel and app.focus_item == app.parcel:
		banner.text = "E    택배 열기   ·   상품 %d개    F  옮기기" % game.state.orders.size()
	elif app.focus_item and app.focus_item.has_meta("label"):
		banner.text = app.focus_item.get_meta("label")+"   ·   F  집기"
	elif app.focus_item and app.focus_item.has_meta("knife"):
		banner.text = "E    칼 줍기"
	elif id == 3:
		banner.text = "E    %s 손님과 대화" % DATA.jobs[game.visitor_job()].client
	elif id >= 0:
		banner.text = "E    %s" % NAMES[id]
		if id == 0 and game.state.intro and app.held:
			banner.text += "   ·   첫 연마 시작"
	elif app.parcel and app.parcel.visible:
		banner.text = "문 앞 마당에 택배가 도착했습니다"
	elif not app.held and game.job_index() < 0:
		banner.text = "I  보관함에서 칼을 꺼내거나 손님에게 의뢰를 받으세요"
	elif game.state.intro:
		banner.text = "앞쪽 작업대로 다가가 E를 눌러 채소칼을 연마하세요"
	elif game.job_index() >= 0:
		var job = game.state.knives[game.job_index()]
		banner.text = "목표 %d 달성   ·   손님에게 반환하세요" % DATA.jobs[job.job].target if game.reward(job) else "의뢰품을 들고 연마 작업대에서 E를 누르세요"
	elif game.state.completed == 0:
		banner.text = "문으로 들어온 손님에게 다가가 E를 눌러 의뢰를 받으세요"
	elif game.points() > 0:
		banner.text = "Tab   기술 트리에서 %d P를 사용할 수 있습니다" % game.points()
	else:
		banner.text = "E   시설 이용    ·    F   재료 옮기기    ·    문 앞 마당으로 나가기"

func stat(parent: Control, title: String, amount: String, color := PAPER, size := 19):
	var row = stack(parent,true,6)
	text(row,title,18,MUTE)
	spacer(row)
	text(row,amount,size,color)

func rule(parent: Control):
	var line = ColorRect.new()
	parent.add_child(line)
	line.color = Color("576163")
	line.custom_minimum_size = Vector2(0,1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE

func focus():
	clear()
	var k = game.active()
	var n = game.spec(k)
	var block = panel(root,BG,14)
	place(block,Vector2.ZERO,Vector2(22,22),Vector2(290,0))
	var info = stack(block,false,5)
	text(info,n.name,25)
	quality_label = text(info,"",22,MINT)
	money_label = text(info,"",18,GOLD)
	var right = panel(root,BG,14)
	place(right,Vector2.RIGHT,Vector2(-323,22),Vector2(301,0))
	var gauge = stack(right,false,5)
	var stone = DATA.stones[app.grinding_stone.get_meta("stone_id")]
	text(gauge,stone.name+"   ·   한계 %d" % stone.limit,19)
	angle_label = text(gauge,"",23,MINT)
	contact_label = text(gauge,"",18)
	inspect_panel = panel(root,BG,14)
	place(inspect_panel,Vector2.ZERO,Vector2(22,190),Vector2(360,0))
	var inspection = stack(inspect_panel,false,7)
	text(inspection,"날 검사   ·   손잡이 → 끝",21,GOLD)
	readout = text(inspection,"",18)
	balance_label = text(inspection,"",17,MUTE)
	inspect_panel.hide()
	var bottom = panel(root,BG,12)
	place(bottom,Vector2(0.5,1),Vector2(-440,-109),Vector2(880,0))
	var bar = stack(bottom,false,4)
	banner = text(bar,"",20,PAPER)
	hint = text(bar,"휠  각도    우클릭 + 이동  자세    F  뒤집기    Q  검사    R  정렬    Esc  종료",18,MUTE)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	update_work()

func inspect(on: bool):
	inspect_panel.visible = on

func update_work():
	var k = game.active()
	var info = Edge.evaluate(k.zones)
	var stone = DATA.stones[app.grinding_stone.get_meta("stone_id")]
	var tolerance = game.tolerance(stone)
	var error = absf(app.actual_angle-Edge.ANGLE)
	var safe = error <= tolerance
	var covered = app.coverage.filter(func(v): return v>0).size()
	quality_label.text = "품질  %.1f / %d" % [info.quality,game.spec(k).max]
	if k.job >= 0:
		var job = DATA.jobs[k.job]
		money_label.text = "%s   ·   목표 %d   ·   %d G" % [job.client,job.target,game.reward(k)]
	else:
		money_label.text = "판매가   %d G" % game.value(k)
	angle_label.text = "%.1f°   /   18° ± %.1f°" % [app.actual_angle,tolerance]
	angle_label.add_theme_color_override("font_color",Color(MINT if safe else RED))
	contact_label.text = "%s면   ·   접촉 %d / %d" % ["앞" if app.side == 0 else "뒷",covered,Edge.ZONES]
	if not app.down:
		banner.text = "왼쪽 버튼을 누른 채 숫돌 위로 칼을 움직이세요"
	elif covered == 0:
		banner.text = "숫돌 밖   ·   칼을 가운데로 옮기세요"
	elif not safe:
		banner.text = "각도 이탈   ·   휠로 각도를 맞추세요. 이대로 움직이면 날이 손상됩니다."
	else:
		banner.text = "접촉 중   ·   칼을 움직여 날 전체를 고르게 다듬으세요"
	banner.add_theme_color_override("font_color",Color(RED if app.down and not safe else PAPER))
	if app.inspecting:
		var lines = []
		for i in 2:
			var amounts = PackedStringArray()
			for value in k.zones[i]:
				amounts.append("%d" % roundi(value))
			lines.append(("앞" if i == 0 else "뒤")+"   "+ "  ".join(amounts))
		readout.text = "\n".join(lines)
		balance_label.text = "구역 편차 %.1f   ·   양면 차이 %.1f" % [info.uneven,info.balance]
		if game.effect("guide"):
			var indices = PackedStringArray()
			for i in Edge.ZONES:
				if app.coverage[i] > 0:
					indices.append(str(i+1))
			balance_label.text += "\n접촉 구역   "+(" ".join(indices) if not indices.is_empty() else "없음")
			if k.job >= 0:
				balance_label.text += "\n손님 평가 %.1f   ·   만족도 %d%%" % [game.assessment(k,k.job).score,game.assessment(k,k.job).satisfaction]

func menu(id: int):
	clear()
	confirm_reset = false
	tab = 0
	var shade = ColorRect.new()
	root.add_child(shade)
	shade.color = Color("081b20a3")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_panel = panel(root,"1c2528fb",26)
	resize_menu()
	var column = stack(menu_panel,false,12)
	var head = stack(column,true,18)
	var title = "설정" if id == -1 else ("숫돌 교체" if id == 7 else ("기술 트리" if id == 8 else NAMES[id]))
	text(head,title,30)
	spacer(head)
	wallet = text(head,balance(),18,GOLD)
	if app.resume_work:
		button(head,"작업대로 돌아가기",app.focus,true,true)
	else:
		button(head,"닫기   Esc",app.leave)
	rule(column)
	if id == 1:
		tabs = stack(column,true,6)
		var names = ["칼","숫돌","절삭 재료"]
		for i in names.size():
			button(tabs,names[i],change_tab.bind(i))
		highlight_tab()
	scroll = ScrollContainer.new()
	column.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_body = stack(scroll,false,3)
	menu_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh()

func resize_menu():
	if not menu_panel:
		return
	var width = minf(root.size.x-80,1100)
	var height = minf(root.size.y-80,850)
	place(menu_panel,Vector2(0.5,0.5),Vector2(-width/2,-height/2),Vector2(width,height))

func highlight_tab():
	for i in tabs.get_child_count():
		var current = tabs.get_child(i)
		current.add_theme_stylebox_override("normal",style("efbc6d" if tab == i else LINE,3,10))
		current.add_theme_color_override("font_color",Color("24211b" if tab == i else PAPER))

func change_tab(id: int):
	tab = id
	highlight_tab()
	scroll.scroll_vertical = 0
	refresh()

func refresh():
	for node in menu_body.get_children():
		menu_body.remove_child(node)
		node.queue_free()
	wallet.text = balance()
	match app.station_id:
		-1:
			settings()
		0,2:
			inventory()
		1:
			shop(["knives","stones","materials"][tab])
		3:
			jobs()
		4:
			sale()
		7:
			shop("stones")
		8:
			skills()

func row(title: String, desc: String, chosen := false) -> Control:
	rule(menu_body)
	var line = stack(panel(menu_body,"35423d" if chosen else "1c252800",10),true,12)
	var labels = stack(line,false,4)
	text(labels,title,21,GOLD if chosen else PAPER)
	text(labels,desc,18,MUTE)
	spacer(line)
	return line

func shop(group: String):
	var heading = {"knives":"주문한 상품은 문 앞에 도착합니다. 마당에서 택배를 열고 I로 칼을 꺼내세요.",
		"stones":"숫돌은 컴퓨터에서 주문하고 마당의 택배를 열어 수령하세요.",
		"materials":"재료를 주문하면 택배 수령 후 공방과 마당에 놓입니다. F로 옮겨 직접 잘라보세요."}[group]
	text(menu_body,heading,19,GOLD)
	for i in DATA[group].size():
		var item = DATA[group][i]
		if item.get("job_only",false):
			continue
		var desc = ""
		var chosen = false
		match group:
			"knives":
				desc = "%s   ·   최대 품질 %d   ·   절삭력 ×%.2f   ·   난이도 %d   ·   최대 가치 %d G" % [item.metal,item.max,item.get("power",1.0),item.difficulty,item.top]
			"stones":
				chosen = i == game.state.stone
				desc = "가공 속도 %d   ·   허용 각도 ±%.1f°   ·   한계 %d   ·   손상 %d" % [item.rate,game.tolerance(item),item.limit,item.loss]
			"materials":
				desc = "보유 %d개   ·   절단 기준 %d   ·   품질 −%d" % [game.state.materials[i],item.need,item.wear]
		var line = row(item.name,desc,chosen)
		if chosen:
			text(line,"선택 중",19,MINT)
			if group == "stones":
				button(line,"작업대에 놓기",change_stone.bind(i))
		elif group == "stones" and i in game.state.stones:
			button(line,"작업대에 놓기",change_stone.bind(i))
		elif group == "stones" and game.ordered(group,i):
			text(line,"배송 완료",18,MINT)
		elif game.state.xp < item.get("unlock",0):
			text(line,"경험치 %d 필요" % item.unlock,18,MUTE)
		elif app.station_id == 1:
			button(line,"%d G  주문" % item.price,buy.bind(group,i),game.state.cash >= item.price)
		else:
			text(line,"컴퓨터에서 주문",18,MUTE)

func buy(group: String,id: int):
	if game.buy(group,id):
		app.deliver()
		app.save()
		app.play("cash")
		notify("문 앞에 도착   ·   "+DATA[group][id].name)
		refresh()

func change_stone(id: int):
	app.mount_stone(id)
	app.save()
	refresh()

func knife_desc(k: Dictionary) -> String:
	var n = game.spec(k)
	var name = "파손" if k.broken else ("가치 %d G" % game.value(k) if k.job < 0 else "목표 %d   ·   보수 %d G" % [DATA.jobs[k.job].target,game.reward(k)])
	return "%s   ·   품질 %d / %d   ·   %s   ·   양면 차이 %.1f" % [n.metal,k.sharp,n.max,name,Edge.evaluate(k.zones).balance]

func inventory():
	text(menu_body,"칼을 꺼내 들고 숫돌을 바라보며 E를 누르세요. 놓은 칼은 직접 줍거나 회수할 수 있습니다.",19,GOLD)
	for i in game.state.knives.size():
		var k = game.state.knives[i]
		var name = game.spec(k).name + ("   ·   "+DATA.jobs[k.job].client if k.job >= 0 else "   ·   소장")
		var line = row(name,knife_desc(k),i == game.state.active)
		if k.has("place"):
			text(line,"마당에 놓임" if k.place[2]<-5 else "공방에 놓임",18,MUTE)
			button(line,"회수",app.recover_knife.bind(i))
		elif k.broken:
			if k.job < 0:
				button(line,"정리",settle.bind(i))
			else:
				text(line,"손님에게 반환",18,RED)
		elif i == game.state.active:
			button(line,"보관",select_knife.bind(-1))
		else:
			button(line,"손에 들기",select_knife.bind(i),true,true)
	if game.state.knives.is_empty():
		text(menu_body,"보관함이 비어 있습니다. 손님에게 의뢰를 받거나 컴퓨터에서 주문하세요.",20,MUTE)
	if app.parcel and app.parcel.visible:
		text(menu_body,"택배   ·   상품 %d개" % game.state.orders.size(),20,GOLD)
	button(menu_body,"물체 위치 복구   ·   숫돌, 가구, 재료, 택배",app.recover_objects)
	button(menu_body,"숫돌 관리",app.open_menu.bind(7))

func select_knife(i: int):
	game.state.active = i
	app.update_hand()
	app.save()
	app.leave()

func sale():
	text(menu_body,"개인 칼을 현재 가치에 판매합니다   ·   판매하면 보관함에서 사라집니다",19,GOLD)
	var count = 0
	for i in game.state.knives.size():
		var k = game.state.knives[i]
		if k.job >= 0 or k.has("place"):
			continue
		count += 1
		var line = row(game.spec(k).name,knife_desc(k),i == game.state.active)
		if k.broken:
			button(line,"파손 정리",settle.bind(i))
		else:
			button(line,"손에 들기",select_knife.bind(i),i != game.state.active)
			button(line,"%d G  판매" % game.value(k),settle.bind(i),true,true)
	if not count:
		text(menu_body,"판매할 개인 칼이 없습니다",19,MUTE)

func settle(index: int):
	var k = game.state.knives[index]
	var job = k.job >= 0
	var cash = game.settle(index)
	app.update_hand()
	if job:
		app.send_visitor()
	app.save()
	if cash:
		app.play("cash")
		notify(("의뢰 완료" if job else "판매 완료") + "    +%d G" % cash)
	else:
		notify("의뢰 실패  ·  보수 0 G" if job else "파손된 칼을 정리했습니다")
	if job:
		app.leave()
	else:
		refresh()

func jobs():
	var id = game.visitor_job()
	var job = DATA.jobs[id]
	var kind = DATA.knives[job.knife]
	var index = game.job_index()
	text(menu_body,job.client+" 손님",26,GOLD)
	text(menu_body,job.request,20,MUTE)
	text(menu_body,"안목 %s   ·   허용 편차 %d   ·   기본 보수 %d G" % ["높음" if job.eyes>0.6 else ("보통" if job.eyes>0 else "전체 품질 중심"),job.tolerance,job.pay],18,GOLD)
	text(menu_body,"“%s의 날을 %d까지 갈아 주세요.”" % [kind.name,job.target],22)
	if index < 0:
		var line = row(kind.name,"%s   ·   품질 %d → %d   ·   기본 보수 %d G" % [kind.metal,job.start,job.target,job.pay])
		button(line,"의뢰품 받기",accept.bind(id),true,true)
		text(menu_body,"받은 칼을 들고 작업대로 가세요. 현재 들고 있는 칼은 보관함에 들어갑니다.",19,MUTE)
		button(menu_body,"다음 손님 맞이하기",decline)
	else:
		var k = game.state.knives[index]
		var line = row(kind.name,knife_desc(k),true)
		var grade = game.assessment(k,id)
		text(menu_body,"평가 %.1f / %d   ·   만족도 %d%%   ·   불균일 감점 %.1f" % [grade.score,job.target,grade.satisfaction,grade.penalty],20,MINT if grade.accepted else RED)
		if k.has("place"):
			text(line,"놓아둔 의뢰품을 먼저 주워 주세요",18,RED)
		elif game.reward(k)>0:
			button(line,"반환   +%d G" % game.reward(k),settle.bind(index),true,true)
		else:
			if not k.broken:
				button(line,"손에 들기",select_knife.bind(index),true,true)
			button(line,"실패 처리   ·   0 G",settle.bind(index))
		text(menu_body,"목표를 넘기면 추가 보수를 받을 수 있습니다.",19,MUTE)

func decline():
	game.next_visitor()
	app.send_visitor()
	app.save()
	app.leave()

func accept(id: int):
	if game.accept(id):
		app.handover()
		app.update_hand()
		app.save()
		app.leave()
		notify("의뢰품 수령   ·   연마 작업대로 이동하세요")

func skills():
	text(menu_body,"경험치 %d마다 1 P 획득   ·   먼저 왼쪽 기술을 배워 다음 단계를 여세요." % game.RULES.xp_step,19,GOLD)
	for i in range(0,DATA.skills.size(),2):
		rule(menu_body)
		var path = stack(menu_body,true,18)
		skill_node(path,i)
		var arrow = text(path,"→",24,MINT if i in game.state.skills else MUTE)
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		skill_node(path,i+1)

func skill_node(parent: Control, id: int):
	var skill = DATA.skills[id]
	var known = id in game.state.skills
	var required = skill.needs >= 0 and skill.needs not in game.state.skills
	var column = stack(panel(parent,"35423d" if known else "1c252800",14),false,7)
	column.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text(column,skill.name,22,GOLD if known else PAPER)
	text(column,skill.desc,18,MUTE)
	if known:
		text(column,"습득 완료",19,MINT)
	elif required:
		text(column,DATA.skills[skill.needs].name+" 필요",18,MUTE)
	else:
		var learn_button = button(column,"%d P  습득" % skill.cost,learn.bind(id),game.points()>=skill.cost,true)
		learn_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func learn(id: int):
	if game.learn(id):
		app.save()
		refresh()

func settings():
	var volume = row("효과음","연마, 절삭 및 거래 소리")
	var slider = HSlider.new()
	volume.add_child(slider)
	slider.custom_minimum_size = Vector2(250,40)
	slider.max_value = 1
	slider.step = 0.05
	slider.value = game.state.volume
	slider.value_changed.connect(adjust.bind("volume"))
	var sensitivity = row("마우스 감도","공방에서 시점을 움직이는 속도")
	var speed = HSlider.new()
	sensitivity.add_child(speed)
	speed.custom_minimum_size = Vector2(250,40)
	speed.min_value = 0.3
	speed.max_value = 2.5
	speed.step = 0.1
	speed.value = game.state.sensitivity
	speed.value_changed.connect(adjust.bind("sensitivity"))
	var graphics = row("그래픽","그림자 및 가장자리 부드럽게 처리")
	button(graphics,"높음" if game.state.shadows else "낮음",toggle_quality)
	var screen = row("화면","전체 화면과 창 모드 전환")
	button(screen,"화면 전환",toggle_screen)
	var reset = row("저장 초기화","모든 보유품과 진행 기록을 삭제합니다" if confirm_reset else "새 게임으로 시작")
	if confirm_reset:
		button(reset,"취소",confirm.bind(false))
		button(reset,"삭제하고 다시 시작",app.reset_game)
	else:
		button(reset,"초기화",confirm.bind(true))
	button(menu_body,"저장 후 종료",app.close_game)

func adjust(value: float,key: String):
	game.state[key] = value
	app.save()

func toggle_quality():
	game.state.shadows = not game.state.shadows
	app.apply_settings()
	app.save()
	refresh()

func toggle_screen():
	var fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)

func confirm(on: bool):
	confirm_reset = on
	refresh()
