class_name Player
extends CharacterBody3D

@export_group("Movimentação")
@export var velocidade_andar: float = 4.5
@export var velocidade_correr: float = 7.5
@export var velocidade_agachado: float = 2.5
@export var forca_pulo: float = 4.5
@export var sensibilidade_mouse: float = 0.002
@export var alcance_interacao: float = 3.5
@export var deslocamento_sentar: Vector3 = Vector3(0.0, -0.45, -0.12)

@export_group("Agachar")
@export var altura_em_pe: float = 1.6
@export var altura_agachado: float = 1.0
@export var velocidade_agachar: float = 10.0

@export_group("Animações")
@export var nome_animacao_sentar: String = "Sit"
@export var nome_animacao_parado: String = "Idle"

@export_group("Áudio")
@export var intervalo_passo_andar: float = 0.72
@export var intervalo_passo_correr: float = 0.45
@export var intervalo_passo_agachado: float = 0.90

@onready var cabeca: Node3D = $Cabeca
@onready var camera_player: Camera3D = $Cabeca/CameraPlayer
@onready var colisao: CollisionShape3D = get_node_or_null("CollisionShape")
@onready var som_passos: AudioStreamPlayer = get_node_or_null("SomPassos")
@onready var anim_player: AnimationPlayer = find_child("AnimationPlayer", true, false)
@onready var anim_tree: AnimationTree = find_child("AnimationTree", true, false)

var gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var no_carro: bool = true
var sentado: bool = false
var assento_atual: AssentoCafeteria = null
var assento_olhado: AssentoCafeteria = null

var altura_alvo_cabeca: float = 1.6
var rotacao_camera_x: float = 0.0
var transform_inicial_camera: Transform3D
var carro_atual: Node3D = null
var cooldown_entrada: float = 0.0
var prompt_label: Label = null
var carro_olhado: Node = null
var estacao_olhada: Node = null
var tempo_proximo_passo: float = 0.0
var multiplicador_velocidade: float = 1.0


func _ready() -> void:
	add_to_group("player")
	if colisao == null:
		colisao = get_node_or_null("CollisionShape3D")

	camera_player.rotation_order = EULER_ORDER_YXZ
	transform_inicial_camera = camera_player.transform

	_criar_hud_player()

	altura_alvo_cabeca = altura_em_pe
	entrar_modo_carro()


func _notification(what: int) -> void:
	if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.action_release("sprint")
		Input.action_release("crouch")
		Input.action_release("move_forward")
		Input.action_release("move_backward")
		Input.action_release("move_left")
		Input.action_release("move_right")


func _criar_hud_player() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUDPlayer"
	canvas.layer = 6
	add_child(canvas)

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
	prompt_label.text = ""
	canvas.add_child(prompt_label)


func _esta_em_dialogo() -> bool:
	for npc_ou_caixa in get_tree().get_nodes_in_group("caixa_loja"):
		if npc_ou_caixa.get("em_dialogo"):
			return true
	return false


func _process(_delta: float) -> void:
	if no_carro or get_tree().paused or _esta_em_dialogo():
		if prompt_label:
			prompt_label.text = ""
		return

	if sentado:
		if prompt_label:
			prompt_label.text = "[E] Levantar"
		return

	_verificar_mira_interacao()


func _verificar_mira_interacao() -> void:
	var space_state := get_world_3d().direct_space_state
	var origem := camera_player.global_position
	var fim := origem + (-camera_player.global_transform.basis.z * alcance_interacao)

	var query := PhysicsRayQueryParameters3D.create(origem, fim)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [self.get_rid()]

	var resultado := space_state.intersect_ray(query)
	carro_olhado = null
	estacao_olhada = null
	assento_olhado = null

	if resultado and resultado.collider:
		var alvo: Node = resultado.collider
		if alvo.name == "AreaPorta":
			var carro := alvo.get_parent()
			if carro and carro.has_method("entrar_no_carro"):
				carro_olhado = carro
				if prompt_label:
					prompt_label.text = "[E] Entrar no carro"
				return
		elif alvo is AssentoCafeteria:
			if not alvo.ocupado:
				assento_olhado = alvo
				if prompt_label:
					prompt_label.text = alvo.obter_prompt()
				return
		elif alvo.has_method("interagir"):
			estacao_olhada = alvo
			if prompt_label:
				prompt_label.text = alvo.obter_prompt() if alvo.has_method("obter_prompt") else ""
			return

	if prompt_label:
		prompt_label.text = ""


func _input(event: InputEvent) -> void:
	if no_carro or get_tree().paused or cooldown_entrada > 0.0:
		return

	if event is InputEventKey and event.keycode == KEY_SHIFT and not event.pressed:
		Input.action_release("sprint")

	# Se estiver em diálogo, deixa o diálogo tratar o avanço de fala
	if _esta_em_dialogo():
		return

	if sentado:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			get_viewport().set_input_as_handled()
			levantar_do_assento()
		return

	# TECLA E -> Apenas interage com carro, assento, portas, produtos, caixa e NPCs
	if event.is_action_pressed("interact"):
		if carro_olhado:
			_tentar_entrar_no_carro()
		elif assento_olhado:
			get_viewport().set_input_as_handled()
			sentar_no_assento(assento_olhado)
		elif estacao_olhada:
			get_viewport().set_input_as_handled()
			estacao_olhada.interagir()
		return

	# BOTÃO DIREITO DO MOUSE -> Come/bebe APENAS o item do slot selecionado (se não estiver vazio)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			if GameManager.consumir_item_selecionado():
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if no_carro or get_tree().paused or _esta_em_dialogo():
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * sensibilidade_mouse)

		rotacao_camera_x = clamp(rotacao_camera_x - event.relative.y * sensibilidade_mouse, deg_to_rad(-80.0), deg_to_rad(80.0))
		camera_player.transform = transform_inicial_camera
		camera_player.rotate_object_local(Vector3.RIGHT, rotacao_camera_x)


func _physics_process(delta: float) -> void:
	if cooldown_entrada > 0.0:
		cooldown_entrada -= delta

	if no_carro:
		return

	if _esta_em_dialogo():
		velocity = Vector3.ZERO
		if som_passos and som_passos.playing:
			som_passos.stop()
		return

	if sentado:
		velocity = Vector3.ZERO
		if assento_atual:
			cabeca.position.y = lerp(cabeca.position.y, assento_atual.altura_olhos_sentado, 10.0 * delta)
		if som_passos and som_passos.playing:
			som_passos.stop()
		return

	if not is_on_floor():
		velocity.y -= gravidade * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = forca_pulo

	var agachado := Input.is_action_pressed("crouch")
	var segurando_correr := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_action_pressed("sprint")
	var correndo := segurando_correr and not agachado

	altura_alvo_cabeca = altura_agachado if agachado else altura_em_pe
	cabeca.position.y = lerp(cabeca.position.y, altura_alvo_cabeca, velocidade_agachar * delta)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var frente := -camera_player.global_transform.basis.z
	frente.y = 0.0
	frente = frente.normalized()
	var direita := camera_player.global_transform.basis.x
	direita.y = 0.0
	direita = direita.normalized()

	var direction := (direita * input_dir.x + frente * -input_dir.y).normalized()

	var vel_atual := velocidade_andar
	if agachado:
		vel_atual = velocidade_agachado
	elif correndo:
		vel_atual = velocidade_correr
	vel_atual *= multiplicador_velocidade

	if direction:
		velocity.x = direction.x * vel_atual
		velocity.z = direction.z * vel_atual
	else:
		velocity.x = move_toward(velocity.x, 0.0, vel_atual)
		velocity.z = move_toward(velocity.z, 0.0, vel_atual)

	move_and_slide()
	_atualizar_passos(delta, direction != Vector3.ZERO, agachado, correndo)


func _atualizar_passos(delta: float, movendo: bool, agachado: bool, correndo: bool) -> void:
	if som_passos == null or som_passos.stream == null:
		return

	if is_on_floor() and movendo:
		tempo_proximo_passo -= delta
		if tempo_proximo_passo <= 0.0:
			som_passos.pitch_scale = randf_range(0.76, 0.86) if not correndo else randf_range(0.95, 1.05)
			som_passos.volume_db = -24.0 if agachado else (-16.0 if correndo else -20.0)
			som_passos.play()

			if agachado:
				tempo_proximo_passo = intervalo_passo_agachado
			elif correndo:
				tempo_proximo_passo = intervalo_passo_correr
			else:
				tempo_proximo_passo = intervalo_passo_andar
	else:
		tempo_proximo_passo = 0.1
		if som_passos.playing:
			som_passos.stop()


func sentar_no_assento(assento: AssentoCafeteria) -> void:
	sentado = true
	assento_atual = assento
	assento_atual.ocupado = true
	cooldown_entrada = 0.25
	velocity = Vector3.ZERO

	var corpo_banco := assento.get_parent().get_node_or_null("StaticBody3D")
	if corpo_banco and corpo_banco is PhysicsBody3D:
		add_collision_exception_with(corpo_banco)

	var dir := assento.obter_direcao_olhar()
	global_position = assento.obter_posicao_sentar()
	look_at(global_position + dir, Vector3.UP)

	translate_object_local(deslocamento_sentar)

	rotacao_camera_x = 0.0
	camera_player.transform = transform_inicial_camera

	if anim_tree:
		anim_tree.active = false

	if anim_player:
		for anim_nome in anim_player.get_animation_list():
			if anim_nome.to_lower() == nome_animacao_sentar.to_lower() or anim_nome.to_lower().ends_with("/" + nome_animacao_sentar.to_lower()):
				anim_player.speed_scale = 1.0
				anim_player.play(anim_nome)
				break


func levantar_do_assento() -> void:
	if not sentado:
		return

	sentado = false
	cooldown_entrada = 0.25
	if assento_atual:
		var corpo_banco := assento_atual.get_parent().get_node_or_null("StaticBody3D")
		if corpo_banco and corpo_banco is PhysicsBody3D:
			remove_collision_exception_with(corpo_banco)

		global_position = assento_atual.obter_posicao_levantar()
		assento_atual.ocupado = false
		assento_atual = null

	if anim_tree:
		anim_tree.active = true
	elif anim_player and anim_player.has_animation(nome_animacao_parado):
		anim_player.speed_scale = 1.0
		anim_player.play(nome_animacao_parado)


func _tentar_entrar_no_carro() -> void:
	if carro_olhado and carro_olhado.has_method("entrar_no_carro"):
		get_viewport().set_input_as_handled()
		carro_olhado.entrar_no_carro()
		entrar_modo_carro()


func entrar_modo_carro() -> void:
	no_carro = true
	sentado = false
	if assento_atual:
		assento_atual.ocupado = false
		assento_atual = null
	carro_olhado = null
	Input.action_release("sprint")
	if prompt_label:
		prompt_label.text = ""
	if som_passos and som_passos.playing:
		som_passos.stop()
	visible = false
	velocity = Vector3.ZERO
	if colisao:
		colisao.disabled = true
	camera_player.current = false


func entrar_modo_a_pe(veiculo: Variant = null) -> void:
	if veiculo is Node3D:
		carro_atual = veiculo

	no_carro = false
	sentado = false
	cooldown_entrada = 0.35
	Input.action_release("sprint")
	rotation.x = 0.0
	rotation.z = 0.0
	rotacao_camera_x = 0.0
	camera_player.transform = transform_inicial_camera
	visible = true
	if colisao:
		colisao.disabled = false
	camera_player.current = true
