# 《星光夢幻衣櫥》Godot 4 v7.1：修正版＋GitHub 網頁版

v7 修正了 v6 的經濟漏洞、手機／網頁版記憶體過高、網頁版 emoji 變方框等問題，並加入 GitHub Pages 自動發佈：
把專案推上 GitHub，幾分鐘後就會得到一個可以直接分享的網址（手機、平板、電腦瀏覽器都能玩）。

---

## 一、v7 修正內容

### 遊戲平衡
| 項目 | v6 | v7 |
|---|---|---|
| 相冊「鼓勵 +100」 | 任務領完後可無限按 | 改為「每日禮物 +100」，一天一次 |
| 拍照獎勵 +50 | 每張都給、無上限 | 每天前 3 張各 +50 |
| 穿搭任務 | 符合任一標籤就完成，開局第一張照片就連過 3 關 | 需穿上指定件數（例如 4 件櫻花單品），會顯示進度 3/4 |
| SSR 保底 | 三個盲盒共用計數 | 每個盲盒各自計算 |

新任務順序：拍第一張封面 → 3 件粉色蝴蝶結 → 4 件櫻花 → 4 件星星 → 4 件紅色甜點。

### 操作與畫面
- 「隨機搭配」不會再把已穿的配件脫掉。
- 「翅膀」分類改名為「背飾」（大蝴蝶結也在這裡）。
- 提示文字 2 秒後自動淡出。
- 刪除照片要按兩次才會刪，避免小朋友誤刪。
- 快速連點換頁、連按快門不會再重複觸發。

### 效能與網頁版
- **衣服貼圖裁切**：55 張 1440×2160 的全畫布貼圖裁成只剩有內容的範圍（像素量剩 10%），
  位移寫在 `resources/layer_offsets.json`，角色畫面與 v6 完全一樣。
- 相冊格子改用縮圖，點開預覽才讀 2K 原圖。
- 關閉對貼圖無效的 2D MSAA，減少記憶體用量。
- **內建彩色 emoji 字型**：網頁版讀不到系統字型，v6 的 ⭐🎁📷 在瀏覽器裡都是方框。
- 升級到 **Godot 4.5**，使用「單執行緒」網頁匯出，GitHub Pages 不需要特殊伺服器設定就能執行。
- `design_docs/` 加了 `.gdignore`（裡面的參考圖其實是 JPG，Godot 會匯入失敗）。

### 存檔
舊版存檔可以直接沿用，不用手動刪除。v7 會自動清掉舊規則下「已完成但未領取」的任務紀錄。

### v7.1 更新（2026-12）
- **鞋子貼合腳掌**：鞋子圖是外八側角度、素體腳掌朝前，舊版會在鞋旁露出腳趾。
  現在穿鞋時會自動隱藏露在鞋外的腳趾（`shaders/body_feet_mask.gdshader`，每雙鞋在 `.tres` 用 `body_mask_from_y` 設定起始高度）。
- **拍照介面**：背景／相框／濾鏡／貼紙改成縮圖方塊，一排看得到全部，不用左右滑；
  貼紙可以直接在照片上按住拖曳，拖到照片外就刪除。
- **試衣間左右選單**：分類按鈕加上圖示、選中時亮粉色，不會再被角色頭髮蓋住；
  衣櫥卡片改白底深色字，清楚標示稀有度、穿著中、NEW、未解鎖，已擁有的排前面。
- 清單可以按住按鈕直接上下滑動（手機、平板）。

---

## 二、在電腦上測試

1. 安裝 **Godot 4.5**（標準版，非 .NET 版）：https://godotengine.org/download
2. 用 Godot 匯入本資料夾的 `project.godot`，按 **F5**。

> 若要在 Godot 裡手動匯出網頁版：「專案 → 匯出」→ 選「Web」，第一次需點「管理匯出範本 → 下載」。

---

## 三、放上 GitHub，自動產生網頁版

專案已經內建自動發佈設定（`.github/workflows/deploy-pages.yml`）。
每次把檔案推到 `main` 分支，GitHub 會自動用 Godot 匯出網頁版並發佈，**不用自己在電腦上匯出**。

### 步驟 1：建立 GitHub 儲存庫
1. 登入 https://github.com → 右上角「＋」→ **New repository**。
2. Repository name 填英文，例如 `starlight-wardrobe`。
3. 選 **Public**（免費帳號的 GitHub Pages 需要公開儲存庫）。
4. 不要勾選 Add a README，按 **Create repository**。

### 步驟 2：上傳專案（建議用 GitHub Desktop）
專案約 360 個檔案，網頁版上傳一次最多 100 個，用 GitHub Desktop 最簡單：
1. 安裝 GitHub Desktop：https://desktop.github.com 並登入。
2. 「File → Clone repository」→ 選剛建立的儲存庫，複製到電腦。
3. 把本資料夾**裡面的所有檔案**（包含隱藏的 `.github`、`.gitignore`、`.gitattributes`）複製到 clone 下來的資料夾。
   - Mac：Finder 按 `Cmd + Shift + .` 顯示隱藏檔。
   - Windows：檔案總管「檢視 → 顯示 → 隱藏的項目」。
4. 回到 GitHub Desktop，左下角 Summary 填「v7 首次上傳」→ **Commit to main** → **Push origin**。

### 步驟 3：開啟 GitHub Pages
1. 到儲存庫頁面 → **Settings** → 左側 **Pages**。
2. 「Build and deployment」的 Source 選 **GitHub Actions**。
3. 回到儲存庫上方 **Actions** 分頁，會看到「發佈網頁版到 GitHub Pages」正在執行（約 3～5 分鐘）。
   - 如果上傳時還沒開 Pages 導致第一次失敗，點進去按 **Re-run all jobs** 即可。
4. 完成後網址是：`https://你的帳號.github.io/starlight-wardrobe/`

之後只要改了遊戲再 Push，網頁版就會自動更新。

### 注意事項
- 第一次開啟要下載約 80MB（遊戲引擎＋美術），之後瀏覽器會快取。
- 網頁版的存檔與相冊存在該瀏覽器裡；換瀏覽器或清除網站資料就會不見。拍照時會同時自動下載 PNG。
- 網頁版第一次點畫面後才會有音效（瀏覽器規定）。
- 若在程式裡新增新的 emoji，需執行 `python tools/make_emoji_subset.py <NotoColorEmoji.ttf>` 重新產生字型，否則網頁版會顯示方框。

---

## 四、新增衣服的方式（不變）
1. 衣服圖放進 `assets/clothing/主題/`。若是 1440×2160 全畫布圖，請執行 `python tools/crop_layers.py .`（需 Python 與 Pillow）更新 `layer_offsets.json`；
   不裁切也能用，只是較吃記憶體。
2. 複製一個 `resources/items/*.tres` 改名稱、分類、稀有度、標籤與貼圖路徑。
3. 在 `scripts/autoload/item_database.gd` 的 `ITEM_PATHS` 加入新路徑，並加進對應的 `resources/pools/*.tres`。
