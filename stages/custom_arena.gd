class_name CustomArena
extends Node2D

var layout: Dictionary
var foreground: Node2D


func _ready() -> void:
	foreground = Node2D.new()
	foreground.z_index = 1
	foreground.draw.connect(_draw_foreground)
	add_child(foreground)
	for item: Dictionary in layout.elements:
		if item.kind != "platform":
			continue
		var area := ArenaLayout.rect(item)
		var body := StaticBody2D.new()
		body.position = area.get_center()
		body.collision_layer = 1
		body.collision_mask = 2
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = area.size
		shape.shape = rectangle
		body.add_child(shape)
		add_child(body)


func get_spawn_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for item: Dictionary in layout.elements:
		if item.kind == "spawn":
			points.append(ArenaLayout.rect(item).position)
	return points


func _draw() -> void:
	draw_back(self, layout)
	for item: Dictionary in layout.elements:
		if item.kind == "platform":
			draw_platform(self, ArenaLayout.rect(item))


func _draw_foreground() -> void:
	for item: Dictionary in layout.elements:
		if item.kind == "prop" and item.front:
			draw_prop(foreground, item)


static func draw_back(canvas: CanvasItem, data: Dictionary) -> void:
	canvas.draw_rect(ArenaLayout.BOUNDS, ArenaLayout.SKY)
	if not data.background.is_empty():
		draw_asset(canvas, data.background, Rect2(0, 310, 1280, 278), Color("667e92"))
	for item: Dictionary in data.elements:
		if item.kind == "prop" and not item.front:
			draw_prop(canvas, item)


static func draw_platform(canvas: CanvasItem, area: Rect2) -> void:
	canvas.draw_rect(area, ArenaLayout.PLATFORM)
	canvas.draw_rect(Rect2(area.position, Vector2(area.size.x, 4)), Color("83a6b4"))


static func draw_prop(canvas: CanvasItem, item: Dictionary) -> void:
	var tint := Color(0.85, 0.9, 1, 0.32) if item.front else Color("8398ae")
	draw_asset(canvas, item.asset, ArenaLayout.rect(item), tint)


static func draw_asset(canvas: CanvasItem, id: String, area: Rect2, tint: Color) -> void:
	if AssetCatalog.ITEMS.has(id):
		canvas.draw_texture_rect(AssetCatalog.ITEMS[id].resource, area, false, tint)
	else:
		canvas.draw_rect(area, Color("dd8585"), false, 3)
