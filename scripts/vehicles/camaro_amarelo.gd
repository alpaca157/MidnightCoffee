extends CharacterBody3D

@export_group("Direção e Velocidade do Carro")
@export var velocidade_maxima: float = 16.0
@export var velocidade_inicial: float = 9.0
@export var velocidade_re: float = 6.0
@export var aceleracao: float = 7.5
@export var desaceleracao_natural: float = 2.8
@export var forca_freio: float = 18.0
@export var esterco_maximo: float = 1.6
@export var velocidade_volante: float = 3.2

@export_group("Câmera, Rádio e Interação")
@export var sensibilidade_mouse: float = 0.002
@export var alcance_clique: float = 2.5
@export var distancia_maxima_radio: float = 6.0
@export var musicas_radio: Array[AudioStream] = []

@onready var cabeca_motorista: Node3D = $CabecaMotorista
@onready var camera_motorista: Camera3D = $CabecaMotorista/CameraMotorista
@onready var ponto_saida: Marker3D = $PontoSaida
@onready var som_radio: AudioStreamPlayer3D = $SomRadio
@onready var som_buzina: AudioStreamPlayer3D = $SomBuzina
@onready var som_porta: AudioStreamPlayer3D = $SomPorta
@onready var som_ignicao: AudioStreamPlayer3D = $SomIgnicao

var jogador_no_carro: bool = true
var motor_ligado: bool = true
var radio_ligado: bool = true
var indice_musica_atual: int = 0
var volume_base_radio_db: float = 0.0

var velocidade_atual: float = 0.0
var angulo_volante_atual: float = 0.0
var rotacao_cabeca_x: float = 0.0
var rotacao_cabeca_y: float = 0.0
var transform_inicial_camera: Transform3D

var gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var cooldown_interacao: float = 0.0
var hud_carro: CanvasLayer = null
var prompt_label: Label = null
var mira_dot: ColorRect = null
var alvo_olhado: Area3D = null


func _ready() -> void:
	add_to_group("veiculo")
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	camera_motorista.rotation_order = EULER_ORDER_YXZ
	transform_inicial_camera = camera_motorista.transform
	_criar_hud_completo()

	if som_buzina:
		som_buzina.process_mode = Node.PROCESS_MODE_ALWAYS
	if som_porta:
		som_porta.process_mode = Node.PROCESS_MODE_ALWAYS
	if som_ignicao:
		som_ignicao.process_mode = Node.PROCESS_MODE_ALWAYS

	if som_radio:
		som_radio.process_mode = Node.PROCESS_MODE_ALWAYS
		volume_base_radio_db = som_radio.volume_db
		som_radio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		som_radio.max_distance = distancia_maxima_radio
		som_radio.unit_size = 1.5
		som_radio.max_db = 0.0
		som_radio.finished.connect(_on_musica_terminou)

	if GameManager.has_pending_transform:
		global_position = GameManager.pending_car_position
		rotation.y = GameManager.pending_car_rotation_y
		jogador_no_carro = GameManager.pending_in_car
		motor_ligado = GameManager.pending_motor_ligado
		radio_ligado = GameManager.pending_radio_ligado
		velocidade_atual = 0.0
		call_deferred("_reaplicar_transform_save")
	else:
		jogador_no_carro = true
		motor_ligado = true
		radio_ligado = true
		velocidade_atual = velocidade_inicial

	camera_motorista.current = jogador_no_carro
	if hud_carro:
		hud_carro.visible = jogador_no_carro
	if prompt_label:
		prompt_label.text = ("[F] Desligar carro" if motor_ligado else "[F] Ligar carro") if jogador_no_carro else ""

	if som_radio and not musicas_radio.is_empty() and radio_ligado and jogador_no_carro:
		som_radio.stream = musicas_radio[indice_musica_atual]
		som_radio.volume_db = volume_base_radio_db
		som_radio.play()

	if jogador_no_carro:
		call_deferred("_garantir_player_no_carro")


func _garantir_player_no_carro() -> void:
	if not jogador_no_carro:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("entrar_modo_carro"):
		player.entrar_modo_carro()


func _reaplicar_transform_save() -> void:
	global_position = GameManager.pending_car_position
	rotation.y = GameManager.pending_car_rotation_y
	velocidade_atual = 0.0


func _criar_hud_completo() -> void:
	hud_carro = CanvasLayer.new()
	hud_carro.name = "HUDCarro"
	hud_carro.layer = 5
	add_child(hud_carro)

	mira_dot = ColorRect.new()
	mira_dot.color = Color(1, 1, 1, 0.85)
	mira_dot.custom_minimum_size = Vector2(4, 4)
	mira_dot.size = Vector2(4, 4)
	mira_dot.set_anchors_preset(Control.PRESET_CENTER)
	mira_dot.offset_left = -2
	mira_dot.offset_top = -2
	mira_dot.offset_right = 2
	mira_dot.offset_bottom = 2
	mira_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_carro.add_child(mira_dot)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left = -260
	prompt_label.offset_right = 260
	prompt_label.offset_top = -90
	prompt_label.offset_bottom = -50
	prompt_label.add_theme_font_size_override("font_size", 20)
	prompt_label.add_theme_color_override("font_color", Color.WHITE)
	prompt_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	prompt_label.text = "[F] Desligar carro"
	hud_carro.add_child(prompt_label)


func _process(delta: float) -> void:
	if cooldown_interacao > 0.0:
		cooldown_interacao -= delta

	if hud_carro and hud_carro.visible != jogador_no_carro:
		hud_carro.visible = jogador_no_carro

	if som_radio:
		som_radio.max_distance = distancia_maxima_radio

	if jogador_no_carro:
		_verificar_mira_painel()


func _verificar_mira_painel() -> void:
	var space_state := get_world_3d().direct_space_state
	var origem := camera_motorista.global_position
	var fim := origem + (-camera_motorista.global_transform.basis.z * alcance_clique)

	var query := PhysicsRayQueryParameters3D.create(origem, fim)
	query.collide_with_areas = true
	query.collide_with_bodies = false

	var resultado := space_state.intersect_ray(query)
	alvo_olhado = null

	if resultado and resultado.collider is Area3D:
		var area: Area3D = resultado.collider
		if area.name == "AreaRadio":
			alvo_olhado = area
			prompt_label.text = "[Clique] " + ("Desligar Rádio" if radio_ligado else "Ligar Rádio")
			return
		elif area.name == "AreaBuzina":
			alvo_olhado = area
			prompt_label.text = "[Clique] Buzinar"
			return
		elif area.name == "AreaPorta" and not motor_ligado:
			alvo_olhado = area
			prompt_label.text = "[E] Sair do carro"
			return

	prompt_label.text = "[F] Desligar carro" if motor_ligado else "[F] Ligar carro"


func _input(event: InputEvent) -> void:
	if get_tree().paused or not jogador_no_carro or cooldown_interacao > 0.0:
		return

	if event.is_action_pressed("clicar_interagir") and alvo_olhado:
		if alvo_olhado.name == "AreaRadio":
			_alternar_radio()
		elif alvo_olhado.name == "AreaBuzina":
			_tocar_buzina()
		return

	if event.is_action_pressed("toggle_motor"):
		get_viewport().set_input_as_handled()
		motor_ligado = not motor_ligado
		_tocar_ignicao()
		return

	if event.is_action_pressed("interact") and not motor_ligado and alvo_olhado and alvo_olhado.name == "AreaPorta":
		get_viewport().set_input_as_handled()
		sair_do_carro()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not jogador_no_carro or cooldown_interacao > 0.0:
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotacao_cabeca_y = clamp(rotacao_cabeca_y - event.relative.x * sensibilidade_mouse, deg_to_rad(-95), deg_to_rad(95))
		rotacao_cabeca_x = clamp(rotacao_cabeca_x - event.relative.y * sensibilidade_mouse, deg_to_rad(-45), deg_to_rad(45))
		camera_motorista.transform = transform_inicial_camera
		camera_motorista.rotate_object_local(Vector3.UP, rotacao_cabeca_y)
		camera_motorista.rotate_object_local(Vector3.RIGHT, rotacao_cabeca_x)


func _alternar_radio() -> void:
	if musicas_radio.is_empty():
		return

	radio_ligado = not radio_ligado
	if som_radio:
		if radio_ligado and not som_radio.playing:
			som_radio.stream = musicas_radio[indice_musica_atual]
			som_radio.play()
		som_radio.volume_db = volume_base_radio_db if radio_ligado else -80.0


func _on_musica_terminou() -> void:
	if musicas_radio.is_empty():
		return

	indice_musica_atual = (indice_musica_atual + 1) % musicas_radio.size()
	som_radio.stream = musicas_radio[indice_musica_atual]
	som_radio.volume_db = volume_base_radio_db if radio_ligado else -80.0
	som_radio.play()


func _tocar_buzina() -> void:
	if som_buzina and som_buzina.stream:
		som_buzina.play()


func _tocar_porta() -> void:
	if som_porta and som_porta.stream:
		som_porta.pitch_scale = randf_range(0.95, 1.05)
		som_porta.play()


func _tocar_ignicao() -> void:
	if som_ignicao and som_ignicao.stream:
		som_ignicao.pitch_scale = 1.0 if motor_ligado else 0.92
		som_ignicao.play()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravidade * delta

	var frente := transform.basis.z
	var input_volante := Input.get_axis("move_right", "move_left")

	if jogador_no_carro and motor_ligado:
		var input_acel := Input.get_axis("move_backward", "move_forward")

		if input_acel > 0.0:
			if velocidade_atual < 0.0:
				velocidade_atual = move_toward(velocidade_atual, 0.0, forca_freio * delta)
			else:
				velocidade_atual = move_toward(velocidade_atual, velocidade_maxima, aceleracao * delta)
		elif input_acel < 0.0:
			if velocidade_atual > 0.0:
				velocidade_atual = move_toward(velocidade_atual, 0.0, forca_freio * delta)
			else:
				velocidade_atual = move_toward(velocidade_atual, -velocidade_re, aceleracao * 0.7 * delta)
		else:
			velocidade_atual = move_toward(velocidade_atual, 0.0, desaceleracao_natural * delta)
	else:
		velocidade_atual = move_toward(velocidade_atual, 0.0, desaceleracao_natural * 1.4 * delta)

	var alvo_volante := (input_volante * esterco_maximo) if (jogador_no_carro and motor_ligado) else 0.0
	angulo_volante_atual = move_toward(angulo_volante_atual, alvo_volante, velocidade_volante * delta)

	var fator_velocidade := clampf(abs(velocidade_atual) / 4.5, 0.0, 1.0)
	var fator_alta_vel := lerpf(1.0, 0.6, clampf(abs(velocidade_atual) / maxf(velocidade_maxima, 1.0), 0.0, 1.0))

	if fator_velocidade > 0.04:
		var direcao_marcha := 1.0 if velocidade_atual >= 0.0 else -1.0
		rotate_y(angulo_volante_atual * fator_velocidade * fator_alta_vel * direcao_marcha * delta)

	velocity.x = frente.x * velocidade_atual
	velocity.z = frente.z * velocidade_atual
	move_and_slide()


func sair_do_carro() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		player = get_tree().current_scene.find_child("Player", true, false)
	if player:
		jogador_no_carro = false
		cooldown_interacao = 0.3
		_tocar_porta()
		if hud_carro:
			hud_carro.visible = false
		if prompt_label:
			prompt_label.text = ""
		player.global_position = ponto_saida.global_position
		player.rotation.y = rotation.y
		player.entrar_modo_a_pe(self)


func entrar_no_carro() -> void:
	jogador_no_carro = true
	cooldown_interacao = 0.3
	_tocar_porta()
	rotacao_cabeca_x = 0.0
	rotacao_cabeca_y = 0.0
	camera_motorista.transform = transform_inicial_camera
	camera_motorista.current = true
	if hud_carro:
		hud_carro.visible = true
	if prompt_label:
		prompt_label.text = "[F] Desligar carro" if motor_ligado else "[F] Ligar carro"
