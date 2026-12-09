class_name EfeitosConsumoPlayer
extends Node

@export_group("Referências do Player")
@export var player: CharacterBody3D ## Opcional se este nó for filho direto do Player
@export var camera: Camera3D ## Opcional: detecta automaticamente dentro do Player

@export_group("Áudio de Consumo")
@export var som_comer: AudioStream ## Arraste o áudio de mastigar/comer aqui
@export var som_beber: AudioStream ## Arraste o áudio de beber/gole aqui

@export_group("Ajustes dos Efeitos")
@export var multiplicador_velocidade_energetico: float = 1.65
@export var intensidade_tontura: float = 1.0

@export_group("Efeito de Empanturrado (Comer demais)")
@export var limite_itens_empanturrado: int = 3 ## Quantos itens normais em curto período deixam lento
@export var janela_tempo_empanturrado: float = 20.0 ## Janela de tempo (em segundos) entre os consumos
@export var duracao_lentidao: float = 12.0 ## Quanto tempo dura a lentidão
@export var multiplicador_velocidade_lento: float = 0.55 ## 0.55 = 45% mais lento

var tempo_energetico: float = 0.0
var tempo_tontura: float = 0.0
var tempo_lento: float = 0.0
var tempo_seno: float = 0.0
var nivel_embriaguez: float = 0.0

var timestamps_consumo: Array[float] = []

var fov_original: float = 75.0
var overlay_tontura: ColorRect
var shader_tontura: ShaderMaterial
var aviso_efeito: Label
var dica_consumo_label: Label
var audio_consumo: AudioStreamPlayer


func _ready() -> void:
	add_to_group("efeito_consumo")

	if player == null and get_parent() is CharacterBody3D:
		player = get_parent() as CharacterBody3D
	elif player == null:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			player = players[0] as CharacterBody3D

	if camera == null and player != null:
		var cameras := player.find_children("*", "Camera3D", true, false)
		if not cameras.is_empty():
			camera = cameras[0] as Camera3D

	if camera:
		fov_original = camera.fov

	audio_consumo = AudioStreamPlayer.new()
	audio_consumo.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	audio_consumo.volume_db = -16.0
	add_child(audio_consumo)

	_criar_hud_efeitos()
	GameManager.item_consumido.connect(_ao_consumir_item)
	GameManager.consumo_bloqueado.connect(_ao_bloquear_consumo)
	GameManager.inventario_atualizado.connect(_atualizar_dica_consumo)
	GameManager.slot_selecionado_alterado.connect(func(_idx: int): _atualizar_dica_consumo())
	_atualizar_dica_consumo()


func _criar_hud_efeitos() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 12
	add_child(canvas)

	# Shader de visão turva / desfoque leve sem pintar a tela de verde
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float intensidade : hint_range(0.0, 1.0) = 0.0;
uniform float tempo = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	
	// Ondulação muito suave na imagem
	vec2 onda = vec2(
		sin(uv.y * 6.0 + tempo * 1.6),
		cos(uv.x * 5.0 + tempo * 1.3)
	) * 0.0025 * intensidade;
	
	// Desfoque duplo leve (visão embaçada / duplicada sutil)
	vec2 deslocamento = vec2(
		cos(tempo * 1.1) * 0.0045,
		sin(tempo * 0.9) * 0.003
	) * intensidade;
	
	vec4 cor_centro = textureLod(screen_texture, uv + onda, intensidade * 1.6);
	vec4 cor_esq = textureLod(screen_texture, uv + onda - deslocamento, intensidade * 1.4);
	vec4 cor_dir = textureLod(screen_texture, uv + onda + deslocamento, intensidade * 1.4);
	
	COLOR = (cor_centro * 0.5) + (cor_esq * 0.25) + (cor_dir * 0.25);
}
"""
	shader_tontura = ShaderMaterial.new()
	shader_tontura.shader = shader
	shader_tontura.set_shader_parameter("intensidade", 0.0)
	shader_tontura.set_shader_parameter("tempo", 0.0)

	overlay_tontura = ColorRect.new()
	overlay_tontura.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_tontura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_tontura.material = shader_tontura
	overlay_tontura.visible = false
	canvas.add_child(overlay_tontura)

	aviso_efeito = Label.new()
	aviso_efeito.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso_efeito.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso_efeito.offset_left = -300
	aviso_efeito.offset_right = 300
	aviso_efeito.offset_top = 56
	aviso_efeito.offset_bottom = 96
	aviso_efeito.add_theme_font_size_override("font_size", 20)
	aviso_efeito.add_theme_color_override("font_shadow_color", Color.BLACK)
	aviso_efeito.add_theme_constant_override("shadow_offset_x", 2)
	aviso_efeito.add_theme_constant_override("shadow_offset_y", 2)
	aviso_efeito.visible = false
	canvas.add_child(aviso_efeito)

	dica_consumo_label = Label.new()
	dica_consumo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica_consumo_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dica_consumo_label.offset_left = -240
	dica_consumo_label.offset_right = 240
	dica_consumo_label.offset_top = -132
	dica_consumo_label.offset_bottom = -104
	dica_consumo_label.add_theme_font_size_override("font_size", 16)
	dica_consumo_label.add_theme_color_override("font_color", Color("#E8E4FF"))
	dica_consumo_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	dica_consumo_label.add_theme_constant_override("shadow_offset_x", 1)
	dica_consumo_label.add_theme_constant_override("shadow_offset_y", 1)
	dica_consumo_label.visible = false
	canvas.add_child(dica_consumo_label)


func _atualizar_dica_consumo() -> void:
	if dica_consumo_label == null:
		return
	var idx := GameManager.slot_selecionado
	if idx < 0 or idx >= GameManager.slots.size() or GameManager.slots[idx].is_empty():
		dica_consumo_label.visible = false
		return

	var item: Dictionary = GameManager.slots[idx]
	var id_cafe: String = item.get("id_cafeteria", "")
	if id_cafe in ["prato", "caneca"]:
		dica_consumo_label.visible = false
		return

	if item.get("pago", true):
		dica_consumo_label.text = "[Botão Direito] Comer / Beber %s" % item.get("nome", "Item")
		dica_consumo_label.visible = true
	else:
		dica_consumo_label.text = "%s (Pague no caixa antes de consumir)" % item.get("nome", "Item")
		dica_consumo_label.visible = true


func _ao_bloquear_consumo(motivo: String) -> void:
	_mostrar_status(motivo, Color("#FFA8A8"))


func _tocar_som_consumo(nome_lower: String) -> void:
	if audio_consumo == null:
		return

	var palavras_bebida := [
		"agua", "água", "refri", "refrigerante", "suco", "cafe", "café",
		"expresso", "capuccino", "cha", "chá", "cerveja", "energetico",
		"energético", "leite", "vodka", "garrafa", "lata", "bebida"
	]

	var eh_bebida := false
	for palavra in palavras_bebida:
		if palavra in nome_lower:
			eh_bebida = true
			break

	var stream_escolhido := som_beber if eh_bebida else som_comer
	if stream_escolhido == null:
		stream_escolhido = som_comer if som_comer != null else som_beber

	if stream_escolhido != null:
		audio_consumo.stream = stream_escolhido
		audio_consumo.pitch_scale = randf_range(0.95, 1.05)
		audio_consumo.play()


func _registrar_consumo_e_checar_excesso() -> bool:
	var agora := Time.get_ticks_msec() / 1000.0
	timestamps_consumo.append(agora)

	while not timestamps_consumo.is_empty() and (agora - timestamps_consumo[0]) > janela_tempo_empanturrado:
		timestamps_consumo.pop_front()

	if timestamps_consumo.size() >= limite_itens_empanturrado:
		tempo_lento = duracao_lentidao
		tempo_energetico = 0.0
		timestamps_consumo.clear()
		_atualizar_velocidade_player()
		return true

	return false


func _ao_consumir_item(tipo_efeito: String, duracao: float, nome_item: String) -> void:
	var nome_lower := nome_item.to_lower()

	_tocar_som_consumo(nome_lower)

	var eh_energetico := (
		tipo_efeito == "Energetico (Velocidade)"
		or "energético" in nome_lower
		or "energetico" in nome_lower
		or "expresso" in nome_lower
	)
	var eh_alcoolico := (
		tipo_efeito == "Cerveja (Tontura)"
		or "cerveja" in nome_lower
		or "alcoólico" in nome_lower
		or "alcoolico" in nome_lower
		or "vodka" in nome_lower
		or "vinho" in nome_lower
	)

	if eh_energetico:
		tempo_energetico = duracao
		_atualizar_velocidade_player()
		_mostrar_status("⚡ %s: Velocidade aumentada por %.0fs!" % [nome_item, duracao], Color("#7CE8FF"))
	elif eh_alcoolico:
		tempo_tontura = duracao
		if overlay_tontura:
			overlay_tontura.visible = true
		_mostrar_status("🍺 %s: Sua visão ficou meio turva..." % nome_item, Color("#FFE699"))
	else:
		var ficou_empanturrado := _registrar_consumo_e_checar_excesso()
		if ficou_empanturrado:
			_mostrar_status("🤢 Você comeu demais! Ficou pesada e mais lenta por %.0fs." % duracao_lentidao, Color("#FFB870"))
		else:
			_mostrar_status("Consumiu %s." % nome_item, Color.WHITE)


func _process(delta: float) -> void:
	var precisou_recalcular_vel := false

	if tempo_lento > 0.0:
		tempo_lento -= delta
		if tempo_lento <= 0.0:
			precisou_recalcular_vel = true
			_mostrar_status("Você já se sente mais leve.", Color("#CCCCCC"))

	if tempo_energetico > 0.0:
		tempo_energetico -= delta
		if camera and tempo_lento <= 0.0:
			camera.fov = lerpf(camera.fov, fov_original + 8.0, delta * 5.0)
		if tempo_energetico <= 0.0:
			precisou_recalcular_vel = true
			if tempo_lento <= 0.0:
				_mostrar_status("O efeito acabou.", Color("#CCCCCC"))
	elif camera and tempo_tontura <= 0.0:
		camera.fov = lerpf(camera.fov, fov_original, delta * 5.0)

	if precisou_recalcular_vel:
		_atualizar_velocidade_player()

	# Transição suave de entrada e saída do desfoque da bebida
	var alvo_embriaguez := 1.0 if tempo_tontura > 0.0 else 0.0
	nivel_embriaguez = lerpf(nivel_embriaguez, alvo_embriaguez, delta * 2.5)

	if tempo_tontura > 0.0 or nivel_embriaguez > 0.01:
		if tempo_tontura > 0.0:
			tempo_tontura -= delta

		tempo_seno += delta * 1.35

		if shader_tontura:
			shader_tontura.set_shader_parameter("intensidade", nivel_embriaguez * intensidade_tontura)
			shader_tontura.set_shader_parameter("tempo", tempo_seno)

		if camera:
			# Balanço leve e lento na câmera (apenas ~2.2 graus em vez de girar forte)
			camera.rotation_degrees.z = sin(tempo_seno) * 2.2 * nivel_embriaguez * intensidade_tontura
			camera.fov = fov_original + sin(tempo_seno * 1.2) * 1.8 * nivel_embriaguez * intensidade_tontura

		if player and tempo_tontura > 0.0 and player.velocity.length() > 0.5:
			var lado: Vector3 = player.global_transform.basis.x
			player.velocity += lado * sin(tempo_seno * 1.1) * 0.65 * nivel_embriaguez * intensidade_tontura

		if tempo_tontura <= 0.0 and nivel_embriaguez <= 0.01:
			_limpar_tontura()


func _limpar_tontura() -> void:
	nivel_embriaguez = 0.0
	if camera:
		camera.rotation_degrees.z = 0.0
		camera.fov = fov_original
	if shader_tontura:
		shader_tontura.set_shader_parameter("intensidade", 0.0)
	if overlay_tontura:
		overlay_tontura.visible = false


func _atualizar_velocidade_player() -> void:
	if player == null:
		return

	var mult := 1.0
	if tempo_lento > 0.0:
		mult = multiplicador_velocidade_lento
	elif tempo_energetico > 0.0:
		mult = multiplicador_velocidade_energetico

	if "multiplicador_velocidade" in player:
		player.multiplicador_velocidade = mult
	elif "velocidade_andar" in player:
		player.velocidade_andar = 4.5 * mult


func _mostrar_status(texto: String, cor: Color) -> void:
	if aviso_efeito == null:
		return
	aviso_efeito.text = texto
	aviso_efeito.add_theme_color_override("font_color", cor)
	aviso_efeito.visible = true
	await get_tree().create_timer(2.8).timeout
	if is_instance_valid(aviso_efeito):
		aviso_efeito.visible = false
