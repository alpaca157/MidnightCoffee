class_name BussolaHud3D
extends Node3D

@export var gerenciador: SubmundoManager
## Ajuste em graus (0, 90, -90 ou 180) caso a ponta vermelha do seu modelo aponte para outro lado
@export var offset_graus_ponta: float = 0.0
## Eleva a agulha levemente para não ficar embutida no mostrador
@export var elevacao_agulha: float = 0.03
## Marque se o modelo do Sketchfab girar a agulha no eixo Z em vez do eixo Y
@export var girar_no_eixo_z: bool = false

var _elevacao_aplicada: bool = false


func _ready() -> void:
	if not _elevacao_aplicada:
		_elevacao_aplicada = true
		if girar_no_eixo_z:
			position.z += elevacao_agulha
		else:
			position.y += elevacao_agulha


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	if gerenciador == null:
		gerenciador = _encontrar_submundo_manager(get_tree().current_scene)
	if gerenciador == null:
		return

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return

	var alvo := gerenciador.obter_alvo_atual_bussola()
	if alvo == null or not is_instance_valid(alvo):
		if girar_no_eixo_z:
			rotate_z(2.0 * delta)
		else:
			rotate_y(2.0 * delta)
		return

	# Direção horizontal (X, Z) do Player até o objetivo no mundo 3D
	var dir_alvo := alvo.global_position - player.global_position
	dir_alvo.y = 0.0
	if dir_alvo.length_squared() < 0.01:
		return
	dir_alvo = dir_alvo.normalized()

	# Direção real para onde a câmera do Player está olhando no plano horizontal
	var frente_player := -player.camera_player.global_transform.basis.z
	frente_player.y = 0.0
	if frente_player.length_squared() < 0.001:
		frente_player = -player.global_transform.basis.z
	frente_player = frente_player.normalized()

	# Ângulo assinado entre a visão do Player e o alvo (-PI a PI)
	var angulo_relativo := frente_player.signed_angle_to(dir_alvo, Vector3.UP)
	var rotacao_final := angulo_relativo + deg_to_rad(offset_graus_ponta)

	if girar_no_eixo_z:
		rotation.z = lerp_angle(rotation.z, rotacao_final, 12.0 * delta)
	else:
		rotation.y = lerp_angle(rotation.y, rotacao_final, 12.0 * delta)


func _encontrar_submundo_manager(no: Node) -> SubmundoManager:
	if no is SubmundoManager:
		return no
	for filho in no.get_children():
		var achado := _encontrar_submundo_manager(filho)
		if achado != null:
			return achado
	return null
