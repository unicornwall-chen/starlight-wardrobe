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
var _left_panel: PanelContainer
var _wardrobe_title: Label
var _expr_buttons: Dictionary = {}
var _quest_bar: PanelContainer
var _quest_label: Label
var _quest_btn: Button
var _collapse_btn: Button
var _menus_collapsed: bool = false

# v7.1：分類按鈕加上圖示，小朋友不識字也看得懂
const CATEGORY_ICONS := {
	ClothingItem.Category.HAIR: "💇",
	ClothingItem.Category.DRESS: "👗",
	ClothingItem.Category.SHOES: "👠",
	ClothingItem.Category.WINGS: "🦋",
	ClothingItem.Category.ACCESSORY: "👑",
	ClothingItem.Category.NECKLACE: "📿",
	ClothingItem.Category.HANDHELD: "👜",
}
# 側欄要蓋在角色上方（角色圖層 z 最高到 95）
const PANEL_Z := 200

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

	# 1. Left Category Column（v7.1：實心面板＋圖示按鈕，選中狀態更明顯）
	_left_panel = PanelContainer.new()
	_left_panel.z_index = PANEL_Z
	_left_panel.custom_minimum_size = Vector2(146, 0)
	_left_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color(1.0, 0.95, 0.99, 0.94), Color("#d48ec8"), 24))
	main_row.add_child(_left_panel)

	_left_scroll = ScrollContainer.new()
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_panel.add_child(_left_scroll)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	_left_scroll.add_child(left_col)

	for cat in CATEGORY_NAMES:
		var btn := Button.new()
		btn.text = "%s\n%s" % [CATEGORY_ICONS[cat], CATEGORY_NAMES[cat]]
		btn.custom_minimum_size = Vector2(112, 100)
		btn.add_theme_font_size_override("font_size", 26)
		UIStyle.enable_drag_scroll(btn)
		btn.pressed.connect(func():
			if UIStyle.was_tap(btn):
				_on_select_category(cat)
		)
		left_col.add_child(btn)
		_cat_buttons[cat] = btn

	var expr_title := Label.new()
	expr_title.text = "表情"
	expr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expr_title.add_theme_font_size_override("font_size", 22)
	expr_title.add_theme_color_override("font_color", Color("#8a4a84"))
	left_col.add_child(expr_title)

	for pair in [["😊", "smile"], ["😉", "blink"], ["🤩", "star"]]:
		var ebtn := Button.new()
		ebtn.text = pair[0]
		ebtn.custom_minimum_size = Vector2(112, 70)
		ebtn.add_theme_font_size_override("font_size", 38)
		UIStyle.enable_drag_scroll(ebtn)
		ebtn.pressed.connect(func():
			if not UIStyle.was_tap(ebtn):
				return
			SfxManager.play("equip")
			SaveManager.set_expression(pair[1])
			_refresh_expr_buttons()
		)
		left_col.add_child(ebtn)
		_expr_buttons[pair[1]] = ebtn

	# 2. Center Hero Character Showcase (Large scale, full head-to-toe visibility!)
	_stage = Control.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = false
	main_row.add_child(_stage)

	_rig = CHARACTER_RIG_SCENE.instantiate()
	_stage.add_child(_rig)

	# v7.2：任務進度條（換衣服時即時更新）
	_quest_bar = PanelContainer.new()
	_quest_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_quest_bar.offset_left = 6
	_quest_bar.offset_right = -96   # 右上角留給「收起選單」按鈕
	_quest_bar.offset_top = 4
	_quest_bar.z_index = PANEL_Z
	_quest_bar.add_theme_stylebox_override("panel", UIStyle.make_tile_box(Color(1.0, 0.98, 0.88, 0.95), Color("#f0b429"), 3, 18, 8))
	_stage.add_child(_quest_bar)
	var qrow := VBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	_quest_bar.add_child(qrow)
	_quest_label = Label.new()
	_quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.add_theme_font_size_override("font_size", 22)
	_quest_label.add_theme_color_override("font_color", Color("#7a4a12"))
	_quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qrow.add_child(_quest_label)
	# v7.3：一鍵穿搭／去拍照
	_quest_btn = Button.new()
	_quest_btn.custom_minimum_size = Vector2(0, 56)
	_quest_btn.add_theme_font_size_override("font_size", 22)
	_quest_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quest_btn.pressed.connect(_on_quest_button)
	qrow.add_child(_quest_btn)

	# v7.3：收起／展開左右選單，讓角色畫面更大更漂亮
	_collapse_btn = Button.new()
	_collapse_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_collapse_btn.offset_left = -84
	_collapse_btn.offset_right = -4
	_collapse_btn.offset_top = 4
	_collapse_btn.offset_bottom = 84
	_collapse_btn.z_index = PANEL_Z
	_collapse_btn.add_theme_font_size_override("font_size", 20)
	_collapse_btn.pressed.connect(_toggle_menus)
	_stage.add_child(_collapse_btn)
	_update_collapse_btn()

	# 提示文字改放在頂部，絕不遮擋角色雙腳！
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 150
	_toast_label.z_index = PANEL_Z
	_toast_label.add_theme_font_size_override("font_size", 26)
	_toast_label.add_theme_color_override("font_color", Color.WHITE)
	_toast_label.add_theme_color_override("font_outline_color", Color("#7c4680"))
	_toast_label.add_theme_constant_override("outline_size", 8)
	_stage.add_child(_toast_label)

	# 3. Right Wardrobe Panel (Sleek semi-translucent glass panel so character stands out!)
	_wardrobe_panel = PanelContainer.new()
	_wardrobe_panel.custom_minimum_size = Vector2(300, 0)
	_wardrobe_panel.z_index = PANEL_Z
	_wardrobe_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color(1.0, 0.95, 0.99, 0.94), Color("#d48ec8"), 26))
	main_row.add_child(_wardrobe_panel)

	var w_vbox := VBoxContainer.new()
	w_vbox.add_theme_constant_override("separation", 10)
	_wardrobe_panel.add_child(w_vbox)

	_wardrobe_title = Label.new()
	_wardrobe_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wardrobe_title.add_theme_font_size_override("font_size", 28)
	_wardrobe_title.add_theme_color_override("font_color", Color("#6b3466"))
	w_vbox.add_child(_wardrobe_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w_vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 12)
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
	bottom_bar.z_index = PANEL_Z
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
		_wardrobe_panel.custom_minimum_size.x = clampf(w * 0.30, 280.0, 340.0)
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

func _refresh_quest_bar() -> void:
	var q := ItemDatabase.get_active_quest()
	if q == null:
		_quest_label.text = "🏆 穿搭任務全部完成！" + ("\n📷 這套是新造型，拍照 +%d ⭐" % SaveManager.NEW_STYLE_REWARD if SaveManager.is_new_style() else "\n換件衣服就是新造型，拍照 +%d ⭐" % SaveManager.NEW_STYLE_REWARD)
		_quest_btn.visible = false
		return
	_quest_btn.visible = true
	var worn := ItemDatabase.get_worn_items()
	var go_photo := q.is_photo_only() or q.is_satisfied(worn)
	if q.is_photo_only():
		_quest_label.text = "🌟 任務：%s（+%d ⭐）" % [q.title, q.reward_coins]
	elif q.is_satisfied(worn):
		_quest_label.text = "✅ %s 達成！拍照就能領 %d ⭐" % [q.progress_text(worn), q.reward_coins]
	else:
		_quest_label.text = "🌟 任務：%s（%s）　有🌟的衣服每件 +1" % [q.title, q.progress_text(worn)]
	# v7.4：提示新造型拍照也能拿星星
	if SaveManager.is_new_style():
		_quest_label.text += "\n📷 這套是新造型，拍照 +%d ⭐" % SaveManager.NEW_STYLE_REWARD
	_quest_btn.text = "📷 去拍照領獎" if go_photo else "✨ 一鍵穿搭"
	UIStyle.style_candy_button(_quest_btn, Color("#ff68aa") if go_photo else Color("#f0a020"))

func _on_quest_button() -> void:
	var q := ItemDatabase.get_active_quest()
	if q == null:
		return
	if q.is_photo_only() or q.is_satisfied(ItemDatabase.get_worn_items()):
		if _router:
			_router.switch_to("studio")
		return
	SfxManager.play("equip")
	var r := ItemDatabase.auto_dress_for_quest()
	_refresh_wardrobe()
	if int(r["missing"]) <= 0:
		_show_toast("✨ 穿好了！任務達成，去拍照領 %d ⭐" % q.reward_coins, 3.5)
	elif int(r["equipped"]) > 0:
		_show_toast("✨ 已穿上 %d 件，還差 %d 件\n%s" % [r["equipped"], r["missing"], r["hint"]], 5.0)
	else:
		_show_toast("還差 %d 件 🌟 衣服\n%s" % [r["missing"], r["hint"]], 5.0)

func _toggle_menus() -> void:
	SfxManager.play("click")
	_menus_collapsed = not _menus_collapsed
	_left_panel.visible = not _menus_collapsed
	_wardrobe_panel.visible = not _menus_collapsed
	_quest_bar.visible = not _menus_collapsed
	_update_collapse_btn()
	call_deferred("_fit_character_to_stage")

func _update_collapse_btn() -> void:
	_collapse_btn.text = "👗\n選單" if _menus_collapsed else "🙈\n收起"
	UIStyle.style_tile_button(_collapse_btn, _menus_collapsed)

func _refresh_wardrobe() -> void:
	_refresh_quest_bar()
	var aq := ItemDatabase.get_active_quest()
	for cat in _cat_buttons:
		UIStyle.style_tile_button(_cat_buttons[cat], cat == _selected_category)
		# 這個分類裡有「已擁有且算任務」的衣服 → 按鈕加🌟
		var has_quest_item := false
		if aq != null:
			for it in ItemDatabase.get_items_by_category(cat):
				if SaveManager.unlocked_ids.has(it.id) and aq.item_counts(it):
					has_quest_item = true
					break
		_cat_buttons[cat].text = "%s\n%s%s" % [CATEGORY_ICONS[cat], CATEGORY_NAMES[cat], "🌟" if has_quest_item else ""]
	_refresh_expr_buttons()

	for child in _grid.get_children():
		child.queue_free()

	var items := ItemDatabase.get_items_by_category(_selected_category)
	var owned := 0
	for item in items:
		if SaveManager.unlocked_ids.has(item.id):
			owned += 1
	_wardrobe_title.text = "%s %s（%d/%d）" % [CATEGORY_ICONS[_selected_category], CATEGORY_NAMES[_selected_category], owned, items.size()]

	# 已擁有的排前面，方便小朋友找
	var sorted_items := items.duplicate()
	sorted_items.sort_custom(func(a: ClothingItem, b: ClothingItem) -> bool:
		var ua := SaveManager.unlocked_ids.has(a.id)
		var ub := SaveManager.unlocked_ids.has(b.id)
		if ua != ub:
			return ua
		return a.rarity > b.rarity
	)
	for item in sorted_items:
		_grid.add_child(_create_item_card(item))

func _refresh_expr_buttons() -> void:
	for key in _expr_buttons:
		UIStyle.style_tile_button(_expr_buttons[key], key == SaveManager.current_expression, Color("#b77cf2"))

const RARITY_BADGE := {
	ClothingItem.Rarity.R: Color("#5aa9e6"),
	ClothingItem.Rarity.SR: Color("#b26be0"),
	ClothingItem.Rarity.SSR: Color("#f0a020"),
}

func _make_badge(text: String, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

func _create_item_card(item: ClothingItem) -> Control:
	var unlocked := SaveManager.unlocked_ids.has(item.id)
	var equipped: bool = SaveManager.current_outfit.get(item.get_category_key(), "") == item.id
	var is_new := SaveManager.new_item_ids.has(item.id)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(124, 200)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color.WHITE if unlocked else Color("#ece4ee")
	var border: Color = Color("#ff3d8f") if equipped else (RARITY_BADGE[item.rarity] if unlocked else Color("#c9bccd"))
	var bw := 7 if equipped else 3
	btn.add_theme_stylebox_override("normal", UIStyle.make_tile_box(bg, border, bw, 18, 6))
	btn.add_theme_stylebox_override("hover", UIStyle.make_tile_box(bg.darkened(0.03), border, bw, 18, 6))
	btn.add_theme_stylebox_override("pressed", UIStyle.make_tile_box(bg.darkened(0.08), border, bw, 18, 6))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UIStyle.enable_drag_scroll(btn)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 8
	vbox.offset_right = -8
	vbox.offset_top = 8
	vbox.offset_bottom = -6
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vbox)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 4)
	vbox.add_child(top)
	top.add_child(_make_badge(item.get_rarity_name(), RARITY_BADGE[item.rarity] if unlocked else Color("#a898ac")))
	if ItemDatabase.item_counts_for_active_quest(item):
		top.add_child(_make_badge("🌟", Color("#f0b429")))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	if equipped:
		top.add_child(_make_badge("✔", Color("#ff3d8f")))
	elif is_new:
		top.add_child(_make_badge("NEW", Color("#ff7a3d")))
	elif not unlocked:
		top.add_child(_make_badge("🔒", Color("#a898ac")))

	var icon := TextureRect.new()
	icon.texture = item.icon_texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon.modulate = Color.WHITE if unlocked else Color(0.62, 0.58, 0.66, 0.55)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = item.item_name
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", Color("#5c2f58") if unlocked else Color("#8f8293"))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	name_lbl.max_lines_visible = 2
	name_lbl.custom_minimum_size = Vector2(0, 46)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	btn.pressed.connect(func():
		if not UIStyle.was_tap(btn):
			return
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

func _show_toast(msg: String, hold: float = 2.0) -> void:
	_toast_label.text = msg
	_toast_label.modulate.a = 1.0
	# v7：提示 2 秒後淡出
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
