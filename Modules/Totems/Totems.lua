local addonName, ns = ...
if ns.skipLoad then return end
if not ns.IsForever and not ns.isTestEnvironment then return end
local RoithiUI = _G.RoithiUI
local Totems = RoithiUI:NewModule("Totems", "AceEvent-3.0", "AceTimer-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")

Totems.displayName = L["Totem Bar"]
Totems.description = L["Dedicated totem, weapon enhancement, and elemental shield management bar."]
Totems.order = 95
Totems.dbKey = "Totems"

Totems.categories = { "earth", "fire", "water", "air", "shield", "weapon" }

Totems.categoryInfo = {
    earth = { name = L["Earth"], blizzSlot = 2, icon = 136097, emptyItemId = 5175, emptyIcon = "Interface\\Icons\\inv_misc_stonetablet_02", emptyColor = { r = 0.55, g = 0.85, b = 0.45, a = 0.85 } },
    fire = { name = L["Fire"], blizzSlot = 1, icon = 135824, emptyItemId = 5176, emptyIcon = "Interface\\Icons\\INV_Misc_Horn_01", emptyColor = { r = 1.0, g = 0.55, b = 0.3, a = 0.85 } },
    water = { name = L["Water"], blizzSlot = 3, icon = 136070, emptyItemId = 5177, emptyIcon = "Interface\\Icons\\INV_Potion_21", emptyColor = { r = 0.35, g = 0.75, b = 1.0, a = 0.85 } },
    air = { name = L["Air"], blizzSlot = 4, icon = 136014, emptyItemId = 5178, emptyIcon = "Interface\\Icons\\INV_Feather_05", emptyColor = { r = 0.85, g = 0.95, b = 1.0, a = 0.85 } },
    shield = { name = L["Shield"], blizzSlot = nil, icon = 136051, emptyItemId = nil, emptyIcon = "Interface\\Icons\\INV_Shield_04", emptyColor = { r = 0.85, g = 0.85, b = 0.85, a = 0.85 } },
    weapon = { name = L["Weapon"], blizzSlot = nil, icon = 136018, emptyItemId = nil, emptyIcon = "Interface\\Icons\\INV_Mace_01", emptyColor = { r = 0.85, g = 0.85, b = 0.85, a = 0.85 } },
}

Totems.spellsDatabase = {
    earth = {
        { id = 8071, name = "Stoneskin Totem" },
        { id = 8075, name = "Strength of Earth Totem" },
        { id = 8143, name = "Tremor Totem" },
        { id = 2484, name = "Earthbind Totem" },
        { id = 5730, name = "Stoneclaw Totem" },
        { id = 108285, name = "Earthgrab Totem" },
    },
    fire = {
        { id = 3599, name = "Searing Totem" },
        { id = 8190, name = "Magma Totem" },
        { id = 1535, name = "Fire Nova Totem" },
        { id = 8181, name = "Frost Resistance Totem" },
        { id = 8227, name = "Flametongue Totem" },
        { id = 2894, name = "Fire Elemental Totem" },
        { id = 192222, name = "Liquid Magma Totem" },
    },
    water = {
        { id = 5394, name = "Healing Stream Totem" },
        { id = 5675, name = "Mana Spring Totem" },
        { id = 8166, name = "Poison Cleansing Totem" },
        { id = 8170, name = "Disease Cleansing Totem" },
        { id = 8184, name = "Fire Resistance Totem" },
        { id = 16190, name = "Mana Tide Totem" },
        { id = 157153, name = "Cloudburst Totem" },
    },
    air = {
        { id = 8512, name = "Windfury Totem" },
        { id = 8835, name = "Grace of Air Totem" },
        { id = 8177, name = "Grounding Totem" },
        { id = 10595, name = "Nature Resistance Totem" },
        { id = 15107, name = "Windwall Totem" },
        { id = 6495, name = "Sentry Totem" },
        { id = 25908, name = "Tranquil Air Totem" },
        { id = 192058, name = "Capacitor Totem" },
        { id = 192077, name = "Wind Rush Totem" },
        { id = 98008, name = "Spirit Link Totem" },
    },
    shield = {
        { id = 324, name = "Lightning Shield" },
        { id = 52127, name = "Water Shield" },
        { id = 974, name = "Earth Shield" },
    },
    weapon = {
        { id = 8232, name = "Windfury Weapon" },
        { id = 33757, name = "Windfury Weapon" },
        { id = 8024, name = "Flametongue Weapon" },
        { id = 318038, name = "Flametongue Weapon" },
        { id = 8017, name = "Rockbiter Weapon" },
        { id = 8033, name = "Frostbrand Weapon" },
        { id = 51730, name = "Earthliving Weapon" },
        { id = 382021, name = "Earthliving Weapon" },
    },
}

-- Hoisted static shield spells lookup (Zero GC in combat)
local SHIELD_SPELLS = {
    -- Lightning Shield
    [324] = true, [325] = true, [905] = true, [945] = true, [8134] = true,
    [10431] = true, [10432] = true, [25464] = true, [25472] = true, [49280] = true,
    [49281] = true, [192106] = true, [383648] = true,
    -- Water Shield
    [52127] = true, [52129] = true, [52131] = true, [52134] = true, [52136] = true,
    [52138] = true, [52140] = true, [52142] = true, [24398] = true, [33736] = true,
    -- Earth Shield
    [974] = true, [32593] = true, [32594] = true, [49283] = true, [49284] = true,
    [204288] = true,
}

Totems.spellToCategory = {}
for catKey, spellList in pairs(Totems.spellsDatabase) do
    for _, entry in ipairs(spellList) do
        Totems.spellToCategory[entry.id] = catKey
        if entry.name then
            Totems.spellToCategory[string.lower(entry.name)] = catKey
        end
    end
end


Totems.dbKey = "Totems"
Totems.defaultSettings = ns.TotemsDefaults or (ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Totems)

function Totems:IsShaman()
    local _, playerClass = UnitClass("player")
    return playerClass == "SHAMAN"
end

function Totems:ShouldRun()
    if not ns.IsForever and not ns.isTestEnvironment then return false end
    if not self.db or self.db.enabled == false then return false end
    if self.db.showOnAllClasses then return true end
    return self:IsShaman()
end

function Totems:OnInitialize()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Totems or self.defaultSettings
    if not self.db.disabledSpells then self.db.disabledSpells = {} end
    if not self.db.selectedSpells then self.db.selectedSpells = {} end
    self.buttons = {}
    self.availableSpells = {}
end

local IsSecret = ns.Utils.IsSecret

local suppressedBars = setmetatable({}, { __mode = "k" })

function Totems:HideBlizzardTotems()
    local inLockdown = _G.InCombatLockdown and _G.InCombatLockdown()
    local function SuppressBar(f)
        if not f then return end
        if f.UnregisterAllEvents then f:UnregisterAllEvents() end
        if f.SetAlpha then f:SetAlpha(0) end
        if inLockdown then
            self.pendingSuppress = true
        else
            if f.Hide then f:Hide() end
            if f.EnableMouse then f:EnableMouse(false) end
            if f.ClearAllPoints then f:ClearAllPoints() end
            if f.SetPoint then f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -9999, -9999) end
        end
        if not suppressedBars[f] and hooksecurefunc then
            hooksecurefunc(f, "Show", function(s)
                if (not self.IsEnabled or self:IsEnabled()) and self:ShouldRun() then
                    if s.SetAlpha then s:SetAlpha(0) end
                    if _G.InCombatLockdown and _G.InCombatLockdown() then
                        self.pendingSuppress = true
                    else
                        s:Hide()
                    end
                end
            end)
            suppressedBars[f] = true
        end
    end

    SuppressBar(_G.TotemFrame)
    SuppressBar(_G.MultiCastActionBarFrame)
    SuppressBar(_G.TotemTracker)
    SuppressBar(_G.TotemBarFrame)

    if _G.MultiCastActionBarFrame_Update and hooksecurefunc and not self.multiCastHooked then
        hooksecurefunc("MultiCastActionBarFrame_Update", function()
            if (not self.IsEnabled or self:IsEnabled()) and self:ShouldRun() and _G.MultiCastActionBarFrame then
                if _G.MultiCastActionBarFrame.SetAlpha then _G.MultiCastActionBarFrame:SetAlpha(0) end
                if _G.InCombatLockdown and _G.InCombatLockdown() then
                    self.pendingSuppress = true
                else
                    _G.MultiCastActionBarFrame:Hide()
                end
            end
        end)
        self.multiCastHooked = true
    end
    if _G.TotemFrame_Update and hooksecurefunc and not self.totemFrameHooked then
        hooksecurefunc("TotemFrame_Update", function()
            if (not self.IsEnabled or self:IsEnabled()) and self:ShouldRun() and _G.TotemFrame then
                if _G.TotemFrame.SetAlpha then _G.TotemFrame:SetAlpha(0) end
                if _G.InCombatLockdown and _G.InCombatLockdown() then
                    self.pendingSuppress = true
                else
                    _G.TotemFrame:Hide()
                end
            end
        end)
        self.totemFrameHooked = true
    end
end

function Totems:RestoreBlizzardTotems()
    if InCombatLockdown and InCombatLockdown() then return end
    local function RestoreBar(f, updateEvt)
        if not f then return end
        if f.SetAlpha then f:SetAlpha(1) end
        if f.EnableMouse then f:EnableMouse(true) end
        if f.RegisterEvent then
            if updateEvt then f:RegisterEvent(updateEvt) end
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
        end
        if f.Show then f:Show() end
    end

    RestoreBar(_G.TotemFrame, "PLAYER_TOTEM_UPDATE")
    RestoreBar(_G.MultiCastActionBarFrame, "UPDATE_MULTI_CAST_ACTIONBAR")

    if _G.TotemFrame_Update then _G.TotemFrame_Update() end
    if _G.MultiCastActionBarFrame_Update then _G.MultiCastActionBarFrame_Update() end
end

function Totems:OnCombatEnter()
    if self.flyout and self.flyout:IsShown() then
        self.flyout:Hide()
    end
end

function Totems:OnCombatLeave()
    if self.pendingProfileRefresh then
        self.pendingProfileRefresh = false
        self:RefreshProfile()
    end
    if self.pendingSuppress then
        self.pendingSuppress = false
        if self:IsEnabled() and self:ShouldRun() then
            self:HideBlizzardTotems()
        end
    end
    if self.queuedLayout then
        self.queuedLayout = false
        self:UpdateBarLayout()
    end
    if self.queuedAttributes then
        self.queuedAttributes = false
        self:UpdateAllButtonAttributes()
        if self.UpdateCurrentActionButton then
            self:UpdateCurrentActionButton()
        end
    end
end

function Totems:OnEnable()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Totems or self.defaultSettings
    if not self:ShouldRun() then
        if self.bar then self.bar:Hide() end
        return
    end

    self:HideBlizzardTotems()
    self:UpdateAvailableSpells()
    self:CreateTotemBar()
    self:UpdateBarLayout()
    self:SetupLEM()

    self.slotStates = {
        earth = { isActive = false, expirationTime = 0, count = 0 },
        fire = { isActive = false, expirationTime = 0, count = 0 },
        water = { isActive = false, expirationTime = 0, count = 0 },
        air = { isActive = false, expirationTime = 0, count = 0 },
        shield = { isActive = false, expirationTime = 0, count = 0 },
        weapon = { isActive = false, expirationTime = 0, count = 0 },
    }

    if self.SetupSecureKeybindButtons then
        self:SetupSecureKeybindButtons()
    end
    if self.HookQuickKeybindFrame then
        self:HookQuickKeybindFrame()
    end

    self:RegisterEvent("PLAYER_TOTEM_UPDATE", "OnTotemUpdate")
    self:RegisterEvent("SPELLS_CHANGED", "OnSpellsChanged")
    self:RegisterEvent("SPELL_UPDATE_COOLDOWN", "UpdateAllSpellCooldowns")
    self:RegisterEvent("UNIT_AURA", "OnUnitAura")
    self:RegisterEvent("UNIT_INVENTORY_CHANGED", "OnInventoryChanged")
    self:RegisterEvent("WEAPON_ENCHANT_CHANGED", "OnWeaponEnchantChanged")
    self:RegisterEvent("WEAPON_SLOT_CHANGED", "OnWeaponEnchantChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEnteringWorld")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnCombatEnter")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatLeave")
    self:RegisterEvent("UPDATE_BINDINGS", "OnUpdateBindings")
    self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")

    if self.UpdateHotkeys then
        self:UpdateHotkeys()
    end
    self:UpdateAllSpellCooldowns()

    if self.ticker then
        self:CancelTimer(self.ticker)
        self.ticker = nil
    end
    self.ticker = self:ScheduleRepeatingTimer("OnTick", 0.25)
end

function Totems:OnDisable()
    self:UnregisterAllEvents()
    if self.UpdateQuickKeybindMode then
        self:UpdateQuickKeybindMode(false)
    end
    if self.ticker then
        self:CancelTimer(self.ticker)
        self.ticker = nil
    end
    self.slotStates = nil
    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat then
        if self.bar then
            self.bar:Hide()
        end
        if self.flyout then
            self.flyout:Hide()
        end
        self:RestoreBlizzardTotems()
    end
end

function Totems:OnAddonLoaded(event, loadedAddon)
    if loadedAddon == "Blizzard_QuickKeybind" then
        if self.HookQuickKeybindFrame then
            self:HookQuickKeybindFrame()
        end
    end
end

function Totems:BuildLearnedSpellsCache() -- code_smell_audit: suppress arrow-code
    local cache = {
        byName = {},
        byId = {},
    }

    if GetNumSpellTabs and GetSpellTabInfo and (GetSpellBookItemName or GetSpellBookItemInfo) then
        local numTabs = GetNumSpellTabs() or 0
        for tab = 1, numTabs do
            local _, _, offset, numSpells = GetSpellTabInfo(tab)
            if offset and numSpells then
                for i = offset + 1, offset + numSpells do
                    local spellBookType = BOOKTYPE_SPELL or "spell"
                    if GetSpellBookItemInfo then
                        local _, spellId = GetSpellBookItemInfo(i, spellBookType)
                        if spellId then
                            cache.byId[spellId] = true
                        end
                    end
                    if GetSpellBookItemName then
                        local spellName = GetSpellBookItemName(i, spellBookType)
                        if spellName and spellName ~= "" then
                            cache.byName[spellName] = true
                            cache.byName[string.lower(spellName)] = true
                        end
                    end
                end
            end
        end
    end

    return cache
end

function Totems:IsSpellLearned(entry, cache)
    if not entry then return false end

    if self.mockKnownSpells then
        return self.mockKnownSpells[entry.id] == true or (entry.name and self.mockKnownSpells[entry.name] == true)
    end

    if ns and ns.isTestEnvironment then
        return true
    end

    local spellId = entry.id
    if spellId then
        if IsSpellKnownOrOverridesKnown and IsSpellKnownOrOverridesKnown(spellId) then
            return true
        end
        if IsPlayerSpell and IsPlayerSpell(spellId) then
            return true
        end
        if IsSpellKnown and IsSpellKnown(spellId) then
            return true
        end
        if cache and cache.byId and cache.byId[spellId] then
            return true
        end
    end

    if cache and cache.byName then
        local locName = nil
        if spellId then
            if C_Spell and C_Spell.GetSpellInfo then
                local info = C_Spell.GetSpellInfo(spellId)
                if info and info.name then locName = info.name end
            elseif GetSpellInfo then
                locName = GetSpellInfo(spellId)
            end
        end

        if locName then
            if cache.byName[locName] or cache.byName[string.lower(locName)] then
                return true
            end
        end

        if entry.name then
            if cache.byName[entry.name] or cache.byName[string.lower(entry.name)] then
                return true
            end
        end
    end

    return false
end

function Totems:UpdateAvailableSpells()
    local cache = self:BuildLearnedSpellsCache()

    for _, catKey in ipairs(self.categories) do
        self.availableSpells[catKey] = {}
        local spellList = self.spellsDatabase[catKey] or {}
        for _, entry in ipairs(spellList) do
            local isSpellDisabled = self.db.disabledSpells and (self.db.disabledSpells[entry.id] == true or (entry.name and self.db.disabledSpells[entry.name] == true))
            if not isSpellDisabled and self:IsSpellLearned(entry, cache) then
                table.insert(self.availableSpells[catKey], entry)
            end
        end

        local current = self.db.selectedSpells[catKey]
        local exists = false
        if current then
            for _, s in ipairs(self.availableSpells[catKey]) do
                if s.id == current or s.name == current then
                    exists = true
                    break
                end
            end
        end
        if not exists then
            if #self.availableSpells[catKey] > 0 then
                self.db.selectedSpells[catKey] = self.availableSpells[catKey][1].id
            else
                self.db.selectedSpells[catKey] = nil
            end
        end
    end
end

local function FormatTimeSeconds(seconds)
    if not seconds or seconds <= 0 then return "" end
    if seconds >= 3600 then
        local h = math.floor(seconds / 3600)
        local m = math.floor((seconds % 3600) / 60)
        return string.format("%dh", (m > 0 and h + 1) or h)
    elseif seconds >= 60 then
        local m = math.floor(seconds / 60)
        local s = math.floor(seconds % 60)
        return string.format("%d:%02d", m, s)
    elseif seconds >= 10 then
        local mExact = math.floor(seconds)
        return string.format("%d", mExact)
    else
        return string.format("%.1f", seconds)
    end
end

function Totems:CreateTotemBar()
    if self.bar then return end

    local def = ns.Defaults.profile.Totems
    local bar = CreateFrame("Frame", "RoithiTotemBar", UIParent)
    bar:SetSize(250, 40)
    bar:SetPoint(self.db.point or def.point, UIParent, self.db.point or def.point, self.db.x or def.x, self.db.y or def.y)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    self.bar = bar

    for _, catKey in ipairs(self.categories) do
        local btn = CreateFrame("Button", "RoithiTotemButton_" .. catKey, bar, "SecureActionButtonTemplate, BackdropTemplate")
        if btn.RegisterForClicks then
            btn:RegisterForClicks("AnyUp", "AnyDown")
        end
        btn.categoryKey = catKey

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(btn)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        btn.icon = icon

        local cd = CreateFrame("Cooldown", "$parentCooldown", btn, "CooldownFrameTemplate")
        cd:SetAllPoints(btn)
        if cd.SetDrawEdge then
            cd:SetDrawEdge(false)
        end
        if cd.SetHideCountdownNumbers then
            cd:SetHideCountdownNumbers(false)
        end
        if cd.EnableMouse then
            cd:EnableMouse(false)
        end
        cd.noCooldownCount = nil
        cd.noOCC = nil
        btn.cooldown = cd

        local fontName = (self.db and self.db.font) or (RoithiUI and RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General and RoithiUI.db.profile.General.font) or "Roithi Thick"
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)

        local fsCooldown = btn:CreateFontString(nil, "OVERLAY", nil, 7)
        fsCooldown:SetPoint("CENTER", btn, "CENTER", 0, 0)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(fsCooldown, fontName, (self.db.fontSize or 11) + 2, "OUTLINE", false, "Roithi Thick")
        end
        fsCooldown:SetTextColor(1, 0.82, 0, 1)
        fsCooldown:SetJustifyH("CENTER")
        fsCooldown:Hide()
        btn.cooldownText = fsCooldown

        local fsTimer = btn:CreateFontString(nil, "OVERLAY")
        fsTimer:SetPoint("TOP", btn, "BOTTOM", 0, -2)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(fsTimer, fontName, self.db.fontSize or 11, "OUTLINE", false, "Roithi Thick")
        end
        fsTimer:SetTextColor(1, 1, 1, 1)
        fsTimer:SetJustifyH("CENTER")
        btn.timerText = fsTimer

        local fsHotkey = btn:CreateFontString(nil, "OVERLAY")
        fsHotkey:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -2, -2)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(fsHotkey, fontName, 9, "OUTLINE", false, "Roithi Thick")
        end
        fsHotkey:SetJustifyH("RIGHT")
        btn.hotkeyText = fsHotkey

        local fsCount = btn:CreateFontString(nil, "OVERLAY")
        fsCount:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(fsCount, fontName, 10, "OUTLINE", false, "Roithi Thick")
        end
        fsCount:SetJustifyH("RIGHT")
        btn.countText = fsCount

        -- Selection / Active Border
        local border = btn:CreateTexture(nil, "OVERLAY")
        border:SetAllPoints(btn)
        border:SetColorTexture(0, 0, 0, 0)
        btn.border = border

        if btn.SetBackdrop then
            btn:SetBackdrop({
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
            })
            if btn.SetBackdropBorderColor then
                btn:SetBackdropBorderColor(self.db.borderColor.r, self.db.borderColor.g, self.db.borderColor.b, self.db.borderColor.a)
            end
        end

        -- Extender Button
        local ext = CreateFrame("Button", "$parentExtender", btn, "BackdropTemplate")
        ext:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        ext:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
        ext:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)

        local arrow = ext:CreateTexture(nil, "OVERLAY")
        arrow:SetPoint("CENTER", ext, "CENTER", 0, 0)
        arrow:SetSize(10, 8)
        arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up")
        arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
        ext.arrow = arrow

        ext:SetScript("OnEnter", function(s)
            s:SetBackdropColor(0.14, 0.14, 0.14, 0.95)
            s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            if s.arrow and s.arrow.SetVertexColor then
                s.arrow:SetVertexColor(1.0, 0.82, 0.0, 1.0)
            end
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText(L["Change Totem"], 1, 1, 1)
            GameTooltip:AddLine(L["Click to select which totem to place."], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        ext:SetScript("OnLeave", function(s)
            s:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
            s:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
            if s.arrow and s.arrow.SetVertexColor then
                s.arrow:SetVertexColor(0.78, 0.82, 0.87, 1.0)
            end
            GameTooltip:Hide()
        end)
        ext:SetScript("OnClick", function()
            local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
            if inQuickKeybind then return end
            self:ToggleFlyout(btn)
        end)
        btn.extender = ext

        -- Selection Overlay / Highlight
        local selHilight = btn:CreateTexture(nil, "OVERLAY", nil, 6)
        selHilight:SetAllPoints(btn)
        selHilight:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        selHilight:SetBlendMode("ADD")
        selHilight:Hide()
        btn.selectionHighlight = selHilight

        local selBorder = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        selBorder:SetAllPoints(btn)
        if selBorder.EnableMouse then
            selBorder:EnableMouse(false)
        end
        selBorder:SetBackdrop({
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        local sc = self.db.selectionBorderColor or { r = 1.0, g = 0.82, b = 0.0, a = 1.0 }
        selBorder:SetBackdropBorderColor(sc.r, sc.g, sc.b, sc.a)
        selBorder:Hide()
        btn.selectionBorder = selBorder

        -- Quick Keybind integration
        btn.commandName = "CLICK " .. btn:GetName() .. ":LeftButton"
        btn.quickKeybindHighlightAtlas = "UI-HUD-ActionBar-IconFrame-Mouseover"

        local qkHighlight = btn:CreateTexture(nil, "OVERLAY", nil, 7)
        qkHighlight:SetAllPoints(btn)
        if qkHighlight.SetAtlas then
            qkHighlight:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
        else
            qkHighlight:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        end
        qkHighlight:SetBlendMode("ADD")
        qkHighlight:SetAlpha(0.5)
        qkHighlight:Hide()
        btn.QuickKeybindHighlightTexture = qkHighlight

        btn.DoModeChange = function(bSelf, isInQuickbindMode)
            if bSelf.QuickKeybindHighlightTexture then
                bSelf.QuickKeybindHighlightTexture:SetShown(isInQuickbindMode)
                if isInQuickbindMode then
                    bSelf.QuickKeybindHighlightTexture:SetAlpha(0.5)
                end
            end
        end

        btn.QuickKeybindButtonSetTooltip = function(bSelf)
            if not bSelf.commandName then return end
            local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
            if not inQuickKeybind then return end
            local qkTooltip = _G.QuickKeybindTooltip
            if not qkTooltip then return end

            qkTooltip:SetOwner(bSelf, "ANCHOR_RIGHT")
            local bindName = (_G.GetBindingName and _G.GetBindingName(bSelf.commandName)) or bSelf.commandName
            if _G.GameTooltip_AddHighlightLine then
                _G.GameTooltip_AddHighlightLine(qkTooltip, bindName)
            else
                qkTooltip:AddLine(bindName, 1, 1, 1)
            end

            local key1 = (_G.GetBindingKeyForAction and _G.GetBindingKeyForAction(bSelf.commandName))
                or (_G.GetBindingKey and _G.GetBindingKey(bSelf.commandName))
            if key1 and key1 ~= "" then
                if _G.GameTooltip_AddInstructionLine then
                    _G.GameTooltip_AddInstructionLine(qkTooltip, key1)
                    _G.GameTooltip_AddNormalLine(qkTooltip, _G.ESCAPE_TO_UNBIND or "Press ESC to unbind.")
                else
                    qkTooltip:AddLine(key1, 0.1, 1.0, 0.1)
                    qkTooltip:AddLine(_G.ESCAPE_TO_UNBIND or "Press ESC to unbind.", 0.8, 0.8, 0.8)
                end
            else
                if _G.GameTooltip_AddErrorLine then
                    _G.GameTooltip_AddErrorLine(qkTooltip, _G.NOT_BOUND or "Not Bound")
                    _G.GameTooltip_AddNormalLine(qkTooltip, _G.PRESS_KEY_TO_BIND or "Press a key to bind.")
                else
                    qkTooltip:AddLine(_G.NOT_BOUND or "Not Bound", 1.0, 0.2, 0.2)
                    qkTooltip:AddLine(_G.PRESS_KEY_TO_BIND or "Press a key to bind.", 0.8, 0.8, 0.8)
                end
            end
            qkTooltip:Show()
        end

        btn.QuickKeybindButtonOnUpdate = function() end

        if btn.EnableMouseWheel then
            btn:EnableMouseWheel(true)
        end
        if btn.HookScript then
            btn:HookScript("OnEnter", function(s)
                local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
                if inQuickKeybind and _G.QuickKeybindFrame then
                    _G.QuickKeybindFrame:SetSelected(s.commandName, s)
                    s:QuickKeybindButtonSetTooltip()
                    if s.QuickKeybindHighlightTexture then
                        s.QuickKeybindHighlightTexture:SetAlpha(1.0)
                    end
                else
                    self:ShowTotemSlotTooltip(s)
                end
            end)

            btn:HookScript("OnLeave", function(s)
                local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
                if inQuickKeybind and _G.QuickKeybindFrame then
                    _G.QuickKeybindFrame:SetSelected(nil, nil)
                    if s.QuickKeybindHighlightTexture then
                        s.QuickKeybindHighlightTexture:SetAlpha(0.5)
                    end
                    if _G.QuickKeybindTooltip then
                        _G.QuickKeybindTooltip:Hide()
                    end
                else
                    if _G.GameTooltip then
                        _G.GameTooltip:Hide()
                    end
                end
            end)

            btn:HookScript("OnMouseWheel", function(_, delta)
                local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
                if inQuickKeybind and _G.QuickKeybindFrame then
                    _G.QuickKeybindFrame:OnMouseWheel(delta)
                end
            end)

            btn:HookScript("OnClick", function(_, mouseBtn, down)
                if down then return end
                local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
                if inQuickKeybind and _G.QuickKeybindFrame and mouseBtn ~= "LeftButton" and mouseBtn ~= "RightButton" then
                    _G.QuickKeybindFrame:OnKeyDown(mouseBtn)
                    return
                end
                if mouseBtn == "RightButton" then
                    local info = self.categoryInfo[catKey]
                    if info and info.blizzSlot then
                        local state = self.slotStates and self.slotStates[catKey]
                        local slotToDestroy = (state and state.activeSlot) or info.blizzSlot
                        if slotToDestroy and slotToDestroy > 0 then
                            local cannotDismiss = _G.GetTotemCannotDismiss and _G.GetTotemCannotDismiss(slotToDestroy)
                            if ns and ns.isTestEnvironment and not cannotDismiss and DestroyTotem then
                                ns.Utils.SafeCall(DestroyTotem, slotToDestroy)
                            end
                        end
                    end
                end
            end)

            -- Flyout Selector on Right Click (for non-totem slots like shield/weapon) and Selection on Left Click
            btn:HookScript("OnMouseDown", function(buttonSelf, mouseBtn)
                local inQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
                if inQuickKeybind then return end
                if mouseBtn == "RightButton" then
                    local info = self.categoryInfo[catKey]
                    if not (info and info.blizzSlot) then
                        if not InCombatLockdown() then
                            self:ToggleFlyout(buttonSelf)
                        end
                    end
                elseif mouseBtn == "LeftButton" then
                    if not InCombatLockdown() then
                        self.isKeyboardHighlight = false
                        self.db.selectedCategory = catKey
                        self:UpdateAllSlotBorders()
                        if self.UpdateCurrentActionButton then
                            self:UpdateCurrentActionButton()
                        end
                        if self.UpdateHotkeys then
                            self:UpdateHotkeys()
                        end
                    end
                end
            end)
        end

        local isQuickKeybind = _G.KeybindFrames_InQuickKeybindMode and _G.KeybindFrames_InQuickKeybindMode()
        btn:DoModeChange(isQuickKeybind)

        self.buttons[catKey] = btn
    end

    self:CreateFlyoutMenu()
    self:UpdateAllButtonAttributes()
end

function Totems:UpdateExtenderArrow(btn, isOpen)
    if not btn or not btn.extender or not btn.extender.arrow then return end
    local isHorizontal = (self.db.orientation or "HORIZONTAL") == "HORIZONTAL"
    if isHorizontal then
        if isOpen then
            if btn.extender.arrow.SetTexture then
                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
            elseif btn.extender.arrow.SetText then
                btn.extender.arrow:SetText("v")
            end
        else
            if btn.extender.arrow.SetTexture then
                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up")
                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
            elseif btn.extender.arrow.SetText then
                btn.extender.arrow:SetText("^")
            end
        end
    else
        if isOpen then
            if btn.extender.arrow.SetTexture then
                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up")
                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
            elseif btn.extender.arrow.SetText then
                btn.extender.arrow:SetText("<")
            end
        else
            if btn.extender.arrow.SetTexture then
                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
            elseif btn.extender.arrow.SetText then
                btn.extender.arrow:SetText(">")
            end
        end
    end
end

function Totems:CreateFlyoutMenu()
    if self.flyout then return end
    local flyout = CreateFrame("Frame", "RoithiTotemFlyout", UIParent, "BackdropTemplate")
    flyout:SetFrameStrata("DIALOG")
    flyout:SetClampedToScreen(true)
    flyout:Hide()
    flyout:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    flyout:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    flyout:SetBackdropBorderColor(0.2, 0.2, 0.2, 1.0)

    if flyout.SetScript then
        flyout:SetScript("OnHide", function()
            for _, b in pairs(self.buttons) do
                self:UpdateExtenderArrow(b, false)
            end
        end)
    end

    flyout.spellButtons = {}
    self.flyout = flyout
end

function Totems:CloseFlyout()
    if self.flyout and self.flyout:IsShown() then
        self.flyout:Hide()
        if self.flyout.currentAnchor then
            self:UpdateExtenderArrow(self.flyout.currentAnchor, false)
        end
    end
end

function Totems:ShowTotemSlotTooltip(btn)
    if not btn or not btn.categoryKey then return end
    local catKey = btn.categoryKey
    local spellId = self.db and self.db.selectedSpells and self.db.selectedSpells[catKey]
    if not spellId then
        local spells = self.availableSpells and self.availableSpells[catKey]
        if spells and spells[1] then
            spellId = spells[1].id
        end
    end

    if _G.GameTooltip and _G.GameTooltip.SetOwner then
        _G.GameTooltip:SetOwner(btn, "ANCHOR_TOP")
        if spellId and _G.GameTooltip.SetSpellByID then
            _G.GameTooltip:SetSpellByID(spellId)
        elseif spellId and _G.GameTooltip.SetText then
            local spellName = nil
            if _G.C_Spell and _G.C_Spell.GetSpellInfo then
                local info = _G.C_Spell.GetSpellInfo(spellId)
                if info and info.name then spellName = info.name end
            elseif _G.GetSpellInfo then
                spellName = _G.GetSpellInfo(spellId)
            end
            if spellName then
                _G.GameTooltip:SetText(spellName, 1, 1, 1)
            end
        else
            local catInfo = self.categoryInfo and self.categoryInfo[catKey]
            local title = catInfo and catInfo.name or catKey
            _G.GameTooltip:SetText(title, 1, 1, 1)
            _G.GameTooltip:AddLine(L["Right-click to select spell, left-click to cast."], 0.8, 0.8, 0.8, true)
        end
        _G.GameTooltip:Show()
    end
end

function Totems:ToggleFlyout(anchorButton)
    if not self.flyout then return end
    if self.flyout:IsShown() and self.flyout.currentAnchor == anchorButton then
        self.flyout:Hide()
        self:UpdateExtenderArrow(anchorButton, false)
        return
    end

    local catKey = anchorButton.categoryKey
    local spells = self.availableSpells[catKey] or {}
    if #spells == 0 then
        self.flyout:Hide()
        self:UpdateExtenderArrow(anchorButton, false)
        return
    end

    for _, b in pairs(self.buttons) do
        self:UpdateExtenderArrow(b, false)
    end

    self.flyout.currentAnchor = anchorButton
    self.flyout:ClearAllPoints()

    local isHorizontal = (self.db.orientation or "HORIZONTAL") == "HORIZONTAL"
    if isHorizontal then
        self.flyout:SetPoint("BOTTOM", anchorButton, "TOP", 0, 14)
    else
        self.flyout:SetPoint("LEFT", anchorButton, "RIGHT", 14, 0)
    end

    local btnSize = self.db.buttonSize or 36
    local count = #spells
    self.flyout:SetSize(btnSize + 8, (btnSize + 4) * count + 4)

    for i, spellEntry in ipairs(spells) do
        local fBtn = self.flyout.spellButtons[i]
        if not fBtn then
            fBtn = CreateFrame("Button", nil, self.flyout, "BackdropTemplate")
            fBtn:SetBackdrop({
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
            })
            local icon = fBtn:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(fBtn)
            icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            fBtn.icon = icon
            self.flyout.spellButtons[i] = fBtn
        end

        fBtn:SetSize(btnSize, btnSize)
        fBtn:SetPoint("BOTTOM", self.flyout, "BOTTOM", 0, 4 + (i - 1) * (btnSize + 4))

        local texture = nil
        if C_Spell and C_Spell.GetSpellTexture then
            texture = C_Spell.GetSpellTexture(spellEntry.id)
        elseif GetSpellTexture then
            texture = GetSpellTexture(spellEntry.id) or (spellEntry.name and GetSpellTexture(spellEntry.name))
        end
        fBtn.icon:SetTexture(texture or self.categoryInfo[catKey].icon)

        local isCurrent = (self.db.selectedSpells[catKey] == spellEntry.id or self.db.selectedSpells[catKey] == spellEntry.name)
        if isCurrent then
            fBtn:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        else
            fBtn:SetBackdropBorderColor(0.2, 0.2, 0.2, 1.0)
        end

        fBtn:SetScript("OnEnter", function(s)
            if not isCurrent then
                s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            end
            if GameTooltip and GameTooltip.SetOwner then
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if spellEntry.id and GameTooltip.SetSpellByID then
                    GameTooltip:SetSpellByID(spellEntry.id)
                elseif spellEntry.name and GameTooltip.SetText then
                    GameTooltip:SetText(spellEntry.name, 1, 1, 1)
                end
                GameTooltip:Show()
            end
        end)
        fBtn:SetScript("OnLeave", function(s)
            if isCurrent then
                s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            else
                s:SetBackdropBorderColor(0.2, 0.2, 0.2, 1.0)
            end
            if GameTooltip and GameTooltip.Hide then
                GameTooltip:Hide()
            end
        end)

        fBtn:SetScript("OnClick", function()
            if InCombatLockdown() then
                if UIErrorsFrame and UIErrorsFrame.AddMessage then
                    UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "Cannot change totem during combat.", 1.0, 0.1, 0.1, 1.0)
                end
                return
            end
            self:SelectSpell(catKey, spellEntry.id)
            self.flyout:Hide()
        end)
        fBtn:Show()
    end

    -- Deselect / None Button
    local deselectIndex = count + 1
    local deselectBtn = self.flyout.spellButtons[deselectIndex]
    if not deselectBtn then
        deselectBtn = CreateFrame("Button", nil, self.flyout, "BackdropTemplate")
        deselectBtn:SetBackdrop({
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        local icon = deselectBtn:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(deselectBtn)
        deselectBtn.icon = icon
        self.flyout.spellButtons[deselectIndex] = deselectBtn
    end
    deselectBtn:SetSize(btnSize, btnSize)
    deselectBtn:SetPoint("BOTTOM", self.flyout, "BOTTOM", 0, 4 + (deselectIndex - 1) * (btnSize + 4))
    deselectBtn.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    local isNone = (self.db.selectedSpells[catKey] == nil)
    if isNone then
        deselectBtn:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
    else
        deselectBtn:SetBackdropBorderColor(0.80, 0.20, 0.20, 1.0)
    end
    deselectBtn:SetScript("OnEnter", function(s)
        if not isNone then
            s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        end
        if GameTooltip and GameTooltip.SetOwner then
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["Deselect Totem"], 1, 1, 1)
            GameTooltip:AddLine(L["Clear the active totem for this slot."], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end
    end)
    deselectBtn:SetScript("OnLeave", function(s)
        if isNone then
            s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        else
            s:SetBackdropBorderColor(0.80, 0.20, 0.20, 1.0)
        end
        if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
    end)
    deselectBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            if UIErrorsFrame and UIErrorsFrame.AddMessage then
                UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "Cannot change totem during combat.", 1.0, 0.1, 0.1, 1.0)
            end
            return
        end
        self:SelectSpell(catKey, nil)
        self.flyout:Hide()
    end)
    deselectBtn:Show()

    for i = count + 2, #self.flyout.spellButtons do
        self.flyout.spellButtons[i]:Hide()
    end

    self.flyout:Show()
    self:UpdateExtenderArrow(anchorButton, true)
end

function Totems:SelectSpell(catKey, spellId)
    self.db.selectedSpells[catKey] = spellId
    self.db.selectedCategory = catKey
    self:UpdateButtonAttributes(catKey)
    self:UpdateTotemDisplay(catKey)
    self:UpdateAllSlotBorders()
    if self.UpdateCurrentActionButton then
        self:UpdateCurrentActionButton()
    end
end

function Totems:UpdateAllButtonAttributes()
    for _, catKey in ipairs(self.categories) do
        self:UpdateButtonAttributes(catKey)
    end
end

function Totems:UpdateButtonAttributes(catKey)
    local btn = self.buttons[catKey]
    if not btn then return end

    local spellId = self.db.selectedSpells[catKey]
    local spellName = nil
    local spellTexture = nil

    if spellId then
        if C_Spell and C_Spell.GetSpellInfo then
            local spellInfo = C_Spell.GetSpellInfo(spellId)
            if spellInfo then
                spellName = spellInfo.name
                spellTexture = spellInfo.iconID
            end
        elseif GetSpellInfo then
            local name, _, icon = GetSpellInfo(spellId)
            spellName = name
            spellTexture = icon
        end
    end

    local info = self.categoryInfo[catKey]
    if spellTexture then
        btn.icon:SetTexture(spellTexture)
        btn.icon:SetVertexColor(1, 1, 1, 1)
    else
        local emptyIcon = nil
        if info and info.emptyItemId and _G.GetItemIcon then
            emptyIcon = _G.GetItemIcon(info.emptyItemId)
        end
        if not emptyIcon and info then
            emptyIcon = info.emptyIcon or info.icon
        end
        btn.icon:SetTexture(emptyIcon or 136097)
        local c = (info and info.emptyColor) or { r = 0.8, g = 0.8, b = 0.8, a = 0.8 }
        btn.icon:SetVertexColor(c.r, c.g, c.b, c.a)
    end

    if not InCombatLockdown() then
        if spellName or spellId then
            btn:SetAttribute("type", "spell")
            btn:SetAttribute("spell", spellName or spellId)
        else
            btn:SetAttribute("type", nil)
            btn:SetAttribute("spell", nil)
        end

        -- Configure unsummon / destroy on right click
        if info and info.blizzSlot then
            local activeSlot = (self.slotStates and self.slotStates[catKey] and self.slotStates[catKey].activeSlot) or info.blizzSlot
            btn:SetAttribute("type2", "destroytotem")
            btn:SetAttribute("*type2", "destroytotem")
            btn:SetAttribute("totem-slot", activeSlot)
            btn:SetAttribute("totem-slot2", activeSlot)
            btn:SetAttribute("*totem-slot*", activeSlot)
            btn:SetAttribute("*totem-slot2", activeSlot)
        end
    else
        self.queuedAttributes = true
    end
end

function Totems:UpdateBarLayout()
    if InCombatLockdown and InCombatLockdown() then
        self.queuedLayout = true
        return
    end
    if not self.bar then return end

    local size = self.db.buttonSize or 36
    local spacing = self.db.spacing or 4
    local isHorizontal = (self.db.orientation or "HORIZONTAL") == "HORIZONTAL"

    local visibleCategories = {}
    for _, catKey in ipairs(self.categories) do
        local optKey = "show" .. catKey:gsub("^%l", string.upper)
        local enabledByOpt = (self.db[optKey] ~= false)
        local hasKnownSpells = self.availableSpells[catKey] and (#self.availableSpells[catKey] > 0)
        if enabledByOpt and hasKnownSpells then
            table.insert(visibleCategories, catKey)
        end
    end

    local numVisible = #visibleCategories
    if numVisible == 0 then
        for _, btn in pairs(self.buttons) do
            btn:Hide()
            if btn.extender then
                btn.extender:Hide()
            end
        end
        self.bar:Hide()
        return
    end

    if isHorizontal then
        self.bar:SetSize(numVisible * size + (numVisible - 1) * spacing, size)
    else
        self.bar:SetSize(size, numVisible * size + (numVisible - 1) * spacing)
    end

    for _, catKey in ipairs(self.categories) do
        local btn = self.buttons[catKey]
        if btn then
            local isVisible = false
            for idx, vKey in ipairs(visibleCategories) do
                if vKey == catKey then
                    isVisible = true
                    btn:SetSize(size, size)
                    btn:ClearAllPoints()
                    if isHorizontal then
                        btn:SetPoint("LEFT", self.bar, "LEFT", (idx - 1) * (size + spacing), 0)
                    else
                        btn:SetPoint("TOP", self.bar, "TOP", 0, -((idx - 1) * (size + spacing)))
                    end
                    break
                end
            end

            if isVisible then
                btn:Show()
                local fontName = (self.db and self.db.font) or (RoithiUI and RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General and RoithiUI.db.profile.General.font) or "Roithi Thick"
                local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
                if utils and utils.ApplyTypography then
                    if btn.timerText then
                        utils.ApplyTypography(btn.timerText, fontName, self.db.fontSize or 11, "OUTLINE", false, "Roithi Thick")
                    end
                    if btn.cooldownText then
                        utils.ApplyTypography(btn.cooldownText, fontName, self.db.fontSize or 11, "OUTLINE", false, "Roithi Thick")
                    end
                    if btn.hotkeyText then
                        utils.ApplyTypography(btn.hotkeyText, fontName, self.db.fontSize or 11, "OUTLINE", false, "Roithi Thick")
                    end
                    if btn.countText then
                        utils.ApplyTypography(btn.countText, fontName, self.db.fontSize or 11, "OUTLINE", false, "Roithi Thick")
                    end
                end
                if btn.extender then
                    btn.extender:ClearAllPoints()
                    if isHorizontal then
                        btn.extender:SetPoint("BOTTOM", btn, "TOP", 0, 1)
                        btn.extender:SetSize(size, 10)
                        if btn.extender.arrow then
                            if btn.extender.arrow.SetTexture then
                                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up")
                                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
                            elseif btn.extender.arrow.SetText then
                                btn.extender.arrow:SetText("^")
                            end
                        end
                    else
                        btn.extender:SetPoint("LEFT", btn, "RIGHT", 1, 0)
                        btn.extender:SetSize(10, size)
                        if btn.extender.arrow then
                            if btn.extender.arrow.SetTexture then
                                btn.extender.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
                                btn.extender.arrow:SetTexCoord(0.25, 0.75, 0.25, 0.75)
                            elseif btn.extender.arrow.SetText then
                                btn.extender.arrow:SetText(">")
                            end
                        end
                    end
                    btn.extender:Show()
                end
            else
                btn:Hide()
                if btn.extender then
                    btn.extender:Hide()
                end
            end
        end
    end

    self:UpdateAllSlotBorders()
    self.bar:Show()
end

function Totems:UpdateSpellCooldown(catKey)
    local btn = self.buttons[catKey]
    if not btn or not btn.cooldown then return end

    if not self.db.showCooldown then
        btn.cooldownEnd = nil
        if btn.cooldownText then btn.cooldownText:Hide() end
        CooldownFrame_Set(btn.cooldown, 0, 0, false)
        if btn.cooldown.Clear then btn.cooldown:Clear() end
        return
    end

    local spellId = self.db.selectedSpells and self.db.selectedSpells[catKey]
    local start, duration, enabled = 0, 0, false

    if spellId then
        if C_Spell and C_Spell.GetSpellCooldown then
            local cdInfo = C_Spell.GetSpellCooldown(spellId)
            if cdInfo then
                start = cdInfo.startTime or 0
                duration = cdInfo.duration or 0
                enabled = cdInfo.isEnabled
            end
        elseif _G.GetSpellCooldown then
            start, duration, enabled = _G.GetSpellCooldown(spellId)
        end
    end

    if btn.cooldown.SetHideCountdownNumbers then
        btn.cooldown:SetHideCountdownNumbers(false)
    end
    btn.cooldown.noCooldownCount = nil

    local isSecret
    if _G.issecretvalue and (_G.issecretvalue(duration) or _G.issecretvalue(start)) then
        isSecret = true
    elseif type(duration) == "userdata" or type(start) == "userdata" then
        isSecret = true
    elseif type(duration) == "number" then
        isSecret = false
    else
        isSecret = true
    end

    if isSecret then
        btn.cooldownEnd = nil
        if btn.cooldownText then btn.cooldownText:Hide() end
        if enabled and btn.cooldown.SetCooldown then
            ns.Utils.SafeCall(btn.cooldown.SetCooldown, btn.cooldown, start, duration)
        elseif btn.cooldown.Clear then
            btn.cooldown:Clear()
        end
    elseif start and duration and duration > 1.5 then
        btn.cooldownEnd = start + duration
        CooldownFrame_Set(btn.cooldown, start, duration, enabled)
    elseif start and duration and duration > 0 then
        btn.cooldownEnd = nil
        if btn.cooldownText then btn.cooldownText:Hide() end
        CooldownFrame_Set(btn.cooldown, start, duration, enabled)
    else
        btn.cooldownEnd = nil
        if btn.cooldownText then btn.cooldownText:Hide() end
        CooldownFrame_Set(btn.cooldown, 0, 0, false)
        if btn.cooldown.Clear then btn.cooldown:Clear() end
    end
end

function Totems:UpdateAllSpellCooldowns()
    for _, catKey in ipairs(self.categories) do
        self:UpdateSpellCooldown(catKey)
    end
end

function Totems:UpdateTotemSlots() -- code_smell_audit: suppress arrow-code
    if not self.slotStates then return end
    local now = GetTime()
    local detectedSlots = {}

    for slot = 1, 4 do
        if GetTotemInfo then
            local haveTotem, name, startTime, duration = GetTotemInfo(slot)
            local isHaveTotemSecret = (issecretvalue and issecretvalue(haveTotem)) or (canaccessvalue and not canaccessvalue(haveTotem))
            local isDurationSecret = (issecretvalue and issecretvalue(duration)) or (canaccessvalue and not canaccessvalue(duration))
            local isStartSecret = (issecretvalue and issecretvalue(startTime)) or (canaccessvalue and not canaccessvalue(startTime))
            if (haveTotem == true or isHaveTotemSecret) and duration and not isDurationSecret and duration > 0 then
                local expTime = not isStartSecret and (startTime + duration) or 0
                local catKey = nil
                local isNameSecret = (ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(name)) or (issecretvalue and issecretvalue(name))
                if name and not isNameSecret and type(name) == "string" and self.spellToCategory then
                    catKey = self.spellToCategory[string.lower(name)]
                end
                if not catKey then
                    for k, info in pairs(self.categoryInfo) do
                        if info.blizzSlot == slot then
                            catKey = k
                            break
                        end
                    end
                end
                if catKey then
                    detectedSlots[catKey] = {
                        slot = slot,
                        startTime = startTime,
                        duration = duration,
                        expTime = expTime,
                        isActive = (expTime > now),
                    }
                end
            end
        end
    end

    for _, catKey in ipairs(self.categories) do
        local info = self.categoryInfo[catKey]
        local state = self.slotStates[catKey]
        if info and info.blizzSlot and state then
            local detected = detectedSlots[catKey]

            if detected then
                state.isActive = detected.isActive
                state.expirationTime = detected.expTime
                state.activeSlot = detected.slot
            else
                local haveTotem, _, startTime, duration = false, nil, 0, 0
                if GetTotemInfo then
                    haveTotem, _, startTime, duration = GetTotemInfo(info.blizzSlot)
                end

                local isActive = false
                local expTime = 0
                local isHaveSecret = (issecretvalue and issecretvalue(haveTotem)) or (canaccessvalue and not canaccessvalue(haveTotem))
                local isDurSecret = (issecretvalue and issecretvalue(duration)) or (canaccessvalue and not canaccessvalue(duration))
                local isStSecret = (issecretvalue and issecretvalue(startTime)) or (canaccessvalue and not canaccessvalue(startTime))
                if not isHaveSecret and not isDurSecret and not isStSecret and type(duration) == "number" and type(startTime) == "number" then
                    if haveTotem and duration > 0 and (startTime + duration) > now then
                        isActive = true
                        expTime = startTime + duration
                    end
                elseif haveTotem then
                    isActive = true
                    expTime = 0
                end

                state.isActive = isActive
                state.expirationTime = expTime
                state.activeSlot = (isActive and info.blizzSlot) or nil
            end

            self:UpdateSlotBorder(catKey)
            if not InCombatLockdown() then
                self:UpdateButtonAttributes(catKey)
            end
        end
    end
    self:UpdateAllSpellCooldowns()
end

function Totems:UpdateShieldSlot()
    local state = self.slotStates and self.slotStates.shield
    if not state then return end
    local btn = self.buttons and self.buttons.shield
    local isActive = false
    local expiration = 0
    local count = 0

    -- 1. Modern WoW / Midnight 12.0/12.1 safe query (AllowedWhenTainted)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        for spellId in pairs(SHIELD_SPELLS) do
            local ok, aura = ns.Utils.SafeCall(C_UnitAuras.GetPlayerAuraBySpellID, spellId)
            if ok and aura then
                isActive = true
                count = (aura.applications and not IsSecret(aura.applications)) and aura.applications or ((aura.charges and not IsSecret(aura.charges)) and aura.charges or 0)
                expiration = (aura.expirationTime and not IsSecret(aura.expirationTime)) and aura.expirationTime or 0
                break
            end
        end
    end

    -- 2. Legacy Classic Era fallback (OOC-only: UnitAura->GetAuraDataByIndex is secret-restricted when tainted)
    if not isActive and UnitAura and not InCombatLockdown() then
        for i = 1, 40 do
            local ok, name, _, buffCount, _, _, expirationTime, _, _, _, spellId = ns.Utils.SafeCall(UnitAura, "player", i, "HELPFUL")
            if not ok or not name then break end
            if (spellId and SHIELD_SPELLS[spellId]) or (name and (name:find("Shield") or name:find("Schild") or name:find("Bouclier") or name:find("Escudo"))) then
                isActive = true
                count = buffCount or 0
                expiration = expirationTime or 0
                break
            end
        end
    end

    state.isActive = isActive
    state.expirationTime = expiration
    state.count = count

    if btn then
        local isSecretCount = (issecretvalue and issecretvalue(count)) or (canaccessvalue and not canaccessvalue(count))
        if count and not isSecretCount and count > 1 then
            btn.countText:SetText(tostring(count))
        elseif isSecretCount then
            btn.countText:SetText(count)
        else
            btn.countText:SetText("")
        end
    end
    self:UpdateSlotBorder("shield")
end


function Totems:UpdateWeaponSlot()
    local state = self.slotStates and self.slotStates.weapon
    local btn = self.buttons and self.buttons.weapon
    if not state or not btn then return end

    local now = GetTime()
    local hasEnchant = false
    local remainingMs = 0
    local charges = 0

    if _G.C_PaperDollInfo and _G.C_PaperDollInfo.GetTemporaryEnchantmentInfo then
        local mainInfo = _G.C_PaperDollInfo.GetTemporaryEnchantmentInfo(_G.INVSLOT_MAINHAND or 16)
        local offInfo = _G.C_PaperDollInfo.GetTemporaryEnchantmentInfo(_G.INVSLOT_OFFHAND or 17)
        if mainInfo and mainInfo.remainingTimeMs and mainInfo.remainingTimeMs > 0 then
            hasEnchant = true
            remainingMs = mainInfo.remainingTimeMs
            charges = mainInfo.chargesRemaining or 0
        elseif offInfo and offInfo.remainingTimeMs and offInfo.remainingTimeMs > 0 then
            hasEnchant = true
            remainingMs = offInfo.remainingTimeMs
            charges = offInfo.chargesRemaining or 0
        end
    elseif _G.GetWeaponEnchantInfo then
        local hasMh, mhExp, mhCharges, _, hasOh, ohExp, ohCharges = _G.GetWeaponEnchantInfo()
        if hasMh and mhExp and mhExp > 0 then
            hasEnchant = true
            remainingMs = mhExp
            charges = mhCharges or 0
        elseif hasOh and ohExp and ohExp > 0 then
            hasEnchant = true
            remainingMs = ohExp
            charges = ohCharges or 0
        end
    end

    if hasEnchant and remainingMs > 0 then
        state.isActive = true
        state.expirationTime = now + (remainingMs / 1000)
        state.count = charges or 0
        if btn.countText then
            if charges and charges > 0 then
                btn.countText:SetText(tostring(charges))
            else
                btn.countText:SetText("")
            end
        end
    else
        state.isActive = false
        state.expirationTime = 0
        state.count = 0
        if btn.countText then btn.countText:SetText("") end
        if btn.timerText then
            btn.timerText:SetText("")
            btn.timerText:Hide()
        end
    end

    self:UpdateSlotBorder("weapon")
end

function Totems:UpdateSlotBorder(catKey)
    local btn = self.buttons[catKey]
    if not btn then return end

    local state = self.slotStates and self.slotStates[catKey]
    local isSelected = (self.db.selectedCategory == catKey) and (self.isKeyboardHighlight == true)

    if isSelected then
        if btn.selectionHighlight then btn.selectionHighlight:Show() end
        if btn.selectionBorder then
            local sc = self.db.selectionBorderColor or { r = 1.0, g = 0.82, b = 0.0, a = 1.0 }
            btn.selectionBorder:SetBackdropBorderColor(sc.r, sc.g, sc.b, sc.a)
            btn.selectionBorder:Show()
        end
        btn:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
    elseif state and state.isActive then
        if btn.selectionHighlight then btn.selectionHighlight:Hide() end
        if btn.selectionBorder then
            local c = self.db.activeBorderColor or { r = 0.20, g = 0.90, b = 0.60, a = 1.0 }
            btn.selectionBorder:SetBackdropBorderColor(c.r, c.g, c.b, c.a)
            btn.selectionBorder:Show()
        end
        local c = self.db.activeBorderColor or { r = 0.20, g = 0.90, b = 0.60, a = 1.0 }
        btn:SetBackdropBorderColor(c.r, c.g, c.b, c.a)
    else
        if btn.selectionHighlight then btn.selectionHighlight:Hide() end
        if btn.selectionBorder then btn.selectionBorder:Hide() end
        local c = self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
        btn:SetBackdropBorderColor(c.r, c.g, c.b, c.a)
    end
end

function Totems:UpdateAllSlotBorders()
    for _, catKey in ipairs(self.categories) do
        self:UpdateSlotBorder(catKey)
    end
end

function Totems:UpdateTotemDisplay(catKey)
    local info = self.categoryInfo[catKey]
    if info and info.blizzSlot then
        self:UpdateTotemSlots()
    elseif catKey == "shield" then
        self:UpdateShieldSlot()
    elseif catKey == "weapon" then
        self:UpdateWeaponSlot()
    end
    self:OnTick()
end

local function UpdateButtonTick(self, catKey, btn, state, now)
    if not btn or not btn:IsShown() then return end

    if btn.cooldownText then
        local isCdActive = false
        if btn.cooldownEnd and not IsSecret(btn.cooldownEnd) then
            isCdActive = (btn.cooldownEnd > now)
        end
        if isCdActive and self.db.showCooldown ~= false then
            btn.cooldownText:SetText(FormatTimeSeconds(btn.cooldownEnd - now))
            btn.cooldownText:Show()
        else
            btn.cooldownText:SetText("")
            btn.cooldownText:Hide()
        end
    end

    if not state then return end

    local isExpActive = false
    local isTimedOut = false
    if state.isActive and state.expirationTime and not IsSecret(state.expirationTime) then
        if state.expirationTime > now then
            isExpActive = true
        elseif state.expirationTime > 0 then
            isTimedOut = true
        end
    end

    if isExpActive then
        if self.db.showDuration ~= false then
            btn.timerText:SetText(FormatTimeSeconds(state.expirationTime - now))
            btn.timerText:Show()
        else
            btn.timerText:SetText("")
            btn.timerText:Hide()
        end
    else
        btn.timerText:SetText("")
        btn.timerText:Hide()
        if isTimedOut then
            -- Timed out: refresh this slot
            state.isActive = false
            state.expirationTime = 0
            local info = self.categoryInfo[catKey]
            if info and info.blizzSlot then
                self:UpdateTotemSlots()
            elseif catKey == "shield" then
                self:UpdateShieldSlot()
            elseif catKey == "weapon" then
                self:UpdateWeaponSlot()
            end
        end
    end
end

function Totems:OnTick()
    local now = GetTime()
    if not self.lastSlotSync or (now - self.lastSlotSync >= 1.0) then
        self.lastSlotSync = now
        self:UpdateWeaponSlot()
        self:UpdateShieldSlot()
    end
    for _, catKey in ipairs(self.categories) do
        local btn = self.buttons[catKey]
        local state = self.slotStates and self.slotStates[catKey]
        UpdateButtonTick(self, catKey, btn, state, now)
    end
end

function Totems:OnTotemUpdate()
    self:UpdateTotemSlots()
    self:OnTick()
end

function Totems:OnSpellsChanged()
    self:UpdateAvailableSpells()
    self:UpdateAllButtonAttributes()
    self:UpdateBarLayout()
end

function Totems:OnUnitAura(_, unit)
    if unit == "player" then
        self:UpdateShieldSlot()
        self:UpdateWeaponSlot()
        self:OnTick()
    end
end

function Totems:OnWeaponEnchantChanged()
    self:UpdateWeaponSlot()
    self:OnTick()
end

function Totems:OnInventoryChanged()
    self:UpdateWeaponSlot()
    self:OnTick()
end

function Totems:OnUpdateBindings()
    if self.UpdateHotkeys then
        self:UpdateHotkeys()
    end
end

function Totems:OnEnteringWorld()
    self:HideBlizzardTotems()
    self:UpdateAvailableSpells()
    self:UpdateAllButtonAttributes()
    self:UpdateBarLayout()
    self:UpdateTotemSlots()
    self:UpdateShieldSlot()
    self:UpdateWeaponSlot()
    self:OnUpdateBindings()
    self:OnTick()
end

function Totems:SetupLEM()
    if InCombatLockdown and InCombatLockdown() then return end
    if self.lemRegistered then return end
    local LEM = LibStub and LibStub("LibEditMode-Roithi", true)
    if not LEM or not self.bar then return end
    self.lemRegistered = true

    local def = ns.Defaults.profile.Totems
    local defaultPos = {
        point = def.point,
        x = def.x,
        y = def.y,
    }
    LEM:AddFrame(self.bar, function(f, _, newPoint, newX, newY)
        self.db.point = newPoint
        self.db.x = newX
        self.db.y = newY
        if InCombatLockdown and InCombatLockdown() then return end
        if f and f.ClearAllPoints and f.SetPoint then
            f:ClearAllPoints()
            f:SetPoint(newPoint, UIParent, newPoint, newX, newY)
        end
    end, defaultPos, L["Totem Bar"])

    if LEM.AddFrameSettings then
        local sliderType = (LEM.SettingType and LEM.SettingType.Slider) or 2
        local dropdownType = (LEM.SettingType and LEM.SettingType.Dropdown) or 4
        local settings = {
            {
                name = L["X Position"] or "X Position",
                kind = sliderType,
                minValue = -2500,
                maxValue = 2500,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.x or -320 end,
                set = function(_, val)
                    self.db.x = val
                    local p = self.db.point or "BOTTOM"
                    if not (InCombatLockdown and InCombatLockdown()) then
                        self.bar:ClearAllPoints()
                        self.bar:SetPoint(p, UIParent, p, val, self.db.y or 190)
                    end
                end,
            },
            {
                name = L["Y Position"] or "Y Position",
                kind = sliderType,
                minValue = -1500,
                maxValue = 1500,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.y or 190 end,
                set = function(_, val)
                    self.db.y = val
                    local p = self.db.point or "BOTTOM"
                    if not (InCombatLockdown and InCombatLockdown()) then
                        self.bar:ClearAllPoints()
                        self.bar:SetPoint(p, UIParent, p, self.db.x or -320, val)
                    end
                end,
            },
            {
                name = L["Button Size"] or "Button Size",
                kind = sliderType,
                minValue = 20,
                maxValue = 60,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.buttonSize or 36 end,
                set = function(_, val)
                    self.db.buttonSize = val
                    self:UpdateBarLayout()
                end,
            },
            {
                name = L["Button Spacing"] or "Button Spacing",
                kind = sliderType,
                minValue = 0,
                maxValue = 20,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.spacing or 4 end,
                set = function(_, val)
                    self.db.spacing = val
                    self:UpdateBarLayout()
                end,
            },
            {
                name = L["Orientation"] or "Orientation",
                kind = dropdownType,
                values = {
                    { text = L["Horizontal"] or "Horizontal", value = "HORIZONTAL" },
                    { text = L["Vertical"] or "Vertical", value = "VERTICAL" },
                },
                get = function() return self.db.orientation or "HORIZONTAL" end,
                set = function(_, val)
                    self.db.orientation = val
                    self:UpdateBarLayout()
                end,
            },
        }
        LEM:AddFrameSettings(self.bar, settings)
    end

    if LEM.AddFrameSettingsButtons then
        LEM:AddFrameSettingsButtons(self.bar, {
            {
                text = L["Open Full Settings"] or "Open Full Settings",
                click = function()
                    if RoithiUI and RoithiUI.OpenSettings then
                        RoithiUI:OpenSettings("totems")
                    elseif LibStub("AceConfigDialog-3.0") then
                        LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "actionbars_group", "totems")
                        LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
                    end
                end,
            },
        })
    end
end

function Totems:RefreshProfile()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Totems or self.defaultSettings
    if InCombatLockdown and InCombatLockdown() then
        self.pendingProfileRefresh = true
        return
    end
    if not self:ShouldRun() then
        self:OnDisable()
        return
    end
    if not self.ticker or not self.slotStates or not self.bar then
        self:OnEnable()
    end
    if self.bar and self.bar.ClearAllPoints and self.bar.SetPoint then
        local def = self.defaultSettings or (ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Totems) or { point = "BOTTOM", x = 0, y = 265 }
        local pt = self.db.point or def.point
        self.bar:ClearAllPoints()
        self.bar:SetPoint(pt, UIParent, pt, self.db.x or def.x, self.db.y or def.y)
    end
    self:UpdateAvailableSpells()
    self:UpdateAllButtonAttributes()
    if self.UpdateHotkeys then
        self:UpdateHotkeys()
    end
    self:UpdateBarLayout()
    self:UpdateAllSpellCooldowns()
    self:UpdateTotemSlots()
    self:UpdateShieldSlot()
    self:UpdateWeaponSlot()
    self:OnTick()
    local LEM = LibStub and LibStub("LibEditMode-Roithi", true)
    if LEM and LEM.RefreshFrameSettings and self.bar then
        LEM:RefreshFrameSettings(self.bar)
    end
end
Totems.RefreshSettings = Totems.RefreshProfile

function Totems:UpdateFonts()
    self:UpdateBarLayout()
end
