class_name ArenaPreview
extends Control

signal picked(index: int)
signal moved(point: Vector2)

var layout: Dictionary
var selected := -1
var dragging := false
var grab_offset := Vector2.ZERO


func _draw() -> void:
	if layout.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, size / ArenaLayout.SIZE)
	CustomArena.draw_back(self, layout)
	for item: Dictionary in layout.elements:
		if item.kind == "platform":
			CustomArena.draw_platform(self, ArenaLayout.rect(item))
	for item: Dictionary in layout.elements:
		if item.kind == "prop" and item.front:
			CustomArena.draw_prop(self, item)
	var spawn_number := 0
	for item: Dictionary in layout.elements:
		if item.kind != "spawn":
			continue
		spawn_number += 1
		var point := ArenaLayout.rect(item).position
		draw_circle(point, 18, Color("f6d67e"))
		draw_string(ThemeDB.fallback_font, point + Vector2(-7, 8), str(spawn_number),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("18273c"))
	if selected >= 0:
		var item: Dictionary = layout.elements[selected]
		var area := ArenaLayout.rect(item)
		if item.kind == "spawn":
			area = ArenaLayout.clearance(area.position)
		draw_rect(area, Color("ffe297"), false, 4)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		if event.pressed:
			var point: Vector2 = event.position * ArenaLayout.SIZE / size
			# Give spawn handles priority over platforms and larger scenery.
			for kind in ["spawn", "prop", "platform"]:
				for index in range(layout.elements.size() - 1, -1, -1):
					var item: Dictionary = layout.elements[index]
					var area := ArenaLayout.rect(item)
					var hit := area.position.distance_to(point) <= 25 if kind == "spawn" else area.has_point(point)
					if item.kind == kind and hit:
						grab_offset = point - area.position
						dragging = true
						picked.emit(index)
						accept_event()
						return
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		var point: Vector2 = event.position * ArenaLayout.SIZE / size - grab_offset
		moved.emit(point.round().clamp(Vector2.ZERO, ArenaLayout.SIZE))
		accept_event()
