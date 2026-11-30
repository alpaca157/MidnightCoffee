class_name OptionsPanel
extends PanelContainer

signal closed

@onready var main_vbox: VBoxContainer = $VBoxContainer
@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var tab_buttons_box: HBoxContainer = $VBoxContainer/TabButtonsBox
@onready var btn_tab_sons: Button = $VBoxContainer/TabButtonsBox/BtnTabSons
@onready var btn_tab_controles: Button = $VBoxContainer/TabButtonsBox/BtnTabControles
@onready var btn_tab_jogabilidade: Button = $VBoxContainer/TabButtonsBox/BtnTabJogabilidade
@onready var btn_tab_video: Button = $VBoxContainer/TabButtonsBox/BtnTabVideo

@onready var content_margin: MarginContainer = $VBoxContainer/ContentMargin
@onready var tab_sons: VBoxContainer = $VBoxContainer/ContentMargin/TabSons
@onready var tab_controles: VBoxContainer = $VBoxContainer/ContentMargin/TabControles
@onready var tab_jogabilidade: VBoxContainer = $VBoxContainer/ContentMargin/TabJogabilidade
@onready var tab_video: VBoxContainer = $VBoxContainer/ContentMargin/TabVideo
@onready var btn_voltar: Button = $VBoxContainer/FooterBox/BtnVoltar


func _ready() -> void:
	UIThemeHelper.style_dark_panel(self)

	_garantir_barramentos_audio()
	_aplicar_todos_volumes_atuais()

	# Espaçamento geral e título grande
	main_vbox.add_theme_constant_override("separation", 28)
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", Color("#F5E8D3"))

	# Margens internas para centralizar e preencher o conteúdo
	content_margin.add_theme_constant_override("margin_left", 90)
	content_margin.add_theme_constant_override("margin_right", 90)
	content_margin.add_theme_constant_override("margin_top", 25)
	content_margin.add_theme_constant_override("margin_bottom", 25)

	tab_buttons_box.add_theme_constant_override("separation", 20)
	for tab_btn in [btn_tab_sons, btn_tab_controles, btn_tab_jogabilidade, btn_tab_video]:
		tab_btn.custom_minimum_size = Vector2(220, 56)
		UIThemeHelper.style_coffee_button(tab_btn, 22)

	btn_voltar.custom_minimum_size = Vector2(260, 60)
	UIThemeHelper.style_coffee_button(btn_voltar, 24)

	for tab in [tab_sons, tab_controles, tab_jogabilidade, tab_video]:
		tab.add_theme_constant_override("separation", 34)
		tab.alignment = BoxContainer.ALIGNMENT_CENTER

	btn_tab_sons.pressed.connect(func() -> void: open_tab("sons"))
	btn_tab_controles.pressed.connect(func() -> void: open_tab("controles"))
	btn_tab_jogabilidade.pressed.connect(func() -> void: open_tab("jogabilidade"))
	btn_tab_video.pressed.connect(func() -> void: open_tab("video"))
	btn_voltar.pressed.connect(close_options)

	_build_sons_tab()
	_build_controles_tab()
	_build_jogabilidade_tab()
	_build_video_tab()
	open_tab("sons")


func _garantir_barramentos_audio() -> void:
	for bus_name in ["Music", "Ambience", "Characters", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _aplicar_volume_bus(bus_name: String, valor_linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var v := clampf(valor_linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(v) if v > 0.001 else -80.0)
	AudioServer.set_bus_mute(idx, v <= 0.001)
	if SettingsManager.has_method("set_bus_volume"):
		SettingsManager.set_bus_volume(bus_name, v)


func _aplicar_todos_volumes_atuais() -> void:
	_aplicar_volume_bus("Master", SettingsManager.master_volume)
	_aplicar_volume_bus("SFX", SettingsManager.master_volume)
	_aplicar_volume_bus("Music", SettingsManager.music_volume)
	_aplicar_volume_bus("Ambience", SettingsManager.ambience_volume)
	_aplicar_volume_bus("Characters", SettingsManager.characters_volume)


func open_tab(tab_name: String) -> void:
	tab_sons.visible = (tab_name == "sons")
	tab_controles.visible = (tab_name == "controles")
	tab_jogabilidade.visible = (tab_name == "jogabilidade")
	tab_video.visible = (tab_name == "video")


func close_options() -> void:
	SettingsManager.save_settings()
	visible = false
	closed.emit()


# --- ABA 1: SONS ---
func _build_sons_tab() -> void:
	_add_slider_row(tab_sons, "Volume Geral", SettingsManager.master_volume, 0.0, 1.0, 0.05, func(val: float) -> void:
		SettingsManager.master_volume = val
		_aplicar_volume_bus("Master", val)
		_aplicar_volume_bus("SFX", val)
	)
	_add_slider_row(tab_sons, "Volume da Música", SettingsManager.music_volume, 0.0, 1.0, 0.05, func(val: float) -> void:
		SettingsManager.music_volume = val
		_aplicar_volume_bus("Music", val)
	)
	_add_slider_row(tab_sons, "Volume do Ambiente", SettingsManager.ambience_volume, 0.0, 1.0, 0.05, func(val: float) -> void:
		SettingsManager.ambience_volume = val
		_aplicar_volume_bus("Ambience", val)
	)
	_add_slider_row(tab_sons, "Volume de Pessoas", SettingsManager.characters_volume, 0.0, 1.0, 0.05, func(val: float) -> void:
		SettingsManager.characters_volume = val
		_aplicar_volume_bus("Characters", val)
	)


# --- ABA 2: CONTROLES (SOMENTE LEITURA, SEPARADOS POR PLAYER E CARRO) ---
func _build_controles_tab() -> void:
	tab_controles.add_theme_constant_override("separation", 18)

	var info := Label.new()
	info.text = "Os comandos do jogo são fixos e não podem ser alterados."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color("#D8C3A5"))
	info.add_theme_font_size_override("font_size", 22)
	tab_controles.add_child(info)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_controles.add_child(scroll)

	var scroll_margin := MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_margin.add_theme_constant_override("margin_right", 28)
	scroll_margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(scroll_margin)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 24)
	scroll_margin.add_child(list_vbox)

	var player_bindings: Array[Array] = [
		["Andar", "W A S D"],
		["Câmera", "Mouse"],
		["Pular", "Espaço"],
		["Correr", "Shift"],
		["Agachar", "Ctrl"],
		["Interagir / Entrar no Carro", "E / Clique Esquerdo"],
		["Equipar ou guardar Bússola", "R"],
		["Abrir / Fechar Inventário", "I"],
		["Pausar / Voltar", "ESC"]
	]

	var car_bindings: Array[Array] = [
		["Acelerar", "W"],
		["Frear / Ré", "S"],
		["Virar Direção", "A / D"],
		["Olhar ao Redor", "Mouse"],
		["Ligar / Desligar Motor", "F"],
		["Ligar Rádio / Buzinar", "Clique Esquerdo"],
		["Sair do Carro (na porta)", "E"]
	]

	_add_controls_section(list_vbox, "CONTROLES — PLAYER", player_bindings)
	_add_controls_section(list_vbox, "CONTROLES — CARRO", car_bindings)


func _add_controls_section(parent: VBoxContainer, section_title: String, bindings: Array[Array]) -> void:
	var section_vbox := VBoxContainer.new()
	section_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section_vbox.add_theme_constant_override("separation", 10)
	parent.add_child(section_vbox)

	var header := Label.new()
	header.text = section_title
	header.add_theme_color_override("font_color", Color("#DFB775"))
	header.add_theme_font_size_override("font_size", 22)
	section_vbox.add_child(header)

	var sep := HSeparator.new()
	sep.modulate = Color("#DFB775")
	section_vbox.add_child(sep)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 12)
	section_vbox.add_child(grid)

	for entry in bindings:
		var action_lbl := Label.new()
		action_lbl.text = entry[0]
		action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_lbl.add_theme_color_override("font_color", Color("#F5E8D3"))
		action_lbl.add_theme_font_size_override("font_size", 22)

		var key_lbl := Label.new()
		key_lbl.text = entry[1]
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_lbl.add_theme_color_override("font_color", Color("#DFB775"))
		key_lbl.add_theme_font_size_override("font_size", 22)

		grid.add_child(action_lbl)
		grid.add_child(key_lbl)


# --- ABA 3: JOGABILIDADE ---
func _build_jogabilidade_tab() -> void:
	_add_slider_row(tab_jogabilidade, "Sensibilidade do Mouse", SettingsManager.mouse_sensitivity * 1000.0, 0.5, 10.0, 0.1, func(val: float) -> void:
		SettingsManager.mouse_sensitivity = val / 1000.0
	)
	_add_slider_row(tab_jogabilidade, "Campo de Visão (FOV)", SettingsManager.camera_fov, 60.0, 95.0, 1.0, func(val: float) -> void:
		SettingsManager.camera_fov = val
	)
	_add_toggle_row(tab_jogabilidade, "Inverter Eixo Y do Mouse", SettingsManager.invert_y, func(pressed: bool) -> void:
		SettingsManager.invert_y = pressed
	)

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 52)
	var lbl := Label.new()
	lbl.text = "Tamanho do Diálogo"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)

	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(280, 50)
	opt.add_theme_font_size_override("font_size", 22)
	opt.add_item("Pequeno", 0)
	opt.add_item("Médio", 1)
	opt.add_item("Grande", 2)
	opt.selected = SettingsManager.dialogue_size
	opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.dialogue_size = idx
	)

	row.add_child(lbl)
	row.add_child(opt)
	tab_jogabilidade.add_child(row)


# --- ABA 4: VÍDEO ---
func _build_video_tab() -> void:
	_add_toggle_row(tab_video, "Tela Cheia", SettingsManager.fullscreen, func(pressed: bool) -> void:
		SettingsManager.fullscreen = pressed
		SettingsManager.apply_video_settings()
	)
	_add_toggle_row(tab_video, "Sincronização Vertical (V-Sync)", SettingsManager.vsync_enabled, func(pressed: bool) -> void:
		SettingsManager.vsync_enabled = pressed
		SettingsManager.apply_video_settings()
	)

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 52)
	var lbl := Label.new()
	lbl.text = "Qualidade Gráfica"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 26)

	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(280, 50)
	opt.add_theme_font_size_override("font_size", 22)
	opt.add_item("Baixa", 0)
	opt.add_item("Média", 1)
	opt.add_item("Alta", 2)
	opt.selected = SettingsManager.quality_preset
	opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.quality_preset = idx
		SettingsManager.apply_video_settings()
	)

	row.add_child(lbl)
	row.add_child(opt)
	tab_video.add_child(row)


# --- HELPERS DE CONSTRUÇÃO DE LINHAS ---
func _add_slider_row(parent: VBoxContainer, label_text: String, initial: float, min_v: float, max_v: float, step_v: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 52)
	row.add_theme_constant_override("separation", 24)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(85, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.add_theme_color_override("font_color", Color("#DFB775"))
	val_lbl.add_theme_font_size_override("font_size", 24)

	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(420, 40)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = initial

	var update_text := func(v: float) -> void:
		if max_v <= 1.0:
			val_lbl.text = "%d%%" % roundi(v * 100.0)
		else:
			val_lbl.text = "%.1f" % v

	update_text.call(initial)
	slider.value_changed.connect(func(v: float) -> void:
		update_text.call(v)
		on_change.call(v)
	)

	row.add_child(lbl)
	row.add_child(slider)
	row.add_child(val_lbl)
	parent.add_child(row)


func _add_toggle_row(parent: VBoxContainer, label_text: String, initial: bool, on_toggle: Callable) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 52)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)

	var check := CheckButton.new()
	check.scale = Vector2(1.4, 1.4)
	check.button_pressed = initial
	check.toggled.connect(on_toggle)

	row.add_child(lbl)
	row.add_child(check)
	parent.add_child(row)
