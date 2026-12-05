local socket = require("socket")
local UIManager = require("ui/uimanager")

local WebSetup = {}

local function urlDecode(s)
    if not s then return "" end
    return (s:gsub("+", " "):gsub("%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end))
end

local function htmlEscape(s)
    return tostring(s or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")
end

function WebSetup.parseCookieFile(raw)
    if not raw or raw == "" then return "" end
    local trimmed = raw:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed:sub(1, 1) == "[" or trimmed:sub(1, 1) == "{" then
        local ok, json = pcall(require, "json")
        if ok then
            local dec_ok, data = pcall(json.decode, trimmed)
            if dec_ok and type(data) == "table" then
                local list = data.cookies or data
                local pairs_out = {}
                for _, c in ipairs(list) do
                    if type(c) == "table" and c.name and c.value then
                        table.insert(pairs_out, tostring(c.name) .. "=" .. tostring(c.value))
                    end
                end
                if #pairs_out > 0 then return table.concat(pairs_out, "; ") end
            end
        end
    end
    local pairs_out = {}
    for line in trimmed:gmatch("[^\r\n]+") do
        if not line:match("^#") and line:find("\t") then
            local cols = {}
            for col in (line .. "\t"):gmatch("([^\t]*)\t") do
                table.insert(cols, col)
            end
            if #cols >= 7 and cols[6] ~= "" then
                table.insert(pairs_out, cols[6] .. "=" .. cols[7])
            end
        end
    end
    if #pairs_out > 0 then return table.concat(pairs_out, "; ") end
    return trimmed:gsub("^Cookie:%s*", "")
end

function WebSetup:getLocalIP()
    local udp = socket.udp()
    udp:setpeername("8.8.8.8", 80)
    local ip = udp:getsockname()
    udp:close()
    return ip or "127.0.0.1"
end

function WebSetup:buildPage(msg)
    local rows = {}
    local custom = self.store.settings:readSetting("custom_sources") or {}
    for _, s in ipairs(custom) do
        table.insert(rows, string.format(
            '<li><b>%s</b> (%s) <form style="display:inline" method="POST" action="/delete?pin=%s"><input type="hidden" name="id" value="%s"><button type="submit">Remove</button></form></li>',
            htmlEscape(s.name), htmlEscape(s.kind or "opds"), self.pin, htmlEscape(s.id)))
    end
    local notice = msg and ('<p style="padding:10px;background:#e6ffed;border:1px solid #28a745;">' .. htmlEscape(msg) .. '</p>') or ""
    return '<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">'
        .. '<title>KOReader Unlimited Library Setup</title>'
        .. '<style>body{font-family:sans-serif;max-width:560px;margin:20px auto;padding:0 16px;line-height:1.4}'
        .. 'input,select,textarea,button{width:100%;padding:10px;margin:6px 0 12px;box-sizing:border-box;font-size:15px}'
        .. 'button{background:#111;color:#fff;border:0;border-radius:6px;cursor:pointer}</style></head><body>'
        .. '<h2>Kindle Library Setup</h2>' .. notice
        .. '<form method="POST" action="/add?pin=' .. self.pin .. '" enctype="multipart/form-data">'
        .. '<label>Library Name</label><input name="name" required placeholder="e.g. My Calibre / Oxford">'
        .. '<label>Type</label><select name="kind"><option value="opds">OPDS / Calibre Feed</option><option value="companion">Web Portal (QR Link)</option></select>'
        .. '<label>URL</label><input name="url" required placeholder="https://...">'
        .. '<label>Basic Auth (username:password, optional)</label><input name="auth" placeholder="user:pass">'
        .. '<label>Upload cookies.txt / cookies.json (optional)</label><input type="file" name="cookie_file" accept=".txt,.json">'
        .. '<label>Or Paste Cookie Header (optional)</label><textarea name="cookie_text" rows="2" placeholder="session=...; token=..."></textarea>'
        .. '<button type="submit">Save to Kindle</button></form>'
        .. '<h3>Custom Sources</h3><ul>' .. table.concat(rows) .. '</ul></body></html>'
end

local function parseMultipart(body, boundary)
    local fields = {}
    local sep = "--" .. boundary
    for part in (body .. sep):gmatch(sep .. "(.-)\r\n" .. sep) do
        local hdr, val = part:match("^\r\n(.-)\r\n\r\n(.*)$")
        if hdr then
            local name = hdr:match('name="([^"]+)"')
            if name then fields[name] = val end
        end
    end
    return fields
end

local function parseForm(body)
    local fields = {}
    for k, v in body:gmatch("([^&=]+)=([^&=]*)") do
        fields[urlDecode(k)] = urlDecode(v)
    end
    return fields
end

function WebSetup:handleClient(client)
    client:settimeout(1)
    local req_line = client:receive("*l")
    if not req_line then client:close() return end
    local method, path = req_line:match("^(%S+)%s+(%S+)")
    local headers = {}
    while true do
        local line = client:receive("*l")
        if not line or line == "" then break end
        local k, v = line:match("^([^:]+):%s*(.*)$")
        if k then headers[k:lower()] = v end
    end
    local pin = path and path:match("[?&]pin=([^&]+)")
    if pin ~= self.pin then
        client:send("HTTP/1.1 403 Forbidden\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nInvalid PIN")
        client:close()
        return
    end
    local len = tonumber(headers["content-length"] or "0") or 0
    local body = len > 0 and (client:receive(len) or "") or ""
    local msg
    if method == "POST" and path:match("^/add") then
        local ct = headers["content-type"] or ""
        local boundary = ct:match("boundary=([^;%s]+)")
        local f = boundary and parseMultipart(body, boundary) or parseForm(body)
        if f.name and f.name ~= "" and f.url and f.url ~= "" then
            local raw_cookie = (f.cookie_file and f.cookie_file ~= "") and f.cookie_file or f.cookie_text
            local custom = self.store.settings:readSetting("custom_sources") or {}
            local id = "custom_" .. tostring(os.time()) .. "_" .. tostring(#custom + 1)
            table.insert(custom, {
                id = id,
                name = f.name,
                kind = f.kind or "opds",
                url = f.url,
                auth = (f.auth and f.auth ~= "") and f.auth or nil,
                cookie = self.parseCookieFile(raw_cookie),
            })
            self.store.settings:saveSetting("custom_sources", custom)
            self.store.settings:flush()
            msg = "Saved '" .. f.name .. "' to Kindle!"
            if self.on_change then self.on_change() end
        end
    elseif method == "POST" and path:match("^/delete") then
        local f = parseForm(body)
        if f.id then
            local custom = self.store.settings:readSetting("custom_sources") or {}
            local updated = {}
            for _, s in ipairs(custom) do
                if s.id ~= f.id then table.insert(updated, s) end
            end
            self.store.settings:saveSetting("custom_sources", updated)
            self.store.settings:flush()
            msg = "Source removed."
            if self.on_change then self.on_change() end
        end
    end
    local html = self:buildPage(msg)
    client:send("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: " .. #html .. "\r\nConnection: close\r\n\r\n" .. html)
    client:close()
end

function WebSetup:start(store, on_change)
    self:stop()
    self.store = store
    self.on_change = on_change
    self.pin = tostring(math.random(1000, 9999))
    self.server = assert(socket.bind("*", 8765))
    self.server:settimeout(0)
    local function poll()
        if not self.server then return end
        local client = self.server:accept()
        if client then pcall(function() self:handleClient(client) end) end
        self.timer = UIManager:scheduleIn(0.1, poll)
    end
    self.timer = UIManager:scheduleIn(0.1, poll)
    return "http://" .. self:getLocalIP() .. ":8765/?pin=" .. self.pin
end

function WebSetup:stop()
    if self.timer then UIManager:unschedule(self.timer) self.timer = nil end
    if self.server then self.server:close() self.server = nil end
end

return WebSetup
