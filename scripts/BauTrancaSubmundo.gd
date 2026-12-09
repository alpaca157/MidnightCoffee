extends Area3D

@export var senha_correta: String = "6724"
@export var id_item: String = "voodoo_submundo"
@export var nome_item: String = "Boneco Voodoo"
@export var modelo_3d_voodoo: PackedScene
@export var icone_voodoo: Texture2D
@export var texto_prompt: String = "[E] Abrir baú (4 dígitos)"

var _aberto: bool = false
var _ui_aberta: bool = false
var _digitos: Array[int] = [0, 0, 0, 0]
var _labels_digitos: Array[Label] = []
var _label_status: Label = null
var _canvas: CanvasLayer = null

func _ready() -> void:
	visible = true
	monitoring = true
	monitorable = true

func obter_prompt() -> String:
	return "" if _aberto else texto_prompt

func interagir() -> void:
	if _aberto or _ui_aberta:
		return
	_abrir_minigame()

func _abrir_minigame() -> void:
	_ui_aberta = true
	_digitos = [0, 0, 0, 0]
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_canvas = CanvasLayer.new()
	_canvas.layer = 40
	get_tree().root.add_child(_canvas)

	var fundo := ColorRect.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.color = Color(0.0, 0.0, 0.0, 0.72)
	_canvas.add_child(fundo)

	var painel := PanelContainer.new()
	painel.set_anchors_preset(Control.PRESET_CENTER)
	painel.custom_minimum_size = Vector2(360, 250)
	painel.offset_left = -180
	painel.offset_right = 180
	painel.offset_top = -125
	painel.offset_bottom = 125
	_canvas.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "COMBINAÇÃO DO BAÚ"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 20)
	vbox.add_child(titulo)

	var hbox_digitos := HBoxContainer.new()
	hbox_digitos.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_digitos.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox_digitos)

	_labels_digitos.clear()
	for i in range(4):
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox_digitos.add_child(col)

		var btn_cima := Button.new()
		btn_cima.text = "▲"
		btn_cima.custom_minimum_size = Vector2(52, 34)
		btn_cima.pressed.connect(_alterar_digito.bind(i, 1))
		col.add_child(btn_cima)

		var lbl := Label.new()
		lbl.text = "0"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 28)
		col.add_child(lbl)
		_labels_digitos.append(lbl)

		var btn_baixo := Button.new()
		btn_baixo.text = "▼"
		btn_baixo.custom_minimum_size = Vector2(52, 34)
		btn_baixo.pressed.connect(_alterar_digito.bind(i, -1))
		col.add_child(btn_baixo)

	_label_status = Label.new()
	_label_status.text = "Ajuste os 4 números"
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_label_status)

	var hbox_acoes := HBoxContainer.new()
	hbox_acoes.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_acoes.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox_acoes)

	var btn_confirmar := Button.new()
	btn_confirmar.text = "Destrancar"
	btn_confirmar.custom_minimum_size = Vector2(120, 38)
	btn_confirmar.pressed.connect(_verificar_senha)
	hbox_acoes.add_child(btn_confirmar)

	var btn_fechar := Button.new()
	btn_fechar.text = "Cancelar"
	btn_fechar.custom_minimum_size = Vector2(120, 38)
	btn_fechar.pressed.connect(_fechar_minigame)
	hbox_acoes.add_child(btn_fechar)

func _alterar_digito(indice: int, delta: int) -> void:
	_digitos[indice] = posmod(_digitos[indice] + delta, 10)
	_labels_digitos[indice].text = str(_digitos[indice])

func _verificar_senha() -> void:
	var tentativa := "%d%d%d%d" % [_digitos[0], _digitos[1], _digitos[2], _digitos[3]]
	if tentativa == senha_correta:
		_aberto = true
		_fechar_minigame()
		_entregar_voodoo()
	else:
		if _label_status:
			_label_status.text = "Código incorreto!"
			_label_status.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))

func _fechar_minigame() -> void:
	_ui_aberta = false
	if is_instance_valid(_canvas):
		_canvas.queue_free()
		_canvas = null
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _entregar_voodoo() -> void:
	var dados := {
		"id": id_item,
		"nome": nome_item,
		"icone": icone_voodoo,
		"modelo_3d": modelo_3d_voodoo,
		"tipo_efeito": "NaoConsumivel",
		"nao_consumivel": true,
		"pago": true,
		"quantidade": 1
	}
	var adicionou := false
	for i in range(GameManager.slots.size()):
		if GameManager.slots[i].is_empty():
			GameManager.slots[i] = dados
			GameManager.slot_selecionado = i
			GameManager.inventario_atualizado.emit()
			adicionou = true
			break
	if not adicionou and GameManager.slots.size() > 0:
		var idx := clampi(GameManager.slot_selecionado, 0, GameManager.slots.size() - 1)
		GameManager.slots[idx] = dados
		GameManager.inventario_atualizado.emit()

	var manager := get_tree().current_scene
	if manager and manager.has_method("registrar_item_coletado"):
		manager.registrar_item_coletado(id_item, self)

func _unhandled_input(event: InputEvent) -> void:
	if _ui_aberta and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fechar_minigame()
