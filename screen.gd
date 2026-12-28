extends CanvasLayer

const DATA = preload("economy.gd").DATA
const NAMES = preload("workshop.gd").NAMES
const PAPER = "f8f2e5"
const MUTE = "b3c6c2"
const GOLD = "f1c478"
const MINT = "71e2b9"
const RED = "ff9579"
const BG = "10272bea"
const LINE = "355056"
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
var menu_body: VBoxContainer
var tab := 0
var confirm_reset := false
var scroll: ScrollContainer
var font := SystemFont.new()

func setup(owner_app):
	app = owner_app
	game = app.game
	font.font_names = PackedStringArray(["Malgun Gothic","Noto Sans KR","Arial"])
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	toast.offset_top = 100
	toast.add_theme_stylebox_override("normal",style(BG,12,14))
	toast.hide()

func notify(message: String):
	toast.text = message
	toast.show()
	toast_timer.start(2.2)

func clear():
	controls.clear()
	work_button = null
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
	label.add_theme_font_override("font",font)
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
	block.add_theme_stylebox_override("panel",style(color,14,padding))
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
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",style("e6ba70" if primary else LINE,8,12))
	b.add_theme_stylebox_override("pressed",style("528a80",8,12))
	b.add_theme_stylebox_override("hover",style("ffdc99" if primary else "497275",8,12))
	b.add_theme_stylebox_override("disabled",style("243a3d",8,12))
	b.add_theme_color_override("font_disabled_color",Color("91a5a4"))
	if primary:
		for key in ["font_color","font_hover_color","font_pressed_color"]:
			b.add_theme_color_override(key,Color("1d3230"))
	b.pressed.connect(call)
	return b

func spacer(parent: Control):
	var space = Control.new()
	parent.add_child(space)
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func balance() -> String:
	return "%d G     ·     경험치 %d     ·     기술 %d P" % [game.state.cash,game.state.xp,game.points()]

func walk():
	clear()
	var left = panel(root,BG,15)
	place(left,Vector2.ZERO,Vector2(30,26),Vector2(0,0))
	var info = stack(left,false,5)
	text(info,"날의 결",25,GOLD)
	var k = game.active()
	var name = "칼 선택  ·  Tab"
	if k:
		name = game.spec(k).name + ("  /  의뢰" if k.job >= 0 else "  /  소장")
		name += "    %d / %d" % [k.sharp,game.spec(k).max]
		if k.broken:
			name += "  파손"
	text(info,name,18)
	var right = panel(root,BG,15)
	place(right,Vector2.RIGHT,Vector2(-420,26),Vector2(390,0))
	wallet = text(right,balance(),18,GOLD)
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center = panel(root,"122729bf",4)
	place(center,Vector2(0.5,0.5),Vector2(-6,-6),Vector2(12,12))
	var dot = ColorRect.new()
	center.add_child(dot)
	dot.color = Color(PAPER)
	var bottom = panel(root,BG,15)
	place(bottom,Vector2(0.5,1),Vector2(-380,-115),Vector2(760,0))
	var column = stack(bottom,false,4)
	banner = text(column,"",22,GOLD)
	hint = text(column,"W A S D   이동       마우스   시점       Tab   보관함       Esc   설정",16,MUTE)
	for label in [banner,hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt(app.target)

func prompt(id: int):
	if id >= 0:
		banner.text = "E     " + NAMES[id]
	elif game.state.intro:
		banner.text = "앞쪽 작업대로 다가가 E를 눌러 첫 연마를 시작하세요"
	elif game.state.completed == 0:
		banner.text = "창가 오른쪽 의뢰 게시판에서 동네 식당 의뢰를 받아보세요"
	else:
		banner.text = "시설을 바라보고 E를 눌러 이용하세요"

func focus():
	clear()
	var k = game.active()
	var n = game.spec(k)
	var cutting = app.mode == "cut"
	var left = panel(root)
	place(left,Vector2.ZERO,Vector2(26,28),Vector2(315,0))
	var col = stack(left,false,8)
	text(col,"절삭 시험대" if cutting else "연마 작업대",18,GOLD)
	text(col,n.name,32)
	text(col,n.metal+"    ·    난이도 %d" % n.difficulty,17,MUTE)
	var sharp = "날카로움      %d / %d" % [k.sharp,n.max]
	text(col,sharp,21)
	var meter = ProgressBar.new()
	col.add_child(meter)
	meter.custom_minimum_size = Vector2(0,12)
	meter.max_value = n.max
	meter.value = k.sharp
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background",style(LINE,6,0))
	meter.add_theme_stylebox_override("fill",style(MINT,6,0))
	if k.job >= 0:
		var job = DATA.jobs[k.job]
		text(col,"%s    ·    목표 %d" % [job.client,job.target],19,GOLD)
		text(col,"반환 보수    %d G" % game.reward(k),22)
	else:
		text(col,"현재 가치    %d G" % game.value(k),23,GOLD)
		text(col,"기본 %d G    ·    최대 %d G" % [n.price,game.value(k,int(n.max))],16,MUTE)
	text(col,"총 연마 %d회    ·    연속 성공 %d회" % [k.strokes,k.chain],16,MUTE)
	var right = panel(root)
	place(right,Vector2.RIGHT,Vector2(-354,28),Vector2(328,0))
	var info = stack(right,false,8)
	if cutting:
		cut_info(info)
	else:
		work_info(info,k,n)
	var bottom = panel(root,BG,16)
	place(bottom,Vector2(0.5,1),Vector2(-340,-140),Vector2(680,0))
	var bar = stack(bottom,false,8)
	var row = stack(bar,true,12)
	var active = game.state.materials[app.selected_sample]>0 if cutting else game.prediction(k).ready
	var go = button(row,"절삭  ·  Space" if cutting else "한 번 더 연마  ·  Space",app.request_action,active,true)
	go.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cutting:
		controls.append(go)
	else:
		work_button = go
	button(row,"중단  ·  Esc",app.leave)
	banner = text(bar,"",18,MUTE)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if app.result:
		banner.text = app.result + "    " + app.detail
		banner.add_theme_color_override("font_color",Color(RED if app.result in ["삐끗","칼 파손","미절단"] else MINT))
	elif cutting:
		banner.text = "재료를 선택한 후 칼을 클릭하세요" if active else "재료 구매 후 절삭할 수 있습니다"
	else:
		banner.text = "칼을 클릭해 연마하세요  ·  연출이 끝나면 다시 클릭하세요"
	if app.action:
		busy(true)

func work_info(info: Control, k: Dictionary, n: Dictionary):
	var stone = DATA.stones[game.state.stone]
	var p = game.prediction(k)
	text(info,stone.name,23,GOLD)
	text(info,"연마 한계 %d   ·   %s" % [p.limit,"전 구간" if p.limit == n.max else "초중반용"],17,MUTE)
	var choose = button(info,"숫돌 교체",func(): app.open_menu(7))
	controls.append(choose)
	if p.ready:
		text(info,"다음 성공률   %d%%" % p.chance,27,MINT)
		text(info,"숫돌 %+d%%p   ·   기술·토템 %+d%%p" % [stone.bonus,p.bonus],16,MUTE)
		var now = game.payout(k)
		var up = game.payout(k,k.sharp+p.gain)-now
		var down = game.payout(k,k.sharp-p.loss)-now
		text(info,"성공   +%d    /    %+d G" % [p.gain,up],19,MINT)
		text(info,"실패   −%d    /    %+d G" % [p.loss,down],19,RED)
		text(info,"연속 실패   %d회" % k.failures,18)
		text(info,"실패 시 파손    %.1f%%" % p.risk,18,RED)
		text(info,"이번 연마 파손    %.2f%%" % p.break_chance,18,RED)
	else:
		var reason = "칼 파손" if k.broken else ("최대 날카로움" if k.sharp >= n.max else "더 높은 한계의 숫돌 필요")
		text(info,reason,20,RED)
	var destination = 3 if k.job >= 0 else 4
	var label = "의뢰 반환" if k.job >= 0 else "판매대 열기"
	if k.broken:
		label = "파손 정리"
	controls.append(button(info,label,func(): app.open_menu(destination)))
	controls.append(button(info,"칼 선택",func(): app.open_menu(2)))

func cut_info(info: Control):
	text(info,"시험 재료",23,GOLD)
	for i in DATA.materials.size():
		var item = DATA.materials[i]
		var name = "%s   × %d    ·    기준 %d" % [item.name,game.state.materials[i],item.need]
		controls.append(button(info,name,select_sample.bind(i),true,i == app.selected_sample))
	var item = DATA.materials[app.selected_sample]
	text(info,"소모   1개   ·   날카로움 −%d" % item.wear,17,MUTE)
	controls.append(button(info,"재료 구매",func(): app.open_menu(8)))
	controls.append(button(info,"칼 선택",func(): app.open_menu(2)))

func select_sample(id: int):
	app.selected_sample = id
	app.result = ""
	app.sample(id)
	focus()

func busy(on: bool):
	for control in controls:
		control.disabled = on
	if work_button:
		work_button.disabled = on or not game.prediction(game.active()).ready
		work_button.text = "연마 중" if on else "한 번 더 연마  ·  Space"
		if app.action == "stroke":
			banner.text = "연마 중"


func menu(id: int):
	clear()
	confirm_reset = false
	tab = 0
	var shade = ColorRect.new()
	root.add_child(shade)
	shade.color = Color("081b20a3")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var block = panel(root,"10292efb",26)
	block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	block.offset_left = 180
	block.offset_right = -180
	block.offset_top = 65
	block.offset_bottom = -65
	var column = stack(block,false,16)
	var head = stack(column,true,20)
	var title = "설정" if id == -1 else ("숫돌 교체" if id == 7 else ("시험 재료" if id == 8 else NAMES[id]))
	text(head,title,31,GOLD)
	spacer(head)
	wallet = text(head,balance(),18,GOLD)
	button(head,"닫기   Esc",app.leave)
	if id in [1,5]:
		var tabs = stack(column,true)
		var names = ["칼","숫돌","시험 재료"] if id == 1 else ["기술 트리","토템"]
		for i in names.size():
			button(tabs,names[i],change_tab.bind(i))
	scroll = ScrollContainer.new()
	column.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_body = stack(scroll,false,9)
	menu_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh()

func change_tab(id: int):
	tab = id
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
		5:
			if tab == 0:
				skills()
			else:
				totems()
		6:
			inventory(true)
		7:
			shop("stones")
		8:
			shop("materials")

func row(title: String, desc: String, chosen := false) -> Control:
	var line = stack(panel(menu_body,"254749" if chosen else "1c373b",14),true,12)
	var labels = stack(line,false,4)
	text(labels,title,21,GOLD if chosen else PAPER)
	text(labels,desc,16,MUTE)
	spacer(line)
	return line

func shop(group: String):
	var heading = {"knives":"칼   ·   구매 시 날카로움 20    /    경험치에 따라 해금",
		"stones":"숫돌   ·   구매한 숫돌은 언제든 교체할 수 있습니다",
		"materials":"시험 재료   ·   절삭할 때마다 1개 소모"}[group]
	text(menu_body,heading,20,GOLD)
	for i in DATA[group].size():
		var item = DATA[group][i]
		var desc = ""
		var chosen = false
		match group:
			"knives":
				desc = "%s   ·   최대 날카로움 %d   ·   난이도 %d   ·   최대 가치 %d G" % [item.metal,item.max,item.difficulty,item.top]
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
		elif game.state.xp < item.get("unlock",0):
			text(line,"경험치 %d 필요" % item.unlock,17,MUTE)
		else:
			button(line,"%d G  구매" % item.price,buy.bind(group,i),game.state.cash >= item.price)
	if app.station_id == 7:
		button(menu_body,"연마 작업대로 돌아가기",app.focus.bind(false),true,true)
	elif app.station_id == 8:
		button(menu_body,"절삭 시험대로 돌아가기",app.focus.bind(true),true,true)
	elif group == "knives":
		button(menu_body,"보관함 열기",app.open_menu.bind(2))

func buy(group: String,id: int):
	if game.buy(group,id):
		app.save()
		app.play("cash")
		notify(DATA[group][id].name+" 구매 완료")
		refresh()

func change_stone(id: int):
	game.state.stone = id
	app.save()
	if app.station_id == 7:
		app.focus(false)
	else:
		refresh()

func knife_desc(k: Dictionary) -> String:
	var n = game.spec(k)
	var name = "파손" if k.broken else ("가치 %d G" % game.value(k) if k.job < 0 else "보수 %d G" % game.reward(k))
	return "%s   ·   날카로움 %d / %d   ·   %s   ·   연마 %d회" % [n.metal,k.sharp,n.max,name,k.strokes]

func inventory(cutting := false):
	text(menu_body,"개인 칼을 선택해 절삭하세요" if cutting else "칼을 선택하면 현재 연마 상태에서 이어서 작업할 수 있습니다",19,GOLD)
	var count = 0
	for i in game.state.knives.size():
		var k = game.state.knives[i]
		if cutting and (k.job >= 0 or k.broken):
			continue
		count += 1
		var name = game.spec(k).name + ("   ·   의뢰" if k.job >= 0 else "   ·   소장")
		var line = row(name,knife_desc(k),i == game.state.active)
		if k.broken:
			button(line,"정리",settle.bind(i))
		else:
			button(line,"절삭" if cutting else "연마",pick.bind(i,cutting),true,true)
			if not cutting:
				if k.job < 0:
					button(line,"절삭",pick.bind(i,true))
				button(line,"선택",select_knife.bind(i),i != game.state.active)
	if count == 0:
		text(menu_body,"사용 가능한 칼이 없습니다",20,MUTE)
		button(menu_body,"의뢰 게시판",app.open_menu.bind(3))
		button(menu_body,"상점",app.open_menu.bind(1))

func select_knife(i: int):
	game.state.active = i
	app.save()
	refresh()

func pick(i: int,cutting: bool):
	game.state.active = i
	app.save()
	app.focus(cutting)

func sale():
	text(menu_body,"개인 칼을 현재 가치에 판매합니다   ·   판매하면 보관함에서 사라집니다",19,GOLD)
	var count = 0
	for i in game.state.knives.size():
		var k = game.state.knives[i]
		if k.job >= 0:
			continue
		count += 1
		var line = row(game.spec(k).name,knife_desc(k),i == game.state.active)
		if k.broken:
			button(line,"파손 정리",settle.bind(i))
		else:
			button(line,"연마",pick.bind(i,false))
			button(line,"%d G  판매" % game.value(k),settle.bind(i),true,true)
	if not count:
		text(menu_body,"판매할 개인 칼이 없습니다",19,MUTE)

func settle(index: int):
	var k = game.state.knives[index]
	var job = k.job >= 0
	var cash = game.settle(index)
	app.save()
	if cash:
		app.play("cash")
		notify(("의뢰 완료" if job else "판매 완료") + "    +%d G" % cash)
	else:
		notify("의뢰 실패  ·  보수 0 G" if job else "파손된 칼을 정리했습니다")
	refresh()

func jobs():
	text(menu_body,"시간 제한 없이 연마하세요   ·   목표를 넘기면 추가 보수   ·   완료 시 경험치 +%d" % game.RULES.job_xp,19,GOLD)
	for id in DATA.jobs.size():
		var job = DATA.jobs[id]
		var kind = DATA.knives[job.knife]
		var index = -1
		for i in game.state.knives.size():
			if game.state.knives[i].job == id:
				index = i
		var name = job.client+"    /    "+kind.name
		if index < 0:
			var line = row(name,"날카로움 %d → %d    ·    기본 보수 %d G" % [job.start,job.target,job.pay])
			if game.state.xp >= kind.unlock:
				button(line,"수락 후 연마",accept.bind(id),true,id == 0)
			else:
				text(line,"경험치 %d 필요" % kind.unlock,17,MUTE)
		else:
			var k = game.state.knives[index]
			var line = row(name,"날카로움 %d / 목표 %d   ·   %s" % [k.sharp,job.target,"파손" if k.broken else "보수 %d G" % game.reward(k)],true)
			if not k.broken:
				button(line,"이어 연마",pick.bind(index,false))
			var label = "반환  +%d G" % game.reward(k) if game.reward(k)>0 else "실패 처리  ·  0 G"
			button(line,label,settle.bind(index),true,game.reward(k)>0)

func accept(id: int):
	if game.accept(id):
		app.save()
		app.focus(false)

func skills():
	text(menu_body,"경험치 %d마다 1 P 획득    ·    기술은 영구 적용됩니다" % game.RULES.xp_step,19,GOLD)
	for i in DATA.skills.size():
		var skill = DATA.skills[i]
		var known = i in game.state.skills
		var required = skill.needs >= 0 and skill.needs not in game.state.skills
		var name = skill.name if skill.needs < 0 else "    ↳  "+skill.name
		var line = row(name,skill.desc,known)
		if known:
			text(line,"습득 완료",18,MINT)
		elif required:
			text(line,DATA.skills[skill.needs].name+" 필요",17,MUTE)
		else:
			button(line,"%d P  습득" % skill.cost,learn.bind(i),game.points()>=skill.cost)

func learn(id: int):
	if game.learn(id):
		app.save()
		refresh()

func totems():
	var full = game.state.equipped.size() >= game.RULES.slots
	text(menu_body,"장착 %d / %d    ·    %s" % [game.state.equipped.size(),game.RULES.slots,
		"교체하려면 먼저 한 개를 해제하세요" if full else "보유한 토템을 장착하세요"],19,GOLD)
	for i in DATA.totems.size():
		var item = DATA.totems[i]
		var active = i in game.state.equipped
		var line = row(item.name,item.desc,active)
		if i not in game.state.totems:
			button(line,"%d G  구매" % item.price,buy.bind("totems",i),game.state.cash>=item.price)
		else:
			button(line,"해제" if active else "장착",equip.bind(i),active or not full,active)

func equip(id: int):
	if game.equip(id):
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

