extends Node

signal estado_atualizado
signal turno_concluido
signal porta_fundos_desbloqueada

@export var meta_clientes_turno: int = 6

var turno_ativo: bool = false
var item_na_mao: String = ""
var pedido_atual: String = ""
var clientes_atendidos: int = 0
var turno_encerrado: bool = false
var porta_fundos_liberada: bool = false

var hud_layer: CanvasLayer
var label_instrucao: Label
var label_item_mao: Label
var som_pagamento: AudioStreamPlayer

const NOMES_ITENS := {
	"": "Mãos vazias",
	"agua": "Garrafa de Água",
	"refri": "Refrigerante",
	"prato": "Prato Vazio",
	"bolo": "Prato com Bolo",
	"salgado": "Prato com Salgado",
	"caneca": "Caneca Vazia",
	"cha_maca": "Chá de Maçã",
	"cha_laranja": "Chá de Laranja",
	"expresso": "Café Expresso",
	"expresso_alcoolico": "Expresso Alcoólico",
	"cafe_base": "Café (Falta Leite)",
	"capuccino": "Capuccino"
}


func _ready() -> void:
	_criar_hud_superior()


func _criar_hud_superior() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 7
	add_child(hud_layer)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vbox.offset_top = 18
	vbox.offset_bottom = 110
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(vbox)

	label_instrucao = Label.new()
	label_instrucao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_instrucao.add_theme_font_size_override("font_size", 24)
	label_instrucao.add_theme_color_override("font_color", Color("#FFF3D6"))
	label_instrucao.add_theme_color_override("font_shadow_color", Color.BLACK)
	label_instrucao.add_theme_constant_override("shadow_offset_x", 2)
	label_instrucao.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(label_instrucao)

	label_item_mao = Label.new()
	label_item_mao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_item_mao.add_theme_font_size_override("font_size", 18)
	label_item_mao.add_theme_color_override("font_color", Color("#DFB775"))
	label_item_mao.add_theme_color_override("font_shadow_color", Color.BLACK)
	label_item_mao.add_theme_constant_override("shadow_offset_x", 2)
	label_item_mao.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(label_item_mao)

	som_pagamento = AudioStreamPlayer.new()
	som_pagamento.bus = "SFX"
	add_child(som_pagamento)

	_atualizar_textos_hud()


func iniciar_turno() -> void:
	turno_ativo = true
	item_na_mao = ""
	pedido_atual = ""
	clientes_atendidos = 0
	turno_encerrado = false
	porta_fundos_liberada = false
	_atualizar_textos_hud()
	estado_atualizado.emit()


func resetar_turno() -> void:
	turno_ativo = false
	item_na_mao = ""
	pedido_atual = ""
	clientes_atendidos = 0
	turno_encerrado = false
	porta_fundos_liberada = false
	_atualizar_textos_hud()
	estado_atualizado.emit()


func configurar_som_pagamento(stream: AudioStream) -> void:
	if som_pagamento:
		som_pagamento.stream = stream


func definir_pedido(novo_pedido: String) -> void:
	pedido_atual = novo_pedido.strip_edges().to_lower()
	if pedido_atual == "cafe_expresso":
		pedido_atual = "expresso"
	_atualizar_textos_hud()
	estado_atualizado.emit()


func definir_item_mao(novo_item: String) -> void:
	item_na_mao = novo_item.strip_edges().to_lower()
	if item_na_mao == "cafe_expresso":
		item_na_mao = "expresso"
	_atualizar_textos_hud()
	estado_atualizado.emit()


func limpar_mao() -> void:
	definir_item_mao("")


func registrar_entrega_concluida() -> void:
	pedido_atual = ""
	clientes_atendidos += 1

	if som_pagamento and som_pagamento.stream:
		som_pagamento.play()

	if clientes_atendidos >= meta_clientes_turno and not turno_encerrado:
		turno_encerrado = true
		turno_ativo = false
		turno_concluido.emit()

	_atualizar_textos_hud()
	estado_atualizado.emit()


func entregar_pedido_no_balcao() -> String:
	if item_na_mao == "":
		return "sem_item"

	var item_entregue := item_na_mao
	limpar_mao()

	if pedido_atual == "":
		return "sem_pedido"

	if item_entregue == pedido_atual:
		registrar_entrega_concluida()
		return "correto"
	else:
		_atualizar_textos_hud()
		estado_atualizado.emit()
		return "errado"


func liberar_porta_fundos() -> void:
	porta_fundos_liberada = true
	turno_ativo = false
	_atualizar_textos_hud()
	porta_fundos_desbloqueada.emit()


func _atualizar_textos_hud() -> void:
	if label_item_mao:
		label_item_mao.text = "Na mão: " + NOMES_ITENS.get(item_na_mao, item_na_mao) if item_na_mao != "" else ""

	if label_instrucao == null:
		return

	# Só mostra o contador enquanto o turno da cafeteria estiver ativo
	if not turno_ativo or turno_encerrado:
		label_instrucao.text = ""
		return

	if pedido_atual == "":
		label_instrucao.text = "Clientes atendidos: %d / %d" % [clientes_atendidos, meta_clientes_turno]
		return

	label_instrucao.text = _obter_passo_atual()


func _obter_passo_atual() -> String:
	match pedido_atual:
		"agua":
			if item_na_mao == "agua":
				return "Passo 2/2: Entregue a Água para o cliente"
			return "Passo 1/2: Pegue a Água no freezer"

		"refri":
			if item_na_mao == "refri":
				return "Passo 2/2: Entregue o Refrigerante para o cliente"
			return "Passo 1/2: Pegue o Refrigerante no freezer"

		"bolo":
			if item_na_mao == "bolo":
				return "Passo 3/3: Entregue o Bolo para o cliente"
			elif item_na_mao == "prato":
				return "Passo 2/3: Pegue o Bolo na vitrine"
			return "Passo 1/3: Pegue um prato no balcão"

		"salgado":
			if item_na_mao == "salgado":
				return "Passo 3/3: Entregue o Salgado para o cliente"
			elif item_na_mao == "prato":
				return "Passo 2/3: Pegue o Salgado na vitrine"
			return "Passo 1/3: Pegue um prato no balcão"

		"cha_maca":
			if item_na_mao == "cha_maca":
				return "Passo 3/3: Entregue o Chá de Maçã para o cliente"
			elif item_na_mao == "caneca":
				return "Passo 2/3: Sirva o Chá de Maçã na máquina"
			return "Passo 1/3: Pegue uma caneca perto da máquina de café"

		"cha_laranja":
			if item_na_mao == "cha_laranja":
				return "Passo 3/3: Entregue o Chá de Laranja para o cliente"
			elif item_na_mao == "caneca":
				return "Passo 2/3: Sirva o Chá de Laranja na máquina"
			return "Passo 1/3: Pegue uma caneca perto da máquina de café"

		"expresso":
			if item_na_mao == "expresso":
				return "Passo 3/3: Entregue o Expresso para o cliente"
			elif item_na_mao == "caneca":
				return "Passo 2/3: Sirva o Expresso na máquina de café"
			return "Passo 1/3: Pegue uma caneca perto da máquina de café"

		"expresso_alcoolico":
			if item_na_mao == "expresso_alcoolico":
				return "Passo 4/4: Entregue o Expresso Alcoólico para o cliente"
			elif item_na_mao == "expresso":
				return "Passo 3/4: Pegue a Vodka no freezer para finalizar o Expresso Alcoólico"
			elif item_na_mao == "caneca":
				return "Passo 2/4: Sirva o Expresso na máquina de café"
			return "Passo 1/4: Pegue uma caneca perto da máquina de café"

		"capuccino":
			if item_na_mao == "capuccino":
				return "Passo 4/4: Entregue o Capuccino para o cliente"
			elif item_na_mao == "cafe_base":
				return "Passo 3/4: Pegue o Leite no freezer para finalizar o Capuccino"
			elif item_na_mao == "caneca":
				return "Passo 2/4: Sirva o café na saída de Capuccino"
			return "Passo 1/4: Pegue uma caneca perto da máquina de café"

	return ""
