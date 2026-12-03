class_name StageBuilder
extends PanelContainer

signal closed
signal arena_chosen(id: String)

const SAMPLE_ID := "ridge_example"
const SAMPLE_NAME := "Woodland Ridge"
var store: ArenaStore
var layout := ArenaLayout.starter()
var record_id := ""
var dirty := false
var saved: OptionButton
var title: LineEdit
var background: OptionButton
var elements: OptionButton
var props: OptionButton
var preview: ArenaPreview
var coordinates: GridContainer
var fields: Array[SpinBox] = []
var foreground: CheckButton
var status: Label
var duplicate_button: Button
var remove_button: Button
var confirm_discard: ConfirmationDialog


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("171f2c")
	add_theme_stylebox_override("panel", surface)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var heading := Label.new()
	heading.text = "Stage Builder"
	heading.add_theme_font_size_override("font_size", 28)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_button(header, "Back", _request_close)
	var library := HBoxContainer.new()
	content.add_child(library)
	saved = _choice(library, 250)
	_button(library, "Open Arena", _open_choice)
	_button(library, "New Arena", func() -> void: _confirm_then(_new_arena))
	title = LineEdit.new()
	title.placeholder_text = "Arena name"
	title.max_length = 40
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(_value: String) -> void: _changed())
	library.add_child(title)
	var tools := HBoxContainer.new()
	content.add_child(tools)
	var background_label := Label.new()
	background_label.text = "Background"
	tools.add_child(background_label)
	background = _choice(tools, 200)
	background.add_item("Plain sky")
	background.set_item_metadata(0, "")
	_add_pack_choices(background, "Backgrounds")
	background.item_selected.connect(func(index: int) -> void:
		layout.background = background.get_item_metadata(index)
		_changed())
	_button(tools, "Add Platform", func() -> void: _add(ArenaLayout.element("platform", Vector2(550, 375), Vector2(180, 28))))
	var prop_label := Label.new()
	prop_label.text = "Prop"
	tools.add_child(prop_label)
	props = _choice(tools, 150)
	_add_pack_choices(props, "Stage Objects")
	props.select(0)
	_button(tools, "Add Prop", func() -> void:
		_add(ArenaLayout.element("prop", Vector2(565, 380), Vector2(130, 150), props.get_selected_metadata())))
	_button(tools, "Add Spawn", func() -> void: _add(ArenaLayout.element("spawn", Vector2(640, 510), Vector2.ZERO)))
	var workspace := HBoxContainer.new()
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(workspace)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = ArenaLayout.SIZE.aspect()
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.add_child(aspect)
	preview = ArenaPreview.new()
	preview.mouse_default_cursor_shape = Control.CURSOR_MOVE
	preview.picked.connect(_select)
	preview.moved.connect(_move)
	aspect.add_child(preview)
	var inspector := VBoxContainer.new()
	workspace.add_child(inspector)
	var instructions := Label.new()
	instructions.text = "Drag an element or edit its values."
	inspector.add_child(instructions)
	elements = _choice(inspector, 240)
	elements.item_selected.connect(_select)
	coordinates = GridContainer.new()
	coordinates.columns = 2
	inspector.add_child(coordinates)
	for field in ["x", "y", "w", "h"]:
		var label := Label.new()
		label.text = {"x": "Left / X", "y": "Top / Y", "w": "Width", "h": "Height"}[field]
		coordinates.add_child(label)
		var spin := SpinBox.new()
		spin.max_value = 1280
		spin.value_changed.connect(_set_value.bind(field))
		coordinates.add_child(spin)
		fields.append(spin)
	foreground = CheckButton.new()
	foreground.text = "Foreground"
	foreground.toggled.connect(func(enabled: bool) -> void:
		layout.elements[preview.selected].front = enabled
		_changed())
	inspector.add_child(foreground)
	duplicate_button = _button(inspector, "Duplicate", _duplicate)
	remove_button = _button(inspector, "Remove", _remove)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	_button(actions, "Save Arena", _save)
	_button(actions, "Save & Choose for Match", func() -> void:
		if _save():
			arena_chosen.emit(record_id))
	confirm_discard = ConfirmationDialog.new()
	confirm_discard.dialog_text = "Discard unsaved changes to this arena?"
	confirm_discard.ok_button_text = "Discard Changes"
	add_child(confirm_discard)
	_new_arena()
	hide()


func open() -> void:
	_refresh_library()
	_refresh_status()
	show()
	saved.grab_focus()


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _choice(parent: Control, width: int) -> OptionButton:
	var choice := OptionButton.new()
	choice.custom_minimum_size.x = width
	choice.fit_to_longest_item = false
	choice.clip_text = true
	parent.add_child(choice)
	return choice


func _add_pack_choices(choice: OptionButton, category: String) -> void:
	for id in AssetCatalog.ids_for(category):
		var item: Dictionary = AssetCatalog.ITEMS[id]
		choice.add_item(item.display_name)
		var index := choice.item_count - 1
		choice.set_item_metadata(index, id)
		choice.set_item_tooltip(index, AssetCatalog.PACKS[item.pack].name)


func _confirm_then(action: Callable) -> void:
	if not dirty:
		action.call()
		return
	for connection in confirm_discard.confirmed.get_connections():
		confirm_discard.confirmed.disconnect(connection.callable)
	confirm_discard.confirmed.connect(action, CONNECT_ONE_SHOT)
	confirm_discard.popup_centered()


func _refresh_library() -> void:
	saved.clear()
	saved.add_item("Example · " + SAMPLE_NAME)
	saved.set_item_metadata(0, SAMPLE_ID)
	for record in store.list_arenas():
		saved.add_item(record.display_name)
		saved.set_item_metadata(saved.item_count - 1, record.id)
		if record.id == record_id:
			saved.select(saved.item_count - 1)


func _open_choice() -> void:
	var id: String = saved.get_selected_metadata()
	_confirm_then(func() -> void:
		if id == SAMPLE_ID:
			_load("", SAMPLE_NAME, ArenaLayout.starter(true))
			return
		var record := store.get_arena(id)
		if record.is_empty():
			status.text = store.last_error
			return
		_load(id, record.display_name, record.payload))


func _new_arena() -> void:
	_load("", "", ArenaLayout.starter())


func _load(id: String, arena_name: String, data: Dictionary) -> void:
	record_id = id
	title.text = arena_name
	layout = data
	preview.layout = data
	for index in background.item_count:
		if background.get_item_metadata(index) == data.background:
			background.select(index)
	dirty = false
	_refresh_elements(0)
	_refresh_status()


func _add(item: Dictionary) -> void:
	if layout.elements.size() >= ArenaLayout.MAX_ELEMENTS:
		status.text = "Remove an element before adding another."
		return
	if item.kind == "spawn":
		var count := 0
		for existing: Dictionary in layout.elements:
			if existing.kind == "spawn":
				count += 1
		if count >= MatchManager.MAX_FIGHTERS:
			status.text = "All eight spawn points are placed. Select one to move it."
			return
	layout.elements.append(item)
	_refresh_elements(layout.elements.size() - 1)
	_changed()


func _duplicate() -> void:
	var item: Dictionary = layout.elements[preview.selected].duplicate()
	item.x = minf(item.x + 32, ArenaLayout.SIZE.x - item.w)
	item.y = minf(item.y + 20, ArenaLayout.SIZE.y - item.h)
	_add(item)


func _remove() -> void:
	var index := preview.selected
	layout.elements.remove_at(index)
	_refresh_elements(mini(index, layout.elements.size() - 1))
	_changed()


func _refresh_elements(index: int) -> void:
	elements.clear()
	var spawn_number := 0
	for item: Dictionary in layout.elements:
		match item.kind:
			"spawn":
				spawn_number += 1
				elements.add_item("Spawn %d" % spawn_number)
			"platform":
				elements.add_item("Platform %d" % (elements.item_count + 1))
			"prop":
				elements.add_item(AssetCatalog.ITEMS.get(item.asset, {}).get("display_name", "Missing prop"))
	_select(index if not layout.elements.is_empty() else -1)


func _select(index: int) -> void:
	preview.selected = index
	elements.select(index)
	coordinates.visible = index >= 0
	duplicate_button.disabled = index < 0
	remove_button.disabled = index < 0
	foreground.hide()
	if index >= 0:
		var item: Dictionary = layout.elements[index]
		for field in fields.size():
			fields[field].set_value_no_signal(item[["x", "y", "w", "h"][field]])
			fields[field].editable = field < 2 or item.kind != "spawn"
		foreground.visible = item.kind == "prop"
		foreground.set_pressed_no_signal(item.front)
	preview.queue_redraw()


func _move(point: Vector2) -> void:
	var item: Dictionary = layout.elements[preview.selected]
	item.x = point.x
	item.y = point.y
	_select(preview.selected)
	_changed()


func _set_value(value: float, field: String) -> void:
	layout.elements[preview.selected][field] = value
	_changed()


func _changed() -> void:
	dirty = true
	preview.queue_redraw()
	_refresh_status()


func _refresh_status() -> void:
	var error := ArenaLayout.validate(layout)
	var state := ("Ready to save." if dirty or record_id.is_empty() else "Arena saved.") if error.is_empty() else error
	if store.skipped_count > 0:
		state += " %d saved arena file(s) could not be opened and were kept." % store.skipped_count
	if not store.last_error.is_empty():
		state += " " + store.last_error
	status.text = state


func _save() -> bool:
	var record := store.save_arena(title.text, layout, record_id)
	if record.is_empty():
		status.text = store.last_error
		return false
	record_id = record.id
	title.text = record.display_name
	dirty = false
	_refresh_library()
	_refresh_status()
	return true


func _request_close() -> void:
	_confirm_then(func() -> void:
		if dirty:
			_new_arena()
		closed.emit())
