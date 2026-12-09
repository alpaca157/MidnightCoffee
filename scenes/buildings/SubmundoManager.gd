class_name SubmundoManager
extends Node3D

@export_group("Marcadores de Teleporte")
@export var ponto_chegada_portal: Marker3D
@export var ponto_area_profunda: Marker3D
@export var ponto_retorno_amelia: Marker3D

@export_group("Bússola HUD e Ordem dos Alvos")
@export var hud_bussola_3d: CanvasLayer ## Arraste o nó HudBussola3D aqui
## Arraste na ordem exata: 0 = PainelFio, 1 = BauTerceiroItem, 2 = AreaCalice, 3 = AreaEspelho
@export var fila_alvos_bussola: Array[Node3D] = []

@export_group("Personagens e Portas")
@export var amelia_normal: Node3D
@export var falsa_amelia: Node3D
@export var porta_bloqueada_fios: Node3D ## Nó PortaBloqueada que some ao resolver os fios

@export_group("Áudio e Bleeps da Amélia")
@export var som_ambiente_submundo: AudioStream ## Arraste a música/som de fundo do Submundo aqui
@export var volume_ambiente_db: float = -8.0
@export var som_bleep_amelia: AudioStream ## Som curto (bleep) da voz da Tia Amélia
@export var som_bleep_falsa_amelia: AudioStream ## Som de voz da Falsa Amélia (opcional; se vazio, usa o da Amélia mais grave)
@export var intervalo_bleep: float = 0.065 ## Tempo entre cada bleep durante a fala

@export_group("Itens e Modelos 3D")
@export var modelo_3d_bussola: PackedScene ## Arraste o .glb/.tscn da bússola para aparecer na mão
@export var icone_bussola: Texture2D
@export var codigo_bau: String = "6724"

@export_group("Falas da Amélia e Escolha Final")
@export var fala_amelia_bussola: String = "Tia Amélia: 'Rita, tome esta bússola! A ponta vermelha vai te guiar na ordem certa. Guarde o código do baú: 6724.'"
@export var pergunta_final: String = "A Falsa Amélia estende as garras exigindo as relíquias. O que você faz?"
@export var chat_bom_texto: String = "Usar as relíquias para quebrar o disfarce e banir a criatura."
@export var chat_ruim_texto: String = "Entregar as relíquias e aceitar o pacto para escapar sozinha."

@export_group("Telas Finais")
@export var titulo_final_bom: String = "FINAL BOM - LIBERTAÇÃO"
@export_multiline var texto_final_bom: String = "Você quebrou a ilusão da Falsa Amélia, libertou sua verdadeira tia e fechou o portal do Submundo."
@export var titulo_final_ruim: String = "FINAL RUIM - CONDENAÇÃO"
@export_multiline var texto_final_ruim: String = "Você entregou as relíquias à criatura. O portal se fechou atrás de você, deixando a verdadeira Amélia presa para sempre."
@export var cena_menu_principal: String = "res://scenes/ui/main_menu.tscn"

var bussola_ativa: bool = false
var puzzle_fios_resolvido: bool = false
var indice_alvo_atual: int = 0
var itens_coletados: Array[String] = []
var total_itens: int = 3
var falsa_amelia_ativa: bool = false
var escolha_aberta: bool = false

var audio_ambiente: AudioStreamPlayer
var audio_bleep: AudioStreamPlayer
var label_objetivo: Label
var painel_pensamento: PanelContainer
var label_pensamento: Label
var tween_pensamento: Tween
var id_fala_atual: int = 0


func _ready() -> void:
	GameManager.current_phase = GameManager.Phase.SUBMUNDO
	GameManager.progression_flags["no_submundo"] = true

	_iniciar_audio_ambiente()

	audio_bleep = AudioStreamPlayer.new()
	audio_bleep.bus = "Master"
	add_child(audio_bleep)

	if amelia_normal == null:
		amelia_normal = find_child("ameliaNormal", true, false) as Node3D
	if falsa_amelia == null:
		falsa_amelia = find_child("FalsaAmelia", true, false) as Node3D
	if porta_bloqueada_fios == null:
		porta_bloqueada_fios = find_child("PortaBloqueada", true, false) as Node3D

	if amelia_normal:
		amelia_normal.visible = true
		amelia_normal.process_mode = Node.PROCESS_MODE_INHERIT
	if falsa_amelia:
		falsa_amelia.visible = false
		falsa_amelia.process_mode = Node.PROCESS_MODE_DISABLED
	if porta_bloqueada_fios:
		porta_bloqueada_fios.visible = true
	if hud_bussola_3d:
		hud_bussola_3d.visible = false

	_criar_hud_submundo()

	var carregando_save := GameManager.has_pending_submundo
	var pos_salva := GameManager.pending_player_position
	var rot_salva := GameManager.pending_player_rotation_y
	var dados_sub := GameManager.pending_submundo_data.duplicate(true)

	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")
	if player:
		if carregando_save:
			player.global_position = pos_salva
			player.rotation.y = rot_salva
		elif ponto_chegada_portal:
			player.global_position = ponto_chegada_portal.global_position
			player.rotation.y = ponto_chegada_portal.global_rotation.y
		if player.has_method("entrar_modo_a_pe"):
			player.entrar_modo_a_pe()

	if carregando_save and not dados_sub.is_empty():
		importar_estado_save(dados_sub)
		GameManager.has_pending_submundo = false
		GameManager.pending_submundo_data.clear()
	else:
		mostrar_pensamento("Tia Amélia?! Que lugar é esse... preciso falar com ela.", 4.5)


func exportar_estado_save() -> Dictionary:
	return {
		"bussola_ativa": bussola_ativa,
		"puzzle_fios_resolvido": puzzle_fios_resolvido,
		"indice_alvo_atual": indice_alvo_atual,
		"itens_coletados": itens_coletados.duplicate(),
		"falsa_amelia_ativa": falsa_amelia_ativa
	}


func importar_estado_save(dados: Dictionary) -> void:
	bussola_ativa = bool(dados.get("bussola_ativa", false))
	puzzle_fios_resolvido = bool(dados.get("puzzle_fios_resolvido", false))
	indice_alvo_atual = int(dados.get("indice_alvo_atual", 0))
	falsa_amelia_ativa = bool(dados.get("falsa_amelia_ativa", false))

	itens_coletados.clear()
	for it in dados.get("itens_coletados", []):
		itens_coletados.append(str(it))

	if puzzle_fios_resolvido and porta_bloqueada_fios and is_instance_valid(porta_bloqueada_fios):
		porta_bloqueada_fios.visible = false
		porta_bloqueada_fios.process_mode = Node.PROCESS_MODE_DISABLED

	for id_salvo in itens_coletados:
		_marcar_item_salvo_como_coletado(id_salvo)

	if falsa_amelia_ativa or itens_coletados.size() >= total_itens:
		_transformar_em_falsa_amelia()
		if hud_bussola_3d:
			hud_bussola_3d.visible = false
		label_objetivo.text = "Relíquias: 3 / 3 — Volte até a Amélia!"
	else:
		if hud_bussola_3d:
			hud_bussola_3d.visible = bussola_ativa
		if itens_coletados.size() > 0:
			label_objetivo.text = "Relíquias: %d / %d (Código do baú: %s)" % [itens_coletados.size(), total_itens, codigo_bau]
		elif bussola_ativa:
			label_objetivo.text = "Siga a ponta vermelha da bússola (Código do baú: %s)" % codigo_bau


func _marcar_item_salvo_como_coletado(id_salvo: String) -> void:
	for no in find_children("*", "Area3D", true, false):
		if "id_item" in no:
			var id_no := str(no.id_item)
			if id_no != "" and (id_salvo == id_no or id_salvo.begins_with(id_no + "_")):
				if "_aberto" in no:
					no._aberto = true
				else:
					var pai := no.get_parent()
					if pai is Node3D and pai != self and pai.get_child_count() <= 2:
						pai.visible = false
					no.queue_free()


func _iniciar_audio_ambiente() -> void:
	if som_ambiente_submundo == null:
		return
	audio_ambiente = AudioStreamPlayer.new()
	audio_ambiente.stream = som_ambiente_submundo
	audio_ambiente.volume_db = volume_ambiente_db
	audio_ambiente.bus = "Master"
	add_child(audio_ambiente)
	audio_ambiente.finished.connect(func():
		if is_instance_valid(audio_ambiente):
			audio_ambiente.play()
	)
	audio_ambiente.play()


func obter_alvo_atual_bussola() -> Node3D:
	if not bussola_ativa:
		return null
	while indice_alvo_atual < fila_alvos_bussola.size():
		var alvo := fila_alvos_bussola[indice_alvo_atual]
		if is_instance_valid(alvo):
			return alvo
		indice_alvo_atual += 1
	return null


func _avancar_alvo_bussola(alvo_concluido: Node3D) -> void:
	if indice_alvo_atual < fila_alvos_bussola.size() and fila_alvos_bussola[indice_alvo_atual] == alvo_concluido:
		indice_alvo_atual += 1


func _colocar_no_slot_mao(id_item: String, nome_exibicao: String, icone_item: Texture2D, modelo_3d: PackedScene) -> bool:
	var dados_slot := {
		"id": id_item,
		"nome": nome_exibicao,
		"icone": icone_item,
		"modelo_3d": modelo_3d,
		"tipo_efeito": "NaoConsumivel",
		"nao_consumivel": true,
		"pago": true,
		"quantidade": 1
	}

	if "slots" in GameManager:
		for i in range(GameManager.slots.size()):
			if GameManager.slots[i].is_empty():
				GameManager.slots[i] = dados_slot
				GameManager.slot_selecionado = i
				GameManager.inventario_atualizado.emit()
				return true
		return false

	return false


func interagir_com_amelia() -> void:
	if falsa_amelia_ativa or itens_coletados.size() >= total_itens:
		if not falsa_amelia_ativa:
			_transformar_em_falsa_amelia()
		abrir_escolha_finais()
		return

	if not bussola_ativa:
		_colocar_no_slot_mao("bussola_amelia", "Bússola da Amélia", icone_bussola, modelo_3d_bussola)

		bussola_ativa = true
		if hud_bussola_3d:
			hud_bussola_3d.visible = true

		label_objetivo.text = "Siga a ponta vermelha da bússola (Código do baú: %s)" % codigo_bau
		falar_com_bleep(fala_amelia_bussola, 5.5, false)
	else:
		falar_com_bleep("Tia Amélia: 'Código do baú: %s. A ponta vermelha mostra cada passo na ordem.'" % codigo_bau, 4.0, false)


func concluir_puzzle_fios(no_painel: Node3D = null) -> void:
	puzzle_fios_resolvido = true
	if porta_bloqueada_fios and is_instance_valid(porta_bloqueada_fios):
		porta_bloqueada_fios.visible = false
		porta_bloqueada_fios.process_mode = Node.PROCESS_MODE_DISABLED
	if no_painel:
		_avancar_alvo_bussola(no_painel)
	elif indice_alvo_atual == 0:
		indice_alvo_atual = 1
	mostrar_pensamento("A energia voltou e a passagem bloqueada abriu! A bússola mudou de direção.", 4.5)


func registrar_item_coletado(id_item: String, no_origem: Node3D = null) -> void:
	var chave_unica := id_item
	if itens_coletados.has(chave_unica):
		chave_unica = "%s_%d" % [id_item, itens_coletados.size() + 1]

	var nome_bonito := id_item.capitalize()
	if id_item == "calice_submundo":
		nome_bonito = "Cálice Ritual"
	elif id_item == "espelho_submundo":
		nome_bonito = "Espelho Sombrio"
	elif id_item == "voodoo_submundo":
		nome_bonito = "Boneco Voodoo"

	coletar_reliquia(chave_unica, nome_bonito, null, no_origem, true)


func coletar_reliquia(id_item: String, nome_exibicao: String, icone_item: Texture2D = null, no_origem: Node3D = null, ja_no_slot: bool = false, modelo_3d: PackedScene = null) -> bool:
	var chave_unica := id_item
	if itens_coletados.has(chave_unica):
		chave_unica = "%s_%d" % [id_item, itens_coletados.size() + 1]

	if not ja_no_slot:
		if not _colocar_no_slot_mao(chave_unica, nome_exibicao, icone_item, modelo_3d):
			mostrar_pensamento("Meu inventário está cheio! Preciso liberar espaço.", 3.0)
			return false

	itens_coletados.append(chave_unica)
	if no_origem:
		_avancar_alvo_bussola(no_origem)
	else:
		indice_alvo_atual += 1

	var qtd := itens_coletados.size()
	if qtd < total_itens:
		label_objetivo.text = "Relíquias: %d / %d (Código do baú: %s)" % [qtd, total_itens, codigo_bau]
		mostrar_pensamento("Peguei: %s (%d/%d). A ponta vermelha agora aponta para o próximo objetivo!" % [nome_exibicao, qtd, total_itens], 4.2)
	else:
		_transformar_em_falsa_amelia()
		if hud_bussola_3d:
			hud_bussola_3d.visible = false
		label_objetivo.text = "Relíquias: 3 / 3 — Volte até a Amélia!"
		mostrar_pensamento("Peguei todos os 3 itens! Ouvi um grito vindo da sala da tia Amélia... preciso voltar!", 5.0)

	return true


func _transformar_em_falsa_amelia() -> void:
	falsa_amelia_ativa = true
	if amelia_normal == null:
		amelia_normal = find_child("ameliaNormal", true, false) as Node3D
	if falsa_amelia == null:
		falsa_amelia = find_child("FalsaAmelia", true, false) as Node3D

	if amelia_normal:
		amelia_normal.visible = false
		amelia_normal.process_mode = Node.PROCESS_MODE_DISABLED
	if falsa_amelia:
		falsa_amelia.visible = true
		falsa_amelia.process_mode = Node.PROCESS_MODE_INHERIT


func teleportar_player(player: Node3D, destino: Marker3D) -> void:
	if destino == null or player == null:
		return
	if not bussola_ativa:
		mostrar_pensamento("Melhor falar com a tia Amélia antes de atravessar essa porta.", 3.5)
		return

	if itens_coletados.size() >= total_itens and not falsa_amelia_ativa:
		_transformar_em_falsa_amelia()

	var canvas := CanvasLayer.new()
	canvas.layer = 55
	add_child(canvas)

	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	canvas.add_child(fade)

	var t_in := create_tween()
	t_in.tween_property(fade, "color:a", 1.0, 0.35)
	await t_in.finished

	if "velocity" in player:
		player.velocity = Vector3.ZERO
	player.global_position = destino.global_position
	player.global_rotation = Vector3(0.0, destino.global_rotation.y, 0.0)

	await get_tree().create_timer(0.15).timeout

	var t_out := create_tween()
	t_out.tween_property(fade, "color:a", 0.0, 0.35)
	await t_out.finished
	canvas.queue_free()


func abrir_escolha_finais() -> void:
	if escolha_aberta:
		return
	escolha_aberta = true
	id_fala_atual += 1
	painel_pensamento.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var canvas := CanvasLayer.new()
	canvas.layer = 70
	add_child(canvas)

	var painel_pergunta := PanelContainer.new()
	painel_pergunta.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	painel_pergunta.offset_left = -380
	painel_pergunta.offset_right = 380
	painel_pergunta.offset_top = -235
	painel_pergunta.offset_bottom = -165
	painel_pergunta.add_theme_stylebox_override("panel", _criar_estilo_chat(Color(0.06, 0.06, 0.09, 0.92), Color(0.55, 0.55, 0.65, 0.6)))
	canvas.add_child(painel_pergunta)

	var lbl_pergunta := Label.new()
	lbl_pergunta.text = ""
	lbl_pergunta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_pergunta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_pergunta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_pergunta.add_theme_font_size_override("font_size", 18)
	painel_pergunta.add_child(lbl_pergunta)

	var hbox_chats := HBoxContainer.new()
	hbox_chats.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hbox_chats.offset_left = -420
	hbox_chats.offset_right = 420
	hbox_chats.offset_top = -150
	hbox_chats.offset_bottom = -35
	hbox_chats.add_theme_constant_override("separation", 24)
	canvas.add_child(hbox_chats)

	var chat_1 := _criar_card_chat(chat_bom_texto, Color(0.18, 0.55, 0.75, 0.9), func():
		id_fala_atual += 1
		canvas.queue_free()
		_remover_itens_submundo()
		disparar_final(true)
	)
	hbox_chats.add_child(chat_1)

	var chat_2 := _criar_card_chat(chat_ruim_texto, Color(0.72, 0.18, 0.22, 0.9), func():
		id_fala_atual += 1
		canvas.queue_free()
		_remover_itens_submundo()
		disparar_final(false)
	)
	hbox_chats.add_child(chat_2)

	_digitar_com_bleep(lbl_pergunta, pergunta_final, true)


func _remover_itens_submundo() -> void:
	if "slots" in GameManager:
		for i in range(GameManager.slots.size()):
			var slot: Dictionary = GameManager.slots[i]
			if not slot.is_empty():
				var id_s := str(slot.get("id", ""))
				if bool(slot.get("nao_consumivel", false)) or id_s.contains("submundo") or id_s == "bussola_amelia":
					GameManager.slots[i] = {}
		GameManager.inventario_atualizado.emit()


func _criar_card_chat(texto_opcao: String, cor_borda: Color, ao_clicar: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _criar_estilo_chat(Color(0.05, 0.05, 0.08, 0.94), cor_borda))

	var btn := Button.new()
	btn.text = texto_opcao
	btn.flat = true
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color("#F0F4FF"))
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	btn.pressed.connect(ao_clicar)
	card.add_child(btn)
	return card


func _criar_estilo_chat(cor_fundo: Color, cor_borda: Color) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 16
	estilo.content_margin_right = 16
	estilo.content_margin_top = 12
	estilo.content_margin_bottom = 12
	return estilo


func disparar_final(final_bom: bool) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var canvas := CanvasLayer.new()
	canvas.layer = 80
	add_child(canvas)

	var fundo := ColorRect.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.color = Color(0, 0, 0, 0)
	canvas.add_child(fundo)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -330
	vbox.offset_right = 330
	vbox.offset_top = -140
	vbox.offset_bottom = 140
	vbox.add_theme_constant_override("separation", 20)
	vbox.modulate.a = 0.0
	canvas.add_child(vbox)

	var lbl_titulo := Label.new()
	lbl_titulo.text = titulo_final_bom if final_bom else titulo_final_ruim
	lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_titulo.add_theme_font_size_override("font_size", 32)
	lbl_titulo.add_theme_color_override("font_color", Color("#8BE9FD") if final_bom else Color("#FF5555"))
	vbox.add_child(lbl_titulo)

	var lbl_desc := Label.new()
	lbl_desc.text = texto_final_bom if final_bom else texto_final_ruim
	lbl_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_desc.add_theme_font_size_override("font_size", 19)
	vbox.add_child(lbl_desc)

	var btn_menu := Button.new()
	btn_menu.text = "Voltar ao Menu Principal"
	btn_menu.custom_minimum_size = Vector2(240, 44)
	btn_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_menu.pressed.connect(func():
		GameManager.return_to_main_menu()
	)
	vbox.add_child(btn_menu)

	var tw := create_tween()
	tw.tween_property(fundo, "color:a", 1.0, 1.0)
	tw.tween_property(vbox, "modulate:a", 1.0, 0.8)


func falar_com_bleep(texto: String, duracao_apos_digitar: float = 4.0, eh_falsa_amelia: bool = false) -> void:
	if is_instance_valid(tween_pensamento):
		tween_pensamento.kill()

	id_fala_atual += 1
	var meu_id := id_fala_atual

	label_pensamento.text = ""
	painel_pensamento.visible = true
	painel_pensamento.modulate.a = 1.0

	await _digitar_com_bleep(label_pensamento, texto, eh_falsa_amelia)

	if meu_id != id_fala_atual:
		return

	tween_pensamento = create_tween()
	tween_pensamento.tween_interval(duracao_apos_digitar)
	tween_pensamento.tween_property(painel_pensamento, "modulate:a", 0.0, 0.4)
	tween_pensamento.tween_callback(func():
		if meu_id == id_fala_atual:
			painel_pensamento.visible = false
	)


func _digitar_com_bleep(alvo_label: Label, texto: String, eh_falsa_amelia: bool) -> void:
	var meu_id := id_fala_atual
	var acumulador := 0.0
	var stream_escolhido := som_bleep_falsa_amelia if (eh_falsa_amelia and som_bleep_falsa_amelia != null) else som_bleep_amelia

	for i in range(texto.length()):
		if meu_id != id_fala_atual or not is_instance_valid(alvo_label):
			return

		var caractere := texto[i]
		alvo_label.text += caractere

		if stream_escolhido != null and audio_bleep != null and caractere != " " and acumulador <= 0.0:
			audio_bleep.stream = stream_escolhido
			if eh_falsa_amelia and som_bleep_falsa_amelia == null:
				audio_bleep.pitch_scale = randf_range(0.55, 0.68)
			else:
				audio_bleep.pitch_scale = randf_range(0.95, 1.08)
			audio_bleep.play()
			acumulador = intervalo_bleep

		await get_tree().create_timer(0.028).timeout
		acumulador -= 0.028


func mostrar_pensamento(texto: String, duracao: float = 4.0) -> void:
	if is_instance_valid(tween_pensamento):
		tween_pensamento.kill()
	id_fala_atual += 1
	label_pensamento.text = texto
	painel_pensamento.visible = true
	painel_pensamento.modulate.a = 0.0
	tween_pensamento = create_tween()
	tween_pensamento.tween_property(painel_pensamento, "modulate:a", 1.0, 0.25)
	tween_pensamento.tween_interval(duracao)
	tween_pensamento.tween_property(painel_pensamento, "modulate:a", 0.0, 0.4)
	tween_pensamento.tween_callback(func(): painel_pensamento.visible = false)


func _criar_hud_submundo() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 16
	add_child(canvas)

	var painel_hud := PanelContainer.new()
	painel_hud.position = Vector2(20, 20)
	painel_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(painel_hud)

	label_objetivo = Label.new()
	label_objetivo.text = "Objetivo: Fale com a Tia Amélia"
	label_objetivo.add_theme_font_size_override("font_size", 17)
	painel_hud.add_child(label_objetivo)

	painel_pensamento = PanelContainer.new()
	painel_pensamento.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	painel_pensamento.offset_left = -360
	painel_pensamento.offset_right = 360
	painel_pensamento.offset_top = -155
	painel_pensamento.offset_bottom = -95
	painel_pensamento.visible = false
	painel_pensamento.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(painel_pensamento)

	label_pensamento = Label.new()
	label_pensamento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_pensamento.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_pensamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_pensamento.add_theme_font_size_override("font_size", 18)
	painel_pensamento.add_child(label_pensamento)
