extends CanvasLayer

var aberto: bool = false
var slot_selecionado: int = -1 # Slot focado na janela de inspeção (0 a 3)
var slot_ativo: int = 0        # Slot equipado na mão no gameplay (0 a 3)

# Hotbar rápida (canto inferior esquerdo no gameplay)
var hotbar_container: HBoxContainer
var hotbar_botoes: Array[Button] = []

# Modal central ao apertar 'I'
var modal_overlay: ColorRect
var painel_carteira: PanelContainer
var label_dinheiro: Label
var modal_slots_botoes: Array[Button] = []
var modal_slots_icones: Array[TextureRect] = []
var modal_slots_nomes: Array[Label] = []

# Painel direito dentro do modal (Imagem em cima + Descrição embaixo)
var textura_preview: TextureRect
var label_placeholder_img: Label
var label_item_nome: Label
var label_item_desc: Label
var label_item_status: Label
var btn_descartar: Button
var btn_equipar: Button

# Estilos visuais (paleta café/dourado igual ao resto do seu HUD)
var estilo_slot_normal: StyleBoxFlat
var estilo_slot_ativo: StyleBoxFlat
var estilo_painel_modal: StyleBoxFlat
var estilo_subpainel: StyleBoxFlat


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_criar_estilos()
	_construir_ui()

	GameManager.inventario_atualizado.connect(_atualizar_tudo)
	GameManager.dinheiro_atualizado.connect(_atualizar_carteira)

	if has_node("/root/CafeteriaManager"):
		CafeteriaManager.estado_atualizado.connect(_sincronizar_cafeteria_para_slot)

	_atualizar_tudo()
	_atualizar_carteira(GameManager.dinheiro)
	visible = false


func _criar_estilos() -> void:
	estilo_slot_normal = StyleBoxFlat.new()
	estilo_slot_normal.bg_color = Color("#1A1512")
	estilo_slot_normal.border_width_left = 2
	estilo_slot_normal.border_width_top = 2
	estilo_slot_normal.border_width_right = 2
	estilo_slot_normal.border_width_bottom = 2
	estilo_slot_normal.border_color = Color("#4A3B31")
	estilo_slot_normal.set_corner_radius_all(8)

	estilo_slot_ativo = estilo_slot_normal.duplicate()
	estilo_slot_ativo.bg_color = Color("#2C221B")
	estilo_slot_ativo.border_width_left = 3
	estilo_slot_ativo.border_width_top = 3
	estilo_slot_ativo.border_width_right = 3
	estilo_slot_ativo.border_width_bottom = 3
	estilo_slot_ativo.border_color = Color("#DFB775")

	estilo_painel_modal = StyleBoxFlat.new()
	estilo_painel_modal.bg_color = Color(0.08, 0.06, 0.05, 0.96)
	estilo_painel_modal.border_width_left = 2
	estilo_painel_modal.border_width_top = 2
	estilo_painel_modal.border_width_right = 2
	estilo_painel_modal.border_width_bottom = 2
	estilo_painel_modal.border_color = Color("#DFB775")
	estilo_painel_modal.set_corner_radius_all(12)
	estilo_painel_modal.shadow_color = Color(0, 0, 0, 0.65)
	estilo_painel_modal.shadow_size = 16

	estilo_subpainel = StyleBoxFlat.new()
	estilo_subpainel.bg_color = Color(0.12, 0.10, 0.08, 0.95)
	estilo_subpainel.border_width_left = 1
	estilo_subpainel.border_width_top = 1
	estilo_subpainel.border_width_right = 1
	estilo_subpainel.border_width_bottom = 1
	estilo_subpainel.border_color = Color("#4A3B31")
	estilo_subpainel.set_corner_radius_all(8)


func _process(_delta: float) -> void:
	var em_gameplay: bool = _esta_em_gameplay()
	if visible != em_gameplay:
		visible = em_gameplay
		if not em_gameplay and aberto:
			fechar_inventario_forcado()


func _esta_em_gameplay() -> bool:
	var cena := get_tree().current_scene
	if not cena:
		return false
	if cena.find_child("Player", true, false) != null:
		return true
	if not get_tree().get_nodes_in_group("player").is_empty():
		return true
	if not get_tree().get_nodes_in_group("veiculo").is_empty():
		return true
	return false


func _construir_ui() -> void:
	# =========================================================
	# 1. HOTBAR RÁPIDA (4 SLOTS NO CANTO INFERIOR ESQUERDO)
	# =========================================================
	hotbar_container = HBoxContainer.new()
	hotbar_container.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hotbar_container.offset_left = 24
	hotbar_container.offset_bottom = -24
	hotbar_container.offset_top = -98
	hotbar_container.offset_right = 360
	hotbar_container.add_theme_constant_override("separation", 8)
	add_child(hotbar_container)

	for i in range(GameManager.MAX_SLOTS):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(74, 74)
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color("#F5E8D3"))
		btn.pressed.connect(func() -> void: selecionar_slot_ativo(i))
		hotbar_container.add_child(btn)
		hotbar_botoes.append(btn)

		var num_lbl := Label.new()
		num_lbl.text = str(i + 1)
		num_lbl.position = Vector2(6, 3)
		num_lbl.add_theme_font_size_override("font_size", 11)
		num_lbl.add_theme_color_override("font_color", Color("#DFB775"))
		btn.add_child(num_lbl)

	# =========================================================
	# 2. OVERLAY DO MODAL CENTRAL (ABRE COM A TECLA 'I')
	# =========================================================
	modal_overlay = ColorRect.new()
	modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.color = Color(0.0, 0.0, 0.0, 0.58)
	modal_overlay.visible = false
	add_child(modal_overlay)

	# 2A. CARTEIRA NO CANTO SUPERIOR DIREITO (IGUAL AO SEU DESENHO)
	painel_carteira = PanelContainer.new()
	painel_carteira.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	painel_carteira.offset_right = -28
	painel_carteira.offset_top = 24
	painel_carteira.offset_left = -250
	painel_carteira.offset_bottom = 82
	painel_carteira.add_theme_stylebox_override("panel", estilo_painel_modal)
	modal_overlay.add_child(painel_carteira)

	var margin_cart := MarginContainer.new()
	margin_cart.add_theme_constant_override("margin_left", 16)
	margin_cart.add_theme_constant_override("margin_right", 16)
	margin_cart.add_theme_constant_override("margin_top", 8)
	margin_cart.add_theme_constant_override("margin_bottom", 8)
	painel_carteira.add_child(margin_cart)

	label_dinheiro = Label.new()
	label_dinheiro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_dinheiro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_dinheiro.add_theme_font_size_override("font_size", 20)
	label_dinheiro.add_theme_color_override("font_color", Color("#DFB775"))
	margin_cart.add_child(label_dinheiro)

	# 2B. JANELA CENTRAL DA MOCHILA / INVENTÁRIO
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.add_child(centro)

	var janela := PanelContainer.new()
	janela.custom_minimum_size = Vector2(680, 410)
	janela.add_theme_stylebox_override("panel", estilo_painel_modal)
	centro.add_child(janela)

	var margin_janela := MarginContainer.new()
	margin_janela.add_theme_constant_override("margin_left", 24)
	margin_janela.add_theme_constant_override("margin_right", 24)
	margin_janela.add_theme_constant_override("margin_top", 20)
	margin_janela.add_theme_constant_override("margin_bottom", 20)
	janela.add_child(margin_janela)

	var vbox_principal := VBoxContainer.new()
	vbox_principal.add_theme_constant_override("separation", 16)
	margin_janela.add_child(vbox_principal)

	# Cabeçalho da janela (Título + Botão X)
	var hbox_topo := HBoxContainer.new()
	vbox_principal.add_child(hbox_topo)

	var titulo := Label.new()
	titulo.text = "MOCHILA"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.add_theme_font_size_override("font_size", 22)
	titulo.add_theme_color_override("font_color", Color("#DFB775"))
	hbox_topo.add_child(titulo)

	var btn_fechar := Button.new()
	btn_fechar.text = "✕"
	btn_fechar.custom_minimum_size = Vector2(36, 32)
	btn_fechar.focus_mode = Control.FOCUS_NONE
	btn_fechar.pressed.connect(alternar_inventario)
	hbox_topo.add_child(btn_fechar)

	# Corpo dividido em 2 colunas: Esquerda (Grid 2x2) | Direita (Imagem + Descrição)
	var hbox_corpo := HBoxContainer.new()
	hbox_corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_corpo.add_theme_constant_override("separation", 20)
	vbox_principal.add_child(hbox_corpo)

	# COLUNA ESQUERDA: GRADE 2x2 DOS 4 SLOTS
	var grid_slots := GridContainer.new()
	grid_slots.columns = 2
	grid_slots.add_theme_constant_override("h_separation", 14)
	grid_slots.add_theme_constant_override("v_separation", 14)
	hbox_corpo.add_child(grid_slots)

	for i in range(GameManager.MAX_SLOTS):
		var btn_slot := Button.new()
		btn_slot.custom_minimum_size = Vector2(142, 142)
		btn_slot.focus_mode = Control.FOCUS_NONE
		btn_slot.pressed.connect(func() -> void: _selecionar_slot_modal(i))
		grid_slots.add_child(btn_slot)
		modal_slots_botoes.append(btn_slot)

		var num := Label.new()
		num.text = str(i + 1)
		num.position = Vector2(10, 6)
		num.add_theme_font_size_override("font_size", 14)
		num.add_theme_color_override("font_color", Color("#DFB775"))
		btn_slot.add_child(num)

		var vbox_slot := VBoxContainer.new()
		vbox_slot.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox_slot.offset_left = 8
		vbox_slot.offset_right = -8
		vbox_slot.offset_top = 18
		vbox_slot.offset_bottom = -8
		vbox_slot.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn_slot.add_child(vbox_slot)

		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(64, 64)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox_slot.add_child(tex)
		modal_slots_icones.append(tex)

		var lbl_nome := Label.new()
		lbl_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_nome.add_theme_font_size_override("font_size", 13)
		lbl_nome.add_theme_color_override("font_color", Color("#F5E8D3"))
		lbl_nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox_slot.add_child(lbl_nome)
		modal_slots_nomes.append(lbl_nome)

	# COLUNA DIREITA: PAINEL DO ITEM (IMAGEM EM CIMA + DESCRIÇÃO EMBAIXO)
	var painel_detalhe := PanelContainer.new()
	painel_detalhe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	painel_detalhe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	painel_detalhe.add_theme_stylebox_override("panel", estilo_subpainel)
	hbox_corpo.add_child(painel_detalhe)

	var vbox_detalhe := VBoxContainer.new()
	vbox_detalhe.add_theme_constant_override("separation", 0)
	painel_detalhe.add_child(vbox_detalhe)

	# Metade superior: Nome + Imagem grande do item
	var margin_img := MarginContainer.new()
	margin_img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_img.add_theme_constant_override("margin_left", 14)
	margin_img.add_theme_constant_override("margin_right", 14)
	margin_img.add_theme_constant_override("margin_top", 12)
	margin_img.add_theme_constant_override("margin_bottom", 10)
	vbox_detalhe.add_child(margin_img)

	var vbox_img := VBoxContainer.new()
	vbox_img.alignment = BoxContainer.ALIGNMENT_CENTER
	margin_img.add_child(vbox_img)

	label_item_nome = Label.new()
	label_item_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_item_nome.add_theme_font_size_override("font_size", 18)
	label_item_nome.add_theme_color_override("font_color", Color("#DFB775"))
	vbox_img.add_child(label_item_nome)

	textura_preview = TextureRect.new()
	textura_preview.custom_minimum_size = Vector2(96, 96)
	textura_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	textura_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	textura_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox_img.add_child(textura_preview)

	label_placeholder_img = Label.new()
	label_placeholder_img.text = "Selecione um slot"
	label_placeholder_img.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_placeholder_img.add_theme_font_size_override("font_size", 14)
	label_placeholder_img.add_theme_color_override("font_color", Color("#8C7A6B"))
	vbox_img.add_child(label_placeholder_img)

	# Linha divisória horizontal (igual ao risco no meio do seu desenho)
	var separador := HSeparator.new()
	vbox_detalhe.add_child(separador)

	# Metade inferior: Descrição + Status + Botões
	var margin_desc := MarginContainer.new()
	margin_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_desc.add_theme_constant_override("margin_left", 14)
	margin_desc.add_theme_constant_override("margin_right", 14)
	margin_desc.add_theme_constant_override("margin_top", 10)
	margin_desc.add_theme_constant_override("margin_bottom", 12)
	vbox_detalhe.add_child(margin_desc)

	var vbox_desc := VBoxContainer.new()
	vbox_desc.add_theme_constant_override("separation", 8)
	margin_desc.add_child(vbox_desc)

	label_item_desc = Label.new()
	label_item_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_item_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label_item_desc.add_theme_font_size_override("font_size", 14)
	label_item_desc.add_theme_color_override("font_color", Color("#F5E8D3"))
	vbox_desc.add_child(label_item_desc)

	var hbox_rodape := HBoxContainer.new()
	hbox_rodape.add_theme_constant_override("separation", 8)
	vbox_desc.add_child(hbox_rodape)

	label_item_status = Label.new()
	label_item_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_item_status.add_theme_font_size_override("font_size", 13)
	hbox_rodape.add_child(label_item_status)

	btn_equipar = Button.new()
	btn_equipar.text = "Segurar"
	btn_equipar.focus_mode = Control.FOCUS_NONE
	btn_equipar.add_theme_font_size_override("font_size", 13)
	btn_equipar.pressed.connect(_equipar_selecionado)
	hbox_rodape.add_child(btn_equipar)

	btn_descartar = Button.new()
	btn_descartar.text = "Jogar fora"
	btn_descartar.focus_mode = Control.FOCUS_NONE
	btn_descartar.add_theme_font_size_override("font_size", 13)
	btn_descartar.pressed.connect(_descartar_selecionado)
	hbox_rodape.add_child(btn_descartar)


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return

	# Se o inventário estiver aberto, ESC fecha ele antes de abrir o menu de pausa
	if aberto and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		alternar_inventario()
		return

	if event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		alternar_inventario()
		return

	# Seleção rápida pelos números 1, 2, 3, 4
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_KP_1:
				selecionar_slot_ativo(0)
				if aberto:
					_selecionar_slot_modal(0)
			KEY_2, KEY_KP_2:
				selecionar_slot_ativo(1)
				if aberto:
					_selecionar_slot_modal(1)
			KEY_3, KEY_KP_3:
				selecionar_slot_ativo(2)
				if aberto:
					_selecionar_slot_modal(2)
			KEY_4, KEY_KP_4:
				selecionar_slot_ativo(3)
				if aberto:
					_selecionar_slot_modal(3)

	elif not aberto and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selecionar_slot_ativo((slot_ativo + 1) % GameManager.MAX_SLOTS)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selecionar_slot_ativo((slot_ativo - 1 + GameManager.MAX_SLOTS) % GameManager.MAX_SLOTS)


func alternar_inventario() -> void:
	aberto = not aberto
	modal_overlay.visible = aberto
	hotbar_container.visible = not aberto

	if aberto:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_atualizar_carteira(GameManager.dinheiro)
		_atualizar_tudo()
		# Já seleciona o slot ativo (ou o primeiro slot que tiver item) ao abrir
		if not GameManager.slots[slot_ativo].is_empty():
			_selecionar_slot_modal(slot_ativo)
		else:
			var achou := false
			for i in range(GameManager.MAX_SLOTS):
				if not GameManager.slots[i].is_empty():
					_selecionar_slot_modal(i)
					achou = true
					break
			if not achou:
				_limpar_painel_detalhe()
	else:
		slot_selecionado = -1
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func fechar_inventario_forcado() -> void:
	aberto = false
	modal_overlay.visible = false
	hotbar_container.visible = true
	slot_selecionado = -1


func selecionar_slot_ativo(indice: int) -> void:
	if indice < 0 or indice >= GameManager.MAX_SLOTS:
		return

	slot_ativo = indice
	_atualizar_tudo()

	if has_node("/root/CafeteriaManager"):
		var item_dict: Dictionary = GameManager.slots[slot_ativo]
		var id_cafeteria: String = item_dict.get("id_cafeteria", "")
		if CafeteriaManager.item_na_mao != id_cafeteria:
			CafeteriaManager.item_na_mao = id_cafeteria
			CafeteriaManager._atualizar_textos_hud()


func _selecionar_slot_modal(indice: int) -> void:
	slot_selecionado = indice
	_atualizar_estilos_modal()

	var item: Dictionary = GameManager.slots[indice]
	if item.is_empty():
		_limpar_painel_detalhe()
		return

	label_item_nome.text = item.get("nome", "Item")
	label_item_desc.text = item.get("descricao", "Sem descrição.")

	var icone: Texture2D = item.get("icone", null)
	if icone != null:
		textura_preview.texture = icone
		textura_preview.visible = true
		label_placeholder_img.visible = false
	else:
		textura_preview.texture = null
		textura_preview.visible = false
		label_placeholder_img.text = "[ Sem imagem ]"
		label_placeholder_img.visible = true

	var pago: bool = item.get("pago", true)
	var preco: float = float(item.get("preco", 0.0))
	if pago:
		label_item_status.text = "Pago"
		label_item_status.add_theme_color_override("font_color", Color("#8CE99A"))
		btn_descartar.text = "Jogar fora"
	else:
		label_item_status.text = "Não pago ($ %.2f)" % preco
		label_item_status.add_theme_color_override("font_color", Color("#FFA8A8"))
		btn_descartar.text = "Devolver"

	btn_equipar.visible = true
	btn_descartar.visible = true


func _limpar_painel_detalhe() -> void:
	label_item_nome.text = "Slot vazio"
	label_item_desc.text = "Clique em um item à esquerda para ver os detalhes."
	label_item_status.text = ""
	textura_preview.texture = null
	textura_preview.visible = false
	label_placeholder_img.text = "Nenhum item"
	label_placeholder_img.visible = true
	btn_equipar.visible = false
	btn_descartar.visible = false


func _equipar_selecionado() -> void:
	if slot_selecionado != -1:
		selecionar_slot_ativo(slot_selecionado)
		alternar_inventario()


func _descartar_selecionado() -> void:
	if slot_selecionado != -1:
		var era_cafeteria: bool = GameManager.slots[slot_selecionado].has("id_cafeteria")
		GameManager.remover_item_indice(slot_selecionado)
		if era_cafeteria and slot_selecionado == slot_ativo and has_node("/root/CafeteriaManager"):
			CafeteriaManager.limpar_mao()
		_limpar_painel_detalhe()
		_atualizar_tudo()


func _sincronizar_cafeteria_para_slot() -> void:
	if not has_node("/root/CafeteriaManager"):
		return

	var id_mao: String = CafeteriaManager.item_na_mao
	if id_mao == "":
		if GameManager.slots[slot_ativo].has("id_cafeteria"):
			GameManager.slots[slot_ativo] = {}
	else:
		GameManager.slots[slot_ativo] = {
			"id_cafeteria": id_mao,
			"nome": CafeteriaManager.NOMES_ITENS.get(id_mao, id_mao),
			"descricao": "Item da cafeteria pronto para preparo ou entrega.",
			"icone": null,
			"pago": true,
			"preco": 0.0
		}

	_atualizar_tudo()


func _atualizar_tudo() -> void:
	for i in range(GameManager.MAX_SLOTS):
		var item: Dictionary = GameManager.slots[i]
		var nome: String = item.get("nome", "")
		var icone: Texture2D = item.get("icone", null)

		# Hotbar inferior
		hotbar_botoes[i].text = "" if item.is_empty() else "\n" + nome
		var estilo_hb := estilo_slot_ativo if i == slot_ativo else estilo_slot_normal
		hotbar_botoes[i].add_theme_stylebox_override("normal", estilo_hb)
		hotbar_botoes[i].add_theme_stylebox_override("hover", estilo_hb)

		# Grade 2x2 dentro da janela modal
		modal_slots_nomes[i].text = nome
		modal_slots_icones[i].texture = icone
		modal_slots_icones[i].visible = (icone != null)

	_atualizar_estilos_modal()


func _atualizar_estilos_modal() -> void:
	for i in range(GameManager.MAX_SLOTS):
		var destaque := (i == slot_selecionado) or (slot_selecionado == -1 and i == slot_ativo)
		var estilo := estilo_slot_ativo if destaque else estilo_slot_normal
		modal_slots_botoes[i].add_theme_stylebox_override("normal", estilo)
		modal_slots_botoes[i].add_theme_stylebox_override("hover", estilo)
		modal_slots_botoes[i].add_theme_stylebox_override("pressed", estilo_slot_ativo)


func _atualizar_carteira(valor: float) -> void:
	if label_dinheiro:
		label_dinheiro.text = "Carteira: $ %.2f" % valor
