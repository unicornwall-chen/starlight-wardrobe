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

const BACKGROUNDS := [
	["櫻花庭院", "res://assets/studio/backgrounds/bg_sakura.png"],
	["星月城堡", "res://assets/studio/backgrounds/bg_starry.png"],
	["草莓甜點屋", "res://assets/studio/backgrounds/bg_strawberry.png"],
	["雲端彩虹", "res://assets/studio/backgrounds/bg_rainbow.png"],
]

const FRAMES := [
	["時尚雜誌", "res://assets/studio/frames/frame_magazine.png"],
	["夢幻拍立得", "res://assets/studio/frames/frame_polaroid.png"],
	["蕾絲花邊", "res://assets/studio/frames/frame_lace.png"],
]

const FILTERS := [
	["無濾鏡", ""],
	["星光濾鏡", "res://assets/studio/filters/filter_sparkles.png"],
	["夢幻泡泡", "res://assets/studio/filters/filter_bubbles.png"],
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
var _option_row: HBoxContainer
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
	_bg_sprite.texture = load(BACKGROUNDS[0][1])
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
	_filter_sprite.texture = load(FILTERS[1][1])
	_sub_viewport.add_child(_filter_sprite)

	_stickers_root = Node2D.new()
	_stickers_root.z_index = 110
	_sub_viewport.add_child(_stickers_root)

	_frame_sprite = Sprite2D.new()
	_frame_sprite.z_index = 120
	_frame_sprite.centered = false
	_frame_sprite.texture = load(FRAMES[0][1])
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

	var preview_rect := TextureRect.new()
	preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_rect.texture = _sub_viewport.get_texture()
	aspect.add_child(preview_rect)

	# Category Tabs for Studio Customization
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	root_v.add_child(tabs)

	for pair in [["🌸 夢幻背景", "bg"], ["🖼 雜誌相框", "frame"], ["✨ 魔法濾鏡", "filter"], ["🧸 可愛貼紙", "sticker"]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 72)
		UIStyle.style_candy_button(b, Color("#c794f8"))
		b.pressed.connect(func():
			SfxManager.play("click")
			_populate_options(pair[1])
		)
		tabs.add_child(b)

	# Horizontal Scrollable Options Strip
	var opt_scroll := ScrollContainer.new()
	opt_scroll.custom_minimum_size = Vector2(0, 128)
	root_v.add_child(opt_scroll)

	_option_row = HBoxContainer.new()
	_option_row.add_theme_constant_override("separation", 14)
	opt_scroll.add_child(_option_row)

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
	for c in _option_row.get_children():
		c.queue_free()

	match tab:
		"bg":
			for pair in BACKGROUNDS:
				_add_opt_btn(pair[0], func(): _bg_sprite.texture = load(pair[1]))
		"frame":
			for pair in FRAMES:
				_add_opt_btn(pair[0], func(): _frame_sprite.texture = load(pair[1]))
		"filter":
			for pair in FILTERS:
				_add_opt_btn(pair[0], func(): _filter_sprite.texture = null if str(pair[1]).is_empty() else load(pair[1]))
		"sticker":
			_add_opt_btn("🧹 清除貼紙", _clear_stickers)
			for pair in STICKERS:
				_add_opt_btn("＋ " + pair[0], func(): _add_sticker_safe(pair[1]))

func _add_opt_btn(label_text: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(200, 96)
	UIStyle.style_candy_button(btn, Color("#ff98cc"))
	btn.pressed.connect(func():
		SfxManager.play("click")
		cb.call()
	)
	_option_row.add_child(btn)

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
	_bg_sprite.texture = load(BACKGROUNDS.pick_random()[1])
	_frame_sprite.texture = load(FRAMES.pick_random()[1])
	var fl: String = str(FILTERS.pick_random()[1])
	_filter_sprite.texture = null if fl.is_empty() else load(fl)
	_clear_stickers()
	for i in 4:
		_add_sticker_safe(STICKERS.pick_random()[1])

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

	# v7：評估任務；拍照獎勵每日前 3 張各 +50
	var newly_done := ItemDatabase.evaluate_photo_quests()
	var gained := SaveManager.try_award_photo()
	if gained > 0:
		SfxManager.play("coin")

	var reward_txt := ("+%d ⭐" % gained) if gained > 0 else "今天的拍照星星領完囉，明天再來！"
	if newly_done.is_empty():
		_quest_banner.text = "📸 2K 封面已存入相冊！%s" % reward_txt
	else:
		_quest_banner.text = "🎉 完成任務「%s」！快去相冊領取 %d ⭐！" % [newly_done[0].title, newly_done[0].reward_coins]

func _update_quest_banner() -> void:
	var q := ItemDatabase.get_active_quest()
	if q == null:
		_quest_banner.text = "🏆 所有穿搭任務都完成了！今天還能領 %d 次拍照星星" % SaveManager.photo_rewards_left_today()
		return
	if SaveManager.completed_quest_ids.has(q.id):
		_quest_banner.text = "🎉 任務「%s」已完成，快去相冊領獎！" % q.title
		return
	var have := mini(q.count_matching(ItemDatabase.get_worn_items()), q.min_count)
	if q.required_tags.is_empty():
		_quest_banner.text = "🌟 穿搭小任務：%s（%s）" % [q.title, q.describe_requirement()]
	else:
		_quest_banner.text = "🌟 %s：%s（%d/%d）" % [q.title, q.describe_requirement(), have, q.min_count]
