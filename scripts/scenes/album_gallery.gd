extends Control

var _router: Node = null
var _grid: GridContainer
var _quest_title: Label
var _claim_btn: Button
var _gift_btn: Button
var _preview_overlay: PanelContainer
var _preview_tex: TextureRect
var _preview_path: String = ""
var _del_btn: Button
var _confirm_delete: bool = false

func setup_router(router: Node) -> void:
	_router = router

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	SaveManager.quest_updated.connect(_refresh_quest_card)
	resized.connect(_update_grid_columns)
	_update_grid_columns()
	_refresh_album()
	_refresh_quest_card()

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/studio/backgrounds/bg_rainbow.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_top = 18
	vbox.offset_bottom = -22
	vbox.add_theme_constant_override("separation", 16)
	add_child(vbox)

	var header := Label.new()
	header.text = "🎀 我的夢幻相冊"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 40)
	header.add_theme_color_override("font_color", Color.WHITE)
	header.add_theme_color_override("font_outline_color", Color("#7c4680"))
	header.add_theme_constant_override("outline_size", 10)
	vbox.add_child(header)

	var book_panel := PanelContainer.new()
	book_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color(1.0, 0.96, 0.99, 0.90), Color("#e29ec8"), 30))
	vbox.add_child(book_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	book_panel.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 20)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	var q_panel := PanelContainer.new()
	q_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_box(Color("#fff4fc"), Color("#d894d2"), 26))
	vbox.add_child(q_panel)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 16)
	q_panel.add_child(q_row)

	_quest_title = Label.new()
	_quest_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_title.add_theme_font_size_override("font_size", 26)
	q_row.add_child(_quest_title)

	_claim_btn = Button.new()
	_claim_btn.custom_minimum_size = Vector2(240, 78)
	UIStyle.style_candy_button(_claim_btn, Color("#ffb84d"))
	_claim_btn.pressed.connect(_on_claim_quest)
	q_row.add_child(_claim_btn)

	# v7：每日禮物（一天一次），取代舊版可無限按的「鼓勵 +100」
	_gift_btn = Button.new()
	_gift_btn.custom_minimum_size = Vector2(200, 78)
	UIStyle.style_candy_button(_gift_btn, Color("#ff8ec6"))
	_gift_btn.pressed.connect(func():
		if SaveManager.claim_daily_gift():
			SfxManager.play("coin")
		_refresh_quest_card()
	)
	q_row.add_child(_gift_btn)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	vbox.add_child(bottom)

	var b_dress := Button.new()
	b_dress.text = "⬅ 返回試衣間"
	b_dress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_dress.custom_minimum_size = Vector2(0, 92)
	UIStyle.style_candy_button(b_dress, Color("#ffa678"))
	b_dress.pressed.connect(func(): if _router: _router.switch_to("dress_up"))
	bottom.add_child(b_dress)

	var b_gacha := Button.new()
	b_gacha.text = "🎁 盲盒開箱"
	b_gacha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_gacha.custom_minimum_size = Vector2(0, 92)
	UIStyle.style_candy_button(b_gacha, Color("#ff68aa"))
	b_gacha.pressed.connect(func(): if _router: _router.switch_to("gacha"))
	bottom.add_child(b_gacha)

	var b_studio := Button.new()
	b_studio.text = "📷 拍新造型"
	b_studio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_studio.custom_minimum_size = Vector2(0, 92)
	UIStyle.style_candy_button(b_studio, Color("#74c6f8"))
	b_studio.pressed.connect(func(): if _router: _router.switch_to("studio"))
	bottom.add_child(b_studio)

	# Responsive Fullscreen Preview Modal
	_preview_overlay = PanelContainer.new()
	_preview_overlay.visible = false
	_preview_overlay.anchor_left = 0.06
	_preview_overlay.anchor_right = 0.94
	_preview_overlay.anchor_top = 0.05
	_preview_overlay.anchor_bottom = 0.95
	add_child(_preview_overlay)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	_preview_overlay.add_child(pv)

	_preview_tex = TextureRect.new()
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(_preview_tex)

	var p_btns := HBoxContainer.new()
	p_btns.add_theme_constant_override("separation", 16)
	pv.add_child(p_btns)

	# v7：刪除需按兩次確認，避免小朋友誤刪
	_del_btn = Button.new()
	_del_btn.text = "🗑 刪除照片"
	_del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_del_btn.custom_minimum_size = Vector2(0, 76)
	UIStyle.style_candy_button(_del_btn, Color("#f0788c"))
	_del_btn.pressed.connect(func():
		if _preview_path.is_empty():
			return
		if not _confirm_delete:
			_confirm_delete = true
			_del_btn.text = "⚠ 真的要刪掉嗎？再按一次"
			return
		DirAccess.remove_absolute(_preview_path)
		_preview_overlay.visible = false
		_preview_tex.texture = null
		_refresh_album()
	)
	p_btns.add_child(_del_btn)

	var close_btn := Button.new()
	close_btn.text = "✨ 關閉預覽"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, 76)
	close_btn.pressed.connect(func():
		_preview_overlay.visible = false
		_preview_tex.texture = null
	)
	p_btns.add_child(close_btn)

func _update_grid_columns() -> void:
	if _grid == null:
		return
	var w: float = size.x
	_grid.columns = 4 if w >= 1650.0 else (3 if w >= 1220.0 else 2)

func _refresh_album() -> void:
	for c in _grid.get_children():
		c.queue_free()

	var dir := DirAccess.open(SaveManager.ALBUM_DIR)
	var files: PackedStringArray = []
	if dir:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while not fn.is_empty():
			if not dir.current_is_dir() and fn.ends_with(".png"):
				files.append(fn)
			fn = dir.get_next()
		files.sort()
		files.reverse()

	for fn in files:
		var full := SaveManager.ALBUM_DIR.path_join(fn)
		var img := Image.load_from_file(full)
		if img == null or img.is_empty():
			continue
		# v7：相冊格子只放 384×512 縮圖，點開預覽才載入 2K 原圖（省記憶體）
		img.resize(384, 512, Image.INTERPOLATE_BILINEAR)
		var tex := ImageTexture.create_from_image(img)
		_grid.add_child(_make_photo_card(tex, fn, full))

	var add_btn := Button.new()
	add_btn.text = "📷\n拍下新造型"
	add_btn.custom_minimum_size = Vector2(280, 440)
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_candy_button(add_btn, Color("#e8dcff"), Color("#b896e4"))
	add_btn.pressed.connect(func(): if _router: _router.switch_to("studio"))
	_grid.add_child(add_btn)

func _make_photo_card(tex: Texture2D, caption: String, full_path: String) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(280, 440)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_candy_button(btn, Color("#fffafc"), Color("#e8a8d0"))

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 12
	v.offset_bottom = -12
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tr)

	var lbl := Label.new()
	lbl.text = caption.replace("photo_2K_", "").replace("photo_", "").replace(".png", "")
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lbl)

	btn.pressed.connect(func():
		SfxManager.play("click")
		_preview_path = full_path
		var full_img := Image.load_from_file(full_path)
		_preview_tex.texture = ImageTexture.create_from_image(full_img) if full_img and not full_img.is_empty() else tex
		_confirm_delete = false
		_del_btn.text = "🗑 刪除照片"
		_preview_overlay.visible = true
	)
	return btn

func _refresh_quest_card() -> void:
	if SaveManager.can_claim_daily_gift():
		_gift_btn.disabled = false
		_gift_btn.text = "🎁 每日 +%d" % SaveManager.DAILY_GIFT_COINS
	else:
		_gift_btn.disabled = true
		_gift_btn.text = "明天再來 🌙"

	var q := ItemDatabase.get_active_quest()
	if q == null:
		_quest_title.text = "🏆 穿搭任務全部完成！每天記得來領星星禮物喔"
		_claim_btn.visible = false
		return
	_claim_btn.visible = true

	var is_done := SaveManager.completed_quest_ids.has(q.id)
	if is_done:
		_quest_title.text = "🌟 任務完成：%s" % q.title
		_claim_btn.disabled = false
		_claim_btn.text = "領取 %d ⭐" % q.reward_coins
	else:
		var have := mini(q.count_matching(ItemDatabase.get_worn_items()), q.min_count)
		var progress := "" if q.required_tags.is_empty() else "（目前 %d/%d）" % [have, q.min_count]
		_quest_title.text = "🌟 穿搭小任務：%s\n%s%s" % [q.title, q.describe_requirement(), progress]
		_claim_btn.disabled = false
		_claim_btn.text = "📷 前往拍照完成"

func _on_claim_quest() -> void:
	var q := ItemDatabase.get_active_quest()
	if q == null:
		return
	if SaveManager.completed_quest_ids.has(q.id):
		SaveManager.claim_quest_reward(q.id, q.reward_coins)
		SfxManager.play("coin")
		_refresh_quest_card()
	elif _router:
		_router.switch_to("studio")
