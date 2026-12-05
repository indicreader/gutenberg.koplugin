local plugin_dir = debug.getinfo(1, "S").source:match("^@(.+)[/\\][^/\\]+$")
if plugin_dir then
    package.path = plugin_dir .. "/?.lua;" .. package.path
end

local Blitbuffer = require("ffi/blitbuffer")
local QRMessage = require("ui/widget/qrmessage")
local WebSetup = require("web_setup")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local CheckButton = require("ui/widget/checkbutton")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local FileManager = require("apps/filemanager/filemanager")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local InputDialog = require("ui/widget/inputdialog")
local LineWidget = require("ui/widget/linewidget")
local LuaSettings = require("luasettings")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local NetworkMgr = require("ui/network/manager")
local ScrollableContainer = require("ui/widget/container/scrollablecontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Font = require("ui/font")
local http = require("socket.http")
local https = require("ssl.https")
local ltn12 = require("ltn12")
local socketutil = require("socketutil")
local urlmod = require("socket.url")
local json = require("json")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local _ = require("gettext")

local Screen = Device.screen

local GUTENDEX_BASE = "https://gutendex.com/books/"
local DEFAULT_BOOKS_DIR = "/mnt/us/Books/UnlimitedLibrary"
local DEFAULT_TIMEOUT = 20
local DEFAULT_MAXTIME = 60

local GENRES = {
    { label = _("Popular"), query = "sort=popular" },
    { label = _("Classics"), query = "topic=fiction&sort=popular" },
    { label = _("Mystery"), query = "topic=detective&sort=popular" },
    { label = _("Sci-Fi"), query = "topic=science%20fiction&sort=popular" },
    { label = _("Philosophy"), query = "topic=philosophy&sort=popular" },
    { label = _("History"), query = "topic=history&sort=popular" },
    { label = _("Horror"), query = "topic=horror&sort=popular" },
    { label = _("Adventure"), query = "topic=adventure&sort=popular" },
}

-- Built-in Catalog Sources (Free + Paid/Institutional + Custom OPDS/Self-Hosted)
local BUILTIN_SOURCES = {
    {
        id = "gutenberg",
        name = "Project Gutenberg",
        badge = "FREE",
        paid = false,
        kind = "gutendex",
        url = "https://gutendex.com/books/",
        default_enabled = true,
        description = "70,000+ free public-domain classics & literature",
    },
    {
        id = "internet_archive",
        name = "Internet Archive",
        badge = "FREE",
        paid = false,
        kind = "opds",
        url = "https://bookserver.archive.org/catalog/",
        default_enabled = true,
        description = "Millions of free digitized books & Bodleian public-domain scans",
    },
    {
        id = "manybooks",
        name = "ManyBooks Free",
        badge = "FREE",
        paid = false,
        kind = "opds",
        url = "https://manybooks.net/opds/index.php",
        default_enabled = true,
        description = "50,000+ free public-domain & indie EPUBs",
    },
    {
        id = "oapen",
        name = "OAPEN Academic",
        badge = "FREE",
        paid = false,
        kind = "opds",
        url = "https://library.oapen.org/opds",
        default_enabled = true,
        description = "Peer-reviewed open-access academic & research books",
    },
    {
        id = "feedbooks_pd",
        name = "Feedbooks Public",
        badge = "FREE",
        paid = false,
        kind = "opds",
        url = "https://catalog.feedbooks.com/publicdomain/catalog.atom",
        default_enabled = true,
        description = "Curated public-domain classics in clean EPUB format",
    },
    {
        id = "unglue_it",
        name = "Unglue.it Free",
        badge = "FREE",
        paid = false,
        kind = "opds",
        url = "https://unglue.it/api/opds/",
        default_enabled = true,
        description = "Free Creative Commons & open-licensed ebooks",
    },
    {
        id = "oxford_bodleian",
        name = "Oxford Library — Bodleian / SOLO",
        badge = "PAID",
        paid = true,
        kind = "institutional",
        url = "https://solo.bodleian.ox.ac.uk/",
        default_enabled = false,
        description = "Requires Oxford SSO / library membership or OverDrive card",
    },
    {
        id = "libby_overdrive",
        name = "Libby / OverDrive Library",
        badge = "PAID",
        paid = true,
        kind = "institutional",
        url = "https://libbyapp.com/",
        default_enabled = false,
        description = "Requires valid library card / paid membership (via Libbee or .acsm)",
    },
    {
        id = "standard_ebooks_patron",
        name = "Standard Ebooks (Full OPDS Feed)",
        badge = "PAID",
        paid = true,
        kind = "opds",
        url = "https://standardebooks.org/feeds/opds",
        default_enabled = false,
        description = "Requires Patrons Circle donation ($10/mo) for OPDS feed access",
    },
}

local STORE_ICON_SVG = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
  <path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/>
  <path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/>
  <line x1="8" y1="7" x2="16" y2="7"/>
  <line x1="8" y1="11" x2="14" y2="11"/>
</svg>]]

local function trim(s)
    return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function fat32_safe_filename(name)
    local cleaned = (name or "book"):gsub('[\/:%?%*"<>|]', "_")
    cleaned = cleaned:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #cleaned > 90 then
        cleaned = cleaned:sub(1, 90)
    end
    if cleaned == "" then
        cleaned = "library_book"
    end
    return cleaned
end

local function xml_unescape(str)
    if type(str) ~= "string" then
        return ""
    end
    return str
        :gsub("&amp;", "&")
        :gsub("&lt;", "<")
        :gsub("&gt;", ">")
        :gsub("&quot;", '"')
        :gsub("&apos;", "'")
        :gsub("&#(%d+);", function(n)
            local code = tonumber(n)
            if code and code < 128 then
                return string.char(code)
            end
            return " "
        end)
end

local function http_get_body(target_url, redirect_depth, auth_header, cookie_header)
    redirect_depth = redirect_depth or 0
    if redirect_depth > 6 then
        return nil, "Too many redirects"
    end

    local chunks = {}
    socketutil:set_timeout(DEFAULT_TIMEOUT, DEFAULT_MAXTIME)
    local req_headers = {
        ["User-Agent"] = "Mozilla/5.0 (compatible; KOReader-UnlimitedLibrary/2.0)",
        ["Accept"] = "*/*",
    }
    if auth_header and auth_header ~= "" then
        req_headers["Authorization"] = auth_header
    end
    if cookie_header and cookie_header ~= "" then
        req_headers["Cookie"] = cookie_header
    end

    local req = {
        url = target_url,
        method = "GET",
        sink = ltn12.sink.table(chunks),
        headers = req_headers,
    }

    local requester = target_url:match("^https://") and https.request or http.request
    local ok, code, headers, status = requester(req)
    socketutil:reset_timeout()

    if not ok then
        return nil, tostring(code or status or "Network error")
    end

    local num_code = tonumber(code) or 0
    if num_code >= 300 and num_code <= 399 and headers and headers.location then
        local next_url = headers.location
        if not next_url:match("^https?://") then
            next_url = urlmod.absolute(target_url, next_url)
        end
        return http_get_body(next_url, redirect_depth + 1, auth_header, cookie_header)
    end

    if num_code < 200 or num_code >= 300 then
        return nil, tostring(status or ("HTTP " .. tostring(num_code)))
    end

    return table.concat(chunks), nil
end

local function parse_opds_entries(xml_body, base_url)
    local books = {}
    local idx = 1
    for entry in (xml_body or ""):gmatch("<entry[^>]*>(.-)</entry>") do
        local raw_title = entry:match("<title[^>]*>(.-)</title>") or "Untitled"
        local title = trim(xml_unescape(raw_title:gsub("<[^>]+>", "")))

        local author = "Unknown Author"
        local author_block = entry:match("<author[^>]*>(.-)</author>")
        if author_block then
            local aname = author_block:match("<name[^>]*>(.-)</name>")
            if aname then
                author = trim(xml_unescape(aname:gsub("<[^>]+>", "")))
            end
        end

        local epub_url = nil
        local cover_url = nil
        local sub_feed_url = nil

        for link_tag in entry:gmatch("<link[^>]*/?>") do
            local href = link_tag:match('href%s*=%s*["'](.-)["']')
            local ltype = link_tag:match('type%s*=%s*["'](.-)["']') or ""
            local rel = link_tag:match('rel%s*=%s*["'](.-)["']') or ""

            if href and href ~= "" then
                href = xml_unescape(href)
                if not href:match("^https?://") then
                    href = urlmod.absolute(base_url, href)
                end

                if ltype:find("application/epub%+zip", 1, false) then
                    epub_url = href
                elseif rel:find("image", 1, true) or ltype:find("image/", 1, true) then
                    if not cover_url then
                        cover_url = href
                    end
                elseif ltype:find("application/atom%+xml", 1, false) then
                    sub_feed_url = href
                end
            end
        end

        local book_id = "opds_" .. tostring(idx) .. "_" .. tostring(#title)
        idx = idx + 1

        if epub_url or sub_feed_url then
            table.insert(books, {
                id = book_id,
                title = title ~= "" and title or "Untitled",
                authors = { { name = author } },
                download_count = 0,
                is_opds_folder = (epub_url == nil and sub_feed_url ~= nil),
                sub_feed_url = sub_feed_url,
                formats = {
                    ["application/epub+zip"] = epub_url,
                    ["image/jpeg"] = cover_url,
                },
            })
        end
    end

    local next_url = nil
    for link_tag in (xml_body or ""):gmatch("<link[^>]*/?>") do
        local rel = link_tag:match('rel%s*=%s*["'](.-)["']') or ""
        local href = link_tag:match('href%s*=%s*["'](.-)["']')
        if rel == "next" and href and href ~= "" then
            href = xml_unescape(href)
            if not href:match("^https?://") then
                href = urlmod.absolute(base_url, href)
            end
            next_url = href
            break
        end
    end

    return books, next_url
end

local function extract_authors(book)
    if type(book.authors) ~= "table" or #book.authors == 0 then
        return _("Unknown Author")
    end
    local names = {}
    for _, a in ipairs(book.authors) do
        if type(a) == "table" and a.name and a.name ~= "" then
            local last, first = a.name:match("^([^,]+),%s*(.+)$")
            if last and first then
                table.insert(names, trim(first) .. " " .. trim(last))
            else
                table.insert(names, trim(a.name))
            end
        end
    end
    return #names > 0 and table.concat(names, ", ") or _("Unknown Author")
end

local function extract_epub_url(book)
    if type(book.formats) ~= "table" then
        return nil
    end
    for mime, link in pairs(book.formats) do
        if type(mime) == "string" and mime:find("application/epub%+zip", 1, false) and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

local function extract_cover_url(book)
    if type(book.formats) ~= "table" then
        return nil
    end
    for mime, link in pairs(book.formats) do
        if type(mime) == "string" and mime:find("image/jpeg", 1, false) and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

-- ============================================================================
-- Storefront Cover-Grid & Shelf UI Widget (with Top-Right Gear Settings)
-- ============================================================================
local StorefrontView = InputContainer:extend{
    plugin = nil,
    active_tab = "home",
    active_genre_idx = 1,
    active_source_id = "gutenberg",
    books = nil,
    search_query = nil,
    next_url = nil,
    page_num = 1,
}

function StorefrontView:init()
    local screen_w = Screen:getWidth()
    local screen_h = Screen:getHeight()

    self.align = "center"
    self.region = Geom:new{ x = 0, y = 0, w = screen_w, h = screen_h }

    if Device:hasKeys() then
        self.key_events = {
            Close = { { Device.input.group.Back } },
        }
    end

    self:buildLayout()
end

function StorefrontView:buildLayout()
    local screen_w = Screen:getWidth()
    local screen_h = Screen:getHeight()

    local src_obj = self.plugin:getSourceById(self.active_source_id)
    local src_label = src_obj and src_obj.name or "Project Gutenberg"

    local title_text = _("UNLIMITED LIBRARY")
    if self.active_tab == "shelf" then
        title_text = _("MY BORROWED SHELF")
    elseif self.search_query and self.search_query ~= "" then
        title_text = string.format(_("SEARCH: %s"), self.search_query)
    elseif self.active_source_id ~= "gutenberg" then
        title_text = src_label:upper()
    end

    -- Top Bar: Left Search icon, Center Title, Right Gear Box (Sources & Self-Hosted Setup)
    local titlebar = TitleBar:new{
        width = screen_w,
        align = "center",
        with_bottom_line = true,
        title = title_text,
        left_icon = "appbar.search",
        left_icon_tap_callback = function()
            self.plugin:promptSearch(self)
        end,
        right_icon = "appbar.settings",
        right_icon_tap_callback = function()
            self.plugin:showSourcesDialog(self)
        end,
        close_callback = function()
            self:onClose()
        end,
        show_parent = self,
    }

    -- Bottom 4-Tab Navigation Bar
    local tab_w = math.floor(screen_w / 4)
    local nav_bar = HorizontalGroup:new{
        Button:new{
            text = self.active_tab == "home" and "● Store" or "Store",
            width = tab_w,
            bordersize = 1,
            background = self.active_tab == "home" and Blitbuffer.COLOR_GRAY_E or Blitbuffer.COLOR_WHITE,
            callback = function()
                self.active_tab = "home"
                self.search_query = nil
                self.plugin:loadActiveSource(self)
            end,
        },
        Button:new{
            text = "Sources ⚙",
            width = tab_w,
            bordersize = 1,
            background = Blitbuffer.COLOR_WHITE,
            callback = function()
                self.plugin:showSourcesDialog(self)
            end,
        },
        Button:new{
            text = self.active_tab == "shelf" and "● My Shelf" or "My Shelf",
            width = tab_w,
            bordersize = 1,
            background = self.active_tab == "shelf" and Blitbuffer.COLOR_GRAY_E or Blitbuffer.COLOR_WHITE,
            callback = function()
                self.active_tab = "shelf"
                self:refresh()
            end,
        },
        Button:new{
            text = self.next_url and _("More ▸") or _("Close"),
            width = screen_w - (tab_w * 3),
            bordersize = 1,
            background = Blitbuffer.COLOR_WHITE,
            callback = function()
                if self.active_tab ~= "shelf" and self.next_url then
                    self.plugin:fetchCatalogUrl(self, self.next_url, self.page_num + 1)
                else
                    self:onClose()
                end
            end,
        },
    }

    local body_h = screen_h - titlebar:getHeight() - nav_bar:getSize().h - Size.padding.default
    local body_group = VerticalGroup:new{ align = "center" }

    if self.active_tab == "shelf" then
        self:populateMyShelf(body_group, screen_w, body_h)
    else
        self:populateStorefront(body_group, screen_w, body_h)
    end

    local content_container = FrameContainer:new{
        width = screen_w,
        height = body_h,
        bordersize = 0,
        padding = Size.padding.small,
        background = Blitbuffer.COLOR_WHITE,
        body_group,
    }

    self[1] = FrameContainer:new{
        padding = 0,
        margin = 0,
        bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            titlebar,
            content_container,
            nav_bar,
        },
    }
end

function StorefrontView:populateStorefront(container, screen_w, body_h)
    local pad = Size.padding.default
    local inner_w = screen_w - (pad * 2)
    local enabled_sources = self.plugin:getEnabledSources()

    -- Active Source Switcher Strip (wrapped in rows of 3 for 600x800 E-Ink)
    if #enabled_sources > 1 then
        local per_row = math.min(#enabled_sources, 3)
        local chip_w = math.floor((inner_w - (Size.padding.tiny * (per_row - 1))) / per_row)
        local row_start = 1
        while row_start <= #enabled_sources do
            local src_row = HorizontalGroup:new{}
            local row_end = math.min(row_start + per_row - 1, #enabled_sources)
            for i = row_start, row_end do
                local src = enabled_sources[i]
                local is_cur = (src.id == self.active_source_id)
                local short_name = src.name
                if #short_name > 16 then
                    short_name = short_name:sub(1, 13) .. "..."
                end
                src_row[#src_row + 1] = Button:new{
                    text = is_cur and ("● " .. short_name) or short_name,
                    width = chip_w,
                    bordersize = is_cur and 2 or 1,
                    text_font_size = 12,
                    padding = Size.padding.tiny,
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        self.active_source_id = src.id
                        self.search_query = nil
                        self.plugin:loadActiveSource(self)
                    end,
                }
                if i < row_end then
                    src_row[#src_row + 1] = HorizontalSpan:new{ width = Size.padding.tiny }
                end
            end
            container[#container + 1] = src_row
            container[#container + 1] = VerticalSpan:new{ width = Size.padding.tiny }
            row_start = row_end + 1
        end
    end

    -- Genre Pills (shown when browsing Project Gutenberg)
    if self.active_source_id == "gutenberg" then
        local pill_w = math.floor((inner_w - (Size.padding.tiny * 3)) / 4)
        for row = 0, 1 do
            local pill_row = HorizontalGroup:new{}
            for col = 1, 4 do
                local idx = row * 4 + col
                local g = GENRES[idx]
                if g then
                    local selected = (self.active_genre_idx == idx and not self.search_query)
                    pill_row[#pill_row + 1] = Button:new{
                        text = selected and ("[" .. g.label .. "]") or g.label,
                        width = pill_w,
                        bordersize = selected and 2 or 1,
                        radius = Size.radius.button,
                        text_font_size = 14,
                        padding = Size.padding.tiny,
                        background = Blitbuffer.COLOR_WHITE,
                        callback = function()
                            self.active_tab = "home"
                            self.search_query = nil
                            self.active_genre_idx = idx
                            self.plugin:loadGenre(self, idx)
                        end,
                    }
                    if col < 4 then
                        pill_row[#pill_row + 1] = HorizontalSpan:new{ width = Size.padding.tiny }
                    end
                end
            end
            container[#container + 1] = pill_row
            container[#container + 1] = VerticalSpan:new{ width = Size.padding.tiny }
        end

        container[#container + 1] = LineWidget:new{
            dimen = Geom:new{ w = inner_w, h = Size.line.medium },
            background = Blitbuffer.COLOR_BLACK,
        }
        container[#container + 1] = VerticalSpan:new{ width = Size.padding.small }
    end

    local src_obj = self.plugin:getSourceById(self.active_source_id)
    local shelf_label
    if self.search_query then
        shelf_label = _("SEARCH RESULTS")
    elseif self.active_source_id == "gutenberg" then
        shelf_label = "PROJECT GUTENBERG — " .. GENRES[self.active_genre_idx].label:upper()
    else
        shelf_label = (src_obj and src_obj.name:upper() or "CATALOG")
    end

    local shelf_title = TextWidget:new{
        text = string.format("%s  (Page %d)", shelf_label, self.page_num),
        face = Font:getFace("smallinfofontbold"),
        fgcolor = Blitbuffer.COLOR_BLACK,
    }
    container[#container + 1] = FrameContainer:new{
        width = inner_w,
        bordersize = 0,
        padding_left = 0,
        padding_bottom = Size.padding.small,
        shelf_title,
    }

    local books = self.books or {}
    if #books == 0 then
        container[#container + 1] = VerticalSpan:new{ width = Size.padding.large }
        container[#container + 1] = TextBoxWidget:new{
            text = _("No books loaded yet.\n\nTap the Gear icon (⚙) at the top right to enable free sources or add your own self-hosted library."),
            width = inner_w,
            face = Font:getFace("cfont", 17),
            fgcolor = Blitbuffer.COLOR_BLACK,
            alignment = "center",
        }
        return
    end

    local cols = 3
    local col_gap = Size.padding.small
    local card_w = math.floor((inner_w - (col_gap * (cols - 1))) / cols)
    local cover_w = card_w - (Size.padding.small * 2)
    local cover_h = math.floor(cover_w * 1.38)

    for row = 0, 1 do
        local row_group = HorizontalGroup:new{ align = "top" }
        local has_item = false
        for col = 1, cols do
            local idx = row * cols + col
            local book = books[idx]
            if book then
                has_item = true
                row_group[#row_group + 1] = self:buildBookCard(book, card_w, cover_w, cover_h)
            else
                row_group[#row_group + 1] = HorizontalSpan:new{ width = card_w }
            end
            if col < cols then
                row_group[#row_group + 1] = HorizontalSpan:new{ width = col_gap }
            end
        end
        if has_item then
            container[#container + 1] = row_group
            container[#container + 1] = VerticalSpan:new{ width = Size.padding.small }
        end
    end
end

function StorefrontView:buildBookCard(book, card_w, cover_w, cover_h)
    local cover_path = self.plugin:getCachedCoverPath(book)
    local cover_widget

    if cover_path and util.fileExists(cover_path) then
        cover_widget = ImageWidget:new{
            file = cover_path,
            width = cover_w,
            height = cover_h,
            scale_factor = 0,
            dither = true,
        }
    else
        cover_widget = FrameContainer:new{
            width = cover_w,
            height = cover_h,
            bordersize = 2,
            padding = Size.padding.tiny,
            background = Blitbuffer.COLOR_WHITE,
            CenterContainer:new{
                dimen = Geom:new{ w = cover_w - 8, h = cover_h - 8 },
                TextBoxWidget:new{
                    text = (book.is_opds_folder and "📁 " or "") .. (book.title or _("Untitled")),
                    width = cover_w - 12,
                    face = Font:getFace("cfont", 14),
                    fgcolor = Blitbuffer.COLOR_BLACK,
                    alignment = "center",
                },
            },
        }
    end

    local short_title = book.title or _("Untitled")
    if #short_title > 32 then
        short_title = short_title:sub(1, 29) .. "..."
    end
    local short_author = extract_authors(book)
    if #short_author > 25 then
        short_author = short_author:sub(1, 22) .. "..."
    end

    local is_borrowed = self.plugin:isBookBorrowed(book.id)
    local badge = book.is_opds_folder and "OPEN CATALOG" or (is_borrowed and "✓ IN SHELF" or "FREE EPUB")

    local card_inner = VerticalGroup:new{
        align = "center",
        cover_widget,
        VerticalSpan:new{ width = 3 },
        TextBoxWidget:new{
            text = short_title,
            width = cover_w,
            face = Font:getFace("smallinfofontbold", 13),
            fgcolor = Blitbuffer.COLOR_BLACK,
            alignment = "center",
        },
        TextWidget:new{
            text = short_author,
            max_width = cover_w,
            face = Font:getFace("smallinfofont", 11),
            fgcolor = Blitbuffer.COLOR_BLACK,
        },
        TextWidget:new{
            text = badge,
            max_width = cover_w,
            face = Font:getFace("smallinfofontbold", 11),
            fgcolor = Blitbuffer.COLOR_BLACK,
        },
    }

    local card_btn = InputContainer:new{
        dimen = Geom:new{ w = card_w, h = cover_h + 62 },
        FrameContainer:new{
            width = card_w,
            bordersize = is_borrowed and 2 or 1,
            padding = Size.padding.tiny,
            background = Blitbuffer.COLOR_WHITE,
            card_inner,
        },
    }
    card_btn.ges_events = {
        Tap = {
            gesture = "tap",
            range = function() return card_btn.dimen end,
        },
    }
    card_btn.onTap = function()
        if book.is_opds_folder and book.sub_feed_url then
            self.plugin:fetchOpdsFeed(self, book.sub_feed_url, 1)
        else
            self.plugin:showBookDetails(book, self)
        end
        return true
    end

    return card_btn
end

function StorefrontView:populateMyShelf(container, screen_w, body_h)
    local pad = Size.padding.default
    local inner_w = screen_w - (pad * 2)
    local shelf = self.plugin:getBorrowedList()

    local info_bar = TextWidget:new{
        text = string.format(_("Borrowed Books (%d) — Saved in %s"), #shelf, self.plugin:getBooksDir()),
        max_width = inner_w,
        face = Font:getFace("smallinfofontbold"),
        fgcolor = Blitbuffer.COLOR_BLACK,
    }
    container[#container + 1] = info_bar
    container[#container + 1] = VerticalSpan:new{ width = Size.padding.small }

    if #shelf == 0 then
        container[#container + 1] = VerticalSpan:new{ width = Size.padding.large }
        container[#container + 1] = TextBoxWidget:new{
            text = _("Your shelf is empty.\n\nTap 'Store' to browse Project Gutenberg and free sources, or tap 'Sources ⚙' to add your own library."),
            width = inner_w,
            face = Font:getFace("cfont", 17),
            fgcolor = Blitbuffer.COLOR_BLACK,
            alignment = "center",
        }
        return
    end

    local max_rows = math.min(#shelf, 7)
    for i = 1, max_rows do
        local entry = shelf[i]
        local row_w = inner_w
        local btn_w = math.floor(row_w * 0.22)
        local label_w = row_w - (btn_w * 2) - (Size.padding.small * 2)

        local title_str = entry.title or _("Untitled")
        if #title_str > 38 then
            title_str = title_str:sub(1, 35) .. "..."
        end

        local row = HorizontalGroup:new{
            FrameContainer:new{
                width = label_w,
                bordersize = 0,
                padding = 2,
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = title_str,
                        max_width = label_w - 4,
                        face = Font:getFace("smallinfofontbold", 15),
                        fgcolor = Blitbuffer.COLOR_BLACK,
                    },
                    TextWidget:new{
                        text = entry.author or "",
                        max_width = label_w - 4,
                        face = Font:getFace("smallinfofont", 13),
                        fgcolor = Blitbuffer.COLOR_BLACK,
                    },
                },
            },
            HorizontalSpan:new{ width = Size.padding.tiny },
            Button:new{
                text = _("Read"),
                width = btn_w,
                bordersize = 2,
                background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    self:onClose()
                    self.plugin:openBorrowedBook(entry)
                end,
            },
            HorizontalSpan:new{ width = Size.padding.tiny },
            Button:new{
                text = _("Return"),
                width = btn_w,
                bordersize = 1,
                background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    self.plugin:returnBook(entry.id)
                    self:refresh()
                end,
            },
        }
        container[#container + 1] = FrameContainer:new{
            width = inner_w,
            bordersize = 1,
            padding = Size.padding.tiny,
            background = Blitbuffer.COLOR_WHITE,
            row,
        }
        container[#container + 1] = VerticalSpan:new{ width = Size.padding.tiny }
    end
end

function StorefrontView:refresh()
    self:buildLayout()
    UIManager:setDirty(self, "ui")
end

function StorefrontView:onClose()
    UIManager:close(self)
    UIManager:setDirty("all", "full")
end

-- ============================================================================
-- Main Plugin Controller, Gear Sources Menu & Custom Self-Hosted Library
-- ============================================================================
local GutenbergStore = WidgetContainer:extend{
    name = "gutenberg",
    is_doc_only = false,
}

function GutenbergStore:init()
    Dispatcher:registerAction("gutenberg_store_show", {
        category = "none",
        event = "ShowGutenbergStore",
        title = _("Unlimited Library"),
        general = true,
    })
    Dispatcher:registerAction("gutenberg_web_setup", {
        category = "none",
        event = "ShowGutenbergWebSetup",
        title = _("Unlimited Library: Web Setup (QR)"),
        general = true,
    })
    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
    self.settings_path = DataStorage:getSettingsDir() .. "/gutenberg_store.lua"
    self.settings = LuaSettings:open(self.settings_path)
    self.cover_cache_dir = DataStorage:getDataDir() .. "/cache/gutenberg_covers"
    util.makePath(self.cover_cache_dir)
    util.makePath(self:getBooksDir())

    UIManager:nextTick(function()
        self:ensureBottomBarShortcut()
    end)
end

function GutenbergStore:ensureBottomBarShortcut()
    local simpleui_dir = DataStorage:getDataDir() .. "/plugins/simpleui.koplugin"
    if lfs.attributes(simpleui_dir, "mode") ~= "directory" then
        return
    end

    local icons_dir = simpleui_dir .. "/custom_icons"
    util.makePath(icons_dir)
    local icon_file = icons_dir .. "/gutenberg_store.svg"
    if not util.fileExists(icon_file) then
        local f = io.open(icon_file, "w")
        if f then
            f:write(STORE_ICON_SVG)
            f:close()
        end
    end

    -- Also mirror icon into simpleui/icons/ for SimpleUI v3.x icon lookups
    local std_icons_dir = simpleui_dir .. "/icons"
    if lfs.attributes(std_icons_dir, "mode") == "directory" then
        local std_icon = std_icons_dir .. "/gutenberg_store.svg"
        if not util.fileExists(std_icon) then
            local f = io.open(std_icon, "w")
            if f then
                f:write(STORE_ICON_SVG)
                f:close()
            end
        end
    end

    -- Register via SimpleUI v3.x official external plugin API (QA.register)
    local QA = package.loaded["features/sui_quickactions"]
    if type(QA) ~= "table" then
        local ok_qa, mod = pcall(require, "features/sui_quickactions")
        if ok_qa and type(mod) == "table" then
            QA = mod
        end
    end
    if type(QA) == "table" and type(QA.register) == "function" then
        local already_reg = type(QA.isRegistered) == "function" and QA.isRegistered("gutenberg_store")
        if not already_reg then
            QA.register({
                id                = "gutenberg_store",
                label             = _("Store"),
                icon              = icon_file,
                is_in_place       = true,
                is_async_in_place = true,
                execute           = function(_ctx)
                    self:openStorefront()
                end,
            })
        end
    end

    if self.settings:readSetting("simpleui_pinned") then
        return
    end

    local settings_dir = DataStorage:getSettingsDir()
    local sui_v3_path = settings_dir .. "/simpleui/sui_settings.lua"
    local sui_path = nil
    local is_v3 = false

    if util.fileExists(sui_v3_path) then
        sui_path = sui_v3_path
        is_v3 = true
    elseif util.fileExists(settings_dir .. "/simpleui.lua") then
        sui_path = settings_dir .. "/simpleui.lua"
    elseif util.fileExists(settings_dir .. "/simpleui_settings.lua") then
        sui_path = settings_dir .. "/simpleui_settings.lua"
    else
        return
    end

    local ok, sui = pcall(LuaSettings.open, LuaSettings, sui_path)
    if not ok or not sui then
        return
    end

    if is_v3 then
        sui:saveSetting("simpleui_qa_gutenberg_store", {
            id = "gutenberg_store",
            label = _("Store"),
            kind = "dispatcher",
            action = "gutenberg_store_show",
            icon = icon_file,
        })
    else
        local custom_actions = sui:readSetting("custom_actions")
        if type(custom_actions) ~= "table" then
            custom_actions = {}
        end
        custom_actions["gutenberg_store"] = {
            id = "gutenberg_store",
            label = _("Store"),
            title = _("Store"),
            icon = "gutenberg_store",
            action = "gutenberg_store_show",
            dispatcher_action = "gutenberg_store_show",
            event = "ShowGutenbergStore",
        }
        sui:saveSetting("custom_actions", custom_actions)
    end

    local nav_key = nil
    local candidates = is_v3
        and { "simpleui_bar_tabs", "bottom_bar_tabs", "nav_tabs", "tabs" }
        or  { "bottom_bar_tabs", "nav_tabs", "tabs", "bottom_tabs" }
    for _, candidate in ipairs(candidates) do
        if type(sui:readSetting(candidate)) == "table" then
            nav_key = candidate
            break
        end
    end

    if nav_key then
        local tabs = sui:readSetting(nav_key)
        local already_present = false
        for _, t in ipairs(tabs) do
            if t == "gutenberg_store" or (type(t) == "table" and (t.id == "gutenberg_store" or t.action == "gutenberg_store_show")) then
                already_present = true
                break
            end
        end
        if not already_present then
            if type(tabs[1]) == "string" or #tabs == 0 then
                if #tabs >= 6 then
                    tabs[#tabs] = "gutenberg_store"
                else
                    table.insert(tabs, "gutenberg_store")
                end
            elseif type(tabs[1]) == "table" then
                local entry = {
                    id = "gutenberg_store",
                    label = _("Store"),
                    icon = "gutenberg_store",
                    action = "gutenberg_store_show",
                }
                if #tabs >= 6 then
                    tabs[#tabs] = entry
                else
                    table.insert(tabs, entry)
                end
            end
            sui:saveSetting(nav_key, tabs)
        end
    end

    sui:flush()
    self.settings:saveSetting("simpleui_pinned", true)
    self.settings:flush()
end

function GutenbergStore:addToMainMenu(menu_items)
    menu_items.gutenberg_store = {
        sorting_hint = "search",
        text = _("Unlimited Library"),
        sub_item_table = {
            {
                text = _("Open Store"),
                callback = function()
                    self:openStorefront()
                end,
            },
            {
                text = _("Web Setup & Cookie Upload (QR)"),
                callback = function()
                    self:openWebSetup()
                end,
            },
            {
                text = _("Add Portal: Libby (OverDrive)"),
                callback = function()
                    self:addCompanionTemplate("Libby (OverDrive)", "https://libbyapp.com/")
                end,
            },
            {
                text = _("Add Portal: Oxford Bodleian"),
                callback = function()
                    self:addCompanionTemplate("Oxford Bodleian", "https://solo.bodleian.ox.ac.uk/")
                end,
            },
            {
                text = _("Add Portal: British Library"),
                callback = function()
                    self:addCompanionTemplate("British Library", "https://www.bl.uk/")
                end,
            },
        },
    }
end

function GutenbergStore:onShowGutenbergStore()
    self:openStorefront()
end

function GutenbergStore:onShowGutenbergWebSetup()
    self:openWebSetup()
end

function GutenbergStore:openWebSetup(on_change)
    local ok, url = pcall(function() return WebSetup:start(self, on_change) end)
    if not ok or not url then
        UIManager:show(InfoMessage:new{ text = _("Could not start local web server. Check Wi-Fi connection.") })
        return
    end
    UIManager:show(QRMessage:new{
        text = url,
        title = _("Web Setup & Cookie Upload"),
        info_text = _("Scan on your phone/PC on the same Wi-Fi:\n") .. url .. _("\n\nTap outside or Done when finished."),
        dismiss_callback = function() WebSetup:stop() end,
    })
end

function GutenbergStore:addCompanionTemplate(name, url)
    local custom = self.settings:readSetting("custom_sources") or {}
    table.insert(custom, {
        id = "portal_" .. tostring(os.time()) .. "_" .. tostring(#custom + 1),
        name = name,
        kind = "companion",
        url = url,
    })
    self.settings:saveSetting("custom_sources", custom)
    self.settings:flush()
    UIManager:show(InfoMessage:new{ text = name .. _(" added to Sources!") })
end

function GutenbergStore:getAllSources()
    local list = {}
    for _, s in ipairs(BUILTIN_SOURCES) do
        table.insert(list, s)
    end
    local custom_list = self.settings:readSetting("custom_sources")
    if type(custom_list) == "table" then
        for _, cs in ipairs(custom_list) do
            if type(cs) == "table" and cs.id and cs.name and cs.url then
                table.insert(list, {
                    id = cs.id,
                    name = cs.name,
                    badge = cs.kind == "companion" and "PORTAL" or "SELF-HOSTED",
                    paid = cs.kind == "companion",
                    kind = cs.kind or "opds",
                    url = cs.url,
                    auth = cs.auth,
                    cookie = cs.cookie,
                    default_enabled = true,
                    is_custom = true,
                    description = cs.url,
                })
            end
        end
    end
    return list
end

function GutenbergStore:getSourceById(source_id)
    for _, s in ipairs(self:getAllSources()) do
        if s.id == source_id then
            return s
        end
    end
    return BUILTIN_SOURCES[1]
end

function GutenbergStore:getSourceEnabledMap()
    local saved = self.settings:readSetting("enabled_sources")
    if type(saved) ~= "table" then
        saved = {}
        for _, s in ipairs(BUILTIN_SOURCES) do
            if not s.paid and s.default_enabled then
                saved[s.id] = true
            end
        end
        self.settings:saveSetting("enabled_sources", saved)
        self.settings:flush()
    end
    return saved
end

function GutenbergStore:getEnabledSources()
    local map = self:getSourceEnabledMap()
    local enabled = {}
    for _, s in ipairs(self:getAllSources()) do
        if map[s.id] then
            table.insert(enabled, s)
        end
    end
    if #enabled == 0 then
        table.insert(enabled, BUILTIN_SOURCES[1])
    end
    return enabled
end

-- ============================================================================
-- Top-Right Gear Menu: Checkboxes for Free Sources, (PAID) Sources, & Add Own
-- ============================================================================
function GutenbergStore:showSourcesDialog(parent_view)
    local all_sources = self:getAllSources()
    local enabled_map = self:getSourceEnabledMap()
    local selection = {}
    for _, s in ipairs(all_sources) do
        selection[s.id] = enabled_map[s.id] == true
    end

    local dlg
    dlg = ButtonDialog:new{
        title = _("Library Sources & Catalogs"),
        buttons = {
            {
                {
                    text = _("🌐 Web Setup & Cookie Upload (QR)"),
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        UIManager:close(dlg)
                        self:openWebSetup(function()
                            if parent_view and parent_view.refresh then parent_view:refresh() end
                        end)
                    end,
                },
            },
            {
                {
                    text = _("+ Add Your Own Source (Self-Hosted)"),
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        UIManager:close(dlg)
                        self:showAddCustomSourceDialog(parent_view)
                    end,
                },
            },
            {
                {
                    text = _("Cancel"),
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        UIManager:close(dlg)
                    end,
                },
                {
                    text = _("Apply & Browse"),
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        -- Ensure at least one source stays checked
                        local any_checked = false
                        for _, val in pairs(selection) do
                            if val then
                                any_checked = true
                                break
                            end
                        end
                        if not any_checked then
                            selection["gutenberg"] = true
                        end

                        self.settings:saveSetting("enabled_sources", selection)
                        self.settings:flush()
                        UIManager:close(dlg)

                        if parent_view then
                            if not selection[parent_view.active_source_id] then
                                local enabled = self:getEnabledSources()
                                parent_view.active_source_id = enabled[1].id
                            end
                            self:loadActiveSource(parent_view)
                        end
                    end,
                },
            },
        },
    }

    local list_group = VerticalGroup:new{}
    for _, src in ipairs(all_sources) do
        local tag = src.paid and " (PAID)" or (" (" .. src.badge .. ")")
        local label = string.format("%s%s\n%s", src.name, tag, src.description or "")

        local cb
        cb = CheckButton:new{
            text = label,
            checked = selection[src.id],
            parent = dlg,
            callback = function()
                if src.paid and cb.checked then
                    cb.checked = false
                    selection[src.id] = false
                    UIManager:setDirty(dlg, "ui")
                    self:showPaidSourceNotice(src)
                    return
                end
                selection[src.id] = cb.checked
            end,
        }
        list_group[#list_group + 1] = cb
    end

    local max_h = math.floor(Screen:getHeight() * 0.65)
    local content_size = list_group:getSize()
    if content_size.h > max_h then
        local scroll = ScrollableContainer:new{
            dimen = Geom:new{
                w = dlg.buttontable:getSize().w + ScrollableContainer:getScrollbarWidth(),
                h = max_h,
            },
            show_parent = dlg,
            list_group,
        }
        dlg:addWidget(scroll)
    else
        dlg:addWidget(list_group)
    end

    UIManager:show(dlg)
end

function GutenbergStore:showPaidSourceNotice(src)
    local msg
    if src.id == "oxford_bodleian" then
        msg = _("Oxford Library — Bodleian / SOLO (PAID / Institutional)\n\nDirect unauthenticated catalog browsing is restricted to Oxford SSO / library cardholders.\n\nTip: Free digitized Bodleian public-domain books are available by checking 'Internet Archive (Open Library)' in this menu.")
    elseif src.id == "libby_overdrive" then
        msg = _("Libby / OverDrive Library (PAID / Cardholder)\n\nRequires an active library membership card.\n\nTip: To read Libby loans on KOReader, borrow in Libby as EPUB (.acsm) and open via KOReader's ACSM plugin or Libbee plugin.")
    else
        msg = string.format(_("%s (PAID)\n\nThis catalog requires an active paid subscription or patron login before its OPDS feed can be unlocked."), src.name)
    end
    UIManager:show(InfoMessage:new{
        text = msg,
        timeout = 6,
    })
end

function GutenbergStore:showAddCustomSourceDialog(parent_view)
    local dlg
    dlg = MultiInputDialog:new{
        title = _("Add Self-Hosted / OPDS Library"),
        fields = {
            {
                text = "",
                hint = _("Library Name (e.g., My Calibre / Kavita Server)"),
                input_type = "string",
            },
            {
                text = "http://",
                hint = _("OPDS Feed URL (e.g., http://192.168.1.10:8080/opds)"),
                input_type = "string",
            },
            {
                text = "",
                hint = _("Optional Basic Auth (username:password) — leave blank if open"),
                input_type = "string",
            },
        },
        buttons = {
            {
                {
                    text = _("Cancel"),
                    background = Blitbuffer.COLOR_WHITE,
                    callback = function()
                        UIManager:close(dlg)
                        self:showSourcesDialog(parent_view)
                    end,
                },
                {
                    text = _("Save Source"),
                    background = Blitbuffer.COLOR_WHITE,
                    is_enter_default = true,
                    callback = function()
                        local fields = dlg:getFields()
                        local name = trim(fields[1] or "")
                        local feed_url = trim(fields[2] or "")
                        local creds = trim(fields[3] or "")

                        if name == "" or feed_url == "" or feed_url == "http://" then
                            UIManager:show(InfoMessage:new{
                                text = _("Please enter both a Library Name and an OPDS URL."),
                                timeout = 2,
                            })
                            return
                        end

                        if not feed_url:match("^https?://") then
                            feed_url = "http://" .. feed_url
                        end

                        local new_id = "custom_" .. tostring(os.time())
                        local custom_list = self.settings:readSetting("custom_sources")
                        if type(custom_list) ~= "table" then
                            custom_list = {}
                        end

                        local auth_hdr = nil
                        if creds ~= "" then
                            local mime = require("mime")
                            auth_hdr = "Basic " .. mime.b64(creds)
                        end

                        table.insert(custom_list, {
                            id = new_id,
                            name = name,
                            url = feed_url,
                            auth = auth_hdr,
                        })
                        self.settings:saveSetting("custom_sources", custom_list)

                        local enabled_map = self:getSourceEnabledMap()
                        enabled_map[new_id] = true
                        self.settings:saveSetting("enabled_sources", enabled_map)
                        self.settings:flush()

                        UIManager:close(dlg)
                        UIManager:show(InfoMessage:new{
                            text = string.format(_("Added '%s' and enabled it in your store."), name),
                            timeout = 2,
                        })

                        if parent_view then
                            parent_view.active_source_id = new_id
                            self:loadActiveSource(parent_view)
                        end
                    end,
                },
            },
        },
    }
    UIManager:show(dlg)
    dlg:onShowKeyboard()
end

-- ============================================================================
-- Catalog Fetching & Book Borrowing
-- ============================================================================
function GutenbergStore:getBooksDir()
    local custom = self.settings:readSetting("books_dir")
    if type(custom) == "string" and custom ~= "" then
        return custom
    end
    if lfs.attributes("/mnt/us", "mode") == "directory" then
        return DEFAULT_BOOKS_DIR
    end
    if lfs.attributes("/mnt/onboard", "mode") == "directory" then
        return "/mnt/onboard/Books/UnlimitedLibrary"
    end
    return DataStorage:getDataDir() .. "/unlimited_library_books"
end

function GutenbergStore:getBorrowedList()
    local list = self.settings:readSetting("borrowed_books")
    return type(list) == "table" and list or {}
end

function GutenbergStore:isBookBorrowed(book_id)
    for _, entry in ipairs(self:getBorrowedList()) do
        if entry.id == book_id and entry.filepath and util.fileExists(entry.filepath) then
            return true
        end
    end
    return false
end

function GutenbergStore:getCachedCoverPath(book)
    if not book or not book.id then
        return nil
    end
    local safe_id = fat32_safe_filename(tostring(book.id))
    return string.format("%s/cov_%s.jpg", self.cover_cache_dir, safe_id)
end

function GutenbergStore:downloadCoversForBooks(books, auth_header)
    if type(books) ~= "table" then
        return
    end
    for i = 1, math.min(#books, 6) do
        local book = books[i]
        local cover_url = extract_cover_url(book)
        local cover_path = self:getCachedCoverPath(book)
        if cover_url and cover_path and not util.fileExists(cover_path) then
            local img_data = http_get_body(cover_url, 0, auth_header)
            if img_data and #img_data > 200 then
                local f = io.open(cover_path, "wb")
                if f then
                    f:write(img_data)
                    f:close()
                end
            end
        end
    end
end

function GutenbergStore:openStorefront()
    local enabled = self:getEnabledSources()
    local initial_source = enabled[1] and enabled[1].id or "gutenberg"
    local view = StorefrontView:new{
        plugin = self,
        active_tab = "home",
        active_genre_idx = 1,
        active_source_id = initial_source,
        books = {},
        page_num = 1,
    }
    UIManager:show(view)
    UIManager:nextTick(function()
        self:loadActiveSource(view)
    end)
end

function GutenbergStore:loadActiveSource(view)
    local src = self:getSourceById(view.active_source_id)
    if not src or src.kind == "gutendex" then
        self:loadGenre(view, view.active_genre_idx or 1)
    elseif src.kind == "companion" then
        UIManager:show(QRMessage:new{
            text = src.url,
            title = src.name,
            info_text = _("Open in your phone/PC browser to sign in:\n") .. src.url,
        })
    elseif src.kind == "opds" then
        self:fetchOpdsFeed(view, src.url, 1, src.auth, src.cookie)
    end
end

function GutenbergStore:loadGenre(view, genre_idx)
    local genre = GENRES[genre_idx] or GENRES[1]
    local api_url = GUTENDEX_BASE .. "?" .. genre.query
    self:fetchCatalogUrl(view, api_url, 1)
end

function GutenbergStore:promptSearch(view)
    local dlg
    dlg = InputDialog:new{
        title = _("Search Free Books"),
        input = view.search_query or "",
        input_hint = _("Title or author (e.g. Sherlock Holmes, Austen)"),
        buttons = {
            {
                {
                    text = _("Cancel"),
                    callback = function()
                        UIManager:close(dlg)
                    end,
                },
                {
                    text = _("Search"),
                    is_enter_default = true,
                    callback = function()
                        local q = trim(dlg:getInputText() or "")
                        UIManager:close(dlg)
                        if q == "" then
                            return
                        end
                        view.active_tab = "home"
                        view.active_source_id = "gutenberg"
                        view.search_query = q
                        local encoded = urlmod.escape(q)
                        local api_url = GUTENDEX_BASE .. "?search=" .. encoded
                        self:fetchCatalogUrl(view, api_url, 1)
                    end,
                },
            },
        },
    }
    UIManager:show(dlg)
    dlg:onShowKeyboard()
end

function GutenbergStore:fetchCatalogUrl(view, api_url, page_num)
    local src = self:getSourceById(view.active_source_id)
    if src and src.kind == "opds" then
        self:fetchOpdsFeed(view, api_url, page_num, src.auth)
        return
    end

    NetworkMgr:runWhenOnline(function()
        local loading = InfoMessage:new{
            text = _("Loading Project Gutenberg…"),
            timeout = 0,
        }
        UIManager:show(loading)

        local body, err = http_get_body(api_url)
        if not body then
            UIManager:close(loading)
            UIManager:show(InfoMessage:new{
                text = string.format(_("Could not connect: %s"), err or ""),
                timeout = 3,
            })
            return
        end

        local ok, decoded = pcall(json.decode, body)
        if not ok or type(decoded) ~= "table" or type(decoded.results) ~= "table" then
            UIManager:close(loading)
            UIManager:show(InfoMessage:new{
                text = _("Invalid catalog response."),
                timeout = 3,
            })
            return
        end

        local epub_books = {}
        for _, item in ipairs(decoded.results) do
            if extract_epub_url(item) then
                table.insert(epub_books, item)
            end
            if #epub_books >= 6 then
                break
            end
        end

        self:downloadCoversForBooks(epub_books)
        UIManager:close(loading)

        view.books = epub_books
        view.next_url = decoded.next
        view.page_num = page_num or 1
        view:refresh()
    end)
end

function GutenbergStore:fetchOpdsFeed(view, feed_url, page_num, auth_header, cookie_header)
    local is_local = feed_url:match("^https?://127%.") or feed_url:match("^https?://localhost") or feed_url:match("^https?://192%.168%.") or feed_url:match("^https?://10%.")
    local runner = is_local and function(fn) fn() end or function(fn) NetworkMgr:runWhenOnline(fn) end

    runner(function()
        local loading = InfoMessage:new{
            text = _("Loading OPDS Catalog…"),
            timeout = 0,
        }
        UIManager:show(loading)

        local body, err = http_get_body(feed_url, 0, auth_header, cookie_header)
        if not body then
            UIManager:close(loading)
            UIManager:show(InfoMessage:new{
                text = string.format(_("Could not load catalog: %s"), err or ""),
                timeout = 3,
            })
            return
        end

        local parsed_books, next_url = parse_opds_entries(body, feed_url)
        local slice = {}
        for i = 1, math.min(#parsed_books, 6) do
            table.insert(slice, parsed_books[i])
        end

        self:downloadCoversForBooks(slice, auth_header)
        UIManager:close(loading)

        view.books = slice
        view.next_url = next_url
        view.page_num = page_num or 1
        view:refresh()
    end)
end

function GutenbergStore:showBookDetails(book, view)
    if not book then
        return
    end
    local title = book.title or _("Untitled")
    local author = extract_authors(book)
    local downloads = tonumber(book.download_count) or 0
    local subjects = ""
    if type(book.subjects) == "table" and #book.subjects > 0 then
        local top = {}
        for i = 1, math.min(#book.subjects, 3) do
            table.insert(top, book.subjects[i])
        end
        subjects = "\nGenres: " .. table.concat(top, " • ")
    end

    local borrowed = self:isBookBorrowed(book.id)
    local dlg
    local buttons = {
        {
            {
                text = borrowed and _("Read Now (Borrowed)") or _("Borrow & Read Free"),
                background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    UIManager:close(dlg)
                    self:borrowAndReadBook(book, view)
                end,
            },
        },
    }

    if borrowed then
        table.insert(buttons, {
            {
                text = _("Return Book (Delete EPUB)"),
                background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    UIManager:close(dlg)
                    self:returnBook(book.id)
                    if view then
                        view:refresh()
                    end
                end,
            },
        })
    end

    table.insert(buttons, {
        {
            text = _("Close"),
            background = Blitbuffer.COLOR_WHITE,
            callback = function()
                UIManager:close(dlg)
            end,
        },
    })

    local meta_line = downloads > 0 and string.format("\nDownloads: %d%s", downloads, subjects) or subjects
    dlg = ButtonDialog:new{
        title = string.format("%s\nBy %s%s", title, author, meta_line),
        buttons = buttons,
    }
    UIManager:show(dlg)
end

function GutenbergStore:borrowAndReadBook(book, view)
    local list = self:getBorrowedList()
    for _, entry in ipairs(list) do
        if entry.id == book.id and entry.filepath and util.fileExists(entry.filepath) then
            if view then
                view:onClose()
            end
            self:openBorrowedBook(entry)
            return
        end
    end

    local epub_url = extract_epub_url(book)
    if not epub_url then
        UIManager:show(InfoMessage:new{
            text = _("No EPUB format available for this title."),
            timeout = 3,
        })
        return
    end

    local src = view and self:getSourceById(view.active_source_id) or nil
    local auth_header = src and src.auth or nil
    local is_local = epub_url:match("^https?://127%.") or epub_url:match("^https?://localhost") or epub_url:match("^https?://192%.168%.") or epub_url:match("^https?://10%.")
    local runner = is_local and function(fn) fn() end or function(fn) NetworkMgr:runWhenOnline(fn) end

    runner(function()
        local msg = InfoMessage:new{
            text = string.format(_("Downloading '%s'…"), book.title or "Book"),
            timeout = 0,
        }
        UIManager:show(msg)

        local src = self:getSourceById(book.source_id)
        local epub_bytes, err = http_get_body(epub_url, 0, auth_header, src and src.cookie or nil)
        UIManager:close(msg)

        if not epub_bytes or #epub_bytes < 512 then
            UIManager:show(InfoMessage:new{
                text = string.format(_("Download failed: %s"), err or "Empty file"),
                timeout = 3,
            })
            return
        end

        local books_dir = self:getBooksDir()
        util.makePath(books_dir)

        local safe_title = fat32_safe_filename(book.title or ("lib_" .. tostring(book.id)))
        local safe_id = fat32_safe_filename(tostring(book.id))
        local filename = string.format("%s_%s.epub", safe_title, safe_id)
        local filepath = string.format("%s/%s", books_dir, filename)

        local f, ferr = io.open(filepath, "wb")
        if not f then
            UIManager:show(InfoMessage:new{
                text = string.format(_("Could not save EPUB: %s"), ferr or ""),
                timeout = 3,
            })
            return
        end
        f:write(epub_bytes)
        f:close()

        local updated = {}
        table.insert(updated, {
            id = book.id,
            title = book.title or _("Untitled"),
            author = extract_authors(book),
            filepath = filepath,
            borrowed_at = os.time(),
        })
        for _, existing in ipairs(list) do
            if existing.id ~= book.id then
                table.insert(updated, existing)
            end
        end
        self.settings:saveSetting("borrowed_books", updated)
        self.settings:flush()

        if view then
            view:onClose()
        end
        FileManager:openFile(filepath)
    end)
end

function GutenbergStore:openBorrowedBook(entry)
    if not entry or not entry.filepath or not util.fileExists(entry.filepath) then
        UIManager:show(InfoMessage:new{
            text = _("Book file not found on Kindle. Please re-borrow it."),
            timeout = 3,
        })
        return
    end
    FileManager:openFile(entry.filepath)
end

function GutenbergStore:returnBook(book_id)
    local list = self:getBorrowedList()
    local kept = {}
    local removed_title = nil
    for _, entry in ipairs(list) do
        if entry.id == book_id then
            removed_title = entry.title
            if entry.filepath and util.fileExists(entry.filepath) then
                os.remove(entry.filepath)
            end
            local sdr = entry.filepath and entry.filepath:gsub("%.epub$", ".sdr")
            if sdr and lfs.attributes(sdr, "mode") == "directory" then
                util.purgeDir(sdr)
            end
        else
            table.insert(kept, entry)
        end
    end
    self.settings:saveSetting("borrowed_books", kept)
    self.settings:flush()

    if removed_title then
        UIManager:show(InfoMessage:new{
            text = string.format(_("Returned '%s' and freed storage."), removed_title),
            timeout = 2,
        })
    end
end

return GutenbergStore
