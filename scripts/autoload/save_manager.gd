extends Node

signal currency_changed(star_coins: int, stardust: int, free_pulls: int)
signal item_unlocked(item_id: String)
signal outfit_changed(category_key: String, item_id: String)
signal expression_changed(expr_name: String)
signal quest_updated()

const SAVE_PATH := "user://save_data.json"
const ALBUM_DIR := "user://album"
const STARDUST_EXCHANGE_COST := 3
const SSR_PITY_LIMIT := 5
const SAVE_VERSION := 7
# v7 經濟平衡：拍照獎勵每日上限、每日禮物一次
const PHOTO_REWARD := 50
const PHOTO_REWARDS_PER_DAY := 5
# v7.4 防卡關：新造型拍照獎勵（不限次數，但同一套搭配只給一次）＋免費開箱自動補充
const NEW_STYLE_REWARD := 50
const MAX_STYLE_RECORDS := 2000
const FREE_PULL_REGEN_SEC := 600      # 每 10 分鐘補 1 次免費開箱
const FREE_PULL_REGEN_CAP := 3        # 自動補充最多存到 3 次
const DAILY_GIFT_COINS := 100   # 每日禮物（相冊頁領取，一天一次）

var star_coins: int = 300
var stardust: int = 0
var free_pulls: int = 5
var pity_by_pool: Dictionary = {}   # v7：保底各池分開計算 { pool_id: 次數 }
var photo_reward_date: String = ""
var photo_rewards_today: int = 0
var daily_gift_date: String = ""
var photo_styles: Array[String] = []   # 拍過的搭配（衣服組合簽名）
var free_pull_anchor: float = 0.0      # 免費開箱補充計時起點（unix 秒）
var current_expression: String = "smile"

var unlocked_ids: Array[String] = []
var new_item_ids: Array[String] = []
var current_outfit: Dictionary = {}
var completed_quest_ids: Array[String] = []
var claimed_quest_ids: Array[String] = []

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ALBUM_DIR)
	load_game()
	tick_free_pulls()
	# 首次啟動贈送基礎起始配件，確保一進入試衣間就有造型可互動
	if unlocked_ids.is_empty():
		unlocked_ids = ["sakura_hair", "sakura_dress", "sakura_shoes", "sakura_wand", "sakura_necklace", "strawberry_hair", "bonus_cat_ears", "bonus_pearl"]
		current_outfit = {
			"HAIR": "sakura_hair",
			"DRESS": "sakura_dress",
			"SHOES": "sakura_shoes"
		}
		save_game()

func perform_gacha_pull(pool: BlindBoxPool) -> Dictionary:
	if pool == null or pool.items.is_empty():
		return { "ok": false, "error": "INVALID_POOL" }

	var used_free_pull := false
	if free_pulls > 0:
		free_pulls -= 1
		used_free_pull = true
	elif star_coins >= pool.pull_cost:
		star_coins -= pool.pull_cost
	else:
		return { "ok": false, "error": "NOT_ENOUGH_COINS" }

	var pity_count: int = int(pity_by_pool.get(pool.pool_id, 0)) + 1
	pity_by_pool[pool.pool_id] = pity_count
	var triggered_pity := pity_count >= SSR_PITY_LIMIT
	var drawn_item: ClothingItem = pool.roll_item(triggered_pity)

	if drawn_item == null:
		pity_by_pool[pool.pool_id] = pity_count - 1
		if used_free_pull:
			free_pulls += 1
		else:
			star_coins += pool.pull_cost
		return { "ok": false, "error": "ROLL_FAILED" }

	if drawn_item.rarity == ClothingItem.Rarity.SSR:
		pity_by_pool[pool.pool_id] = 0

	var is_duplicate := unlocked_ids.has(drawn_item.id)
	var gained_stardust := 0
	if is_duplicate:
		gained_stardust = 1
		stardust += gained_stardust
	else:
		unlocked_ids.append(drawn_item.id)
		new_item_ids.append(drawn_item.id)
		item_unlocked.emit(drawn_item.id)

	save_game()
	currency_changed.emit(star_coins, stardust, free_pulls)

	return {
		"ok": true,
		"item": drawn_item,
		"is_duplicate": is_duplicate,
		"gained_stardust": gained_stardust,
		"triggered_pity": triggered_pity,
		"used_free_pull": used_free_pull
	}

func redeem_with_stardust(target_item: ClothingItem) -> Dictionary:
	if target_item == null:
		return { "ok": false, "error": "INVALID_ITEM" }
	if stardust < STARDUST_EXCHANGE_COST:
		return { "ok": false, "error": "NOT_ENOUGH_STARDUST" }
	if unlocked_ids.has(target_item.id):
		return { "ok": false, "error": "ALREADY_OWNED" }

	stardust -= STARDUST_EXCHANGE_COST
	unlocked_ids.append(target_item.id)
	new_item_ids.append(target_item.id)
	save_game()
	item_unlocked.emit(target_item.id)
	currency_changed.emit(star_coins, stardust, free_pulls)
	return { "ok": true, "item": target_item }

func get_pity_remaining(pool: BlindBoxPool) -> int:
	if pool == null:
		return SSR_PITY_LIMIT
	return maxi(1, SSR_PITY_LIMIT - int(pity_by_pool.get(pool.pool_id, 0)))

## allow_toggle=false 時重複點同一件不會卸下（給「隨機搭配」用）
func equip_item(item: ClothingItem, allow_toggle: bool = true) -> void:
	if item == null or not unlocked_ids.has(item.id):
		return
	var key := item.get_category_key()
	if current_outfit.get(key, "") == item.id:
		if not allow_toggle:
			return
		# 再次點擊已穿戴的飾品/翅膀/手持物可卸下（髮型與禮服保留穿戴）
		if item.category in [ClothingItem.Category.WINGS, ClothingItem.Category.ACCESSORY, ClothingItem.Category.NECKLACE, ClothingItem.Category.HANDHELD]:
			current_outfit.erase(key)
			save_game()
			outfit_changed.emit(key, "")
			return
	current_outfit[key] = item.id
	mark_item_seen(item.id)
	save_game()
	outfit_changed.emit(key, item.id)

func unequip_category(category_key: String) -> void:
	if current_outfit.has(category_key):
		current_outfit.erase(category_key)
		save_game()
		outfit_changed.emit(category_key, "")

func set_expression(expr_name: String) -> void:
	current_expression = expr_name
	save_game()
	expression_changed.emit(expr_name)

func mark_item_seen(item_id: String) -> void:
	if new_item_ids.has(item_id):
		new_item_ids.erase(item_id)

func add_star_coins(amount: int) -> void:
	star_coins = max(0, star_coins + amount)
	save_game()
	currency_changed.emit(star_coins, stardust, free_pulls)

## 目前搭配的簽名（只看衣服，不看背景）
func current_style_signature() -> String:
	var ids: PackedStringArray = []
	for key in current_outfit:
		ids.append(str(current_outfit[key]))
	ids.sort()
	return "|".join(ids)

func is_new_style() -> bool:
	return not photo_styles.has(current_style_signature())

## 拍照時呼叫：新搭配 +50（回傳獲得數量）
func try_award_new_style() -> int:
	var sig := current_style_signature()
	if sig.is_empty() or photo_styles.has(sig):
		return 0
	photo_styles.append(sig)
	if photo_styles.size() > MAX_STYLE_RECORDS:
		photo_styles.remove_at(0)
	add_star_coins(NEW_STYLE_REWARD)
	return NEW_STYLE_REWARD

## 免費開箱自動補充（低於 3 次時每 10 分鐘 +1）
func tick_free_pulls() -> void:
	var now := Time.get_unix_time_from_system()
	if free_pulls >= FREE_PULL_REGEN_CAP:
		free_pull_anchor = now
		return
	if free_pull_anchor <= 0.0:
		free_pull_anchor = now
	var gained := int((now - free_pull_anchor) / FREE_PULL_REGEN_SEC)
	if gained > 0:
		free_pulls = mini(FREE_PULL_REGEN_CAP, free_pulls + gained)
		free_pull_anchor += gained * FREE_PULL_REGEN_SEC
		if free_pulls >= FREE_PULL_REGEN_CAP:
			free_pull_anchor = now
		save_game()
		currency_changed.emit(star_coins, stardust, free_pulls)

## 距離下次免費開箱還有幾秒（已滿回傳 -1）
func seconds_to_next_free_pull() -> int:
	if free_pulls >= FREE_PULL_REGEN_CAP:
		return -1
	var now := Time.get_unix_time_from_system()
	return maxi(0, int(free_pull_anchor + FREE_PULL_REGEN_SEC - now))

static func _today() -> String:
	return Time.get_date_string_from_system()

## 拍照獎勵：每天前 PHOTO_REWARDS_PER_DAY 張各得 PHOTO_REWARD，回傳實際獲得數量
func try_award_photo() -> int:
	var today := _today()
	if photo_reward_date != today:
		photo_reward_date = today
		photo_rewards_today = 0
	if photo_rewards_today >= PHOTO_REWARDS_PER_DAY:
		return 0
	photo_rewards_today += 1
	add_star_coins(PHOTO_REWARD)
	return PHOTO_REWARD

func photo_rewards_left_today() -> int:
	if photo_reward_date != _today():
		return PHOTO_REWARDS_PER_DAY
	return maxi(0, PHOTO_REWARDS_PER_DAY - photo_rewards_today)

func can_claim_daily_gift() -> bool:
	return daily_gift_date != _today()

func claim_daily_gift() -> bool:
	if not can_claim_daily_gift():
		return false
	daily_gift_date = _today()
	add_star_coins(DAILY_GIFT_COINS)
	quest_updated.emit()
	return true

func mark_quest_completed(quest_id: String) -> bool:
	if not completed_quest_ids.has(quest_id):
		completed_quest_ids.append(quest_id)
		save_game()
		quest_updated.emit()
		return true
	return false

func claim_quest_reward(quest_id: String, reward: int) -> bool:
	if completed_quest_ids.has(quest_id) and not claimed_quest_ids.has(quest_id):
		claimed_quest_ids.append(quest_id)
		add_star_coins(reward)
		quest_updated.emit()
		return true
	return false

func save_game() -> void:
	var data := {
		"save_version": SAVE_VERSION,
		"star_coins": star_coins,
		"stardust": stardust,
		"free_pulls": free_pulls,
		"pity_by_pool": pity_by_pool,
		"photo_reward_date": photo_reward_date,
		"photo_rewards_today": photo_rewards_today,
		"daily_gift_date": daily_gift_date,
		"photo_styles": photo_styles,
		"free_pull_anchor": free_pull_anchor,
		"current_expression": current_expression,
		"unlocked_ids": unlocked_ids,
		"new_item_ids": new_item_ids,
		"current_outfit": current_outfit,
		"completed_quest_ids": completed_quest_ids,
		"claimed_quest_ids": claimed_quest_ids,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	star_coins = int(parsed.get("star_coins", 300))
	stardust = int(parsed.get("stardust", 0))
	free_pulls = int(parsed.get("free_pulls", 5))
	var raw_pity = parsed.get("pity_by_pool", {})
	pity_by_pool = raw_pity if typeof(raw_pity) == TYPE_DICTIONARY else {}
	photo_reward_date = str(parsed.get("photo_reward_date", ""))
	photo_rewards_today = int(parsed.get("photo_rewards_today", 0))
	daily_gift_date = str(parsed.get("daily_gift_date", ""))
	photo_styles = _to_str_array(parsed.get("photo_styles", []))
	free_pull_anchor = float(parsed.get("free_pull_anchor", 0.0))
	# 舊存檔（v7.3 以前）沒有補充計時：更新後立刻送 1 次免費開箱，避免卡關
	if not parsed.has("free_pull_anchor"):
		free_pull_anchor = Time.get_unix_time_from_system() - FREE_PULL_REGEN_SEC
	current_expression = str(parsed.get("current_expression", "smile"))
	var raw_outfit = parsed.get("current_outfit", {})
	current_outfit = raw_outfit if typeof(raw_outfit) == TYPE_DICTIONARY else {}

	unlocked_ids = _to_str_array(parsed.get("unlocked_ids", []))
	new_item_ids = _to_str_array(parsed.get("new_item_ids", []))
	completed_quest_ids = _to_str_array(parsed.get("completed_quest_ids", []))
	claimed_quest_ids = _to_str_array(parsed.get("claimed_quest_ids", []))

	# 舊版（v6 以前）存檔：任務判定規則已改，清掉「已完成但未領取」的舊紀錄，不必手動刪檔
	if int(parsed.get("save_version", 0)) < 7:
		var kept: Array[String] = []
		for qid in completed_quest_ids:
			if claimed_quest_ids.has(qid):
				kept.append(qid)
		completed_quest_ids = kept

func _to_str_array(raw) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		for v in raw:
			out.append(str(v))
	return out
