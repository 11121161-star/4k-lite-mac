<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="4K Lite App Icon">
</p>

<h1 align="center">4K Lite (<code>v1.0.0-beta.1</code>)</h1>
<p align="center"><strong>極輕量 macOS 原生影片下載器 · 1.3 MB 純 SwiftUI 重構版</strong></p>

將原本 **691 MB**（內置完整 Chromium / QtWebEngine、有廣告及每日下載上限）嘅 `4K Video Downloader+`，重構為只有 **1.3 MB**（核心執行檔僅 `311 KB`，輕咗 **530 倍**）嘅純原生 Apple Silicon SwiftUI 應用程式。

---

## 核心功能與對比

| 項目 | 原版 `4K Video Downloader+` | 重構版 `4K Lite` |
| :--- | :--- | :--- |
| **App 體積** | `691 MB`（Qt + Chromium） | **`1.3 MB`**（純原生 SwiftUI + AppKit） |
| **每日下載限制 / 廣告** | 免費版有每日上限及升級彈窗 | **無上限 · 零廣告 · 完全開源** |
| **一鍵智能直下 (Smart Mode)** | 支援 | **支援**（複製網址後撳一下即刻用預設畫質下載） |
| **最高畫質與格式** | 4K / 8K MP4 / MKV / MP3 | **8K / 4K / 2K / 1080p**（`MP4`、`MKV`、`M4A`、`MP3`） |
| **會員 / 年齡限制影片** | 內置 500 MB 瀏覽器登入 | **零體積借用瀏覽器 Cookie**（Safari / Chrome / Brave / Arc / Firefox） |
| **多線程加速** | 內置下載器 | **`yt-dlp` 8 線程分段併發 + 可選 `aria2c` 16 線程加速** |

---

## 快捷鍵一覽

| 快捷鍵 | 功能 |
| :--- | :--- |
| `⌘D` | **貼上連結即下載**（自動讀取剪貼簿網址並排入下載隊列） |
| `⌘V` | 貼上網址至輸入欄 |
| `Enter` | 解析或下載輸入欄內嘅網址 |
| `⌘W` / `⌘Q` | 關閉視窗 / 結束程式（自動清理背景下載進程） |

---

## 封閉測試安裝步驟（Closed Beta Testers）

### 1. 安裝背景媒體引擎（首次使用）
打開「終端機 (Terminal)」執行：
```bash
brew install yt-dlp ffmpeg
```
*(可選：如需啟用 16x 直連加速，可加裝 `brew install aria2`)*

### 2. 打開 `.dmg` 並安裝 `4K Lite.app`
1. 喺右側 [**Releases**](../../releases) 下載 **`4K-Lite-v1.0.0-beta.1-macos-arm64.dmg`**。
2. 雙擊打開 `.dmg` 後，將 `4K Lite.app` 拖入同一個視窗入面嘅 `Applications`（應用程式資料夾捷徑）。
3. **解除 macOS Ad-hoc 簽名隔離提示**（首次開啟前喺 Terminal 行一次）：
   ```bash
   xattr -cr "/Applications/4K Lite.app"
   open "/Applications/4K Lite.app"
   ```

---

## 從原始碼編譯

```bash
./build.sh
```
腳本會自動生成 Retina `AppIcon.icns` 及 `Resources/AppIcon.png`、以 `swiftc -O` 編譯 `arm64-apple-macos13.0` 原生執行檔、完成 Ad-hoc 簽名、打包 `.dmg` 並安裝至 `/Applications/4K Lite.app`。

---

## 問題回報（Bug Report Template）

如喺測試期間遇到問題，請喺 [**Issues**](../../issues) 提交並附上：
- **macOS 版本及機型**：（例如 macOS 26.5 / M2 MacBook Air）
- **測試影片網址或網站類型**：（例如 YouTube 4K / Bilibili / X）
- **所選格式與畫質**：（例如 `MP4 · 4K 2160p` / `M4A`）
- **畫面底部或清單顯示嘅錯誤訊息**：
