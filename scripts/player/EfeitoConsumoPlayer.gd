class_name EfeitosConsumoPlayer
extends Node

@export_group("Referências do Player")
@export var player: CharacterBody3D ## Opcional se este nó for filho direto do Player
@export var camera: Camera3D ## Opcional: detecta automaticamente dentro do Player

@export_group("Ajustes dos Efeitos")
@export var multiplicador_velocidade_energetico: float = 1.65
@export var intensidade_tontura: float = 1.0

var tempo_energetico: float = 0.0
var tempo_tontura: float = 0.0
var tempo_seno: float = 0.0

var velocidade_base_salva: float = -1.0
var fov_original: float = 75.0
var overlay_tontura: ColorRect
var aviso_efeito: Label
var dica_consumo_label: Label


func _ready() -> void:
	if player == null and get_parent() is CharacterBody3D:
		player = get_parent() as CharacterBody3D

	if camera == null and player != null:
		var cameras := player.find_children("*", "Camera3D", true, false)
		if not cameras.is_empty():
			camera = cameras[0] as Camera3D

	if camera:
		fov_original = camera.fov

	_criar_hud_efeitos()
	GameManager.item_consumido.connect(_ao_consumir_item)
	GameManager.consumo_bloqueado.connect(_ao_bloquear_consumo)
	GameManager.inventario_atualizado.connect(_atualizar_dica_consumo)
	GameManager.slot_selecionado_alterado.connect(func(_idx: int): _atualizar_dica_consumo())
	_atualizar_dica_consumo()


func _criar_hud_efeitos() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 12
	add_child(canvas)

	overlay_tontura = ColorRect.new()
	overlay_tontura.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_tontura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_tontura.color = Color(0.25, 0.35, 0.15, 0.0)
	canvas.add_child(overlay_tontura)

	aviso_efeito = Label.new()
	aviso_efeito.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_efeito.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso_efeito.offset_left = -280
	aviso_efeito.offset_right = 280
	aviso_efeito.offset_top = 45
	aviso_efeito.offset_bottom = 85
	aviso_efeito.add_theme_font_size_override("font_size", 20)
	aviso_efeito.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_efeito.add_theme_constant_override("shadow_offset_x", 2)
	aviso_efeito.add_theme_constant_override("shadow_offset_y", 2)
	aviso_efeito.visible = false
	canvas.add_child(aviso_efeito)

	# Dica acima da hotbar mostrando que [E] consome o item na mão
	dica_consumo_label = Label.new()
	dica_consumo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica_consumo_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dica_consumo_label.offset_left = -220
	dica_consumo_label.offset_right = 220
	dica_consumo_label.offset_top = -115
	dica_consumo_label.offset_bottom = -88
	dica_consumo_label.add_theme_font_size_override("font_size", 16)
	dica_consumo_label.add_theme_color_override("font_color", Color("#E8E4FF"))
	dica_consumo_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	dica_consumo_label.add_theme_constant_override("shadow_offset_x", 1)
	dica_consumo_label.add_theme_constant_override("shadow_offset_y", 1)
	dica_consumo_label.visible = false
	canvas.add_child(dica_consumo_label)


func _atualizar_dica_consumo() -> void:
	if dica_consumo_label == null:
		return
	var idx := GameManager.slot_selecionado
	if idx < 0 or idx >= GameManager.slots.size() or GameManager.slots[idx].is_empty():
		dica_consumo_label.visible = false
		return

	var item: Dictionary = GameManager.slots[idx]
	if item.get("pago", true):
		dica_consumo_label.text = "[E] Comer / Beber %s" % item.get("nome", "Item")
		dica_consumo_label.visible = true
	else:
		dica_consumo_label.text = "%s (Pague no caixa antes de consumir)" % item.get("nome", "Item")
		dica_consumo_label.visible = true


func _ao_bloquear_consumo(motivo: String) -> void:
	_mostrar_status(motivo, Color("#FFA8A8"))


func _ao_consumir_item(tipo_efeito: String, duracao: float, nome_item: String) -> void:
	match tipo_efeito:
		"Energetico (Velocidade)":
			_salvar_velocidade_base()
			tempo_energetico = duracao
			_aplicar_multiplicador_velocidade(multiplicador_velocidade_energetico)
			_mostrar_status("⚡ %s: Velocidade aumentada por %.0fs!" % [nome_item, duracao], Color("#7CE8FF"))

		"Cerveja (Tontura)":
			tempo_tontura = duracao
			_mostrar_status("🍺 %s: Você está ficando tonta..." % nome_item, Color("#D8FF8A"))

		_:
			_mostrar_status("Consumiu %s." % nome_item, Color.WHITE)


func _process(delta: float) -> void:
	if tempo_energetico > 0.0:
		tempo_energetico -= delta
		if camera:
			camera.fov = lerpf(camera.fov, fov_original + 8.0, delta * 5.0)
		if tempo_energetico <= 0.0:
			_aplicar_multiplicador_velocidade(1.0)
			_mostrar_status("O efeito do energético passou.", Color("#CCCCCC"))
	elif camera and tempo_tontura <= 0.0:
		camera.fov = lerpf(camera.fov, fov_original, delta * 5.0)

	if tempo_tontura > 0.0:
		tempo_tontura -= delta
		tempo_seno += delta * 2.4

		if camera:
			camera.rotation_degrees.z = sin(tempo_seno) * 7.5 * intensidade_tontura
			camera.fov = fov_original + sin(tempo_seno * 1.5) * 6.0 * intensidade_tontura

		if overlay_tontura:
			overlay_tontura.color.a = 0.16 + absf(sin(tempo_seno * 0.8)) * 0.12

		if player and player.velocity.length() > 0.5:
			var lado: Vector3 = player.global_transform.basis.x
			player.velocity += lado * sin(tempo_seno * 1.3) * 1.8 * intensidade_tontura

		if tempo_tontura <= 0.0:
			_limpar_tontura()


func _limpar_tontura() -> void:
	if camera:
		camera.rotation_degrees.z = 0.0
		camera.fov = fov_original
	if overlay_tontura:
		overlay_tontura.color.a = 0.0


func _salvar_velocidade_base() -> void:
	if player == null or velocidade_base_salva > 0.0:
		return
	for prop in ["speed", "walk_speed", "velocidade", "SPEED"]:
		if prop in player:
			velocidade_base_salva = float(player.get(prop))
			return


func _aplicar_multiplicador_velocidade(mult: float) -> void:
	if player == null or velocidade_base_salva <= 0.0:
		return
	for prop in ["speed", "walk_speed", "velocidade", "SPEED"]:
		if prop in player:
			player.set(prop, velocidade_base_salva * mult)
			return


func _mostrar_status(texto: String, cor: Color) -> void:
	if aviso_efeito == null:
		return
	aviso_efeito.text = texto
	aviso_efeito.add_theme_color_override("font_color", cor)
	aviso_efeito.visible = true
	await get_tree().create_timer(2.8).timeout
	if is_instance_valid(aviso_efeito):
		aviso_efeito.visible = false
