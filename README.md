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

This plugin is intentionally **non-intrusive**—it registers itself in KOReader's main menu and Dispatcher without overwriting your existing SimpleUI bottom navigation bar or `sui_settings.lua`.

If you want a 1-tap shortcut to **Unlimited Library** inside SimpleUI:

### Option A: Add as a SimpleUI Quick Action or Custom Tab
1. Open **SimpleUI Settings** (from the menu or Settings tab).
2. Go to **Navigation Bar** (or **Homescreen → Quick Actions**).
3. Add a **Dispatcher Action** item and select **Unlimited Library** (`gutenberg_store_show`).

### Option B: Bind to a KOReader Gesture (Works Everywhere)
1. Open **Top Menu → Tools (wrench) → More tools → Gesture manager**.
2. Pick any gesture (e.g., **Two-finger tap** or **Swipe up from bottom-right**).
3. Choose **General → Unlimited Library**.

---

## Institutional / Patron Catalogs Notice
- **Oxford Bodleian / SOLO**, **Libby / OverDrive**, and **Standard Ebooks (Patrons Circle OPDS)** require an active library card, institutional SSO, or patron subscription and remain disabled by default.
- Many public-domain Bodleian scans are available for free through **Internet Archive (Open Library)**, which is enabled by default.
