class_name CharacterRig
extends Node2D

@onready var wings_layer: Sprite2D = $WingsLayer
@onready var headwear_back_layer: Sprite2D = $HeadwearBackLayer
@onready var back_hair_layer: Sprite2D = $BackHairLayer
@onready var necklace_back_layer: Sprite2D = $NecklaceBackLayer
@onready var dress_back_layer: Sprite2D = $DressBackLayer
@onready var base_body_layer: Sprite2D = $BaseBodyLayer
@onready var shoes_layer: Sprite2D = $ShoesLayer
@onready var dress_layer: Sprite2D = $DressLayer
@onready var necklace_front_layer: Sprite2D = $NecklaceFrontLayer
@onready var handheld_back_layer: Sprite2D = $HandheldBackLayer
@onready var arms_fg_layer: Sprite2D = $ArmsForegroundLayer
@onready var handheld_layer: Sprite2D = $HandheldLayer
@onready var hand_grip_layer: Sprite2D = $HandGripLayer
@onready var face_layer: Sprite2D = $FaceLayer
@onready var front_hair_layer: Sprite2D = $FrontHairLayer
@onready var headwear_front_layer: Sprite2D = $HeadwearFrontLayer
@onready var sparkle_particles: GPUParticles2D = $SparkleParticles

var _expr_textures: Dictionary = {}
var _grip_left_tex: Texture2D
var _grip_right_tex: Texture2D
var _ssr_material: ShaderMaterial
var _feet_mask_material: ShaderMaterial
var _breath_time: float = 0.0
var _blink_timer: float = 3.2
var _is_blinking: bool = false
var _base_scale: Vector2 = Vector2.ONE
var enable_idle_animation: bool = true

func _ready() -> void:
	_base_scale = scale
	_expr_textures = {
		"smile": load("res://assets/character/face_smile.png"),
		"blink": load("res://assets/character/face_blink.png"),
		"star": load("res://assets/character/face_star.png"),
	}
	_grip_left_tex = load("res://assets/character/hand_grip_left.png")
	_grip_right_tex = load("res://assets/character/hand_grip_right.png")

	_ssr_material = ShaderMaterial.new()
	_ssr_material.shader = load("res://shaders/ssr_shimmer.gdshader")

	# v7：圖層已裁切成只剩內容範圍，依 layer_offsets.json 補回原本位置
	_put(base_body_layer, base_body_layer.texture)
	_feet_mask_material = ShaderMaterial.new()
	_feet_mask_material.shader = load("res://shaders/body_feet_mask.gdshader")
	base_body_layer.material = _feet_mask_material
	_put(arms_fg_layer, arms_fg_layer.texture)

	_setup_particles()
	sync_from_save(false)

	SaveManager.outfit_changed.connect(_on_outfit_changed)
	SaveManager.expression_changed.connect(_on_expression_changed)

## 設定圖層貼圖並套用裁切位移（v7 記憶體優化）
func _put(layer: Sprite2D, tex: Texture2D) -> void:
	layer.texture = tex
	layer.offset = ItemDatabase.get_layer_offset(tex)

const CANVAS_CENTER := Vector2(720, 1080)

## 貼圖左上角在 1440x2160 原畫布中的座標（已含裁切位移）
func _canvas_origin(tex: Texture2D) -> Vector2:
	return ItemDatabase.get_layer_offset(tex) - tex.get_size() * 0.5 + CANVAS_CENTER

## v7.1：穿鞋時遮掉露在鞋外的腳趾
func _update_feet_mask(shoe: ClothingItem) -> void:
	if _feet_mask_material == null:
		return
	var body_tex := base_body_layer.texture
	if shoe == null or shoe.wear_texture == null or shoe.body_mask_from_y < 0.0 or body_tex == null:
		_feet_mask_material.set_shader_parameter("mask_enabled", false)
		return
	_feet_mask_material.set_shader_parameter("mask_enabled", true)
	_feet_mask_material.set_shader_parameter("shoe_tex", shoe.wear_texture)
	_feet_mask_material.set_shader_parameter("body_origin", _canvas_origin(body_tex))
	_feet_mask_material.set_shader_parameter("body_size", body_tex.get_size())
	_feet_mask_material.set_shader_parameter("shoe_origin", _canvas_origin(shoe.wear_texture))
	_feet_mask_material.set_shader_parameter("shoe_size", shoe.wear_texture.get_size())
	_feet_mask_material.set_shader_parameter("zone_y", shoe.body_mask_from_y)

func set_adaptive_scale(new_scale: Vector2) -> void:
	_base_scale = new_scale
	scale = new_scale

func _setup_particles() -> void:
	if not sparkle_particles:
		return
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 250.0
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = 90.0
	mat.initial_velocity_max = 260.0
	mat.gravity = Vector3(0, 140, 0)
	mat.scale_min = 0.25
	mat.scale_max = 0.65
	sparkle_particles.process_material = mat
	sparkle_particles.texture = load("res://assets/ui/star_particle.png")
	sparkle_particles.amount = 24
	sparkle_particles.lifetime = 0.75
	sparkle_particles.one_shot = true
	sparkle_particles.explosiveness = 0.85
	sparkle_particles.emitting = false

func _process(delta: float) -> void:
	if not enable_idle_animation:
		return
	_breath_time += delta * 2.1
	var breath := 1.0 + sin(_breath_time) * 0.005
	base_body_layer.scale.y = breath
	arms_fg_layer.scale.y = breath

	if SaveManager.current_expression != "blink":
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			if not _is_blinking:
				_is_blinking = true
				_put(face_layer, _expr_textures.get("blink"))
				_blink_timer = 0.14
			else:
				_is_blinking = false
				_put(face_layer, _expr_textures.get(SaveManager.current_expression, _expr_textures["smile"]))
				_blink_timer = randf_range(2.6, 5.0)

func sync_from_save(with_fx: bool = false) -> void:
	var clearable: Array[Sprite2D] = [
		wings_layer, headwear_back_layer, back_hair_layer,
		necklace_back_layer, dress_back_layer, shoes_layer, dress_layer,
		necklace_front_layer, handheld_back_layer, handheld_layer,
		hand_grip_layer, front_hair_layer, headwear_front_layer
	]
	for layer in clearable:
		_put(layer, null)
		layer.material = null
	_update_feet_mask(null)

	for key in SaveManager.current_outfit:
		var item := ItemDatabase.get_item(str(SaveManager.current_outfit[key]))
		if item:
			_apply_item_to_layers(item)

	_put(face_layer, _expr_textures.get(SaveManager.current_expression, _expr_textures["smile"]))
	if with_fx:
		play_equip_feedback()

func _on_outfit_changed(category_key: String, item_id: String) -> void:
	if item_id.is_empty():
		_clear_category(category_key)
	else:
		var item := ItemDatabase.get_item(item_id)
		if item:
			_apply_item_to_layers(item)
	play_equip_feedback()

func _on_expression_changed(expr_name: String) -> void:
	_is_blinking = false
	_put(face_layer, _expr_textures.get(expr_name, _expr_textures["smile"]))
	play_equip_feedback()

func _clear_category(category_key: String) -> void:
	match category_key:
		"HAIR":
			_put(front_hair_layer, null)
			_put(back_hair_layer, null)
		"DRESS":
			_put(dress_layer, null)
			dress_layer.material = null
			_put(dress_back_layer, null)
			dress_back_layer.material = null
		"SHOES":
			_put(shoes_layer, null)
			_update_feet_mask(null)
		"WINGS":
			_put(wings_layer, null)
			wings_layer.material = null
		"ACCESSORY":
			_put(headwear_front_layer, null)
			_put(headwear_back_layer, null)
		"NECKLACE":
			_put(necklace_front_layer, null)
			_put(necklace_back_layer, null)
		"HANDHELD":
			_put(handheld_layer, null)
			_put(handheld_back_layer, null)
			_put(hand_grip_layer, null)

func _apply_item_to_layers(item: ClothingItem) -> void:
	var mat: Material = _ssr_material if item.rarity == ClothingItem.Rarity.SSR else null
	match item.category:
		ClothingItem.Category.HAIR:
			_put(front_hair_layer, item.wear_texture)
			_put(back_hair_layer, item.back_texture)
			front_hair_layer.material = mat
			back_hair_layer.material = mat
		ClothingItem.Category.DRESS:
			# 前短後長禮服：前裙與上身在 Z:50，長後裙襬在 Z:26（腿與鞋子後方），雙腳完整露出！
			_put(dress_layer, item.wear_texture)
			_put(dress_back_layer, item.back_texture)
			dress_layer.material = mat
			dress_back_layer.material = mat
		ClothingItem.Category.SHOES:
			_put(shoes_layer, item.wear_texture)
			shoes_layer.material = mat
			_update_feet_mask(item)
		ClothingItem.Category.WINGS:
			_put(wings_layer, item.wear_texture)
			wings_layer.material = mat
		ClothingItem.Category.ACCESSORY:
			_put(headwear_front_layer, item.wear_texture)
			_put(headwear_back_layer, item.back_texture)
			headwear_front_layer.material = mat
			headwear_back_layer.material = mat
		ClothingItem.Category.NECKLACE:
			_put(necklace_front_layer, item.wear_texture)
			_put(necklace_back_layer, item.back_texture)
			necklace_front_layer.material = mat
			necklace_back_layer.material = mat
		ClothingItem.Category.HANDHELD:
			_put(handheld_layer, item.wear_texture)
			_put(handheld_back_layer, item.back_texture)
			handheld_layer.material = mat
			handheld_back_layer.material = mat
			match item.grip_side:
				ClothingItem.GripSide.LEFT_HAND:
					_put(hand_grip_layer, _grip_left_tex)
				ClothingItem.GripSide.RIGHT_HAND:
					_put(hand_grip_layer, _grip_right_tex)
				_:
					_put(hand_grip_layer, null)

func play_equip_feedback() -> void:
	if sparkle_particles:
		sparkle_particles.restart()
	var tw := create_tween()
	tw.tween_property(self, "scale", _base_scale * Vector2(1.04, 0.96), 0.08).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale", _base_scale * Vector2(0.97, 1.03), 0.09).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", _base_scale, 0.10)
