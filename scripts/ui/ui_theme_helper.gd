class_name UIThemeHelper
extends RefCounted

static func style_coffee_button(btn: Button, font_size: int = 20) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#DFB775")
	normal.corner_radius_top_left = 8
	normal.corner_radius_top_right = 8
	normal.corner_radius_bottom_left = 8
	normal.corner_radius_bottom_right = 8
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate()
	hover.bg_color = Color("#ECCB92")

	var pressed := normal.duplicate()
	pressed.bg_color = Color("#C49A55")

	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.45, 0.38, 0.28, 0.55)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color("#1C130C"))
	btn.add_theme_color_override("font_hover_color", Color("#120B06"))
	btn.add_theme_color_override("font_pressed_color", Color("#120B06"))
	btn.add_theme_color_override("font_disabled_color", Color(0.85, 0.80, 0.72, 0.5))
	btn.add_theme_font_size_override("font_size", font_size)


static func style_dark_panel(panel: PanelContainer) -> void:
	var box := StyleBoxFlat.new()

	box.bg_color = Color(0.08, 0.06, 0.05, 0.74)
	box.border_color = Color(0.87, 0.72, 0.46, 0.45)
	box.border_width_left = 2
	box.border_width_top = 2
	box.border_width_right = 2
	box.border_width_bottom = 2
	box.corner_radius_top_left = 16
	box.corner_radius_top_right = 16
	box.corner_radius_bottom_left = 16
	box.corner_radius_bottom_right = 16
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	box.shadow_size = 18
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 24
	box.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", box)
