class_name EventosCasa
extends Node3D

@export_group("Referências Obrigatórias")
@export var marcos_casa: MarcosNPC ## O nó do Marcos dentro da casa (modo CASA_PORAO)
@export var ponto_spawn_marcos_susto: Marker3D ## Onde Marcos aparece na cena do susto
@export var ponto_rita_susto: Marker3D ## Posição exata da Rita no pé da escada olhando para o Marcos
@export var ponto_dentro_casa: Marker3D ## Destino ao entrar pela porta da frente da casa
@export var ponto_dentro_porao: Marker3D ## Destino ao abrir a porta do porão
@export var ponto_submundo: Marker3D ## Destino ao entrar no portal (caso o submundo seja na mesma cena)
@export_file("*.tscn") var cena_submundo: String = "" ## Caminho da cena .tscn do Submundo (ex: "res://scenes/environment/submundo.tscn")

@export_group("Iluminação do Porão")
@export var energia_ambiente_porao: float = 0.04 ## Escurece a luz ambiente apenas quando entra no porão

@export_group("Áudio da Casa")
@export var som_susto_marcos: AudioStream
@export var som_chuveiro: AudioStream
@export var som_porta_rangendo: AudioStream
@export var som_portal: AudioStream

@export_group("Falas e Pensamentos da Rita")
@export var fala_entrou_casa: String = "Que barulho estranho é esse... parece vir lá do porão."
@export var fala_chamando_tia_porao: String = "Tia Amélia? Você tá aí embaixo?"
@export var fala_cama_antes_banho: String = "Por mais que eu esteja cansada, deveria tomar um banho e comer antes de pensar em dormir."
@export var fala_pos_banho: String = "Será que o Marcos já terminou a janta?"
@export var falas_desceu_sem_marcos: PackedStringArray = [
	"Ué... cadê o Marcos? Será que ele precisou ir no mercado?",
	"E esse silêncio... será que a tia Amélia ainda tá lá no porão?"
]
@export var fala_viu_portal: String = "Meu Deus... o que é isso?! Onde a tia Amélia foi parar?!"

var audio_sfx: AudioStreamPlayer
var painel_pensamento: PanelContainer
var label_pensamento: Label
var tween_pensamento: Tween
var ocupada: bool = false

# Guarda a configuração original do WorldEnvironment da cena principal
var env_original_salvo: bool = false
var env_source_original: Environment.AmbientSource
var env_color_original: Color
var env_energy_original: float


func _ready() -> void:
	audio_sfx = AudioStreamPlayer.new()
	add_child(audio_sfx)
	_criar_hud_pensamento()
	_salvar_iluminacao_original()


func _salvar_iluminacao_original() -> void:
	var world_env := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env and world_env.environment and not env_original_salvo:
		env_original_salvo = true
		env_source_original = world_env.environment.ambient_light_source
		env_color_original = world_env.environment.ambient_light_color
		env_energy_original = world_env.environment.ambient_light_energy


func _aplicar_escuridao_porao() -> void:
	_salvar_iluminacao_original()
	var world_env := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env and world_env.environment:
		world_env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world_env.environment.ambient_light_color = Color(0.03, 0.04, 0.07)
		world_env.environment.ambient_light_energy = energia_ambiente_porao


func restaurar_iluminacao_mundo() -> void:
	if not env_original_salvo:
		return
	var world_env := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env and world_env.environment:
		world_env.environment.ambient_light_source = env_source_original
		world_env.environment.ambient_light_color = env_color_original
		world_env.environment.ambient_light_energy = env_energy_original


# --- 1. ENTRAR NA CASA (Chamado pela porta de entrada da casa) ---
func entrar_na_casa(player: Player) -> void:
	if ocupada:
		return
	ocupada = true
	restaurar_iluminacao_mundo()
	await _fazer_fade_teleporte(player, ponto_dentro_casa, som_porta_rangendo, 0.35)
	ocupada = false

	if not GameManager.progression_flags.get("entrou_casa_fala", false):
		GameManager.progression_flags["entrou_casa_fala"] = true
		mostrar_pensamento(fala_entrou_casa, 4.5)


# --- 2. INTERAGIR COM A PORTA DO PORÃO ---
func interagir_porta_porao(player: Player) -> void:
	if ocupada:
		return

	var barrado_porao: bool = GameManager.progression_flags.get("barrado_porao", false)
	var tomou_banho: bool = GameManager.progression_flags.get("tomou_banho_casa", false)

	if not barrado_porao:
		ocupada = true
		mostrar_pensamento(fala_chamando_tia_porao, 2.2)
		await get_tree().create_timer(1.4).timeout

		# Posiciona a Rita no pé da escada (se o marcador estiver atribuído)
		if ponto_rita_susto:
			player.velocity = Vector3.ZERO
			player.global_position = ponto_rita_susto.global_position

		# Posiciona o Marcos mantendo a rotação exata do PontoSpawnMarcosSusto
		if marcos_casa:
			if ponto_spawn_marcos_susto:
				marcos_casa.global_position = ponto_spawn_marcos_susto.global_position
				marcos_casa.global_rotation = ponto_spawn_marcos_susto.global_rotation
			marcos_casa.visible = true
			marcos_casa.process_mode = Node.PROCESS_MODE_INHERIT

		if som_susto_marcos:
			audio_sfx.stream = som_susto_marcos
			audio_sfx.play()

		if marcos_casa:
			var alvo_rosto := (ponto_spawn_marcos_susto.global_position if ponto_spawn_marcos_susto else marcos_casa.global_position) + Vector3(0.0, 1.45, 0.0)
			await _focar_camera_no_alvo(player, alvo_rosto, 0.25)
			ocupada = false
			marcos_casa.ativar_bloqueio_porao()
		else:
			ocupada = false
			GameManager.progression_flags["barrado_porao"] = true
		return

	if not tomou_banho:
		mostrar_pensamento("O Marcos pediu para eu não atrapalhar agora. Melhor subir e tomar um banho.", 3.5)
		return

	# Depois do banho: entra no porão e escurece apenas a luz ambiente enquanto estiver lá dentro
	ocupada = true
	await _fazer_fade_teleporte(player, ponto_dentro_porao, som_porta_rangendo, 0.4)
	_aplicar_escuridao_porao()
	ocupada = false

	if not GameManager.progression_flags.get("viu_portal_porao", false):
		GameManager.progression_flags["viu_portal_porao"] = true
		await get_tree().create_timer(0.6).timeout
		mostrar_pensamento(fala_viu_portal, 5.0)


# --- 3. PORTA DO BANHEIRO (FADE DE 5s COM SOM DE CHUVEIRO) ---
func interagir_porta_banheiro() -> void:
	if ocupada:
		return

	var barrado_porao: bool = GameManager.progression_flags.get("barrado_porao", false)
	var tomou_banho: bool = GameManager.progression_flags.get("tomou_banho_casa", false)

	if not barrado_porao:
		mostrar_pensamento("Não preciso tomar banho agora.", 2.5)
		return

	if tomou_banho:
		mostrar_pensamento("Já tomei banho.", 2.5)
		return

	ocupada = true
	var canvas := CanvasLayer.new()
	canvas.layer = 55
	add_child(canvas)

	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	canvas.add_child(fade)

	var lbl := Label.new()
	lbl.text = "Tomando banho..."
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.offset_left = -150
	lbl.offset_right = 150
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.modulate.a = 0.0
	canvas.add_child(lbl)

	var t_in := create_tween()
	t_in.set_parallel(true)
	t_in.tween_property(fade, "color:a", 1.0, 0.5)
	t_in.tween_property(lbl, "modulate:a", 1.0, 0.5)
	await t_in.finished

	if som_chuveiro:
		audio_sfx.stream = som_chuveiro
		audio_sfx.play()

	await get_tree().create_timer(5.0).timeout

	if audio_sfx.playing:
		var t_som := create_tween()
		t_som.tween_property(audio_sfx, "volume_db", -40.0, 0.4)
		await t_som.finished
		audio_sfx.stop()
		audio_sfx.volume_db = 0.0

	GameManager.progression_flags["tomou_banho_casa"] = true

	var t_out := create_tween()
	t_out.set_parallel(true)
	t_out.tween_property(fade, "color:a", 0.0, 0.6)
	t_out.tween_property(lbl, "modulate:a", 0.0, 0.4)
	await t_out.finished

	canvas.queue_free()
	ocupada = false
	mostrar_pensamento(fala_pos_banho, 4.5)


# --- 4. GATILHO AO DESCER AS ESCADAS APÓS O BANHO ---
func ao_descer_escadas_pos_banho() -> void:
	if not GameManager.progression_flags.get("tomou_banho_casa", false):
		return
	if GameManager.progression_flags.get("pensou_marcos_sumiu", false):
		return

	GameManager.progression_flags["pensou_marcos_sumiu"] = true
	if marcos_casa:
		marcos_casa.visible = false
		marcos_casa.process_mode = Node.PROCESS_MODE_DISABLED

	for fala in falas_desceu_sem_marcos:
		mostrar_pensamento(fala, 4.0)
		await get_tree().create_timer(4.3).timeout


# --- 5. ENTRAR NO PORTAL DO PORÃO -> SUBMUNDO ---
func entrar_no_portal_submundo(player: Player) -> void:
	if ocupada:
		return
	ocupada = true

	if cena_submundo != "":
		var canvas := CanvasLayer.new()
		canvas.layer = 60
		add_child(canvas)
		var fade := ColorRect.new()
		fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade.color = Color(0, 0, 0, 0)
		canvas.add_child(fade)
		if som_portal:
			audio_sfx.stream = som_portal
			audio_sfx.play()
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, 0.8)
		await tw.finished
		restaurar_iluminacao_mundo()
		GameManager.current_phase = GameManager.Phase.SUBMUNDO
		GameManager.change_scene_to(cena_submundo)
	elif ponto_submundo:
		GameManager.current_phase = GameManager.Phase.SUBMUNDO
		await _fazer_fade_teleporte(player, ponto_submundo, som_portal, 0.7)
		ocupada = false
	else:
		ocupada = false


# --- AUXILIARES DE CÂMERA, TELEPORTE E PENSAMENTOS ---
func _focar_camera_no_alvo(player: Player, alvo_pos: Vector3, duracao: float) -> void:
	if player == null:
		return
	if player.has_method("olhar_para_ponto"):
		await player.olhar_para_ponto(alvo_pos, duracao)


func _fazer_fade_teleporte(player: Player, destino: Marker3D, som: AudioStream, tempo_fade: float) -> void:
	if destino == null:
		return
	var canvas := CanvasLayer.new()
	canvas.layer = 55
	add_child(canvas)

	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	canvas.add_child(fade)

	if som:
		audio_sfx.stream = som
		audio_sfx.play()

	var t_in := create_tween()
	t_in.tween_property(fade, "color:a", 1.0, tempo_fade)
	await t_in.finished

	player.velocity = Vector3.ZERO
	player.global_position = destino.global_position
	player.global_rotation = Vector3(0.0, destino.global_rotation.y, 0.0)

	await get_tree().create_timer(0.15).timeout

	var t_out := create_tween()
	t_out.tween_property(fade, "color:a", 0.0, tempo_fade)
	await t_out.finished
	canvas.queue_free()


func mostrar_pensamento(texto: String, duracao: float = 4.0) -> void:
	if is_instance_valid(tween_pensamento):
		tween_pensamento.kill()

	label_pensamento.text = texto
	painel_pensamento.visible = true
	painel_pensamento.modulate.a = 0.0

	tween_pensamento = create_tween()
	tween_pensamento.tween_property(painel_pensamento, "modulate:a", 1.0, 0.25)
	tween_pensamento.tween_interval(duracao)
	tween_pensamento.tween_property(painel_pensamento, "modulate:a", 0.0, 0.4)
	tween_pensamento.tween_callback(func(): painel_pensamento.visible = false)


func _criar_hud_pensamento() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 16
	add_child(canvas)

	painel_pensamento = PanelContainer.new()
	painel_pensamento.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	painel_pensamento.offset_left = -360
	painel_pensamento.offset_right = 360
	painel_pensamento.offset_top = -155
	painel_pensamento.offset_bottom = -95
	painel_pensamento.visible = false
	painel_pensamento.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.06, 0.09, 0.78)
	estilo.corner_radius_top_left = 8
	estilo.corner_radius_top_right = 8
	estilo.corner_radius_bottom_left = 8
	estilo.corner_radius_bottom_right = 8
	estilo.content_margin_left = 18
	estilo.content_margin_right = 18
	estilo.content_margin_top = 10
	estilo.content_margin_bottom = 10
	painel_pensamento.add_theme_stylebox_override("panel", estilo)
	canvas.add_child(painel_pensamento)

	label_pensamento = Label.new()
	label_pensamento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_pensamento.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_pensamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_pensamento.add_theme_font_size_override("font_size", 18)
	label_pensamento.add_theme_color_override("font_color", Color("#E6ECFF"))
	painel_pensamento.add_child(label_pensamento)
