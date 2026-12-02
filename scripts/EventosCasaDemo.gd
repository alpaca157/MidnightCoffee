class_name EventosCasaDemo
extends Area3D

enum TipoEvento {
	PORTA_FUNDOS_ANOITECER, ## Leva para a casa dos fundos e escurece para noite
	PORTA_PORAO,            ## 1ª vez: Marcos barra; 2ª vez (após banho): abre o porão
	BANHEIRO_BANHO,         ## Escurece a tela, toca som de banho e clareia
	GATILHO_DESCER_ESCADA,  ## Dispara pensamento da Rita sobre ir ver a tia
	PORTAL_SUBMUNDO         ## Reação assustada da Rita e teleporte/troca para o Submundo
}

@export var tipo_evento: TipoEvento = TipoEvento.PORTA_FUNDOS_ANOITECER
@export var destino_teleporte: Marker3D
@export var marcos_casa: MarcosNPC ## Arraste o Marcos da casa aqui (no evento PORTA_PORAO)
@export var luz_direcional_mundo: DirectionalLight3D ## Arraste o Sol aqui para virar noite
@export var cena_submundo: String = "res://scenes/submundo.tscn"
@export var som_evento: AudioStream
@export var som_suspiro: AudioStream

var fade_rect: ColorRect
var label_pensamento: Label
var audio_player: AudioStreamPlayer
var audio_suspiro: AudioStreamPlayer
var executando: bool = false
var gatilho_disparado: bool = false


func _ready() -> void:
	if som_evento:
		audio_player = AudioStreamPlayer.new()
		audio_player.stream = som_evento
		add_child(audio_player)

	if som_suspiro:
		audio_suspiro = AudioStreamPlayer.new()
		audio_suspiro.stream = som_suspiro
		add_child(audio_suspiro)

	if tipo_evento == TipoEvento.GATILHO_DESCER_ESCADA:
		body_entered.connect(_on_corpo_entrou_escada)

	_criar_hud()


func obter_prompt() -> String:
	if executando:
		return ""
	match tipo_evento:
		TipoEvento.PORTA_FUNDOS_ANOITECER:
			if ControladorDemo.etapa_atual < ControladorDemo.Etapa.IR_CASA_FUNDOS:
				return "Ainda preciso terminar meu turno na cafeteria."
			return "[E] Entrar na casa dos fundos"
		TipoEvento.PORTA_PORAO:
			return "[E] Abrir porta do porão"
		TipoEvento.BANHEIRO_BANHO:
			if ControladorDemo.etapa_atual == ControladorDemo.Etapa.BARRADO_PORAO_BANHO:
				return "[E] Tomar banho"
			return "Não preciso tomar banho agora."
		TipoEvento.PORTAL_SUBMUNDO:
			return "[E] Aproximar-se do portal"
	return ""


func interagir() -> void:
	if executando:
		return

	match tipo_evento:
		TipoEvento.PORTA_FUNDOS_ANOITECER:
			if ControladorDemo.etapa_atual < ControladorDemo.Etapa.IR_CASA_FUNDOS:
				return
			_executar_fade_e_teleporte(true)

		TipoEvento.PORTA_PORAO:
			if ControladorDemo.etapa_atual < ControladorDemo.Etapa.DESCER_IR_PORAO:
				if marcos_casa:
					marcos_casa.ativar_bloqueio_porao()
			else:
				ControladorDemo.avancar_para(ControladorDemo.Etapa.DENTRO_PORAO_PORTAL)
				_executar_fade_e_teleporte(false, func():
					_mostrar_pensamento("Hã?! O que é isso aqui embaixo?! Onde está a tia Amélia?!", 4.5)
				)

		TipoEvento.BANHEIRO_BANHO:
			if ControladorDemo.etapa_atual != ControladorDemo.Etapa.BARRADO_PORAO_BANHO:
				return
			_executar_cena_banho()

		TipoEvento.PORTAL_SUBMUNDO:
			_executar_entrada_submundo()


func _on_corpo_entrou_escada(body: Node3D) -> void:
	if gatilho_disparado:
		return
	if (body.name == "Player" or body.is_in_group("player")) and ControladorDemo.etapa_atual == ControladorDemo.Etapa.DESCER_IR_PORAO:
		gatilho_disparado = true
		_mostrar_pensamento("Hmm... o Marcos foi ao mercado comprar algo para o jantar. Está tudo silencioso demais... eu deveria ver o que a tia Amélia está fazendo.", 5.5)


func _executar_fade_e_teleporte(anoitecer: bool, apos_chegar: Callable = Callable()) -> void:
	executando = true
	if audio_player and audio_player.stream:
		audio_player.play()

	var t1 := create_tween()
	t1.tween_property(fade_rect, "color:a", 1.0, 0.45)
	await t1.finished

	if anoitecer and luz_direcional_mundo:
		luz_direcional_mundo.light_energy = 0.08
		luz_direcional_mundo.light_color = Color("#5A6FA8")

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and destino_teleporte:
		player.global_position = destino_teleporte.global_position
		player.rotation.y = destino_teleporte.rotation.y

	var t2 := create_tween()
	t2.tween_property(fade_rect, "color:a", 0.0, 0.55)
	await t2.finished

	executando = false
	if apos_chegar.is_valid():
		apos_chegar.call()


func _executar_cena_banho() -> void:
	executando = true
	if audio_player and audio_player.stream:
		audio_player.play()

	var t1 := create_tween()
	t1.tween_property(fade_rect, "color:a", 1.0, 0.6)
	await t1.finished

	await get_tree().create_timer(2.2).timeout
	ControladorDemo.avancar_para(ControladorDemo.Etapa.DESCER_IR_PORAO)

	var t2 := create_tween()
	t2.tween_property(fade_rect, "color:a", 0.0, 0.8)
	await t2.finished

	executando = false
	_mostrar_pensamento("Bem melhor... agora vou descer e ver se o jantar já está saindo.", 3.5)


func _executar_entrada_submundo() -> void:
	executando = true
	_mostrar_pensamento("Não tenho escolha... se a tia Amélia entrou nisso, eu preciso ir atrás dela!", 3.2)
	await get_tree().create_timer(2.6).timeout

	if audio_player and audio_player.stream:
		audio_player.play()

	var t1 := create_tween()
	t1.tween_property(fade_rect, "color:a", 1.0, 0.8)
	await t1.finished

	if cena_submundo != "" and ResourceLoader.exists(cena_submundo):
		get_tree().change_scene_to_file(cena_submundo)


func _mostrar_pensamento(texto: String, duracao: float) -> void:
	if audio_suspiro and audio_suspiro.stream:
		audio_suspiro.play()
	label_pensamento.text = '"%s"' % texto
	label_pensamento.visible = true
	await get_tree().create_timer(duracao).timeout
	if is_instance_valid(label_pensamento):
		label_pensamento.visible = false


func _criar_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 22
	add_child(canvas)

	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	canvas.add_child(fade_rect)

	label_pensamento = Label.new()
	label_pensamento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_pensamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_pensamento.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label_pensamento.offset_left = -380
	label_pensamento.offset_right = 380
	label_pensamento.offset_top = -150
	label_pensamento.offset_bottom = -70
	label_pensamento.add_theme_font_size_override("font_size", 20)
	label_pensamento.add_theme_color_override("font_color", Color("#F3F0FF"))
	label_pensamento.add_theme_color_override("font_shadow_color", Color.BLACK)
	label_pensamento.add_theme_constant_override("shadow_offset_x", 2)
	label_pensamento.add_theme_constant_override("shadow_offset_y", 2)
	label_pensamento.visible = false
	canvas.add_child(label_pensamento)
