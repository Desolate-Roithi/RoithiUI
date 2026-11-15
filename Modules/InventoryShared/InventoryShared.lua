local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI

local aceLocale = _G.LibStub and _G.LibStub("AceLocale-3.0", true)
local L = (aceLocale and aceLocale:GetLocale("RoithiUI", true)) or setmetatable({}, { __index = function(_, k) return k end })

local Shared = {}
ns.InventoryShared = Shared
ns.BankShared = Shared

Shared.CATEGORIES = {
    { id = "ALL", key = "All", name = L["All"] or "All" },
    { id = "NEW", key = "New", name = L["New"] or "New" },
    { id = "FAVORITES", key = "Favorites", name = L["Favorites"] or "Favorites" },
    { id = "GEAR", key = "Gear", name = L["Gear"] or "Gear" },
    { id = "CONSUMABLES", key = "Consumables", name = L["Consumables"] or "Consumables" },
    { id = "REAGENTS", key = "Reagents", name = L["Reagents"] or "Reagents" },
    { id = "QUEST", key = "Quest", name = L["Quest"] or "Quest" },
    { id = "JUNK", key = "Junk", name = L["Junk"] or "Junk" },
    { id = "MISC", key = "Misc", name = L["Misc"] or "Misc" },
}

Shared.GEAR_SUB_FILTERS = {
    { id = "ALL", key = "All", name = L["All"] or "All", shortKey = "All", shortName = L["All"] or "All" },
    { id = "WEAPONS", key = "Weapons", name = L["Weapons"] or "Weapons", shortKey = "Weapons", shortName = L["Weapons"] or "Weapons" },
    { id = "TRINKETS", key = "Trinkets", name = L["Trinkets"] or "Trinkets", shortKey = "Trinkets", shortName = L["Trinkets"] or "Trinkets" },
    { id = "ARMOR", key = "Armor", name = L["Armor"] or "Armor", shortKey = "Armor", shortName = L["Armor"] or "Armor" },
    { id = "SETS", key = "Gear in Sets", name = L["Gear in Sets"] or "Gear in Sets", shortKey = "Sets", shortName = L["Sets"] or "Sets" },
    { id = "PAST_EXP", key = "Gear from past expansions", name = L["Gear from past expansions"] or "Gear from past expansions", shortKey = "Legacy", shortName = L["Legacy"] or "Legacy" },
    { id = "NOT_SOULBOUND", key = "Not soulbound Gear", name = L["Not soulbound Gear"] or "Not soulbound Gear", shortKey = "Unbound", shortName = L["Unbound"] or "Unbound" },
    { id = "WARBOUND", key = "Warbound Gear", name = L["Warbound Gear"] or "Warbound Gear", shortKey = "Warbound", shortName = L["Warbound"] or "Warbound" },
}

Shared.REAGENT_SUB_FILTERS = {
    { id = "ALL", key = "All", name = L["All"] or "All", shortKey = "All", shortName = L["All"] or "All" },
    { id = "CURRENT_EXP", key = "Current expansion Reagents", name = L["Current expansion Reagents"] or "Current expansion Reagents", shortKey = "Current", shortName = L["Current"] or "Current" },
    { id = "PAST_EXP", key = "Past expansion reagents", name = L["Past expansion reagents"] or "Past expansion reagents", shortKey = "Legacy", shortName = L["Legacy"] or "Legacy" },
}

local FOREVER_EXCLUDED_SUB_FILTERS = {
    PAST_EXP = true,
    CURRENT_EXP = true,
    WARBOUND = true,
}

local function BuildForeverSubFilters(source)
    local out = {}
    for _, entry in ipairs(source) do
        if not FOREVER_EXCLUDED_SUB_FILTERS[entry.id] then
            out[#out + 1] = entry
        end
    end
    return out
end

local FOREVER_GEAR_SUB_FILTERS = BuildForeverSubFilters(Shared.GEAR_SUB_FILTERS)
local FOREVER_REAGENT_SUB_FILTERS = BuildForeverSubFilters(Shared.REAGENT_SUB_FILTERS)

--- Return the active sub-filter list for GEAR or REAGENTS adjusted for Retail vs Forever.
function Shared.GetSubFiltersForCategory(catID)
    local full = (catID == "GEAR" and Shared.GEAR_SUB_FILTERS)
              or (catID == "REAGENTS" and Shared.REAGENT_SUB_FILTERS)
              or nil
    if not full or Shared.IsRetailClient() then
        return full
    end
    if catID == "GEAR" then
        return FOREVER_GEAR_SUB_FILTERS
    end
    return FOREVER_REAGENT_SUB_FILTERS
end

Shared.QUALITY_COLORS = {
    [0] = { r = 0.62, g = 0.62, b = 0.62 },
    [1] = { r = 0.3, g = 0.3, b = 0.3 },
    [2] = { r = 0.12, g = 1.0, b = 0.0 },
    [3] = { r = 0.0, g = 0.44, b = 0.87 },
    [4] = { r = 0.64, g = 0.21, b = 0.93 },
    [5] = { r = 1.0, g = 0.5, b = 0.0 },
    [6] = { r = 0.9, g = 0.8, b = 0.5 },
    [7] = { r = 0.0, g = 0.8, b = 1.0 },
}

local QUALITY_NAME_MAP = {
    poor = 0, junk = 0, grey = 0, gray = 0,
    common = 1, white = 1,
    uncommon = 2, green = 2,
    rare = 3, blue = 3,
    epic = 4, purple = 4,
    legendary = 5, orange = 5,
    artifact = 6,
    heirloom = 7,
}

local EXPANSION_NAME_MAP = {
    classic = 0, vanilla = 0,
    tbc = 1, crusade = 1,
    wotlk = 2, wrath = 2, lichking = 2,
    cata = 3, cataclysm = 3,
    mop = 4, pandaria = 4,
    wod = 5, draenor = 5,
    legion = 6,
    bfa = 7, azeroth = 7,
    sl = 8, shadowlands = 8,
    df = 9, dragonflight = 9,
    tww = 10, warwithin = 10,
    midnight = 11,
}

local SLOT_ID_TO_EQUIP_LOCS = {
    [1]  = { "invtype_head" },
    [2]  = { "invtype_neck" },
    [3]  = { "invtype_shoulder" },
    [4]  = { "invtype_body" },
    [5]  = { "invtype_chest", "invtype_robe" },
    [6]  = { "invtype_waist" },
    [7]  = { "invtype_legs" },
    [8]  = { "invtype_feet" },
    [9]  = { "invtype_wrist" },
    [10] = { "invtype_hand" },
    [11] = { "invtype_finger" },
    [12] = { "invtype_finger" },
    [13] = { "invtype_trinket" },
    [14] = { "invtype_trinket" },
    [15] = { "invtype_cloak" },
    [16] = { "invtype_weapon", "invtype_2hweapon", "invtype_weaponmainhand" },
    [17] = { "invtype_weapon", "invtype_weaponoffhand", "invtype_shield", "invtype_holdable" },
    [18] = { "invtype_ranged", "invtype_rangedright", "invtype_thrown", "invtype_relic" },
    [19] = { "invtype_tabard" },
}

local SLOT_NAME_TO_EQUIP_LOCS = {
    head = { "invtype_head" }, helm = { "invtype_head" }, helmet = { "invtype_head" },
    neck = { "invtype_neck" }, necklace = { "invtype_neck" },
    shoulder = { "invtype_shoulder" }, shoulders = { "invtype_shoulder" },
    shirt = { "invtype_body" },
    chest = { "invtype_chest", "invtype_robe" }, robe = { "invtype_chest", "invtype_robe" },
    waist = { "invtype_waist" }, belt = { "invtype_waist" },
    legs = { "invtype_legs" }, pants = { "invtype_legs" },
    feet = { "invtype_feet" }, foot = { "invtype_feet" }, boots = { "invtype_feet" }, boot = { "invtype_feet" },
    wrist = { "invtype_wrist" }, wrists = { "invtype_wrist" }, bracer = { "invtype_wrist" }, bracers = { "invtype_wrist" },
    hands = { "invtype_hand" }, hand = { "invtype_hand" }, gloves = { "invtype_hand" }, glove = { "invtype_hand" },
    finger = { "invtype_finger" }, ring = { "invtype_finger" }, rings = { "invtype_finger" },
    trinket = { "invtype_trinket" }, trinkets = { "invtype_trinket" },
    back = { "invtype_cloak" }, cloak = { "invtype_cloak" }, cape = { "invtype_cloak" },
    mainhand = { "invtype_weapon", "invtype_2hweapon", "invtype_weaponmainhand" },
    offhand = { "invtype_weapon", "invtype_weaponoffhand", "invtype_shield", "invtype_holdable" },
    shield = { "invtype_shield" },
    weapon = { "invtype_weapon", "invtype_2hweapon", "invtype_weaponmainhand" },
    weapons = { "invtype_weapon", "invtype_2hweapon", "invtype_weaponmainhand" },
    ["2h"] = { "invtype_2hweapon" }, twohand = { "invtype_2hweapon" }, twohanded = { "invtype_2hweapon" },
    ranged = { "invtype_ranged", "invtype_rangedright", "invtype_thrown", "invtype_relic" },
    tabard = { "invtype_tabard" }, bag = { "invtype_bag" }, bags = { "invtype_bag" },
}

local staticItemMetaCache = {}
local reagentQualityCache = {}
local cosmeticItemCache = {}
local transmogKnownCache = {}
local itemHasUseCache = {}

local function WipeTable(tbl)
    if _G.wipe then return _G.wipe(tbl) end
    for k in pairs(tbl) do tbl[k] = nil end
    return tbl
end

function Shared.IsRetailClient()
    if ns and ns.IsForever then return false end
    if _G.WOW_PROJECT_ID ~= nil and _G.WOW_PROJECT_MAINLINE ~= nil then
        return _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MAINLINE
    end
    return not (ns and ns.IsRetail == false)
end

function Shared.SupportsReagentBag()
    if _G.NUM_REAGENTBAG_SLOTS ~= nil then
        return _G.NUM_REAGENTBAG_SLOTS > 0
    end
    return Shared.IsRetailClient()
end

function Shared.GetBagsMod()
    return RoithiUI and RoithiUI.GetModule and RoithiUI:GetModule("Bags", true) or nil
end

function Shared.GetBankMod()
    return RoithiUI and RoithiUI.GetModule and RoithiUI:GetModule("Bank", true) or nil
end

function Shared.GetSharedFavorites(mod)
    local bagsMod = Shared.GetBagsMod()
    if bagsMod and bagsMod.db and bagsMod.db.favorites then
        return bagsMod.db.favorites
    end
    if mod and mod.db and mod.db.favorites then
        return mod.db.favorites
    end
    local bankMod = Shared.GetBankMod()
    if bankMod and bankMod.db and bankMod.db.favorites then
        return bankMod.db.favorites
    end
    return {}
end

function Shared.ClearTransmogCache()
    WipeTable(transmogKnownCache)
end

function Shared.ClearAllCaches()
    WipeTable(staticItemMetaCache)
    WipeTable(reagentQualityCache)
    WipeTable(cosmeticItemCache)
    WipeTable(transmogKnownCache)
    WipeTable(itemHasUseCache)
end

function Shared.GetQualityColor(quality)
    return Shared.QUALITY_COLORS[quality or 1] or Shared.QUALITY_COLORS[1]
end

function Shared.HasFlag(value, flag)
    if not value or not flag or flag == 0 then return false end
    if _G.bit and _G.bit.band then
        return _G.bit.band(value, flag) == flag
    end
    return math.floor(value / flag) % 2 == 1
end

function Shared.SetFlag(value, flag, enabled)
    local cur = value or 0
    if not flag or flag == 0 then return cur end
    if _G.bit and _G.bit.bor and _G.bit.band and _G.bit.bnot then
        if enabled then
            return _G.bit.bor(cur, flag)
        end
        return _G.bit.band(cur, _G.bit.bnot(flag))
    end
    local isSet = Shared.HasFlag(cur, flag)
    if enabled and not isSet then
        return cur + flag
    elseif not enabled and isSet then
        return cur - flag
    end
    return cur
end

function Shared.FormatNumberWithDots(amount)
    local formatted = tostring(math.floor(tonumber(amount) or 0))
    local count
    repeat
        formatted, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1.%2")
    until count == 0
    return formatted
end

function Shared.FormatCopper(copper)
    local total = math.floor(tonumber(copper) or 0)
    if total < 0 then total = 0 end
    local gold = math.floor(total / 10000)
    local silver = math.floor((total % 10000) / 100)
    local cop = total % 100
    return string.format("|cffffd700%s|rg |cffc7c7cf%d|rs |cffeda55f%d|rc", Shared.FormatNumberWithDots(gold), silver, cop)
end

function Shared.ParseGoldInputToCopper(rawText)
    if type(rawText) ~= "string" then return 0 end
    local trimmed = rawText:match("^%s*(.-)%s*$") or ""
    if trimmed == "" then return 0 end
    local goldPart, decPart = trimmed:match("^(%d+)%.(%d+)$")
    if goldPart then
        local g = tonumber(goldPart) or 0
        local padded = (decPart .. "0000"):sub(1, 4)
        local sc = tonumber(padded) or 0
        return g * 10000 + math.floor(sc / 100) * 100 + (sc % 100)
    end
    local num = tonumber(trimmed)
    if not num or num <= 0 then return 0 end
    return math.floor(num * 10000)
end

function Shared.ApplyFont(mod, fontString, defaultSize, customSizeKey, defaultOutline, customFontKey, customOutlineKey)
    if not fontString then return end
    local db = mod and mod.db or {}
    local fontFace = (customFontKey and db[customFontKey]) or db.font or "Friz Quadrata TT"
    local outline = (customOutlineKey and db[customOutlineKey]) or db.fontOutline or defaultOutline or "OUTLINE"
    local size = (customSizeKey and db[customSizeKey]) or defaultSize or 12
    local showShadow = (db.showFontShadow == true)
    local utils = ns.Utils or (RoithiUI and RoithiUI.Utils)
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(fontString, fontFace, size, outline, showShadow, "Friz Quadrata TT")
    end
    if fontString.IsObjectType and fontString:IsObjectType("FontString") and fontString.SetDrawLayer then
        fontString:SetDrawLayer("OVERLAY", 7)
    end
end

function Shared.CreateFlatButton(parent, width, height, text, fontMod, fontSize, template)
    local fullTemplate = template and (template .. ", BackdropTemplate") or "BackdropTemplate"
    local btn = CreateFrame("Button", nil, parent, fullTemplate)
    btn:SetSize(width or 64, height or 20)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        btn:SetBackdropColor(0.12, 0.12, 0.12, 0.9)
        btn:SetBackdropBorderColor(0.28, 0.28, 0.28, 1.0)
    end
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn)
    hl:SetColorTexture(1, 1, 1, 0.14)
    btn:SetHighlightTexture(hl)

    local label = btn:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(fontMod, label, fontSize or 11, "categoryFontSize", "OUTLINE")
    label:SetPoint("LEFT", btn, "LEFT", 4, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
    if label.SetJustifyH then label:SetJustifyH("CENTER") end
    if label.SetWordWrap then label:SetWordWrap(false) end
    label:SetText(text or "")
    label:SetTextColor(0.9, 0.9, 0.9, 1)
    btn.label = label
    return btn
end

--- Expand a flat button width so its label never truncates at current font sizes.
function Shared.FitFlatButtonWidth(btn, minWidth, padding)
    if not btn then return 0 end
    local label = btn.label
    local textW = 0
    if label then
        if label.GetUnboundedStringWidth then
            textW = label:GetUnboundedStringWidth() or 0
        elseif label.GetStringWidth then
            textW = label:GetStringWidth() or 0
        end
    end
    local w = math.max(minWidth or 48, math.ceil(textW) + (padding or 16))
    btn:SetWidth(w)
    return w
end

function Shared.SlotSetBackdropColor(s, r, g, b, a)
    if not s or (s.lastBgR == r and s.lastBgG == g and s.lastBgB == b and s.lastBgA == a) then
        return
    end
    s.lastBgR, s.lastBgG, s.lastBgB, s.lastBgA = r, g, b, a
    if s.roithiBg and s.roithiBg.SetVertexColor then
        s.roithiBg:SetVertexColor(r, g, b, a)
    end
end

function Shared.SlotSetBackdropBorderColor(s, r, g, b, a)
    if not s or (s.lastBorderR == r and s.lastBorderG == g and s.lastBorderB == b and s.lastBorderA == a) then
        return
    end
    s.lastBorderR, s.lastBorderG, s.lastBorderB, s.lastBorderA = r, g, b, a
    local border = s.roithiBorder
    if not border then return end
    if border.top and border.top.SetVertexColor then border.top:SetVertexColor(r, g, b, a) end
    if border.bottom and border.bottom.SetVertexColor then border.bottom:SetVertexColor(r, g, b, a) end
    if border.left and border.left.SetVertexColor then border.left:SetVertexColor(r, g, b, a) end
    if border.right and border.right.SetVertexColor then border.right:SetVertexColor(r, g, b, a) end
end

function Shared.ApplySlotDesat(slotFrame, isDimmed, isLocked)
    local shouldDesat = (isDimmed == true) or (isLocked == true)
    if slotFrame.lastDesat ~= shouldDesat then
        local tex = slotFrame.icon or slotFrame.Icon
        if tex and tex.SetDesaturated then
            tex:SetDesaturated(shouldDesat)
        end
        slotFrame.lastDesat = shouldDesat
    end
end

local function StripNativeSlotTextures(slot, icon)
    if slot.IconMask and icon and icon.RemoveMaskTexture then
        ns.Utils.SafeCall(icon.RemoveMaskTexture, icon, slot.IconMask)
    end
    if slot.CircleMask and icon and icon.RemoveMaskTexture then
        ns.Utils.SafeCall(icon.RemoveMaskTexture, icon, slot.CircleMask)
    end
    if slot.IconBorder then
        slot.IconBorder:SetAlpha(0)
        if slot.IconBorder.Hide then slot.IconBorder:Hide() end
    end
    local norm = slot.GetNormalTexture and slot:GetNormalTexture()
    if type(norm) == "table" then
        if norm.SetTexture then norm:SetTexture(nil) end
        if norm.SetAlpha then norm:SetAlpha(0) end
        if norm.Hide then norm:Hide() end
    end
    if slot.NormalTexture then
        if slot.NormalTexture.SetTexture then slot.NormalTexture:SetTexture(nil) end
        if slot.NormalTexture.SetAlpha then slot.NormalTexture:SetAlpha(0) end
        if slot.NormalTexture.Hide then slot.NormalTexture:Hide() end
    end
    if slot.ExtendedSlot then
        slot.ExtendedSlot:SetAlpha(0)
        if slot.ExtendedSlot.Hide then slot.ExtendedSlot:Hide() end
    end
    for idx, region in ipairs({ slot:GetRegions() }) do
        if idx > 0 and region.IsObjectType and region:IsObjectType("Texture") and region ~= icon and region ~= slot.roithiBg then
            local tex = region.GetTexture and region:GetTexture()
            local atlas = region.GetAtlas and region:GetAtlas()
            local str = (type(tex) == "string" and tex or "") .. (type(atlas) == "string" and atlas or "")
            local lower = str:lower()
            if lower:find("border") or lower:find("normal") or lower:find("slot") or lower:find("glow") or lower:find("ring") or lower:find("itemslotbackground") then
                region:SetAlpha(0)
                if region.SetTexture then region:SetTexture(nil) end
                if region.Hide then region.Hide(region) end
            end
        end
    end
end

function Shared.UpdateSlotBadgeGeometry(mod, slot)
    if not mod or not slot then return end
    local db = mod.db or {}
    if slot.count then
        if slot.count.ClearAllPoints then slot.count:ClearAllPoints() end
        slot.count:SetPoint(db.itemCountAnchor or "BOTTOMRIGHT", slot, db.itemCountAnchor or "BOTTOMRIGHT", db.itemCountX or -2, db.itemCountY or 2)
        Shared.ApplyFont(mod, slot.count, 12, "itemCountFontSize", "OUTLINE", "itemCountFont", "itemCountFontOutline")
    end
    if slot.ilvl then
        if slot.ilvl.ClearAllPoints then slot.ilvl:ClearAllPoints() end
        slot.ilvl:SetPoint(db.itemLevelAnchor or "TOPLEFT", slot, db.itemLevelAnchor or "TOPLEFT", db.itemLevelX or 2, db.itemLevelY or -2)
        Shared.ApplyFont(mod, slot.ilvl, 12, "itemLevelFontSize", "OUTLINE", "itemLevelFont", "itemLevelFontOutline")
    end
    if slot.questIcon then
        slot.questIcon:SetSize(db.questIndicatorSize or 16, db.questIndicatorSize or 16)
        if slot.questIcon.ClearAllPoints then slot.questIcon:ClearAllPoints() end
        slot.questIcon:SetPoint(db.questIndicatorAnchor or "BOTTOMLEFT", slot, db.questIndicatorAnchor or "BOTTOMLEFT", db.questIndicatorX or 1, db.questIndicatorY or 1)
    end
    if slot.junkIcon then
        slot.junkIcon:SetSize(db.junkIndicatorSize or 14, db.junkIndicatorSize or 14)
        if slot.junkIcon.ClearAllPoints then slot.junkIcon:ClearAllPoints() end
        slot.junkIcon:SetPoint(db.junkIndicatorAnchor or "BOTTOMLEFT", slot, db.junkIndicatorAnchor or "BOTTOMLEFT", db.junkIndicatorX or 1, db.junkIndicatorY or 1)
    end
    if slot.reagentQualityIcon then
        local sz = db.reagentQualitySize or 32
        slot.reagentQualityIcon:SetSize(sz, sz)
        if slot.reagentQualityIcon.ClearAllPoints then slot.reagentQualityIcon:ClearAllPoints() end
        slot.reagentQualityIcon:SetPoint(db.reagentQualityAnchor or "TOPLEFT", slot, db.reagentQualityAnchor or "TOPLEFT", db.reagentQualityX ~= nil and db.reagentQualityX or -6, db.reagentQualityY ~= nil and db.reagentQualityY or 6)
    end
    if slot.tabBadge then
        Shared.ApplyFont(mod, slot.tabBadge, 9, nil, "OUTLINE")
    end
end

local function CreateSlotOverlays(mod, slot)
    if not slot.roithiBorder then
        local function CreateEdgeTex()
            local t = slot:CreateTexture(nil, "OVERLAY", nil, 5)
            if t.SetColorTexture then t:SetColorTexture(1, 1, 1, 1) end
            return t
        end
        local top = CreateEdgeTex()
        top:SetHeight(1)
        top:SetPoint("TOPLEFT", slot, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", slot, "TOPRIGHT", 0, 0)
        local bottom = CreateEdgeTex()
        bottom:SetHeight(1)
        bottom:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0, 0)
        local left = CreateEdgeTex()
        left:SetWidth(1)
        left:SetPoint("TOPLEFT", slot, "TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 0, 0)
        local right = CreateEdgeTex()
        right:SetWidth(1)
        right:SetPoint("TOPRIGHT", slot, "TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0, 0)
        slot.roithiBorder = { top = top, bottom = bottom, left = left, right = right }
        slot:SetBackdropBorderColor(0.2, 0.2, 0.2, 1.0)
    end

    local db = mod and mod.db or {}
    local count = slot.Count or slot.count or slot:CreateFontString(nil, "OVERLAY")
    if count.ClearAllPoints then count:ClearAllPoints() end
    count:SetPoint(db.itemCountAnchor or "BOTTOMRIGHT", slot, db.itemCountAnchor or "BOTTOMRIGHT", db.itemCountX or -2, db.itemCountY or 2)
    slot.count = count
    slot.Count = count
    Shared.ApplyFont(mod, count, 12, "itemCountFontSize", "OUTLINE", "itemCountFont", "itemCountFontOutline")

    local ilvl = slot.ilvl or slot:CreateFontString(nil, "OVERLAY")
    if ilvl.ClearAllPoints then ilvl:ClearAllPoints() end
    ilvl:SetPoint(db.itemLevelAnchor or "TOPLEFT", slot, db.itemLevelAnchor or "TOPLEFT", db.itemLevelX or 2, db.itemLevelY or -2)
    slot.ilvl = ilvl
    Shared.ApplyFont(mod, ilvl, 12, "itemLevelFontSize", "OUTLINE", "itemLevelFont", "itemLevelFontOutline")

    if not slot.fav then
        local fav = slot:CreateTexture(nil, "OVERLAY")
        fav:SetSize(14, 14)
        fav:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -1, -1)
        if fav.SetAtlas then fav:SetAtlas("auctionhouse-icon-favorite") else fav:SetTexture("Interface\\Common\\Reputation-Star") end
        fav:Hide()
        slot.fav = fav
    end
    if not slot.questIcon then
        local q = slot:CreateTexture(nil, "OVERLAY", nil, 6)
        q:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
        q:Hide()
        slot.questIcon = q
    end
    if not slot.cosmeticIcon then
        local c = slot:CreateTexture(nil, "OVERLAY", nil, 6)
        c:SetSize(14, 14)
        c:SetPoint("TOPLEFT", slot, "TOPLEFT", 2, -2)
        if c.SetAtlas then c:SetAtlas("transmog-icon-ui") end
        c:Hide()
        slot.cosmeticIcon = c
    end
    if not slot.junkIcon then
        local j = slot:CreateTexture(nil, "OVERLAY", nil, 6)
        if j.SetAtlas then j:SetAtlas("bags-junkcoin") else j:SetTexture("Interface\\Icons\\inv_misc_coin_01") end
        j:Hide()
        slot.junkIcon = j
    end
    if not slot.reagentQualityIcon then
        local rq = slot:CreateTexture(nil, "OVERLAY", nil, 6)
        rq:Hide()
        slot.reagentQualityIcon = rq
    end
    if not slot.tabBadge then
        local tb = slot:CreateFontString(nil, "OVERLAY")
        Shared.ApplyFont(mod, tb, 9, nil, "OUTLINE")
        tb:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 2, 2)
        tb:SetTextColor(0.2, 0.85, 1.0, 0.95)
        tb:Hide()
        slot.tabBadge = tb
    end
    Shared.UpdateSlotBadgeGeometry(mod, slot)
end

function Shared.StyleSlotFrame(mod, slot)
    slot.emptyBackgroundAtlas = nil
    slot.emptyBackgroundTexture = nil
    slot.GetItemButtonBackgroundTexture = function() return nil, false end
    slot.UpdateQuestItem = function(s)
        if s and s.IconQuestTexture then s.IconQuestTexture:Hide() end
    end
    slot.SetItemButtonTexture = function(s, texture)
        local iconTex = s.icon or s.Icon
        if not iconTex then return end
        if texture and texture ~= "" then
            if iconTex.SetTexture then iconTex:SetTexture(texture) end
            iconTex:Show()
        else
            if iconTex.SetAtlas then iconTex:SetAtlas(nil) end
            if iconTex.SetTexture then iconTex:SetTexture(nil) end
            iconTex:Hide()
        end
    end

    if not slot.roithiBg then
        local bg = slot:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(slot)
        if bg.SetColorTexture then bg:SetColorTexture(1, 1, 1, 1) end
        slot.roithiBg = bg
    end
    slot.SetBackdropColor = Shared.SlotSetBackdropColor
    slot.SetBackdropBorderColor = Shared.SlotSetBackdropBorderColor
    slot:SetBackdropColor(0.05, 0.05, 0.05, 0.8)

    local icon = slot.icon or slot.Icon or (slot.GetName and _G[slot:GetName() .. "IconTexture"])
    if not icon then
        icon = slot:CreateTexture(nil, "ARTWORK")
    end
    if icon.ClearAllPoints then icon:ClearAllPoints() end
    icon:SetPoint("TOPLEFT", slot, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -1, 1)
    if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    slot.icon = icon
    slot.Icon = icon

    StripNativeSlotTextures(slot, icon)
    CreateSlotOverlays(mod, slot)

    slot.noProfessionQualityOverlay = true
    slot.GetItemContextMatchResult = nil
    slot.itemContextMatchResult = nil
    slot.UpdateItemContextOverlay = function(s)
        if s and s.ItemContextOverlay then s.ItemContextOverlay:Hide() end
    end
    slot.UpdateItemContextMatching = function(s)
        if s and s.ItemContextOverlay then s.ItemContextOverlay:Hide() end
    end
    if _G.EventRegistry and _G.EventRegistry.UnregisterCallback then
        ns.Utils.SafeCall(_G.EventRegistry.UnregisterCallback, _G.EventRegistry, "ItemButton.UpdateCraftedProfessionQualityShown", slot)
        ns.Utils.SafeCall(_G.EventRegistry.UnregisterCallback, _G.EventRegistry, "ItemButton.UpdateItemContextMatching", slot)
    end
    if _G.ItemButtonUtil and _G.ItemButtonUtil.UnregisterCallback and _G.ItemButtonUtil.Event and _G.ItemButtonUtil.Event.ItemContextChanged then
        ns.Utils.SafeCall(_G.ItemButtonUtil.UnregisterCallback, _G.ItemButtonUtil.Event.ItemContextChanged, slot)
    end
    if slot.ProfessionQualityOverlay then
        if slot.ProfessionQualityOverlay.SetTexture then slot.ProfessionQualityOverlay:SetTexture(nil) end
        slot.ProfessionQualityOverlay:Hide()
    end
    for _, key in ipairs({ "NewItemTexture", "BattlepayItemTexture", "BagIndicator", "UpgradeIcon", "flash", "IconQuestTexture", "searchOverlay", "ItemContextOverlay", "IconOverlay", "IconOverlay2" }) do
        if slot[key] and slot[key].Hide then slot[key]:Hide() end
    end
    if slot.JunkIcon and slot.JunkIcon ~= slot.junkIcon and slot.JunkIcon.Hide then
        slot.JunkIcon:Hide()
    end
end

function Shared.BuildStaticItemMeta(itemID, link, fallbackQuality)
    local targetItem = link or itemID
    local cached = targetItem and staticItemMetaCache[targetItem] or nil
    if cached then
        return cached
    end

    local meta = { quality = fallbackQuality or 1 }
    if itemID and _G.C_Item and _G.C_Item.GetItemInfoInstant then
        local _, iType, iSubType, eqLoc, _, cID, scID = _G.C_Item.GetItemInfoInstant(itemID)
        meta.itemType = iType
        meta.itemSubType = iSubType
        meta.equipLoc = eqLoc
        meta.classID = cID
        meta.subclassID = scID
    end

    local loaded = false
    if targetItem then
        local getItemFn = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
        if getItemFn then
            local iName, _, iQuality, iLvl, _, iType, iSubType, _, eqLoc, _, _, cID, scID, bType, expacID, _, isCraft = getItemFn(targetItem)
            if iName then
                loaded = true
                meta.name = iName
                meta.itemType = meta.itemType or iType
                meta.itemSubType = meta.itemSubType or iSubType
                meta.equipLoc = meta.equipLoc or eqLoc
                meta.quality = iQuality or meta.quality
                meta.itemLevel = iLvl
                meta.classID = meta.classID or cID
                meta.subclassID = meta.subclassID or scID
                meta.bindType = bType
                meta.expID = expacID
                meta.isCraftingReagent = isCraft
            elseif itemID and _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
                _G.C_Item.RequestLoadItemDataByID(itemID)
            end
        end
    end

    if not meta.itemLevel and link and _G.C_Item and _G.C_Item.GetDetailedItemLevelInfo then
        meta.itemLevel = _G.C_Item.GetDetailedItemLevelInfo(link)
    end
    if loaded and targetItem then
        staticItemMetaCache[targetItem] = meta
    end
    return meta
end

function Shared.GetReagentQualityAtlas(itemID, link)
    if not Shared.IsRetailClient() then return nil end
    local tradeSkill = _G.C_TradeSkillUI
    if not (tradeSkill and tradeSkill.GetItemReagentQualityInfo) then
        return nil
    end
    if itemID and reagentQualityCache[itemID] ~= nil then
        return reagentQualityCache[itemID] or nil
    end
    local targetItem = link or itemID
    if not targetItem then return nil end
    local ok, qInfo = ns.Utils.SafeCall(tradeSkill.GetItemReagentQualityInfo, targetItem)
    local atlas = ok and type(qInfo) == "table" and (qInfo.iconSmall or qInfo.iconInventory or qInfo.icon) or nil
    if itemID then
        reagentQualityCache[itemID] = atlas or false
    end
    return atlas
end

function Shared.ItemCanHaveCooldown(itemID)
    if not itemID then return false end
    local cached = itemHasUseCache[itemID]
    if cached ~= nil then return cached end
    local spellName, spellID
    if _G.C_Item and _G.C_Item.GetItemSpell then
        spellName, spellID = _G.C_Item.GetItemSpell(itemID)
    elseif _G.GetItemSpell then
        spellName, spellID = _G.GetItemSpell(itemID)
    else
        return true
    end
    local hasUse = (spellName ~= nil) or (spellID ~= nil)
    itemHasUseCache[itemID] = hasUse
    return hasUse
end

function Shared.GetCurrentExpLevel()
    if _G.LE_EXPANSION_LEVEL_CURRENT then
        return _G.LE_EXPANSION_LEVEL_CURRENT
    elseif _G.GetServerExpansionLevel then
        return _G.GetServerExpansionLevel()
    elseif _G.GetExpansionLevel then
        return _G.GetExpansionLevel()
    end
    return 10
end

function Shared.IsItemJunk(mod, itemData)
    if not itemData or not itemData.itemID then return false end
    local bagsMod = Shared.GetBagsMod()
    if bagsMod and bagsMod.GetItemAssignedCategory then
        local assigned = bagsMod:GetItemAssignedCategory(itemData)
        if assigned then
            return assigned == "JUNK"
        end
    end
    local favs = Shared.GetSharedFavorites(mod)
    if favs and favs[itemData.itemID] then
        return false
    end
    return itemData.quality == 0
end

local function GetSafeTooltipText(itemData)
    if not itemData then return "" end
    local data = nil
    if itemData.bag and itemData.slot and _G.C_TooltipInfo and _G.C_TooltipInfo.GetBagItem then
        data = _G.C_TooltipInfo.GetBagItem(itemData.bag, itemData.slot)
    elseif itemData.link and _G.C_TooltipInfo and _G.C_TooltipInfo.GetHyperlink then
        data = _G.C_TooltipInfo.GetHyperlink(itemData.link)
    end
    local text = ""
    if data and data.lines then
        for _, line in ipairs(data.lines) do
            if line.leftText then text = text .. " " .. line.leftText end
            if line.rightText then text = text .. " " .. line.rightText end
        end
    end
    return text:lower()
end

local function MatchesItemSlot(equipLoc, slotQuery)
    if not equipLoc or equipLoc == "" then return false end
    local eqLower = equipLoc:lower()
    local num = tonumber(slotQuery)
    local locs = num and SLOT_ID_TO_EQUIP_LOCS[num] or SLOT_NAME_TO_EQUIP_LOCS[slotQuery]
    if locs then
        for _, loc in ipairs(locs) do
            if eqLower == loc then return true end
        end
    end
    return false
end

local function MatchTypeToken(val, itemData, typeLower, subTypeLower, equipLower)
    if val == "gear" then return itemData.classID == 4 or itemData.classID == 2 end
    if val == "weapon" or val == "weapons" then return itemData.classID == 2 end
    if val == "armor" then return itemData.classID == 4 end
    if val == "consumable" or val == "consumables" then return itemData.classID == 0 end
    if val == "reagent" or val == "reagents" then return itemData.classID == 7 or itemData.isCraftingReagent == true end
    return (typeLower:find(val, 1, true) ~= nil)
        or (subTypeLower:find(val, 1, true) ~= nil)
        or (equipLower:find(val, 1, true) ~= nil)
end

local function MatchBindToken(val, itemData, GetTooltip)
    local tt = GetTooltip()
    if val == "bop" or val == "soulbound" then
        return (itemData.bindType == 1) or tt:find("soulbound", 1, true) or tt:find("binds when picked up", 1, true)
    elseif val == "boe" then
        return (itemData.bindType == 2) or tt:find("binds when equipped", 1, true)
    elseif val == "bou" then
        return (itemData.bindType == 3) or tt:find("binds when used", 1, true)
    elseif val == "account" or val == "boa" or val == "wue" or val == "warbound" then
        return (itemData.bindType == 4) or (itemData.isWarbound == true) or tt:find("account", 1, true) or tt:find("warbound", 1, true)
    end
    return false
end

local function MatchIlvlToken(expr, itemData)
    local curLvl = itemData.itemLevel or 0
    if expr:find("^>") then
        return curLvl > (tonumber(expr:sub(2)) or 0)
    elseif expr:find("^<") then
        return curLvl < (tonumber(expr:sub(2)) or 0)
    elseif expr:find("%-") then
        local minL, maxL = expr:match("(%d+)%-(%d+)")
        return curLvl >= (tonumber(minL) or 0) and curLvl <= (tonumber(maxL) or 9999)
    end
    return curLvl == (tonumber(expr) or 0)
end

local function IsReagentBagItem(itemData)
    if not (itemData and Shared.SupportsReagentBag()) then return false end
    local reagentBag = (_G.Enum and _G.Enum.BagIndex and _G.Enum.BagIndex.ReagentBag) or 5
    return itemData.bag == reagentBag
end

local function IsKeyringBagID(bagID)
    if bagID == nil then return false end
    local keyringID = _G.KEYRING_CONTAINER or (_G.Enum and _G.Enum.BagIndex and _G.Enum.BagIndex.Keyring) or -2
    return bagID == keyringID
end

local function MatchSingleToken(token, itemData, GetTooltip, nameLower, typeLower, subTypeLower, equipLower, mod)
    if token:find("^name:") or token:find("^n:") then
        local val = token:gsub("^name:", ""):gsub("^n:", "")
        return (nameLower:find(val, 1, true) ~= nil)
    elseif token:find("^type:") or token:find("^t:") then
        return MatchTypeToken(token:gsub("^type:", ""):gsub("^t:", ""), itemData, typeLower, subTypeLower, equipLower)
    elseif token:find("^bind:") or token:find("^b:") then
        return MatchBindToken(token:gsub("^bind:", ""):gsub("^b:", ""), itemData, GetTooltip)
    elseif token:find("^reagent:") or token:find("^r:") then
        local val = token:gsub("^reagent:", ""):gsub("^r:", "")
        local isReagent = (itemData.classID == 7 or itemData.isCraftingReagent == true or IsReagentBagItem(itemData))
        if val == "no" or val == "false" or val == "0" then return not isReagent end
        return isReagent
    elseif token:find("^exp:") or token:find("^expansion:") then
        local val = token:gsub("^expansion:", ""):gsub("^exp:", "")
        local targetID = EXPANSION_NAME_MAP[val] or tonumber(val)
        if targetID and itemData.expID ~= nil then return itemData.expID == targetID end
        return GetTooltip():find(val, 1, true) ~= nil
    elseif token:find("^quality:") or token:find("^q:") then
        local val = token:gsub("^quality:", ""):gsub("^q:", "")
        local targetQ = QUALITY_NAME_MAP[val] or tonumber(val)
        return targetQ ~= nil and itemData.quality == targetQ
    elseif token:find("^ilvl:") or token:find("^lvl:") then
        local expr = token:gsub("^ilvl:", ""):gsub("^lvl:", "")
        return MatchIlvlToken(expr, itemData)
    elseif token:find("^boss:") or token:find("^dropped%-by:") then
        local val = token:gsub("^dropped%-by:", ""):gsub("^boss:", ""):gsub("^%.", "")
        return GetTooltip():find(val, 1, true) ~= nil
    elseif token:find("^zone:") or token:find("^dropped%-in:") then
        local val = token:gsub("^dropped%-in:", ""):gsub("^zone:", "")
        return GetTooltip():find(val, 1, true) ~= nil
    elseif token:find("^slot:") or token:find("^s:") then
        local val = token:gsub("^slot:", ""):gsub("^s:", "")
        return MatchesItemSlot(itemData.equipLoc, val)
    elseif token == "junk" or token == "j" then
        return itemData.quality == 0
    elseif token == "new" then
        return itemData.isNew == true
    elseif token == "fav" or token == "favorite" or token == "favorites" then
        return Shared.GetSharedFavorites(mod)[itemData.itemID] == true
    elseif token == "wue" or token == "warbound" then
        return MatchBindToken("warbound", itemData, GetTooltip)
    elseif token == "boe" or token == "bop" then
        return MatchBindToken(token, itemData, GetTooltip)
    elseif token == "gear" then
        return itemData.classID == 4 or itemData.classID == 2
    elseif token == "weapon" or token == "weapons" then
        return itemData.classID == 2
    elseif token == "armor" then
        return itemData.classID == 4
    elseif token == "reagents" or token == "reagent" then
        return itemData.classID == 7 or itemData.isCraftingReagent == true or IsReagentBagItem(itemData)
    elseif QUALITY_NAME_MAP[token] ~= nil and token ~= "poor" and token ~= "common" then
        return itemData.quality == QUALITY_NAME_MAP[token]
    end

    return (nameLower:find(token, 1, true) ~= nil)
        or (typeLower:find(token, 1, true) ~= nil)
        or (subTypeLower:find(token, 1, true) ~= nil)
        or (equipLower:find(token, 1, true) ~= nil)
        or (not tonumber(token) and MatchesItemSlot(itemData.equipLoc, token))
end

function Shared.MatchesSearchQuery(mod, itemData, query)
    if not itemData or (not itemData.itemID and not itemData.name) then return false end
    if not query or query == "" then return true end

    local cachedTooltip = nil
    local function GetTooltip()
        if not cachedTooltip then cachedTooltip = GetSafeTooltipText(itemData) end
        return cachedTooltip
    end

    local nameLower = (itemData.name or ""):lower()
    local typeLower = (itemData.itemType or ""):lower()
    local subTypeLower = (itemData.itemSubType or ""):lower()
    local equipLower = (itemData.equipLoc or ""):lower()
    local normalized = query:lower():gsub("%s+or%s+", "\1"):gsub("||", "\1"):gsub(",", "\1")

    local anyClauseValid = false
    for clause in string.gmatch(normalized, "[^\1]+") do
        clause = clause:match("^%s*(.-)%s*$")
        if clause ~= "" then
            anyClauseValid = true
            local andClause = clause:gsub("%s+and%s+", " "):gsub("&&", " ")
            local clauseMatched, hasTokens = true, false
            for token in string.gmatch(andClause, "%S+") do
                hasTokens = true
                if not MatchSingleToken(token, itemData, GetTooltip, nameLower, typeLower, subTypeLower, equipLower, mod) then
                    clauseMatched = false
                    break
                end
            end
            if hasTokens and clauseMatched then return true end
        end
    end
    return not anyClauseValid
end

local function ResolveItemExpID(itemData)
    if itemData.expID ~= nil then return itemData.expID end
    local target = itemData.link or itemData.itemID
    if target then
        local getItemFn = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
        if getItemFn then
            local expID = select(15, getItemFn(target))
            if expID ~= nil then return expID end
        end
    end
    if itemData.itemID and _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
        _G.C_Item.RequestLoadItemDataByID(itemData.itemID)
    end
    return nil
end

function Shared.MatchesSubFilter(mod, itemData, activeCategory, subFilterID)
    if not itemData or not itemData.itemID then return false end
    local subFilter = subFilterID
    if not subFilter then
        if activeCategory == "GEAR" then
            subFilter = (mod and mod.activeGearSubFilter) or "ALL"
        elseif activeCategory == "REAGENTS" then
            subFilter = (mod and mod.activeReagentSubFilter) or "ALL"
        else
            return true
        end
    end
    if subFilter == "ALL" then return true end

    if activeCategory == "GEAR" then
        if subFilter == "WEAPONS" then
            return itemData.classID == 2 or itemData.equipLoc == "INVTYPE_SHIELD" or itemData.equipLoc == "INVTYPE_HOLDABLE"
        elseif subFilter == "TRINKETS" then
            return itemData.equipLoc == "INVTYPE_TRINKET"
        elseif subFilter == "ARMOR" then
            return itemData.classID == 4 and itemData.equipLoc ~= "INVTYPE_TRINKET" and itemData.equipLoc ~= "INVTYPE_SHIELD" and itemData.equipLoc ~= "INVTYPE_HOLDABLE"
        elseif subFilter == "SETS" then
            if itemData.inEquipmentSet ~= nil then return itemData.inEquipmentSet == true end
            if _G.C_Container and _G.C_Container.GetContainerItemEquipmentSetInfo and itemData.bag and itemData.slot then
                return _G.C_Container.GetContainerItemEquipmentSetInfo(itemData.bag, itemData.slot) == true
            end
            return false
        elseif subFilter == "PAST_EXP" then
            local expID = ResolveItemExpID(itemData)
            return expID ~= nil and expID < Shared.GetCurrentExpLevel()
        elseif subFilter == "NOT_SOULBOUND" then
            local isBound = itemData.isBound
            if isBound == nil and itemData.bag and itemData.slot and _G.ItemLocation and _G.C_Item and _G.C_Item.IsBound then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(itemData.bag, itemData.slot)
                if loc and _G.C_Item.DoesItemExist and _G.C_Item.DoesItemExist(loc) then
                    isBound = _G.C_Item.IsBound(loc)
                end
            end
            return not isBound
        elseif subFilter == "WARBOUND" then
            if itemData.bindType == 4 or itemData.isWarbound == true then return true end
            if itemData.bag and itemData.slot and _G.ItemLocation and _G.C_Item and _G.C_Item.IsBoundToAccountUntilEquip then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(itemData.bag, itemData.slot)
                if loc and _G.C_Item.DoesItemExist and _G.C_Item.DoesItemExist(loc) then
                    return _G.C_Item.IsBoundToAccountUntilEquip(loc) == true
                end
            end
            return false
        end
    elseif activeCategory == "REAGENTS" then
        local expID = ResolveItemExpID(itemData)
        if subFilter == "CURRENT_EXP" then
            return expID ~= nil and expID >= Shared.GetCurrentExpLevel()
        elseif subFilter == "PAST_EXP" then
            return expID ~= nil and expID < Shared.GetCurrentExpLevel()
        end
    end
    return true
end

function Shared.ItemMatchesCategory(mod, itemData, activeCategory)
    if not itemData or not itemData.itemID then return false end
    if not activeCategory or activeCategory == "ALL" then return true end

    local bagsMod = Shared.GetBagsMod()
    if bagsMod and bagsMod.GetItemAssignedCategory then
        local assigned = bagsMod:GetItemAssignedCategory(itemData)
        if assigned then
            if assigned == "WEAPONS" then assigned = "GEAR" end
            local target = (activeCategory == "WEAPONS") and "GEAR" or activeCategory
            return assigned == target
        end
    end

    if activeCategory == "NEW" then
        if Shared.IsItemJunk(mod, itemData) then return false end
        return itemData.isNew == true
    elseif activeCategory == "FAVORITES" then
        return Shared.GetSharedFavorites(mod)[itemData.itemID] == true
    elseif activeCategory == "GEAR" or activeCategory == "WEAPONS" then
        return itemData.classID == 4 or itemData.classID == 2
    elseif activeCategory == "CONSUMABLES" then
        return itemData.classID == 0
    elseif activeCategory == "REAGENTS" then
        return itemData.classID == 7 or itemData.isCraftingReagent == true or IsReagentBagItem(itemData)
    elseif activeCategory == "QUEST" then
        return itemData.isQuest == true or itemData.classID == 12
    elseif activeCategory == "JUNK" then
        return Shared.IsItemJunk(mod, itemData)
    elseif activeCategory == "KEYRING" then
        return IsKeyringBagID(itemData.bag) or itemData.classID == 13
    elseif activeCategory == "MISC" then
        return itemData.quality ~= 0 and not itemData.isQuest and itemData.classID ~= 12
            and itemData.classID ~= 2 and itemData.classID ~= 4 and itemData.classID ~= 0
            and itemData.classID ~= 7 and not itemData.isCraftingReagent and not IsReagentBagItem(itemData) and not IsKeyringBagID(itemData.bag)
    end

    local customFilters = (mod and mod.db and mod.db.customFilters) or (bagsMod and bagsMod.db and bagsMod.db.customFilters)
    if customFilters and type(customFilters) == "table" then
        for _, custom in ipairs(customFilters) do
            if custom.id == activeCategory then
                return Shared.MatchesSearchQuery(mod, itemData, custom.query or custom.name)
            end
        end
    end
    return false
end

function Shared.ItemMatchesFilter(mod, itemData, activeCategory, searchText, subFilterID)
    if not itemData or not itemData.itemID then return false end
    if not Shared.ItemMatchesCategory(mod, itemData, activeCategory) then return false end
    if subFilterID and not Shared.MatchesSubFilter(mod, itemData, activeCategory, subFilterID) then return false end
    if searchText and searchText ~= "" then
        return Shared.MatchesSearchQuery(mod, itemData, searchText)
    end
    return true
end

local function UpdateCosmeticBadge(cosmeticIcon, itemData)
    if not cosmeticIcon then return end
    local cItemID = itemData.itemID
    local isLearnable = false
    if cItemID and _G.C_Item and _G.C_Item.IsCosmeticItem then
        if cosmeticItemCache[cItemID] == nil then
            local ok, cosm = ns.Utils.SafeCall(_G.C_Item.IsCosmeticItem, itemData.link or cItemID)
            cosmeticItemCache[cItemID] = (ok and cosm) and true or false
        end
        if cosmeticItemCache[cItemID] then
            if transmogKnownCache[cItemID] == nil and _G.C_TransmogCollection and _G.C_TransmogCollection.PlayerHasTransmog then
                local ok, known = ns.Utils.SafeCall(_G.C_TransmogCollection.PlayerHasTransmog, cItemID)
                if ok then transmogKnownCache[cItemID] = (known == true) end
            end
            isLearnable = (transmogKnownCache[cItemID] ~= true)
        end
    end
    cosmeticIcon:SetShown(isLearnable)
end

function Shared.ApplySlotAdornments(mod, slotFrame, itemData, isDimmed, isHighlighted, tabBadgeText)
    local db = mod and mod.db or {}
    local favs = Shared.GetSharedFavorites(mod)
    slotFrame.wasEmptyCleared = false
    if slotFrame.IconBorder and slotFrame.IconBorder:IsShown() then
        slotFrame.IconBorder:SetAlpha(0)
        slotFrame.IconBorder:Hide()
    end
    if slotFrame.ItemContextOverlay and slotFrame.ItemContextOverlay:IsShown() then
        slotFrame.ItemContextOverlay:Hide()
    end
    if slotFrame.searchOverlay and slotFrame.searchOverlay:IsShown() then
        slotFrame.searchOverlay:Hide()
    end

    local tex = itemData.texture or "Interface\\Icons\\INV_Misc_QuestionMark"
    if slotFrame.lastTexture ~= tex then
        if slotFrame.SetItemButtonTexture then slotFrame:SetItemButtonTexture(tex) end
        local iconTex = slotFrame.icon or slotFrame.Icon
        if iconTex and iconTex.SetTexture then iconTex:SetTexture(tex) end
        slotFrame.lastTexture = tex
    end
    local iconTex = slotFrame.icon or slotFrame.Icon
    if iconTex and not iconTex:IsShown() then iconTex:Show() end

    local targetAlpha = isDimmed and 0.2 or 1.0
    if slotFrame.lastAlpha ~= targetAlpha then
        slotFrame:SetAlpha(targetAlpha)
        slotFrame.lastAlpha = targetAlpha
    end
    slotFrame.isDimmed = isDimmed
    Shared.ApplySlotDesat(slotFrame, isDimmed, itemData.isLocked)

    local br, bg, bb, ba
    if isDimmed then
        br, bg, bb, ba = 0.15, 0.15, 0.15, 0.5
    elseif isHighlighted then
        br, bg, bb, ba = 1.0, 0.82, 0.0, 1.0
    elseif itemData.showQuestBang or itemData.showQuestBorder or itemData.isQuest or (itemData.classID == 12) then
        br, bg, bb, ba = 1.0, 0.85, 0.0, 1.0
    elseif db.qualityBorders ~= false then
        local qc = Shared.GetQualityColor(itemData.quality)
        br, bg, bb, ba = qc.r, qc.g, qc.b, 1.0
    else
        br, bg, bb, ba = 0.2, 0.2, 0.2, 1.0
    end
    slotFrame:SetBackdropBorderColor(br, bg, bb, ba)

    local countText = slotFrame.count or slotFrame.Count
    if countText then
        if itemData.count and itemData.count > 1 then
            local countStr = tostring(itemData.count)
            if slotFrame.lastCountText ~= countStr then
                countText:SetText(countStr)
                slotFrame.lastCountText = countStr
            end
            if not countText:IsShown() then countText:Show() end
        else
            if slotFrame.lastCountText ~= nil then
                countText:SetText("")
                slotFrame.lastCountText = nil
            end
            if countText:IsShown() then countText:Hide() end
        end
    end

    if slotFrame.ilvl then
        if db.showItemLevel ~= false and itemData.itemLevel and itemData.itemLevel > 1 and (itemData.classID == 2 or itemData.classID == 4) then
            local ilvlStr = tostring(itemData.itemLevel)
            if slotFrame.lastIlvlText ~= ilvlStr then
                slotFrame.ilvl:SetText(ilvlStr)
                slotFrame.lastIlvlText = ilvlStr
            end
            if db.colorItemLevelByQuality ~= false then
                local qc = Shared.GetQualityColor(itemData.quality)
                slotFrame.ilvl:SetTextColor(qc.r, qc.g, qc.b, 1)
            else
                slotFrame.ilvl:SetTextColor(1, 0.82, 0, 1)
            end
            if not slotFrame.ilvl:IsShown() then slotFrame.ilvl:Show() end
        else
            if slotFrame.lastIlvlText ~= nil then
                slotFrame.ilvl:SetText("")
                slotFrame.lastIlvlText = nil
            end
            if slotFrame.ilvl:IsShown() then slotFrame.ilvl:Hide() end
        end
    end

    if slotFrame.fav then
        slotFrame.fav:SetShown(itemData.itemID and favs[itemData.itemID] == true or false)
    end
    if slotFrame.questIcon then
        local isQuest = itemData.showQuestBang or itemData.showQuestBorder or itemData.isQuest or (itemData.classID == 12)
        slotFrame.questIcon:SetShown(isQuest == true)
    end
    UpdateCosmeticBadge(slotFrame.cosmeticIcon, itemData)
    if slotFrame.junkIcon then
        slotFrame.junkIcon:SetShown((db.showJunkIndicator ~= false) and Shared.IsItemJunk(mod, itemData))
    end
    if slotFrame.reagentQualityIcon then
        local rqAtlas = nil
        if Shared.IsRetailClient() and (db.showReagentQuality ~= false) then
            rqAtlas = itemData.reagentQualityAtlas or Shared.GetReagentQualityAtlas(itemData.itemID, itemData.link)
        end
        if rqAtlas then
            if slotFrame.lastRqAtlas ~= rqAtlas then
                if slotFrame.reagentQualityIcon.SetAtlas then slotFrame.reagentQualityIcon:SetAtlas(rqAtlas) else slotFrame.reagentQualityIcon:SetTexture(rqAtlas) end
                slotFrame.lastRqAtlas = rqAtlas
            end
            slotFrame.reagentQualityIcon:Show()
        else
            slotFrame.reagentQualityIcon:Hide()
            slotFrame.lastRqAtlas = nil
        end
    end
    if slotFrame.tabBadge then
        if tabBadgeText and tabBadgeText ~= "" then
            slotFrame.tabBadge:SetText(tabBadgeText)
            slotFrame.tabBadge:Show()
        else
            slotFrame.tabBadge:Hide()
        end
    end
    slotFrame:SetBackdropColor(0.05, 0.05, 0.05, 0.8)
end

function Shared.ClearSlotAdornments(slotFrame, isSearching)
    if not slotFrame.wasEmptyCleared then
        for _, key in ipairs({ "junkIcon", "reagentQualityIcon", "cosmeticIcon", "questIcon", "fav", "tabBadge" }) do
            if slotFrame[key] and slotFrame[key]:IsShown() then slotFrame[key]:Hide() end
        end
        slotFrame.lastRqAtlas = nil
        local iconTex = slotFrame.icon or slotFrame.Icon
        if iconTex then
            if iconTex.SetDesaturated then iconTex:SetDesaturated(false) end
            if iconTex.SetAtlas then iconTex:SetAtlas(nil) end
            if iconTex.SetTexture then iconTex:SetTexture(nil) end
            if iconTex:IsShown() then iconTex:Hide() end
        end
        if slotFrame.SetItemButtonTexture then slotFrame:SetItemButtonTexture(nil) end
        slotFrame.lastTexture = nil
        slotFrame.lastDesat = nil
        slotFrame.isDimmed = false
        if slotFrame.count and slotFrame.count:IsShown() then slotFrame.count:Hide() end
        slotFrame.lastCountText = nil
        if slotFrame.ItemContextOverlay and slotFrame.ItemContextOverlay:IsShown() then slotFrame.ItemContextOverlay:Hide() end
        if slotFrame.searchOverlay and slotFrame.searchOverlay:IsShown() then slotFrame.searchOverlay:Hide() end
        if slotFrame.ilvl and slotFrame.ilvl:IsShown() then slotFrame.ilvl:Hide() end
        slotFrame.lastIlvlText = nil
        slotFrame.wasEmptyCleared = true
    end
    local targetAlpha = isSearching and 0.2 or 1.0
    if slotFrame.lastAlpha ~= targetAlpha then
        slotFrame:SetAlpha(targetAlpha)
        slotFrame.lastAlpha = targetAlpha
    end
    slotFrame:SetBackdropColor(0.03, 0.03, 0.03, 0.4)
    slotFrame:SetBackdropBorderColor(0.15, 0.15, 0.15, 0.5)
end
