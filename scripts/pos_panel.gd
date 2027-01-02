extends CanvasLayer
## Register screen. Buttons call the store; the panel does not settle money itself.
const Pos = preload("res://scripts/pos_session.gd")
var store
var root_panel: PanelContainer
var title: Label
var body: Label
var status: Label
var scan_button: Button
var void_button: Button
var coupon_button: Button
var cash_button: Button
var card_button: Button
var finish_button: Button
var return_button: Button
var close_button: Button
var exact_button: Button
var denom_row: HBoxContainer

func setup(owner_store) -> void:
	store = owner_store
	layer = 12
	root_panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.1, 0.08, 0.96)
	style.set_content_margin_all(12)
	style.set_corner_radius_all(10)
	root_panel.add_theme_stylebox_override("panel", style)
	root_panel.custom_minimum_size = Vector2(560, 0)
	add_child(root_panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	root_panel.add_child(column)
	title = _label(column, "CHECKOUT 01", 20)
	body = _label(column, "", 15)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = _label(column, "", 15)
	var actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	column.add_child(actions)
	scan_button = _button(actions, "Scan", store.pos_scan)
	void_button = _button(actions, "Void", store.pos_void)
	coupon_button = _button(actions, "Coupon", store.pos_coupon)
	cash_button = _button(actions, "Cash", store.pos_cash)
	card_button = _button(actions, "Card", store.pos_card)
	denom_row = HBoxContainer.new()
	denom_row.add_theme_constant_override("separation", 4)
	column.add_child(denom_row)
	for denom in Pos.DENOMS:
		_button(denom_row, store._money(denom), store.pos_change.bind(denom))
	var finish_row = HBoxContainer.new()
	finish_row.add_theme_constant_override("separation", 6)
	column.add_child(finish_row)
	exact_button = _button(finish_row, "Exact change", store.pos_exact_change)
	finish_button = _button(finish_row, "Finish sale", store.pos_finish)
	return_button = _button(finish_row, "Return last sale", store.pos_return)
	close_button = _button(finish_row, "Close register", store.close_pos)
	visible = false
	root_panel.visible = false

func _label(parent: Node, text: String, size: int) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("f2edd9"))
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func show_session() -> void:
	visible = true
	root_panel.visible = true
	refresh()
	layout(get_viewport().get_visible_rect().size, 1.0)
	layout(get_viewport().get_visible_rect().size, 1.0)

func hide_session() -> void:
	visible = false
	root_panel.visible = false

func layout(screen: Vector2, ui_scale: float) -> void:
	root_panel.scale = Vector2.ONE * ui_scale
	root_panel.size = root_panel.get_combined_minimum_size()
	var panel_size = root_panel.size * ui_scale
	root_panel.position = Vector2((screen.x - panel_size.x) / 2.0, maxf(16.0, (screen.y - panel_size.y) / 2.0))

func refresh() -> void:
	if store == null or store.pos == null:
		return
	var pos = store.pos
	title.text = "CHECKOUT 01  /  %s" % (pos.customer if store.pos_open else "REGISTER")
	var lines := PackedStringArray()
	if store.pos_open:
		for line in pos.lines:
			lines.append("%s  %d x %s   scanned %d/%d" % [
				store.Catalog.PRODUCTS[line.product].name, line.quantity, store._money(line.unit_price), line.scanned, line.quantity])
		lines.append("Subtotal %s" % store._money(pos.subtotal()))
		if pos.coupon_applied:
			lines.append("Coupon %s  -%s" % [pos.COUPON, store._money(pos.discount())])
		elif pos.coupon_offered:
			lines.append("Customer offers coupon %s after every item is scanned." % pos.COUPON)
		lines.append("Total due %s" % store._money(pos.total()))
		if pos.asks_card:
			lines.append("Customer asks to pay by %s." % ("card" if pos.preferred_card else "cash"))
		if pos.phase == "change":
			lines.append("Cash tender %s    Change due %s    Given %s" % [
				store._money(pos.tender), store._money(pos.change_due()), store._money(pos.change_given)])
		elif pos.phase == "paid":
			lines.append("Card approved for %s." % store._money(pos.total()))
		body.text = "\n".join(lines)
		status.text = "E scans   Backspace voids   C cash   K card   Enter finishes   Esc leaves the sale open"
	else:
		body.text = "Till %s\nCash sales %s    Card sales %s" % [
			"open" if store.state.till_open else "closed", store._money(store.state.cash_sales), store._money(store.state.card_sales)]
		status.text = "Open the till before the first sale. Return the last sale only when no customer is waiting."
	scan_button.disabled = not store.pos_open or pos.phase != "scanning"
	void_button.disabled = not store.pos_open or pos.phase != "scanning"
	coupon_button.disabled = not store.pos_open or not pos.coupon_offered or pos.coupon_applied or pos.unscanned() > 0
	cash_button.disabled = not store.pos_open or pos.unscanned() > 0 or pos.phase != "scanning"
	card_button.disabled = cash_button.disabled
	exact_button.disabled = not store.pos_open or pos.phase != "change"
	finish_button.disabled = not store.pos_open or not pos.ready_to_finish()
	return_button.disabled = store.pos_open or store.last_sale.is_empty()
	for child in denom_row.get_children():
		child.disabled = not store.pos_open or pos.phase != "change"
