# SPEC.md — 4K Lite (`4k-lite-mac`)

**Status:** FINALIZED  
**Target Platform:** macOS 13.0+ (`arm64` native Apple Silicon)  
**App Bundle:** `/Applications/4K Lite.app` (source in `/Users/v/.gemini/antigravity/scratch/4k-lite-mac`)

---

## 1. Goal

Replace the bloated **691 MB** Qt/Chromium-based `4K Video Downloader+.app` (with daily download limits, ads, and heavy RAM usage) with an ultra-lightweight (**< 1 MB** app bundle) native macOS SwiftUI app powered by `yt-dlp` + `ffmpeg`.

## 2. Core Features

1. **One-Click Paste Link & Smart Mode (`貼上連結`)**
   - Prominent Paste Link button reads clipboard URL automatically (or accepts typed/pasted URL).
   - **Smart Mode ON**: Immediately queues & downloads with selected preset (1 click).
   - **Smart Mode OFF**: Previews video metadata (thumbnail, title, uploader, duration) before downloading.
2. **4K / 8K Video & Audio Presets**
   - Modes: Video (`MP4` QuickTime/Apple-friendly or `MKV` original streams) and Audio Only (`M4A` / `MP3`).
   - Resolutions: `Best (8K/4K)`, `4K (2160p)`, `2K (1440p)`, `1080p`, `720p`, `480p`.
   - Subtitles toggle (`嵌入字幕`: `zh-HK,zh-TW,zh-Hant,en`).
   - Playlist toggle (`單條影片` vs `成個播放清單`).
3. **Zero-Bloat Browser Cookie Support**
   - Uses `--cookies-from-browser` (`None`, `Safari`, `Chrome`, `Brave`, `Arc`, `Firefox`) instead of embedding a 500 MB Chromium engine.
4. **Fast Concurrent Download Queue**
   - Concurrent fragment downloading (`--concurrent-fragments 8`) + optional `aria2c` multi-connection boost.
   - Real-time progress bar, download speed, file size, and ETA parsed live from `yt-dlp` stdout.
   - Reveal in Finder, Open media, Cancel, Retry, and Clear completed actions.
   - Persistent user preferences via `UserDefaults` (output directory defaults to `~/Downloads`).

## 3. Architecture & Verification Criteria

- Single self-contained Swift source (`Sources/main.swift`) compiled with `swiftc -O` for `arm64-apple-macos13.0`.
- Explicit `PATH` injection (`/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin`) inside `Process` so `/Applications/4K Lite.app` works when launched from Finder/Dock/Spotlight.
- Empirical verification:
  1. App bundle compiles cleanly with zero errors and ad-hoc codesign passes.
  2. App bundle size verified `< 2 MB` vs `691 MB` original (`>99.8%` size reduction).
  3. End-to-end metadata extraction & real video download + `ffmpeg` merge verified via CLI/engine test.
  4. GUI app launches cleanly without crash.
