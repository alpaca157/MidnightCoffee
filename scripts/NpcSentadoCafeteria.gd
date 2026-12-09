class_name NpcSentadoCafeteria
extends Area3D

@export var nome_npc: String = "Cliente"
@export var texto_prompt: String = "[E] Conversar"
@export var nome_animacao_sentado: String = "Sit"

@export_multiline var falas_aleatorias: Array[String] = [
	"O café daqui é a única coisa que me mantém acordado nessa estrada.",
	"Você viu o movimento estranho perto da floresta ontem à noite?",
	"Tô esperando meu pedido faz um tempinho, mas o cheiro tá ótimo.",
	"Dizem que quem pega o desvio antigo depois da meia-noite não volta igual.",
	"Nada melhor que uma pausa antes de seguir viagem."
]

var em_dialogo: bool = false
var _ultimo_indice: int = -1
var _canvas: CanvasLayer = null

func _ready() -> void:
	add_to_group("caixa_loja") # Faz o Player travar a câmera e esconder a mira enquanto fala

	var anim_player := get_parent().find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player:
		for anim_nome in anim_player.get_animation_list():
			if anim_nome.to_lower().contains(nome_animacao_sentado.to_lower()):
				var anim := anim_player.get_animation(anim_nome)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
				anim_player.play(anim_nome)
				break

func obter_prompt() -> String:
	return "" if em_dialogo else texto_prompt

func interagir() -> void:
	if em_dialogo or falas_aleatorias.is_empty():
		return

	em_dialogo = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var idx := randi() % falas_aleatorias.size()
	if falas_aleatorias.size() > 1 and idx == _ultimo_indice:
		idx = (idx + 1) % falas_aleatorias.size()
	_ultimo_indice = idx

	_mostrar_caixa_fala(falas_aleatorias[idx])

func _mostrar_caixa_fala(texto: String) -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 30
	add_child(_canvas)

	var painel := PanelContainer.new()
	painel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	painel.offset_left = -360
	painel.offset_right = 360
	painel.offset_top = -185
	painel.offset_bottom = -45
	_canvas.add_child(painel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	painel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var lbl_nome := Label.new()
	lbl_nome.text = nome_npc
	lbl_nome.add_theme_font_size_override("font_size", 18)
	lbl_nome.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	vbox.add_child(lbl_nome)

	var lbl_fala := Label.new()
	lbl_fala.text = texto
	lbl_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_fala.add_theme_font_size_override("font_size", 17)
	vbox.add_child(lbl_fala)

	var btn_fechar := Button.new()
	btn_fechar.text = "Fechar [E / Esc]"
	btn_fechar.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn_fechar.pressed.connect(_fechar_dialogo)
	vbox.add_child(btn_fechar)

func _unhandled_input(event: InputEvent) -> void:
	if em_dialogo and (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_fechar_dialogo()

func _fechar_dialogo() -> void:
	em_dialogo = false
	if is_instance_valid(_canvas):
		_canvas.queue_free()
		_canvas = null
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
