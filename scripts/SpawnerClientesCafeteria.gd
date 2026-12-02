class_name SpawnerClientesCafeteria
extends Marker3D

@export_group("Fila de Clientes")
@export var cenas_clientes: Array[PackedScene] = [] ## Arraste os 3 .tscn de clientes aqui
@export var repetir_fila_em_loop: bool = false
@export var intervalo_entre_clientes: float = 3.5

@export_group("Pontos de Navegação")
@export var ponto_balcao: Marker3D
@export var ponto_porta_saida: Marker3D

var indice_atual: int = 0
var cliente_ativo: ClienteCafeteria = null
var atendimento_iniciado: bool = false


func _ready() -> void:
	if ponto_porta_saida == null:
		ponto_porta_saida = self


func iniciar_atendimento() -> void:
	if atendimento_iniciado:
		return
	atendimento_iniciado = true
	await get_tree().create_timer(2.0).timeout
	_spawnar_proximo()


func _spawnar_proximo() -> void:
	if cenas_clientes.is_empty():
		return

	if ControladorDemo.etapa_atual != ControladorDemo.Etapa.ATENDER_CLIENTES:
		return

	if indice_atual >= cenas_clientes.size():
		if repetir_fila_em_loop:
			indice_atual = 0
		else:
			return

	var cena := cenas_clientes[indice_atual]
	indice_atual += 1

	if cena == null:
		return

	var instancia := cena.instantiate() as ClienteCafeteria
	if instancia == null:
		return

	get_parent().add_child(instancia)
	instancia.global_position = global_position
	instancia.rotation.y = rotation.y
	cliente_ativo = instancia

	instancia.cliente_foi_embora.connect(_ao_cliente_sair)
	instancia.iniciar_visita(ponto_balcao, ponto_porta_saida)


func _ao_cliente_sair(_cliente: ClienteCafeteria) -> void:
	cliente_ativo = null
	ControladorDemo.registrar_cliente_atendido()

	if ControladorDemo.etapa_atual == ControladorDemo.Etapa.ATENDER_CLIENTES:
		await get_tree().create_timer(intervalo_entre_clientes).timeout
		_spawnar_proximo()
