extends Area3D
func obter_prompt() -> String:
	return get_parent().obter_prompt() if get_parent().has_method("obter_prompt") else ""
func interagir() -> void:
	if get_parent().has_method("interagir"):
		get_parent().interagir()
