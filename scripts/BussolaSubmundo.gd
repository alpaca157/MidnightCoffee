class_name BussolaSubmundo
extends Node3D

@export var gerenciador: SubmundoManager


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	if gerenciador == null:
		gerenciador = get_tree().current_scene as SubmundoManager
	if gerenciador == null:
		return

	var alvo := gerenciador.obter_alvo_atual_bussola()
	if alvo == null:
		# Se já terminou tudo, a agulha gira devagar sem rumo
		rotate_y(2.0 * delta)
		return

	var dir := alvo.global_position - global_position
	dir.y = 0.0
	if dir.length() > 0.1:
		var angulo_mundo := atan2(-dir.x, -dir.z)
		global_rotation.y = lerp_angle(global_rotation.y, angulo_mundo, 7.0 * delta)
