extends Control

const CHARACTER_RIG_SCENE := preload("res://scenes/character_rig.tscn")

var _router: Node = null
var _stage: Control
var _rig: CharacterRig
var _selected_category: ClothingItem.Category = ClothingItem.Category.HAIR
var _wardrobe_panel: PanelContainer
var _left_scroll: ScrollContainer
var _grid: GridContainer
var _cat_buttons: Dictionary = {}
var _toast_label: Label
var _toast_tween: Tween

const CATEGORY_NAMES := {
	ClothingItem.Category.HAIR: "髮型",
	ClothingItem.Category.DRESS: "禮服",
	ClothingItem.Category.SHOES: "鞋襪",
	ClothingItem.Category.WINGS: "背飾",  # 翅膀＋大蝴蝶結
	ClothingItem.Category.ACCESSORY: "頭飾",
	ClothingItem.Category.NECKLACE: "項鍊",
	ClothingItem.Category.HANDHELD: "手持",
}

func setup_router(router: Node) -> void:
	_router = router

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	SaveManager.outfit_changed.connect(func(_k, _id): _refresh_wardrobe())
	resized.connect(_update_responsive_layout)
	_stage.resized.connect(_fit_character_to_stage)
	_refresh_wardrobe()
	call_deferred("_update_responsive_layout")

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/studio/backgrounds/bg_sakura.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_row := HBoxContainer.new()
	main_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_row.offset_left = 12
	main_row.offset_right = -12
	main_row.offset_top = 10
	main_row.offset_bottom = -124
	main_row.add_theme_constant_override("separation", 8)
	add_child(main_row)

	# 1. Left Category Column (Compact width to maximize center character showcase!)
	_left_scroll = ScrollContainer.new()
	_left_scroll.custom_minimum_size = Vector2(122, 0)
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_scroll.z_index = 2
	main_row.add_child(_left_scroll)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 9)
	_left_scroll.add_child(left_col)

	for cat in CATEGORY_NAMES:
		var btn := Button.new()
		btn.text = CATEGORY_NAMES[cat]
		btn.custom_minimum_size = Vector2(110, 68)
		btn.add_theme_font_size_override("font_size", 24)
		btn.pressed.connect(_on_select_category.bind(cat))
		left_col.add_child(btn)
		_cat_buttons[cat] = btn

	var sep := HSeparator.new()
	left_col.add_child(sep)

	for pair in [["😊微笑", "smile"], ["😉眨眼", "blink"], ["🤩星星", "star"]]:
		var ebtn := Button.new()
		ebtn.text = pair[0]
		ebtn.custom_minimum_size = Vector2(110, 58)
		ebtn.add_theme_font_size_override("font_size", 22)
		UIStyle.style_candy_button(ebtn, Color("#c79ef8"))
		ebtn.pressed.connect(func():
			SfxManager.play("equip")
			SaveManager.set_expression(pair[1])
		)
		left_col.add_child(ebtn)

	# 2. Center Hero Character Showcase (Large scale, full head-to-toe visibility!)
	_stage = Control.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = false
	main_row.add_child(_stage)

	_rig = CHARACTER_RIG_SCENE.instantiate()
	_stage.add_child(_rig)

	# 提示文字改放在頂部，絕不遮擋角色雙腳！
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 6
	_toast_label.z_index = 5
	_toast_label.add_theme_font_size_override("font_size", 26)
	_toast_label.add_theme_color_override("font_color", Color.WHITE)
	_toast_label.add_theme_color_override("font_outline_color", Color("#7c4680"))
	_toast_label.add_theme_constant_override("outline_size", 8)
	_stage.add_child(_toast_label)

	# 3. Right Wardrobe Panel (Sleek semi-translucent glass panel so character stands out!)
	_wardrobe_panel = PanelContainer.new()
	_wardrobe_panel.custom_minimum_size = Vector2(288, 0)
	_wardrobe_panel.z_index = 2
	_wardrobe_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color(1.0, 0.94, 0.99, 0.84), Color("#d48ec8"), 26))
	main_row.add_child(_wardrobe_panel)

	var w_vbox := VBoxContainer.new()
	w_vbox.add_theme_constant_override("separation", 10)
	_wardrobe_panel.add_child(w_vbox)

	var w_title := Label.new()
	w_title.text = "👗 衣櫥配件"
	w_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_title.add_theme_font_size_override("font_size", 28)
	w_vbox.add_child(w_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w_vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	var dice_btn := Button.new()
	dice_btn.text = "🎲 隨機搭配"
	dice_btn.custom_minimum_size = Vector2(0, 68)
	dice_btn.add_theme_font_size_override("font_size", 24)
	UIStyle.style_candy_button(dice_btn, Color("#7cc8ff"))
	dice_btn.pressed.connect(_on_random_outfit)
	w_vbox.add_child(dice_btn)

	# Bottom Navigation Bar
	var bottom_bar := HBoxContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_left = 20
	bottom_bar.offset_right = -20
	bottom_bar.offset_top = -112
	bottom_bar.offset_bottom = -14
	bottom_bar.z_index = 3
	bottom_bar.add_theme_constant_override("separation", 16)
	add_child(bottom_bar)

	var btn_gacha := Button.new()
	btn_gacha.text = "🎁 盲盒開箱"
	btn_gacha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_candy_button(btn_gacha, Color("#ff7eb6"))
	btn_gacha.pressed.connect(func(): if _router: _router.switch_to("gacha"))
	bottom_bar.add_child(btn_gacha)

	var btn_studio := Button.new()
	btn_studio.text = "📷 封面拍照"
	btn_studio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_candy_button(btn_studio, Color("#b684f8"))
	btn_studio.pressed.connect(func(): if _router: _router.switch_to("studio"))
	bottom_bar.add_child(btn_studio)

	var btn_album := Button.new()
	btn_album.text = "📂 夢幻相冊"
	btn_album.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_candy_button(btn_album, Color("#7cc4f8"))
	btn_album.pressed.connect(func(): if _router: _router.switch_to("album"))
	bottom_bar.add_child(btn_album)

func _update_responsive_layout() -> void:
	var w: float = size.x
	if w >= 1680.0:
		_wardrobe_panel.custom_minimum_size.x = 500.0
		if _grid.columns != 3:
			_grid.columns = 3
	elif w >= 1220.0:
		_wardrobe_panel.custom_minimum_size.x = 390.0
		if _grid.columns != 2:
			_grid.columns = 2
	else:
		_wardrobe_panel.custom_minimum_size.x = clampf(w * 0.27, 256.0, 310.0)
		if _grid.columns != 2:
			_grid.columns = 2
	call_deferred("_fit_character_to_stage")

func _fit_character_to_stage() -> void:
	if _rig == null or _stage == null:
		return
	var st: Vector2 = _stage.size
	if st.x <= 10.0 or st.y <= 10.0:
		return
	# 角色從頭頂皇冠 (y≈208) 到鞋底 (y≈1867) 全高約 1660px，主體寬約 740px（翅膀可自然延伸於半透明側欄後方）
	var sy: float = (st.y * 0.94) / 1680.0
	var sx: float = (st.x * 1.04) / 740.0
	var s: float = clampf(minf(sx, sy), 0.48, 1.15)
	# 視覺重心補償 (+42px * s)，確保從皇冠頂到鞋底完整居中不切頭不切腳！
	_rig.position = Vector2(st.x * 0.5, st.y * 0.5 + 42.0 * s)
	_rig.set_adaptive_scale(Vector2(s, s))

func _on_select_category(cat: ClothingItem.Category) -> void:
	SfxManager.play("click")
	_selected_category = cat
	_refresh_wardrobe()

func _refresh_wardrobe() -> void:
	for cat in _cat_buttons:
		var is_sel: bool = (cat == _selected_category)
		UIStyle.style_candy_button(_cat_buttons[cat], Color("#ff74b4") if is_sel else Color("#f8b6d8"))

	for child in _grid.get_children():
		child.queue_free()

	var items := ItemDatabase.get_items_by_category(_selected_category)
	for item in items:
		_grid.add_child(_create_item_card(item))

func _create_item_card(item: ClothingItem) -> Control:
	var unlocked := SaveManager.unlocked_ids.has(item.id)
	var equipped: bool = SaveManager.current_outfit.get(item.get_category_key(), "") == item.id
	var is_new := SaveManager.new_item_ids.has(item.id)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(112, 164)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col := Color("#ff5c9c") if equipped else Color("#8a5888")
	var bg_col := UIStyle.rarity_color(item.rarity) if unlocked else Color("#dfd4e2")
	UIStyle.style_candy_button(btn, bg_col, border_col)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 6
	vbox.offset_right = -6
	vbox.offset_top = 6
	vbox.offset_bottom = -6
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vbox)

	var top_lbl := Label.new()
	top_lbl.text = item.get_rarity_name() + (" NEW" if is_new else (" ✔" if equipped else (" 🔒" if not unlocked else "")))
	top_lbl.add_theme_font_size_override("font_size", 18)
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_lbl)

	var icon := TextureRect.new()
	icon.texture = item.icon_texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon.modulate = Color.WHITE if unlocked else Color(0.55, 0.50, 0.58, 0.7)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = item.item_name
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	btn.pressed.connect(func():
		if unlocked:
			SfxManager.play("equip")
			SaveManager.equip_item(item)
			var now_eq: bool = SaveManager.current_outfit.get(item.get_category_key(), "") == item.id
			_show_toast(("已穿戴：%s ✨" if now_eq else "已取下：%s") % item.item_name)
		else:
			SfxManager.play("click")
			_show_toast("尚未解鎖「%s」，快去盲盒開箱抽出來吧！🎁" % item.item_name)
	)
	return btn

func _on_random_outfit() -> void:
	SfxManager.play("equip")
	for cat in CATEGORY_NAMES:
		var owned := ItemDatabase.get_items_by_category(cat).filter(
			func(i: ClothingItem) -> bool: return SaveManager.unlocked_ids.has(i.id)
		)
		if not owned.is_empty():
			SaveManager.equip_item(owned.pick_random(), false)  # v7：不會把已穿的配件脫掉
	_show_toast("✨ 隨機夢幻穿搭完成！")

func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.modulate.a = 1.0
	# v7：提示 2 秒後淡出
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
