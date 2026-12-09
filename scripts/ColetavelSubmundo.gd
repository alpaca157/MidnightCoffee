extends Area3D

@export var id_item: String = "espelho_submundo"
@export var nome_item: String = "Espelho Amaldiçoado"
@export var modelo_3d: PackedScene
@export var icone: Texture2D
@export var texto_prompt: String = "[E] Pegar"

var _coletado: bool = false

func _ready() -> void:
	visible = true
	monitoring = true
	monitorable = true
	for filho in get_children():
		if filho is Node3D:
			filho.visible = true

func obter_prompt() -> String:
	return "" if _coletado else texto_prompt

func interagir() -> void:
	if _coletado:
		return
	_coletado = true

	var dados := {
		"id": id_item,
		"nome": nome_item,
		"icone": icone,
		"modelo_3d": modelo_3d,
		"tipo_efeito": "NaoConsumivel",
		"nao_consumivel": true,
		"pago": true,
		"quantidade": 1
	}

	var adicionou := false
	for i in range(GameManager.slots.size()):
		if GameManager.slots[i].is_empty():
			GameManager.slots[i] = dados
			GameManager.slot_selecionado = i
			GameManager.inventario_atualizado.emit()
			adicionou = true
			break

	if not adicionou and GameManager.slots.size() > 0:
		var idx := clampi(GameManager.slot_selecionado, 0, GameManager.slots.size() - 1)
		GameManager.slots[idx] = dados
		GameManager.inventario_atualizado.emit()

	var manager := get_tree().current_scene
	if manager and manager.has_method("registrar_item_coletado"):
		manager.registrar_item_coletado(id_item, self)

	var pai := get_parent()
	if pai is Node3D and pai != get_tree().current_scene and pai.name != "InteracoesSubmundo":
		pai.visible = false
	queue_free()
