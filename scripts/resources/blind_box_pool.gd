class_name BlindBoxPool
extends Resource

@export var pool_id: String = "pool_default"
@export var pool_name: String = "星願夢幻池"
@export var pull_cost: int = 100
@export var accent_color: Color = Color(0.98, 0.64, 0.84)
@export var items: Array[ClothingItem] = []

@export_group("稀有度抽中權重")
@export var weight_r: float = 60.0
@export var weight_sr: float = 28.0
@export var weight_ssr: float = 12.0

func roll_item(force_ssr: bool = false) -> ClothingItem:
	if items.is_empty():
		push_error("BlindBoxPool [%s] 內沒有任何服裝資料！" % pool_name)
		return null

	var target_rarity: ClothingItem.Rarity = ClothingItem.Rarity.SSR if force_ssr else _roll_rarity()
	var candidates: Array[ClothingItem] = items.filter(
		func(item: ClothingItem) -> bool:
			return item != null and item.rarity == target_rarity
	)
	if candidates.is_empty():
		candidates = items.filter(func(item: ClothingItem) -> bool: return item != null)
	return candidates.pick_random()

func _roll_rarity() -> ClothingItem.Rarity:
	var total := weight_r + weight_sr + weight_ssr
	var roll := randf() * total
	if roll < weight_ssr:
		return ClothingItem.Rarity.SSR
	elif roll < weight_ssr + weight_sr:
		return ClothingItem.Rarity.SR
	return ClothingItem.Rarity.R

func get_unowned_items(unlocked_ids: Array[String]) -> Array[ClothingItem]:
	return items.filter(
		func(item: ClothingItem) -> bool:
			return item != null and not unlocked_ids.has(item.id)
	)
