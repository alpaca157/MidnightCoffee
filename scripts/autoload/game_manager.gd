extends Node

signal inventario_atualizado
signal dinheiro_atualizado(novo_valor: float)

enum Phase {
	ESTRADA = 0,
	CAFETERIA = 1,
	INVESTIGACAO = 2,
	SUBMUNDO = 3,
	CLIMAX = 4
}

const SCENE_MAIN_MENU: String = "res://scenes/ui/main_menu.tscn"
const SCENE_PHASE_0_ESTRADA: String = "res://scenes/environment/estrada.tscn"
const MAX_SLOTS: int = 4

var current_phase: Phase = Phase.ESTRADA
var current_scene_path: String = SCENE_PHASE_0_ESTRADA
var active_save_slot: int = 1

var money: int = 50
var dinheiro: float = 50.0
var inventory: Array[String] = []
var equipped_item: String = ""
var slots: Array[Dictionary] = [{}, {}, {}, {}]

var progression_flags: Dictionary = {
	"cafeteria_closed": false,
	"basement_unlocked": false,
	"puzzle_1_solved": false,
	"puzzle_2_solved": false,
	"puzzle_3_solved": false
}

# Estados de restrição de salvamento no Submundo
var is_being_chased: bool = false
var is_hiding_in_locker: bool = false

# Posição pendente ao carregar um save
var pending_player_position: Vector3 = Vector3.ZERO
var pending_player_rotation_y: float = 0.0
var has_pending_transform: bool = false


func start_new_game(slot: int = 1) -> void:
	active_save_slot = clampi(slot, 1, 4)
	current_phase = Phase.ESTRADA
	current_scene_path = SCENE_PHASE_0_ESTRADA

	money = 50
	dinheiro = 50.0
	inventory.clear()
	equipped_item = ""
	slots = [{}, {}, {}, {}]

	is_being_chased = false
	is_hiding_in_locker = false
	has_pending_transform = false
	progression_flags = {
		"cafeteria_closed": false,
		"basement_unlocked": false,
		"puzzle_1_solved": false,
		"puzzle_2_solved": false,
		"puzzle_3_solved": false
	}

	dinheiro_atualizado.emit(dinheiro)
	inventario_atualizado.emit()
	get_tree().paused = false
	change_scene_to(SCENE_PHASE_0_ESTRADA)


func can_save_game() -> Dictionary:
	if current_phase == Phase.SUBMUNDO:
		if is_being_chased:
			return {"allowed": false, "reason": "Não é possível salvar enquanto está sendo perseguida!"}
		if is_hiding_in_locker:
			return {"allowed": false, "reason": "Não é possível salvar escondida dentro de um armário!"}
	return {"allowed": true, "reason": ""}


func get_phase_display_name(phase_id: int) -> String:
	match phase_id:
		Phase.ESTRADA:
			return "Fase 0 - Estrada e Floresta"
		Phase.CAFETERIA:
			return "Fase 1 - Cafeteria Midnight Coffee"
		Phase.INVESTIGACAO:
			return "Fase 2 - Investigação Noturna"
		Phase.SUBMUNDO:
			return "Fase 3 - O Submundo"
		Phase.CLIMAX:
			return "Fase 4 - O Ritual"
		_:
			return "Desconhecido"


func change_scene_to(scene_path: String) -> void:
	current_scene_path = scene_path
	get_tree().paused = false
	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)
	else:
		push_warning("Cena ainda não criada no projeto: " + scene_path)


func return_to_main_menu() -> void:
	is_being_chased = false
	is_hiding_in_locker = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	change_scene_to(SCENE_MAIN_MENU)


# =========================================================
# INVENTÁRIO (4 SLOTS) E CARTEIRA
# =========================================================

func adicionar_gorjeta(valor: float) -> void:
	if valor <= 0.0:
		return
	dinheiro += valor
	money = int(dinheiro)
	dinheiro_atualizado.emit(dinheiro)


func tem_espaco_livre() -> bool:
	for slot in slots:
		if slot.is_empty():
			return true
	return false


func adicionar_item(id: String, nome: String, descricao: String, preco: float, pago: bool = false, icone: Texture2D = null) -> bool:
	for i in range(MAX_SLOTS):
		if slots[i].is_empty():
			slots[i] = {
				"id": id,
				"nome": nome,
				"descricao": descricao,
				"preco": preco,
				"pago": pago,
				"icone": icone
			}
			inventario_atualizado.emit()
			return true
	return false


func remover_item_indice(indice: int) -> void:
	if indice >= 0 and indice < MAX_SLOTS:
		slots[indice] = {}
		inventario_atualizado.emit()


func obter_itens_nao_pagos() -> Array[Dictionary]:
	var pendentes: Array[Dictionary] = []
	for slot in slots:
		if not slot.is_empty() and not slot.get("pago", true):
			pendentes.append(slot)
	return pendentes


func calcular_total_nao_pago() -> float:
	var total: float = 0.0
	for item in obter_itens_nao_pagos():
		total += float(item.get("preco", 0.0))
	return total


func tentar_pagar_compras() -> String:
	var total: float = calcular_total_nao_pago()
	if total <= 0.0 and obter_itens_nao_pagos().is_empty():
		return "sem_itens"

	if dinheiro < total:
		return "sem_dinheiro"

	dinheiro -= total
	money = int(dinheiro)

	for i in range(MAX_SLOTS):
		if not slots[i].is_empty() and not slots[i].get("pago", true):
			slots[i]["pago"] = true

	dinheiro_atualizado.emit(dinheiro)
	inventario_atualizado.emit()
	return "ok"
