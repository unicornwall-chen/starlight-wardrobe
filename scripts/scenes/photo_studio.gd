extends Control

const CHARACTER_RIG_SCENE := preload("res://scenes/character_rig.tscn")

# 2K 封面畫布解析度 (1536x2048, 3:4 雜誌標準比例)
const STUDIO_SIZE := Vector2i(1536, 2048)

# 設計圖 04 規範：左右兩側安全貼紙落點（針對 1536x2048 座標校準，避開中央臉部與頂部標題區）
const SAFE_STICKER_SLOTS: Array[Vector2] = [
	Vector2(201, 478), Vector2(1335, 478),
	Vector2(184, 836), Vector2(1352, 836),
	Vector2(201, 1246), Vector2(1335, 1246),
	Vector2(256, 1638), Vector2(1280, 1638),
]

# [名稱, 圖片, 縮圖]（v7.1：選項改用縮圖方塊）
const BACKGROUNDS := [
	["櫻花庭院", "res://assets/studio/backgrounds/bg_sakura.png", "res://assets/studio/thumbs/bg_sakura_thumb.png"],
	["星月城堡", "res://assets/studio/backgrounds/bg_starry.png", "res://assets/studio/thumbs/bg_starry_thumb.png"],
	["草莓甜點", "res://assets/studio/backgrounds/bg_strawberry.png", "res://assets/studio/thumbs/bg_strawberry_thumb.png"],
	["雲端彩虹", "res://assets/studio/backgrounds/bg_rainbow.png", "res://assets/studio/thumbs/bg_rainbow_thumb.png"],
	["蜂蜜花園", "res://assets/studio/backgrounds/bg_honey.png", "res://assets/studio/thumbs/bg_honey_thumb.png"],
	["人魚海宮", "res://assets/studio/backgrounds/bg_mermaid.png", "res://assets/studio/thumbs/bg_mermaid_thumb.png"],
	["極光宮殿", "res://assets/studio/backgrounds/bg_aurora.png", "res://assets/studio/thumbs/bg_aurora_thumb.png"],
]

const FRAMES := [
	["時尚雜誌", "res://assets/studio/frames/frame_magazine.png", "res://assets/studio/thumbs/frame_magazine_thumb.png"],
	["拍立得", "res://assets/studio/frames/frame_polaroid.png", "res://assets/studio/thumbs/frame_polaroid_thumb.png"],
	["蕾絲花邊", "res://assets/studio/frames/frame_lace.png", "res://assets/studio/thumbs/frame_lace_thumb.png"],
]

const FILTERS := [
	["無濾鏡", "", "res://assets/studio/thumbs/bg_sakura_thumb.png"],
	["星光", "res://assets/studio/filters/filter_sparkles.png", "res://assets/studio/thumbs/filter_sparkles_thumb.png"],
	["泡泡", "res://assets/studio/filters/filter_bubbles.png", "res://assets/studio/thumbs/filter_bubbles_thumb.png"],
]

const STICKERS := [
	["愛心", "res://assets/studio/stickers/sticker_heart.png"],
	["星星", "res://assets/studio/stickers/sticker_star.png"],
	["蝴蝶結", "res://assets/studio/stickers/sticker_bow.png"],
	["皇冠", "res://assets/studio/stickers/sticker_crown.png"],
	["彩虹", "res://assets/studio/stickers/sticker_rainbow.png"],
	["貓咪", "res://assets/studio/stickers/sticker_cat.png"],
]

var _router: Node = null
var _sub_viewport: SubViewport
var _bg_sprite: Sprite2D
var _filter_sprite: Sprite2D
var _stickers_root: Node2D
var _frame_sprite: Sprite2D
var _flash_rect: ColorRect
var _option_row: HFlowContainer
var _tab_buttons: Dictionary = {}
var _preview_rect: TextureRect
var _hint_label: Label
var _current_bg: String = ""
var _current_frame: String = ""
var _current_filter: String = ""
var _drag_sticker: Sprite2D = null
var _drag_offset: Vector2 = Vector2.ZERO
var _quest_banner: Label
var _next_slot_idx: int = 0
var _current_tab: String = "bg"
var _is_shooting: bool = false

func setup_router(router: Node) -> void:
	_router = router

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_populate_options("bg")
	_update_quest_banner()

func _build_ui() -> void:
	# 獨立 2K SubViewport（直接掛在節點樹，不被 SubViewportContainer 壓縮解析度，確保輸出真 1536x2048！）
	_sub_viewport = SubViewport.new()
	_sub_viewport.size = STUDIO_SIZE
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_viewport.msaa_2d = Viewport.MSAA_DISABLED  # v7：2D MSAA 對貼圖無效，關閉省記憶體
	_sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_sub_viewport)

	# 設計圖 04 圖層順序：背景(Z:0) -> 角色(Z:10~92) -> 濾鏡(Z:100) -> 貼紙(Z:110) -> 相框(Z:120)
	_bg_sprite = Sprite2D.new()
	_bg_sprite.z_index = 0
	_bg_sprite.centered = false
	_current_bg = BACKGROUNDS[0][1]
	_bg_sprite.texture = load(_current_bg)
	_sub_viewport.add_child(_bg_sprite)

	var rig: CharacterRig = CHARACTER_RIG_SCENE.instantiate()
	rig.position = Vector2(768, 1005)
	rig.scale = Vector2(0.93, 0.93)
	_sub_viewport.add_child(rig)

	_filter_sprite = Sprite2D.new()
	_filter_sprite.z_index = 100
	_filter_sprite.centered = false
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_filter_sprite.material = add_mat
	_current_filter = FILTERS[1][1]
	_filter_sprite.texture = load(_current_filter)
	_sub_viewport.add_child(_filter_sprite)

	_stickers_root = Node2D.new()
	_stickers_root.z_index = 110
	_sub_viewport.add_child(_stickers_root)

	_frame_sprite = Sprite2D.new()
	_frame_sprite.z_index = 120
	_frame_sprite.centered = false
	_current_frame = FRAMES[0][1]
	_frame_sprite.texture = load(_current_frame)
	_sub_viewport.add_child(_frame_sprite)

	var root_v := VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.offset_left = 24
	root_v.offset_right = -24
	root_v.offset_top = 16
	root_v.offset_bottom = -20
	root_v.add_theme_constant_override("separation", 14)
	add_child(root_v)

	# Active Photo Quest Hint
	var q_panel := PanelContainer.new()
	root_v.add_child(q_panel)
	_quest_banner = Label.new()
	_quest_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_banner.add_theme_font_size_override("font_size", 26)
	q_panel.add_child(_quest_banner)

	# Responsive 3:4 AspectRatioContainer: auto-scales 2K preview without ever clipping buttons!
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 0.75
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(aspect)

	_preview_rect = TextureRect.new()
	_preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.texture = _sub_viewport.get_texture()
	# v7.1：在預覽上直接拖曳貼紙；拖到畫面外就刪除
	_preview_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_rect.gui_input.connect(_on_preview_input)
	aspect.add_child(_preview_rect)

	# Category Tabs for Studio Customization
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	root_v.add_child(tabs)

	for pair in [["🌸 背景", "bg"], ["🖼 相框", "frame"], ["✨ 濾鏡", "filter"], ["🧸 貼紙", "sticker"]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 72)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(func():
			SfxManager.play("click")
			_populate_options(pair[1])
		)
		tabs.add_child(b)
		_tab_buttons[pair[1]] = b

	# v7.1：選項改為縮圖方塊、自動換行，不需要左右滑動
	_option_row = HFlowContainer.new()
	_option_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_option_row.add_theme_constant_override("h_separation", 12)
	_option_row.add_theme_constant_override("v_separation", 10)
	root_v.add_child(_option_row)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 22)
	_hint_label.add_theme_color_override("font_color", Color("#7a3f73"))
	_hint_label.text = "👆 在照片上按住貼紙就能拖曳，拖到照片外面可以刪除"
	_hint_label.visible = false
	root_v.add_child(_hint_label)

	# Bottom Action Buttons
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	root_v.add_child(bottom)

	var back_btn := Button.new()
	back_btn.text = "⬅ 試衣間"
	back_btn.custom_minimum_size = Vector2(210, 96)
	UIStyle.style_candy_button(back_btn, Color("#ffa678"))
	back_btn.pressed.connect(func(): if _router: _router.switch_to("dress_up"))
	bottom.add_child(back_btn)

	var snap_btn := Button.new()
	snap_btn.text = "📸 咔嚓拍下 2K 封面"
	snap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	snap_btn.custom_minimum_size = Vector2(0, 96)
	UIStyle.style_candy_button(snap_btn, Color("#ff68aa"))
	snap_btn.pressed.connect(_on_take_photo)
	bottom.add_child(snap_btn)

	var rand_btn := Button.new()
	rand_btn.text = "🎲 隨機裝飾"
	rand_btn.custom_minimum_size = Vector2(240, 96)
	UIStyle.style_candy_button(rand_btn, Color("#74c6f8"))
	rand_btn.pressed.connect(_on_random_decor)
	bottom.add_child(rand_btn)

	# Shutter flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash_rect)

func _populate_options(tab: String) -> void:
	_current_tab = tab
	for key in _tab_buttons:
		UIStyle.style_tile_button(_tab_buttons[key], key == tab, Color("#b77cf2"))
	for c in _option_row.get_children():
		c.queue_free()
	_hint_label.visible = (tab == "sticker")

	match tab:
		"bg":
			for row in BACKGROUNDS:
				_add_opt_btn(row[0], row[2], row[1] == _current_bg, func():
					_current_bg = row[1]
					_bg_sprite.texture = load(row[1])
				)
		"frame":
			for row in FRAMES:
				_add_opt_btn(row[0], row[2], row[1] == _current_frame, func():
					_current_frame = row[1]
					_frame_sprite.texture = load(row[1])
				)
		"filter":
			for row in FILTERS:
				_add_opt_btn(row[0], row[2], row[1] == _current_filter, func():
					_current_filter = row[1]
					_filter_sprite.texture = null if str(row[1]).is_empty() else load(row[1])
				)
		"sticker":
			for pair in STICKERS:
				_add_opt_btn(pair[0], pair[1], false, func(): _add_sticker_safe(pair[1]), false)
			_add_opt_btn("全部清除", "", false, _clear_stickers, false)

## 縮圖方塊按鈕；keep_selection=true 時點選後會標示目前選中的項目
func _add_opt_btn(label_text: String, thumb_path: String, selected: bool, cb: Callable, keep_selection: bool = true) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(124, 150)
	btn.add_theme_font_size_override("font_size", 22)
	btn.clip_text = true
	if not thumb_path.is_empty():
		btn.icon = load(thumb_path)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	else:
		btn.text = "🧹\n" + label_text
	UIStyle.style_tile_button(btn, selected)
	btn.pressed.connect(func():
		SfxManager.play("click")
		cb.call()
		if keep_selection:
			_populate_options(_current_tab)
	)
	_option_row.add_child(btn)

## 預覽座標 → 2K 畫布座標
func _preview_to_studio(local_pos: Vector2) -> Vector2:
	var rs := _preview_rect.size
	if rs.x <= 0.0 or rs.y <= 0.0:
		return Vector2.ZERO
	return Vector2(local_pos.x / rs.x * STUDIO_SIZE.x, local_pos.y / rs.y * STUDIO_SIZE.y)

func _sticker_at(p: Vector2) -> Sprite2D:
	var kids := _stickers_root.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var sp := kids[i] as Sprite2D
		if sp == null or sp.is_queued_for_deletion() or sp.texture == null:
			continue
		var half := sp.texture.get_size() * sp.scale.x * 0.5
		var r := Rect2(sp.position - half, half * 2.0).grow(30.0)
		if r.has_point(p):
			return sp
	return null

func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var p := _preview_to_studio(ev.position)
		if ev.pressed:
			_drag_sticker = _sticker_at(p)
			if _drag_sticker:
				_drag_offset = _drag_sticker.position - p
				_stickers_root.move_child(_drag_sticker, -1)
				_drag_sticker.scale = Vector2(0.56, 0.56)
				accept_event()
		elif _drag_sticker:
			var inside := Rect2(Vector2.ZERO, Vector2(STUDIO_SIZE)).grow(-40.0).has_point(_drag_sticker.position)
			if inside:
				_drag_sticker.scale = Vector2(0.5, 0.5)
				SfxManager.play("equip")
			else:
				_drag_sticker.queue_free()
				SfxManager.play("click")
			_drag_sticker = null
			accept_event()
	elif ev is InputEventMouseMotion and _drag_sticker:
		_drag_sticker.position = _preview_to_studio(ev.position) + _drag_offset
		accept_event()

func _add_sticker_safe(tex_path: String) -> void:
	var slot := SAFE_STICKER_SLOTS[_next_slot_idx % SAFE_STICKER_SLOTS.size()]
	_next_slot_idx += 1
	var sp := Sprite2D.new()
	sp.texture = load(tex_path)
	sp.position = slot + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0))
	sp.scale = Vector2(0.50, 0.50)
	sp.rotation_degrees = randf_range(-14.0, 14.0)
	_stickers_root.add_child(sp)

func _clear_stickers() -> void:
	for c in _stickers_root.get_children():
		c.queue_free()
	_next_slot_idx = 0

func _on_random_decor() -> void:
	SfxManager.play("equip")
	_current_bg = BACKGROUNDS.pick_random()[1]
	_bg_sprite.texture = load(_current_bg)
	_current_frame = FRAMES.pick_random()[1]
	_frame_sprite.texture = load(_current_frame)
	_current_filter = str(FILTERS.pick_random()[1])
	_filter_sprite.texture = null if _current_filter.is_empty() else load(_current_filter)
	_clear_stickers()
	for i in 4:
		_add_sticker_safe(STICKERS.pick_random()[1])
	_populate_options(_current_tab)

func _on_take_photo() -> void:
	if _is_shooting:
		return
	_is_shooting = true
	SfxManager.play("shutter")
	await RenderingServer.frame_post_draw
	var img: Image = _sub_viewport.get_texture().get_image()
	var dt := Time.get_datetime_dict_from_system()
	var fname := "photo_2K_%04d%02d%02d_%02d%02d%02d.png" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	var full_path := SaveManager.ALBUM_DIR.path_join(fname)
	DirAccess.make_dir_recursive_absolute(SaveManager.ALBUM_DIR)
	img.save_png(full_path)

	# 網頁版（GitHub Pages / itch.io）額外觸發瀏覽器一鍵下載 2K 封面 PNG！
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), fname, "image/png")

	# White flash effect
	_flash_rect.color.a = 0.95
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, 0.35)
	tw.finished.connect(func(): _is_shooting = false)

	# v7.2：評估任務（達成自動發星星）＋拍照獎勵每日前 5 張各 +50
	var was_new_style := SaveManager.is_new_style()
	var newly_done := ItemDatabase.evaluate_photo_quests()
	var gained := SaveManager.try_award_photo() + SaveManager.try_award_new_style()
	var quest_coins := 0
	var names: PackedStringArray = []
	for q in newly_done:
		quest_coins += q.reward_coins
		names.append("「%s」" % q.title)
	if gained > 0 or quest_coins > 0:
		SfxManager.play("coin")

	var photo_txt := ("拍照 +%d ⭐%s" % [gained, "（含新造型獎勵）" if was_new_style else ""]) if gained > 0 else "這套拍過了，換件衣服再拍可再 +%d ⭐" % SaveManager.NEW_STYLE_REWARD
	if newly_done.is_empty():
		var q := ItemDatabase.get_active_quest()
		var hint := "" if q == null else "　任務進度：%s" % q.progress_text(ItemDatabase.get_worn_items())
		_quest_banner.text = "📸 封面已存入相冊！%s%s" % [photo_txt, hint]
	else:
		_quest_banner.text = "🎉 完成任務%s！獲得 %d ⭐（%s）" % ["".join(names), quest_coins, photo_txt]

func _update_quest_banner() -> void:
	_quest_banner.text = _quest_text() + "\n" + (
		"✨ 這是新造型！拍照額外 +%d ⭐" % SaveManager.NEW_STYLE_REWARD if SaveManager.is_new_style()
		else "這套已經拍過囉～回試衣間換一件衣服，就能再拿新造型獎勵")

func _quest_text() -> String:
	var q := ItemDatabase.get_active_quest()
	if q == null:
		return "🏆 所有穿搭任務都完成了！"
	var worn := ItemDatabase.get_worn_items()
	if q.is_photo_only():
		return "🌟 任務：%s → 拍照就完成，獎勵 %d ⭐" % [q.title, q.reward_coins]
	elif q.is_satisfied(worn):
		return "✅ 任務「%s」條件達成（%s）！按快門就能領 %d ⭐" % [q.title, q.progress_text(worn), q.reward_coins]
	else:
		return "🌟 任務：%s（%s），再穿 %d 件有🌟的衣服可領 %d ⭐" % [q.title, q.progress_text(worn), q.min_count - q.count_matching(worn), q.reward_coins]
