class_name UIStyle
extends RefCounted

static func create_pastel_theme() -> Theme:
	var theme := Theme.new()
	var font := load("res://assets/ui/NotoSansTC-Bold.ttf") as FontFile
	if font:
		# v7：內建彩色 emoji 字型（只含遊戲用到的 27 個符號，約 50KB）
		# 網頁版讀不到系統字型，舊版的 emoji 在瀏覽器裡會變成方框
		var fallbacks: Array[Font] = []
		var bundled_emoji := load("res://assets/ui/NotoColorEmoji-subset.ttf") as FontFile
		if bundled_emoji:
			fallbacks.append(bundled_emoji)
		var emoji_fallback := SystemFont.new()
		emoji_fallback.font_names = PackedStringArray([
			"Segoe UI Emoji", "Apple Color Emoji", "Noto Color Emoji", "Symbola"
		])
		fallbacks.append(emoji_fallback)
		font.fallbacks = fallbacks
		theme.default_font = font
	theme.default_font_size = 28

	# Default candy button style
	theme.set_stylebox("normal", "Button", make_pill_box(Color("#ff8ec6"), Color("#764866"), 28))
	theme.set_stylebox("hover", "Button", make_pill_box(Color("#ffa4d2"), Color("#764866"), 28))
	theme.set_stylebox("pressed", "Button", make_pill_box(Color("#e872ae"), Color("#764866"), 28))
	theme.set_stylebox("disabled", "Button", make_pill_box(Color("#d8c8dc"), Color("#9a88a2"), 28))
	theme.set_color("font_color", "Button", Color.WHITE)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color(1.0, 0.96, 0.9))
	theme.set_color("font_outline_color", "Button", Color("#6a3d66"))
	theme.set_constant("outline_size", "Button", 5)

	theme.set_color("font_color", "Label", Color("#5c345a"))
	theme.set_stylebox("panel", "PanelContainer", make_panel_box(Color(1.0, 0.97, 0.99, 0.92), Color("#e6a4cc"), 26))
	return theme

static func make_pill_box(bg: Color, border: Color, radius: int = 28) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.45, 0.25, 0.45, 0.22)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	return sb

static func make_panel_box(bg: Color, border: Color, radius: int = 24) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func style_candy_button(btn: Button, bg: Color, border: Color = Color("#724268")) -> void:
	btn.add_theme_stylebox_override("normal", make_pill_box(bg, border, 30))
	btn.add_theme_stylebox_override("hover", make_pill_box(bg.lightened(0.08), border, 30))
	btn.add_theme_stylebox_override("pressed", make_pill_box(bg.darkened(0.10), border, 30))

static func rarity_color(r: ClothingItem.Rarity) -> Color:
	match r:
		ClothingItem.Rarity.SSR:
			return Color("#ffe28a")
		ClothingItem.Rarity.SR:
			return Color("#e6b8ff")
		_:
			return Color("#bde2ff")
