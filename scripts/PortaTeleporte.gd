class_name PortaTeleporte
extends Area3D

@export_group("Configuração do Teleporte")
@export var texto_prompt: String = "[E] Entrar na Loja"
@export var destino: Marker3D ## Arraste o Marker3D de onde o Player vai aparecer
@export var tempo_fade: float = 0.25

@export_group("Bloqueio e Áudio")
@export var bloquear_saida_sem_pagar: bool = false ## Marque true na porta de SAÍDA
@export var som_porta: AudioStreamPlayer3D

var jogador_perto: Node3D = null
var aviso_label: Label
var fade_rect: ColorRect
var teleportando: bool = false
var feedback_erro: String = ""
var tempo_feedback_erro: float = 0.0


func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_criar_hud_e_fade()


func _process(delta: float) -> void:
	if tempo_feedback_erro > 0.0:
		tempo_feedback_erro -= delta
		if tempo_feedback_erro <= 0.0:
			feedback_erro = ""
			if jogador_perto == null and aviso_label:
				aviso_label.visible = false


func _criar_hud_e_fade() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)

	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	canvas.add_child(fade_rect)

	aviso_label = Label.new()
	aviso_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	aviso_label.offset_left = -340
	aviso_label.offset_right = 340
	aviso_label.offset_top = -100
	aviso_label.offset_bottom = -50
	aviso_label.add_theme_font_size_override("font_size", 20)
	aviso_label.add_theme_color_override("font_color", Color.WHITE)
	aviso_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_label.add_theme_constant_override("shadow_offset_x", 2)
	aviso_label.add_theme_constant_override("shadow_offset_y", 2)
	aviso_label.visible = false
	canvas.add_child(aviso_label)


func obter_prompt() -> String:
	if teleportando:
		return ""
	if feedback_erro != "":
		return feedback_erro
	return texto_prompt


func interagir() -> void:
	if teleportando:
		return
	_tentar_teleportar(_encontrar_player())


func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		jogador_perto = body
		aviso_label.add_theme_color_override("font_color", Color.WHITE)
		aviso_label.text = texto_prompt
		aviso_label.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body == jogador_perto:
		jogador_perto = null
		aviso_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if jogador_perto == null or teleportando or get_tree().paused:
		return

	var apertou_e: bool = event.is_action_pressed("interact") or (
		event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E
	)

	if apertou_e:
		get_viewport().set_input_as_handled()
		_tentar_teleportar(jogador_perto)


func _encontrar_player() -> Node3D:
	if jogador_perto and is_instance_valid(jogador_perto):
		return jogador_perto
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		return players[0] as Node3D
	return get_tree().root.find_child("Player", true, false) as Node3D


func _tentar_teleportar(alvo_player: Node3D) -> void:
	if alvo_player == null:
		return

	if bloquear_saida_sem_pagar:
		var pendentes := GameManager.obter_itens_nao_pagos()
		if not pendentes.is_empty():
			var total := GameManager.calcular_total_nao_pago()
			var msg := "Você tem %d item(ns) não pago(s) ($ %.2f)! Pague no caixa antes de sair." % [pendentes.size(), total]
			feedback_erro = msg
			tempo_feedback_erro = 3.0
			aviso_label.add_theme_color_override("font_color", Color("#FFA8A8"))
			aviso_label.text = msg
			aviso_label.visible = true
			return

	if destino == null:
		push_warning("PortaTeleporte: 'Destino' (Marker3D) não foi atribuído no Inspetor!")
		return

	_executar_teleporte_com_fade(alvo_player)


func _executar_teleporte_com_fade(alvo_player: Node3D) -> void:
	teleportando = true
	aviso_label.visible = false

	if som_porta and som_porta.stream:
		som_porta.play()

	var tween_ida := create_tween()
	tween_ida.tween_property(fade_rect, "color:a", 1.0, tempo_fade)
	await tween_ida.finished

	if is_instance_valid(alvo_player) and is_instance_valid(destino):
		alvo_player.global_position = destino.global_position
		alvo_player.rotation.y = destino.rotation.y
		if alvo_player is CharacterBody3D:
			(alvo_player as CharacterBody3D).velocity = Vector3.ZERO

	var tween_volta := create_tween()
	tween_volta.tween_property(fade_rect, "color:a", 0.0, tempo_fade)
	await tween_volta.finished

	teleportando = false
