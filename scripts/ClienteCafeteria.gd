class_name ClienteCafeteria
extends CharacterBody3D

signal cliente_foi_embora(cliente: ClienteCafeteria)

enum Estado {
	INDO_PARA_BALCAO,
	AGUARDANDO_PEDIDO,
	INDO_EMBORA
}

@export_group("Identidade e Pedido")
@export var nome_npc: String = "Cliente"
@export var nome_player: String = "Rita"
## IDs aceitos pelo CafeteriaManager:
## "agua", "refri", "bolo", "salgado", "cha_maca", "cha_laranja",
## "expresso", "expresso_alcoolico", "capuccino"
@export var id_item_pedido: String = "expresso"
@export var nome_item_pedido: String = "Café Expresso"
@export var valor_pagamento: float = 12.00

@export_group("Movimento")
@export var velocidade_andar: float = 2.6
@export var distancia_parada: float = 0.35

@export_group("Áudio e Bleeps")
@export var som_bleep_npc: AudioStream
@export var som_bleep_player: AudioStream
@export var duracao_fala_bleeps: float = 3.2
@export var intervalo_entre_bleeps: float = 0.075
@export var som_moedas: AudioStream

@export_group("Diálogo do Pedido (Ao chegar)")
@export var falas_pedido: PackedStringArray = [
	"NPC: Boa noite! Eu queria um %s, por favor.",
	"Player: Pode deixar, já vou preparar!",
	"NPC: Valeu, fico aguardando aqui."
]

@export_group("Diálogo de Entrega (Quando o item está certo)")
@export var falas_entrega_certa: PackedStringArray = [
	"Player: Aqui está o seu %s!",
	"NPC: Perfeito, está ótimo! Aqui está o pagamento. Até mais!"
]

@export_group("Falas Especiais")
@export_multiline var fala_item_errado: String = "NPC: Hmm, não foi isso que eu pedi... Eu pedi um %s."

var estado_atual: Estado = Estado.INDO_PARA_BALCAO
var ponto_balcao: Node3D
var ponto_porta_saida: Node3D

var nav_agent: NavigationAgent3D
var anim_player: AnimationPlayer
var audio_voz_npc: AudioStreamPlayer
var audio_voz_player: AudioStreamPlayer
var audio_moedas: AudioStreamPlayer3D

var caixa_dialogo: PanelContainer
var label_nome: Label
var label_texto: Label
var label_continuar: Label

var em_dialogo: bool = false
var falas_atuais: Array[String] = []
var indice_fala: int = 0
var acao_pos_dialogo: String = ""

var tempo_voz_restante: float = 0.0
var timer_proximo_bleep: float = 0.0
var falante_atual_audio: AudioStreamPlayer = null
var pitch_base_atual: float = 1.0


func _ready() -> void:
	add_to_group("caixa_loja")
	# Normaliza o ID caso algum cliente na cena tenha sido configurado como "cafe_expresso"
	id_item_pedido = _normalizar_id(id_item_pedido)

	nav_agent = get_node_or_null("NavigationAgent3D")
	var anims := find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		anim_player = anims[0] as AnimationPlayer

	if som_bleep_npc:
		audio_voz_npc = AudioStreamPlayer.new()
		audio_voz_npc.stream = som_bleep_npc
		add_child(audio_voz_npc)

	if som_bleep_player:
		audio_voz_player = AudioStreamPlayer.new()
		audio_voz_player.stream = som_bleep_player
		add_child(audio_voz_player)

	if som_moedas:
		audio_moedas = AudioStreamPlayer3D.new()
		audio_moedas.stream = som_moedas
		add_child(audio_moedas)

	_criar_hud_dialogo()
	_tocar_animacao("Idle")


func _normalizar_id(id_bruto: String) -> String:
	var limpo := id_bruto.strip_edges().to_lower()
	if limpo == "cafe_expresso":
		return "expresso"
	return limpo


func iniciar_visita(destino_balcao: Node3D, destino_saida: Node3D) -> void:
	ponto_balcao = destino_balcao
	ponto_porta_saida = destino_saida
	estado_atual = Estado.INDO_PARA_BALCAO
	if nav_agent and ponto_balcao:
		nav_agent.target_position = ponto_balcao.global_position


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * delta

	match estado_atual:
		Estado.INDO_PARA_BALCAO:
			_mover_ate_destino(ponto_balcao, delta, func():
				estado_atual = Estado.AGUARDANDO_PEDIDO
				if ponto_balcao:
					rotation.y = ponto_balcao.rotation.y
				_tocar_animacao("Idle")
			)

		Estado.AGUARDANDO_PEDIDO:
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()

		Estado.INDO_EMBORA:
			_mover_ate_destino(ponto_porta_saida, delta, func():
				cliente_foi_embora.emit(self)
				queue_free()
			)


func _mover_ate_destino(alvo: Node3D, delta: float, ao_chegar: Callable) -> void:
	if alvo == null:
		return

	var dist := Vector2(global_position.x, global_position.z).distance_to(
		Vector2(alvo.global_position.x, alvo.global_position.z)
	)
	if dist <= distancia_parada:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		ao_chegar.call()
		return

	var proximo_ponto := alvo.global_position
	if nav_agent:
		nav_agent.target_position = alvo.global_position
		if not nav_agent.is_navigation_finished():
			proximo_ponto = nav_agent.get_next_path_position()

	var dir := (proximo_ponto - global_position)
	dir.y = 0.0
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * velocidade_andar
		velocity.z = dir.z * velocidade_andar
		var angulo_alvo := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, angulo_alvo, delta * 8.0)
		_tocar_animacao("Walk")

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
	if em_dialogo or estado_atual != Estado.AGUARDANDO_PEDIDO:
		return ""

	var id_mao := _obter_id_item_na_mao()
	if id_mao != "":
		var nome_mao: String = CafeteriaManager.NOMES_ITENS.get(id_mao, id_mao)
		return "[E] Entregar %s para %s" % [nome_mao, nome_npc]
	return "[E] Atender %s" % nome_npc


func interagir() -> void:
	if estado_atual != Estado.AGUARDANDO_PEDIDO:
		return

	if em_dialogo:
		_avancar_fala()
		return

	falas_atuais.clear()
	indice_fala = 0
	acao_pos_dialogo = ""

	var id_mao := _obter_id_item_na_mao()
	var id_esperado := _normalizar_id(id_item_pedido)

	if id_mao != "":
		if id_mao == id_esperado:
			acao_pos_dialogo = "entregar_e_sair"
			for linha in falas_entrega_certa:
				falas_atuais.append(_formatar_linha(linha))
		else:
			# Garante que o passo a passo do pedido certo fique visível na tela caso tenha errado
			CafeteriaManager.definir_pedido(id_esperado)
			falas_atuais.append(_formatar_linha(fala_item_errado))
		_abrir_dialogo()
		return

	# Ao anotar o pedido com as mãos vazias, ativa o passo a passo no topo da tela
	acao_pos_dialogo = "anotar_pedido"
	for linha in falas_pedido:
		falas_atuais.append(_formatar_linha(linha))
	_abrir_dialogo()


func _obter_id_item_na_mao() -> String:
	# Lê diretamente da mão da cafeteria (onde as máquinas e prateleiras colocam o item)
	var mao_cafe := _normalizar_id(CafeteriaManager.item_na_mao)
	if mao_cafe != "":
		return mao_cafe

	# Fallback caso o item tenha sido colocado apenas no inventário do GameManager
	var idx := GameManager.slot_selecionado
	if idx >= 0 and idx < GameManager.slots.size():
		var item = GameManager.slots[idx]
		if item is Dictionary:
			return _normalizar_id(str(item.get("id", "")))
	return ""


func _formatar_linha(texto: String) -> String:
	if "%s" in texto:
		return texto % nome_item_pedido
	return texto


func _process(delta: float) -> void:
	if tempo_voz_restante > 0.0:
		tempo_voz_restante -= delta
		timer_proximo_bleep -= delta
		if timer_proximo_bleep <= 0.0:
			_disparar_um_bleep()
			timer_proximo_bleep = intervalo_entre_bleeps
		if tempo_voz_restante <= 0.0:
			_parar_todas_vozes()


func _unhandled_input(event: InputEvent) -> void:
	if not em_dialogo or get_tree().paused:
		return

	var apertou_e: bool = event.is_action_pressed("interact") or (
		event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E
	)
	if apertou_e:
		get_viewport().set_input_as_handled()
		_avancar_fala()


func _abrir_dialogo() -> void:
	em_dialogo = true
	caixa_dialogo.visible = true
	_exibir_fala_atual()


func _exibir_fala_atual() -> void:
	if indice_fala >= falas_atuais.size():
		_finalizar_dialogo()
		return

	_parar_todas_vozes()
	var linha_bruta: String = falas_atuais[indice_fala].strip_edges()

	if linha_bruta.begins_with("Player:"):
		label_nome.text = nome_player
		label_nome.add_theme_color_override("font_color", Color("#8BE4FF"))
		label_texto.text = linha_bruta.substr(7).strip_edges()
		_iniciar_bleeps(audio_voz_player, 1.08)
	elif linha_bruta.begins_with("NPC:"):
		label_nome.text = nome_npc
		label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
		label_texto.text = linha_bruta.substr(4).strip_edges()
		_iniciar_bleeps(audio_voz_npc, 0.94)
	else:
		label_nome.text = nome_npc
		label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
		label_texto.text = linha_bruta
		_iniciar_bleeps(audio_voz_npc, 0.94)

	var ultima := (indice_fala == falas_atuais.size() - 1)
	if ultima and acao_pos_dialogo == "entregar_e_sair":
		label_continuar.text = "[E] Entregar pedido e receber ($ %.2f)" % valor_pagamento
	elif ultima:
		label_continuar.text = "[E] Fechar"
	else:
		label_continuar.text = "[E] Continuar"


func _iniciar_bleeps(player_audio: AudioStreamPlayer, pitch_base: float) -> void:
	if player_audio == null or player_audio.stream == null:
		return
	falante_atual_audio = player_audio
	pitch_base_atual = pitch_base
	tempo_voz_restante = duracao_fala_bleeps
	timer_proximo_bleep = intervalo_entre_bleeps
	_disparar_um_bleep()


func _disparar_um_bleep() -> void:
	if falante_atual_audio and falante_atual_audio.stream:
		falante_atual_audio.pitch_scale = pitch_base_atual + randf_range(-0.08, 0.08)
		falante_atual_audio.play()


func _parar_todas_vozes() -> void:
	tempo_voz_restante = 0.0
	falante_atual_audio = null
	if audio_voz_npc and audio_voz_npc.playing:
		audio_voz_npc.stop()
	if audio_voz_player and audio_voz_player.playing:
		audio_voz_player.stop()


func _avancar_fala() -> void:
	indice_fala += 1
	if indice_fala < falas_atuais.size():
		_exibir_fala_atual()
	else:
		_finalizar_dialogo()


func _finalizar_dialogo() -> void:
	_parar_todas_vozes()
	em_dialogo = false
	caixa_dialogo.visible = false

	if acao_pos_dialogo == "anotar_pedido":
		acao_pos_dialogo = ""
		# Exibe o passo a passo da receita na tela imediatamente
		CafeteriaManager.definir_pedido(_normalizar_id(id_item_pedido))

	elif acao_pos_dialogo == "entregar_e_sair":
		acao_pos_dialogo = ""
		# Limpa o item da mão e atualiza o progresso do turno no CafeteriaManager
		CafeteriaManager.limpar_mao()
		CafeteriaManager.registrar_entrega_concluida()

		# Remove do slot do GameManager também, se existir lá
		var idx := GameManager.slot_selecionado
		if idx >= 0 and idx < GameManager.slots.size() and GameManager.slots[idx] is Dictionary:
			GameManager.remover_item_indice(idx)

		GameManager.adicionar_gorjeta(valor_pagamento)
		if audio_moedas and audio_moedas.stream:
			audio_moedas.play()

		estado_atual = Estado.INDO_EMBORA


func _criar_hud_dialogo() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 18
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
	label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
	vbox.add_child(label_nome)

	label_texto = Label.new()
	label_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_texto.custom_minimum_size = Vector2(700, 62)
	label_texto.add_theme_font_size_override("font_size", 18)
	label_texto.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(label_texto)

	label_continuar = Label.new()
	label_continuar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_continuar.text = "[E] Continuar"
	label_continuar.add_theme_font_size_override("font_size", 14)
	label_continuar.add_theme_color_override("font_color", Color("#B8B4D0"))
	vbox.add_child(label_continuar)
