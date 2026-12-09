class_name PortaFundosCafeteria
extends Area3D

@export_group("Teleporte")
@export var nome_destino_fundos: String = "DestinoFundos"

@export_group("Iluminação - Anoitecer")
@export var rotacao_sol_anoitecer: Vector3 = Vector3(-12.0, 45.0, 0.0)
@export var cor_sol_anoitecer: Color = Color("#FF7A45")
@export var energia_sol_anoitecer: float = 0.25
@export var cor_ambiente_anoitecer: Color = Color("#1B233A")
@export var energia_ambiente_anoitecer: float = 0.35
@export var cor_ceu_topo_anoitecer: Color = Color("#090D1C")
@export var cor_ceu_horizonte_anoitecer: Color = Color("#4A2C3B")
@export var energia_ceu_anoitecer: float = 0.35

var ja_usou: bool = false


func _ready() -> void:
	if GameManager.progression_flags.get("esta_de_noite", false):
		GameManager.current_phase = GameManager.Phase.INVESTIGACAO
		call_deferred("_aplicar_iluminacao_anoitecer")


func _esta_liberada() -> bool:
	if GameManager.progression_flags.get("cafeteria_closed", false):
		return true
	if CafeteriaManager.porta_fundos_liberada:
		return true
	return false


func obter_prompt() -> String:
	if not _esta_liberada():
		return "Trancada (termine o turno e fale com Marcos)"
	return "[E] Sair pelos fundos (Ir para casa)"


func interagir() -> void:
	if ja_usou or not _esta_liberada():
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

	player.velocity = Vector3.ZERO
	player.global_position = destino_fundos.global_position
	player.global_rotation = Vector3(0.0, destino_fundos.global_rotation.y, 0.0)

	GameManager.progression_flags["esta_de_noite"] = true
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

	var luzes := cena.find_children("*", "DirectionalLight3D", true, false)
	for l in luzes:
		var sol := l as DirectionalLight3D
		sol.rotation_degrees = rotacao_sol_anoitecer
		sol.light_color = cor_sol_anoitecer
		sol.light_energy = energia_sol_anoitecer

	var envs := cena.find_children("*", "WorldEnvironment", true, false)
	for w in envs:
		var world_environment := w as WorldEnvironment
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
				sky_mat.ground_bottom_color = Color("#070A14")
				sky_mat.sky_energy_multiplier = energia_ceu_anoitecer
