class_name GatilhoEscadaCasa
extends Area3D

@export var gerenciador_casa: EventosCasa


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		if gerenciador_casa == null:
			gerenciador_casa = _encontrar_eventos_casa(get_tree().current_scene)
		if gerenciador_casa:
			gerenciador_casa.ao_descer_escadas_pos_banho()


func _encontrar_eventos_casa(no: Node) -> EventosCasa:
	if no is EventosCasa:
		return no
	for filho in no.get_children():
		var achado := _encontrar_eventos_casa(filho)
		if achado != null:
			return achado
	return null
