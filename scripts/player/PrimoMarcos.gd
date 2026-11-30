class_name PrimoMarcos
extends Node3D

@export var nome_ponto_aparicao: String = "PontoMarcos" # Opcional: Marker3D onde ele aparece


func _ready() -> void:
	visible = false
	CafeteriaManager.turno_concluido.connect(_ao_terminar_ultimo_cliente)


func _ao_terminar_ultimo_cliente() -> void:
	var cena := get_tree().current_scene
	if cena and nome_ponto_aparicao != "":
		var ponto := cena.find_child(nome_ponto_aparicao, true, false) as Node3D
		if ponto:
			global_transform = ponto.global_transform

	visible = true
	iniciar_conversa_fim_turno()


func iniciar_conversa_fim_turno() -> void:
	# Futuramente entra o sistema de diálogo aqui.
	# Por enquanto, libera a porta dos fundos imediatamente:
	CafeteriaManager.liberar_porta_fundos()
