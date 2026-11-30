class_name AssentoCafeteria
extends Area3D

@export var texto_prompt: String = "[E] Sentar"
@export var altura_olhos_sentado: float = 1.05
@export var distancia_levantar: float = 0.75

var ocupado: bool = false


func obter_prompt() -> String:
	if ocupado:
		return ""
	return texto_prompt


func obter_posicao_sentar() -> Vector3:
	return global_position


func obter_direcao_olhar() -> Vector3:
	# A seta azul (-Z) do Marker3D/Area3D aponta para onde o player vai olhar ao sentar
	var frente := -global_transform.basis.z
	frente.y = 0.0
	return frente.normalized() if frente.length() > 0.01 else Vector3.FORWARD


func obter_posicao_levantar() -> Vector3:
	# Posiciona o player um pouco à frente/lado do assento para não ficar preso na mesa
	var ponto_saida := get_node_or_null("PontoLevantar")
	if ponto_saida and ponto_saida is Node3D:
		return ponto_saida.global_position
	return global_position + (obter_direcao_olhar() * distancia_levantar)
