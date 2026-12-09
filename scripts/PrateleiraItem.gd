extends Area3D

@export var item_id: String = "item_01"
@export var item_nome: String = "Item número 1"
@export_multiline var item_descricao: String = "bla bla bla"
@export var preco: float = 12.0
@export var estoque_infinito: bool = true
@export var icone: Texture2D

var jogador_perto: Node3D = null
var aviso_label: Label


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_criar_aviso()


func _criar_aviso() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 6
	add_child(canvas)

	aviso_label = Label.new()
	aviso_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	aviso_label.offset_left = -280
	aviso_label.offset_right = 280
	aviso_label.offset_top = -90
	aviso_label.offset_bottom = -50
	aviso_label.add_theme_font_size_override("font_size", 20)
	aviso_label.add_theme_color_override("font_color", Color.WHITE)
	aviso_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_label.add_theme_constant_override("shadow_offset_x", 2)
	aviso_label.add_theme_constant_override("shadow_offset_y", 2)
	aviso_label.visible = false
	canvas.add_child(aviso_label)


func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		jogador_perto = body
		aviso_label.text = "[E] Pegar %s ($ %.2f)" % [item_nome, preco]
		aviso_label.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body == jogador_perto:
		jogador_perto = null
		aviso_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not jogador_perto or get_tree().paused:
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if not GameManager.tem_espaco_livre():
			aviso_label.text = "Inventário cheio! (Máx. 4 itens)"
			return

		var pegou := GameManager.adicionar_item(item_id, item_nome, item_descricao, preco, false, icone)
		if pegou:
			aviso_label.text = "Pegou: %s (Pague no caixa)" % item_nome
			if not estoque_infinito:
				monitoring = false
				visible = false
