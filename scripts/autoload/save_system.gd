extends Node

const MAX_SLOTS: int = 4
const SAVE_VERSION: String = "1.0"


func get_slot_path(slot: int) -> String:
	var valid_slot: int = clampi(slot, 1, MAX_SLOTS)
	return "user://midnight_save_%d.json" % valid_slot


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))


func get_first_available_slot() -> int:
	for i in range(1, MAX_SLOTS + 1):
		if not has_save(i):
			return i
	return 1


func save_game(slot: int = -1) -> Dictionary:
	var validation: Dictionary = GameManager.can_save_game()
	if not validation["allowed"]:
		return {"success": false, "message": validation["reason"]}

	var target_slot: int = GameManager.active_save_slot if slot == -1 else clampi(slot, 1, MAX_SLOTS)
	GameManager.active_save_slot = target_slot

	var player_pos: Array[float] = [0.0, 0.0, 0.0]
	var player_rot_y: float = 0.0
	var player_node: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player_node != null:
		player_pos = [
			player_node.global_position.x,
			player_node.global_position.y,
			player_node.global_position.z
		]
		player_rot_y = player_node.rotation.y

	var car_pos: Array[float] = [0.0, 0.0, 0.0]
	var car_rot_y: float = 0.0
	var in_car: bool = true
	var car_node: Node3D = get_tree().get_first_node_in_group("veiculo") as Node3D
	if car_node != null:
		car_pos = [
			car_node.global_position.x,
			car_node.global_position.y,
			car_node.global_position.z
		]
		car_rot_y = car_node.rotation.y
		if "jogador_no_carro" in car_node:
			in_car = car_node.jogador_no_carro

	var save_data: Dictionary = {
		"save_version": SAVE_VERSION,
		"slot": target_slot,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"current_scene": GameManager.current_scene_path,
		"current_phase": int(GameManager.current_phase),
		"player_data": {
			"position": player_pos,
			"rotation_y": player_rot_y,
			"in_car": in_car,
			"car_position": car_pos,
			"car_rotation_y": car_rot_y,
			"money": GameManager.money,
			"inventory": GameManager.inventory.duplicate(),
			"equipped_item": GameManager.equipped_item
		},
		"progression_flags": GameManager.progression_flags.duplicate(true)
	}

	var file := FileAccess.open(get_slot_path(target_slot), FileAccess.WRITE)
	if file == null:
		return {"success": false, "message": "Erro de permissão ao gravar o arquivo de save."}

	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()
	return {"success": true, "message": "Jogo salvo no Slot %d!" % target_slot}


func get_slot_metadata(slot: int) -> Dictionary:
	if not has_save(slot):
		return {"exists": false, "slot": slot}

	var file := FileAccess.open(get_slot_path(slot), FileAccess.READ)
	if file == null:
		return {"exists": false, "slot": slot}

	var content: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"exists": false, "slot": slot}

	var data: Dictionary = parsed
	return {
		"exists": true,
		"slot": slot,
		"timestamp": data.get("timestamp", "Data desconhecida"),
		"current_phase": int(data.get("current_phase", 0)),
		"phase_name": GameManager.get_phase_display_name(int(data.get("current_phase", 0))),
		"money": int(data.get("player_data", {}).get("money", 50)),
		"raw_data": data
	}


func load_game(slot: int) -> bool:
	var meta: Dictionary = get_slot_metadata(slot)
	if not meta.get("exists", false):
		return false

	var data: Dictionary = meta["raw_data"]
	var player_data: Dictionary = data.get("player_data", {})
	var pos_arr: Array = player_data.get("position", [0.0, 0.0, 0.0])

	GameManager.active_save_slot = clampi(slot, 1, MAX_SLOTS)
	GameManager.current_phase = int(data.get("current_phase", 0)) as GameManager.Phase
	GameManager.money = int(player_data.get("money", 50))
	GameManager.equipped_item = str(player_data.get("equipped_item", ""))

	GameManager.inventory.clear()
	for item in player_data.get("inventory", []):
		GameManager.inventory.append(str(item))

	GameManager.progression_flags = data.get("progression_flags", {}).duplicate(true)
	GameManager.is_being_chased = false
	GameManager.is_hiding_in_locker = false

	if pos_arr.size() >= 3:
		GameManager.pending_player_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		GameManager.pending_player_rotation_y = float(player_data.get("rotation_y", 0.0))
		GameManager.has_pending_transform = true

	var target_scene: String = str(data.get("current_scene", GameManager.SCENE_PHASE_0_ESTRADA))
	GameManager.change_scene_to(target_scene)

	await get_tree().process_frame
	await get_tree().process_frame
	var car_arr: Array = player_data.get("car_position", [])
	var car_node: Node3D = get_tree().get_first_node_in_group("veiculo") as Node3D
	var player_node: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if car_node != null and car_arr.size() >= 3:
		car_node.global_position = Vector3(float(car_arr[0]), float(car_arr[1]), float(car_arr[2]))
		car_node.rotation.y = float(player_data.get("car_rotation_y", 0.0))
		var was_in_car: bool = bool(player_data.get("in_car", true))
		if not was_in_car and player_node != null and car_node.has_method("sair_do_carro"):
			player_node.global_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
			player_node.rotation.y = float(player_data.get("rotation_y", 0.0))
			car_node.jogador_no_carro = false
			player_node.entrar_modo_a_pe(car_node)

	return true


func delete_save(slot: int) -> void:
	var path: String = get_slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
