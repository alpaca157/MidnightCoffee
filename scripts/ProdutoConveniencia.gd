class_name ProdutoConveniencia
extends Area3D

@export_group("Dados do Produto")
@export var id_produto: String = "energetico"
@export var nome_produto: String = "Energético"
@export_multiline var descricao_produto: String = "Mantém você acordada durante a noite."
@export var preco: float = 6.50
@export var icone: Texture2D # Arraste a imagem .png do produto aqui

@export_group("Comportamento na Prateleira")
@export var estoque_ilimitado: bool = true # Se false, o modelo 3D some ao pegar
@export var malha_visual: Node3D # Opcional: arraste o MeshInstance3D do produto se estoque_ilimitado = false

var feedback_temporario: String = ""
var tempo_feedback: float = 0.0
var disponivel: bool = true


func _process(delta: float) -> void:
	if tempo_feedback > 0.0:
		tempo_feedback -= delta
		if tempo_feedback <= 0.0:
			feedback_temporario = ""


func obter_prompt() -> String:
	if not disponivel:
		return ""
	if feedback_temporario != "":
		return feedback_temporario
	return "[E] Pegar %s ($ %.2f)" % [nome_produto, preco]


func interagir() -> void:
	if not disponivel:
		return

	if not GameManager.tem_espaco_livre():
		_mostrar_feedback("Mochila cheia! (Máx. 4 itens)", 1.5)
		return

	var pegou := GameManager.adicionar_item(
		id_produto,
		nome_produto,
		descricao_produto,
		preco,
		false, # Entra como "Não pago" até passar no caixa
		icone
	)

	if pegou:
		_mostrar_feedback("Pegou %s (Pague no caixa)" % nome_produto, 1.5)
		if not estoque_ilimitado:
			disponivel = false
			if malha_visual:
				malha_visual.visible = false
			monitoring = false
			monitorable = false


func _mostrar_feedback(msg: String, duracao: float) -> void:
	feedback_temporario = msg
	tempo_feedback = duracao
