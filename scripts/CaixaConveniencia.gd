class_name CaixaConveniencia
extends Area3D

@export var som_pagamento: AudioStream # Opcional: som de caixa registradora

var audio_player: AudioStreamPlayer3D
var feedback_temporario: String = ""
var tempo_feedback: float = 0.0


func _ready() -> void:
	if som_pagamento:
		audio_player = AudioStreamPlayer3D.new()
		audio_player.stream = som_pagamento
		add_child(audio_player)


func _process(delta: float) -> void:
	if tempo_feedback > 0.0:
		tempo_feedback -= delta
		if tempo_feedback <= 0.0:
			feedback_temporario = ""


func obter_prompt() -> String:
	if feedback_temporario != "":
		return feedback_temporario

	var qtd_pendentes := GameManager.obter_itens_nao_pagos().size()
	if qtd_pendentes == 0:
		return "Caixa Registradora (Nenhum item para pagar)"

	var total := GameManager.calcular_total_nao_pago()
	return "[E] Pagar compras (%d itens - Total: $ %.2f)" % [qtd_pendentes, total]


func interagir() -> void:
	var resultado := GameManager.tentar_pagar_compras()

	match resultado:
		"ok":
			if audio_player:
				audio_player.play()
			_mostrar_feedback("Compra paga com sucesso!", 2.0)
		"sem_dinheiro":
			var total := GameManager.calcular_total_nao_pago()
			_mostrar_feedback("Dinheiro insuficiente! Precisa de $ %.2f (Abra 'I' para devolver)" % total, 2.8)
		"sem_itens":
			_mostrar_feedback("Você não está levando itens não pagos.", 1.5)


func _mostrar_feedback(msg: String, duracao: float) -> void:
	feedback_temporario = msg
	tempo_feedback = duracao
