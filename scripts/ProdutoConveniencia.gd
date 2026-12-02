class_name ProdutoConveniencia
extends Area3D

@export_group("Configuração do Produto")
@export var nome_produto: String = "Produto":
	set(valor):
		nome_produto = valor
		if id_produto == "" or id_produto == "produto":
			id_produto = valor.to_snake_case()

@export var id_produto: String = "produto"
@export var preco: float = 5.00
@export_multiline var descricao_inventario: String = "Descrição que aparece na mochila."
@export var texto_pegar: String = "[E] Pegar %s ($ %.2f)"

@export_group("Consumo e Efeitos")
@export_enum("Comida/Bebida Normal", "Energetico (Velocidade)", "Cerveja (Tontura)") var tipo_efeito: String = "Comida/Bebida Normal"
@export var duracao_efeito: float = 10.0

@export_group("Visual do Inventário")
@export var modelo_3d: PackedScene ## Usado apenas no inventário (não spawna na prateleira)
@export var icone_opcional: Texture2D

@export_group("Comportamento na Prateleira")
@export var estoque_ilimitado: bool = true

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

	if "%s" in texto_pegar and ("%.2f" in texto_pegar or "%f" in texto_pegar):
		return texto_pegar % [nome_produto, preco]
	elif "%s" in texto_pegar:
		return texto_pegar % nome_produto
	return texto_pegar


func interagir() -> void:
	if not disponivel:
		return

	if not GameManager.tem_espaco_livre():
		_mostrar_feedback("Mochila cheia! (Máx. 4 itens)", 1.5)
		return

	var id_final := id_produto if id_produto != "" else nome_produto.to_snake_case()
	var pegou := GameManager.adicionar_item(
		id_final,
		nome_produto,
		descricao_inventario,
		preco,
		false,
		icone_opcional,
		modelo_3d,
		tipo_efeito,
		duracao_efeito
	)

	if pegou:
		_mostrar_feedback("Pegou %s (Pague no caixa)" % nome_produto, 1.5)
		if not estoque_ilimitado:
			disponivel = false
			monitoring = false
			monitorable = false


func _mostrar_feedback(msg: String, duracao: float) -> void:
	feedback_temporario = msg
	tempo_feedback = duracao
