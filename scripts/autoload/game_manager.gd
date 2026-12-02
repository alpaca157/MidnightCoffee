extends Node

signal inventario_atualizado
signal dinheiro_atualizado(novo_valor: float)
signal item_consumido(tipo_efeito: String, duracao: float, nome_item: String)
signal consumo_bloqueado(motivo: String)
signal slot_selecionado_alterado(novo_indice: int)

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
var slot_selecionado: int = 0

var progression_flags: Dictionary = {
	"cafeteria_closed": false,
	"basement_unlocked": false,
	"puzzle_1_solved": false,
	"puzzle_2_solved": false,
	"puzzle_3_solved": false
}

var is_being_chased: bool = false
var is_hiding_in_locker: bool = false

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
	slot_selecionado = 0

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
	slot_selecionado_alterado.emit(slot_selecionado)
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
# INVENTÁRIO (4 SLOTS), CARTEIRA E CONSUMO
# =========================================================

func selecionar_slot(indice: int) -> void:
	slot_selecionado = clampi(indice, 0, MAX_SLOTS - 1)
	slot_selecionado_alterado.emit(slot_selecionado)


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


func adicionar_item(
	id: String,
	nome: String,
	descricao: String,
	preco: float,
	pago: bool = false,
	icone: Texture2D = null,
	modelo_3d: PackedScene = null,
	tipo_efeito: String = "Comida/Bebida Normal",
	duracao_efeito: float = 10.0
) -> bool:
	for i in range(MAX_SLOTS):
		if slots[i].is_empty():
			slots[i] = {
				"id": id,
				"nome": nome,
				"descricao": descricao,
				"preco": preco,
				"pago": pago,
				"icone": icone,
				"modelo_3d": modelo_3d,
				"tipo_efeito": tipo_efeito,
				"duracao_efeito": duracao_efeito
			}
			inventario_atualizado.emit()
			return true
	return false


func remover_item_indice(indice: int) -> void:
	if indice >= 0 and indice < MAX_SLOTS:
		slots[indice] = {}
		inventario_atualizado.emit()


func consumir_item_selecionado() -> bool:
	if slot_selecionado < 0 or slot_selecionado >= slots.size():
		return false

	var item = slots[slot_selecionado]
	if item == null or (item is Dictionary and item.is_empty()):
		return false

	var tipo_efeito: String = item.get("tipo_efeito", "Comida/Bebida Normal")
	var duracao: float = float(item.get("duracao_efeito", 10.0))
	var nome_item: String = item.get("nome", "Item")

	slots[slot_selecionado] = {}
	if has_signal("inventario_atualizado"):
		inventario_atualizado.emit()

	var efeitos := get_tree().get_nodes_in_group("efeito_consumo")
	if not efeitos.is_empty() and efeitos[0].has_method("aplicar_efeito"):
		efeitos[0].aplicar_efeito(tipo_efeito, duracao, nome_item)

	return true


func consumir_item_indice(indice: int) -> bool:
	if indice < 0 or indice >= MAX_SLOTS or slots[indice].is_empty():
		return false

	var item: Dictionary = slots[indice]

	# Impede consumir um produto antes de pagar no caixa
	if not item.get("pago", true):
		consumo_bloqueado.emit("Pague %s no caixa antes de consumir!" % item.get("nome", "o item"))
		return false

	var efeito: String = item.get("tipo_efeito", "Comida/Bebida Normal")
	var duracao: float = float(item.get("duracao_efeito", 10.0))
	var nome: String = item.get("nome", "Item")

	slots[indice] = {}
	inventario_atualizado.emit()
	item_consumido.emit(efeito, duracao, nome)
	return true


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
