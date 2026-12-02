extends Node

signal etapa_alterada(nova_etapa: int)

enum Etapa {
	FALAR_MARCOS_INICIO = 0,
	ATENDER_CLIENTES = 1,
	MARCOS_VOLTOU = 2,
	IR_CASA_FUNDOS = 3,
	BARRADO_PORAO_BANHO = 4,
	DESCER_IR_PORAO = 5,
	DENTRO_PORAO_PORTAL = 6
}

var etapa_atual: Etapa = Etapa.FALAR_MARCOS_INICIO
var clientes_atendidos: int = 0
var meta_clientes: int = 3


func avancar_para(nova_etapa: Etapa) -> void:
	etapa_atual = nova_etapa
	etapa_alterada.emit(etapa_atual)


func registrar_cliente_atendido() -> void:
	if etapa_atual != Etapa.ATENDER_CLIENTES:
		return
	clientes_atendidos += 1
	if clientes_atendidos >= meta_clientes:
		avancar_para(Etapa.MARCOS_VOLTOU)


func reiniciar_demo() -> void:
	etapa_atual = Etapa.FALAR_MARCOS_INICIO
	clientes_atendidos = 0
