-- =====================================================================
-- HERGI PROXY - BJ / BTK  |  Rombak total ke Bothax Lua API
-- Lock : WL 242 | DL 1796 | BGL 7188 | Black Gem Lock 11550
-- Rate : 100 WL = 1 DL | 100 DL = 1 BGL | 100 BGL = 1 BLACK (1.000.000 WL)
-- =====================================================================

-- Kalau script di-load ulang: matikan hook & thread versi lama
_G.HG_RUN = (_G.HG_RUN or 0) + 1
local RUN = _G.HG_RUN
for _, h in ipairs({ "hg_send", "hg_raw", "hg_var", "hg_draw", "hg_ui", "hg_tap_pull" }) do pcall(RemoveHook, h) end

-- =====================================================================
-- LISENSI (WHITELIST UID)
-- Tambah pembeli baru: tambah satu baris  [UID] = "catatan",
-- =====================================================================
local LICENSED_UIDS = {
    [1346501] = "Buyer 1",
}

-- Webhook Discord: log pemakaian (GrowID + UID). Kosongkan / biarkan "XXXX" untuk menonaktifkan.
local WEBHOOK_URL = "https://discord.com/api/webhooks/1581932401343336519/RV5x6dPHunECVdwQqWiz19wKroCNruTacU3TGgj2zbaikRU3k--l9Pgu-eqXUVVRrBWT"

local function jsonEsc(s)
    s = tostring(s or "")
    s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", ""):gsub("\n", "\\n")
    return s
end

local function sendLicenseLog(ok, name, uid)
    if WEBHOOK_URL:find("XXXX", 1, true) then return end
    if type(MakeRequest) ~= "function" then return end
    local world = "?"
    local okW, w = pcall(GetWorld)
    if okW and type(w) == "table" and w.name then world = w.name end
    local okT, ts = pcall(os.date, "!%Y-%m-%dT%H:%M:%SZ")
    local body = '{"username":"Hergi Proxy","embeds":[{"title":"'
        .. (ok and "Script dipakai" or "Akses ditolak")
        .. '","color":' .. (ok and 5763719 or 15548997)
        .. (okT and (',"timestamp":"' .. ts .. '"') or "")
        .. ',"fields":[{"name":"GrowID","value":"' .. jsonEsc(name) .. '","inline":true}'
        .. ',{"name":"UID","value":"' .. jsonEsc(uid) .. '","inline":true}'
        .. ',{"name":"World","value":"' .. jsonEsc(world) .. '","inline":true}]}]}'
    pcall(MakeRequest, WEBHOOK_URL, "POST", { ["Content-Type"] = "application/json" }, body)
end

do
    local me   = GetLocal()
    local uid  = me and tonumber(me.userid or me.uid or me.user_id)
    local name = tostring(me and me.name or "?"):gsub("`.", "")
    if not uid or uid == 0 or not LICENSED_UIDS[uid] then
        local msg = "`4[HERGI] Akses ditolak. `wUID kamu: `2" .. tostring(uid or "?")
            .. " `w- kirim UID ini ke penjual untuk membeli akses."
        pcall(SendVariantList, { [0] = "OnTextOverlay", [1] = msg }, -1, 0)
        pcall(LogToConsole, msg)
        pcall(RunThread, function() sendLicenseLog(false, name, uid or "?") end)
        return -- hentikan script, tidak ada hook yang terpasang
    end
    pcall(RunThread, function() sendLicenseLog(true, name, uid) end)
end

-- =====================================================================
-- 1. KONFIGURASI
-- =====================================================================
local ID_BLACK = 11550
local ID_BGL   = 7188
local ID_DL    = 1796
local ID_WL    = 242

local ID_PHONE  = 3898    -- item Telephone di world
local PHONE_NUM = 53785   -- nomor telepon konversi DL -> BGL
local ID_GEMS   = 112
local CHAND_IDS = { 340, 5640 } -- Chandelier / Remote Magplant (prioritas urut)

-- level: 1=WL 2=DL 3=BGL 4=BLACK
local LV = {
    { id = ID_WL,    value = 1,       name = "WL"    },
    { id = ID_DL,    value = 100,     name = "DL"    },
    { id = ID_BGL,   value = 10000,   name = "BGL"   },
    { id = ID_BLACK, value = 1000000, name = "BLACK" },
}
local LOCK_VALUE = {
    [ID_WL] = 1, [ID_DL] = 100, [ID_BGL] = 10000, [ID_BLACK] = 1000000,
}
local UNIT_LEVEL = { WL = 1, DL = 2, BGL = 3, BLACK = 4, BLK = 4 }

-- =====================================================================
-- 2. STATE
-- =====================================================================
local S = {
    tax = 5, mode = "BJ",
    safe = true, reach = 3, delay = 1.5, -- delay = pengali SEMUA jeda (/delay 2)
               -- Safe Mode (anti speedhack): jalan biasa + jeda acak; reach = jarak (tile) tanpa perlu pindah
    autoConvert = false, autoPut = false,
    waiting = nil,
    total = 0, drop = 0, taxAmt = 0,   -- hasil game terakhir
    cg1 = 0, cg2 = 0,                  -- gems kiri / kanan
    profitPct = 5,                     -- % tax profit yg di-drop ke /sbet (dari total pot)
    profitAmt = 0,                     -- hasil hitung profit game terakhir
}

local pos = {
    box1 = {}, box2 = {}, win1 = {}, win2 = {},
    sbet = {}, back = {}, phone = {},
    kiri = {}, kanan = {}, pl1 = {}, pl2 = {},
}

local THEMES = {
    red     = { chk = "chk_red",     border = "255,39,29,255",  bg = "60,10,20,210", text = "`4", label = "Crazy Red"   },
    purple  = { chk = "chk_purple",  border = "235,183,255,255", bg = "43,34,74,200", text = "`5", label = "Pinky Purple" },
    default = { chk = "chk_default", border = "191,218,255,255", bg = "10,25,50,210", text = "`3", label = "Light Blue"  },
    yellow  = { chk = "chk_yellow",  border = "255,238,125,255", bg = "40,30,10,210", text = "`9", label = "Yellow"      },
    green   = { chk = "chk_green",   border = "73,252,0,255",    bg = "15,45,25,210", text = "`2", label = "Green"       },
    black   = { chk = "chk_black",   border = "50,50,50,255",    bg = "0,0,0,235",    text = "`b", label = "Black"       },
}
local THEME_ORDER = { "red", "purple", "default", "yellow", "green", "black" }
local themeName = "purple"
local WRENCH_LABEL = { pull = "`2PULL", kick = "`4KICK", world_ban = "`4BAN" }
local function theme() return THEMES[themeName] end

-- =====================================================================
-- 3. HELPER UMUM
-- =====================================================================
local function overlay(str)
    SendVariantList({ [0] = "OnTextOverlay", [1] = str }, -1, 0)
end

local function showDialog(str)
    SendVariantList({ [0] = "OnDialogRequest", [1] = str }, -1, 0)
end

local function pubChat(str)
    SendPacket(2, "action|input\n|text|" .. str)
end

-- Nama akun tanpa kode warna (untuk chat publik)
local function myName()
    local me = GetLocal()
    local n = me and me.name or "Player"
    n = n:gsub("`.", "")
    return n
end

-- Warna nama lock sama seperti Osas BTK Script
local DROP_NAME = { "`9World Lock", "`1Diamond Lock", "`eBlue Gem Lock", "`bBlack Gem Lock" }

-- Prefix chat publik (dulu [Osas], sekarang [Hergi])
local HG_TAG = "`0[`@Hergi`0] "

local function say(str)
    pubChat(HG_TAG .. str)
end

-- Satu baris per jenis lock: "[Hergi] [DROP] 5 Blue Gem Lock"
local function dropChat(counts)
    local lines = {}
    for i = 4, 1, -1 do
        if counts[i] > 0 then
            lines[#lines + 1] = HG_TAG .. "`2[DROP] `2" .. counts[i] .. " " .. DROP_NAME[i]
        end
    end
    return lines
end

local function bubble(str)
    local me = GetLocal()
    if me and me.netid then
        SendVariantList({ [0] = "OnTalkBubble", [1] = me.netid, [2] = "`w" .. str }, -1, 0)
    end
end

local function inv(id)
    for _, it in pairs(GetInventory() or {}) do
        if it.id == id then return it.amount end
    end
    return 0
end

local function valid(p) return p and p.x ~= nil and p.y ~= nil end

math.randomseed((os.time and os.time()) or 12345)

-- Jeda: saat Safe Mode ON waktunya diacak 90% - 140% supaya pola tidak persis sama tiap ronde
local function pause(ms)
    ms = ms * S.delay
    if S.safe then ms = ms * (0.9 + math.random() * 0.5) end
    Sleep(math.floor(ms))
end

local function myTile()
    local me = GetLocal()
    if not me then return 0, 0 end
    return math.floor(me.pos.x / 32), math.floor(me.pos.y / 32)
end

-- ---------- Green box visual ----------
local GB = { token = 0, duration = 3000 }

local function greenBox(x, y)
    x = math.floor(tonumber(x) or -1)
    y = math.floor(tonumber(y) or -1)
    if x < 0 or y < 0 then return end
    local encoded = tonumber(string.format("%02d%02d", y, x))
    if not encoded then return end
    GB.token = GB.token + 1
    local token = GB.token
    pcall(SendPacketRaw, true, { type = 38, netid = encoded })
    RunThread(function()
        Sleep(GB.duration)
        if token == GB.token then
            pcall(SendPacketRaw, true, { type = 38, netid = 0 })
        end
    end)
end

local function greenBoxPos(p)
    if valid(p) then greenBox(p.x, p.y) end
end

-- ---------- Format & hitung lock ----------
local function fmt(total)
    total = total or 0
    local parts = {}
    for i = 4, 1, -1 do
        local n = math.floor(total / LV[i].value)
        total = total % LV[i].value
        if n > 0 then parts[#parts + 1] = n .. " " .. LV[i].name end
    end
    if #parts == 0 then return "0 WL" end
    return table.concat(parts, " ")
end

-- Pecah total WL jadi {wl, dl, bgl, black}, pecahan terbesar = maxLevel
local function splitUpTo(total, maxLevel)
    local c = { 0, 0, 0, 0 }
    for i = maxLevel or 4, 1, -1 do
        c[i] = math.floor(total / LV[i].value)
        total = total % LV[i].value
    end
    return c
end

local function totalWL()
    local t = 0
    for i = 1, 4 do t = t + inv(LV[i].id) * LV[i].value end
    return t
end

-- =====================================================================
-- 4. CONVERT LOCK  (WL <-> DL <-> BGL <-> BLACK)
-- =====================================================================
local autoConvertPaused = false
local pauseCount = 0

local function pauseConvert()
    pauseCount = pauseCount + 1
    autoConvertPaused = true
end

local function resumeConvert()
    pauseCount = math.max(0, pauseCount - 1)
    autoConvertPaused = pauseCount > 0
end

local function withPause(fn)
    pauseConvert()
    local ok, res = pcall(fn)
    resumeConvert()
    if not ok then LogToConsole("`4[HERGI] Error: " .. tostring(res)) end
    return res
end

-- Telephone: auto-cari yang terdekat, atau set manual lewat /setph
local function ensurePhone(silent)
    local p = pos.phone
    if valid(p) then
        local t = GetTile(p.x, p.y)
        if t and t.fg == ID_PHONE then return true end
    end
    local mx, my = myTile()
    local best, bestDist
    for _, t in pairs(GetTiles() or {}) do
        if t.fg == ID_PHONE then
            local d = (t.x - mx) ^ 2 + (t.y - my) ^ 2
            if not bestDist or d < bestDist then best, bestDist = t, d end
        end
    end
    if best then
        pos.phone = { x = best.x, y = best.y }
        return true
    end
    if not silent then overlay("`4Telephone tidak ketemu di world! Pakai /setph") end
    return false
end

-- Paket konversi (satu langkah)
local function pktWLtoDL()
    SendPacketRaw(false, { type = 10, value = ID_WL })
end

local function pktDLtoBGL()
    if not ensurePhone(true) then return end
    SendPacket(2,
        "action|dialog_return\n" ..
        "dialog_name|telephone\n" ..
        "num|" .. PHONE_NUM .. "|\n" ..
        "x|" .. pos.phone.x .. "|\n" ..
        "y|" .. pos.phone.y .. "|\n" ..
        "buttonClicked|bglconvert"
    )
end

local function pktBGLtoBlack()
    SendPacket(2,
        "action|dialog_return\n" ..
        "dialog_name|info_box\n" ..
        "buttonClicked|make_bgl"
    )
end

local function convertDLToBGL()
    if not ensurePhone(true) then return end
    while not autoConvertPaused and inv(ID_DL) >= 100 do
        local before = inv(ID_DL)
        pktDLtoBGL()
        Sleep(1000)
        if inv(ID_DL) >= before then break end
    end
end

local function convertBGLToBlack()
    while not autoConvertPaused and inv(ID_BGL) >= 100 do
        local beforeBGL = inv(ID_BGL)
        local beforeBlack = inv(ID_BLACK)
        pktBGLtoBlack()
        Sleep(1000)
        if inv(ID_BGL) >= beforeBGL and inv(ID_BLACK) <= beforeBlack then
            break
        end
    end
end

local function convertWLToDL()
    while not autoConvertPaused and inv(ID_WL) >= 100 do
        local before = inv(ID_WL)
        pktWLtoDL()
        Sleep(600)
        if inv(ID_WL) >= before then break end
    end
end

local function convertAll()
    convertWLToDL()
    convertDLToBGL()
    convertBGLToBlack()
end

local STEP_UP = { pktWLtoDL, pktDLtoBGL, pktBGLtoBlack }

local function useItem(id)
    SendPacketRaw(false, { type = 10, value = id })
end

-- Format drop Bothax: dialog_name|drop, item_drop|ID|, item_count|N
local function dropItem(id, count)
    if count <= 0 then return end
    SendPacket(2, "action|dialog_return\ndialog_name|drop\nitem_drop|" .. id .. "|\nitem_count|" .. count .. "\n\n")
    Sleep(250)
end

-- Susun isi tas sesuai kebutuhan need = {wl, dl, bgl, black}
-- Gabung ke atas kalau perlu, pecah ke bawah kalau kurang.
local function balance(need)
    local function have(i) return inv(LV[i].id) end

    local function satisfied()
        for i = 1, 4 do
            if have(i) < need[i] then return false end
        end
        return true
    end

    -- Ambil +1 unit di level i dengan memecah level di atasnya
    local function breakInto(i, depth)
        local up = i + 1
        if up > 4 or depth > 4 then return false end
        if have(up) <= need[up] then
            if not breakInto(up, depth + 1) then return false end
        end
        if have(up) <= need[up] then return false end
        useItem(LV[up].id)
        Sleep(400)
        return true
    end

    if satisfied() then return true end

    for _ = 1, 2 do
        -- Gabung ke atas (WL->DL->BGL->BLACK) bila ada kekurangan di level atas
        local eff = { [4] = need[4] }
        for i = 3, 1, -1 do
            eff[i] = need[i] + 100 * math.max(0, eff[i + 1] - have(i + 1))
        end
        for i = 1, 3 do
            local tries = 0
            while have(i + 1) < eff[i + 1] and have(i) - need[i] >= 100 and tries < 15 do
                local before = have(i)
                STEP_UP[i]()
                Sleep(450)
                tries = tries + 1
                if have(i) >= before then break end
            end
        end

        -- Pecah ke bawah (BLACK->BGL->DL->WL)
        for i = 3, 1, -1 do
            local tries = 0
            while have(i) < need[i] and tries < 20 do
                if not breakInto(i, 0) then break end
                tries = tries + 1
            end
        end

        if satisfied() then return true end
    end
    return satisfied()
end

-- Drop jumlah per level, dipecah max 200 per drop
local function dropCounts(counts, opts)
    opts = opts or {}
    for i = 4, 1, -1 do
        local left = counts[i]
        while left > 0 do
            local n = math.min(left, 200)
            if opts.before then opts.before() end
            dropItem(LV[i].id, n)
            Sleep(opts.gap or 80)
            left = left - n
        end
    end
end

-- Susun + drop nilai (dalam WL). maxLevel = pecahan terbesar yg dipakai.
local function dropValue(total, maxLevel, opts)
    opts = opts or {}
    if not total or total <= 0 then return false end
    if totalWL() < total then
        overlay("`4Gagal! Lock di tas tidak cukup.")
        return false
    end
    local counts = splitUpTo(total, maxLevel or 4)
    return withPause(function()
        local okBal = balance(counts)
        if not okBal then
            overlay("`4Gagal menyusun pecahan lock!")
            return false
        end
        Sleep(80)
        if opts.log then
            -- hanya tampil di chat log lokal (tidak dikirim ke world)
            local lines = opts.log(counts)
            for _, line in ipairs(lines) do LogToConsole(line) end
        end
        if opts.chat then
            local msg = type(opts.chat) == "function" and opts.chat(counts) or opts.chat
            if type(msg) == "table" then
                for _, line in ipairs(msg) do
                    pubChat(line)
                    Sleep(200)
                end
            else
                pubChat(msg)
            end
        end
        if opts.bubble then bubble(opts.bubble) end
        dropCounts(counts, opts)
        return true
    end)
end

-- =====================================================================
-- 5. OBJEK DI LANTAI (BET / GEMS)
-- =====================================================================
local function objectsAt(p)
    local list = {}
    if not valid(p) then return list end
    for _, o in pairs(GetObjectList() or {}) do
        if math.floor(o.pos.x / 32) == p.x and math.floor(o.pos.y / 32) == p.y then
            list[#list + 1] = o
        end
    end
    return list
end

local function betAt(p)
    local total = 0
    for _, o in ipairs(objectsAt(p)) do
        local v = LOCK_VALUE[o.id]
        if v then total = total + v * o.amount end
    end
    return total
end

local function collect(p)
    for _, o in ipairs(objectsAt(p)) do
        SendPacketRaw(false, { type = 11, value = o.oid, x = o.pos.x, y = o.pos.y })
        pause(S.safe and 70 or 30)
    end
end

local function gemsOn(list)
    local sum = 0
    for i = 1, 3 do
        local p = list[i]
        if valid(p) then
            for _, o in ipairs(objectsAt(p)) do
                if o.id == ID_GEMS then sum = sum + o.amount end
            end
        end
    end
    return sum
end

-- warp = kirim posisi (type 0) ke tile tertentu
local function warp(p, state)
    if valid(p) then
        SendPacketRaw(false, { type = 0, x = p.x * 32, y = p.y * 32, state = state or 0 })
    end
end

-- Jalan ke tile p lewat FindPath, lalu TUNGGU sampai benar-benar tiba sebelum aksi berikutnya.
--  - Sudah di tile itu: tidak kirim apa-apa
--  - Ada jeda dulu sebelum mulai jalan (supaya gerakan tidak beruntun)
--  - Berhenti menunggu kalau karakter diam terlalu lama (tile tidak bisa diinjak / buntu)
local function walk(p)
    if not valid(p) then return end
    local mx, my = myTile()
    if mx == p.x and my == p.y then return end
    pause(300)
    FindPath(p.x, p.y)
    local still, lx, ly = 0, mx, my
    for _ = 1, 80 do
        Sleep(60)
        local cx, cy = myTile()
        if cx == p.x and cy == p.y then break end
        if cx == lx and cy == ly then still = still + 1 else still = 0 end
        lx, ly = cx, cy
        if still >= 12 then break end
    end
    pause(150)
end

-- Pindah ke tile p.
--  Safe ON : kalau sudah dalam jangkauan (reach) TIDAK pindah; kalau jauh, jalan biasa (FindPath)
--  Safe OFF: warp langsung (cepat, tapi rawan kena speedhack)
local function go(p, reach)
    if not valid(p) then return end
    if S.safe then
        local mx, my = myTile()
        local dist = math.sqrt((p.x - mx) ^ 2 + (p.y - my) ^ 2)
        if dist > (reach or S.reach) then
            walk(p)
        end
    else
        warp(p)
    end
end

-- =====================================================================
-- 6. PUT CHAND
-- =====================================================================
local function chandId()
    for _, id in ipairs(CHAND_IDS) do
        if inv(id) > 0 then return id end
    end
    return nil
end

-- Daftar tile chand per sisi (maks 3 tile), berlaku BJ & BTK.
-- Diset lewat /sh1 /sh2 (horizontal), /sv1 /sv2 (vertikal), atau /kiriN /kananN.
--  BTK: semua tile dihitung, bebas tanpa lock.
--  BJ : begitu SATU chand ter-break (muncul gems di tile itu), tile tersebut
--       di-LOCK. Break chand lain sesudahnya tidak dihitung.
--       Lock di-reset saat Put Chand (ronde baru), ganti mode, atau /unlock.
local CL = { kiri = nil, kanan = nil } -- tile yang ter-lock (hanya dipakai di BJ)

local function allTiles(side)
    local out = {}
    local list = pos[side]
    for i = 1, 3 do
        if valid(list[i]) then out[#out + 1] = list[i] end
    end
    return out
end

local function gemSnapshot()
    local t = {}
    for _, o in pairs(GetObjectList() or {}) do
        if o.id == ID_GEMS and (o.amount or 0) > 0 then
            local k = math.floor(o.pos.x / 32) .. ":" .. math.floor(o.pos.y / 32)
            t[k] = (t[k] or 0) + o.amount
        end
    end
    return t
end

-- Reset lock (side = "kiri" / "kanan" / nil = keduanya) dan catat gems yang sudah ada
-- di lantai. Gems sisa ronde lama itu diabaikan; lock hanya jatuh ke tile yang
-- jumlah gems-nya NAIK setelah reset (= chand yang baru di-break).
local function resetLocks(side)
    if side == nil or side == "kiri" then CL.kiri = nil end
    if side == nil or side == "kanan" then CL.kanan = nil end
    local ok, snap = pcall(gemSnapshot)
    CL.base = ok and snap or {}
end

-- Cari chand mana yang pertama kali ter-break
local function updateLocks()
    if S.mode ~= "BJ" or (CL.kiri and CL.kanan) then return end
    local now = gemSnapshot()
    CL.base = CL.base or {}
    for _, side in ipairs({ "kiri", "kanan" }) do
        if not CL[side] then
            local tiles = allTiles(side)
            if #tiles > 1 then
                for i, p in ipairs(tiles) do
                    local k = p.x .. ":" .. p.y
                    local total, base = now[k] or 0, CL.base[k] or 0
                    if total > base then
                        CL[side] = p
                        LogToConsole("`9[LOCK] `0Chand " .. (side == "kiri" and "Kiri" or "Kanan")
                            .. " tile ke-" .. i .. " (" .. p.x .. "," .. p.y .. ") `2ter-lock")
                        break
                    elseif total < base then
                        CL.base[k] = total -- gems lama sudah diambil
                    end
                end
            end
        end
    end
end

-- Tile yang dihitung gems-nya
local function chandList(side)
    if S.mode == "BJ" and CL[side] then return { CL[side] } end
    return allTiles(side)
end

local function putChand(announce, side) -- side: "kiri" / "kanan" / nil = keduanya
    resetLocks(side) -- ronde baru: lock dilepas
    if not chandId() then
        if announce then overlay("`4[GEMS] Tidak ada Chand (340/5640) di tas!") end
        return
    end
    local sx, sy = myTile()

    local function place(p)
        if not valid(p) then return end
        local id = chandId()
        if not id then return end
        if id == CHAND_IDS[1] then
            local t = GetTile(p.x, p.y)
            if t and t.fg == id then return end -- sudah terpasang
        end
        walk(p)
        pause(100)
        SendPacketRaw(false, { type = 3, value = id, x = p.x * 32, y = p.y * 32, px = p.x, py = p.y })
        Sleep(100)
    end

    if side ~= "kanan" then for _, p in ipairs(allTiles("kiri")) do place(p) end end
    if side ~= "kiri" then for _, p in ipairs(allTiles("kanan")) do place(p) end end

    walk(valid(pos.back) and pos.back or { x = sx, y = sy })
    if announce then overlay("`2[GEMS] Put Chand Done!") end
end

-- =====================================================================
-- 7. LOGIKA GAME
-- =====================================================================
local function determineWinnerBJ(g1, g2)
    if g1 == 21 and g2 == 21 then return "TIE" end
    if g1 == 21 then return "LEFT" end
    if g2 == 21 then return "RIGHT" end
    if g1 == g2 then return "TIE" end
    local bust1, bust2 = g1 > 21, g2 > 21
    if bust1 and bust2 then return (g1 < g2) and "LEFT" or "RIGHT" end
    if bust1 then return "RIGHT" end
    if bust2 then return "LEFT" end
    return (g1 > g2) and "LEFT" or "RIGHT"
end

local function getWinner()
    if S.mode == "BJ" then return determineWinnerBJ(S.cg1, S.cg2) end
    if S.cg1 > S.cg2 then return "LEFT" end
    if S.cg2 > S.cg1 then return "RIGHT" end
    return "TIE"
end

local function takeGems()
    Sleep(50)
    pcall(updateLocks)
    S.cg1 = gemsOn(chandList("kiri"))
    S.cg2 = gemsOn(chandList("kanan"))
    local w = getWinner()
    if w == "LEFT" then
        pubChat("`0[`2LEFT`0] `2" .. S.cg1 .. " (gems) `0// `0[`4RIGHT`0] `4" .. S.cg2 .. " (gems)")
        overlay("`9Pos Left `2WIN!")
    elseif w == "RIGHT" then
        pubChat("`0[`4LEFT`0] `4" .. S.cg1 .. " (gems) `0// `0[`2RIGHT`0] `2" .. S.cg2 .. " (gems)")
        overlay("`9Pos Right `2WIN!")
    else
        pubChat("`0[`bLEFT`0] `b" .. S.cg1 .. " (gems) `0// `0[`bRIGHT`0] `b" .. S.cg2 .. " (gems)")
        overlay("`9Nothing Winner `4TIE!")
    end
end

local function setResult(total)
    local drop = total - math.floor(total * S.tax / 100)
    S.total, S.drop, S.taxAmt = total, drop, total - drop
    -- Profit yang di-drop ke /sbet: % custom dari TOTAL POT (maks. sebesar tax yang dipotong)
    S.profitAmt = math.min(math.floor(total * S.profitPct / 100), S.taxAmt)
end

local function resultOverlay(betL, betR)
    local status = (betL == betR) and "Both Bets Equal" or "Bets Not Equal"
    overlay("`w" .. status .. "\n" ..
        "`wpos1: `#" .. fmt(betL) .. "\n" ..
        "`wpos2: `#" .. fmt(betR) .. "\n" ..
        "`w" .. S.tax .. "% Tax\n" ..
        "`wTotal Tax: `4" .. fmt(S.taxAmt) .. "\n" ..
        (S.profitAmt ~= S.taxAmt and ("`wProfit Drop (" .. S.profitPct .. "%): `4" .. fmt(S.profitAmt) .. "\n") or "") ..
        "`wAmount To Drop: `q" .. fmt(S.drop))
end

local function runTake(betL, betR)
    setResult(betL + betR)
    LogToConsole("`9[HERGI] `bTOTAL WIN: `2" .. fmt(S.drop))
    resultOverlay(betL, betR)
    Sleep(200)

    -- Ambil satu box (tanpa balik ke /bk; bk dilakukan setelah kiri + kanan selesai)
    local function takeBox(p)
        if not valid(p) then return end
        go(p)
        pause(120)
        collect(p)
    end

    local function backBk()
        if S.safe and valid(pos.back) then pause(100) go(pos.back, 0) end
    end

    takeBox(pos.box1) -- kiri
    takeBox(pos.box2) -- kanan langsung
    backBk()          -- baru bk

    -- Bersihkan sisa di box (Safe: maks 3 putaran, tidak bolak-balik berlebihan)
    for n = 0, (S.safe and 2 or 11) do
        local r1 = betAt(pos.box1) > 0
        local r2 = betAt(pos.box2) > 0
        if not r1 and not r2 then break end
        if r1 then takeBox(pos.box1) end
        if r2 then takeBox(pos.box2) end
        backBk()
        if n == 5 then convertAll() Sleep(80) end
        pause(S.safe and 110 or 40)
    end
    if S.safe and (betAt(pos.box1) > 0 or betAt(pos.box2) > 0) then
        overlay("`4[SAFE] Masih ada sisa bet di box! Coba /take lagi atau kecilkan /reach")
    end

    if valid(pos.back) then go(pos.back, 0) Sleep(100) end

    convertAll()
    Sleep(80)

    if S.autoPut then
        putChand(false)
        Sleep(80)
        go(pos.back, 0)
    end

    Sleep(40)
    LogToConsole("`w[ TAX : `c" .. S.tax .. "% `w] [ `c" .. fmt(S.taxAmt) .. " `w]")
end

local function doTake(showBox)
    if showBox then greenBoxPos(pos.box1) greenBoxPos(pos.box2) end
    local l, r = betAt(pos.box1), betAt(pos.box2)
    if l == 0 and r == 0 then
        overlay("`4[HERGI] NO BET!")
    elseif l ~= r then
        overlay("`4[ BET NOT EQUAL ]\n`w" .. fmt(l) .. " vs " .. fmt(r))
    else
        runTake(l, r)
    end
end

local function executeDrop(target, side, auto)
    if S.drop <= 0 then bubble("`4[ERROR] Nominal Game Kosong!") return end
    if not valid(target) then bubble("`4[ERROR] Koordinat Ubin Drop Win Belum Diset!") return end

    -- LEFT  win -> FindPath ke poswin1, maju 2 langkah ke KIRI,  hadap KANAN (32), drop
    -- RIGHT win -> FindPath ke poswin2, maju 2 langkah ke KANAN, hadap KIRI  (48), drop
    -- Setelah drop selesai balik lagi ke /bk
    local dir  = (side == "LEFT") and -1 or 1
    local face = (side == "LEFT") and 32 or 48

    local function blocked(x, y)
        local ok, t = pcall(GetTile, x, y)
        return not ok or not t or t.collidable
    end

    -- Tentukan tile berdiri: 2 langkah dari poswin; kalau terhalang pakai 1 langkah / tetap di poswin
    local steps = 2
    while steps > 0 and blocked(target.x + dir * steps, target.y) do steps = steps - 1 end
    local sx, sy = target.x + dir * steps, target.y

    local function lock()
        SendPacketRaw(false, {
            type = 0,
            x = sx * 32, y = sy * 32,
            px = -1, py = -1, state = face,
        })
    end

    walk(target)
    if steps > 0 then walk({ x = sx, y = sy }) end
    lock()
    Sleep(50)
    local sentLock = false
    dropValue(S.drop, 4, {
        bubble = "`9[HERGI] `0DROP WIN `c" .. fmt(S.drop),
        before = function()
            if S.safe and sentLock then return end -- Safe: kirim paket posisi cukup sekali
            sentLock = true
            lock() Sleep(20)
        end,
        gap = S.safe and 140 or 80,
    })
    if auto then return end -- Auto Game: put chand + back diurus doAuto

    if S.autoPut then putChand(false) Sleep(50) end

    if valid(pos.back) then
        Sleep(100)
        walk(pos.back)
    end
end

local function doWin()
    local w = getWinner()
    if w == "LEFT" then
        if valid(pos.win1) then greenBoxPos(pos.win1) executeDrop(pos.win1, "LEFT")
        else overlay("`4Pos Drop Win 1 Kosong!") end
    elseif w == "RIGHT" then
        if valid(pos.win2) then greenBoxPos(pos.win2) executeDrop(pos.win2, "RIGHT")
        else overlay("`4Pos Drop Win 2 Kosong!") end
    else
        overlay("`4Hasil Game TIE / Belum Cek Gems!")
    end
end

local function doSplit()
    local half = math.floor(totalWL() / 2)
    if half <= 0 then overlay("`4Locks di tas kosong / terlalu sedikit!") return end
    dropValue(half, 4, { gap = 350 })
end

local function dropProfit(noBack)
    local profit = S.profitAmt
    if profit <= 0 then bubble("`4[ERROR] Keuntungan game terakhir kosong / 0!") return end
    if not valid(pos.sbet) then bubble("`4[ERROR] Ubin Profit /sbet Belum Diset!") return end

    walk(pos.sbet)
    -- Overlay Drop Tax Profit dihapus sesuai permintaan.
    if dropValue(profit, 4, {
        -- chat publik dikirim tepat sebelum drop: [Hergi] Tax 10 DL [5%]
        chat = HG_TAG .. "`2Tax `c" .. fmt(profit) .. " `2[`0" .. S.profitPct .. "%`2]",
        gap = 200,
    }) then
        Sleep(200)
    end
    if not noBack and valid(pos.back) then walk(pos.back) end
end

-- =====================================================================
-- AUTO GAME (langsung, tanpa tunggu game selesai):
-- take kiri + kanan > bk > cek gems > drop win > bk > put chand kiri + kanan > bk >
-- drop tax profit > bk
-- Jalankan lagi (/auto atau tombol Stop Auto) untuk membatalkan.
-- =====================================================================
S.autoRun = false

local function doAuto()
    if S.autoRun then
        S.autoRun = false
        overlay("`4[AUTO] Dihentikan")
        return
    end

    -- Validasi posisi & bet
    if not (valid(pos.box1) and valid(pos.box2)) then overlay("`4[AUTO] Box Bet Kiri/Kanan belum diset!") return end
    if not (valid(pos.win1) and valid(pos.win2)) then overlay("`4[AUTO] Pos Drop Win belum diset!") return end
    if not (valid(chandList("kiri")[1]) and valid(chandList("kanan")[1])) then overlay("`4[AUTO] Pos Chand/Gems Kiri-Kanan belum diset!") return end
    if not valid(pos.sbet) then overlay("`4[AUTO] Ubin Profit Tax /sbet belum diset!") return end
    local l, r = betAt(pos.box1), betAt(pos.box2)
    if l == 0 and r == 0 then overlay("`4[HERGI] NO BET!") return end
    if l ~= r then overlay("`4[ BET NOT EQUAL ]\n`w" .. fmt(l) .. " vs " .. fmt(r)) return end

    S.autoRun = true
    local ok, err = pcall(function()
        -- Selalu jalan (bukan warp) kembali ke /bk
        local function bk()
            walk(pos.back)
        end

        -- 1-2. Take bet kiri -> bk -> take bet kanan -> bk (diurus runTake)
        local oldPut = S.autoPut
        S.autoPut = false
        greenBoxPos(pos.box1) greenBoxPos(pos.box2)
        local okTake, errTake = pcall(runTake, l, r)
        S.autoPut = oldPut
        if not okTake then error(errTake) end
        if not S.autoRun then return end

        -- 3. Cek gems -> pemenang
        takeGems()
        local w = getWinner()
        if w ~= "LEFT" and w ~= "RIGHT" then
            overlay("`4[AUTO] TIE / tidak ada pemenang, berhenti")
            return
        end
        pause(200)

        -- 4. Drop di pos win yang menang -> bk
        if w == "LEFT" then
            greenBoxPos(pos.win1)
            executeDrop(pos.win1, "LEFT", true)
        else
            greenBoxPos(pos.win2)
            executeDrop(pos.win2, "RIGHT", true)
        end
        bk()
        if not S.autoRun then return end

        -- 5. Put chand kiri -> langsung put chand kanan -> baru bk (putChand tanpa side = keduanya, balik ke /bk di akhir)
        putChand(false)
        if not S.autoRun then return end

        -- 6. Drop tax profit (ke ubin /sbet) -> bk
        dropProfit(false)
        pause(150)
        overlay("`2[AUTO] Game selesai!")
    end)
    S.autoRun = false
    if not ok then LogToConsole("`4[HERGI] Error Auto: " .. tostring(err)) end
end

-- =====================================================================
-- 9. SET POSISI (PUNCH TILE)
-- =====================================================================
local function waitPos(key, label, index)
    greenBoxPos(index and pos[key] and pos[key][index] or pos[key])
    S.waiting = { key = key, index = index, label = label }
    overlay("`9Silakan `cPUNCH `9tile untuk " .. label)
end

local function setPosHere(key, label)
    local px, py = myTile()
    pos[key] = { x = px, y = py }
    greenBox(px, py)
    overlay("`9Pos `2" .. label .. " `9DONE!")
end

AddHook("OnSendPacketRaw", "hg_raw", function(packet)
    if packet.type ~= 3 or not S.waiting then return false end

    local px, py = packet.px, packet.py
    if not px or px == 0 then px = math.floor((packet.x or 0) / 32) end
    if not py or py == 0 then py = math.floor((packet.y or 0) / 32) end

    local w = S.waiting
    local key = w.key
    if key == "sh1" then
        pos.kiri = { { x = px, y = py }, { x = px - 1, y = py }, { x = px - 2, y = py } }
        pubChat("`9Pos Gems 1 `2Done")
    elseif key == "sh2" then
        pos.kanan = { { x = px, y = py }, { x = px + 1, y = py }, { x = px + 2, y = py } }
        pubChat("`9Pos Gems 2 `2Done")
    elseif key == "sv1" then -- vertikal: tile punch = chand 1, lalu 2 tile ke ATAS
        pos.kiri = { { x = px, y = py }, { x = px, y = py - 1 }, { x = px, y = py - 2 } }
        pubChat("`9Pos Gems 1 (Vertikal) `2Done")
    elseif key == "sv2" then
        pos.kanan = { { x = px, y = py }, { x = px, y = py - 1 }, { x = px, y = py - 2 } }
        pubChat("`9Pos Gems 2 (Vertikal) `2Done")
    elseif w.index then
        pos[key][w.index] = { x = px, y = py }
    else
        pos[key] = { x = px, y = py }
    end

    if key == "sh1" or key == "sh2" or key == "sv1" or key == "sv2"
        or key == "kiri" or key == "kanan" then
        resetLocks() -- posisi chand berubah
    end
    if key == "box1" or key == "box2" or key == "win1" or key == "win2"
        or key == "sbet" or key == "phone" or key == "pl1" or key == "pl2" then
        greenBox(px, py)
    end
    overlay("`9Pos `2" .. w.label .. " `9DONE!")
    S.waiting = nil
    return true
end)

-- =====================================================================
-- 10. MENU / DIALOG
-- =====================================================================
local function head()
    local T = theme()
    return "set_border_color|" .. T.border .. "\n" ..
           "set_bg_color|" .. T.bg .. "\n" ..
           "set_default_color|" .. T.text .. "\n" ..
           "add_quick_exit|\n"
end

local function onoff(v) return v and "`2ON" or "`bOFF" end

local function openPanel()
    local T = theme()
    local d = head() ..
        "add_label_with_icon|big|`wProxy Menu|left|758|\n" ..
        "add_spacer|small|\n" ..
        "add_label_with_icon|big|" .. T.text .. "[ STATUS OTOMATISASI ]|left|9474|\n" ..
        "add_textbox|`cGame Mode     : `e" .. S.mode .. "|\n" ..
        "add_textbox|`cGame Tax      : `e" .. S.tax .. "%|\n" ..
        "add_textbox|`cSafe Mode     : " .. onoff(S.safe) .. "  `cDelay: `ex" .. S.delay .. "|\n" ..
        "add_textbox|`cConvert Locks : " .. onoff(S.autoConvert) .. "|\n" ..
        "add_textbox|`cAuto Put Chand: " .. onoff(S.autoPut) .. "|\n" ..
        "add_textbox|`cWrench Mode   : " .. (S.wrench and WRENCH_LABEL[S.wrench] or "`bOFF") .. "|\n" ..
        "add_spacer|small|\n" ..
        "text_scaling_string|SubsToIptxtxD|\n" ..
        "add_button_with_icon|btn_take|`wTake Bet|staticYellowFrame|6140|\n" ..
        "add_button_with_icon|btn_auto|" .. (S.autoRun and "`4Stop Auto" or "`wAuto Game") .. "|staticYellowFrame|1796|\n" ..
        "add_button_with_icon|btn_tg|`wCek Gems|staticYellowFrame|112|\n" ..
        "add_button_with_icon|btn_win|`wDrop Pos Win|staticYellowFrame|13810|\n" ..
        "add_button_with_icon|btn_split|`wSplit Locks|staticYellowFrame|3560|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_spacer|small|\n" ..
        "add_button_with_icon|btn_putcan|`wPut Chand|staticYellowFrame|340|\n" ..
        "add_button_with_icon|btn_cmd_show|`wCommand|staticYellowFrame|3524|\n" ..
        "add_button_with_icon|orimen|`wSocial|staticYellowFrame|9474|\n" ..
        "add_button_with_icon|btn_dbet|`wDrop Tax Profit|staticYellowFrame|1434|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_spacer|small|\n" ..
        "add_label_with_icon|big|" .. T.text .. "[ Setting Posisi ]|left|32|\n" ..
        "add_spacer|small|\n" ..
        "add_button_with_icon|btn_set_box1|`wBox Kiri|staticYellowFrame|2836|\n" ..
        "add_button_with_icon|btn_set_box2|`wBox Kanan|staticYellowFrame|2838|\n" ..
        "add_button_with_icon|btn_set_win1|`wDrop Win Kiri|staticYellowFrame|13810|\n" ..
        "add_button_with_icon|btn_set_win2|`wDrop Win Kanan|staticYellowFrame|13810|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_button_with_icon|btn_set_sh1|`wGems Kiri (H)|staticYellowFrame|112|\n" ..
        "add_button_with_icon|btn_set_sh2|`wGems Kanan (H)|staticYellowFrame|112|\n" ..
        "add_button_with_icon|btn_set_sv1|`wGems Kiri (V)|staticYellowFrame|112|\n" ..
        "add_button_with_icon|btn_set_sv2|`wGems Kanan (V)|staticYellowFrame|112|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_button_with_icon|btn_set_sbet|`wSet Ubin Profit|staticYellowFrame|2840|\n" ..
        "add_button_with_icon|btn_set_bk|`wSet Back Pos|staticYellowFrame|410|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_button_with_icon|btn_set_ph|`wSet Telephone|staticYellowFrame|3898|\n" ..
        "add_button_with_icon||END_LIST|noflags|0||\n" ..
        "add_spacer|small|\n" ..
        "add_button|btn_open_tax|`e[ Tax: " .. S.tax .. "% | Profit: " .. S.profitPct .. "% ]|noflags|0|\n" ..
        "add_button|btn_open_color|`e[ Pengaturan Warna UI ]|noflags|0|\n" ..
        "add_spacer|small|\n" ..
        "end_dialog|proxy_menu|Cancel|Okay|\n"
    showDialog(d)
end

-- Set persen tax drop (0 - 100, boleh desimal). Return true kalau valid.
local function setTax(raw)
    raw = tostring(raw or ""):gsub(",", ".")
    local v = tonumber(raw:match("^%s*(%d+%.?%d*)"))
    if not v or v < 0 or v > 100 then
        overlay("`9[HERGI] `4Tax harus angka 0 - 100! Contoh: /tax 5")
        return false
    end
    S.tax = v
    overlay("`9Tax berhasil diubah ke: `2" .. S.tax .. "%")
    return true
end

-- Set % tax profit yang di-drop ke /sbet (dari total pot). Contoh: 2.5 atau 5%
local function setProfit(raw)
    raw = tostring(raw or ""):gsub(",", "."):gsub("%%", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local v = tonumber(raw:match("^(%d+%.?%d*)$"))
    if not v or v < 0 or v > 100 then
        overlay("`9[HERGI] `4Profit harus angka 0 - 100! Contoh: /profit 2.5")
        return false
    end
    S.profitPct = v
    overlay("`9Tax Profit drop diubah ke: `2" .. v .. "% `9dari total pot")
    -- hitung ulang untuk game terakhir
    if S.total > 0 then
        S.profitAmt = math.min(math.floor(S.total * v / 100), S.taxAmt)
    end
    return true
end

local function openTaxMenu()
    local d = head() ..
        "add_label_with_icon|big|`wSetting Tax Drop|left|1434|\n" ..
        "add_spacer|small|\n" ..
        "add_textbox|`cTax sekarang: `e" .. S.tax .. "%|\n" ..
        "add_textbox|`cProfit drop ke /sbet: `e" .. S.profitPct .. "%|\n" ..
        "add_textbox|`9Isi angka 0 - 100 (contoh: 5 atau 2.5)|\n" ..
        "add_text_input|tax_input|Tax pemenang (%)|" .. S.tax .. "|6|\n" ..
        "add_text_input|profit_input|Tax Profit drop (%)|" .. S.profitPct .. "|6|\n" ..
        "add_spacer|small|\n" ..
        "add_button|btn_apply_tax|`wApply Tax|noflags|0|\n" ..
        "add_button|btn_close_tax|`wClose|noflags|0|\n" ..
        "end_dialog|tax_menu||\n"
    showDialog(d)
end

local function openColorMenu()
    local d = head() ..
        "add_label_with_icon|big|`w[#HergiProxy] UI Colors|left|9472|\n" ..
        "add_spacer|small|\n"
    for _, name in ipairs(THEME_ORDER) do
        local T = THEMES[name]
        d = d .. "add_checkbox|" .. T.chk .. "|" .. T.text .. T.label .. "|" ..
            ((themeName == name) and 1 or 0) .. "|\n" ..
            "add_spacer|small|\n"
    end
    d = d ..
        "add_button|btn_apply_color|`wApply Color|noflags|0|\n" ..
        "add_button|btn_close_color|`wClose|noflags|0|\n" ..
        "end_dialog|color_menu||\n"
    showDialog(d)
end

local function openCommandMenu()
    local T = theme()
    local function sec(title, icon)
        return "add_label_with_icon|big|" .. T.text .. title .. "|left|" .. icon .. "|\n"
    end
    local function cmd(c, desc)
        return "add_textbox|`c" .. c .. " `w[" .. desc .. "]|\n"
    end
    local function note(text)
        return "add_textbox|`w" .. text .. "|\n"
    end
    local d = head() ..
        "add_label_with_icon|big|`b[`9Hergi`cProxy`b] `9Feature|left|9474|\n" ..
        "add_spacer|small|\n" ..
        sec("Made by `cHergi ", 9472) ..
        "add_textbox|`9Discord: `8IREDST_|\n" ..
        "add_textbox|`cMode aktif: `e" .. S.mode .. "|\n" ..
        "add_spacer|small|\n" ..

        sec("[ UMUM ]", 14514) ..
        cmd("/panel", "Buka Panel") .. cmd("/cmd", "Buka Command") ..
        cmd("/mode", "Ganti Mode BJ / BTK") .. cmd("/tax <angka>", "Set Tax % (tanpa angka = buka dialog)") ..
        cmd("/cvt", "Auto Convert Locks") .. cmd("/setph", "Set Telephone (punch)") ..
        cmd("/split", "Bagi 2 Lock") ..
        "add_spacer|small|\n" ..

        sec("[ SET POSISI (BJ & BTK) ]", 32) ..
        cmd("/bk", "Set Pos Standby") ..
        cmd("/box1 /box2", "Set Pos Box Bet Kiri / Kanan") ..
        cmd("/poswin1 /poswin2", "Set Pos Drop Win Kiri / Kanan") ..
        cmd("/sbet", "Set Ubin Profit Tax") ..
        "add_spacer|small|\n" ..

        sec("[ SET CHAND (BJ & BTK) ]", 112) ..
        note("Punch tile chand 1, tile lain otomatis (total 3 per sisi):") ..
        cmd("/sh1 /sh2", "Horizontal Kiri / Kanan (ke samping)") ..
        cmd("/sv1 /sv2", "Vertikal Kiri / Kanan (tile punch + 2 ke atas)") ..
        cmd("/kiri1-3 /kanan1-3", "Set manual per tile") ..
        "add_spacer|small|\n" ..

        sec("[ MODE BJ ]", 1796) ..
        note("Menang: paling dekat 21. Lebih dari 21 = bust. Pas 21 langsung menang.") ..
        note("LOCK: chand pertama yang ter-break dikunci. Break chand lain tidak dihitung.") ..
        cmd("/unlock", "Reset lock manual (otomatis reset saat Put Chand)") ..
        "add_spacer|small|\n" ..

        sec("[ MODE BTK ]", 340) ..
        note("Menang: gems terbanyak. Semua tile dihitung, tanpa lock.") ..
        "add_spacer|small|\n" ..

        sec("[ TAX PROFIT & PLAYER ]", 1434) ..
        cmd("/profit <%>", "Set % Tax Profit drop ke /sbet (dari total pot), contoh /profit 2.5") ..
        cmd("/ui", "Window Player VS (ON / OFF)") ..
        cmd("/pl1 /pl2", "Set tile tempat Player 1 / 2 berdiri (opsional)") ..
        cmd("/pp1 /pp2", "Pull Player 1 / 2 (sama seperti tombol di window)") ..
        cmd("/rp", "Reset Player 1 & 2") ..
        "add_spacer|small|\n" ..

        sec("[ ANTI SPEEDHACK ]", 1796) ..
        cmd("/safe", "Safe Mode ON / OFF (jalan biasa + jeda acak, tanpa warp)") ..
        cmd("/delay <0.1-5>", "Pengali semua jeda, default 1.5 (kecil = cepat, besar = aman dari speedhack)") ..
        cmd("/reach <0-10>", "Jarak (tile) yang tidak perlu pindah saat collect, default 3") ..
        "add_spacer|small|\n" ..

        sec("[ ALUR GAME (BJ & BTK) ]", 6140) ..
        cmd("/auto", "Auto: take kiri-bk, take kanan-bk, drop win-bk, chand kiri-bk, chand kanan-bk, tax-bk") ..
        cmd("/take", "Take Bet 1 & 2") .. cmd("/tg", "Hitung & Cek Gems") ..
        cmd("/win", "Auto Drop Pos Win") .. cmd("/win1 /win2", "Drop Pos Win Kiri / Kanan") ..
        cmd("/dbet", "Drop Profit Tax") .. cmd("/gems", "Put Chand di Pos Gems") ..
        cmd("/autoput", "Auto Put Chand") ..
        "add_spacer|small|\n" ..

        sec("[ WRENCH PLAYER ]", 32) ..
        cmd("/pm", "Mode Pull") .. cmd("/km", "Mode Kick") ..
        cmd("/bm", "Mode World Ban") .. cmd("/offm", "Matikan mode wrench") ..
        "add_spacer|small|\n" ..

        sec("[ DROP ]", 13810) ..
        cmd("/gd", "Drop Total Win Manual") .. cmd("/daw", "Drop All Lock") ..
        cmd("/cd", "Custom Drop (nominal WL)") .. cmd("/wd", "Drop World Lock") ..
        cmd("/dd", "Drop Diamond Lock") .. cmd("/bd", "Drop Blue Gem Lock") ..
        cmd("/bdl", "Drop Black Gem Lock") ..
        cmd("/game", "Contoh: /game 1BLACK 50BGL 20DL 5WL") ..
        "add_spacer|small|\n" ..
        "add_quick_exit|\n" ..
        "end_dialog|command_menu|Kembali|Selesai|\n"
    showDialog(d)
end

-- =====================================================================
-- 11. COMMAND CHAT
-- =====================================================================
local C = {}

local function parseAmount(args)
    local a, l = args:match("^(%d+)x(%d+)")
    if not a then a = args:match("^(%d+)"); l = 1 end
    if not a then return nil end
    return tonumber(a) * tonumber(l)
end

local function unitDrop(level, maxLevel, label, cmdName)
    return function(args)
        local n = parseAmount(args)
        if not n or n <= 0 then
            overlay("`4Format: /" .. cmdName .. " <jumlah>[x<loop>]")
            return
        end
        local chat = HG_TAG .. "`2[DROP] `2" .. n .. " " .. DROP_NAME[level]
        dropValue(n * LV[level].value, maxLevel, { chat = chat })
    end
end

C.panel   = openPanel
C.auto    = doAuto
C.cmd     = openCommandMenu
C.color   = openColorMenu
C.split   = doSplit
C.take    = function() doTake(true) end
C.tg      = takeGems
C.dbet    = function() dropProfit() end
C.win     = doWin
C.gems    = function() putChand(true) end
C.bk      = function() setPosHere("back", "STANDBY (BACK)") end
C.box1    = function() waitPos("box1", "BOX BET KIRI") end
C.box2    = function() waitPos("box2", "BOX BET KANAN") end
C.poswin1 = function() waitPos("win1", "DROP WIN KIRI") end
C.poswin2 = function() waitPos("win2", "DROP WIN KANAN") end
C.sbet    = function() waitPos("sbet", "UBIN PROFIT TAX") end
C.sh1     = function() waitPos("sh1", "GEMS KIRI") end
C.sh2     = function() waitPos("sh2", "GEMS KANAN") end
C.sv1     = function() waitPos("sv1", "GEMS KIRI (VERTIKAL)") end
C.sv2     = function() waitPos("sv2", "GEMS KANAN (VERTIKAL)") end
C.unlock  = function()
    resetLocks()
    overlay("`9Lock chand BJ `2direset")
end
C.setph   = function() waitPos("phone", "TELEPHONE") end
for i = 1, 3 do
    C["kiri" .. i]  = function() waitPos("kiri", "CHAND KIRI " .. i, i) end
    C["kanan" .. i] = function() waitPos("kanan", "CHAND KANAN " .. i, i) end
end

C.win1 = function()
    if valid(pos.win1) then greenBoxPos(pos.win1) executeDrop(pos.win1, "LEFT")
    else overlay("`4Pos Drop Win 1 Kosong!") end
end
C.win2 = function()
    if valid(pos.win2) then greenBoxPos(pos.win2) executeDrop(pos.win2, "RIGHT")
    else overlay("`4Pos Drop Win 2 Kosong!") end
end

C.autoput = function()
    S.autoPut = not S.autoPut
    overlay("`9Auto Put Chand: " .. (S.autoPut and "`2ACTIVE" or "`4OFF"))
end
C.cvt = function()
    S.autoConvert = not S.autoConvert
    overlay("`9Auto Convert: " .. (S.autoConvert and "`2ACTIVE" or "`4OFF"))
end
C.mode = function()
    S.mode = (S.mode == "BJ") and "BTK" or "BJ"
    resetLocks()
    overlay("`9Mode Switched to: `2" .. S.mode)
    pubChat("`0MODE : `b" .. S.mode)
end

C.profit = function(args)
    if not args or args == "" then
        overlay("`9Tax Profit drop: `2" .. S.profitPct .. "% `9dari total pot\n`9Pakai: /profit 2.5")
        return
    end
    setProfit(args)
end

C.tax = function(args)
    if not args or args == "" then openTaxMenu() return end -- tanpa angka = buka dialog
    setTax(args)
end

C.game = function(args)
    local perSide, okUnit = 0, false
    for n, u in args:upper():gmatch("(%d+)%s*(%a+)") do
        local lvl = UNIT_LEVEL[u]
        if lvl then
            perSide = perSide + tonumber(n) * LV[lvl].value
            okUnit = true
        end
    end
    if not okUnit or perSide == 0 then
        overlay("`4Format salah! Contoh: /game 20BGL 50DL atau /game 1BLACK")
        return
    end
    setResult(perSide * 2)
    resultOverlay(perSide, perSide)
end

C.gd = function()
    if S.drop <= 0 then bubble("`4Nominal Game Kosong!") return end
    dropValue(S.drop, 4, { bubble = "`9[HERGI] `0DROP `c" .. fmt(S.drop), chat = dropChat, gap = 70 })
end

C.cd = function(args)
    local n = tonumber(args:match("^(%d+)"))
    if not n then overlay("`4Format: /cd <nominal WL>") return end
    dropValue(n, 4, { gap = 350, chat = dropChat })
end

C.daw = function()
    local counts = { inv(ID_WL), inv(ID_DL), inv(ID_BGL), inv(ID_BLACK) }
    if counts[1] + counts[2] + counts[3] + counts[4] == 0 then
        overlay("`4Inventory Kosong!")
        return
    end
    say("`2[DROP] `2All Locks")
    withPause(function() dropCounts(counts, { gap = 350 }) end)
end

C.wd  = unitDrop(1, 2, "WL",    "wd")
C.dd  = unitDrop(2, 3, "DL",    "dd")
C.bd  = unitDrop(3, 3, "BGL",   "bd")
C.bdl = unitDrop(4, 4, "BLACK", "bdl")

-- ---------- Pull / Kick / Ban (mode wrench) ----------

local function popupAction(netid, button)
    SendPacket(2, "action|dialog_return\ndialog_name|popup\nnetID|" .. netid .. "|\nbuttonClicked|" .. button)
end

local function setWrenchMode(mode)
    if S.wrench == mode then mode = nil end -- tekan lagi = matikan
    S.wrench = mode
    if mode then
        overlay("`9Wrench Mode: " .. WRENCH_LABEL[mode] .. (mode == "pull"
            and " `9(tap / wrench player untuk eksekusi)" or " `9(wrench player untuk eksekusi)"))
    else
        overlay("`9Wrench Mode: `bOFF")
    end
end

C.pm   = function() setWrenchMode("pull") end
C.km   = function() setWrenchMode("kick") end
C.bm   = function() setWrenchMode("world_ban") end
C.offm = function() S.wrench = nil overlay("`9Wrench Mode: `bOFF") end

-- =====================================================================
-- 11b. IMGUI: NAMA PLAYER VS + PULL P1 / P2
-- Player 1 = yang berdiri paling dekat Box Kiri (/box1), Player 2 = Box Kanan (/box2).
-- Bisa ditentukan pasti dengan /pl1 /pl2 (punch tile tempat player berdiri).
-- Nama + UID tetap tersimpan walau player DC, jadi tombol Pull tetap bisa dipakai
-- setelah dia masuk lagi (dicari lewat UID, bukan netid).
-- =====================================================================
S.ui = true
local PL = { {}, {}, at = 0 }
local PL_RADIUS = 3 -- jarak maks (tile) player dari titik acuan

local function cleanName(n) return (tostring(n or "?"):gsub("`.", "")) end
local function plUid(pl) return pl.userid or pl.uid or pl.user_id end

-- ---------- Balance lock target saat pull (hanya overlay) ----------
local pendingInv = {} -- [uid string] = nama target

local function requestBalance(netid, uid, name)
    if not netid or not uid or tonumber(uid) == 0 then return end
    pendingInv[tostring(uid)] = cleanName(name)
    popupAction(netid, "viewinv")
end

local function pullAnnounce(name)
    pubChat("`9[PULL] `0Gas? `2" .. cleanName(name))
end

-- Return true bila dialog inventory milik target pull (dialog asli disembunyikan)
local function handleInvDialog(d)
    if not d:find("'s Inventory", 1, true) then return false end
    local uid = d:match("embed_data|userID|(%d+)")
    local name = uid and pendingInv[uid]
    if not name then return false end
    pendingInv[uid] = nil

    local c = { [ID_WL] = 0, [ID_DL] = 0, [ID_BGL] = 0, [ID_BLACK] = 0 }
    for idStr, amt in d:gmatch("staticframe|(%d+)|([%d,]+)|") do
        local id = tonumber(idStr)
        if c[id] then c[id] = c[id] + (tonumber((amt:gsub(",", ""))) or 0) end
    end
    local bankBGL = 0
    local bank = d:match("Blue Gem Locks in the Bank:%s*([^|\r\n]*)")
    if bank then
        bank = bank:gsub("`.", ""):gsub(",", "")
        bankBGL = tonumber(bank:match("%d+")) or 0
    end

    local total = c[ID_WL] + c[ID_DL] * 100
                + (c[ID_BGL] + bankBGL) * 10000 + c[ID_BLACK] * 1000000
    overlay("`9[BALANCE] `0" .. name .. ": `2" .. fmt(total))
    return true
end

local function slotRef(i)
    if i == 1 then return valid(pos.pl1) and pos.pl1 or pos.box1 end
    return valid(pos.pl2) and pos.pl2 or pos.box2
end

local function sameAs(slot, pl)
    local u = plUid(pl)
    if slot.uid and u then return u == slot.uid end
    return slot.name ~= nil and cleanName(pl.name) == slot.name
end

local function scanPlayers()
    local list = GetPlayerList() or {}
    local me = GetLocal()
    local taken
    for i = 1, 2 do
        local slot, ref = PL[i], slotRef(i)
        -- deteksi player di sekitar titik acuan
        if valid(ref) then
            local best, bestD
            for _, pl in pairs(list) do
                if pl.pos and pl.netid ~= taken and not (me and pl.netid == me.netid) then
                    local d = (math.floor(pl.pos.x / 32) - ref.x) ^ 2 + (math.floor(pl.pos.y / 32) - ref.y) ^ 2
                    if d <= PL_RADIUS ^ 2 and (not bestD or d < bestD) then best, bestD = pl, d end
                end
            end
            if best then
                slot.name, slot.uid, slot.netid = cleanName(best.name), plUid(best), best.netid
                taken = best.netid
            end
        end
        -- masih ada di world? (update netid kalau dia habis rejoin)
        slot.online = false
        if slot.name then
            for _, pl in pairs(list) do
                if sameAs(slot, pl) and not (me and pl.netid == me.netid) then
                    slot.online, slot.netid = true, pl.netid
                    break
                end
            end
        end
    end
end

local function pullSlot(i)
    pcall(scanPlayers)
    local s = PL[i]
    if not s.name then overlay("`4[P" .. i .. "] Belum ada player terdeteksi!") return end
    if not s.online or not s.netid then
        overlay("`4[P" .. i .. "] `w" .. s.name .. " `4tidak ada di world (DC / keluar)")
        return
    end
    requestBalance(s.netid, s.uid, s.name)
    popupAction(s.netid, "pull")
    pullAnnounce(s.name)
end

local function im(fn, ...)
    local f = ImGui[fn]
    if type(f) == "function" then return f(...) end
end

local function slotText(i)
    local s = PL[i]
    if not s.name then return "P" .. i .. ": -" end
    return "P" .. i .. ": " .. s.name .. "  (UID " .. tostring(s.uid or "?") .. ")" .. (s.online and "" or "  [OUT]")
end

AddHook("OnDraw", "hg_ui", function()
    if not S.ui or S.uiBroken then return false end

    local now = (os.clock or os.time)()
    if now - PL.at >= 0.25 then
        PL.at = now
        pcall(scanPlayers)
    end

    if not pcall(ImGui.Begin, "Hergi Game") then S.uiBroken = true return false end
    local ok = pcall(function()
        im("Text", (PL[1].name or "-") .. "  VS  " .. (PL[2].name or "-"))
        im("Separator")
        im("Text", slotText(1))
        im("Text", slotText(2))
        im("Separator")
        if im("Button", S.autoRun and "Stop Auto" or "Auto Game") then RunThread(doAuto) end
        im("SameLine")
        if im("Button", "Cek Gems") then RunThread(takeGems) end
        if im("Button", "Fast Pull: " .. (S.wrench == "pull" and "ON" or "OFF")) then
            if S.wrench == "pull" then S.wrench = nil overlay("`9Fast Pull: `4OFF")
            else S.wrench = "pull" overlay("`9Fast Pull: `2ON `9(tap player = langsung pull)") end
        end
        im("SameLine")
        if im("Button", "Unlock Chand") then C.unlock() end
        im("Separator")
        if im("Button", "Pull P1") then RunThread(function() pullSlot(1) end) end
        im("SameLine")
        if im("Button", "Pull P2") then RunThread(function() pullSlot(2) end) end
        im("SameLine")
        if im("Button", "Reset") then PL[1], PL[2] = {}, {} end
        im("Text", "Tax " .. S.tax .. "%  |  Profit " .. S.profitPct .. "%")
    end)
    pcall(ImGui.End)
    if not ok then S.uiBroken = true end
    return false
end)

C.delay = function(args)
    local v = tonumber((args or ""):match("^(%d+%.?%d*)"))
    if not v or v < 0.1 or v > 5 then
        overlay("`9Delay sekarang: `2x" .. S.delay .. " `9(pakai /delay 0.1 - 5, makin kecil makin cepat, makin besar makin aman)")
        return
    end
    S.delay = v
    overlay("`9Delay semua aksi: `2x" .. v)
end
C.safe = function()
    S.safe = not S.safe
    overlay("`9Safe Mode (anti speedhack): " .. (S.safe and "`2ON `9- jalan biasa + jeda acak" or "`4OFF `9- warp cepat (rawan speedhack)"))
end
C.reach = function(args)
    local v = tonumber((args or ""):match("^(%d+%.?%d*)"))
    if not v or v < 0 or v > 10 then
        overlay("`9Jangkauan tanpa pindah: `2" .. S.reach .. " tile `9(pakai /reach 0-10; 0 = selalu pindah)")
        return
    end
    S.reach = v
    overlay("`9Jangkauan tanpa pindah: `2" .. v .. " tile")
end

C.ui = function()
    S.ui = not S.ui
    S.uiBroken = false
    overlay("`9Window Player VS: " .. (S.ui and "`2ON" or "`4OFF"))
end
C.rp  = function() PL[1], PL[2] = {}, {} overlay("`9Player 1 & 2 `2direset") end
C.pl1 = function() waitPos("pl1", "TILE PLAYER 1") end
C.pl2 = function() waitPos("pl2", "TILE PLAYER 2") end
C.pp1 = function() pullSlot(1) end
C.pp2 = function() pullSlot(2) end

local function handleChat(text)
    local cmd, args = text:match("^/(%S+)%s*(.-)%s*$")
    if not cmd then return false end
    local fn = C[cmd:lower()]
    if not fn then return false end
    RunThread(function()
        local ok, err = pcall(fn, args)
        if not ok then LogToConsole("`4[HERGI] Error /" .. cmd .. ": " .. tostring(err)) end
    end)
    return true
end

-- =====================================================================
-- 12. HANDLER DIALOG (TOMBOL PANEL)
-- =====================================================================
local allowFriends = false

local BTN = {
    btn_take      = function() doTake(false) end,
    btn_auto      = doAuto,
    btn_tg        = takeGems,
    btn_win       = doWin,
    btn_split     = doSplit,
    btn_dbet      = function() dropProfit() end,
    btn_putcan    = function() putChand(true) end,
    btn_cmd_show  = openCommandMenu,
    btn_open_color = openColorMenu,
    btn_open_tax  = openTaxMenu,
    btn_close_tax = openPanel,
    btn_close_color = openPanel,
    btn_set_box1  = C.box1,
    btn_set_box2  = C.box2,
    btn_set_win1  = C.poswin1,
    btn_set_win2  = C.poswin2,
    btn_set_sh1   = C.sh1,
    btn_set_sh2   = C.sh2,
    btn_set_sv1   = C.sv1,
    btn_set_sv2   = C.sv2,
    btn_set_sbet  = C.sbet,
    btn_set_bk    = C.bk,
    btn_set_ph    = C.setph,
    orimen        = function()
        allowFriends = true
        SendPacket(2, "action|friends\ndelay|0")
        Sleep(300)
        allowFriends = false
    end,
}

local OUR_DIALOGS = { proxy_menu = true, command_menu = true, color_menu = true, tax_menu = true }

local function applyColor(packet)
    for _, name in ipairs(THEME_ORDER) do
        local T = THEMES[name]
        if packet:find(T.chk .. "|1", 1, true) then
            themeName = name
            overlay(T.text .. "[HergiProxy] UI Switched to " .. T.label .. "!")
            break
        end
    end
    openColorMenu()
end

local function handleDialog(packet)
    local name = packet:match("dialog_name|([^\n]*)")
    if not OUR_DIALOGS[name] then return false end

    local btn = packet:match("buttonClicked|([^\n]*)")
    RunThread(function()
        local ok, err = pcall(function()
            if btn == "btn_apply_color" then
                applyColor(packet)
            elseif btn == "btn_apply_tax" then
                local val = packet:match("tax_input|([^\n]*)")
                local pv  = packet:match("profit_input|([^\n]*)")
                if setTax(val) and setProfit(pv) then openPanel() else openTaxMenu() end
            elseif name == "command_menu" then
                if btn == "end_dialog" then openPanel() end
            elseif btn and BTN[btn] then
                BTN[btn]()
            end
        end)
        if not ok then LogToConsole("`4[HERGI] Error dialog: " .. tostring(err)) end
    end)
    return true -- dialog buatan proxy, jangan dikirim ke server
end

-- =====================================================================
-- 13. HOOK UTAMA
-- =====================================================================
AddHook("OnSendPacket", "hg_send", function(ptype, packet)
    -- Mode pull/kick/ban: wrench player -> langsung eksekusi
    if S.wrench then
        local nid = packet:match("action|wrench\n|netid|(%d+)")
        if nid then
            local me = GetLocal()
            if me and tonumber(nid) == me.netid then return false end
            local mode = S.wrench
            RunThread(function()
                local plr = (mode == "pull") and GetPlayer(tonumber(nid)) or nil
                if plr then requestBalance(nid, plUid(plr), plr.name) end
                popupAction(nid, mode)
                if plr then pullAnnounce(plr.name) end
            end)
            return true
        end
    end

    -- Tombol Social bawaan game -> buka Proxy Menu
    if packet:find("action|friends", 1, true) then
        if allowFriends then return false end
        RunThread(openPanel)
        return true
    end

    local text = packet:match("action|input\n|text|([^\n]*)")
    if text then return handleChat(text) end

    if packet:find("action|dialog_return", 1, true) then
        return handleDialog(packet)
    end
    return false
end)

-- Chat publik saat collect (format Osas, prefix Hergi)
local COLLECT = {
    { name = "World Lock",      color = "`9" },
    { name = "Diamond Lock",    color = "`1" },
    { name = "Blue Gem Lock",   color = "`e" },
    { name = "Black Gem Lock",  color = "`b" },
}

-- Dialog hasil convert yang tidak boleh muncul (konversi jalan di belakang layar)
-- Fast Pull ON: tap badan player = langsung pull (tanpa wrench)
local TAP_RADIUS = 24 -- pixel dunia, dihitung dari badan player
AddHook("onworldtouch", "hg_tap_pull", function(tp, mouseDown)
    if S.wrench ~= "pull" or not mouseDown then return false end
    if type(tp) ~= "table" or not tp.x or not tp.y then return false end

    local me = GetLocal()
    local best, bestD
    for _, pl in pairs(GetPlayerList() or {}) do
        local nid = pl.netid or pl.netID
        if pl.pos and nid and not (me and nid == me.netid) then
            local dx = (pl.pos.x + 12) - tp.x
            local dy = (pl.pos.y + 10) - tp.y
            local d = dx * dx + dy * dy
            if d <= TAP_RADIUS ^ 2 and (not bestD or d < bestD) then best, bestD = pl, d end
        end
    end
    if not best then return false end -- tap di luar player: jalan normal

    local nid = best.netid or best.netID
    RunThread(function()
        pcall(SetItemSelected, 32) -- wrench
        requestBalance(nid, plUid(best), best.name)
        popupAction(nid, "pull")
        pullAnnounce(best.name)
    end)
    return true
end)

local HIDE_DIALOG = {
    "exchange for 100 diamond lock",
    "that's fast delivery",
}

local function collectedAmount(msg, lockName)
    return msg:match("(%d+)%s+CreativePS%s+" .. lockName)
        or msg:match("`w(%d+) " .. lockName)
        or msg:match("(%d+)%s+" .. lockName)
end

AddHook("OnVariant", "hg_var", function(var, netid, delay)
    if type(var[1]) ~= "string" then return false end

    -- Convert tidak membuka dialog
    if var[0] == "OnDialogRequest" then
        local okInv, hidden = pcall(handleInvDialog, var[1])
        if okInv and hidden then return true end
        local d = var[1]:lower()
        for _, p in ipairs(HIDE_DIALOG) do
            if d:find(p, 1, true) then return true end
        end
        return false
    end

    if var[0] ~= "OnConsoleMessage" then return false end
    if not var[1]:find("Collected", 1, true) then return false end

    for _, c in ipairs(COLLECT) do
        local n = tonumber(collectedAmount(var[1], c.name))
        if n and n > 0 then
            local msg = "`2[COLLECT] `2" .. n .. " " .. c.color .. c.name
            say(msg)
            return true -- sembunyikan pesan asli
        end
    end
    return false
end)

-- =====================================================================
-- 14. THREAD LOOP
-- =====================================================================
RunThread(function() -- lock chand BJ (chand pertama yang ter-break)
    while RUN == _G.HG_RUN do
        Sleep(50)
        if S.mode == "BJ" then pcall(updateLocks) end
    end
end)

RunThread(function() -- auto convert lock
    while RUN == _G.HG_RUN do
        Sleep(500)
        if S.autoConvert and not autoConvertPaused then
            if inv(ID_WL) >= 100 or inv(ID_DL) >= 100 or inv(ID_BGL) >= 100 then
                local ok, err = pcall(convertAll)
                if not ok then LogToConsole("`4[HERGI] Convert error: " .. tostring(err)) end
            end
        end
    end
end)

overlay("`9Ketik `c/panel `9untuk membuka semua menu")
