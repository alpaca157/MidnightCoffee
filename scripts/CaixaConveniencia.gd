class_name CaixaConveniencia
extends Area3D

@export_group("Configuração do NPC Atendente")
@export var nome_atendente: String = "Atendente"
@export var nome_player: String = "Rita"
@export var som_bleep_npc: AudioStream ## Áudio curtinho (bleep) do atendente
@export var som_bleep_player: AudioStream ## Áudio curtinho (bleep) da Rita
@export var duracao_fala_bleeps: float = 3.5 ## Quantos segundos os bleeps tocam (3s a 4s)
@export var intervalo_entre_bleeps: float = 0.075 ## Velocidade da fala
@export var som_pagamento: AudioStream

@export_group("Diálogo de Compra (Alternado)")
## Escreva no formato "NPC: fala" ou "Player: fala". Use %.2f onde quiser mostrar o valor total.
@export var falas_compra: PackedStringArray = [
	"NPC: Boa noite! Vai levar só isso hoje?",
	"Player: Oi! Sim, por enquanto é só isso mesmo.",
	"NPC: Deu $ %.2f no total. Já passei tudo na sacola.",
	"Player: Perfeito, aqui está o dinheiro. Obrigada!"
]

@export_group("Falas Especiais")
@export_multiline var fala_sem_itens: String = "NPC: Se precisar de alguma coisa, é só pegar nas prateleiras!"
@export_multiline var fala_sem_dinheiro: String = "NPC: Ih, parece que está faltando dinheiro... Deu $ %.2f. Você pode devolver algo pela mochila [I]."
@export_multiline var fala_ja_pagou: String = "NPC: Tudo pago! Tenha uma boa noite."

var audio_pagamento: AudioStreamPlayer3D
var audio_voz_npc: AudioStreamPlayer
var audio_voz_player: AudioStreamPlayer

var caixa_dialogo: PanelContainer
var label_nome: Label
var label_texto: Label
var label_continuar: Label

var em_dialogo: bool = false
var falas_atuais: Array[String] = []
var indice_fala: int = 0
var cobrando_na_fala_final: bool = false
var ja_comprou_antes: bool = false

var tempo_voz_restante: float = 0.0
var timer_proximo_bleep: float = 0.0
var falante_atual_audio: AudioStreamPlayer = null
var pitch_base_atual: float = 1.0


func _ready() -> void:
	add_to_group("caixa_loja")

	if som_pagamento:
		audio_pagamento = AudioStreamPlayer3D.new()
		audio_pagamento.stream = som_pagamento
		add_child(audio_pagamento)

	if som_bleep_npc:
		audio_voz_npc = AudioStreamPlayer.new()
		audio_voz_npc.stream = som_bleep_npc
		add_child(audio_voz_npc)

	if som_bleep_player:
		audio_voz_player = AudioStreamPlayer.new()
		audio_voz_player.stream = som_bleep_player
		add_child(audio_voz_player)

	_criar_hud_dialogo()


func _process(delta: float) -> void:
	if tempo_voz_restante > 0.0:
		tempo_voz_restante -= delta
		timer_proximo_bleep -= delta

		if timer_proximo_bleep <= 0.0:
			_disparar_um_bleep()
			timer_proximo_bleep = intervalo_entre_bleeps

		if tempo_voz_restante <= 0.0:
			_parar_todas_vozes()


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


func obter_prompt() -> String:
	if em_dialogo:
		return ""

	var qtd_pendentes := GameManager.obter_itens_nao_pagos().size()
	if qtd_pendentes == 0:
		return "[E] Falar com %s" % nome_atendente

	var total := GameManager.calcular_total_nao_pago()
	return "[E] Passar no caixa (%d itens - $ %.2f)" % [qtd_pendentes, total]


func interagir() -> void:
	if em_dialogo:
		_avancar_fala()
		return

	var pendentes := GameManager.obter_itens_nao_pagos()
	var total := GameManager.calcular_total_nao_pago()

	falas_atuais.clear()
	indice_fala = 0
	cobrando_na_fala_final = false

	if pendentes.is_empty():
		var linha := fala_ja_pagou if ja_comprou_antes else fala_sem_itens
		falas_atuais.append(linha)
		_abrir_dialogo()
		return

	if GameManager.dinheiro < total:
		var msg_sem_grana := fala_sem_dinheiro
		if "%.2f" in msg_sem_grana or "%f" in msg_sem_grana:
			msg_sem_grana = msg_sem_grana % total
		falas_atuais.append(msg_sem_grana)
		_abrir_dialogo()
		return

	cobrando_na_fala_final = true
	for linha in falas_compra:
		if "%.2f" in linha or "%f" in linha:
			falas_atuais.append(linha % total)
		else:
			falas_atuais.append(linha)

	_abrir_dialogo()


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
		_iniciar_sequencia_bleeps(audio_voz_player, 1.08)
	elif linha_bruta.begins_with("NPC:"):
		label_nome.text = nome_atendente
		label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
		label_texto.text = linha_bruta.substr(4).strip_edges()
		_iniciar_sequencia_bleeps(audio_voz_npc, 0.94)
	else:
		label_nome.text = nome_atendente
		label_nome.add_theme_color_override("font_color", Color("#FFD57E"))
		label_texto.text = linha_bruta
		_iniciar_sequencia_bleeps(audio_voz_npc, 0.94)

	var ultima_fala := (indice_fala == falas_atuais.size() - 1)
	if ultima_fala and cobrando_na_fala_final:
		label_continuar.text = "[E] Pagar e concluir"
	elif ultima_fala:
		label_continuar.text = "[E] Fechar"
	else:
		label_continuar.text = "[E] Continuar"


func _iniciar_sequencia_bleeps(player_audio: AudioStreamPlayer, pitch_base: float) -> void:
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

	if cobrando_na_fala_final:
		var resultado := GameManager.tentar_pagar_compras()
		if resultado == "ok":
			ja_comprou_antes = true
			if audio_pagamento and audio_pagamento.stream:
				audio_pagamento.play()

	em_dialogo = false
	cobrando_na_fala_final = false
	caixa_dialogo.visible = false
