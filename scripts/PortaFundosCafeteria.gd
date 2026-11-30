class_name PortaFundosCafeteria
extends Area3D

@export_group("Teleporte")
@export var nome_destino_fundos: String = "DestinoFundos"

@export_group("Iluminação - Anoitecer")
@export var rotacao_sol_anoitecer: Vector3 = Vector3(-12.0, 45.0, 0.0)
@export var cor_sol_anoitecer: Color = Color("#FF7A45")
@export var energia_sol_anoitecer: float = 0.35
@export var cor_ambiente_anoitecer: Color = Color("#2B3552")
@export var energia_ambiente_anoitecer: float = 0.45
@export var cor_ceu_topo_anoitecer: Color = Color("#131B36")
@export var cor_ceu_horizonte_anoitecer: Color = Color("#C95B3C")

var ja_usou: bool = false


func obter_prompt() -> String:
	if not CafeteriaManager.porta_fundos_liberada:
		return "Trancada (termine o turno antes)"
	return "[E] Sair pelos fundos (Ir para casa)"


func interagir() -> void:
	if ja_usou or not CafeteriaManager.porta_fundos_liberada:
		return

	var cena := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null and cena:
		player = cena.find_child("Player", true, false) as CharacterBody3D

	var destino_fundos: Node3D = null
	if cena:
		destino_fundos = cena.find_child(nome_destino_fundos, true, false) as Node3D

	if player == null or destino_fundos == null:
		push_warning("PortaFundosCafeteria: Não encontrei 'Player' ou '" + nome_destino_fundos + "' na cena!")
		return

	ja_usou = true
	await _transicao_e_teleporte(player, destino_fundos)


func _transicao_e_teleporte(player: CharacterBody3D, destino_fundos: Node3D) -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 50
	add_child(canvas)

	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	canvas.add_child(fade)

	var tween_in := create_tween()
	tween_in.tween_property(fade, "color:a", 1.0, 0.35)
	await tween_in.finished

	# Teleporta o player para o Marker3D dos fundos
	player.velocity = Vector3.ZERO
	player.global_position = destino_fundos.global_position
	player.global_rotation = Vector3(0.0, destino_fundos.global_rotation.y, 0.0)

	# Muda a luz e o céu para anoitecer
	_aplicar_iluminacao_anoitecer()

	await get_tree().create_timer(0.15).timeout

	var tween_out := create_tween()
	tween_out.tween_property(fade, "color:a", 0.0, 0.45)
	await tween_out.finished

	canvas.queue_free()


func _aplicar_iluminacao_anoitecer() -> void:
	var cena := get_tree().current_scene
	if cena == null:
		return

	var sol := cena.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	var world_environment := cena.find_child("WorldEnvironment", true, false) as WorldEnvironment

	if sol:
		sol.rotation_degrees = rotacao_sol_anoitecer
		sol.light_color = cor_sol_anoitecer
		sol.light_energy = energia_sol_anoitecer

	if world_environment and world_environment.environment:
		var env := world_environment.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = cor_ambiente_anoitecer
		env.ambient_light_energy = energia_ambiente_anoitecer

		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = cor_ceu_topo_anoitecer
			sky_mat.sky_horizon_color = cor_ceu_horizonte_anoitecer
			sky_mat.ground_horizon_color = cor_ceu_horizonte_anoitecer
			sky_mat.ground_bottom_color = Color("#0D101C")
