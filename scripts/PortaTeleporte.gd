extends Area3D

@export var texto_prompt: String = "[E] Entrar na Loja"
@export var destino: Marker3D
@export var bloquear_saida_sem_pagar: bool = false
@export var som_porta: AudioStreamPlayer3D

var jogador_perto: Node3D = null
var aviso_label: Label


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_criar_aviso()


func _criar_aviso() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 6
	add_child(canvas)

	aviso_label = Label.new()
	aviso_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	aviso_label.offset_left = -260
	aviso_label.offset_right = 260
	aviso_label.offset_top = -90
	aviso_label.offset_bottom = -50
	aviso_label.add_theme_font_size_override("font_size", 20)
	aviso_label.add_theme_color_override("font_color", Color.WHITE)
	aviso_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_label.add_theme_constant_override("shadow_offset_x", 2)
	aviso_label.add_theme_constant_override("shadow_offset_y", 2)
	aviso_label.visible = false
	canvas.add_child(aviso_label)


func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		jogador_perto = body
		aviso_label.text = texto_prompt
		aviso_label.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body == jogador_perto:
		jogador_perto = null
		aviso_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not jogador_perto or get_tree().paused:
		return

	if event.is_action_pressed("interact"):
		if bloquear_saida_sem_pagar and not GameManager.obter_itens_nao_pagos().is_empty():
			aviso_label.text = "Você precisa pagar os itens no caixa antes de sair!"
			return

		if destino:
			get_viewport().set_input_as_handled()
			if som_porta and som_porta.stream:
				som_porta.play()
			jogador_perto.global_position = destino.global_position
			jogador_perto.rotation.y = destino.rotation.y
			aviso_label.visible = false
