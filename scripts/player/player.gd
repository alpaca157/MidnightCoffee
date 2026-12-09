class_name Player
extends CharacterBody3D

@export_group("Movimentação")
@export var velocidade_andar: float = 4.5
@export var velocidade_correr: float = 7.5
@export var velocidade_agachado: float = 2.5
@export var forca_pulo: float = 4.5
@export var sensibilidade_mouse: float = 0.002
@export var alcance_interacao: float = 2.6
@export var alcance_atendimento: float = 4.5
@export var deslocamento_sentar: Vector3 = Vector3(0.0, -0.45, -0.12)

@export_group("Mira (HUD)")
@export var mostrar_mira: bool = true
@export var tamanho_mira: float = 4.0
@export var cor_mira_normal: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var cor_mira_interagir: Color = Color(0.55, 0.95, 1.0, 1.0)

@export_group("Item na Mão (Primeira Pessoa)")
@export var posicao_item_mao: Vector3 = Vector3(0.32, -0.26, -0.52)
@export var rotacao_item_mao_graus: Vector3 = Vector3(8.0, -25.0, 0.0)
@export var tamanho_maximo_mao: float = 0.22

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
var em_cutscene_camera: bool = false
var assento_atual: AssentoCafeteria = null
var assento_olhado: AssentoCafeteria = null

var altura_alvo_cabeca: float = 1.6
var rotacao_camera_x: float = 0.0
var transform_inicial_camera: Transform3D
var carro_atual: Node3D = null
var cooldown_entrada: float = 0.0
var prompt_label: Label = null
var mira_borda: ColorRect = null
var mira_ponto: ColorRect = null
var carro_olhado: Node = null
var estacao_olhada: Node = null
var tempo_proximo_passo: float = 0.0
var multiplicador_velocidade: float = 1.0

var ponto_mao: Node3D = null
var modelo_atual_mao: Node3D = null


func _ready() -> void:
	add_to_group("player")
	if colisao == null:
		colisao = get_node_or_null("CollisionShape3D")

	camera_player.rotation_order = EULER_ORDER_YXZ
	transform_inicial_camera = camera_player.transform

	_criar_ponto_mao()
	_criar_hud_player()

	GameManager.inventario_atualizado.connect(_atualizar_item_visual_mao)
	GameManager.slot_selecionado_alterado.connect(func(_idx: int): _atualizar_item_visual_mao())

	altura_alvo_cabeca = altura_em_pe
	var veiculo := get_tree().get_first_node_in_group("veiculo")

	if GameManager.has_pending_transform:
		global_position = GameManager.pending_player_position
		rotation.y = GameManager.pending_player_rotation_y
		var foi_no_carro := GameManager.pending_in_car and veiculo != null
		if foi_no_carro:
			entrar_modo_carro()
		else:
			entrar_modo_a_pe(veiculo)
		call_deferred("_limpar_pending_transform")
	else:
		if veiculo != null:
			entrar_modo_carro()
		else:
			entrar_modo_a_pe(null)

	_atualizar_item_visual_mao()


func _limpar_pending_transform() -> void:
	GameManager.has_pending_transform = false


func _parar_todos_audios_passos() -> void:
	if som_passos:
		som_passos.stop()
	for filho in find_children("*", "AudioStreamPlayer", true, false):
		if filho is AudioStreamPlayer:
			filho.stop()
	for filho3d in find_children("*", "AudioStreamPlayer3D", true, false):
		if filho3d is AudioStreamPlayer3D:
			filho3d.stop()


func _criar_ponto_mao() -> void:
	ponto_mao = camera_player.get_node_or_null("PontoMao")
	if ponto_mao == null:
		ponto_mao = Node3D.new()
		ponto_mao.name = "PontoMao"
		camera_player.add_child(ponto_mao)
	ponto_mao.position = posicao_item_mao
	ponto_mao.rotation_degrees = rotacao_item_mao_graus


func _atualizar_item_visual_mao() -> void:
	if ponto_mao == null:
		return

	if is_instance_valid(modelo_atual_mao):
		modelo_atual_mao.queue_free()
		modelo_atual_mao = null

	if no_carro:
		return

	var idx := GameManager.slot_selecionado
	if idx < 0 or idx >= GameManager.slots.size():
		return

	var item: Dictionary = GameManager.slots[idx]
	if item.is_empty():
		return

	var cena_modelo: PackedScene = item.get("modelo_3d", null)
	if cena_modelo == null:
		return

	var instancia := cena_modelo.instantiate()
	if instancia is Node3D:
		var suporte := Node3D.new()
		ponto_mao.add_child(suporte)
		suporte.add_child(instancia)

		_desativar_colisoes_recursivo(instancia)

		var aabb := _calcular_aabb_mao(instancia)
		var maior_lado := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))

		if maior_lado > 0.001:
			var fator_escala := tamanho_maximo_mao / maior_lado
			instancia.scale *= fator_escala
			var centro_escalado := aabb.get_center() * fator_escala
			instancia.position -= centro_escalado

		modelo_atual_mao = suporte


func _calcular_aabb_mao(no: Node) -> AABB:
	var aabb := AABB()
	var primeiro := true
	for filho in no.find_children("*", "VisualInstance3D", true, false):
		if filho is VisualInstance3D:
			var transform_relativa := Transform3D.IDENTITY
			var atual: Node = filho
			while atual != null and atual != no:
				if atual is Node3D:
					transform_relativa = atual.transform * transform_relativa
				atual = atual.get_parent()

			var box: AABB = transform_relativa * filho.get_aabb()
			if primeiro:
				aabb = box
				primeiro = false
			else:
				aabb = aabb.merge(box)
	return aabb


func _desativar_colisoes_recursivo(no: Node) -> void:
	if no is CollisionObject3D:
		no.collision_layer = 0
		no.collision_mask = 0
	elif no is CollisionShape3D:
		no.disabled = true
	for filho in no.get_children():
		_desativar_colisoes_recursivo(filho)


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
	canvas.layer = 15
	add_child(canvas)

	var metade_borda := (tamanho_mira + 2.0) * 0.5
	mira_borda = ColorRect.new()
	mira_borda.name = "MiraBorda"
	mira_borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mira_borda.color = Color(0.0, 0.0, 0.0, 0.75)
	mira_borda.set_anchors_preset(Control.PRESET_CENTER)
	mira_borda.offset_left = -metade_borda
	mira_borda.offset_top = -metade_borda
	mira_borda.offset_right = metade_borda
	mira_borda.offset_bottom = metade_borda
	canvas.add_child(mira_borda)

	var metade := tamanho_mira * 0.5
	mira_ponto = ColorRect.new()
	mira_ponto.name = "MiraCentral"
	mira_ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mira_ponto.color = cor_mira_normal
	mira_ponto.set_anchors_preset(Control.PRESET_CENTER)
	mira_ponto.offset_left = -metade
	mira_ponto.offset_top = -metade
	mira_ponto.offset_right = metade
	mira_ponto.offset_bottom = metade
	canvas.add_child(mira_ponto)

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


func _atualizar_mira(visivel: bool, pode_interagir: bool = false) -> void:
	var exibir := visivel and mostrar_mira
	if mira_borda:
		mira_borda.visible = exibir
	if mira_ponto:
		mira_ponto.visible = exibir
		if exibir:
			mira_ponto.color = cor_mira_interagir if pode_interagir else cor_mira_normal
			var tam := (tamanho_mira + 2.0) if pode_interagir else tamanho_mira
			var metade := tam * 0.5
			mira_ponto.offset_left = -metade
			mira_ponto.offset_top = -metade
			mira_ponto.offset_right = metade
			mira_ponto.offset_bottom = metade
			if mira_borda:
				var metade_b := (tam + 2.0) * 0.5
				mira_borda.offset_left = -metade_b
				mira_borda.offset_top = -metade_b
				mira_borda.offset_right = metade_b
				mira_borda.offset_bottom = metade_b


func _esta_em_dialogo() -> bool:
	for npc_ou_caixa in get_tree().get_nodes_in_group("caixa_loja"):
		if npc_ou_caixa.get("em_dialogo"):
			return true
	return false


func _process(delta: float) -> void:
	if no_carro or get_tree().paused or _esta_em_dialogo() or em_cutscene_camera:
		_parar_todos_audios_passos()
		if prompt_label:
			prompt_label.text = ""
		_atualizar_mira(false)
		return

	if ponto_mao and is_instance_valid(modelo_atual_mao):
		var vel_horizontal := Vector2(velocity.x, velocity.z).length()
		var balanco := sin(Time.get_ticks_msec() * 0.01) * 0.012 if vel_horizontal > 0.3 else 0.0
		ponto_mao.position = ponto_mao.position.lerp(posicao_item_mao + Vector3(0.0, balanco, 0.0), delta * 12.0)

	if sentado:
		if prompt_label:
			prompt_label.text = "[E] Levantar"
		_atualizar_mira(true, false)
		return

	_verificar_mira_interacao()


func _verificar_mira_interacao() -> void:
	var space_state := get_world_3d().direct_space_state
	var origem := camera_player.global_position
	var distancia_max := maxf(alcance_interacao, alcance_atendimento)
	var fim := origem + (-camera_player.global_transform.basis.z * distancia_max)

	carro_olhado = null
	estacao_olhada = null
	assento_olhado = null

	var excluidos: Array[RID] = [self.get_rid()]

	for _tentativa in range(6):
		var query := PhysicsRayQueryParameters3D.create(origem, fim)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = excluidos

		var resultado := space_state.intersect_ray(query)
		if not resultado or not resultado.collider:
			break

		var alvo: Node = resultado.collider
		var distancia_alvo := origem.distance_to(resultado.position)

		if alvo is CollisionObject3D:
			excluidos.append(alvo.get_rid())

		var eh_cliente := (alvo is ClienteCafeteria) or (alvo.get_parent() is ClienteCafeteria)
		var limite_permitido := alcance_atendimento if eh_cliente else alcance_interacao

		if distancia_alvo > limite_permitido:
			continue

		if alvo.name == "AreaPorta":
			var carro := alvo.get_parent()
			if carro and carro.has_method("entrar_no_carro"):
				carro_olhado = carro
				if prompt_label:
					prompt_label.text = "[E] Entrar no carro"
				_atualizar_mira(true, true)
				return
		elif alvo is AssentoCafeteria:
			if not alvo.ocupado:
				assento_olhado = alvo
				if prompt_label:
					prompt_label.text = alvo.obter_prompt()
				_atualizar_mira(true, true)
				return
		elif alvo.has_method("interagir"):
			estacao_olhada = alvo
			if prompt_label:
				prompt_label.text = alvo.obter_prompt() if alvo.has_method("obter_prompt") else ""
			_atualizar_mira(true, true)
			return
		elif alvo.get_parent() and alvo.get_parent().has_method("interagir"):
			estacao_olhada = alvo.get_parent()
			if prompt_label:
				prompt_label.text = estacao_olhada.obter_prompt() if estacao_olhada.has_method("obter_prompt") else ""
			_atualizar_mira(true, true)
			return

	if prompt_label:
		prompt_label.text = ""
	_atualizar_mira(true, false)


func _input(event: InputEvent) -> void:
	if no_carro or get_tree().paused or cooldown_entrada > 0.0 or em_cutscene_camera:
		return

	if event is InputEventKey and event.keycode == KEY_SHIFT and not event.pressed:
		Input.action_release("sprint")

	if _esta_em_dialogo():
		return

	if sentado:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			get_viewport().set_input_as_handled()
			levantar_do_assento()
		return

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

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			if GameManager.consumir_item_selecionado():
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if no_carro or get_tree().paused or _esta_em_dialogo() or em_cutscene_camera:
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * sensibilidade_mouse)

		rotacao_camera_x = clamp(rotacao_camera_x - event.relative.y * sensibilidade_mouse, deg_to_rad(-80.0), deg_to_rad(80.0))
		camera_player.transform = transform_inicial_camera
		camera_player.rotate_object_local(Vector3.RIGHT, rotacao_camera_x)


func _physics_process(delta: float) -> void:
	if cooldown_entrada > 0.0:
		cooldown_entrada -= delta

	if no_carro or em_cutscene_camera:
		velocity = Vector3.ZERO
		_parar_todos_audios_passos()
		return

	if _esta_em_dialogo():
		velocity = Vector3.ZERO
		_parar_todos_audios_passos()
		return

	if sentado:
		velocity = Vector3.ZERO
		if assento_atual:
			cabeca.position.y = lerp(cabeca.position.y, assento_atual.altura_olhos_sentado, 10.0 * delta)
		_parar_todos_audios_passos()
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

	if no_carro or sentado or em_cutscene_camera or get_tree().paused:
		som_passos.stop()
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


func olhar_para_ponto(posicao_alvo: Vector3, duracao: float = 0.35) -> void:
	em_cutscene_camera = true
	velocity = Vector3.ZERO

	var origem_olhos := camera_player.global_position
	var delta_vec := posicao_alvo - origem_olhos
	if delta_vec.length_squared() < 0.0001:
		em_cutscene_camera = false
		return

	# Direção horizontal exata no espaço global (-Z é frente no Godot)
	var yaw_alvo := atan2(-delta_vec.x, -delta_vec.z)
	# Inclinação vertical exata para a câmera apontar direto para os olhos/alvo
	var dist_horizontal := Vector2(delta_vec.x, delta_vec.z).length()
	var pitch_alvo := clampf(atan2(delta_vec.y, dist_horizontal), deg_to_rad(-80.0), deg_to_rad(80.0))

	if duracao <= 0.0:
		rotation.y = yaw_alvo
		rotacao_camera_x = pitch_alvo
		camera_player.transform = transform_inicial_camera
		camera_player.rotate_object_local(Vector3.RIGHT, rotacao_camera_x)
		em_cutscene_camera = false
		return

	var yaw_inicial := rotation.y
	var yaw_final := yaw_inicial + wrapf(yaw_alvo - yaw_inicial, -PI, PI)
	var pitch_inicial := rotacao_camera_x

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(val: float):
		rotation.y = val
	, yaw_inicial, yaw_final, duracao).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tw.tween_method(func(val: float):
		rotacao_camera_x = val
		camera_player.transform = transform_inicial_camera
		camera_player.rotate_object_local(Vector3.RIGHT, rotacao_camera_x)
	, pitch_inicial, pitch_alvo, duracao).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await tw.finished
	em_cutscene_camera = false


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
	em_cutscene_camera = false
	if assento_atual:
		assento_atual.ocupado = false
		assento_atual = null
	carro_olhado = null
	Input.action_release("sprint")
	if prompt_label:
		prompt_label.text = ""
	_atualizar_mira(false)
	_parar_todos_audios_passos()
	visible = false
	velocity = Vector3.ZERO
	if colisao:
		colisao.disabled = true
	camera_player.current = false
	_atualizar_item_visual_mao()


func entrar_modo_a_pe(veiculo: Variant = null) -> void:
	if veiculo is Node3D:
		carro_atual = veiculo

	no_carro = false
	sentado = false
	em_cutscene_camera = false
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
	_atualizar_mira(true, false)
	_atualizar_item_visual_mao()
