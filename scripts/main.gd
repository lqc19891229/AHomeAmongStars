extends Control

const Simulation = preload("res://scripts/simulation.gd")
var sim = Simulation.new()
var status: Label
var energy: Label
var meter: ProgressBar
var inventory: Label
var info: Label
var mining: Button
var planet: OptionButton
var logs: Label
var machine_buttons: Dictionary = {}
var machine_status: Dictionary = {}
var planet_ids: Array = []
var elapsed := 0.0
var save_elapsed := 0.0

func _ready() -> void:
	if not sim.validate():
		push_error("化学反应不满足元素守恒")
		return
	sim.load_game()
	build_ui()
	refresh()

func label(parent: Node, text: String, font_size: int = 16) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	parent.add_child(node)
	return node

func button(parent: Node, text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 36
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func panel(parent: Node, heading: String) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b2c3c")
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color("36505d")
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	frame.add_child(box)
	label(box, heading, 20).modulate = Color("b2d9c5")
	return box

func build_ui() -> void:
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	scroll.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	label(root, "星海归途  /  工业实验舱 v0.2", 30)
	label(root, "在星海中慢慢采集、加工与积累物质。", 16).modulate = Color("a8bdcb")
	var overview := panel(root, "舰船状态")
	status = label(overview, "")
	energy = label(overview, "")
	meter = ProgressBar.new()
	meter.max_value = 100
	meter.show_percentage = false
	meter.custom_minimum_size.y = 12
	overview.add_child(meter)
	var actions := HBoxContainer.new()
	overview.add_child(actions)
	button(actions, "模拟 1 小时", func(): advance_test(3600.0))
	button(actions, "模拟 8 小时", func(): advance_test(28800.0))
	button(actions, "保存", func(): persist(true))
	button(actions, "重置", confirm_reset)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	root.add_child(columns)
	var gather := panel(columns, "星球采集")
	planet = OptionButton.new()
	for id in sim.data.planets:
		planet_ids.append(id)
		planet.add_item(sim.data.planets[id].name)
	gather.add_child(planet)
	planet.item_selected.connect(choose_planet)
	info = label(gather, "")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mining = button(gather, "", toggle_mining)
	label(gather, "当前版本切换星球立即抵达。", 14)
	var storage := panel(columns, "物质库存")
	inventory = label(storage, "")
	var industry := panel(root, "工业设备")
	label(industry, "原料或能源不足时自动等待；采集与生产同时进行。", 14)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	industry.add_child(grid)
	for r in sim.recipes:
		var machine := panel(grid, r.name)
		label(machine, r.formula, 18)
		machine_status[r.id] = label(machine, "", 14)
		machine_buttons[r.id] = button(machine, "", toggle_machine.bind(r.id))
	var report := panel(root, "航行与生产日志")
	logs = label(report, "", 14)
	logs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label(root, "游戏化反应参数 · 统一仓库 · 离线结算上限 24 小时", 14)

func refresh() -> void:
	status.text = "旅程 %.2f 小时 · %s" % [float(sim.state.time)/3600.0, sim.data.planets[sim.state.planet].name]
	energy.text = "储能 %.2f / 100 kWh · 太阳能 25 kW" % float(sim.state.energy)
	meter.value = sim.state.energy
	planet.select(planet_ids.find(sim.state.planet))
	var rates: Dictionary = sim.data.planets[sim.state.planet].rates
	var parts := PackedStringArray()
	for id in rates:
		parts.append("%s %.0f kg/h" % [sim.data.substances[id].name, rates[id]])
	info.text = "\n".join(parts) + "\n采集耗电 4 kW"
	mining.text = "暂停采集" if sim.state.mining else "开始采集"
	var lines := PackedStringArray(["仓储 %.2f / 500 kg" % sim.total()])
	for id in sim.resources:
		var sub: Dictionary = sim.resources[id]
		if sub.category == "item":
			lines.append("%s     %d 个" % [sub.name, int(round(sim.amount(id) / float(sub.unit_mass_kg)))])
		else:
			lines.append("%s  %s     %.3f kg" % [sub.name, sub.formula, sim.amount(id)])
	inventory.text = "\n".join(lines)
	for r in sim.recipes:
		var enabled: bool = sim.state.enabled.get(r.id, false)
		machine_buttons[r.id].text = "停用" if enabled else "启用"
		var working := enabled and float(sim.state.energy) > 0.000001
		for id in r.input:
			working = working and (sim.amount(id) > 0.000001 if r.kind == "reaction" else sim.amount(id) >= float(r.input[id]))
		var state_text := "已停用" if not enabled else ("生产就绪" if working else "等待原料或能源")
		if r.kind == "reaction":
			machine_status[r.id].text = "%.0f mol/h · %.0f kW · %s" % [r.rate, float(r.rate)*float(r.cost), state_text]
		else:
			var progress: Dictionary = sim.state.get("manufacturing_progress", {})
			machine_status[r.id].text = "%.0f 批/h · %.1f kWh/批 · %.0f%% · %s" % [r.rate, r.cost, float(progress.get(r.id, 0.0))*100.0, state_text]
	logs.text = "\n".join(PackedStringArray(sim.state.log))

func _process(delta: float) -> void:
	if status == null:
		return
	elapsed += delta
	save_elapsed += delta
	if elapsed >= 1.0:
		sim.advance(elapsed)
		elapsed = 0.0
		refresh()
	if save_elapsed >= 10.0:
		save_elapsed = 0.0
		sim.save_game()

func persist(manual: bool = false) -> void:
	if manual:
		sim.note("保存存档。")
	if not sim.save_game():
		sim.note("保存失败，请检查存档权限。")
	refresh()

func advance_test(seconds: float) -> void:
	sim.advance(seconds)
	sim.note("模拟推进 %.2f 小时" % (seconds/3600.0))
	persist()

func choose_planet(index: int) -> void:
	sim.state.planet = planet_ids[index]
	sim.note("抵达 " + sim.data.planets[sim.state.planet].name)
	persist()

func toggle_mining() -> void:
	sim.state.mining = not sim.state.mining
	persist()

func toggle_machine(id: String) -> void:
	sim.state.enabled[id] = not sim.state.enabled.get(id, false)
	persist()

func confirm_reset() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "确定清空所有进度？"
	add_child(dialog)
	dialog.confirmed.connect(func():
		sim.reset()
		persist()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and sim != null:
		sim.save_game()
