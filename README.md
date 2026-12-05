# Unlimited Library (`gutenberg.koplugin`) for KOReader

A clean, E-Ink-friendly cover-grid bookstore plugin for **KOReader** (Kindle & Kobo) that lets you browse, search, borrow, and return free EPUB books directly on your e-reader from major global public-domain and open-access libraries—plus your own self-hosted OPDS servers.

---

## Features

- **6 Free Global Libraries Enabled Out of the Box**:
  - **Project Gutenberg** (Gutendex JSON API — 70,000+ public-domain classics)
  - **Internet Archive / Open Library** (OPDS — millions of digitized books & Bodleian public-domain scans)
  - **ManyBooks Free** (OPDS — 50,000+ free EPUBs)
  - **OAPEN Academic** (OPDS — peer-reviewed open-access academic books)
  - **Feedbooks Public Domain** (OPDS — curated public-domain EPUBs)
  - **Unglue.it Free** (OPDS — Creative Commons & open-licensed ebooks)
- **Self-Hosted OPDS Support**: Add your own **Calibre**, **Kavita**, or **Komga** OPDS server (with optional HTTP Basic Auth).
- **E-Ink & `600×800` Friendly**: Wrapped 3-column source chips, crisp grayscale borders, and high-contrast dialogs so nothing clips on 6-inch screens.
- **Borrow & Return Shelf**: Tracks downloaded EPUBs in **My Shelf** and lets you **Return** (delete the EPUB and its `.sdr` folder) to free storage anytime.
- **FAT32-Safe Filenames**: Automatically strips `: ? * " < > | \ /` and caps filename length for Kindle/Kobo USB storage.
- **Auto-Detected Storage Paths**:
  - **Kindle**: `/mnt/us/Books/UnlimitedLibrary`
  - **Kobo**: `/mnt/onboard/Books/UnlimitedLibrary`

---

## Installation

### Kindle (Jailbroken + KOReader)
1. Connect your Kindle to your PC via USB.
2. Copy the `gutenberg.koplugin` folder into:
   ```text
   /mnt/us/koreader/plugins/gutenberg.koplugin
   ```
3. Safely eject your Kindle and restart KOReader (recommended: launch in **`no framework`** mode via KUAL on 256 MB devices).

### Kobo (Kobo Clara, Libra, Sage, Elipsa, Nia, etc.)
1. Connect your Kobo to your PC via USB.
2. Copy the `gutenberg.koplugin` folder into:
   ```text
   /mnt/onboard/.adds/koreader/plugins/gutenberg.koplugin
   ```
   *(On Windows/macOS, `.adds` is inside the `KOBOeReader` drive; enable "Show hidden files" if you don't see `.adds`.)*
3. Safely eject your Kobo and launch KOReader (via NickelMenu or KFMon).
4. Downloaded EPUBs will automatically save to `/mnt/onboard/Books/UnlimitedLibrary` so they appear in both KOReader and Kobo's library.

---

## How to Use

1. **Open the Store**:
   In KOReader's File Manager or Reader top menu, tap the **Search (magnifying glass)** tab → **Unlimited Library**.
2. **Switch Libraries**:
   Tap any of the library chips at the top (`Project Gutenberg`, `Internet Archive`, `ManyBooks Free`, `OAPEN Academic`, `Feedbooks Public`, `Unglue.it Free`) or tap **Sources ⚙** (top-right gear or bottom bar) to toggle sources or add a custom OPDS server.
3. **Search & Browse Genres**:
   - Tap the **Search** icon in the top-left of the Storefront to search by title or author.
   - Use the genre buttons (`Popular`, `Classics`, `Mystery`, `Sci-Fi`, `Philosophy`, `History`, `Horror`, `Adventure`) when browsing Project Gutenberg.
4. **Borrow & Read**:
   - Tap any book cover → **Borrow & Read Free** to download the EPUB and open it immediately.
   - Tap **My Shelf** in the bottom bar to view or return borrowed books.

---

## Integrating with SimpleUI

This plugin automatically anchors a **Store** button onto your **SimpleUI bottom navigation bar** (`settings/simpleui/sui_settings.lua` → `simpleui_bar_tabs`, plus legacy `simpleui.lua` / `bottom_bar_tabs` support) on first launch, so you can tap **Store** from anywhere in 1 tap.

### Optional: Add via SimpleUI Settings or Gestures
If you customize your SimpleUI bar later or want an extra shortcut:
1. Open **SimpleUI Settings → Navigation Bar** (or **Homescreen → Quick Actions**).
2. Add the **Unlimited Library** (`gutenberg_store_show`) Dispatcher action.
3. Or bind **General → Unlimited Library** in **Tools → More tools → Gesture manager**.

---

## Institutional / Patron Catalogs Notice
- **Oxford Bodleian / SOLO**, **Libby / OverDrive**, and **Standard Ebooks (Patrons Circle OPDS)** require an active library card, institutional SSO, or patron subscription and remain disabled by default.
- Many public-domain Bodleian scans are available for free through **Internet Archive (Open Library)**, which is enabled by default.
