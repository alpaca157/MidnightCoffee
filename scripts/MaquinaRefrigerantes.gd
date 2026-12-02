class_name MaquinaRefrigerante
extends Area3D

@export_group("Configuração da Máquina")
@export var nome_refrigerante: String = "Coca-Cola"
@export var id_produto: String = "coca_cola"
@export var preco: float = 5.00
@export_multiline var descricao_inventario: String = "Lata de refrigerante gelada."
@export var texto_prompt: String = "[E] Comprar %s ($ %.2f)"

@export_group("Visual e Áudio (Opcional)")
@export var modelo_3d_lata: PackedScene
@export var icone_opcional: Texture2D
@export var som_compra: AudioStream

var audio_player: AudioStreamPlayer3D
var feedback_temporario: String = ""
var tempo_feedback: float = 0.0


func _ready() -> void:
	if som_compra:
		audio_player = AudioStreamPlayer3D.new()
		audio_player.stream = som_compra
		add_child(audio_player)


func _process(delta: float) -> void:
	if tempo_feedback > 0.0:
		tempo_feedback -= delta
		if tempo_feedback <= 0.0:
			feedback_temporario = ""


func obter_prompt() -> String:
	if feedback_temporario != "":
		return feedback_temporario

	if "%s" in texto_prompt and ("%.2f" in texto_prompt or "%f" in texto_prompt):
		return texto_prompt % [nome_refrigerante, preco]
	elif "%s" in texto_prompt:
		return texto_prompt % nome_refrigerante
	return texto_prompt


func interagir() -> void:
	if not GameManager.tem_espaco_livre():
		_mostrar_feedback("Mochila cheia! (Máx. 4 itens)", 1.8)
		return

	if GameManager.dinheiro < preco:
		_mostrar_feedback("Dinheiro insuficiente! Precisa de $ %.2f" % preco, 2.0)
		return

	var id_final := id_produto if id_produto != "" else nome_refrigerante.to_snake_case()

	var pegou := GameManager.adicionar_item(
		id_final,
		nome_refrigerante,
		descricao_inventario,
		preco,
		true,
		icone_opcional,
		modelo_3d_lata,
		"Comida/Bebida Normal",
		0.0
	)

	if pegou:
		GameManager.dinheiro -= preco
		GameManager.money = int(GameManager.dinheiro)
		GameManager.dinheiro_atualizado.emit(GameManager.dinheiro)

		if audio_player:
			audio_player.play()

		_mostrar_feedback("Comprou %s por $ %.2f!" % [nome_refrigerante, preco], 2.0)


func _mostrar_feedback(msg: String, duracao: float) -> void:
	feedback_temporario = msg
	tempo_feedback = duracao
