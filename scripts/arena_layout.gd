class_name ArenaLayout
extends RefCounted

const SIZE := Vector2(1280, 720)
const BOUNDS := Rect2(Vector2.ZERO, SIZE)
const MAX_ELEMENTS := 48
const SKY := Color("18273c")
const PLATFORM := Color("527184")


static func starter(layered: bool = false) -> Dictionary:
	var elements: Array = [element("platform", Vector2(80, 592), Vector2(1120, 64))]
	for index in MatchManager.MAX_FIGHTERS:
		elements.append(element("spawn", Vector2(185 + index * 130, 526), Vector2.ZERO))
	if layered:
		elements.append(element("prop", Vector2(730, 340), Vector2(202, 180), "kenney_castle"))
		elements.append(element("prop", Vector2(42, 496), Vector2(82, 147), "kenney_tree", true))
	return {"background": "kenney_hills" if layered else "", "elements": elements}


static func element(kind: String, point: Vector2, size: Vector2, asset: String = "", front: bool = false) -> Dictionary:
	return {"kind": kind, "x": point.x, "y": point.y, "w": size.x, "h": size.y,
		"asset": asset, "front": front}


static func rect(item: Dictionary) -> Rect2:
	return Rect2(item.x, item.y, item.w, item.h)


static func clearance(point: Vector2) -> Rect2:
	# The standing capsule is 44 × 96, offset 2 px up. Reserve lateral room to move on landing.
	return Rect2(point + Vector2(-34, -52), Vector2(68, 100))


static func validate(layout: Variant, required_spawns: int = MatchManager.MAX_FIGHTERS) -> String:
	if not layout is Dictionary or not layout.get("elements") is Array:
		return "This arena file has an unreadable layout."
	if not AssetCatalog.valid_choice(layout.get("background"), "Backgrounds"):
		return "A background is missing. Choose an available background."
	var elements: Array = layout.elements
	if elements.size() > MAX_ELEMENTS:
		return "Remove some elements. An arena can hold up to %d." % MAX_ELEMENTS
	var platforms: Array[Rect2] = []
	var spawns: Array[Rect2] = []
	for item: Variant in elements:
		if not item is Dictionary or not item.get("kind") in ["platform", "prop", "spawn"]:
			return "This arena contains an unreadable element."
		for field in ["x", "y", "w", "h"]:
			var value: Variant = item.get(field)
			if not (value is int or value is float) or not is_finite(float(value)):
				return "This arena contains an unreadable position or size."
		if not item.get("front") is bool or not item.get("asset") is String:
			return "This arena contains an unreadable layer or asset."
		var area := rect(item)
		if item.kind == "spawn":
			spawns.append(clearance(area.position))
			continue
		if area.size.x < 16 or area.size.y < 16 or not BOUNDS.encloses(area):
			return "Move or resize each platform and prop to fit inside the arena (minimum 16 × 16)."
		if item.kind == "platform":
			platforms.append(area)
		elif item.asset.is_empty() or not AssetCatalog.valid_choice(item.asset, "Stage Objects"):
			return "A prop is missing. Remove it and choose an available prop."
	if spawns.size() < required_spawns or spawns.size() > MatchManager.MAX_FIGHTERS:
		return "Place %d–%d spawn points. You have %d." % [required_spawns, MatchManager.MAX_FIGHTERS, spawns.size()]
	for index in spawns.size():
		var body := spawns[index]
		if not BOUNDS.encloses(body):
			return "Move spawn %d away from the arena edge." % (index + 1)
		var floor_distance := INF
		var safe_floor := false
		for platform in platforms:
			if body.intersects(platform):
				return "Move spawn %d out of the platform." % (index + 1)
			if platform.position.y < body.end.y or platform.end.x <= body.position.x or platform.position.x >= body.end.x:
				continue
			var distance := platform.position.y - body.end.y
			if distance < floor_distance:
				floor_distance = distance
				safe_floor = platform.position.x <= body.position.x and platform.end.x >= body.end.x
			elif distance == floor_distance:
				safe_floor = safe_floor or (platform.position.x <= body.position.x and platform.end.x >= body.end.x)
		if not safe_floor or floor_distance > 180:
			return "Place spawn %d above a platform with room to land." % (index + 1)
		# Reserve the space fighters occupy as they drop to their starting floor.
		var landing_path := Rect2(body.position, body.size + Vector2(0, floor_distance))
		for other in range(index):
			if landing_path.intersects(spawns[other]):
				return "Move spawn %d away from spawn %d." % [index + 1, other + 1]
		spawns[index] = landing_path
	return ""
