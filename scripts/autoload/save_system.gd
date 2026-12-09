extends Node

const MAX_SLOTS: int = 4
const SAVE_VERSION: String = "1.3"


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


func _serializar_slots() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for s in GameManager.slots:
		if s.is_empty():
			lista.append({})
			continue

		var icone_path := ""
		if s.get("icone") is Resource and s["icone"].resource_path != "":
			icone_path = s["icone"].resource_path

		var modelo_path := ""
		if s.get("modelo_3d") is Resource and s["modelo_3d"].resource_path != "":
			modelo_path = s["modelo_3d"].resource_path

		lista.append({
			"id": str(s.get("id", "")),
			"id_cafeteria": str(s.get("id_cafeteria", "")),
			"nome": str(s.get("nome", "")),
			"descricao": str(s.get("descricao", "")),
			"preco": float(s.get("preco", 0.0)),
			"pago": bool(s.get("pago", true)),
			"nao_consumivel": bool(s.get("nao_consumivel", false)),
			"icone_path": icone_path,
			"modelo_3d_path": modelo_path,
			"tipo_efeito": str(s.get("tipo_efeito", "Comida/Bebida Normal")),
			"duracao_efeito": float(s.get("duracao_efeito", 10.0))
		})
	return lista


func _desserializar_slots(slots_salvos: Array) -> void:
	GameManager.slots = [{}, {}, {}, {}]
	for i in range(mini(slots_salvos.size(), GameManager.MAX_SLOTS)):
		var raw = slots_salvos[i]
		if not (raw is Dictionary) or raw.is_empty():
			continue

		var icone_res: Texture2D = null
		var icone_path: String = str(raw.get("icone_path", ""))
		if icone_path != "" and ResourceLoader.exists(icone_path):
			icone_res = load(icone_path) as Texture2D

		var modelo_res: PackedScene = null
		var modelo_path: String = str(raw.get("modelo_3d_path", ""))
		if modelo_path != "" and ResourceLoader.exists(modelo_path):
			modelo_res = load(modelo_path) as PackedScene

		var item_dict: Dictionary = {
			"id": str(raw.get("id", "")),
			"nome": str(raw.get("nome", "")),
			"descricao": str(raw.get("descricao", "")),
			"preco": float(raw.get("preco", 0.0)),
			"pago": bool(raw.get("pago", true)),
			"nao_consumivel": bool(raw.get("nao_consumivel", false)),
			"icone": icone_res,
			"modelo_3d": modelo_res,
			"tipo_efeito": str(raw.get("tipo_efeito", "Comida/Bebida Normal")),
			"duracao_efeito": float(raw.get("duracao_efeito", 10.0))
		}
		if str(raw.get("id_cafeteria", "")) != "":
			item_dict["id_cafeteria"] = str(raw["id_cafeteria"])

		GameManager.slots[i] = item_dict


func _encontrar_submundo_manager(no: Node) -> Node:
	if no == null:
		return null
	if no.has_method("exportar_estado_save"):
		return no
	for filho in no.get_children():
		var achado := _encontrar_submundo_manager(filho)
		if achado != null:
			return achado
	return null


func save_game(slot: int = -1) -> Dictionary:
	var validation: Dictionary = GameManager.can_save_game()
	if not validation["allowed"]:
		return {"success": false, "message": validation["reason"]}

	var target_slot: int = GameManager.active_save_slot if slot == -1 else clampi(slot, 1, MAX_SLOTS)
	GameManager.active_save_slot = target_slot

	var cena_atual := get_tree().current_scene
	var caminho_cena_real: String = GameManager.current_scene_path
	if cena_atual and cena_atual.scene_file_path != "":
		caminho_cena_real = cena_atual.scene_file_path
		GameManager.current_scene_path = caminho_cena_real

	var player_pos: Array[float] = [0.0, 0.0, 0.0]
	var player_rot_y: float = 0.0
	var in_car: bool = false

	var player_node: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player_node != null:
		player_pos = [
			player_node.global_position.x,
			player_node.global_position.y,
			player_node.global_position.z
		]
		player_rot_y = player_node.rotation.y
		if "no_carro" in player_node:
			in_car = bool(player_node.no_carro)

	var car_pos: Array[float] = [0.0, 0.0, 0.0]
	var car_rot_y: float = 0.0
	var motor_ligado: bool = false
	var radio_ligado: bool = false

	var car_node: Node3D = get_tree().get_first_node_in_group("veiculo") as Node3D
	if car_node != null:
		car_pos = [
			car_node.global_position.x,
			car_node.global_position.y,
			car_node.global_position.z
		]
		car_rot_y = car_node.rotation.y
		if "motor_ligado" in car_node:
			motor_ligado = bool(car_node.motor_ligado)
		if "radio_ligado" in car_node:
			radio_ligado = bool(car_node.radio_ligado)

	var cafeteria_data := {
		"turno_ativo": CafeteriaManager.turno_ativo,
		"clientes_atendidos": CafeteriaManager.clientes_atendidos,
		"pedido_atual": CafeteriaManager.pedido_atual,
		"item_na_mao": CafeteriaManager.item_na_mao,
		"turno_encerrado": CafeteriaManager.turno_encerrado,
		"porta_fundos_liberada": CafeteriaManager.porta_fundos_liberada
	}

	var submundo_data: Dictionary = {}
	var sub_mgr := _encontrar_submundo_manager(cena_atual)
	if sub_mgr != null:
		submundo_data = sub_mgr.exportar_estado_save()

	var save_data: Dictionary = {
		"save_version": SAVE_VERSION,
		"slot": target_slot,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"current_scene": caminho_cena_real,
		"current_phase": int(GameManager.current_phase),
		"player_data": {
			"position": player_pos,
			"rotation_y": player_rot_y,
			"in_car": in_car,
			"car_position": car_pos,
			"car_rotation_y": car_rot_y,
			"motor_ligado": motor_ligado,
			"radio_ligado": radio_ligado,
			"money": GameManager.dinheiro,
			"inventory": GameManager.inventory.duplicate(),
			"slots": _serializar_slots(),
			"slot_selecionado": GameManager.slot_selecionado,
			"equipped_item": GameManager.equipped_item
		},
		"cafeteria_data": cafeteria_data,
		"submundo_data": submundo_data,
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
		"money": float(data.get("player_data", {}).get("money", 50.0)),
		"raw_data": data
	}


func load_game(slot: int) -> bool:
	var meta: Dictionary = get_slot_metadata(slot)
	if not meta.get("exists", false):
		return false

	var data: Dictionary = meta["raw_data"]
	var player_data: Dictionary = data.get("player_data", {})
	var pos_arr: Array = player_data.get("position", [0.0, 0.0, 0.0])
	var car_arr: Array = player_data.get("car_position", [0.0, 0.0, 0.0])

	GameManager.resetar_estado_completo()

	GameManager.active_save_slot = clampi(slot, 1, MAX_SLOTS)
	GameManager.current_phase = int(data.get("current_phase", 0)) as GameManager.Phase
	GameManager.dinheiro = float(player_data.get("money", 50.0))
	GameManager.money = int(GameManager.dinheiro)
	GameManager.equipped_item = str(player_data.get("equipped_item", ""))
	GameManager.slot_selecionado = int(player_data.get("slot_selecionado", 0))

	GameManager.inventory.clear()
	for item in player_data.get("inventory", []):
		GameManager.inventory.append(str(item))

	_desserializar_slots(player_data.get("slots", []))

	GameManager.progression_flags = data.get("progression_flags", {}).duplicate(true)
	GameManager.is_being_chased = false
	GameManager.is_hiding_in_locker = false

	var cafe_data: Dictionary = data.get("cafeteria_data", {})
	if not cafe_data.is_empty():
		CafeteriaManager.turno_ativo = bool(cafe_data.get("turno_ativo", false))
		CafeteriaManager.clientes_atendidos = int(cafe_data.get("clientes_atendidos", 0))
		CafeteriaManager.pedido_atual = str(cafe_data.get("pedido_atual", ""))
		CafeteriaManager.item_na_mao = str(cafe_data.get("item_na_mao", ""))
		CafeteriaManager.turno_encerrado = bool(cafe_data.get("turno_encerrado", false))
		CafeteriaManager.porta_fundos_liberada = bool(cafe_data.get("porta_fundos_liberada", false))
		CafeteriaManager._atualizar_textos_hud()

	var sub_data: Dictionary = data.get("submundo_data", {})
	if not sub_data.is_empty():
		GameManager.has_pending_submundo = true
		GameManager.pending_submundo_data = sub_data.duplicate(true)

	if pos_arr.size() >= 3:
		GameManager.pending_player_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		GameManager.pending_player_rotation_y = float(player_data.get("rotation_y", 0.0))

	if car_arr.size() >= 3:
		GameManager.pending_car_position = Vector3(float(car_arr[0]), float(car_arr[1]), float(car_arr[2]))
		GameManager.pending_car_rotation_y = float(player_data.get("car_rotation_y", 0.0))

	GameManager.pending_in_car = bool(player_data.get("in_car", false))
	GameManager.pending_motor_ligado = bool(player_data.get("motor_ligado", false))
	GameManager.pending_radio_ligado = bool(player_data.get("radio_ligado", false))
	GameManager.has_pending_transform = true

	var target_scene: String = str(data.get("current_scene", GameManager.SCENE_PHASE_0_ESTRADA))
	GameManager.change_scene_to(target_scene)
	GameManager.dinheiro_atualizado.emit(GameManager.dinheiro)
	GameManager.inventario_atualizado.emit()
	GameManager.slot_selecionado_alterado.emit(GameManager.slot_selecionado)
	return true


func delete_save(slot: int) -> void:
	var path: String = get_slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
