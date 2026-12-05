extends Control

var _router: Node = null
var _active_pool_idx: int = 0
var _is_animating: bool = false
var _last_drawn_item: ClothingItem = null

var _pool_tabs: Array[Button] = []
var _progress_label: Label
var _pity_label: Label
var _stage: Control
var _gift_box: TextureButton
var _particles: GPUParticles2D
var _ssr_flash: ColorRect

var _reward_panel: PanelContainer
var _reward_icon: TextureRect
var _reward_name: Label
var _reward_status: Label
var _equip_btn: Button

var _pull_btn: Button
var _redeem_btn: Button
var _exchange_popup: PanelContainer
var _exchange_grid: GridContainer

func setup_router(router: Node) -> void:
	_router = router

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	SaveManager.currency_changed.connect(func(_c, _d, _f): _refresh_ui())
	_stage.resized.connect(_layout_stage)
	resized.connect(_layout_stage)
	_refresh_ui()
	call_deferred("_layout_stage")
	# v7.4：每秒更新免費開箱倒數
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_refresh_pull_button)
	add_child(t)

func _current_pool() -> BlindBoxPool:
	if ItemDatabase.pools.is_empty():
		return null
	return ItemDatabase.pools[_active_pool_idx]

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/studio/backgrounds/bg_starry.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_top = 20
	vbox.offset_bottom = -24
	vbox.add_theme_constant_override("separation", 16)
	add_child(vbox)

	# 1. Pool Selection Tabs
	# v7.6：盲盒變多，改為自動換行（每排 3 個），全部都點得到
	var tab_row := HFlowContainer.new()
	tab_row.add_theme_constant_override("h_separation", 10)
	tab_row.add_theme_constant_override("v_separation", 10)
	vbox.add_child(tab_row)

	for i in ItemDatabase.pools.size():
		var pool := ItemDatabase.pools[i]
		var tbtn := Button.new()
		tbtn.text = pool.pool_name.replace("盲盒", "")
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(300, 72)
		tbtn.pressed.connect(func():
			SfxManager.play("click")
			_active_pool_idx = i
			_refresh_ui()
		)
		tab_row.add_child(tbtn)
		_pool_tabs.append(tbtn)

	# 2. Progress & SSR Pity Status Bar
	var info_panel := PanelContainer.new()
	vbox.add_child(info_panel)
	var info_hbox := HBoxContainer.new()
	info_panel.add_child(info_hbox)

	_progress_label = Label.new()
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.add_theme_font_size_override("font_size", 28)
	info_hbox.add_child(_progress_label)

	_pity_label = Label.new()
	_pity_label.add_theme_font_size_override("font_size", 26)
	_pity_label.add_theme_color_override("font_color", Color("#b84c8e"))
	info_hbox.add_child(_pity_label)

	# 3. Interactive Gift Box Stage (Auto-Centered on ANY Screen!)
	_stage = Control.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_stage)

	_gift_box = TextureButton.new()
	_gift_box.texture_normal = load("res://assets/ui/gift_box.png")
	_gift_box.ignore_texture_size = true
	_gift_box.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_gift_box.pressed.connect(_on_pull_requested)
	_stage.add_child(_gift_box)

	var hint := Label.new()
	hint.text = "✨ 點擊魔法寶盒或下方按鈕拆開驚喜盲盒！ ✨"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -56
	hint.add_theme_font_size_override("font_size", 28)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.add_theme_color_override("font_outline_color", Color("#6a3872"))
	hint.add_theme_constant_override("outline_size", 8)
	_stage.add_child(hint)

	_particles = GPUParticles2D.new()
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 60.0
	pmat.direction = Vector3(0, -1, 0)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 240.0
	pmat.initial_velocity_max = 560.0
	pmat.gravity = Vector3(0, 320, 0)
	pmat.scale_min = 0.28
	pmat.scale_max = 0.72
	_particles.process_material = pmat
	_particles.texture = load("res://assets/ui/star_particle.png")
	_particles.amount = 48
	_particles.lifetime = 1.1
	_particles.one_shot = true
	_particles.explosiveness = 0.92
	_particles.emitting = false
	_stage.add_child(_particles)

	# Reward Reveal Popup Overlay (Auto-Centered)
	_reward_panel = PanelContainer.new()
	_reward_panel.visible = false
	_stage.add_child(_reward_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	_reward_panel.add_child(rv)

	_reward_status = Label.new()
	_reward_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_status.add_theme_font_size_override("font_size", 30)
	rv.add_child(_reward_status)

	_reward_icon = TextureRect.new()
	_reward_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reward_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reward_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_reward_icon)

	_reward_name = Label.new()
	_reward_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_name.add_theme_font_size_override("font_size", 34)
	rv.add_child(_reward_name)

	var r_btns := HBoxContainer.new()
	r_btns.add_theme_constant_override("separation", 16)
	rv.add_child(r_btns)

	_equip_btn = Button.new()
	_equip_btn.text = "👗 立即試穿"
	_equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_btn.custom_minimum_size = Vector2(0, 74)
	UIStyle.style_candy_button(_equip_btn, Color("#a27cf8"))
	_equip_btn.pressed.connect(_on_equip_now)
	r_btns.add_child(_equip_btn)

	var ok_btn := Button.new()
	ok_btn.text = "💖 開心收下"
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.custom_minimum_size = Vector2(0, 74)
	UIStyle.style_candy_button(ok_btn, Color("#74c6f8"))
	ok_btn.pressed.connect(func():
		SfxManager.play("click")
		_reward_panel.visible = false
	)
	r_btns.add_child(ok_btn)

	# 4. Bottom Action Row
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 16)
	vbox.add_child(action_row)

	var back_btn := Button.new()
	back_btn.text = "⬅ 返回試衣間"
	back_btn.custom_minimum_size = Vector2(220, 96)
	UIStyle.style_candy_button(back_btn, Color("#ffa678"))
	back_btn.pressed.connect(func(): if _router: _router.switch_to("dress_up"))
	action_row.add_child(back_btn)

	_pull_btn = Button.new()
	_pull_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pull_btn.custom_minimum_size = Vector2(0, 96)
	UIStyle.style_candy_button(_pull_btn, Color("#ff68aa"))
	_pull_btn.pressed.connect(_on_pull_requested)
	action_row.add_child(_pull_btn)

	_redeem_btn = Button.new()
	_redeem_btn.custom_minimum_size = Vector2(250, 96)
	UIStyle.style_candy_button(_redeem_btn, Color("#b67cf8"))
	_redeem_btn.pressed.connect(_on_open_exchange)
	action_row.add_child(_redeem_btn)

	# 5. Stardust 3-for-1 Exchange Dialog (Responsive Proportional Anchors!)
	_exchange_popup = PanelContainer.new()
	_exchange_popup.visible = false

	_exchange_popup.anchor_left = 0.06
	_exchange_popup.anchor_right = 0.94
	_exchange_popup.anchor_top = 0.08
	_exchange_popup.anchor_bottom = 0.92
	add_child(_exchange_popup)

	var ex_v := VBoxContainer.new()
	ex_v.add_theme_constant_override("separation", 16)
	_exchange_popup.add_child(ex_v)

	var ex_title := Label.new()
	ex_title.text = "✨ 消耗 3 份魔法星塵：任選 1 件未解鎖單品！"
	ex_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ex_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex_title.add_theme_font_size_override("font_size", 30)
	ex_v.add_child(ex_title)

	var ex_scroll := ScrollContainer.new()
	ex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ex_v.add_child(ex_scroll)

	_exchange_grid = GridContainer.new()
	_exchange_grid.columns = 3
	_exchange_grid.add_theme_constant_override("h_separation", 14)
	_exchange_grid.add_theme_constant_override("v_separation", 14)
	_exchange_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_scroll.add_child(_exchange_grid)

	var close_ex := Button.new()
	close_ex.text = "先不要，關閉視窗"
	close_ex.custom_minimum_size = Vector2(0, 74)
	close_ex.pressed.connect(func():
		SfxManager.play("click")
		_exchange_popup.visible = false
		_refresh_ui()
	)
	ex_v.add_child(close_ex)

	# SSR 全螢幕閃光放在最上層（v7：舊版被兌換視窗蓋住）
	_ssr_flash = ColorRect.new()
	_ssr_flash.color = Color(1.0, 0.92, 0.72, 0.0)
	_ssr_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ssr_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ssr_flash)

func _layout_stage() -> void:
	if _stage == null:
		return
	var st: Vector2 = _stage.size
	if st.x <= 10.0 or st.y <= 10.0:
		return
	var box_sz: float = clampf(minf(st.x * 0.56, (st.y - 70.0) * 0.62), 260.0, 560.0)
	_gift_box.size = Vector2(box_sz, box_sz)
	_gift_box.position = Vector2((st.x - box_sz) * 0.5, (st.y - 60.0 - box_sz) * 0.5)
	_gift_box.pivot_offset = _gift_box.size * 0.5

	_particles.position = Vector2(st.x * 0.5, (st.y - 60.0) * 0.5)

	var rw: float = clampf(st.x * 0.72, 480.0, 740.0)
	var rh: float = clampf((st.y - 60.0) * 0.76, 440.0, 660.0)
	_reward_panel.size = Vector2(rw, rh)
	_reward_panel.position = Vector2((st.x - rw) * 0.5, (st.y - 60.0 - rh) * 0.5)
	_reward_panel.pivot_offset = _reward_panel.size * 0.5

	_exchange_grid.columns = 4 if size.x >= 1400.0 else (3 if size.x >= 880.0 else 2)

func _refresh_ui() -> void:
	var pool := _current_pool()
	if pool == null:
		return

	for i in _pool_tabs.size():
		var p := ItemDatabase.pools[i]
		UIStyle.style_candy_button(_pool_tabs[i], p.accent_color if i == _active_pool_idx else Color("#d2bede"))

	var total := pool.items.size()
	var unowned := pool.get_unowned_items(SaveManager.unlocked_ids).size()
	_progress_label.text = "%s：已收集 %d / %d" % [pool.pool_name, total - unowned, total]
	var remain_pity: int = SaveManager.get_pity_remaining(pool)
	_pity_label.text = "本池再 %d 抽必出 SSR 🌟" % remain_pity

	_refresh_pull_button()

	var can_redeem := SaveManager.stardust >= SaveManager.STARDUST_EXCHANGE_COST and unowned > 0
	_redeem_btn.disabled = not can_redeem
	if unowned == 0:
		_redeem_btn.text = "🎉 本池全集齊"
	elif can_redeem:
		_redeem_btn.text = "✨ 星塵換新衣！"
	else:
		_redeem_btn.text = "✨ 星塵 (%d/%d)" % [SaveManager.stardust, SaveManager.STARDUST_EXCHANGE_COST]

func _refresh_pull_button() -> void:
	var pool := _current_pool()
	if pool == null or _pull_btn == null:
		return
	if SaveManager.free_pulls > 0:
		_pull_btn.text = "🎁 免費開箱 (剩 %d 次)" % SaveManager.free_pulls
	elif SaveManager.star_coins >= pool.pull_cost:
		_pull_btn.text = "🎁 開箱 (%d ⭐)" % pool.pull_cost
	else:
		var sec := SaveManager.seconds_to_next_free_pull()
		_pull_btn.text = "⏳ %02d:%02d 後免費開箱" % [sec / 60, sec % 60] if sec >= 0 else "🎁 開箱 (%d ⭐)" % pool.pull_cost

func _on_pull_requested() -> void:
	if _is_animating:
		return
	var pool := _current_pool()
	var res := SaveManager.perform_gacha_pull(pool)
	if not res.get("ok", false):
		if res.get("error") == "NOT_ENOUGH_COINS":
			SfxManager.play("click")
			var sec := SaveManager.seconds_to_next_free_pull()
			_reward_status.text = "⭐ 星星不夠囉！\n換一套「新搭配」去拍照，每套 +%d ⭐" % SaveManager.NEW_STYLE_REWARD
			_reward_name.text = ("或等 %d 分鐘，會送 1 次免費開箱 🎁" % ceili(sec / 60.0)) if sec >= 0 else "去攝影棚拍新造型吧！"
			_reward_icon.texture = load("res://assets/ui/gift_box.png")
			_equip_btn.visible = false
			_reward_panel.visible = true
		return

	_last_drawn_item = res["item"]
	_play_open_animation(res)

func _play_open_animation(res: Dictionary) -> void:
	_is_animating = true
	_reward_panel.visible = false
	_pull_btn.disabled = true
	SfxManager.play("shake")

	var tw := create_tween()
	for i in 3:
		tw.tween_property(_gift_box, "rotation_degrees", -9.0, 0.065)
		tw.tween_property(_gift_box, "rotation_degrees", 9.0, 0.065)
	tw.tween_property(_gift_box, "rotation_degrees", 0.0, 0.05)
	tw.tween_property(_gift_box, "scale", Vector2(1.16, 0.84), 0.11).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_gift_box, "scale", Vector2(0.92, 1.18), 0.09).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_gift_box, "scale", Vector2.ONE, 0.11)
	await tw.finished

	_particles.restart()
	var item: ClothingItem = res["item"]
	var is_ssr: bool = item.rarity == ClothingItem.Rarity.SSR
	SfxManager.play("ssr" if is_ssr else "equip")
	if is_ssr and _ssr_flash:
		_play_ssr_rainbow_flash()
	_show_reward(res)

	_is_animating = false
	_pull_btn.disabled = false

func _show_reward(res: Dictionary) -> void:
	var item: ClothingItem = res["item"]
	var is_dup: bool = res["is_duplicate"]
	_reward_panel.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_box(UIStyle.rarity_color(item.rarity).lightened(0.35), UIStyle.rarity_color(item.rarity).darkened(0.25), 32)
	)
	_reward_icon.texture = item.icon_texture
	_reward_name.text = "[%s] %s" % [item.get_rarity_name(), item.item_name]
	_equip_btn.visible = true

	if is_dup:
		_reward_status.text = "✨ 已擁有！化作魔法星塵 +%d ✨" % res["gained_stardust"]
	elif res.get("triggered_pity", false):
		_reward_status.text = "🌟 星願保底！獲得夢幻 SSR！"
	else:
		_reward_status.text = "🎉 NEW! 獲得全新夢幻服裝！"

	_reward_panel.visible = true
	_reward_panel.scale = Vector2(0.45, 0.45)
	var tw := create_tween()
	tw.tween_property(_reward_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_equip_now() -> void:
	if _last_drawn_item:
		SaveManager.equip_item(_last_drawn_item)
		if _router:
			_router.switch_to("dress_up")

func _on_open_exchange() -> void:
	SfxManager.play("click")
	var pool := _current_pool()
	if pool == null:
		return
	for c in _exchange_grid.get_children():
		c.queue_free()

	for item in pool.get_unowned_items(SaveManager.unlocked_ids):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 240)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.style_candy_button(btn, UIStyle.rarity_color(item.rarity))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 10
		v.offset_right = -10
		v.offset_top = 10
		v.offset_bottom = -10
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(v)

		var tex := TextureRect.new()
		tex.texture = item.icon_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tex)

		var lbl := Label.new()
		lbl.text = "[%s] %s" % [item.get_rarity_name(), item.item_name]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lbl)

		btn.pressed.connect(func():
			var r := SaveManager.redeem_with_stardust(item)
			if r.get("ok", false):
				_exchange_popup.visible = false
				_last_drawn_item = item
				_particles.restart()
				SfxManager.play("ssr")
				_show_reward({ "item": item, "is_duplicate": false, "gained_stardust": 0, "triggered_pity": false })
		)
		_exchange_grid.add_child(btn)

	_exchange_popup.visible = true

func _play_ssr_rainbow_flash() -> void:
	var tw := create_tween()
	tw.tween_property(_ssr_flash, "color", Color(1.0, 0.88, 0.96, 0.75), 0.10)
	tw.tween_property(_ssr_flash, "color", Color(1.0, 0.95, 0.68, 0.55), 0.14)
	tw.tween_property(_ssr_flash, "color", Color(0.84, 0.92, 1.0, 0.0), 0.36)
