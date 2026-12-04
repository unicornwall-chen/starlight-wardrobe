class_name ClothingItem
extends Resource

enum Category {
	HAIR,       # 0: 髮型 (前髮 Z:80 + 後髮 Z:20)
	DRESS,      # 1: 連身禮服 (Z:50)
	SHOES,      # 2: 鞋襪 (Z:40)
	WINGS,      # 3: 翅膀/背飾 (Z:10)
	ACCESSORY,  # 4: 頭飾/髮箍 (前 Z:86 + 後收尾 Z:18)
	HANDHELD,   # 5: 手持物 (前 Z:62 + 後把 Z:58 + 握持手指 Z:64)
	NECKLACE    # 6: 項鍊 (前環 Z:56 + 後環 Z:25)
}

enum Rarity { R, SR, SSR }

enum GripSide {
	NONE,       # 0: 非手持物
	LEFT_HAND,  # 1: 左手握持（提籃、氣球）
	RIGHT_HAND  # 2: 右手握持（法杖、提燈）
}

@export var id: String = ""
@export var item_name: String = ""
@export var category: Category = Category.DRESS
@export var rarity: Rarity = Rarity.R
@export var grip_side: GripSide = GripSide.NONE
@export var theme_tags: PackedStringArray = []
## 鞋子專用：從原畫布這個 y 座標以下，只顯示被鞋子蓋到的皮膚（-1 = 不遮）
@export var body_mask_from_y: float = -1.0

@export_group("美術貼圖")
@export var icon_texture: Texture2D
@export var wear_texture: Texture2D
@export var back_texture: Texture2D

func get_rarity_name() -> String:
	return Rarity.keys()[rarity]

func get_category_key() -> String:
	return Category.keys()[category]
