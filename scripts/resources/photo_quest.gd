class_name PhotoQuest
extends RefCounted

## v7：任務改為「身上至少 min_count 件單品同時帶有 required_tags 全部標籤」
## required_tags 為空時代表「拍任何一張照片」即完成（新手教學任務）

const TAG_NAMES := {
	"pink": "粉色", "bow": "蝴蝶結", "sakura": "櫻花", "star": "星星",
	"blue": "藍色", "sweet": "甜點", "red": "紅色", "fantasy": "夢幻",
}

var id: String
var title: String
var required_tags: PackedStringArray
var min_count: int
var reward_coins: int

func _init(p_id: String, p_title: String, p_tags: PackedStringArray, p_min_count: int = 1, p_reward: int = 100) -> void:
	id = p_id
	title = p_title
	required_tags = p_tags
	min_count = p_min_count
	reward_coins = p_reward

## 計算目前穿著中有幾件符合
func count_matching(worn_items: Array[ClothingItem]) -> int:
	if required_tags.is_empty():
		return min_count
	var n := 0
	for item in worn_items:
		var ok := true
		for t in required_tags:
			if not item.theme_tags.has(t):
				ok = false
				break
		if ok:
			n += 1
	return n

func is_satisfied(worn_items: Array[ClothingItem]) -> bool:
	return count_matching(worn_items) >= min_count

## 給小朋友看的條件說明，例如「穿上 4 件櫻花單品」
func describe_requirement() -> String:
	if required_tags.is_empty():
		return "拍下任何一張照片"
	var names: PackedStringArray = []
	for t in required_tags:
		names.append(TAG_NAMES.get(t, t))
	return "穿上 %d 件「%s」單品" % [min_count, "＋".join(names)]
