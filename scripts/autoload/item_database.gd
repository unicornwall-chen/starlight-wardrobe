extends Node

var all_items: Array[ClothingItem] = []
var items_by_id: Dictionary = {}
var pools: Array[BlindBoxPool] = []
var quests: Array[PhotoQuest] = []
var layer_offsets: Dictionary = {}

const LAYER_OFFSETS_PATH := "res://resources/layer_offsets.json"

const ITEM_PATHS: PackedStringArray = [
	# 櫻花花仙子系列 (10件，卡池另含 1 件百搭＝11件)
	"res://resources/items/sakura_hair.tres",
	"res://resources/items/sakura_dress.tres",
	"res://resources/items/sakura_wings.tres",
	"res://resources/items/sakura_bow.tres",
	"res://resources/items/sakura_shoes.tres",
	"res://resources/items/sakura_crown.tres",
	"res://resources/items/sakura_headband.tres",
	"res://resources/items/sakura_necklace.tres",
	"res://resources/items/sakura_wand.tres",
	"res://resources/items/sakura_bag.tres",
	# 星海月夜系列 (10件)
	"res://resources/items/starry_hair.tres",
	"res://resources/items/starry_dress.tres",
	"res://resources/items/starry_wings.tres",
	"res://resources/items/starry_bow.tres",
	"res://resources/items/starry_shoes.tres",
	"res://resources/items/starry_crown.tres",
	"res://resources/items/starry_hat.tres",
	"res://resources/items/starry_necklace.tres",
	"res://resources/items/starry_lantern.tres",
	"res://resources/items/starry_bag.tres",
	# 草莓奶油屋系列 (10件)
	"res://resources/items/strawberry_hair.tres",
	"res://resources/items/strawberry_dress.tres",
	"res://resources/items/strawberry_bow.tres",
	"res://resources/items/strawberry_wings.tres",
	"res://resources/items/strawberry_shoes.tres",
	"res://resources/items/strawberry_hat.tres",
	"res://resources/items/strawberry_headband.tres",
	"res://resources/items/strawberry_necklace.tres",
	"res://resources/items/strawberry_basket.tres",
	"res://resources/items/strawberry_bag.tres",
	# 向日葵蜂蜜系列 (v7.5 新增，10件)
	"res://resources/items/sunflower_hair.tres",
	"res://resources/items/sunflower_dress.tres",
	"res://resources/items/sunflower_shoes.tres",
	"res://resources/items/sunflower_wings.tres",
	"res://resources/items/sunflower_bow.tres",
	"res://resources/items/sunflower_crown.tres",
	"res://resources/items/sunflower_headband.tres",
	"res://resources/items/sunflower_necklace.tres",
	"res://resources/items/sunflower_bag.tres",
	"res://resources/items/sunflower_wand.tres",
	# 冰雪水晶系列 (10件)
	"res://resources/items/snow_hair.tres",
	"res://resources/items/snow_dress.tres",
	"res://resources/items/snow_shoes.tres",
	"res://resources/items/snow_wings.tres",
	"res://resources/items/snow_bow.tres",
	"res://resources/items/snow_crown.tres",
	"res://resources/items/snow_hat.tres",
	"res://resources/items/snow_necklace.tres",
	"res://resources/items/snow_bag.tres",
	"res://resources/items/snow_wand.tres",
	# 彩虹夢幻系列 (10件)
	"res://resources/items/rainbow_hair.tres",
	"res://resources/items/rainbow_dress.tres",
	"res://resources/items/rainbow_shoes.tres",
	"res://resources/items/rainbow_wings.tres",
	"res://resources/items/rainbow_bow.tres",
	"res://resources/items/rainbow_crown.tres",
	"res://resources/items/rainbow_headband.tres",
	"res://resources/items/rainbow_necklace.tres",
	"res://resources/items/rainbow_bag.tres",
	"res://resources/items/rainbow_wand.tres",
	# 百搭甜美配件 (3件)
	"res://resources/items/bonus_cat_ears.tres",
	"res://resources/items/bonus_pearl.tres",
	"res://resources/items/bonus_balloon.tres",
]

const POOL_PATHS: PackedStringArray = [
	"res://resources/pools/pool_sakura.tres",
	"res://resources/pools/pool_starry.tres",
	"res://resources/pools/pool_strawberry.tres",
	"res://resources/pools/pool_sunflower.tres",
	"res://resources/pools/pool_rainbow.tres",
	"res://resources/pools/pool_snow.tres",
]

func _ready() -> void:
	_load_layer_offsets()
	for p in ITEM_PATHS:
		var res := load(p) as ClothingItem
		if res:
			all_items.append(res)
			items_by_id[res.id] = res

	for p in POOL_PATHS:
		var pool := load(p) as BlindBoxPool
		if pool:
			pools.append(pool)

	# v7.2：每穿一件有該標籤的衣服進度 +1；拍照時達成就自動領獎
	quests = [
		PhotoQuest.new("q_first", "拍下妳的第一張時尚封面", "", 0, 100),
		PhotoQuest.new("q_pink", "粉紅甜心造型", "pink", 3, 150),
		PhotoQuest.new("q_bow", "蝴蝶結小公主", "bow", 3, 150),
		PhotoQuest.new("q_sakura", "櫻花花仙子變身", "sakura", 4, 200),
		PhotoQuest.new("q_starry", "星海夜空舞會", "star", 4, 200),
		PhotoQuest.new("q_sweet", "草莓甜點屋女孩", "sweet", 4, 200),
		PhotoQuest.new("q_sunflower", "向日葵花園野餐", "sunflower", 4, 200),
		PhotoQuest.new("q_snow", "冰雪城堡公主", "snow", 4, 200),
		PhotoQuest.new("q_rainbow", "彩虹星光派對", "rainbow", 4, 200),
		PhotoQuest.new("q_fantasy", "夢幻全開大明星", "fantasy", 5, 300),
	]

func _load_layer_offsets() -> void:
	var f := FileAccess.open(LAYER_OFFSETS_PATH, FileAccess.READ)
	if f == null:
		push_warning("找不到 layer_offsets.json，圖層將以中心對齊顯示")
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		layer_offsets = parsed

## 依貼圖路徑取得裁切後應補回的位移（未裁切的貼圖回傳 0）
func get_layer_offset(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2.ZERO
	var v = layer_offsets.get(tex.resource_path, null)
	if v is Array and v.size() == 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO

func get_item(item_id: String) -> ClothingItem:
	return items_by_id.get(item_id, null)

func get_items_by_category(cat: ClothingItem.Category) -> Array[ClothingItem]:
	return all_items.filter(func(i: ClothingItem) -> bool: return i.category == cat)

func get_worn_items() -> Array[ClothingItem]:
	var out: Array[ClothingItem] = []
	for key in SaveManager.current_outfit:
		var item := get_item(str(SaveManager.current_outfit[key]))
		if item:
			out.append(item)
	return out

## 回傳第一個尚未領獎的任務；全部領完回傳 null（v7：不再無限重複最後一個任務）
func get_active_quest() -> PhotoQuest:
	for q in quests:
		if not SaveManager.claimed_quest_ids.has(q.id):
			return q
	return null

func evaluate_photo_quests() -> Array[PhotoQuest]:
	var worn := get_worn_items()
	var newly_completed: Array[PhotoQuest] = []
	for q in quests:
		if SaveManager.completed_quest_ids.has(q.id):
			continue
		if q.is_satisfied(worn):
			if SaveManager.mark_quest_completed(q.id):
				# v7.2：達成就直接發星星，不用再去相冊按領取
				SaveManager.claim_quest_reward(q.id, q.reward_coins)
				newly_completed.append(q)
	return newly_completed

## 目前任務是否會把這件衣服算進去（衣櫥卡片上的🌟標記用）
func item_counts_for_active_quest(item: ClothingItem) -> bool:
	var q := get_active_quest()
	return q != null and q.item_counts(item)

## v7.3 一鍵穿搭：每個分類各穿一件「已擁有且算任務」的衣服（已穿的若符合就保留）
## 回傳 { "equipped": 換上的件數, "missing": 還差幾件, "hint": 提示文字 }
func auto_dress_for_quest() -> Dictionary:
	var q := get_active_quest()
	if q == null or q.is_photo_only():
		return { "equipped": 0, "missing": 0, "hint": "" }
	var changed := 0
	for cat in ClothingItem.Category.values():
		var key: String = ClothingItem.Category.keys()[cat]
		var cur := get_item(str(SaveManager.current_outfit.get(key, "")))
		if cur and q.item_counts(cur):
			continue
		var best: ClothingItem = null
		for it in get_items_by_category(cat):
			if SaveManager.unlocked_ids.has(it.id) and q.item_counts(it):
				if best == null or it.rarity > best.rarity:
					best = it
		if best:
			SaveManager.equip_item(best, false)
			changed += 1
	var missing := q.min_count - q.count_matching(get_worn_items())
	return { "equipped": changed, "missing": maxi(0, missing), "hint": quest_shortage_hint(q) if missing > 0 else "" }

## 還差幾件時，告訴小朋友去哪個盲盒抽、可以抽到哪些
func quest_shortage_hint(q: PhotoQuest) -> String:
	var best_pool: BlindBoxPool = null
	var best_names: PackedStringArray = []
	for pool in pools:
		var names: PackedStringArray = []
		for it in pool.items:
			if it and not SaveManager.unlocked_ids.has(it.id) and q.item_counts(it):
				# 同分類已經穿了符合的就不算（一個分類只能穿一件）
				var cur := get_item(str(SaveManager.current_outfit.get(it.get_category_key(), "")))
				if cur and q.item_counts(cur):
					continue
				names.append(it.item_name)
		if names.size() > best_names.size():
			best_names = names
			best_pool = pool
	if best_pool == null:
		return "目前的衣服湊不滿，再多開幾個盲盒試試看！"
	var shown := best_names.slice(0, 2)
	return "去「%s」可以抽到：%s 等 %d 件" % [best_pool.pool_name, "、".join(shown), best_names.size()]

