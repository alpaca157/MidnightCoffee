class_name PainelFiosSubmundo
extends Area3D

@export var gerenciador: SubmundoManager
var resolvido: bool = false
var janela_ativa: CanvasLayer


func _ready() -> void:
	monitoring = false
	monitorable = true


func obter_prompt() -> String:
	return "Painel energizado" if resolvido else "[E] Consertar painel de fios"


func interagir() -> void:
	if resolvido or is_instance_valid(janela_ativa):
		return
	if gerenciador == null:
		gerenciador = get_tree().current_scene as SubmundoManager
	_abrir_minigame()


func _abrir_minigame() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	janela_ativa = CanvasLayer.new()
	janela_ativa.layer = 65
	add_child(janela_ativa)

	var fundo := PanelContainer.new()
	fundo.set_anchors_preset(Control.PRESET_CENTER)
	fundo.offset_left = -220
	fundo.offset_right = 220
	fundo.offset_top = -180
	fundo.offset_bottom = 180
	janela_ativa.add_child(fundo)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	fundo.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "Ligue cada fio na cor correspondente"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(titulo)

	var cores := [
		{"nome": "Vermelho", "cor": Color("#E04F4F")},
		{"nome": "Azul", "cor": Color("#4F8FE0")},
		{"nome": "Amarelo", "cor": Color("#E0C84F")},
		{"nome": "Verde", "cor": Color("#4FE07B")}
	]
	var direita := cores.duplicate()
	direita.shuffle()

	var estado := {"selecionado": -1, "ligados": 0}
	var botoes_esq: Array[Button] = []

	for i in range(cores.size()):
		var hbox := HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 60)
		vbox.add_child(hbox)

		var b_esq := Button.new()
		b_esq.text = "● " + cores[i]["nome"]
		b_esq.modulate = cores[i]["cor"]
		b_esq.custom_minimum_size = Vector2(130, 38)
		var idx_esq := i
		b_esq.pressed.connect(func(): estado["selecionado"] = idx_esq)
		hbox.add_child(b_esq)
		botoes_esq.append(b_esq)

		var b_dir := Button.new()
		b_dir.text = direita[i]["nome"] + " ●"
		b_dir.modulate = direita[i]["cor"]
		b_dir.custom_minimum_size = Vector2(130, 38)
		var cor_dir: String = direita[i]["nome"]
		b_dir.pressed.connect(func():
			var sel: int = estado["selecionado"]
			if sel >= 0 and cores[sel]["nome"] == cor_dir:
				botoes_esq[sel].disabled = true
				b_dir.disabled = true
				estado["selecionado"] = -1
				estado["ligados"] += 1
				if estado["ligados"] == cores.size():
					resolvido = true
					if gerenciador:
						gerenciador.concluir_puzzle_fios(self)
					_fechar_minigame()
		)
		hbox.add_child(b_dir)

	var btn_sair := Button.new()
	btn_sair.text = "Fechar"
	btn_sair.pressed.connect(_fechar_minigame)
	vbox.add_child(btn_sair)


func _fechar_minigame() -> void:
	if is_instance_valid(janela_ativa):
		janela_ativa.queue_free()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
