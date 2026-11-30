class_name PauseMenu
extends CanvasLayer

@onready var overlay: ColorRect = get_node_or_null("Overlay")
@onready var main_pause_panel: PanelContainer = $MainPausePanel
@onready var btn_continuar: Button = $MainPausePanel/VBoxContainer/BtnContinuar
@onready var btn_controles_rapido: Button = $MainPausePanel/VBoxContainer/BtnControlesRapido
@onready var btn_salvar_jogo: Button = $MainPausePanel/VBoxContainer/BtnSalvarJogo
@onready var btn_opcoes: Button = $MainPausePanel/VBoxContainer/BtnOpcoes
@onready var btn_salvar_e_sair: Button = $MainPausePanel/VBoxContainer/BtnSalvarESair
@onready var feedback_label: Label = $MainPausePanel/VBoxContainer/FeedbackLabel

@onready var save_slots_panel: PanelContainer = get_node_or_null("SaveSlotsPanel")
@onready var slots_container: VBoxContainer = get_node_or_null("SaveSlotsPanel/VBoxContainer/SlotsContainer")
@onready var btn_voltar_save: Button = get_node_or_null("SaveSlotsPanel/VBoxContainer/BtnVoltarSave")

@onready var options_panel: OptionsPanel = $OptionsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIThemeHelper.style_dark_panel(main_pause_panel)
	if save_slots_panel:
		UIThemeHelper.style_dark_panel(save_slots_panel)

	for btn in [btn_continuar, btn_controles_rapido, btn_salvar_jogo, btn_opcoes, btn_salvar_e_sair]:
		btn.custom_minimum_size = Vector2(340, 50)
		UIThemeHelper.style_coffee_button(btn, 20)

	if btn_voltar_save:
		UIThemeHelper.style_coffee_button(btn_voltar_save, 20)
		btn_voltar_save.pressed.connect(_show_main_pause)

	btn_continuar.pressed.connect(resume_game)
	btn_controles_rapido.pressed.connect(_on_controles_rapido_pressed)
	btn_salvar_jogo.pressed.connect(_on_salvar_jogo_pressed)
	btn_opcoes.pressed.connect(_on_opcoes_pressed)
	btn_salvar_e_sair.pressed.connect(_on_salvar_e_sair_pressed)
	options_panel.closed.connect(_show_main_pause)

	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return

	if not visible:
		pause_game()
		get_viewport().set_input_as_handled()
	else:
		if options_panel.visible:
			options_panel.close_options()
		elif save_slots_panel and save_slots_panel.visible:
			_show_main_pause()
		else:
			resume_game()
		get_viewport().set_input_as_handled()


func pause_game() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	feedback_label.text = ""
	_show_main_pause()


func resume_game() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_main_pause() -> void:
	main_pause_panel.visible = true
	if save_slots_panel:
		save_slots_panel.visible = false
	options_panel.visible = false

	var save_check: Dictionary = GameManager.can_save_game()
	var can_save: bool = save_check["allowed"]
	btn_salvar_jogo.disabled = not can_save
	btn_salvar_e_sair.disabled = not can_save

	if not can_save:
		feedback_label.text = save_check["reason"]
		feedback_label.add_theme_color_override("font_color", Color("#FF7B7B"))
	else:
		feedback_label.text = ""


func _on_controles_rapido_pressed() -> void:
	main_pause_panel.visible = false
	if save_slots_panel:
		save_slots_panel.visible = false
	options_panel.visible = true
	options_panel.open_tab("controles")


func _on_opcoes_pressed() -> void:
	main_pause_panel.visible = false
	if save_slots_panel:
		save_slots_panel.visible = false
	options_panel.visible = true
	options_panel.open_tab("sons")


func _on_salvar_jogo_pressed() -> void:
	var save_check: Dictionary = GameManager.can_save_game()
	if not save_check["allowed"]:
		_show_main_pause()
		return

	if save_slots_panel == null or slots_container == null:
		# Salva direto no slot ativo caso o painel de slots não esteja montado
		var res: Dictionary = SaveSystem.save_game(GameManager.active_save_slot)
		feedback_label.text = res["message"]
		feedback_label.add_theme_color_override(
			"font_color",
			Color("#98E89E") if res["success"] else Color("#FF7B7B")
		)
		return

	_populate_save_slots()
	main_pause_panel.visible = false
	options_panel.visible = false
	save_slots_panel.visible = true


func _on_salvar_e_sair_pressed() -> void:
	var result: Dictionary = SaveSystem.save_game(GameManager.active_save_slot)
	if result["success"]:
		GameManager.return_to_main_menu()
	else:
		feedback_label.text = result["message"]
		feedback_label.add_theme_color_override("font_color", Color("#FF7B7B"))


func _populate_save_slots() -> void:
	for child in slots_container.get_children():
		child.queue_free()

	for slot in range(1, SaveSystem.MAX_SLOTS + 1):
		var meta: Dictionary = SaveSystem.get_slot_metadata(slot)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 66)
		UIThemeHelper.style_coffee_button(btn, 18)

		if meta.get("exists", false):
			btn.text = "SOBRESCREVER SLOT %d  |  %s  (%s)" % [
				slot,
				meta["phase_name"],
				meta["timestamp"]
			]
		else:
			btn.text = "SALVAR NO SLOT %d  —  [ Slot Vazio ]" % slot

		btn.pressed.connect(func() -> void:
			var res: Dictionary = SaveSystem.save_game(slot)
			_show_main_pause()
			feedback_label.text = res["message"]
			feedback_label.add_theme_color_override(
				"font_color",
				Color("#98E89E") if res["success"] else Color("#FF7B7B")
			)
		)
		slots_container.add_child(btn)
