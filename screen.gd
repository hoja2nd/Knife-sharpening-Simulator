extends CanvasLayer

const DATA = preload("economy.gd").DATA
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
var controls := []
var work_button: Button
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
	controls.clear()
	work_button = null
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
		var status = "파손" if k.broken else "절삭력  %.1f   ·   날카로움  %d" % [game.cutting_power(k),k.sharp]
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
	hint = text(column,"WASD  이동    좌클릭  휘두르기    우클릭  놓기 / 길게  던지기    Tab  기술    I  보관함",18,MUTE)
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
		banner.text = "최대 강도   ·   손을 떼면 꽂힙니다"

func prompt(id: int):
	if app.charge >= 0:
		return
	if app.carried_piece:
		banner.text = "F    물체 내려놓기"
	elif app.focus_item in app.pieces:
		var item = DATA.materials[app.focus_item.kind]
		banner.text = "%s   ·   기준 %d     F  옮기기     좌클릭  자르기" % [item.name,item.need] if app.held else item.name+"   ·   F  옮기기"
	elif app.focus_item and not app.held:
		banner.text = "E    칼 줍기"
	elif id == 3:
		banner.text = "E    %s 손님과 대화" % DATA.jobs[game.visitor_job()].client
	elif id == 5:
		banner.text = "E    택배 열기   ·   상품 %d개" % game.state.orders.size()
	elif id >= 0:
		banner.text = "E    %s" % NAMES[id]
		if id == 0 and game.state.intro and app.held:
			banner.text += "   ·   첫 연마 시작"
	elif app.parcel.visible:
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
	var left = panel(root,BG,16)
	place(left,Vector2.ZERO,Vector2(22,22),Vector2(303,0))
	left.mouse_filter = Control.MOUSE_FILTER_STOP
	var col = stack(left,false,8)
	text(col,n.name,27)
	text(col,"%s   ·   난이도 %d" % [n.metal,n.difficulty],18,MUTE)
	rule(col)
	stat(col,"날카로움","%d / %d" % [k.sharp,n.max],PAPER,22)
	var meter = ProgressBar.new()
	col.add_child(meter)
	meter.custom_minimum_size = Vector2(0,12)
	meter.max_value = n.max
	meter.value = k.sharp
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background",style(LINE,1,0))
	meter.add_theme_stylebox_override("fill",style(MINT,1,0))
	if k.job >= 0:
		var job = DATA.jobs[k.job]
		stat(col,job.client,"목표 %d" % job.target,GOLD)
		stat(col,"반환 보수","%d G" % game.reward(k),GOLD,22)
	else:
		stat(col,"현재 가치","%d G" % game.value(k),GOLD,23)
		stat(col,"구매가","%d G" % n.price,MUTE)
	rule(col)
	stat(col,"총 연마","%d회" % k.strokes)
	if k.chain >= 2:
		stat(col,"연속 성공","%d회" % k.chain,MINT)
	var right = panel(root,BG,16)
	place(right,Vector2.RIGHT,Vector2(-336,22),Vector2(314,0))
	right.mouse_filter = Control.MOUSE_FILTER_STOP
	var info = stack(right,false,8)
	work_info(info,k,n)
	var bottom = panel(root,BG,12)
	place(bottom,Vector2(0.5,1),Vector2(-312,-119),Vector2(624,0))
	bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	var bar = stack(bottom,false,6)
	var row = stack(bar,true,8)
	var active = game.prediction(k).ready
	work_button = button(row,"한 번 더 연마  ·  Space",app.request_action,active,true)
	work_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	work_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(row,"중단  ·  Esc",app.leave)
	banner = text(bar,"",19,PAPER)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if app.result:
		banner.text = app.result + "    " + app.detail
		banner.add_theme_color_override("font_color",Color(RED if app.result in ["삐끗","칼 파손","미절단"] else MINT))
	elif active:
		banner.text = "칼을 클릭하거나 Space를 눌러 연마하세요"
	else:
		banner.text = "여기까지 연마한 칼을 판매하거나 보관할 수 있습니다"
	if app.action:
		busy(true)

func work_info(info: Control, k: Dictionary, n: Dictionary):
	var stone = DATA.stones[game.state.stone]
	var p = game.prediction(k)
	text(info,stone.name,22)
	var p_limit = "한계 %d" % p.limit
	if p.limit == n.max:
		p_limit += "   ·   최대치까지 가능"
	text(info,p_limit,18,MUTE)
	rule(info)
	if p.ready:
		stat(info,"성공률","%d%%" % p.chance,MINT,28)
		var now = game.payout(k)
		var up = game.payout(k,k.sharp+p.gain)-now
		var down = game.payout(k,k.sharp-p.loss)-now
		stat(info,"성공","+%d   /   %+d G" % [p.gain,up],MINT,20)
		stat(info,"실패","−%d   /   %+d G" % [p.loss,down],RED,20)
		stat(info,"파손 위험","%.2f%%" % p.break_chance,RED,21)
		stat(info,"연속 실패","%d회" % k.failures)
		stat(info,"실패 시 파손","%.1f%%" % p.risk,MUTE)
		if p.bonus != 0 or stone.bonus != 0:
			text(info,"숫돌 %+d%%p  ·  기술 %+d%%p" % [stone.bonus,p.bonus],17,MUTE)
	else:
		var reason = "칼 파손" if k.broken else ("최대 날카로움" if k.sharp >= n.max else "더 높은 한계의 숫돌 필요")
		text(info,reason,20,RED)
	rule(info)
	var actions = stack(info,true,6)
	var choose = button(actions,"숫돌 교체",func(): app.open_menu(7),not k.broken)
	choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.append(choose)
	var select = button(actions,"칼 선택",func(): app.open_menu(2))
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.append(select)
	if k.job >= 0:
		var label = "손님에게 반환하러 가기   ·   %d G" % game.reward(k) if game.reward(k)>0 else "공방으로 돌아가기"
		controls.append(button(info,label,app.leave,true,game.reward(k)>0))
	else:
		controls.append(button(info,"파손 정리" if k.broken else "판매대 열기",func(): app.open_menu(4)))

func busy(on: bool):
	for control in controls:
		control.disabled = on
	if work_button:
		work_button.disabled = on or not game.prediction(game.active()).ready
		if not on and game.active().broken:
			controls[0].disabled = true
		work_button.text = "결과 확인 중" if on else "한 번 더 연마  ·  Space"
		if app.action == "stroke":
			work_button.text = "연마 중"
			banner.text = "숫돌 위로 칼날을 움직이는 중"
			banner.add_theme_color_override("font_color",Color(PAPER))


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
	if id == 7 or app.resume_work:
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
				desc = "%s   ·   최대 날카로움 %d   ·   절삭력 ×%.2f   ·   난이도 %d   ·   최대 가치 %d G" % [item.metal,item.max,item.get("power",1.0),item.difficulty,item.top]
			"stones":
				chosen = i == game.state.stone
				desc = "상승 +%d   ·   성공률 %+d%%p   ·   한계 %d   ·   손실 −%d   ·   파손 ×%.2f" % [item.gain,item.bonus,item.limit,item.loss,item.stress]
			"materials":
				desc = "보유 %d개   ·   절단 기준 %d   ·   날카로움 −%d" % [game.state.materials[i],item.need,item.wear]
		var line = row(item.name,desc,chosen)
		if chosen:
			text(line,"사용 중",19,MINT)
		elif group == "stones" and i in game.state.stones:
			button(line,"교체",change_stone.bind(i))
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
		app.parcel.show()
		app.save()
		app.play("cash")
		notify("문 앞에 도착   ·   "+DATA[group][id].name)
		refresh()

func change_stone(id: int):
	game.state.stone = id
	app.save()
	if app.station_id == 7:
		app.focus()
	else:
		refresh()

func knife_desc(k: Dictionary) -> String:
	var n = game.spec(k)
	var name = "파손" if k.broken else ("가치 %d G" % game.value(k) if k.job < 0 else "목표 %d   ·   보수 %d G" % [DATA.jobs[k.job].target,game.reward(k)])
	return "%s   ·   날카로움 %d / %d   ·   %s   ·   연마 %d회" % [n.metal,k.sharp,n.max,name,k.strokes]

func inventory():
	text(menu_body,"칼을 꺼내 들고 작업대에서 E를 누르세요. 떨어뜨린 칼은 직접 주울 수 있습니다.",19,GOLD)
	for i in game.state.knives.size():
		var k = game.state.knives[i]
		var name = game.spec(k).name + ("   ·   "+DATA.jobs[k.job].client if k.job >= 0 else "   ·   소장")
		var line = row(name,knife_desc(k),i == game.state.active)
		if k.has("place"):
			text(line,"마당에 놓임" if k.place[2]<-5 else "공방에 놓임",18,MUTE)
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
	if app.parcel.visible:
		text(menu_body,"문 앞 택배   ·   상품 %d개" % game.state.orders.size(),20,GOLD)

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
	text(menu_body,"“%s의 날을 %d까지 갈아 주세요.”" % [kind.name,job.target],22)
	if index < 0:
		var line = row(kind.name,"%s   ·   날카로움 %d → %d   ·   기본 보수 %d G" % [kind.metal,job.start,job.target,job.pay])
		button(line,"의뢰품 받기",accept.bind(id),true,true)
		text(menu_body,"받은 칼을 들고 작업대로 가세요. 현재 들고 있는 칼은 보관함에 들어갑니다.",19,MUTE)
		button(menu_body,"다음 손님 맞이하기",decline)
	else:
		var k = game.state.knives[index]
		var line = row(kind.name,knife_desc(k),true)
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
		app.client_item.hide()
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
