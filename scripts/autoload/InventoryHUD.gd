extends CanvasLayer

var aberto: bool = false
var slot_selecionado: int = -1 # Slot focado na janela de inspeção (0 a 3)
var slot_ativo: int = 0        # Slot equipado na mão no gameplay (0 a 3)

# Mini HUD fixa do dinheiro no topo (visível o tempo inteiro)
var hud_dinheiro_fixa: PanelContainer
var label_dinheiro_fixo: Label

# Hotbar rápida (canto inferior esquerdo no gameplay - somente ícones)
var hotbar_container: HBoxContainer
var hotbar_botoes: Array[Button] = []
var hotbar_icones: Array[TextureRect] = []

# Modal central ao apertar 'I'
var modal_overlay: ColorRect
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

# Cache de miniaturas 3D e ícones gerados
var cache_icones_gerados: Dictionary = {}

# Estilos visuais (paleta café/dourado)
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
	# 0. MINI HUD FIXA DO DINHEIRO NO TOPO (VISÍVEL O TEMPO TODO)
	# =========================================================
	hud_dinheiro_fixa = PanelContainer.new()
	hud_dinheiro_fixa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_dinheiro_fixa.offset_right = -24
	hud_dinheiro_fixa.offset_top = 20
	hud_dinheiro_fixa.offset_left = -205
	hud_dinheiro_fixa.offset_bottom = 64
	hud_dinheiro_fixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_dinheiro_fixa.add_theme_stylebox_override("panel", estilo_slot_ativo)
	add_child(hud_dinheiro_fixa)

	var margin_din := MarginContainer.new()
	margin_din.add_theme_constant_override("margin_left", 14)
	margin_din.add_theme_constant_override("margin_right", 14)
	margin_din.add_theme_constant_override("margin_top", 4)
	margin_din.add_theme_constant_override("margin_bottom", 4)
	margin_din.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_dinheiro_fixa.add_child(margin_din)

	label_dinheiro_fixo = Label.new()
	label_dinheiro_fixo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_dinheiro_fixo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_dinheiro_fixo.add_theme_font_size_override("font_size", 18)
	label_dinheiro_fixo.add_theme_color_override("font_color", Color("#DFB775"))
	label_dinheiro_fixo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_din.add_child(label_dinheiro_fixo)

	# =========================================================
	# 1. HOTBAR RÁPIDA (4 SLOTS NO CANTO INFERIOR ESQUERDO - SÓ ÍCONES)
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
		btn.text = ""
		btn.pressed.connect(func() -> void: selecionar_slot_ativo(i))
		hotbar_container.add_child(btn)
		hotbar_botoes.append(btn)

		var tex_hb := TextureRect.new()
		tex_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_hb.offset_left = 8
		tex_hb.offset_top = 8
		tex_hb.offset_right = -8
		tex_hb.offset_bottom = -8
		tex_hb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_hb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex_hb)
		hotbar_icones.append(tex_hb)

		var num_lbl := Label.new()
		num_lbl.text = str(i + 1)
		num_lbl.position = Vector2(6, 3)
		num_lbl.add_theme_font_size_override("font_size", 11)
		num_lbl.add_theme_color_override("font_color", Color("#DFB775"))
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(num_lbl)

	# =========================================================
	# 2. OVERLAY DO MODAL CENTRAL (ABRE COM A TECLA 'I')
	# =========================================================
	modal_overlay = ColorRect.new()
	modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.color = Color(0.0, 0.0, 0.0, 0.58)
	modal_overlay.visible = false
	add_child(modal_overlay)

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
		tex.custom_minimum_size = Vector2(68, 68)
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
	textura_preview.custom_minimum_size = Vector2(104, 104)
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

	if aberto and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		alternar_inventario()
		return

	if event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		alternar_inventario()
		return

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
	GameManager.selecionar_slot(indice)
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

	var icone: Texture2D = _obter_icone_item(item)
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
		var nome_item: String = CafeteriaManager.NOMES_ITENS.get(id_mao, id_mao)
		var modelo_3d: PackedScene = null
		if CafeteriaManager.has_meta("modelo_3d_" + id_mao):
			modelo_3d = CafeteriaManager.get_meta("modelo_3d_" + id_mao)

		GameManager.slots[slot_ativo] = {
			"id": id_mao,
			"id_cafeteria": id_mao,
			"nome": nome_item,
			"descricao": "Item da cafeteria pronto para preparo ou entrega.",
			"icone": null,
			"modelo_3d": modelo_3d,
			"pago": true,
			"preco": 0.0
		}

	GameManager.inventario_atualizado.emit()
	GameManager.slot_selecionado_alterado.emit(slot_ativo)
	_atualizar_tudo()


func _obter_icone_item(item: Dictionary) -> Texture2D:
	if item.is_empty():
		return null

	# 1. Prioridade: gera miniatura 3D a partir do Modelo 3D se estiver configurado
	var cena_modelo: PackedScene = item.get("modelo_3d", null)
	if cena_modelo != null:
		var chave_modelo := cena_modelo.resource_path if cena_modelo.resource_path != "" else str(cena_modelo.get_instance_id())
		if cache_icones_gerados.has(chave_modelo):
			return cache_icones_gerados[chave_modelo]
		_gerar_miniatura_3d_assincrona(cena_modelo, chave_modelo)

	# 2. Segunda opção: ícone 2D opcional configurado no Inspetor
	var icone: Texture2D = item.get("icone", null)
	if icone != null:
		return icone

	# 3. Fallback gráfico caso não tenha nem modelo 3D nem PNG atribuído
	var id_busca: String = str(item.get("id_cafeteria", item.get("id", item.get("nome", ""))))
	return _obter_icone_padrao_por_id(id_busca)


func _gerar_miniatura_3d_assincrona(cena_modelo: PackedScene, chave_cache: String) -> void:
	if cache_icones_gerados.has(chave_cache + "_gerando"):
		return
	cache_icones_gerados[chave_cache + "_gerando"] = true

	var svp := SubViewport.new()
	svp.size = Vector2i(128, 128)
	svp.transparent_bg = true
	svp.own_world_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(svp)

	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
	luz.light_energy = 1.6
	svp.add_child(luz)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.95
	env.environment = environment
	svp.add_child(env)

	var raiz_modelo := Node3D.new()
	svp.add_child(raiz_modelo)

	var instancia := cena_modelo.instantiate()
	if instancia is Node3D:
		raiz_modelo.add_child(instancia)

	var aabb := _calcular_aabb_combinada(raiz_modelo)
	var centro := aabb.get_center()
	var tamanho_max := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if tamanho_max <= 0.001:
		tamanho_max = 0.5

	var cam := Camera3D.new()
	cam.fov = 35.0
	var dist := tamanho_max * 2.1
	cam.position = centro + Vector3(dist * 0.65, dist * 0.55, dist * 0.85)
	svp.add_child(cam)
	cam.look_at(centro, Vector3.UP)

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	if is_instance_valid(svp):
		var img := svp.get_texture().get_image()
		var tex := ImageTexture.create_from_image(img)
		cache_icones_gerados[chave_cache] = tex
		svp.queue_free()
		_atualizar_tudo()
		if aberto and slot_selecionado != -1:
			_selecionar_slot_modal(slot_selecionado)


func _calcular_aabb_combinada(no: Node) -> AABB:
	var aabb := AABB()
	var primeiro := true
	for filho in no.find_children("*", "VisualInstance3D", true, false):
		if filho is VisualInstance3D:
			var box: AABB = filho.global_transform * filho.get_aabb()
			if primeiro:
				aabb = box
				primeiro = false
			else:
				aabb = aabb.merge(box)
	return aabb


func _obter_icone_padrao_por_id(id_item: String) -> Texture2D:
	var chave := id_item.strip_edges().to_lower()
	if chave == "":
		return null
	if cache_icones_gerados.has(chave):
		return cache_icones_gerados[chave]

	var caminhos_possiveis := [
		"res://assets/icons/%s.png" % chave,
		"res://assets/ui/icons/%s.png" % chave,
		"res://icons/%s.png" % chave
	]
	for caminho in caminhos_possiveis:
		if ResourceLoader.exists(caminho):
			var tex_carregada := load(caminho) as Texture2D
			if tex_carregada:
				cache_icones_gerados[chave] = tex_carregada
				return tex_carregada

	var cor := Color("#C98A4B")
	if "agua" in chave:
		cor = Color("#4DABF7")
	elif "refri" in chave or "soda" in chave:
		cor = Color("#FF6B6B")
	elif "energetico" in chave:
		cor = Color("#3BC9DB")
	elif "cerveja" in chave or "alcool" in chave or "vodka" in chave:
		cor = Color("#FCC419")
	elif "bolo" in chave or "salgado" in chave:
		cor = Color("#F08C00")
	elif "cha" in chave:
		cor = Color("#69DB7C")
	elif "prato" in chave or "caneca" in chave:
		cor = Color("#ADB5BD")

	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var d := Vector2(x - 32, y - 32).length()
			if d <= 24.0:
				img.set_pixel(x, y, cor)
			elif d <= 27.0:
				img.set_pixel(x, y, Color("#F5E8D3"))

	var tex_gerada := ImageTexture.create_from_image(img)
	cache_icones_gerados[chave] = tex_gerada
	return tex_gerada


func _atualizar_tudo() -> void:
	for i in range(GameManager.MAX_SLOTS):
		var item: Dictionary = GameManager.slots[i]
		var nome: String = item.get("nome", "")
		var icone: Texture2D = _obter_icone_item(item)

		# Hotbar inferior: SOMENTE ÍCONE / MINIATURA 3D (sem texto)
		hotbar_botoes[i].text = ""
		hotbar_icones[i].texture = icone
		hotbar_icones[i].visible = (icone != null)

		var estilo_hb := estilo_slot_ativo if i == slot_ativo else estilo_slot_normal
		hotbar_botoes[i].add_theme_stylebox_override("normal", estilo_hb)
		hotbar_botoes[i].add_theme_stylebox_override("hover", estilo_hb)

		# Grade 2x2 dentro da janela modal (miniatura 3D + nome ao apertar 'I')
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
	if label_dinheiro_fixo:
		label_dinheiro_fixo.text = "Carteira: $ %.2f" % valor
