class_name MainMenu
extends Control

@onready var menu_buttons_container: VBoxContainer = $MenuButtonsContainer
@onready var btn_novo_jogo: Button = $MenuButtonsContainer/BtnNovoJogo
@onready var btn_carregar_jogo: Button = $MenuButtonsContainer/BtnCarregarJogo
@onready var btn_opcoes: Button = $MenuButtonsContainer/BtnOpcoes
@onready var btn_sair: Button = $MenuButtonsContainer/BtnSair

@onready var load_game_panel: PanelContainer = $LoadGamePanel
@onready var slots_container: VBoxContainer = $LoadGamePanel/VBoxContainer/SlotsContainer
@onready var btn_voltar_load: Button = $LoadGamePanel/VBoxContainer/BtnVoltarLoad

@onready var options_panel: OptionsPanel = $OptionsPanel

@onready var musica_menu: AudioStreamPlayer2D = get_node_or_null("MusicaMenu")
@onready var som_botao: AudioStreamPlayer2D = get_node_or_null("SomBotao")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false

	UIThemeHelper.style_coffee_button(btn_novo_jogo, 22)
	UIThemeHelper.style_coffee_button(btn_carregar_jogo, 22)
	UIThemeHelper.style_coffee_button(btn_opcoes, 22)
	UIThemeHelper.style_coffee_button(btn_sair, 22)
	UIThemeHelper.style_coffee_button(btn_voltar_load, 20)
	UIThemeHelper.style_dark_panel(load_game_panel)

	btn_novo_jogo.pressed.connect(_on_novo_jogo_pressed)
	btn_carregar_jogo.pressed.connect(_on_carregar_jogo_pressed)
	btn_opcoes.pressed.connect(_on_opcoes_pressed)
	btn_sair.pressed.connect(_on_sair_pressed)
	btn_voltar_load.pressed.connect(_close_subpanels)
	options_panel.closed.connect(_close_subpanels)

	_conectar_sons_botoes(self)

	if musica_menu and musica_menu.stream and not musica_menu.playing:
		musica_menu.play()

	_close_subpanels()


func _conectar_sons_botoes(no: Node) -> void:
	for filho in no.get_children():
		if filho is BaseButton:
			if not filho.pressed.is_connected(_tocar_som_botao):
				filho.pressed.connect(_tocar_som_botao)
		_conectar_sons_botoes(filho)


func _tocar_som_botao() -> void:
	if som_botao and som_botao.stream:
		som_botao.pitch_scale = randf_range(0.96, 1.04)
		som_botao.play()


func _parar_musica_menu() -> void:
	if musica_menu and musica_menu.playing:
		musica_menu.stop()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if options_panel.visible:
			options_panel.close_options()
			get_viewport().set_input_as_handled()
		elif load_game_panel.visible:
			_close_subpanels()
			get_viewport().set_input_as_handled()


func _on_novo_jogo_pressed() -> void:
	_tocar_som_botao()
	_parar_musica_menu()
	await get_tree().create_timer(0.12).timeout
	var slot: int = SaveSystem.get_first_available_slot()
	GameManager.start_new_game(slot)


func _on_carregar_jogo_pressed() -> void:
	_populate_save_slots()
	menu_buttons_container.visible = false
	options_panel.visible = false
	load_game_panel.visible = true


func _on_opcoes_pressed() -> void:
	menu_buttons_container.visible = false
	load_game_panel.visible = false
	options_panel.visible = true
	options_panel.open_tab("sons")


func _on_sair_pressed() -> void:
	_tocar_som_botao()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()


func _close_subpanels() -> void:
	load_game_panel.visible = false
	options_panel.visible = false
	menu_buttons_container.visible = true


func _populate_save_slots() -> void:
	for child in slots_container.get_children():
		child.queue_free()

	for slot in range(1, SaveSystem.MAX_SLOTS + 1):
		var meta: Dictionary = SaveSystem.get_slot_metadata(slot)
		var slot_row := HBoxContainer.new()
		slot_row.add_theme_constant_override("separation", 12)

		var load_btn := Button.new()
		load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load_btn.custom_minimum_size = Vector2(0, 68)
		UIThemeHelper.style_coffee_button(load_btn, 18)

		if meta.get("exists", false):
			load_btn.text = "SLOT %d  |  %s  |  Dinheiro: $%d  (%s)" % [
				slot,
				meta["phase_name"],
				meta["money"],
				meta["timestamp"]
			]
			load_btn.pressed.connect(func() -> void:
				_tocar_som_botao()
				_parar_musica_menu()
				await get_tree().create_timer(0.12).timeout
				SaveSystem.load_game(slot)
			)
		else:
			load_btn.text = "SLOT %d  —  [ Vazio ]" % slot
			load_btn.disabled = true

		slot_row.add_child(load_btn)

		if meta.get("exists", false):
			var del_btn := Button.new()
			del_btn.text = "Apagar"
			del_btn.custom_minimum_size = Vector2(110, 68)
			UIThemeHelper.style_coffee_button(del_btn, 16)
			del_btn.pressed.connect(func() -> void:
				_tocar_som_botao()
				SaveSystem.delete_save(slot)
				_populate_save_slots()
			)
			slot_row.add_child(del_btn)

		slots_container.add_child(slot_row)
