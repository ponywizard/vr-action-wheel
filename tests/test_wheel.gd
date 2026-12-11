extends SceneTree

class RoomUI extends Node:
	var _desktop := false
	var hud_hidden := false
	var player_body: Node
	var camera: Node3D
	var inspector: Node
	var controllers := {}
	func hand_sample(_side: String) -> Dictionary: return {}
	func summon(_open := true) -> void: pass
	func _open_clothes() -> void: pass
	func toggle() -> void: pass

class RigWorld extends Node3D:
	var inventory: Node
	var grabber: Node
	var world_map: Node
	var settings_menu: Node
	var save_menu: Node
	var xr_active := true
	var title_active := false
	var player_sleeping := false

class RigBody extends Node3D:
	var controls_locked := false
	func _on_thruster(_stick: Vector2) -> void: pass

class ClosedPanel extends Node3D:
	var opened := false
	func close() -> void: opened = false

var called := 0

var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("WHEEL ", "PASS " if ok else "FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_environment("XDG_DATA_HOME").get_file().begins_with("vr-mod-check-"):
		printerr("Use the isolated pack runner.")
		quit(1)
		return
	var mods := root.get_node("Mods")
	var entry := mods.get_node_or_null("vr_action_wheel")
	var flags := OS.get_cmdline_user_args()
	check(is_instance_valid(entry) == ("--disabled" not in flags), "wheel pack switch")
	if "--world" in flags:
		await world_check(mods, "--resume" in flags)
	elif is_instance_valid(entry):
		var face: Script = load("res://mods/vr_action_wheel/wheel_face.gd")
		check(face.sector(Vector2.DOWN, 7) == 0 and face.sector(Vector2.RIGHT, 7) == 2 and face.sector(Vector2.LEFT, 7) == 5, "seven root wedges use XR up/right/left sectors")
		await controller_check(entry, mods)
		await quick_slots_check(entry)
	print("ACTION_WHEEL_DONE checks=%d failures=%d" % [checks, failures])
	quit(int(failures > 0))

func world_check(mods: Node, resume: bool) -> void:
	var save_script: Script = load("res://world/game_saves.gd")
	if resume:
		var rows: Array = save_script.catalogue()
		if rows.is_empty() or not save_script.stage(rows[0]):
			check(false, "stage isolated VR checkpoint")
			return
	else:
		save_script.stage_new_game()
	var game: Node = load("res://world/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not is_instance_valid(game.saves) or not game.saves.ready_to_save: await physics_frame
	check(mods.game == game, "world ready" + (" after resume" if resume else " on fresh start"))
	var entry := mods.get_node_or_null("vr_action_wheel")
	if entry != null:
		check(entry.game == game and not entry.available(), "desktop world keeps normal controls")
	if not resume:
		check(game.saves.save_slot(0), "request isolated VR checkpoint")
		while game.saves.busy: await physics_frame
		check(not save_script.catalogue().is_empty(), "checkpoint committed and listed")


func controller_check(entry: Node, mods: Node) -> void:
	var game := RigWorld.new()
	root.add_child(game)
	var ui := RoomUI.new()
	game.add_child(ui)
	game.inventory = ui
	ui.player_body = RigBody.new()
	ui.add_child(ui.player_body)
	ui.camera = Camera3D.new()
	ui.add_child(ui.camera)
	var gear: Node = load("res://world/inventory/briefcase_inventory.gd").new()
	gear._desktop = false
	gear.camera = ui.camera
	gear.wrist = Node3D.new()
	gear.case = ClosedPanel.new()
	gear.customizer = ClosedPanel.new()
	gear.add_child(gear.wrist)
	gear.add_child(gear.case)
	gear.add_child(gear.customizer)
	gear.wrist.hide()
	gear.case.hide()
	var pose := Transform3D(Basis.IDENTITY, Vector3(0, -0.18, -0.35))
	var sample := {"active": true, "pose": pose, "palm": pose.origin.normalized(), "grip": 0.0, "trigger": 0.0}
	gear._gesture(sample, 1.0)
	gear._quick_gesture(sample, 1.0)
	check(not gear.wrist.visible and not gear._quick_open, "sustained palm poses leave both menus closed")
	gear.free()
	ui.inspector = ui
	game.settings_menu = ui
	game.save_menu = ui
	game.world_map = load("res://world/ui/world_map_vr.gd").new()
	game.add_child(game.world_map)
	game.world_map.set_process(false)
	entry._world_ready(game)
	game.world_map._left_pressed(&"primary_click")
	check(is_instance_valid(entry.wheel) and not game.world_map.opened, "one left click opens only the wheel")
	if not is_instance_valid(entry.wheel): game.free(); return
	game.grabber = load("res://player/pony_grabber.gd").new()
	game.add_child(game.grabber)
	game.grabber.set_physics_process(false)
	entry._pony_page()
	var carry_expected: bool = mods.is_active("vr_interaction_fixes")
	for label in ["Pick up", "Bridal carry", "Put down"]:
		check(entry.face.labels.has(label) == carry_expected, label + " follows installed carry support")
	entry._root_page()
	var clock := root.get_node("TimeOfDay")
	clock.first_day = 8
	clock.day = 10
	clock.hours = 23.75
	entry.keyboard_mode = true
	entry._process(0.0)
	check(entry.face.weekday == "Wednesday" and entry.face.clock_text == "Day 3  23:45", "wheel uses the schedule weekday and the save's relative day")
	clock.day += 1
	clock.hours = 0.0
	entry._process(0.0)
	check(entry.face.weekday == "Thursday" and entry.face.clock_text == "Day 4  00:00", "open wheel advances through midnight")
	entry.keyboard_mode = false
	if "--wheel-preview" in OS.get_cmdline_user_args():
		entry.set_process(false)
		entry.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		check(entry.viewport.get_texture().get_image().save_png("user://wheel-preview.png") == OK, "render wheel preview")
	check(ui.player_body.has_meta("vr_action_wheel_open") and not ui.player_body.controls_locked, "wheel reserves sticks without taking a gameplay lock")
	entry._stick(Vector2.LEFT)
	entry._stick(Vector2.ZERO)
	check(entry.face.selected == -1, "starting with an already deflected stick takes no action")
	entry._stick(Vector2(-1, 1).normalized())
	entry._stick(Vector2.ZERO)
	check(entry.face.heading == "No mod actions", "empty mod menu offers a way back")
	entry._select(0)
	if "--vinyl_party" in OS.get_cmdline_user_args():
		var dj := mods.get_node("vinyl_party")
		dj.game = game
		dj.inventory = ui
		entry._mods_page()
		check(entry.face.labels.has("Place DJ booth"), "DJ registers its optional placement action")
		entry._select(entry.face.labels.find("Place DJ booth"))
		check(dj.placement_requested and not is_instance_valid(entry.wheel), "DJ selection queues exactly the normal physics placement")
		dj.placement_requested = false
		dj.saved_stage = true
		game.world_map._left_pressed(&"primary_click")
		entry._mods_page()
		check(entry.face.labels.has("Pack DJ booth"), "placed or saved booth offers pack-up")
		entry._select(entry.face.labels.find("Pack DJ booth"))
		check(not dj.saved_stage and not is_instance_valid(entry.wheel), "pack-up uses the DJ mod's normal removal action")
		dj.inventory = null
		dj.game = null
	else:
		entry.close()
	mods.add_filter("wheel_fixture", "vr_action_wheel.actions", _test_rows)
	game.world_map._left_pressed(&"primary_click")
	entry._mods_page()
	check(entry.actions.size() == 8 and entry.face.labels.has("More"), "six mod items plus navigation on a full page")
	entry._select(6)
	entry._select(0)
	check(called == 1 and not ui.player_body.has_meta("vr_action_wheel_open"), "second page dispatches once and releases sticks")
	mods.remove_filter("vr_action_wheel.actions", _test_rows)
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab, true)
	check(entry.keyboard_mode and is_instance_valid(entry.wheel), "room-scale keyboard opens the wheel")
	root.push_input(tab.duplicate(), true)
	check(not is_instance_valid(entry.wheel), "second Tab closes the wheel")
	game.world_map._left_pressed(&"primary_click")
	entry._world_closed(game)
	check(not is_instance_valid(entry.wheel) and not ui.player_body.has_meta("vr_action_wheel_open"), "world close releases wheel ownership")
	game.free()
	await process_frame

func _test_rows(rows: Array, _context: Dictionary) -> Array:
	for i in 7:
		rows.append({"id": str(i), "label": str(i), "run": func(): called += 1})
	return rows

func quick_slots_check(entry: Node) -> void:
	var rig := RigWorld.new()
	root.add_child(rig)
	var camera := Camera3D.new()
	camera.position.y = 1.6
	var body := RigBody.new()
	var right := XRController3D.new()
	var gear: Node3D = load("res://world/inventory/briefcase_inventory.gd").new()
	for node: Node in [camera, body, right, gear]: rig.add_child(node)
	gear.setup(camera, body, null, null, null, right)
	if root.get_node("Mods").is_active("vr_interaction_fixes"):
		check(gear.grab_router.get_script() == load("res://world/inventory/grab_router.gd"), "briefcase uses the installed grab router with both VR mods")
	var pose := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.2, -0.5))
	var sample := {"active": true, "pose": pose, "aim": pose}
	gear.set_hand_input("right", sample)
	rig.inventory = gear
	rig.save_menu = RoomUI.new()
	rig.world_map = load("res://world/ui/world_map_vr.gd").new()
	rig.add_child(rig.save_menu)
	rig.add_child(rig.world_map)
	rig.world_map.set_process(false)
	entry._world_ready(rig)
	gear.inventory.grant("carrot", 3)
	gear.inventory.grant("spray-bottle")
	# Equip a third item through the game's normal inventory route before opening the wheel.
	var apple: int = gear.inventory.grant("apple")
	gear.inventory.move_slot(apple, 7)
	check(gear._select_slot("right", 7, pose), "start with an apple equipped")
	rig.world_map._left_pressed(&"primary_click")
	check(entry.face.labels == ["Briefcase", "Quick slots", "Wardrobe", "Ponies", "Map", "Saved games", "Mod actions"], "seven root actions leave Settings on its dedicated button")
	entry._stick(Vector2.ZERO)
	entry._stick(Vector2(1, 1).normalized())
	entry._stick(Vector2.ZERO)
	check(entry.face.heading == "Quick slots" and entry.face.labels.size() == 6 and not gear._quick_open, "tilt and centre opens five radial slots and Back")
	var face: Control = entry.face
	check(face.items.size() == 5 and face.items[0].id == "carrot" and face.items[0].count == 3 and face.items[0].icon != null and face.labels[1] == "Water spray bottle" and face.labels[4] == "Empty", "wheel shows the actual names, icon, stack count and empty numbered positions")
	entry._stick(Vector2.ZERO)
	entry._stick(Vector2.DOWN)
	gear.inventory.move_slot(0, 2)
	entry._stick(Vector2.DOWN)
	entry._stick(Vector2.ZERO)
	check(is_instance_valid(entry.wheel) and face.selected == -1 and face.labels[0] == "Empty" and face.items[2].count == 3, "moving a highlighted item refreshes the open wheel and cancels the stale selection")
	entry._select(4)
	check(not is_instance_valid(entry.wheel) and gear.held.is_empty() and gear.inventory.slots[4].get("id") == "apple" and gear.inventory.loans.is_empty(), "empty wedge stores the equipped item in that exact slot")
	entry.toggle()
	entry._select(1)
	if "--wheel-preview" in OS.get_cmdline_user_args():
		entry.set_process(false)
		entry._highlight(2)
		entry.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		check(entry.viewport.get_texture().get_image().save_png("user://quick-slots.png") == OK, "render quick slot preview")
	entry._select(0)
	check(is_instance_valid(entry.wheel) and entry.face.hint == "Slot is empty" and gear.held.is_empty(), "choosing an empty slot empty-handed leaves the wheel usable")
	gear.set_hand_input("right", {"active": false})
	entry._select(2)
	check(is_instance_valid(entry.wheel) and gear.held.is_empty(), "tracking loss prevents an equip")
	gear.set_hand_input("right", sample)
	entry._stick(Vector2.ZERO)
	entry._stick(Vector2(0.866, -0.5))
	entry._stick(Vector2.ZERO)
	check(not is_instance_valid(entry.wheel) and gear.held.has("right") and gear.held.right.get_meta("item_id") == "carrot" and gear.inventory.available(2) == 2, "tilt and centre equips one item in the right hand through the native store")
	for code: int in [KEY_TAB, KEY_RIGHT, KEY_RIGHT, KEY_ENTER, KEY_RIGHT, KEY_RIGHT, KEY_ENTER]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		root.push_input(key, true)
	check(gear.held.right.get_meta("item_id") == "spray-bottle" and gear.inventory.available(2) == 3 and gear.inventory.loans.size() == 1, "keyboard radial selection swaps equipment in one inventory transaction")
	entry.toggle()
	entry._select(1)
	entry._select(5)
	check(entry.face.heading == "Actions" and not gear._quick_open, "Back returns to the root wheel without a wrist panel")
	entry._world_closed(rig)
	rig.free()
