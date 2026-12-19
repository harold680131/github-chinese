# 輕舟（Skiff）：iPhone／iPad 瀏覽器

用 SwiftUI 與 WebKit 寫成的原創 iOS 瀏覽器，介面為繁體中文。網址列在畫面下方，單手就能操作。

## 功能

| 類別 | 內容 |
| --- | --- |
| 瀏覽 | 多分頁、左右滑動上一頁／下一頁、下拉重新整理、載入進度條、HTTPS 鎖頭 |
| 網址列 | 自動判斷網址或搜尋字詞；輸入時從書籤與歷史記錄提供建議；點一下全選網址 |
| 搜尋引擎 | Google、Bing、DuckDuckGo、Ecosia |
| 分頁總覽 | 縮圖網格、關閉、全部關閉，一般與無痕分開 |
| 無痕瀏覽 | 不記歷史；Cookie 與網站資料只留在記憶體，關掉最後一個無痕分頁就清掉 |
| 書籤 | 加入、移除、重新命名、排序；起始頁顯示個人收藏 |
| 歷史記錄 | 依日期分組、搜尋、刪除單筆，或清除最近一小時／今天／全部 |
| 下載 | 存到「檔案」App 的「我的 iPhone › 輕舟 › 下載」；可預覽、分享、刪除 |
| 網頁工具 | 在頁面中尋找、要求桌面版網站、拷貝連結、分享 |
| 其他 | 網頁的提示框、確認框、輸入框；tel:、mailto:、App Store 連結交給系統開啟；重開 App 會還原上次的分頁（只載入目前那一頁） |
| 設定 | 搜尋引擎、首頁、封鎖彈出式視窗、清除歷史記錄、清除 Cookie 與網站資料 |

## 需要

- 一台 Mac，裝好 **Xcode 16 以上**（App Store 免費下載）
- iPhone／iPad 要 **iOS 17 以上**
- 一個 Apple ID（只裝到自己的手機用免費的就可以；要上架 App Store 需付費的 Apple Developer Program，每年 US$99）

## 在 Mac 上編譯、裝到 iPhone

1. 用 Xcode 打開 `ios/Skiff.xcodeproj`。
2. 左側點最上面的「Skiff」專案 →「TARGETS › Skiff」→「Signing & Capabilities」：
   - 「Team」選你的 Apple ID（沒有的話按「Add an Account…」登入）。
   - 「Bundle Identifier」把 `com.example.skiff` 改成你自己的，例如 `tw.你的名字.skiff`（不能和別人重複）。
3. 用傳輸線接上 iPhone，在 Xcode 上方的裝置選單選你的 iPhone。
   - 第一次用要在 iPhone 開「設定 › 隱私權與安全性 › 開發者模式」，依指示重新開機。
4. 按 ⌘R（或左上角的 ▶）。編譯完成後 App 會裝到手機上並開啟。
   - 用免費 Apple ID 時，第一次開啟前要到「設定 › 一般 › VPN 與裝置管理」信任你的開發者憑證；這種安裝 7 天後要再從 Xcode 裝一次。

不接手機也可以先在模擬器上試：裝置選單選任一台 iPhone 模擬器，再按 ⌘R。

## 上架 App Store

1. 加入 [Apple Developer Program](https://developer.apple.com/programs/)。
2. 在 [App Store Connect](https://appstoreconnect.apple.com/) 新增 App，Bundle ID 用你在 Xcode 裡設定的那個。
3. Xcode 上方裝置選單選「Any iOS Device (arm64)」，選單「Product › Archive」，完成後在 Organizer 按「Distribute App」上傳。
4. 在 App Store Connect 填寫說明、截圖、隱私權資訊（本 App 不蒐集任何資料，書籤與歷史記錄只存在手機上），送出審核。

送審前建議：

- 換掉 `Skiff/Assets.xcassets/AppIcon.appiconset/AppIcon.png`（1024×1024 PNG）成你自己設計的圖示。
- 若想改名，App 在主畫面上的名稱在 `ios/Info.plist` 的 `CFBundleDisplayName`。
- 想成為「預設瀏覽器」要另外向 Apple 申請 `com.apple.developer.web-browser` 權限，這個專案還沒有開。

## 程式結構

```
ios/
├── Skiff.xcodeproj        Xcode 專案（Skiff 資料夾裡的檔案會自動加入，不必手動拖進專案）
├── Info.plist             App 名稱、權限說明、可在「檔案」App 看到下載資料夾等設定
└── Skiff/
    ├── App/SkiffApp.swift         進入點；App 進背景時記下開著的分頁
    ├── Models/
    │   ├── BrowserStore.swift     所有分頁、開關分頁、還原分頁
    │   ├── BrowserTab.swift       單一分頁：WKWebView 與標題、網址、進度等狀態
    │   ├── WebDelegate.swift      導覽、新視窗、網頁對話框、下載
    │   ├── LibraryStore.swift     書籤與歷史記錄（存成 Library.json）
    │   ├── URLInput.swift         判斷輸入的是網址還是搜尋字詞
    │   ├── SearchEngine.swift     搜尋引擎
    │   ├── Downloads.swift        下載資料夾
    │   └── AppSettings.swift      設定
    ├── Views/                     各個畫面（主畫面、網址列、分頁總覽、起始頁、書籤／歷史／下載、設定）
    └── Assets.xcassets            圖示與主題色
```

## 已知限制

- 這個專案是在沒有 Xcode 的環境寫成的，還沒有實際編譯過；第一次用 Xcode 打開編譯時，若出現錯誤，把錯誤訊息貼回來即可修正。
- iOS 規定第三方瀏覽器都必須使用 WebKit，所以網頁的顯示效果與 Safari 相同。
- 還沒有廣告封鎖、閱讀模式與跨裝置同步。
