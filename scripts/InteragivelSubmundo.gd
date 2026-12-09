class_name InteragivelSubmundo
extends Area3D

enum Tipo {
	PORTA_TELEPORTE,
	FALAR_AMELIA
}

@export var tipo: Tipo = Tipo.PORTA_TELEPORTE
@export var texto_prompt: String = "[E] Entrar no Submundo"
@export var destino_teleporte: Marker3D
@export var gerenciador: SubmundoManager


func _ready() -> void:
	monitoring = false
	monitorable = true


func obter_prompt() -> String:
	return texto_prompt


func interagir() -> void:
	if gerenciador == null:
		gerenciador = get_tree().current_scene as SubmundoManager
	if gerenciador == null:
		return

	if tipo == Tipo.PORTA_TELEPORTE:
		var player := get_tree().get_first_node_in_group("player") as Player
		gerenciador.teleportar_player(player, destino_teleporte)
	elif tipo == Tipo.FALAR_AMELIA:
		gerenciador.interagir_com_amelia()
