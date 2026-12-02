class_name ItemPensamentoLoja
extends Area3D

@export_group("Configuração do Item")
@export var nome_item: String = "Garrafa de Whisky"
@export var preco: float = 120.00
@export var texto_prompt: String = "[E] Pegar %s ($ %.2f)"

@export_group("Pensamento e Áudio da Protagonista")
@export_multiline var pensamento_rita: String = "Melhor não... preciso guardar meu dinheiro para coisas importantes."
@export var som_suspiro: AudioStream ## Arraste o áudio de suspiro aqui
@export var som_bleep_pensamento: AudioStream ## Opcional: bleep curtinho se quiser bleeps no pensamento
@export var duracao_pensamento: float = 3.5
@export var intervalo_bleeps: float = 0.08

var label_pensamento: Label
var audio_suspiro: AudioStreamPlayer
var audio_bleep: AudioStreamPlayer

var tempo_restante: float = 0.0
var tempo_bleeps_restante: float = 0.0
var timer_bleep: float = 0.0


func _ready() -> void:
	if som_suspiro:
		audio_suspiro = AudioStreamPlayer.new()
		audio_suspiro.stream = som_suspiro
		add_child(audio_suspiro)

	if som_bleep_pensamento:
		audio_bleep = AudioStreamPlayer.new()
		audio_bleep.stream = som_bleep_pensamento
		add_child(audio_bleep)

	_criar_hud_pensamento()


func _criar_hud_pensamento() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 16
	add_child(canvas)

	label_pensamento = Label.new()
	label_pensamento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_pensamento.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_pensamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_pensamento.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label_pensamento.offset_left = -360
	label_pensamento.offset_right = 360
	label_pensamento.offset_top = -150
	label_pensamento.offset_bottom = -80

	label_pensamento.add_theme_font_size_override("font_size", 21)
	label_pensamento.add_theme_color_override("font_color", Color("#F3F0FF"))
	label_pensamento.add_theme_color_override("font_shadow_color", Color.BLACK)
	label_pensamento.add_theme_constant_override("shadow_offset_x", 2)
	label_pensamento.add_theme_constant_override("shadow_offset_y", 2)
	label_pensamento.visible = false
	canvas.add_child(label_pensamento)


func _process(delta: float) -> void:
	if tempo_restante > 0.0:
		tempo_restante -= delta
		if tempo_restante <= 0.0 and label_pensamento:
			label_pensamento.visible = false

	if tempo_bleeps_restante > 0.0:
		tempo_bleeps_restante -= delta
		timer_bleep -= delta
		if timer_bleep <= 0.0:
			_disparar_bleep()
			timer_bleep = intervalo_bleeps


func obter_prompt() -> String:
	if "%s" in texto_prompt and ("%.2f" in texto_prompt or "%f" in texto_prompt):
		return texto_prompt % [nome_item, preco]
	elif "%s" in texto_prompt:
		return texto_prompt % nome_item
	return texto_prompt


func interagir() -> void:
	if label_pensamento:
		label_pensamento.text = '"%s"' % pensamento_rita
		label_pensamento.visible = true
		tempo_restante = duracao_pensamento

	if audio_suspiro and audio_suspiro.stream:
		audio_suspiro.pitch_scale = randf_range(0.96, 1.04)
		audio_suspiro.play()

	if audio_bleep and audio_bleep.stream:
		tempo_bleeps_restante = duracao_pensamento
		timer_bleep = intervalo_bleeps
		_disparar_bleep()


func _disparar_bleep() -> void:
	if audio_bleep and audio_bleep.stream:
		audio_bleep.pitch_scale = randf_range(1.0, 1.14)
		audio_bleep.play()
