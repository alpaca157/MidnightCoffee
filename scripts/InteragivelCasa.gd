class_name InteragivelCasa
extends Area3D

enum TipoObjeto {
	PORTA_ENTRADA_CASA,
	PORTA_PORAO,
	PORTA_BANHEIRO,
	PORTA_CLOSET_SO_TEXTO,
	CAMA_QUARTO,
	PORTAL_SUBMUNDO
}

@export var tipo: TipoObjeto = TipoObjeto.PORTA_ENTRADA_CASA
@export var gerenciador_casa: EventosCasa


func _ready() -> void:
	monitoring = false
	monitorable = true


func obter_prompt() -> String:
	match tipo:
		TipoObjeto.PORTA_ENTRADA_CASA:
			return "[E] Entrar na casa"
		TipoObjeto.PORTA_PORAO:
			return "[E] Porta do porão"
		TipoObjeto.PORTA_BANHEIRO:
			var barrado: bool = GameManager.progression_flags.get("barrado_porao", false)
			var tomou_banho: bool = GameManager.progression_flags.get("tomou_banho_casa", false)
			if barrado and not tomou_banho:
				return "[E] Tomar banho"
			return "Banheiro"
		TipoObjeto.PORTA_CLOSET_SO_TEXTO:
			return "Closet"
		TipoObjeto.CAMA_QUARTO:
			return "[E] Dormir"
		TipoObjeto.PORTAL_SUBMUNDO:
			return "[E] Entrar no portal"
	return ""


func interagir() -> void:
	if gerenciador_casa == null:
		gerenciador_casa = get_tree().current_scene.find_child("CasaManager", true, false) as EventosCasa
	if gerenciador_casa == null:
		return

	var player := get_tree().get_first_node_in_group("player") as Player

	match tipo:
		TipoObjeto.PORTA_ENTRADA_CASA:
			if player:
				gerenciador_casa.entrar_na_casa(player)
		TipoObjeto.PORTA_PORAO:
			if player:
				gerenciador_casa.interagir_porta_porao(player)
		TipoObjeto.PORTA_BANHEIRO:
			gerenciador_casa.interagir_porta_banheiro()
		TipoObjeto.PORTA_CLOSET_SO_TEXTO:
			pass
		TipoObjeto.CAMA_QUARTO:
			gerenciador_casa.mostrar_pensamento(gerenciador_casa.fala_cama_antes_banho, 4.5)
		TipoObjeto.PORTAL_SUBMUNDO:
			if player:
				gerenciador_casa.entrar_no_portal_submundo(player)
