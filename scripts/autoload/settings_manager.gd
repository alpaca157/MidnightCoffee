extends Node

const SETTINGS_PATH: String = "user://settings.cfg"

# Valores padrão
var master_volume: float = 1.0
var music_volume: float = 0.85
var ambience_volume: float = 0.9
var characters_volume: float = 1.0

var mouse_sensitivity: float = 0.003
var invert_y: bool = false
var camera_fov: float = 75.0
var dialogue_size: int = 1 # 0 = Pequeno, 1 = Médio, 2 = Grande

var fullscreen: bool = true
var vsync_enabled: bool = true
var quality_preset: int = 1 # 0 = Baixa, 1 = Média, 2 = Alta


func _ready() -> void:
	load_settings()
	apply_all_settings()


func apply_all_settings() -> void:
	set_bus_volume("Master", master_volume)
	set_bus_volume("Music", music_volume)
	set_bus_volume("Ambience", ambience_volume)
	set_bus_volume("Characters", characters_volume)
	set_bus_volume("SFX", master_volume)
	apply_video_settings()


func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	var clamped: float = clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(clamped, 0.0001)))


func get_dialogue_font_size() -> int:
	match dialogue_size:
		0:
			return 18 # Pequeno
		2:
			return 28 # Grande
		_:
			return 22 # Médio


func apply_video_settings() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)

	var viewport_rid: RID = get_viewport().get_viewport_rid()
	match quality_preset:
		0: # Baixa
			RenderingServer.viewport_set_msaa_3d(viewport_rid, RenderingServer.VIEWPORT_MSAA_DISABLED)
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		1: # Média
			RenderingServer.viewport_set_msaa_3d(viewport_rid, RenderingServer.VIEWPORT_MSAA_2X)
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		2: # Alta
			RenderingServer.viewport_set_msaa_3d(viewport_rid, RenderingServer.VIEWPORT_MSAA_4X)
			RenderingServer.directional_shadow_atlas_set_size(4096, true)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "ambience_volume", ambience_volume)
	config.set_value("audio", "characters_volume", characters_volume)

	config.set_value("gameplay", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("gameplay", "invert_y", invert_y)
	config.set_value("gameplay", "camera_fov", camera_fov)
	config.set_value("gameplay", "dialogue_size", dialogue_size)

	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("video", "vsync_enabled", vsync_enabled)
	config.set_value("video", "quality_preset", quality_preset)
	config.save(SETTINGS_PATH)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return

	master_volume = config.get_value("audio", "master_volume", 1.0)
	music_volume = config.get_value("audio", "music_volume", 0.85)
	ambience_volume = config.get_value("audio", "ambience_volume", 0.9)
	characters_volume = config.get_value("audio", "characters_volume", 1.0)

	mouse_sensitivity = config.get_value("gameplay", "mouse_sensitivity", 0.003)
	invert_y = config.get_value("gameplay", "invert_y", false)
	camera_fov = config.get_value("gameplay", "camera_fov", 75.0)
	dialogue_size = config.get_value("gameplay", "dialogue_size", 1)

	fullscreen = config.get_value("video", "fullscreen", true)
	vsync_enabled = config.get_value("video", "vsync_enabled", true)
	quality_preset = config.get_value("video", "quality_preset", 1)
