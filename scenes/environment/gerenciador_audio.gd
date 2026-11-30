extends Node

@onready var som_rua: AudioStreamPlayer = $SomRua
@onready var som_cafeteria: AudioStreamPlayer = $SomCafeteria

@export var volume_rua_db: float = -6.0
@export var volume_cafeteria_db: float = -4.0
@export var tempo_transicao: float = 1.2

var tween_audio: Tween


func _ready() -> void:
	som_rua.volume_db = volume_rua_db
	som_cafeteria.volume_db = -80.0
	if not som_rua.playing:
		som_rua.play()
	if not som_cafeteria.playing:
		som_cafeteria.play()


func _on_area_cafeteria_body_entered(body: Node3D) -> void:
	if body is Player:
		_trocar_ambiente(true)


func _on_area_cafeteria_body_exited(body: Node3D) -> void:
	if body is Player:
		_trocar_ambiente(false)


func _trocar_ambiente(dentro_cafeteria: bool) -> void:
	if tween_audio:
		tween_audio.kill()

	tween_audio = create_tween().set_parallel(true)
	if dentro_cafeteria:
		tween_audio.tween_property(som_rua, "volume_db", -80.0, tempo_transicao)
		tween_audio.tween_property(som_cafeteria, "volume_db", volume_cafeteria_db, tempo_transicao)
	else:
		tween_audio.tween_property(som_cafeteria, "volume_db", -80.0, tempo_transicao)
		tween_audio.tween_property(som_rua, "volume_db", volume_rua_db, tempo_transicao)
