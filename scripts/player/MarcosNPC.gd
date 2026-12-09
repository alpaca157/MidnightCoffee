class_name MarcosNPC
extends CharacterBody3D

enum ModoMarcos {
	CAFETERIA,
	CASA_PORAO
}

enum EstadoMarcos {
	INICIO_TURNO,
	FORA_DA_LOJA,
	VOLTOU_FIM_TURNO,
	ENCERRADO
}

@export_group("Configuração Geral")
@export var modo_marcos: ModoMarcos = ModoMarcos.CAFETERIA
@export var nome_npc: String = "Marcos"
@export var nome_player: String = "Rita"
@export var velocidade_andar: float = 2.6

@export_group("Pontos de Navegação (Cafeteria)")
@export var ponto_balcao: Marker3D
@export var ponto_porta_frente: Marker3D
@export var spawner_clientes: SpawnerClientesCafeteria
@export var luz_sol_ambiente: DirectionalLight3D

@export_group("Áudio e Bleeps")
@export var som_bleep_marcos: AudioStream
@export var som_bleep_player: AudioStream
@export var duracao_fala_bleeps: float = 3.2
@export var intervalo_entre_bleeps: float = 0.075

@export_group("Falas - Início na Cafeteria")
@export var falas_inicio_cafeteria: PackedStringArray = [
	"NPC: Que bom que você chegou, Rita. Hoje o movimento promete.",
	"Player: Oi, Marcos! Cadê a tia Amélia? Ela não costuma abrir o caixa?",
	"NPC: Ela desceu para o porão da casa mais cedo. Disse que estava organizando umas coisas antigas e pediu para não ser incomodada.",
	"NPC: Preciso dar um pulo na rua para resolver uma entrega. Você segura as pontas atendendo os clientes por aqui?",
	"Player: Pode deixar comigo! Eu cuido do balcão.",
	"NPC: Valeu mesmo. Não demoro."
]

@export_group("Falas - Volta na Cafeteria (Após 6 clientes)")
@export var falas_volta_cafeteria: PackedStringArray = [
	"NPC: Voltei! Pelo visto você deu conta do recado direitinho.",
	"Player: Foi tranquilo até! Já atendi todo o pessoal que entrou.",
	"NPC: Ótimo. Já está ficando tarde, vou fechar a cafeteria e conferir o caixa.",
	"NPC: Pode ir entrando para a casa dos fundos para descansar, eu já chego lá."
]

@export_group("Falas - Impedindo Entrada no Porão")
@export var falas_bloqueio_porao: PackedStringArray = [
	"NPC: Ei, calma aí, Rita! Onde você pensa que vai?",
	"Player: Só ia dar um oi para a tia Amélia... ela está lá embaixo faz horas.",
	"NPC: Ela pediu silêncio absoluto lá embaixo hoje. Sobe, toma um banho quente e relaxa um pouco, está bem?",
	"Player: Tá bom, tá bom... eu já vou subir."
]

var estado_marcos: EstadoMarcos = EstadoMarcos.INICIO_TURNO
var nav_agent: NavigationAgent3D
var anim_player: AnimationPlayer
var destino_atual: Node3D = null
var sumir_ao_chegar: bool = false
var em_dialogo: bool = false
var falas_atuais: Array[String] = []
var indice_fala: int = 0
var callback_pos_dialogo: Callable

# HUD e Áudio
var caixa_dialogo: PanelContainer
var label_nome: Label
var label_texto: Label
var label_continuar: Label
var audio_voz_npc: AudioStreamPlayer
var audio_voz_player: AudioStreamPlayer
var tempo_voz_restante: float = 0.0
var timer_proximo_bleep: float = 0.0
var falante_atual_audio: AudioStreamPlayer = null
var pitch_base_atual: float = 1.0


func _ready() -> void:
	add_to_group("caixa_loja")
	add_to_group("npc_marcos")
	nav_agent = get_node_or_null("NavigationAgent3D")
	var anims := find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		anim_player = anims[0] as AnimationPlayer

	if som_bleep_marcos:
		audio_voz_npc = AudioStreamPlayer.new()
		audio_voz_npc.stream = som_bleep_marcos
		add_child(audio_voz_npc)

	if som_bleep_player:
		audio_voz_player = AudioStreamPlayer.new()
		audio_voz_player.stream = som_bleep_player
		add_child(audio_voz_player)

	_criar_hud_dialogo()
	_tocar_animacao("Idle")

	if modo_marcos == ModoMarcos.CAFETERIA:
		CafeteriaManager.turno_concluido.connect(_on_turno_concluido)
	elif modo_marcos == ModoMarcos.CASA_PORAO:
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED


func _on_turno_concluido() -> void:
	if modo_marcos != ModoMarcos.CAFETERIA:
		return

	# Aguarda o 6º cliente sair pela porta antes de o Marcos entrar
	await get_tree().create_timer(4.5).timeout

	estado_marcos = EstadoMarcos.VOLTOU_FIM_TURNO
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if ponto_porta_frente:
		global_position = ponto_porta_frente.global_position
	sumir_ao_chegar = false
	destino_atual = ponto_balcao


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * delta

	if destino_atual != null:
		var dist := Vector2(global_position.x, global_position.z).distance_to(
			Vector2(destino_atual.global_position.x, destino_atual.global_position.z)
		)
		if dist <= 0.35:
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			var rot_final := destino_atual.rotation.y
			destino_atual = null
			rotation.y = rot_final
			_tocar_animacao("Idle")
			if sumir_ao_chegar:
				visible = false
				process_mode = Node.PROCESS_MODE_DISABLED
			return

		var prox := destino_atual.global_position
		if nav_agent:
			nav_agent.target_position = destino_atual.global_position
			if not nav_agent.is_navigation_finished():
				prox = nav_agent.get_next_path_position()

		var dir := prox - global_position
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()
			velocity.x = dir.x * velocidade_andar
			velocity.z = dir.z * velocidade_andar
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
			_tocar_animacao("Walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()


func _tocar_animacao(nome_busca: String) -> void:
	if anim_player == null:
		return
	for anim in anim_player.get_animation_list():
		if nome_busca.to_lower() in anim.to_lower():
			if anim_player.current_animation != anim or not anim_player.is_playing():
				anim_player.play(anim)
			return
	if nome_busca.to_lower() == "idle":
		for anim in anim_player.get_animation_list():
			if "walk" in anim.to_lower() or "andar" in anim.to_lower():
				anim_player.play(anim)
				anim_player.seek(0.0, true)
				anim_player.pause()
				return


func obter_prompt() -> String:
	if em_dialogo or destino_atual != null or not visible:
		return ""
	if modo_marcos == ModoMarcos.CAFETERIA:
		if estado_marcos in [EstadoMarcos.INICIO_TURNO, EstadoMarcos.VOLTOU_FIM_TURNO]:
			return "[E] Falar com Marcos"
	return ""


func interagir() -> void:
	if em_dialogo or destino_atual != null or not visible:
		return

	if modo_marcos == ModoMarcos.CAFETERIA:
		if estado_marcos == EstadoMarcos.INICIO_TURNO:
			_iniciar_dialogo(falas_inicio_cafeteria, func():
				estado_marcos = EstadoMarcos.FORA_DA_LOJA
				sumir_ao_chegar = true
				destino_atual = ponto_porta_frente
				CafeteriaManager.iniciar_turno()
				if spawner_clientes:
					spawner_clientes.iniciar_atendimento()
			)
		elif estado_marcos == EstadoMarcos.VOLTOU_FIM_TURNO:
			_iniciar_dialogo(falas_volta_cafeteria, func():
				estado_marcos = EstadoMarcos.ENCERRADO
				GameManager.progression_flags["cafeteria_closed"] = true
				CafeteriaManager.liberar_porta_fundos()
			)


func ativar_bloqueio_porao() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_tocar_animacao("Idle")
	_iniciar_dialogo(falas_bloqueio_porao, func():
		GameManager.progression_flags["barrado_porao"] = true
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED
	)


func _iniciar_dialogo(linhas: PackedStringArray, ao_terminar: Callable) -> void:
	falas_atuais.clear()
	for l in linhas:
		falas_atuais.append(l)
	indice_fala = 0
	callback_pos_dialogo = ao_terminar
	em_dialogo = true
	caixa_dialogo.visible = true
	_exibir_fala()


func _exibir_fala() -> void:
	if indice_fala >= falas_atuais.size():
		_encerrar_dialogo()
		return

	_parar_vozes()
	var bruta := falas_atuais[indice_fala].strip_edges()
	if bruta.begins_with("Player:"):
		label_nome.text = nome_player
		label_nome.add_theme_color_override("font_color", Color("#8BE4FF"))
		label_texto.text = bruta.substr(7).strip_edges()
		_iniciar_bleeps(audio_voz_player, 1.08)
	else:
		label_nome.text = nome_npc
		label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
		label_texto.text = bruta.substr(4).strip_edges() if bruta.begins_with("NPC:") else bruta
		_iniciar_bleeps(audio_voz_npc, 0.94)

	label_continuar.text = "[E] Fechar" if indice_fala == falas_atuais.size() - 1 else "[E] Continuar"


func _unhandled_input(event: InputEvent) -> void:
	if not em_dialogo or get_tree().paused:
		return
	var apertou_e: bool = event.is_action_pressed("interact") or (
		event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E
	)
	if apertou_e:
		get_viewport().set_input_as_handled()
		indice_fala += 1
		if indice_fala < falas_atuais.size():
			_exibir_fala()
		else:
			_encerrar_dialogo()


func _encerrar_dialogo() -> void:
	_parar_vozes()
	em_dialogo = false
	caixa_dialogo.visible = false
	if callback_pos_dialogo.is_valid():
		callback_pos_dialogo.call()


func _process(delta: float) -> void:
	if tempo_voz_restante > 0.0:
		tempo_voz_restante -= delta
		timer_proximo_bleep -= delta
		if timer_proximo_bleep <= 0.0:
			if falante_atual_audio and falante_atual_audio.stream:
				falante_atual_audio.pitch_scale = pitch_base_atual + randf_range(-0.08, 0.08)
				falante_atual_audio.play()
			timer_proximo_bleep = intervalo_entre_bleeps
		if tempo_voz_restante <= 0.0:
			_parar_vozes()


func _iniciar_bleeps(audio: AudioStreamPlayer, pitch: float) -> void:
	if audio == null or audio.stream == null:
		return
	falante_atual_audio = audio
	pitch_base_atual = pitch
	tempo_voz_restante = duracao_fala_bleeps
	timer_proximo_bleep = intervalo_entre_bleeps
	audio.pitch_scale = pitch + randf_range(-0.08, 0.08)
	audio.play()


func _parar_vozes() -> void:
	tempo_voz_restante = 0.0
	falante_atual_audio = null
	if audio_voz_npc and audio_voz_npc.playing:
		audio_voz_npc.stop()
	if audio_voz_player and audio_voz_player.playing:
		audio_voz_player.stop()


func _criar_hud_dialogo() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 19
	add_child(canvas)

	caixa_dialogo = PanelContainer.new()
	caixa_dialogo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caixa_dialogo.offset_left = -380
	caixa_dialogo.offset_right = 380
	caixa_dialogo.offset_top = -195
	caixa_dialogo.offset_bottom = -45
	caixa_dialogo.visible = false

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.08, 0.11, 0.92)
	estilo.border_width_left = 2
	estilo.border_width_top = 2
	estilo.border_width_right = 2
	estilo.border_width_bottom = 2
	estilo.border_color = Color(0.45, 0.42, 0.65, 0.9)
	estilo.corner_radius_top_left = 10
	estilo.corner_radius_top_right = 10
	estilo.corner_radius_bottom_left = 10
	estilo.corner_radius_bottom_right = 10
	estilo.content_margin_left = 20
	estilo.content_margin_right = 20
	estilo.content_margin_top = 14
	estilo.content_margin_bottom = 14
	caixa_dialogo.add_theme_stylebox_override("panel", estilo)
	canvas.add_child(caixa_dialogo)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	caixa_dialogo.add_child(vbox)

	label_nome = Label.new()
	label_nome.add_theme_font_size_override("font_size", 19)
	vbox.add_child(label_nome)

	label_texto = Label.new()
	label_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_texto.custom_minimum_size = Vector2(700, 62)
	label_texto.add_theme_font_size_override("font_size", 18)
	label_texto.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(label_texto)

	label_continuar = Label.new()
	label_continuar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_continuar.add_theme_font_size_override("font_size", 14)
	label_continuar.add_theme_color_override("font_color", Color("#B8B4D0"))
	vbox.add_child(label_continuar)
