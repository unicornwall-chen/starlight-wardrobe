class_name PhotoQuest
extends RefCounted

## v7.2：任務＝「穿上 min_count 件帶有 tag 標籤的單品」
## 每穿上一件符合的單品，進度就 +1（不必同時符合多個條件）
## tag 為空代表「拍任何一張照片」即完成（新手教學任務）

const TAG_NAMES := {
	"pink": "粉色", "bow": "蝴蝶結", "sakura": "櫻花", "star": "星星",
	"blue": "藍色", "sweet": "甜點", "red": "紅色", "fantasy": "夢幻",
	"sunflower": "向日葵",
	"rainbow": "彩虹",
	"snow": "冰雪",
}

var id: String
var title: String
var tag: String
var min_count: int
var reward_coins: int

func _init(p_id: String, p_title: String, p_tag: String, p_min_count: int = 1, p_reward: int = 100) -> void:
	id = p_id
	title = p_title
	tag = p_tag
	min_count = p_min_count
	reward_coins = p_reward

func is_photo_only() -> bool:
	return tag.is_empty()

func tag_name() -> String:
	return TAG_NAMES.get(tag, tag)

## 這件衣服算不算這個任務
func item_counts(item: ClothingItem) -> bool:
	return item != null and not tag.is_empty() and item.theme_tags.has(tag)

## 目前身上有幾件符合（最多顯示到 min_count）
func count_matching(worn_items: Array[ClothingItem]) -> int:
	if is_photo_only():
		return min_count
	var n := 0
	for item in worn_items:
		if item_counts(item):
			n += 1
	return mini(n, min_count)

func is_satisfied(worn_items: Array[ClothingItem]) -> bool:
	return count_matching(worn_items) >= min_count

## 給小朋友看的條件說明，例如「穿上 3 件🌟櫻花衣服」
func describe_requirement() -> String:
	if is_photo_only():
		return "拍下任何一張照片"
	return "穿上 %d 件「%s」衣服（衣櫥裡有🌟的都算）" % [min_count, tag_name()]

## 進度文字，例如「櫻花 2/4」
func progress_text(worn_items: Array[ClothingItem]) -> String:
	if is_photo_only():
		return "拍一張照片就完成"
	return "%s %d/%d" % [tag_name(), count_matching(worn_items), min_count]
