class_name GatilhoFase
extends Area3D

@export var fase_destino: GameManager.Phase = GameManager.Phase.CAFETERIA
@export var apenas_uma_vez: bool = true

var ativado: bool = false


func _ready() -> void:
	body_entered.connect(_ao_entrar)


func _ao_entrar(body: Node3D) -> void:
	if ativado and apenas_uma_vez:
		return

	if body.name == "Player" or body.is_in_group("player"):
		if GameManager.current_phase < fase_destino:
			GameManager.current_phase = fase_destino
			ativado = true
