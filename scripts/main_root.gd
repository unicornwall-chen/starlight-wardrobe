extends Control

const SCENES := {
	"dress_up": "res://scenes/dress_up_room.tscn",
	"gacha": "res://scenes/gacha_room.tscn",
	"studio": "res://scenes/photo_studio.tscn",
	"album": "res://scenes/album_gallery.tscn",
}

var _scene_holder: Control
var _fade_rect: ColorRect
var _top_panel: PanelContainer
var _title_label: Label
var _coin_label: Label
var _dust_label: Label
var _free_label: Label
var _current_scene: Node = null
var _is_switching: bool = false

func _ready() -> void:
	theme = UIStyle.create_pastel_theme()
	_auto_fit_desktop_window()
	_build_shell()
	SaveManager.currency_changed.connect(_update_top_bar)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_update_top_bar(SaveManager.star_coins, SaveManager.stardust, SaveManager.free_pulls)
	_on_viewport_resized()
	switch_to("dress_up")

	# v7.4：每秒檢查免費開箱補充
	var regen_timer := Timer.new()
	regen_timer.wait_time = 1.0
	regen_timer.autostart = true
	regen_timer.timeout.connect(SaveManager.tick_free_pulls)
	add_child(regen_timer)

## 電腦端啟動時自動依螢幕可用高度調整視窗大小並置中（不影響網頁版與手機滿版）
func _auto_fit_desktop_window() -> void:
	if OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return
	var screen_idx: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var target_h: int = int(usable.size.y * 0.88)
	var target_w: int = int(target_h * 9.0 / 16.0)
	if target_w > int(usable.size.x * 0.90):
		target_w = int(usable.size.x * 0.90)
		target_h = int(target_w * 16.0 / 9.0)
	DisplayServer.window_set_size(Vector2i(target_w, target_h))
	var pos := usable.position + (usable.size - Vector2i(target_w, target_h)) / 2
	DisplayServer.window_set_position(pos)

func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#f6d9f2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_scene_holder = Control.new()
	_scene_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene_holder.offset_top = 104
	add_child(_scene_holder)

	_top_panel = PanelContainer.new()
	_top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_panel.offset_bottom = 104
	_top_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color("#fff1fa"), Color("#e89fd0"), 0))
	add_child(_top_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	_top_panel.add_child(hbox)

	_title_label = Label.new()
	_title_label.text = "✨ 星光夢幻衣櫥"
	_title_label.add_theme_font_size_override("font_size", 38)
	_title_label.add_theme_color_override("font_color", Color.WHITE)
	_title_label.add_theme_color_override("font_outline_color", Color("#7c4680"))
	_title_label.add_theme_constant_override("outline_size", 9)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(_title_label)

	_coin_label = _make_badge("⭐ 0", Color("#fff6d1"), Color("#e2ad42"))
	hbox.add_child(_coin_label.get_parent())

	_dust_label = _make_badge("✨ 0/3", Color("#f6e4ff"), Color("#b274d8"))
	hbox.add_child(_dust_label.get_parent())

	_free_label = _make_badge("🎁 0", Color("#ffe0ee"), Color("#e274a8"))
	hbox.add_child(_free_label.get_parent())

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(1.0, 0.94, 0.99, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade_rect)

func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	var vp_size: Vector2 = get_viewport_rect().size
	var is_compact: bool = vp_size.x < 920.0
	var header_h: float = 92.0 if is_compact else 104.0
	_top_panel.offset_bottom = header_h
	_scene_holder.offset_top = header_h
	_title_label.add_theme_font_size_override("font_size", 30 if is_compact else 38)
	var badge_fs: int = 22 if is_compact else 28
	_coin_label.add_theme_font_size_override("font_size", badge_fs)
	_dust_label.add_theme_font_size_override("font_size", badge_fs)
	_free_label.add_theme_font_size_override("font_size", badge_fs)

func _make_badge(initial_text: String, bg: Color, border: Color) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.make_pill_box(bg, border, 22))
	var lbl := Label.new()
	lbl.text = initial_text
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color("#5e345c"))
	p.add_child(lbl)
	return lbl

func _update_top_bar(coins: int, dust: int, free_p: int) -> void:
	_coin_label.text = "⭐ %d" % coins
	_dust_label.text = "✨ %d/%d" % [dust, SaveManager.STARDUST_EXCHANGE_COST]
	_free_label.text = "🎁 %d" % free_p

func switch_to(scene_key: String) -> void:
	if not SCENES.has(scene_key) or _is_switching:
		return
	_is_switching = true
	SfxManager.play("click")
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.14)
	await tw.finished

	if _current_scene:
		_current_scene.queue_free()
		_current_scene = null

	var packed := load(SCENES[scene_key]) as PackedScene
	if packed:
		_current_scene = packed.instantiate()
		if _current_scene.has_method("setup_router"):
			_current_scene.setup_router(self)
		_scene_holder.add_child(_current_scene)

	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.18)
	await tw2.finished
	_is_switching = false
