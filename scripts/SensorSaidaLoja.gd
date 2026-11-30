class_name SensorSaidaLoja
extends Area3D

@export var empurrao_retorno: float = 1.4 # Empurra o player um pouco para dentro se tentar sair sem pagar

var aviso_label: Label
var tempo_aviso: float = 0.0


func _ready() -> void:
	body_entered.connect(_ao_entrar_corpo)
	_criar_hud_aviso()


func _criar_hud_aviso() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 15
	add_child(canvas)

	aviso_label = Label.new()
	aviso_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_label.set_anchors_preset(Control.PRESET_CENTER)
	aviso_label.offset_left = -320
	aviso_label.offset_right = 320
	aviso_label.offset_top = -140
	aviso_label.offset_bottom = -90
	aviso_label.add_theme_font_size_override("font_size", 22)
	aviso_label.add_theme_color_override("font_color", Color("#FFA8A8"))
	aviso_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_label.add_theme_constant_override("shadow_offset_x", 2)
	aviso_label.add_theme_constant_override("shadow_offset_y", 2)
	aviso_label.visible = false
	canvas.add_child(aviso_label)


func _process(delta: float) -> void:
	if tempo_aviso > 0.0:
		tempo_aviso -= delta
		if tempo_aviso <= 0.0 and aviso_label:
			aviso_label.visible = false


func _ao_entrar_corpo(body: Node3D) -> void:
	if body is CharacterBody3D and (body.name == "Player" or body.is_in_group("player")):
		var pendentes := GameManager.obter_itens_nao_pagos()
		if not pendentes.is_empty():
			var total := GameManager.calcular_total_nao_pago()
			aviso_label.text = "Ei! Você tem %d item(ns) não pago(s) ($ %.2f).\nPague no caixa ou devolva pela mochila [I]!" % [pendentes.size(), total]
			aviso_label.visible = true
			tempo_aviso = 3.5

			# Empurra o player suavemente de volta para o sentido oposto ao que estava andando
			var dir_volta: Vector3 = -(body as CharacterBody3D).velocity.normalized()
			dir_volta.y = 0.0
			if dir_volta.length() > 0.1:
				body.global_position += dir_volta * empurrao_retorno
