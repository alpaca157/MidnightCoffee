class_name EstacaoCafeteria
extends Area3D

enum TipoEstacao {
	PEGAR_ITEM,           # Freezer (água/refri), Pratos, Canecas
	TRANSFORMAR_IMEDIATO, # Vitrine Bolo/Salgado (prato -> bolo), Leite/Vodka no Freezer
	MAQUINA_TEMPO,        # Chás (3s), Expresso (3s), Café Capuccino (3s)
	BALCAO_ENTREGA,       # Entrega o pedido atual
	LIXEIRA               # Descarta o que está na mão se o jogador pegar algo errado
}

@export var tipo: TipoEstacao = TipoEstacao.PEGAR_ITEM
@export var texto_prompt: String = "[E] Interagir"
@export var item_necessario: String = ""
@export var item_gerado: String = ""
@export var tempo_preparo: float = 3.0
@export var modelo_3d_gerado: PackedScene ## Arraste aqui o modelo 3D (caneca, bolo, garrafa, etc.)
@export var som_caixa_registradora: AudioStream

@onready var som_maquina: AudioStreamPlayer3D = get_node_or_null("SomMaquina")

var preparando: bool = false
var tempo_restante: float = 0.0
var feedback_temporario: String = ""
var tempo_feedback: float = 0.0


func _ready() -> void:
	item_necessario = item_necessario.strip_edges().to_lower()
	item_gerado = item_gerado.strip_edges().to_lower()

	if tipo == TipoEstacao.BALCAO_ENTREGA and som_caixa_registradora:
		CafeteriaManager.configurar_som_pagamento(som_caixa_registradora)


func _process(delta: float) -> void:
	if tempo_feedback > 0.0:
		tempo_feedback -= delta
		if tempo_feedback <= 0.0:
			feedback_temporario = ""

	if preparando:
		tempo_restante -= delta
		if tempo_restante <= 0.0:
			preparando = false
			if som_maquina and som_maquina.playing:
				som_maquina.stop()
			_entregar_item_para_mao(item_gerado)
			_mostrar_feedback("Pronto! Pegou " + CafeteriaManager.NOMES_ITENS.get(item_gerado, item_gerado), 1.5)


func obter_prompt() -> String:
	if preparando:
		return "Preparando... %.1fs" % maxf(tempo_restante, 0.0)

	if feedback_temporario != "":
		return feedback_temporario

	var mao := CafeteriaManager.item_na_mao.strip_edges().to_lower()

	match tipo:
		TipoEstacao.PEGAR_ITEM:
			if mao == "":
				return texto_prompt
			return "Slot ocupado (" + CafeteriaManager.NOMES_ITENS.get(mao, mao) + ") - troque com 1-4"

		TipoEstacao.TRANSFORMAR_IMEDIATO:
			if mao == item_necessario:
				return texto_prompt
			elif item_necessario == "prato":
				return "Precisa segurar um prato vazio"
			elif item_necessario == "cafe_base":
				return "Precisa do café base antes"
			elif item_necessario == "expresso":
				return "Precisa do expresso antes"
			return texto_prompt

		TipoEstacao.MAQUINA_TEMPO:
			if mao == item_necessario:
				return texto_prompt
			return "Precisa segurar uma caneca vazia"

		TipoEstacao.BALCAO_ENTREGA:
			if mao != "" and CafeteriaManager.pedido_atual != "":
				return "[E] Entregar " + CafeteriaManager.NOMES_ITENS.get(mao, mao)
			return ""

		TipoEstacao.LIXEIRA:
			if mao != "":
				return "[E] Jogar fora " + CafeteriaManager.NOMES_ITENS.get(mao, mao)
			return ""

	return texto_prompt


func interagir() -> void:
	if preparando:
		return

	var mao := CafeteriaManager.item_na_mao.strip_edges().to_lower()

	match tipo:
		TipoEstacao.PEGAR_ITEM:
			if mao == "":
				_entregar_item_para_mao(item_gerado)
			else:
				_mostrar_feedback("Este slot já tem um item! Troque com 1-4.", 1.5)

		TipoEstacao.TRANSFORMAR_IMEDIATO:
			if mao == item_necessario:
				_entregar_item_para_mao(item_gerado)
			else:
				if item_necessario == "prato":
					_mostrar_feedback("Segure um prato vazio primeiro!", 1.5)
				elif item_necessario == "cafe_base":
					_mostrar_feedback("Sirva o café de capuccino na máquina primeiro!", 2.0)
				elif item_necessario == "expresso":
					_mostrar_feedback("Sirva um Café Expresso na máquina primeiro!", 2.0)

		TipoEstacao.MAQUINA_TEMPO:
			if mao == item_necessario:
				preparando = true
				tempo_restante = tempo_preparo
				if som_maquina and som_maquina.stream:
					som_maquina.play()
			else:
				_mostrar_feedback("Segure uma caneca vazia primeiro!", 1.5)

		TipoEstacao.BALCAO_ENTREGA:
			if mao != "" and CafeteriaManager.pedido_atual != "":
				var resultado := CafeteriaManager.entregar_pedido_no_balcao()
				if resultado == "correto":
					_mostrar_feedback("Pedido entregue! Cliente pagou!", 2.5)
				elif resultado == "errado":
					_mostrar_feedback("Pedido errado! O cliente recusou. Refaça!", 2.5)

		TipoEstacao.LIXEIRA:
			if mao != "":
				CafeteriaManager.limpar_mao()
				_mostrar_feedback("Item descartado.", 1.2)


func _entregar_item_para_mao(id_novo: String) -> void:
	if modelo_3d_gerado != null:
		CafeteriaManager.set_meta("modelo_3d_" + id_novo, modelo_3d_gerado)
	CafeteriaManager.definir_item_mao(id_novo)


func _mostrar_feedback(msg: String, duracao: float) -> void:
	feedback_temporario = msg
	tempo_feedback = duracao
