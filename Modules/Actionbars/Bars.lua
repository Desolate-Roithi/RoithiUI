local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local AB = RoithiUI:GetModule("Actionbars")
-- LibRoithi typography replaced by centralized ns.Utils.ApplyTypography
local LEM = LibStub("LibEditMode-Roithi", true)

local frameState = setmetatable({}, { __mode = "k" })
local function GetFrameState(f)
    local st = frameState[f]
    if not st then
        st = {}
        frameState[f] = st
    end
    return st
end

function AB:GetButtonBackdrop(btn)
    local st = btn and frameState[btn]
    return st and st.backdrop or nil
end

function AB:IsButtonOutOfRange(btn)
    local st = btn and frameState[btn]
    return (st and st.isOutOfRange == true) or false
end

local function IsNonSecretOutOfRange(v)
    if v == nil then return false end
    if ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(v) then return false end
    return v == false or v == 0
end

local function IsNonSecretTrue(v)
    if v == nil then return false end
    if ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(v) then return false end
    return v == true or v == 1
end

local BAR_CONFIGS = {
    bar1 = { name = "RoithiActionBar1", prefix = "ActionButton", count = 12 },
    bar2 = { name = "RoithiActionBar2", prefix = "MultiBarBottomLeftButton", count = 12, actionPage = 6 },
    bar3 = { name = "RoithiActionBar3", prefix = "MultiBarBottomRightButton", count = 12, actionPage = 5 },
    bar4 = { name = "RoithiActionBar4", prefix = "MultiBarRightButton", count = 12, actionPage = 3 },
    bar5 = { name = "RoithiActionBar5", prefix = "MultiBarLeftButton", count = 12, actionPage = 4 },
    bar6 = { name = "RoithiActionBar6", prefix = "MultiBar5Button", count = 12, actionPage = 13 },
    bar7 = { name = "RoithiActionBar7", prefix = "MultiBar6Button", count = 12, actionPage = 14 },
    bar8 = { name = "RoithiActionBar8", prefix = "MultiBar7Button", count = 12, actionPage = 15 },
    pet = { name = "RoithiActionPetBar", prefix = "PetActionButton", count = 10 },
    stance = { name = "RoithiActionStanceBar", prefix = "StanceButton", count = 10, altPrefix = "ShapeshiftButton" },
    extraAction = { name = "RoithiExtraActionBar", prefix = "ExtraActionButton", count = 1 },
    zoneAction = { name = "RoithiZoneActionBar", count = 1 },
}
AB.BAR_CONFIGS = BAR_CONFIGS

local BLIZZARD_BAR_FRAMES = {
    bar1 = { "MainActionBar", "MainMenuBar", "OverrideActionBar" },
    bar2 = { "MultiBarBottomLeft" },
    bar3 = { "MultiBarBottomRight" },
    bar4 = { "MultiBarRight" },
    bar5 = { "MultiBarLeft" },
    bar6 = { "MultiBar5" },
    bar7 = { "MultiBar6" },
    bar8 = { "MultiBar7" },
    pet = { "PetActionBar", "PetActionBarFrame" },
    stance = { "StanceBar", "StanceBarFrame", "ShapeshiftBarFrame" },
    extraAction = { "ExtraActionBarFrame" },
    zoneAction = { "ZoneAbilityFrame" },
}
AB.BLIZZARD_BAR_FRAMES = BLIZZARD_BAR_FRAMES

local HIGHLIGHT_TEX_KEYS = { "SpellHighlightTexture", "NewActionTexture" }
local CENTERED_FX_KEYS = { "SpellCastAnimFrame", "TargetReticleAnimFrame", "InterruptDisplay", "CooldownFlash" }
local singleButtonScratch = {}

local IsSecret = ns.Utils.IsSecret

local function IsRangeIndicator(text)
    if not text then return false end
    if IsSecret(text) or type(text) ~= "string" or text == "" then return false end
    if (_G.RANGE_INDICATOR and text == _G.RANGE_INDICATOR) or text == "·" or text == "•" or text:find("[\194\183\226\128\162]") then
        return true
    end
    return false
end
AB.IsRangeIndicator = IsRangeIndicator

local function FormatHotkey(text)
    if ns.Utils and ns.Utils.FormatHotkey then
        return ns.Utils.FormatHotkey(text)
    end
    return text or ""
end
AB.FormatHotkey = FormatHotkey

local function IsSecretSafeNumber(val)
    if val == nil or IsSecret(val) then return false end
    return type(val) == "number"
end
AB.IsSecretSafeNumber = IsSecretSafeNumber

local function ResolveButtonOwnerBarKey(btn)
    if not btn then return nil end
    local barKey = GetFrameState(btn).barKey or btn.barKey
    if barKey then return barKey end
    local bName = btn.GetName and btn:GetName() or ""
    if bName ~= "" then
        for k, cfg in pairs(BAR_CONFIGS) do
            if cfg.prefix and bName:find("^" .. cfg.prefix) then
                GetFrameState(btn).barKey = k
                return k
            elseif cfg.altPrefix and bName:find("^" .. cfg.altPrefix) then
                GetFrameState(btn).barKey = k
                return k
            end
        end
    end
    return nil
end
AB.ResolveButtonOwnerBarKey = ResolveButtonOwnerBarKey

local function GetSafeButtonSize(btn, barKey, fallback)
    fallback = fallback or 36
    if barKey and AB.db and AB.db[barKey] and AB.db[barKey].buttonSize then
        local sz = AB.db[barKey].buttonSize
        if IsSecretSafeNumber(sz) and sz > 0 then
            return sz
        end
    end
    if btn and btn.GetWidth then
        local ok, w = ns.Utils.SafeCall(btn.GetWidth, btn)
        if ok and IsSecretSafeNumber(w) and w > 0 then
            return w
        end
    end
    return fallback
end
AB.GetSafeButtonSize = GetSafeButtonSize

local function RestoreButtonUsability(btn, icon)
    if btn.UpdateUsable then
        btn:UpdateUsable()
    elseif _G.ActionButton_UpdateUsable then
        _G.ActionButton_UpdateUsable(btn)
    elseif _G.PetActionButton_Update and btn.buttonType == "PET" then
        _G.PetActionButton_Update(btn)
    elseif icon and icon.SetVertexColor then
        icon:SetVertexColor(1, 1, 1)
    end
end
AB.RestoreButtonUsability = RestoreButtonUsability

function AB:IsHideEmpty(barKey)
    local barDb = barKey and self.db and self.db[barKey]
    if barDb and barDb.hideEmpty ~= nil then
        return barDb.hideEmpty == true
    end
    if self.db and self.db.hideEmpty ~= nil then
        return self.db.hideEmpty == true
    end
    return true
end

local function ButtonHasAction(btn)
    if not btn then return false end

    local name = btn.GetName and btn:GetName() or ""
    local barKey = ResolveButtonOwnerBarKey(btn)

    -- 1. Stance / Shapeshift buttons (Paladin Auras, Druid Forms, Warrior Stances, Rogue Stealth)
    -- Must be evaluated BEFORE generic btn.HasAction, because StanceButtonTemplate inherits ActionButtonTemplate
    -- whose HasAction(self.action) returns false since stance buttons do not use action slot IDs.
    if barKey == "stance" or name:find("Stance") or name:find("Shapeshift") then
        local id = (btn.GetID and btn:GetID()) or 0
        if id <= 0 then
            id = tonumber(name:match("%d+$")) or 0
        end
        if id > 0 then
            local numForms = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
            if id <= numForms then
                if _G.GetShapeshiftFormInfo then
                    local texture = _G.GetShapeshiftFormInfo(id)
                    if IsSecret(texture) then return true end
                    return texture ~= nil and texture ~= ""
                end
                return true
            end
        end
        return false
    end

    -- 2. Pet action buttons (PetActionButtonTemplate also inherits SmallActionButtonTemplate)
    if barKey == "pet" or btn.GetPetActionInfo or name:find("PetAction") then
        local id = (btn.GetID and btn:GetID()) or 0
        if id <= 0 then
            id = tonumber(name:match("%d+$")) or 0
        end
        if id > 0 and _G.GetPetActionInfo then
            local _, _, texture = _G.GetPetActionInfo(id)
            if IsSecret(texture) then return true end
            return texture ~= nil and texture ~= ""
        end
        return false
    end

    -- 3. Standard Action Buttons with HasAction method (NOT stance or pet)
    if btn.HasAction then
        return btn:HasAction() == true
    end

    local action = btn.action or (btn.CalculateAction and btn:CalculateAction()) or (btn.GetPagedID and btn:GetPagedID())
    if action and action > 0 then
        if _G.C_ActionBar and _G.C_ActionBar.HasAction then
            return _G.C_ActionBar.HasAction(action) == true
        elseif _G.HasAction then
            return _G.HasAction(action) == true
        end
    end

    local cfg = barKey and BAR_CONFIGS[barKey]
    if cfg and cfg.actionPage then
        local id = btn.GetID and btn:GetID()
        if id and id > 0 then
            local slot = id + ((cfg.actionPage - 1) * 12)
            if _G.C_ActionBar and _G.C_ActionBar.HasAction then
                return _G.C_ActionBar.HasAction(slot) == true
            elseif _G.HasAction then
                return _G.HasAction(slot) == true
            end
        end
    end

    return false
end

local function IsExtraActionActive()
    if _G.C_ActionBar and _G.C_ActionBar.HasExtraActionBar then
        return _G.C_ActionBar.HasExtraActionBar() == true
    end
    if _G.HasExtraActionBar then
        return _G.HasExtraActionBar() == true
    end
    local btn = _G.ExtraActionButton1
    if btn then
        local action = btn.action or (btn.CalculateAction and btn:CalculateAction())
        if action and _G.HasAction and _G.HasAction(action) then
            local texture = _G.GetActionTexture and _G.GetActionTexture(action)
            return texture ~= nil and texture ~= ""
        end
    end
    return false
end
AB.IsExtraActionActive = IsExtraActionActive

local function IsZoneActionActive()
    if _G.C_ZoneAbility and _G.C_ZoneAbility.GetActiveAbilities then
        local abilities = _G.C_ZoneAbility.GetActiveAbilities()
        return abilities ~= nil and #abilities > 0
    end
    local zf = _G.ZoneAbilityFrame
    if zf then
        if zf.HasZoneAbility and zf:HasZoneAbility() then
            return true
        end
        if zf.SpellButtonContainer and zf.SpellButtonContainer.EnumerateActive then
            local iter, state = zf.SpellButtonContainer:EnumerateActive()
            if iter and iter(state) then
                return true
            end
        end
    end
    return false
end
AB.IsZoneActionActive = IsZoneActionActive

local cachedBarButtons = {}

function AB:GetBarButtons(barKey)
    local cfg = BAR_CONFIGS[barKey]
    if not cfg then return {} end

    if barKey ~= "zoneAction" and cachedBarButtons[barKey] and #cachedBarButtons[barKey] == cfg.count then
        return cachedBarButtons[barKey]
    end

    if barKey == "zoneAction" then
        local buttons = {}
        local zf = _G.ZoneAbilityFrame
        if zf then
            if zf.SpellButtonContainer and zf.SpellButtonContainer.EnumerateActive then
                for spellBtn in zf.SpellButtonContainer:EnumerateActive() do
                    table.insert(buttons, spellBtn)
                end
            end
            if #buttons == 0 and zf.SpellButton then
                table.insert(buttons, zf.SpellButton)
            end
        end
        if #buttons == 0 and _G.ZoneAbilityButton1 then
            table.insert(buttons, _G.ZoneAbilityButton1)
        end
        return buttons
    end

    local buttons = {}
    for i = 1, cfg.count do
        local btn = _G[cfg.prefix .. i]
        if not btn and cfg.altPrefix then
            btn = _G[cfg.altPrefix .. i]
        end
        if btn then
            GetFrameState(btn).barKey = barKey
            table.insert(buttons, btn)
        end
    end
    if #buttons == cfg.count then
        cachedBarButtons[barKey] = buttons
    end
    return buttons
end

local function ApplySelectionInteractivity(container, enable)
    if not container or not LEM or not LEM.frameSelections then return end
    local sel = LEM.frameSelections[container]
    if not sel then return end
    if sel.SetFrameLevel then
        sel:SetFrameLevel(container:GetFrameLevel() + (enable and 0 or 100))
    end
    if sel.EnableMouse then
        sel:EnableMouse(not enable)
    end
end

local function OnBlizzardSelectionShow(sel)
    if (AB.IsEnabled and not AB:IsEnabled()) or (AB.db and AB.db.enabled == false) then return end
    local vSel = _G.MainMenuBarVehicleLeaveButton and _G.MainMenuBarVehicleLeaveButton.Selection
    if AB.vehicleLeaveRestored and sel == vSel then return end
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) and sel.Hide then
        sel:Hide()
    end
end

local function SuppressFrameSelection(frame)
    if not frame or not frame.Selection then return end
    local st = GetFrameState(frame)
    if not st.selectionHooked and hooksecurefunc then
        st.selectionHooked = true
        hooksecurefunc(frame.Selection, "Show", OnBlizzardSelectionShow)
    end
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) and frame.Selection.Hide and frame.Selection:IsShown() then
        frame.Selection:Hide()
    elseif not (_G.InCombatLockdown and _G.InCombatLockdown()) and frame.Selection.Hide then
        frame.Selection:Hide()
    end
    if frame.Selection.EnableMouse then
        frame.Selection:EnableMouse(false)
    end
end

function AB:IsInEditMode()
    if LEM and LEM.IsInEditMode and LEM:IsInEditMode() then
        return true
    end
    if _G.EditModeManagerFrame and _G.EditModeManagerFrame.IsShown and _G.EditModeManagerFrame:IsShown() then
        return true
    end
    return false
end

function AB:SetButtonsMouseInteractivity(enable)
    if self.bars then
        for _, container in pairs(self.bars) do
            ApplySelectionInteractivity(container, enable)
        end
    end
    ApplySelectionInteractivity(self.vehicleLeaveContainer, enable)
end

function AB:IsBarMouseOver(barKey)
    local container = self.bars[barKey]
    if not container then return false end
    if container.IsMouseOver and container:IsMouseOver() then return true end
    local buttons = self:GetBarButtons(barKey)
    for _, btn in ipairs(buttons) do
        if btn.IsMouseOver and btn:IsMouseOver() then return true end
    end
    return false
end

function AB:IsFaderActive(barKey)
    if self.showingGrid then return true end
    if self.inCombat or (ns.Utils and ns.Utils.IsPlayerInCombat and ns.Utils.IsPlayerInCombat()) then return true end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return true end
    if _G.UnitExists and _G.UnitExists("target") then return true end
    local isCasting = _G.UnitCastingInfo and _G.UnitCastingInfo("player")
    if isCasting ~= nil then return true end
    local isChanneling = _G.UnitChannelInfo and _G.UnitChannelInfo("player")
    if isChanneling ~= nil then return true end
    local isEmpowered = _G.UnitEmpoweredChannelDuration and _G.UnitEmpoweredChannelDuration("player")
    if isEmpowered ~= nil then return true end
    if self:IsBarMouseOver(barKey) then return true end
    return false
end

function AB:UpdateBarMouseover(barKey)
    local container = self.bars[barKey]
    if not container then return end
    local db = self.db and self.db[barKey] or {}
    if db.enabled == false then
        if not (InCombatLockdown and InCombatLockdown()) and container.Hide then
            container:Hide()
        end
        return
    end

    local alpha
    if self.showingGrid then
        alpha = db.alpha or 1.0
    elseif db.mouseover then
        alpha = (not self:IsBarMouseOver(barKey)) and (db.mouseoverAlpha or 0.0) or (db.alpha or 1.0)
    elseif self.db and self.db.enableFader then
        if self:IsFaderActive(barKey) then
            alpha = db.alpha or 1.0
        else
            alpha = self.db.faderIdleAlpha or 0.3
        end
    else
        alpha = db.alpha or 1.0
    end

    if container.SetAlpha then
        container:SetAlpha(alpha)
    end
end

function AB:UpdateAllBarFaders()
    if not self.bars then return end
    for barKey in pairs(BAR_CONFIGS) do
        self:UpdateBarMouseover(barKey)
    end
end

function AB:OnBarEnter(barKey)
    local db = self.db and self.db[barKey] or {}
    if db.mouseover or (self.db and self.db.enableFader) then
        local container = self.bars[barKey]
        if container and container.SetAlpha then
            container:SetAlpha(db.alpha or 1.0)
        end
    end
end

function AB:OnBarLeave(barKey)
    local db = self.db and self.db[barKey] or {}
    if (db.mouseover or (self.db and self.db.enableFader)) and _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0.05, function()
            self:UpdateBarMouseover(barKey)
        end)
    end
end

function AB:UpdateEmptyButtons(barKey, customButtons)
    local db = self.db and self.db[barKey] or {}
    if db.enabled == false then return end

    local buttons = customButtons or self:GetBarButtons(barKey)
    local maxBtns = db.maxButtons or #buttons
    if maxBtns < 1 then maxBtns = 1 end
    local displayCount = math.min(#buttons, maxBtns)
    if barKey == "stance" then
        local numForms = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
        displayCount = math.min(displayCount, numForms)
    end
    local isQuickKeybind = (_G.QuickKeybindFrame and _G.QuickKeybindFrame.IsShown and _G.QuickKeybindFrame:IsShown()) or false
    local isEditMode = false
    if LEM and LEM.IsInEditMode and LEM:IsInEditMode() then
        isEditMode = true
    elseif _G.EditModeManagerFrame and _G.EditModeManagerFrame.IsShown and _G.EditModeManagerFrame:IsShown() then
        isEditMode = true
    end
    local hideEmpty = self:IsHideEmpty(barKey) and not self.showingGrid and not isQuickKeybind and not isEditMode

    local inCombat = (_G.InCombatLockdown and _G.InCombatLockdown()) or false

    for i, btn in ipairs(buttons) do
        if i <= displayCount then
            local hasAct = ButtonHasAction(btn)
            if barKey == "stance" then
                local numForms = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
                hasAct = (i <= numForms)
            end
            if not inCombat then
                if btn.EnableMouse then btn:EnableMouse(true) end
                if btn.SetMouseClickEnabled then btn:SetMouseClickEnabled(true) end
                if btn.Show and not btn:IsShown() then btn:Show() end
            end

            if hideEmpty then
                if hasAct then
                    if btn.SetAlpha then btn:SetAlpha(1) end
                    local bg = GetFrameState(btn).backdrop; if bg and bg.Show then bg:Show() end
                    if btn.HotKey and btn.HotKey.SetAlpha then btn.HotKey:SetAlpha(1) end
                else
                    if btn.SetAlpha then btn:SetAlpha(0) end
                    local bg = GetFrameState(btn).backdrop; if bg and bg.Hide then bg:Hide() end
                    if btn.HotKey and btn.HotKey.SetAlpha then btn.HotKey:SetAlpha(0) end
                end
            else
                if btn.SetAlpha then btn:SetAlpha(1) end
                local bg = GetFrameState(btn).backdrop; if bg and bg.Show then bg:Show() end
                if btn.HotKey and btn.HotKey.SetAlpha then btn.HotKey:SetAlpha(1) end
            end
        else
            if not inCombat then
                if btn.EnableMouse then btn:EnableMouse(false) end
                if btn.SetMouseClickEnabled then btn:SetMouseClickEnabled(false) end
                if btn.Hide and btn:IsShown() then btn:Hide() end
            else
                self.queuedMouseUpdate = true
            end
            if btn.SetAlpha then btn:SetAlpha(0) end
            local bg = GetFrameState(btn).backdrop; if bg and bg.Hide then bg:Hide() end
        end
    end
end

function AB:UpdateAllEmptyButtons()
    for barKey in pairs(BAR_CONFIGS) do
        self:UpdateEmptyButtons(barKey)
    end
end

function AB:OnEditModeEnter()
    self:SetButtonsMouseInteractivity(false)
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
        self:UpdateAllEmptyButtons()
        self:LayoutBar("extraAction")
        self:LayoutBar("zoneAction")
        self:UpdateVehicleLeaveButton()
    end
end

function AB:OnEditModeExit()
    self:SetButtonsMouseInteractivity(true)
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
        self:UpdateAllEmptyButtons()
        if not IsExtraActionActive() then
            if _G.ExtraActionBarFrame and _G.ExtraActionBarFrame.Hide then
                _G.ExtraActionBarFrame:Hide()
            end
            local extraContainer = self.bars and self.bars.extraAction
            if extraContainer and extraContainer.Hide then extraContainer:Hide() end
            local extraButtons = self:GetBarButtons("extraAction")
            for _, btn in ipairs(extraButtons) do
                if btn.Hide then btn:Hide() end
                if btn.SetAlpha then btn:SetAlpha(0) end
            end
        end
        if not IsZoneActionActive() then
            if _G.ZoneAbilityFrame and _G.ZoneAbilityFrame.Hide then
                _G.ZoneAbilityFrame:Hide()
            end
            local zoneContainer = self.bars and self.bars.zoneAction
            if zoneContainer and zoneContainer.Hide then zoneContainer:Hide() end
            local zoneButtons = self:GetBarButtons("zoneAction")
            for _, btn in ipairs(zoneButtons) do
                if btn.Hide then btn:Hide() end
                if btn.SetAlpha then btn:SetAlpha(0) end
            end
        end
        self:LayoutBar("extraAction")
        self:LayoutBar("zoneAction")
        self:UpdateVehicleLeaveButton()
    end
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0.05, function()
            if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                self:UpdateAllEmptyButtons()
                if not IsExtraActionActive() then
                    local extraContainer = self.bars and self.bars.extraAction
                    if extraContainer and extraContainer.Hide then extraContainer:Hide() end
                    local extraButtons = self:GetBarButtons("extraAction")
                    for _, btn in ipairs(extraButtons) do
                        if btn.Hide then btn:Hide() end
                        if btn.SetAlpha then btn:SetAlpha(0) end
                    end
                end
                if not IsZoneActionActive() then
                    local zoneContainer = self.bars and self.bars.zoneAction
                    if zoneContainer and zoneContainer.Hide then zoneContainer:Hide() end
                    local zoneButtons = self:GetBarButtons("zoneAction")
                    for _, btn in ipairs(zoneButtons) do
                        if btn.Hide then btn:Hide() end
                        if btn.SetAlpha then btn:SetAlpha(0) end
                    end
                end
                self:LayoutBar("extraAction")
                self:LayoutBar("zoneAction")
                self:UpdateVehicleLeaveButton()
            end
        end)
    end
end


function AB:SetupBars()
    if InCombatLockdown and InCombatLockdown() then return end
    for barKey, cfg in pairs(BAR_CONFIGS) do
        if not self.bars[barKey] then
            local f = CreateFrame("Frame", cfg.name, UIParent)
            if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
            if f.SetFrameLevel then f:SetFrameLevel(100) end
            if f.SetClampedToScreen then f:SetClampedToScreen(true) end
            if f.SetMovable then f:SetMovable(true) end
            if f.EnableMouse then f:EnableMouse(false) end
            f.barKey = barKey
            if cfg.actionPage and f.SetAttribute then
                f:SetAttribute("actionpage", cfg.actionPage)
            elseif barKey == "bar1" and f.SetAttribute then
                local page = (_G.MainActionBar and _G.MainActionBar.GetAttribute and _G.MainActionBar:GetAttribute("actionpage"))
                    or (_G.C_ActionBar and _G.C_ActionBar.GetActionBarPage and _G.C_ActionBar.GetActionBarPage())
                    or 1
                f:SetAttribute("actionpage", page)
            end
            self.bars[barKey] = f

            local db = (self.db and self.db[barKey]) or (self.defaultSettings and self.defaultSettings[barKey]) or {}
            local pt = db.point or "BOTTOM"
            if f.ClearAllPoints then f:ClearAllPoints() end
            if f.SetPoint then f:SetPoint(pt, UIParent, pt, db.x or 0, db.y or 0) end
        else
            if self.bars[barKey].SetFrameStrata then self.bars[barKey]:SetFrameStrata("MEDIUM") end
            if self.bars[barKey].SetFrameLevel then self.bars[barKey]:SetFrameLevel(100) end
            if cfg.actionPage and self.bars[barKey].SetAttribute then
                self.bars[barKey]:SetAttribute("actionpage", cfg.actionPage)
            elseif barKey == "bar1" and self.bars[barKey].SetAttribute then
                local page = (_G.MainActionBar and _G.MainActionBar.GetAttribute and _G.MainActionBar:GetAttribute("actionpage"))
                    or (_G.C_ActionBar and _G.C_ActionBar.GetActionBarPage and _G.C_ActionBar.GetActionBarPage())
                    or 1
                self.bars[barKey]:SetAttribute("actionpage", page)
            end
            local inCombat = (_G.InCombatLockdown and _G.InCombatLockdown()) or false
            if not inCombat then
                local db = (self.db and self.db[barKey]) or (self.defaultSettings and self.defaultSettings[barKey]) or {}
                local pt = db.point or "BOTTOM"
                if self.bars[barKey].ClearAllPoints then self.bars[barKey]:ClearAllPoints() end
                if self.bars[barKey].SetPoint then self.bars[barKey]:SetPoint(pt, UIParent, pt, db.x or 0, db.y or 0) end
            end
        end

        local db = (self.db and self.db[barKey]) or (self.defaultSettings and self.defaultSettings[barKey]) or {}
        if db.enabled ~= false and self.bars[barKey].Show then
            if barKey == "pet" and not (_G.PetHasActionBar and _G.PetHasActionBar()) then
                if self.bars[barKey].Hide then self.bars[barKey]:Hide() end
            elseif barKey == "stance" and (_G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0) == 0 then
                if self.bars[barKey].Hide then self.bars[barKey]:Hide() end
            elseif barKey == "extraAction" and not IsExtraActionActive() then
                if self.bars[barKey].Hide then self.bars[barKey]:Hide() end
            elseif barKey == "zoneAction" and not IsZoneActionActive() then
                if self.bars[barKey].Hide then self.bars[barKey]:Hide() end
            else
                self.bars[barKey]:Show()
            end
        end
    end

    if _G.ExtraActionBarFrame and not self.extraActionBarHooked and hooksecurefunc then
        hooksecurefunc(_G.ExtraActionBarFrame, "Show", function()
            if self.layoutInProgress and self.layoutInProgress["extraAction"] then return end
            if not _G.InCombatLockdown or not _G.InCombatLockdown() then
                self:LayoutBar("extraAction")
            else
                self.queuedLayout = true
            end
        end)
        self.extraActionBarHooked = true
    end

    if _G.ZoneAbilityFrame and not self.zoneAbilityHooked and hooksecurefunc then
        hooksecurefunc(_G.ZoneAbilityFrame, "Show", function()
            if self.layoutInProgress and self.layoutInProgress["zoneAction"] then return end
            if not _G.InCombatLockdown or not _G.InCombatLockdown() then
                self:LayoutBar("zoneAction")
            else
                self.queuedLayout = true
            end
        end)
        self.zoneAbilityHooked = true
    end

    -- Hide Blizzard Art Frames in Classic/Forever & prevent mouse blocking
    if _G.MainMenuBarArtFrame then
        if _G.MainMenuBarArtFrame.Hide then _G.MainMenuBarArtFrame:Hide() end
        if _G.MainMenuBarArtFrame.EnableMouse then _G.MainMenuBarArtFrame:EnableMouse(false) end
    end
    if _G.MainMenuBar then
        if _G.MainMenuBar.SetAlpha then _G.MainMenuBar:SetAlpha(0) end
        if _G.MainMenuBar.EnableMouse then _G.MainMenuBar:EnableMouse(false) end
    end

    if not self.managePositionsHooked and hooksecurefunc and _G.UIParent_ManageFramePositions then
        hooksecurefunc("UIParent_ManageFramePositions", function()
            if self.layoutInProgress and self.layoutInProgress["bar1"] then return end
            if self:IsEnabled() and not InCombatLockdown() then
                self:LayoutBar("bar1")
            end
        end)
        self.managePositionsHooked = true
    end

    if _G.MainActionBar and not self.mainActionBarHooked and hooksecurefunc then
        hooksecurefunc(_G.MainActionBar, "SetAttribute", function(_, name, value)
            if name == "actionpage" and self.bars and self.bars.bar1 then
                if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                    if self.bars.bar1.SetAttribute then
                        self.bars.bar1:SetAttribute("actionpage", value)
                    end
                else
                    self.queuedPageSync = value
                end
                if self.UpdateEmptyButtons then
                    self:UpdateEmptyButtons("bar1")
                end
            end
        end)
        self.mainActionBarHooked = true
    end

    if _G.EventRegistry and _G.EventRegistry.RegisterCallback and not self.editModeRegistered then
        _G.EventRegistry:RegisterCallback("EditMode.Enter", function()
            self:OnEditModeEnter()
            if self.SuppressBlizzardBarSelections then
                self:SuppressBlizzardBarSelections(true)
            end
        end, self)
        _G.EventRegistry:RegisterCallback("EditMode.Exit", function()
            self:OnEditModeExit()
        end, self)
        self.editModeRegistered = true
    end

    if _G.QuickKeybindFrame and not self.quickKeybindHooked and hooksecurefunc then
        hooksecurefunc(_G.QuickKeybindFrame, "Show", function()
            self:UpdateAllEmptyButtons()
        end)
        hooksecurefunc(_G.QuickKeybindFrame, "Hide", function()
            self:UpdateAllEmptyButtons()
        end)
        self.quickKeybindHooked = true
    end

    local function HandleButtonUpdate(btn)
        if not btn then return end
        local barKey = ResolveButtonOwnerBarKey(btn)
        if barKey then
            if self:IsHideEmpty(barKey) then
                singleButtonScratch[1] = btn
                self:UpdateEmptyButtons(barKey, singleButtonScratch)
                singleButtonScratch[1] = nil
            end
        end
        self:UpdateButtonRange(btn)
    end

    if not self.overlayHooksRegistered and hooksecurefunc then
        if _G.ActionButton_Update then
            hooksecurefunc("ActionButton_Update", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    self:UpdateOverlayContainment(btn)
                    HandleButtonUpdate(btn)
                end
            end)
        end
        if _G.ActionButton_UpdateState then
            hooksecurefunc("ActionButton_UpdateState", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    self:UpdateOverlayContainment(btn)
                    HandleButtonUpdate(btn)
                end
            end)
        end
        if _G.ActionBarActionButtonMixin then
            if _G.ActionBarActionButtonMixin.Update then
                hooksecurefunc(_G.ActionBarActionButtonMixin, "Update", function(btn)
                    if (not self.IsEnabled or self:IsEnabled()) and btn then
                        self:UpdateOverlayContainment(btn)
                        HandleButtonUpdate(btn)
                    end
                end)
            end
            if _G.ActionBarActionButtonMixin.UpdateState then
                hooksecurefunc(_G.ActionBarActionButtonMixin, "UpdateState", function(btn)
                    if (not self.IsEnabled or self:IsEnabled()) and btn then
                        self:UpdateOverlayContainment(btn)
                        HandleButtonUpdate(btn)
                    end
                end)
            end
            if _G.ActionBarActionButtonMixin.UpdateSpellHighlightMark then
                hooksecurefunc(_G.ActionBarActionButtonMixin, "UpdateSpellHighlightMark", function(btn)
                    if (not self.IsEnabled or self:IsEnabled()) and btn then
                        self:UpdateOverlayContainment(btn)
                    end
                end)
            end
        end
        if _G.SharedActionButton_RefreshSpellHighlight then
            hooksecurefunc("SharedActionButton_RefreshSpellHighlight", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    self:UpdateOverlayContainment(btn)
                end
            end)
        end
        if _G.ActionButtonSpellAlertManager and _G.ActionButtonSpellAlertManager.ShowAlert then
            hooksecurefunc(_G.ActionButtonSpellAlertManager, "ShowAlert", function(_, actionButton)
                if (not self.IsEnabled or self:IsEnabled()) and actionButton and actionButton.SpellActivationAlert then
                    local barKey = ResolveButtonOwnerBarKey(actionButton)
                    if not barKey then return end
                    local w = GetSafeButtonSize(actionButton, barKey, 36)
                    actionButton.SpellActivationAlert:SetSize(w * 1.4, w * 1.4)
                    if actionButton.SpellActivationAlert.ClearAllPoints and actionButton.SpellActivationAlert.SetPoint then
                        actionButton.SpellActivationAlert:ClearAllPoints()
                        actionButton.SpellActivationAlert:SetPoint("CENTER", actionButton, "CENTER", 0, 0)
                    end
                    if actionButton.SpellActivationAlert.SetFrameLevel and actionButton.GetFrameLevel then
                        actionButton.SpellActivationAlert:SetFrameLevel(actionButton:GetFrameLevel() + 5)
                    end
                end
            end)
        end
        if _G.ActionButton_UpdateRangeIndicator and not self.rangeIndicatorHooked then
            hooksecurefunc("ActionButton_UpdateRangeIndicator", function(btn, checksRange, inRange)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    local hasTarget = _G.UnitExists and _G.UnitExists("target")
                    local isOutOfRange = false

                    if hasTarget and IsNonSecretTrue(checksRange) and not IsNonSecretTrue(inRange) then
                        if btn.action and _G.C_ActionBar and _G.C_ActionBar.IsActionInRange then
                            local ok, actionInRange = ns.Utils.SafeCall(_G.C_ActionBar.IsActionInRange, btn.action)
                            if ok then
                                if IsNonSecretOutOfRange(actionInRange) then
                                    isOutOfRange = true
                                end
                            else
                                isOutOfRange = true
                            end
                        else
                            isOutOfRange = true
                        end
                    end

                    local icon = btn.icon or _G[btn.GetName and btn:GetName() and (btn:GetName() .. "Icon") or ""]
                    if isOutOfRange then
                        GetFrameState(btn).isOutOfRange = true
                        if self.db and self.db.outOfRangeColoring ~= false then
                            if icon and icon.SetVertexColor then
                                icon:SetVertexColor(0.85, 0.35, 0.35)
                            end
                        end
                        if btn.HotKey and btn.HotKey.SetVertexColor then
                            btn.HotKey:SetVertexColor(0.85, 0.35, 0.35)
                        end
                        if GetFrameState(btn).rangeDot then
                            GetFrameState(btn).rangeDot:Show()
                        end
                    else
                        if GetFrameState(btn).isOutOfRange then
                            GetFrameState(btn).isOutOfRange = false
                            RestoreButtonUsability(btn, icon)
                        end
                        if btn.HotKey and btn.HotKey.SetVertexColor then
                            btn.HotKey:SetVertexColor(1, 1, 1)
                        end
                        if GetFrameState(btn).rangeDot then
                            GetFrameState(btn).rangeDot:Hide()
                        end
                    end
                end
            end)
            self.rangeIndicatorHooked = true
        end
        if _G.ActionBarActionButtonMixin and _G.ActionBarActionButtonMixin.UpdateUsable and not self.updateUsableHooked then
            hooksecurefunc(_G.ActionBarActionButtonMixin, "UpdateUsable", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn and self.db and self.db.outOfRangeColoring ~= false and GetFrameState(btn).isOutOfRange then
                    local stillOutOfRange = false
                    if _G.UnitExists and _G.UnitExists("target") then
                        if btn.action and _G.C_ActionBar and _G.C_ActionBar.IsActionInRange then
                            local ok, inRange = ns.Utils.SafeCall(_G.C_ActionBar.IsActionInRange, btn.action)
                            if ok and IsNonSecretOutOfRange(inRange) then
                                stillOutOfRange = true
                            end
                        else
                            stillOutOfRange = true
                        end
                    end
                    if not stillOutOfRange then
                        GetFrameState(btn).isOutOfRange = false
                        if btn.HotKey and btn.HotKey.SetVertexColor then
                            btn.HotKey:SetVertexColor(1, 1, 1)
                        end
                        if GetFrameState(btn).rangeDot then
                            GetFrameState(btn).rangeDot:Hide()
                        end
                        return
                    end
                    local icon = btn.icon or _G[btn.GetName and btn:GetName() and (btn:GetName() .. "Icon") or ""]
                    if icon and icon.SetVertexColor then
                        icon:SetVertexColor(0.85, 0.35, 0.35)
                    end
                end
            end)
            self.updateUsableHooked = true
        end
        if _G.ActionBarActionButtonMixin and _G.ActionBarActionButtonMixin.UpdateAction and not self.updateActionHooked then
            hooksecurefunc(_G.ActionBarActionButtonMixin, "UpdateAction", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    self:UpdateButtonRange(btn)
                end
            end)
            self.updateActionHooked = true
        end
        if _G.ActionButton_UpdateCooldownNumberHidden and not self.cooldownNumberHiddenHooked then
            hooksecurefunc("ActionButton_UpdateCooldownNumberHidden", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn then
                    local cd = btn.cooldown or _G[btn.GetName and btn:GetName() and (btn:GetName() .. "Cooldown") or ""]
                    if cd and cd.SetHideCountdownNumbers then
                        cd:SetHideCountdownNumbers(false)
                    end
                end
            end)
            self.cooldownNumberHiddenHooked = true
        end
        if _G.ActionButton_HideGrid and not self.hideGridHooked then
            hooksecurefunc("ActionButton_HideGrid", function(btn)
                if (not self.IsEnabled or self:IsEnabled()) and btn and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                    HandleButtonUpdate(btn)
                end
            end)
            self.hideGridHooked = true
        end
        if _G.ActionBarMixin and _G.ActionBarMixin.UpdateShownButtons and not self.updateShownButtonsHooked then
            hooksecurefunc(_G.ActionBarMixin, "UpdateShownButtons", function(bar)
                if (not self.IsEnabled or self:IsEnabled()) and bar and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                    if self.UpdateAllEmptyButtons then
                        self:UpdateAllEmptyButtons()
                    end
                end
            end)
            self.updateShownButtonsHooked = true
        end
        self.overlayHooksRegistered = true
    end

    self:SetupVehicleLeaveButton()
end

function AB:EnsureVehicleLeaveContainer()
    local vContainer = self.vehicleLeaveContainer
    if not vContainer then
        vContainer = CreateFrame("Frame", "RoithiVehicleLeaveBar", UIParent)
        if vContainer.SetFrameStrata then vContainer:SetFrameStrata("MEDIUM") end
        if vContainer.SetFrameLevel then vContainer:SetFrameLevel(115) end
        if vContainer.SetClampedToScreen then vContainer:SetClampedToScreen(true) end
        if vContainer.SetMovable then vContainer:SetMovable(true) end
        if vContainer.EnableMouse then vContainer:EnableMouse(false) end
        self.vehicleLeaveContainer = vContainer
    end
    local vdb = self.db and self.db.vehicleLeave
    local btnSize = (vdb and vdb.buttonSize) or 32
    if vContainer.SetSize then
        vContainer:SetSize(btnSize, btnSize)
    end
    return vContainer
end

function AB:AnchorVehicleLeaveButton(btn)
    btn = btn or _G.MainMenuBarVehicleLeaveButton
    if not btn or self.vehicleLeaveRestored then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.queuedVehicleLeaveUpdate = true
        return
    end
    if self.anchoringVehicleLeave then return end

    local vdb = self.db and self.db.vehicleLeave
    local hasCustomPos = vdb and vdb.point ~= nil
    local inEditMode = self:IsInEditMode()

    local btnSize = (vdb and vdb.buttonSize) or 32
    local vContainer = self:EnsureVehicleLeaveContainer()
    if btn.SetSize then
        btn:SetSize(btnSize, btnSize)
    end

    self.anchoringVehicleLeave = true
    if hasCustomPos then
        if vContainer.ClearAllPoints and vContainer.SetPoint then
            vContainer:ClearAllPoints()
            vContainer:SetPoint(vdb.point, UIParent, vdb.point, vdb.x or 0, vdb.y or 0)
        end
        if btn.ClearAllPoints and btn.SetPoint then
            btn:ClearAllPoints()
            btn:SetPoint("CENTER", vContainer, "CENTER", 0, 0)
        end
    else
        local bar1 = self.bars and self.bars.bar1
        if bar1 then
            if vContainer.ClearAllPoints and vContainer.SetPoint then
                vContainer:ClearAllPoints()
                vContainer:SetPoint("LEFT", bar1, "RIGHT", 6, 0)
            end
            if btn.ClearAllPoints and btn.SetPoint then
                btn:ClearAllPoints()
                if inEditMode then
                    btn:SetPoint("CENTER", vContainer, "CENTER", 0, 0)
                else
                    btn:SetPoint("LEFT", bar1, "RIGHT", 6, 0)
                end
            end
        end
    end
    self.anchoringVehicleLeave = nil
end

function AB:UpdateVehicleLeaveButton()
    local btn = _G.MainMenuBarVehicleLeaveButton
    if not btn or self.updatingVehicleLeaveButton or self.vehicleLeaveRestored then return end
    if self.IsEnabled and not self:IsEnabled() then return end

    local onTaxi = (_G.UnitOnTaxi and _G.UnitOnTaxi("player") == true) or false
    if not onTaxi then
        self.taxiLandingRequested = nil
    end
    local canExit = (_G.CanExitVehicle and _G.CanExitVehicle() == true) or false
    local inEditMode = self:IsInEditMode()
    local shouldShow = inEditMode or (btn.isInEditMode == true) or canExit or onTaxi

    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.queuedVehicleLeaveUpdate = true
        if btn.SetAlpha and btn.IsShown and btn:IsShown() then
            btn:SetAlpha(shouldShow and 1 or 0)
        end
        return
    end

    self.updatingVehicleLeaveButton = true
    local vContainer = self:EnsureVehicleLeaveContainer()
    if vContainer.SetShown then
        vContainer:SetShown(shouldShow)
    elseif shouldShow and vContainer.Show then
        vContainer:Show()
    elseif not shouldShow and vContainer.Hide then
        vContainer:Hide()
    end

    if btn.GetParent and btn:GetParent() ~= _G.UIParent and btn.SetParent then
        btn:SetParent(_G.UIParent)
    end
    if btn.SetAlpha then
        btn:SetAlpha(1)
    end
    local curShown = btn.IsShown and btn:IsShown()
    if curShown ~= shouldShow then
        if btn.SetShown then
            btn:SetShown(shouldShow)
        elseif shouldShow and btn.Show then
            btn:Show()
        elseif not shouldShow and btn.Hide then
            btn:Hide()
        end
    end
    if shouldShow then
        if not self.taxiLandingRequested then
            if btn.Enable then btn:Enable() end
            if btn.SetHighlightTexture then
                btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            end
            if btn.UnlockHighlight then btn:UnlockHighlight() end
        end
        self:AnchorVehicleLeaveButton(btn)
    end
    self.updatingVehicleLeaveButton = nil
end

function AB:SetupVehicleLeaveButton()
    local btn = _G.MainMenuBarVehicleLeaveButton
    if not btn then return end
    self.vehicleLeaveRestored = nil
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.queuedVehicleLeaveUpdate = true
        return
    end

    local st = GetFrameState(btn)
    if not st.originalParent and btn.GetParent then
        st.originalParent = btn:GetParent()
    end
    if st.originalFixedFrameLevel == nil and btn.HasFixedFrameLevel then
        st.originalFixedFrameLevel = btn:HasFixedFrameLevel()
    end
    if st.originalFrameStrata == nil and btn.GetFrameStrata then
        st.originalFrameStrata = btn:GetFrameStrata()
    end
    if st.originalFrameLevel == nil and btn.GetFrameLevel then
        st.originalFrameLevel = btn:GetFrameLevel()
    end
    if st.originalWidth == nil and btn.GetSize then
        local ok, w, h = ns.Utils.SafeCall(btn.GetSize, btn)
        if ok and IsSecretSafeNumber(w) and IsSecretSafeNumber(h) then
            st.originalWidth = w
            st.originalHeight = h
        end
    end
    if not st.originalPoints and btn.GetNumPoints and btn.GetPoint then
        local numPts = btn:GetNumPoints()
        if numPts and numPts > 0 then
            st.originalPoints = {}
            for i = 1, numPts do
                local pt, relTo, relPt, x, y = btn:GetPoint(i)
                st.originalPoints[i] = { point = pt, relTo = relTo, relPt = relPt, x = x, y = y }
            end
        end
    end

    self:EnsureVehicleLeaveContainer()
    SuppressFrameSelection(btn)
    if self.SetupVehicleLeaveLEM then
        self:SetupVehicleLeaveLEM()
    end

    if btn.SetParent and btn:GetParent() ~= _G.UIParent then
        btn:SetParent(_G.UIParent)
    end
    if btn.SetFixedFrameLevel then
        btn:SetFixedFrameLevel(false)
    end
    if btn.SetFrameStrata then
        btn:SetFrameStrata("MEDIUM")
    end
    if btn.SetFrameLevel then
        btn:SetFrameLevel(125)
    end
    if btn.SetAlpha then
        btn:SetAlpha(1)
    end
    if btn.EnableMouse then
        btn:EnableMouse(true)
    end

    self:AnchorVehicleLeaveButton(btn)

    if not st.vehicleLeaveHooked then
        st.vehicleLeaveHooked = true
        if btn.HookScript then
            btn:HookScript("OnClick", function()
                if not self.vehicleLeaveRestored and (not self.IsEnabled or self:IsEnabled()) and _G.UnitOnTaxi and _G.UnitOnTaxi("player") then
                    self.taxiLandingRequested = true
                end
            end)
            btn:HookScript("OnShow", function(b)
                if not self.vehicleLeaveRestored and (not self.IsEnabled or self:IsEnabled()) then
                    self:AnchorVehicleLeaveButton(b)
                end
            end)
        end
        if hooksecurefunc then
            if _G.EditModeManagerFrame and _G.EditModeManagerFrame.UpdateBottomActionBarPositions then
                hooksecurefunc(_G.EditModeManagerFrame, "UpdateBottomActionBarPositions", function()
                    if not self.vehicleLeaveRestored and (not self.IsEnabled or self:IsEnabled()) and not self.anchoringVehicleLeave then
                        self:AnchorVehicleLeaveButton(btn)
                    end
                end)
            end
            if btn.UpdateShownState then
                hooksecurefunc(btn, "UpdateShownState", function()
                    if not self.vehicleLeaveRestored and (not self.IsEnabled or self:IsEnabled()) and not self.updatingVehicleLeaveButton then
                        self:UpdateVehicleLeaveButton()
                    end
                end)
            end
            if btn.Update then
                hooksecurefunc(btn, "Update", function()
                    if not self.vehicleLeaveRestored and (not self.IsEnabled or self:IsEnabled()) and not self.updatingVehicleLeaveButton then
                        self:UpdateVehicleLeaveButton()
                    end
                end)
            end
        end
    end

    self:UpdateVehicleLeaveButton()
end

function AB:UpdateButtonRange(btn)
    if not btn or (self.IsEnabled and not self:IsEnabled()) then return end
    local icon = btn.icon or _G[btn.GetName and btn:GetName() and (btn:GetName() .. "Icon") or ""]
    local hasTarget = _G.UnitExists and _G.UnitExists("target")
    local isOutOfRange = false

    if hasTarget then
        if btn.action and _G.C_ActionBar and _G.C_ActionBar.IsActionInRange then
            local ok, inRange = ns.Utils.SafeCall(_G.C_ActionBar.IsActionInRange, btn.action)
            if ok and IsNonSecretOutOfRange(inRange) then
                isOutOfRange = true
            end
        elseif btn.buttonType == "PET" and _G.GetPetActionInfo and btn.GetID and btn:GetID() then
            local _, _, _, _, _, _, _, petChecksRange, petInRange = _G.GetPetActionInfo(btn:GetID())
            if IsNonSecretTrue(petChecksRange) and not IsNonSecretTrue(petInRange) then
                isOutOfRange = true
            end
        end
    end

    if isOutOfRange then
        GetFrameState(btn).isOutOfRange = true
        if self.db and self.db.outOfRangeColoring ~= false then
            if icon and icon.SetVertexColor then
                icon:SetVertexColor(0.85, 0.35, 0.35)
            end
        end
        if btn.HotKey and btn.HotKey.SetVertexColor then
            btn.HotKey:SetVertexColor(0.85, 0.35, 0.35)
        end
        if GetFrameState(btn).rangeDot then
            GetFrameState(btn).rangeDot:Show()
        end
    else
        if GetFrameState(btn).isOutOfRange then
            GetFrameState(btn).isOutOfRange = false
            RestoreButtonUsability(btn, icon)
        end
        if btn.HotKey and btn.HotKey.SetVertexColor then
            btn.HotKey:SetVertexColor(1, 1, 1)
        end
        if GetFrameState(btn).rangeDot then
            GetFrameState(btn).rangeDot:Hide()
        end
    end
end

function AB:UpdateAllButtonsRange()
    if not self.bars then return end
    for barKey in pairs(BAR_CONFIGS) do
        local buttons = self:GetBarButtons(barKey)
        for _, btn in ipairs(buttons) do
            self:UpdateButtonRange(btn)
        end
    end
end

function AB:UpdateRangeColoringState()
    if not self.bars then return end
    local enabled = self.db and self.db.outOfRangeColoring ~= false
    for barKey in pairs(BAR_CONFIGS) do
        local buttons = self:GetBarButtons(barKey)
        for _, btn in ipairs(buttons) do
            if not enabled then
                if GetFrameState(btn).isOutOfRange then
                    GetFrameState(btn).isOutOfRange = false
                    local icon = btn.icon or _G[btn.GetName and btn:GetName() and (btn:GetName() .. "Icon") or ""]
                    RestoreButtonUsability(btn, icon)
                end
            else
                self:UpdateButtonRange(btn)
            end
        end
    end
end

function AB:UpdateOverlayContainment(button)
    if not button or (self.IsEnabled and not self:IsEnabled()) then return end

    local barKey = ResolveButtonOwnerBarKey(button)
    if not barKey then return end

    -- 1. Inset and contain Icon
    local icon = button.icon or _G[button.GetName and button:GetName() and (button:GetName() .. "Icon") or ""]
    if icon then
        if icon.ClearAllPoints and icon.SetPoint then
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        if button.IconMask and icon.RemoveMaskTexture then
            icon:RemoveMaskTexture(button.IconMask)
            if button.IconMask.Hide then button.IconMask:Hide() end
        end
    end

    -- 2. Contain textures: Highlight, Pushed, Checked, Cooldown
    local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
    if highlight and highlight.ClearAllPoints and highlight.SetPoint then
        highlight:ClearAllPoints()
        highlight:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
        highlight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        if highlight.SetColorTexture then
            highlight:SetColorTexture(1, 1, 1, 0.2)
        end
    end

    local pushed = button.GetPushedTexture and button:GetPushedTexture()
    if pushed and pushed.ClearAllPoints and pushed.SetPoint then
        pushed:ClearAllPoints()
        pushed:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
        pushed:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        if pushed.SetColorTexture then
            pushed:SetColorTexture(1, 1, 1, 0.25)
        end
    end

    local checked = button.GetCheckedTexture and button:GetCheckedTexture()
    if checked and checked.ClearAllPoints and checked.SetPoint then
        checked:ClearAllPoints()
        checked:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
        checked:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        if checked.SetColorTexture then
            checked:SetColorTexture(1, 1, 1, 0.25)
        end
    end

    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal then
        if normal.ClearAllPoints and normal.SetPoint then
            normal:ClearAllPoints()
            normal:SetAllPoints(button)
        end
        if normal.SetAlpha then
            normal:SetAlpha(0)
        end
    end

    local btnName = button.GetName and button:GetName() or ""
    local cd = button.cooldown or (btnName ~= "" and _G[btnName .. "Cooldown"])
    if cd then
        if cd.ClearAllPoints and cd.SetPoint then
            cd:ClearAllPoints()
            cd:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            cd:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        if cd.SetSwipeTexture then
            cd:SetSwipeTexture("Interface\\Buttons\\WHITE8x8", 0, 0, 0, 0.64)
        end
        if cd.SetDrawEdge then
            cd:SetDrawEdge(false)
        end
        if cd.SetDrawBling then
            cd:SetDrawBling(false)
        end
        if cd.SetHideCountdownNumbers then
            cd:SetHideCountdownNumbers(false)
        end
    end

    local cCd = button.chargeCooldown
    if cCd then
        if cCd.ClearAllPoints and cCd.SetPoint then
            cCd:ClearAllPoints()
            cCd:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            cCd:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        if cCd.SetDrawEdge then cCd:SetDrawEdge(false) end
        if cCd.SetDrawBling then cCd:SetDrawBling(false) end
    end
    local locCd = button.lossOfControlCooldown
    if locCd then
        if locCd.ClearAllPoints and locCd.SetPoint then
            locCd:ClearAllPoints()
            locCd:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            locCd:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        if locCd.SetDrawEdge then locCd:SetDrawEdge(false) end
        if locCd.SetDrawBling then locCd:SetDrawBling(false) end
    end

    -- 3. Constrain overlays (Flash, SpellHighlight, NewAction, AutoCast, SpellFX)
    local flash = button.Flash or (btnName ~= "" and _G[btnName .. "Flash"])
    if flash then
        if flash.ClearAllPoints and flash.SetPoint then
            flash:ClearAllPoints()
            flash:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            flash:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        if flash.SetColorTexture then
            flash:SetColorTexture(1.0, 0.15, 0.15, 0.40)
        end
        if flash.SetDrawLayer then
            flash:SetDrawLayer("OVERLAY", 2)
        end
    end

    for _, hlKey in ipairs(HIGHLIGHT_TEX_KEYS) do
        local hlTex = button[hlKey]
        if hlTex then
            if hlTex.ClearAllPoints and hlTex.SetPoint then
                hlTex:ClearAllPoints()
                hlTex:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
                hlTex:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            end
            if hlTex.SetColorTexture then
                hlTex:SetColorTexture(1.0, 0.82, 0.0, 0.30)
            end
        end
    end

    local btnW = GetSafeButtonSize(button, barKey, 36)
    local fxScale = (btnW > 0) and (btnW / 45) or 1

    for _, fxKey in ipairs(CENTERED_FX_KEYS) do
        local fxFrame = button[fxKey]
        if fxFrame then
            if fxFrame.ClearAllPoints and fxFrame.SetPoint then
                fxFrame:ClearAllPoints()
                fxFrame:SetPoint("CENTER", button, "CENTER", 0, 0)
            end
            if fxFrame.SetSize then
                fxFrame:SetSize(128, 128)
            end
            if fxFrame.SetScale then
                fxFrame:SetScale(fxScale)
            end
            if fxFrame.EnableMouse then fxFrame:EnableMouse(false) end
            if fxFrame.SetMouseClickEnabled then fxFrame:SetMouseClickEnabled(false) end
            if fxFrame.SetMouseMotionEnabled then fxFrame:SetMouseMotionEnabled(false) end
        end
    end

    local autoCast = button.AutoCastOverlay or button.AutoCastShine or (btnName ~= "" and _G[btnName .. "Shine"])
    if autoCast then
        if autoCast.ClearAllPoints and autoCast.SetPoint then
            autoCast:ClearAllPoints()
            autoCast:SetPoint("CENTER", button, "CENTER", 0, 0)
        end
        if autoCast.SetSize then
            autoCast:SetSize(45, 45)
        end
        if autoCast.SetScale then
            autoCast:SetScale(fxScale)
        end
        if autoCast.EnableMouse then autoCast:EnableMouse(false) end
        if autoCast.SetMouseClickEnabled then autoCast:SetMouseClickEnabled(false) end
        if autoCast.SetMouseMotionEnabled then autoCast:SetMouseMotionEnabled(false) end
    end

    if button.AssistedCombatRotationFrame then
        local acr = button.AssistedCombatRotationFrame
        if acr.ClearAllPoints and acr.SetPoint then
            acr:ClearAllPoints()
            acr:SetPoint("CENTER", button, "CENTER", 0, 0)
        end
        if acr.SetSize and btnW > 0 then
            acr:SetSize(btnW * 1.4, btnW * 1.4)
        end
        if acr.EnableMouse then acr:EnableMouse(false) end
        if acr.SetMouseClickEnabled then acr:SetMouseClickEnabled(false) end
        if acr.SetMouseMotionEnabled then acr:SetMouseMotionEnabled(false) end
    end

    if button.SlotArt and button.SlotArt.SetAlpha then button.SlotArt:SetAlpha(0) end
    if button.SlotBackground and button.SlotBackground.SetAlpha then button.SlotBackground:SetAlpha(0) end

    -- 4. Border / Active Aura / Equipped Action Containment
    local border = button.Border or _G[button.GetName and button:GetName() and (button:GetName() .. "Border") or ""]
    if border then
        if border.ClearAllPoints and border.SetPoint then
            border:ClearAllPoints()
            border:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            border:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        end
        -- Always suppress Blizzard's bulky rounded 46x45 atlas
        if border.SetAlpha then
            border:SetAlpha(0)
        end
    end

    -- 5. Dynamic 1px Border Color for Active Auras / Equipped Actions / Stances
    local btnBg = GetFrameState(button).backdrop
    if btnBg and btnBg.SetBackdropBorderColor then
        local isEquipped = false
        local action = button.action or (button.GetPagedID and button:GetPagedID()) or (button.CalculateAction and button:CalculateAction())
        if action then
            if _G.C_ActionBar and _G.C_ActionBar.IsEquippedAction then
                isEquipped = _G.C_ActionBar.IsEquippedAction(action)
            elseif _G.IsEquippedAction then
                isEquipped = _G.IsEquippedAction(action)
            end
        elseif border and border.IsShown and border:IsShown() then
            isEquipped = true
        end

        local rawChecked = button.GetChecked and button:GetChecked()

        if IsNonSecretTrue(isEquipped) or IsNonSecretTrue(rawChecked) then
            -- Crisp 1px CompleteMint border for equipped items and active stances/auras
            btnBg:SetBackdropBorderColor(0.20, 0.90, 0.60, 1.0)
        else
            local bc = self.db and self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
            btnBg:SetBackdropBorderColor(bc.r, bc.g, bc.b, bc.a)
        end
    end
end

function AB:StyleButton(button, explicitBarKey)
    if not button then return end

    -- Suppress Blizzard bulky style/placeholder artwork on Extra Action & Zone Ability buttons
    local btnSt = GetFrameState(button)
    if button.style and not btnSt.styleHooked then
        button.style:SetAlpha(0)
        if button.style.Hide then button.style:Hide() end
        if hooksecurefunc then
            hooksecurefunc(button.style, "Show", function(s)
                s:SetAlpha(0)
                if s.Hide then s:Hide() end
            end)
        end
        btnSt.styleHooked = true
    end
    if _G.ZoneAbilityFrame and _G.ZoneAbilityFrame.Style and not GetFrameState(_G.ZoneAbilityFrame).styleHooked then
        _G.ZoneAbilityFrame.Style:SetAlpha(0)
        if _G.ZoneAbilityFrame.Style.Hide then _G.ZoneAbilityFrame.Style:Hide() end
        if hooksecurefunc then
            hooksecurefunc(_G.ZoneAbilityFrame.Style, "Show", function(s)
                s:SetAlpha(0)
                if s.Hide then s:Hide() end
            end)
        end
        GetFrameState(_G.ZoneAbilityFrame).styleHooked = true
    end

    -- 1. Icon TexCoords (Zoomed to create modern square look)
    local zoom = self.db.iconZoom or 0.07
    local zoomMax = tonumber(string.format("%.4f", 1 - zoom)) or (1 - zoom)
    local icon = button.icon or _G[button.GetName and button:GetName() and (button:GetName() .. "Icon") or ""]
    if icon and icon.SetTexCoord then
        icon:SetTexCoord(zoom, zoomMax, zoom, zoomMax)
    end

    -- 2. 1px Custom Backdrop
    if not btnSt.backdrop then
        local bg = CreateFrame("Frame", nil, button, "BackdropTemplate")
        if bg.SetAllPoints then
            bg:SetAllPoints(button)
        end
        if bg.SetFrameLevel and button.GetFrameLevel then
            bg:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
        end
        if bg.EnableMouse then bg:EnableMouse(false) end
        if bg.SetMouseClickEnabled then bg:SetMouseClickEnabled(false) end
        if bg.SetMouseMotionEnabled then bg:SetMouseMotionEnabled(false) end
        if bg.SetBackdrop then
            bg:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            bg:SetBackdropColor(0, 0, 0, 0)
            local bc = self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
            bg:SetBackdropBorderColor(bc.r, bc.g, bc.b, bc.a)
        end
        btnSt.backdrop = bg
        if btnSt.backdrop.EnableMouse then btnSt.backdrop:EnableMouse(false) end
        if btnSt.backdrop.SetMouseClickEnabled then btnSt.backdrop:SetMouseClickEnabled(false) end
        if btnSt.backdrop.SetMouseMotionEnabled then btnSt.backdrop:SetMouseMotionEnabled(false) end
        local bc = self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
        local btnBg = btnSt.backdrop
        if btnBg.SetBackdropBorderColor then
            btnBg:SetBackdropBorderColor(bc.r, bc.g, bc.b, bc.a)
        end
    end

    -- Secure non-interactive TextOverlayContainer (elevated frame level to render above buttons and borders)
    local toc = button.TextOverlayContainer
    if toc then
        if toc.EnableMouse then toc:EnableMouse(false) end
        if toc.SetMouseClickEnabled then toc:SetMouseClickEnabled(false) end
        if toc.SetMouseMotionEnabled then toc:SetMouseMotionEnabled(false) end
        if toc.SetFrameStrata and button.GetFrameStrata then
            toc:SetFrameStrata(button:GetFrameStrata())
        end
        if toc.SetFrameLevel and button.GetFrameLevel then
            toc:SetFrameLevel((button:GetFrameLevel() or 10) + 25)
        end
    end

    -- 3. Securely hook Border Show/Hide and Checked states
    local border = button.Border or _G[button.GetName and button:GetName() and (button:GetName() .. "Border") or ""]
    if border and not GetFrameState(border).borderHooked and hooksecurefunc then
        hooksecurefunc(border, "Show", function(b)
            if b.SetAlpha then b:SetAlpha(0) end
            AB:UpdateOverlayContainment(button)
        end)
        hooksecurefunc(border, "Hide", function()
            AB:UpdateOverlayContainment(button)
        end)
        GetFrameState(border).borderHooked = true
    end

    if button.SetChecked and not btnSt.checkedHooked and hooksecurefunc then
        hooksecurefunc(button, "SetChecked", function(btn)
            AB:UpdateOverlayContainment(btn)
        end)
        btnSt.checkedHooked = true
    end

    -- 4. Overlay & Aura Sizing Containment
    self:UpdateOverlayContainment(button)

    -- 5. Keybind Hotkey Styling
    local barKey = explicitBarKey or btnSt.barKey or ResolveButtonOwnerBarKey(button)
    local barDb = (barKey and self.db and self.db[barKey]) or {}

    -- 5. HotKey Styling
    local hotkey = button.HotKey or _G[button.GetName and button:GetName() and (button:GetName() .. "HotKey") or ""]
    if hotkey then
        if hotkey.EnableMouse then hotkey:EnableMouse(false) end
        if hotkey.SetMouseClickEnabled then hotkey:SetMouseClickEnabled(false) end
        if hotkey.SetMouseMotionEnabled then hotkey:SetMouseMotionEnabled(false) end
        local showHotkeys = self.db.showHotkeys ~= false
        btnSt.barKey = barKey
        if barDb.showHotkeys ~= nil then
            showHotkeys = barDb.showHotkeys
        end
        local currentText = hotkey.GetText and hotkey:GetText()
        local isRange = IsRangeIndicator(currentText)
        if not isRange and hotkey.SetShown then
            hotkey:SetShown(showHotkeys)
        end
        if hotkey.ClearAllPoints and hotkey.SetPoint then
            local pos = barDb.hotkeyPosition or "TOPRIGHT"
            local ox = barDb.hotkeyOffsetX or 0
            local oy = barDb.hotkeyOffsetY or -2
            hotkey:ClearAllPoints()
            hotkey:SetPoint(pos, button, pos, ox, oy)
        end
        local hotkeyFont = (barDb and barDb.font) or self.db.hotkeyFont or self.db.font or "Roithi Thick"
        local hotkeyFontSize = (barDb and barDb.fontSize) or self.db.hotkeyFontSize or self.db.fontSize or 11
        local hotkeyFontOutline = (barDb and barDb.fontOutline) or self.db.hotkeyFontOutline or self.db.fontOutline or "OUTLINE"
        local hotkeyFontShadow = (self.db.hotkeyFontShadow == true) or (self.db.showFontShadow == true)
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(hotkey, hotkeyFont, hotkeyFontSize, hotkeyFontOutline, hotkeyFontShadow, "Roithi Thick")
        -- Unified Typography mandate (ApplyTypography)
            -- fallback removed
        end
        if hotkey.SetDrawLayer then hotkey:SetDrawLayer("OVERLAY", 7) end
        if not GetFrameState(hotkey).hooked and hooksecurefunc then
            hooksecurefunc(hotkey, "SetText", function(s, txt)
                local sSt = GetFrameState(s)
                if sSt.formatting then return end
                local activeBarDb = (btnSt.barKey and self.db and self.db[btnSt.barKey]) or barDb
                if IsRangeIndicator(txt) then
                    if not btnSt.rangeDot then
                        local dot = button:CreateTexture(nil, "OVERLAY")
                        dot:SetSize(8, 8)
                        local pos = activeBarDb.hotkeyPosition or "TOPRIGHT"
                        local ox = activeBarDb.hotkeyOffsetX or -2
                        local oy = activeBarDb.hotkeyOffsetY or -2
                        dot:SetPoint(pos, button, pos, ox, oy)
                        dot:SetTexture("Interface\\Common\\Indicator-Red")
                        btnSt.rangeDot = dot
                    end
                    if btnSt.rangeDot then btnSt.rangeDot:Show() end
                    sSt.formatting = true
                    s:SetText("")
                    sSt.formatting = false
                    return
                else
                    if btnSt.rangeDot then btnSt.rangeDot:Hide() end
                end
                local formatted = FormatHotkey(txt)
                if formatted ~= txt then
                    sSt.formatting = true
                    s:SetText(formatted)
                    sSt.formatting = false
                end
                -- Re-lock colour to white; Blizzard resets it via SetFontObject
                if s.SetTextColor then s:SetTextColor(1, 1, 1, 1) end
            end)
            -- Hook SetFontObject: WoW's ActionButton_UpdateHotkeys calls this with
            -- NumberFontNormalSmallGray, which bakes in a grey colour. Lock it back.
            if hotkey.SetFontObject then
                hooksecurefunc(hotkey, "SetFontObject", function(s)
                    if s.SetTextColor then s:SetTextColor(1, 1, 1, 1) end
                end)
            end
            GetFrameState(hotkey).hooked = true
        end
        currentText = hotkey.GetText and hotkey:GetText()
        if currentText then
            local formatted = FormatHotkey(currentText)
            if formatted ~= currentText then
                GetFrameState(hotkey).formatting = true
                hotkey:SetText(formatted)
                GetFrameState(hotkey).formatting = false
            end
        end
    end

    -- 6. Macro Text Styling
    local name = button.Name or _G[button.GetName and button:GetName() and (button:GetName() .. "Name") or ""]
    if name then
        if name.EnableMouse then name:EnableMouse(false) end
        if name.SetMouseClickEnabled then name:SetMouseClickEnabled(false) end
        if name.SetMouseMotionEnabled then name:SetMouseMotionEnabled(false) end
        local showMacro = self.db.showMacroText ~= false
        if barDb.showMacroText ~= nil then
            showMacro = barDb.showMacroText
        end
        if name.SetShown then
            name:SetShown(showMacro)
        end
        if name.ClearAllPoints and name.SetPoint then
            local pos = barDb.macroPosition or "BOTTOM"
            local ox = barDb.macroOffsetX or 0
            local oy = barDb.macroOffsetY or 2
            name:ClearAllPoints()
            name:SetPoint(pos, button, pos, ox, oy)
        end
        local nameFont = (barDb and barDb.font) or self.db.macroFont or self.db.font or "Roithi Thick"
        local nameFontSize = self.db.macroFontSize or math.max(8, ((barDb and barDb.fontSize) or self.db.fontSize or 11) - 2)
        local nameFontOutline = (barDb and barDb.fontOutline) or self.db.macroFontOutline or self.db.fontOutline or "OUTLINE"
        local nameFontShadow = (self.db.macroFontShadow == true) or (self.db.showFontShadow == true)
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(name, nameFont, nameFontSize, nameFontOutline, nameFontShadow, "Roithi Thick")
        -- Unified Typography mandate (ApplyTypography)
            -- fallback removed
        end
        if name.SetDrawLayer then name:SetDrawLayer("OVERLAY", 7) end
        -- Lock colour to white; Blizzard may reset via SetFontObject
        if name.SetTextColor then name:SetTextColor(1, 1, 1, 1) end
        if name.SetFontObject and not GetFrameState(name).fontObjectHooked and hooksecurefunc then
            hooksecurefunc(name, "SetFontObject", function(s)
                if s.SetTextColor then s:SetTextColor(1, 1, 1, 1) end
            end)
            GetFrameState(name).fontObjectHooked = true
        end
    end

    -- 7. Item / Charge Count Styling (elevated to HIGH strata above buttons and borders)
    local count = button.Count or _G[button.GetName and button:GetName() and (button:GetName() .. "Count") or ""]
    if count then
        if count.EnableMouse then count:EnableMouse(false) end
        if count.SetMouseClickEnabled then count:SetMouseClickEnabled(false) end
        if count.SetMouseMotionEnabled then count:SetMouseMotionEnabled(false) end
        local countParent = count.GetParent and count:GetParent()
        if countParent and countParent ~= button and countParent.SetFrameStrata and button.GetFrameStrata then
            countParent:SetFrameStrata(button:GetFrameStrata())
            if countParent.SetFrameLevel and button.GetFrameLevel then
                countParent:SetFrameLevel((button:GetFrameLevel() or 10) + 25)
            end
        elseif countParent and countParent == button then
            local countOverlay = btnSt.countOverlay
            if not countOverlay and CreateFrame then
                countOverlay = CreateFrame("Frame", nil, button)
                countOverlay:SetAllPoints(button)
                if countOverlay.SetFrameStrata and button.GetFrameStrata then
                    countOverlay:SetFrameStrata(button:GetFrameStrata())
                end
                if button.GetFrameLevel then
                    countOverlay:SetFrameLevel((button:GetFrameLevel() or 10) + 25)
                end
                if countOverlay.EnableMouse then countOverlay:EnableMouse(false) end
                btnSt.countOverlay = countOverlay
            end
            if countOverlay and count.SetParent then
                ns.Utils.SafeCall(count.SetParent, count, countOverlay)
            end
        end
        if count.SetDrawLayer then
            count:SetDrawLayer("OVERLAY", 7)
        end
        local showCount = self.db.showCount ~= false
        if barDb.showCount ~= nil then
            showCount = barDb.showCount
        end
        if count.SetShown then
            count:SetShown(showCount)
        end
        if count.ClearAllPoints and count.SetPoint then
            local pos = barDb.countPosition or "BOTTOMRIGHT"
            local ox = barDb.countOffsetX or -2
            local oy = barDb.countOffsetY or 2
            count:ClearAllPoints()
            count:SetPoint(pos, button, pos, ox, oy)
        end
        local countFont = (barDb and barDb.font) or self.db.countFont or self.db.font or "Roithi Thick"
        local countFontSize = self.db.countFontSize or math.max(8, ((barDb and barDb.fontSize) or self.db.fontSize or 11) - 1)
        local countFontOutline = (barDb and barDb.fontOutline) or self.db.countFontOutline or self.db.fontOutline or "OUTLINE"
        local countFontShadow = (self.db.countFontShadow == true) or (self.db.showFontShadow == true)
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(count, countFont, countFontSize, countFontOutline, countFontShadow, "Roithi Thick")
        -- Unified Typography mandate (ApplyTypography)
            -- fallback removed
        end
    end

    -- 7b. Cooldown Countdown FontString Styling
    local cd = button.cooldown or _G[button.GetName and button:GetName() and (button:GetName() .. "Cooldown") or ""]
    if cd then
        local cdFS = cd.GetCountdownFontString and cd:GetCountdownFontString()
        if not cdFS and cd.GetRegions then
            local regions = { cd:GetRegions() }
            for _, reg in ipairs(regions) do
                if reg and reg.GetObjectType and reg:GetObjectType() == "FontString" then
                    cdFS = reg
                    break
                end
            end
        end
        if cdFS then
            local cdFont = (barDb and barDb.font) or self.db.cooldownFont or self.db.font or "Roithi Thick"
            local btnW = GetSafeButtonSize(button, barKey, (barDb and barDb.buttonSize) or 36)
            local cdFontSize = self.db.cooldownFontSize or math.max(11, math.floor(btnW * 0.38 + 0.5))
            local cdFontOutline = (barDb and barDb.fontOutline) or self.db.cooldownFontOutline or self.db.fontOutline or "OUTLINE"
            local cdFontShadow = (self.db.cooldownFontShadow == true) or (self.db.showFontShadow == true)
            local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
            if utils and utils.ApplyTypography then
                utils.ApplyTypography(cdFS, cdFont, cdFontSize, cdFontOutline, cdFontShadow, "Roithi Thick")
            end
            if cdFS.ClearAllPoints and cdFS.SetPoint then
                cdFS:ClearAllPoints()
                cdFS:SetPoint("CENTER", cd, "CENTER", 0, 0)
            end
        end
    end

    -- 8. Hook Mouseover
    if not btnSt.mouseoverHooked and button.HookScript then
        button:HookScript("OnEnter", function()
            local isHoverEnter = true
            local k = GetFrameState(button).barKey or button.barKey
            if k then
                if isHoverEnter then self:OnBarEnter(k) else self:OnBarLeave(k) end
            end
        end)
        button:HookScript("OnLeave", function()
            local isHoverEnter = false
            local k = GetFrameState(button).barKey or button.barKey
            if k then
                if isHoverEnter then self:OnBarEnter(k) else self:OnBarLeave(k) end
            end
        end)
        btnSt.mouseoverHooked = true
    end

    local bKey = explicitBarKey or btnSt.barKey or button.barKey
    if not bKey then
        local bName = button.GetName and button:GetName() or ""
        for k, cfg in pairs(BAR_CONFIGS) do
            if cfg.prefix and bName:find("^" .. cfg.prefix) then
                bKey = k
                btnSt.barKey = k
                -- barKey stored in frameState
                break
            end
        end
    end
    local isQuickKeybind = (_G.QuickKeybindFrame and _G.QuickKeybindFrame.IsShown and _G.QuickKeybindFrame:IsShown()) or false
    local isEditMode = false
    if LEM and LEM.IsInEditMode and LEM:IsInEditMode() then
        isEditMode = true
    elseif _G.EditModeManagerFrame and _G.EditModeManagerFrame.IsShown and _G.EditModeManagerFrame:IsShown() then
        isEditMode = true
    end
    local hideEmpty = self:IsHideEmpty(bKey) and not self.showingGrid and not isQuickKeybind and not isEditMode
    local hasAct = ButtonHasAction(button)
    if hideEmpty and not hasAct then
        if button.SetAlpha then button:SetAlpha(0) end
        if btnSt.backdrop and btnSt.backdrop.Hide then btnSt.backdrop:Hide() end
        if button.HotKey and button.HotKey.SetAlpha then button.HotKey:SetAlpha(0) end
    else
        if button.SetAlpha then button:SetAlpha(1) end
        if btnSt.backdrop and btnSt.backdrop.Show then btnSt.backdrop:Show() end
        if button.HotKey and button.HotKey.SetAlpha then button.HotKey:SetAlpha(1) end
    end
end

function AB:UnstyleButton(button)
    if not button then return end

    local icon = button.icon or _G[button.GetName and button:GetName() and (button:GetName() .. "Icon") or ""]
    if icon and icon.SetTexCoord then
        icon:SetTexCoord(0, 1, 0, 1)
    end

    local border = button.Border or _G[button.GetName and button:GetName() and (button:GetName() .. "Border") or ""]
    if border and border.SetAlpha then
        border:SetAlpha(1)
    end

    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal and normal.SetAlpha then
        normal:SetAlpha(1)
    end

    local unstyleBg = GetFrameState(button).backdrop
    if unstyleBg and unstyleBg.Hide then
        unstyleBg:Hide()
    end
end

function AB:StyleAllBars()
    for barKey in pairs(BAR_CONFIGS) do
        local buttons = self:GetBarButtons(barKey)
        for _, btn in ipairs(buttons) do
            self:StyleButton(btn, barKey)
        end
    end
end

function AB:UnstyleAllBars()
    for barKey in pairs(BAR_CONFIGS) do
        local buttons = self:GetBarButtons(barKey)
        for _, btn in ipairs(buttons) do
            self:UnstyleButton(btn)
        end
    end
end

function AB:LayoutBar(barKey)
    if not barKey then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.queuedLayout = true
        return
    end

    self:SuppressBlizzardBarSelections()

    if not self.layoutInProgress then self.layoutInProgress = {} end
    if self.layoutInProgress[barKey] then return end
    self.layoutInProgress[barKey] = true

    ns.Utils.SafeCall(self.LayoutBarInternal, self, barKey)
    self.layoutInProgress[barKey] = nil
end

local function GetCurrentBarSize(container)
    if container and container.GetWidth and container.GetHeight then
        local okW, w = ns.Utils.SafeCall(container.GetWidth, container)
        local okH, h = ns.Utils.SafeCall(container.GetHeight, container)
        if okW and IsSecretSafeNumber(w) and w > 0 and okH and IsSecretSafeNumber(h) and h > 0 then
            return w, h
        end
    end
    return 36, 36
end

function AB:NormalizeBarGrowthDirection(db)
    if not db then return "LEFT_TO_RIGHT" end
    local g = db.growthDirection
    if db.orientation == "VERTICAL" then
        if g == "UP" or g == "BOTTOM_TO_TOP" then
            return "BOTTOM_TO_TOP"
        elseif g == "CENTER_VERTICAL" then
            return "CENTER_VERTICAL"
        end
        return "TOP_TO_BOTTOM"
    end
    if g == "LEFT" or g == "RIGHT_TO_LEFT" then
        return "RIGHT_TO_LEFT"
    elseif g == "CENTER" or g == "CENTER_HORIZONTAL" then
        return "CENTER_HORIZONTAL"
    end
    return "LEFT_TO_RIGHT"
end

function AB:ResolveBarStartPoint(currentPoint, growthDir)
    local pt = currentPoint or "BOTTOM"
    local vert = pt:find("TOP") and "TOP" or (pt:find("BOTTOM") and "BOTTOM" or "")
    local horiz = pt:find("LEFT") and "LEFT" or (pt:find("RIGHT") and "RIGHT" or "")
    if growthDir == "LEFT_TO_RIGHT" then
        return vert ~= "" and (vert .. "LEFT") or "LEFT"
    elseif growthDir == "RIGHT_TO_LEFT" then
        return vert ~= "" and (vert .. "RIGHT") or "RIGHT"
    elseif growthDir == "CENTER_HORIZONTAL" then
        return vert ~= "" and vert or "CENTER"
    elseif growthDir == "TOP_TO_BOTTOM" then
        return "TOP" .. horiz
    elseif growthDir == "BOTTOM_TO_TOP" then
        return "BOTTOM" .. horiz
    elseif growthDir == "CENTER_VERTICAL" then
        return horiz ~= "" and horiz or "CENTER"
    end
    return pt
end

function AB:ResolveGrowthFromStartPoint(startPoint, orientation)
    local pt = startPoint or "BOTTOMLEFT"
    if orientation == "VERTICAL" then
        if pt:find("TOP") then return "TOP_TO_BOTTOM" end
        if pt:find("BOTTOM") then return "BOTTOM_TO_TOP" end
        return "CENTER_VERTICAL"
    end
    if pt:find("LEFT") then return "LEFT_TO_RIGHT" end
    if pt:find("RIGHT") then return "RIGHT_TO_LEFT" end
    return "CENTER_HORIZONTAL"
end

function AB:GetBarStartPoint(barKey, db)
    db = db or (self.db and self.db[barKey])
    if not db then return "BOTTOM" end
    if db.startPoint then return db.startPoint end
    if barKey == "stance" then
        local growthDir = self:NormalizeBarGrowthDirection(db)
        return self:ResolveBarStartPoint(db.point or "BOTTOM", growthDir)
    end
    return db.point or "BOTTOM"
end

function AB:ResolveEffectiveGridDirection(growthDir, startPoint, isMultiLine)
    local sp = startPoint or "TOPLEFT"
    if growthDir == "LEFT_TO_RIGHT" then
        if isMultiLine and sp:find("BOTTOM") then return "RIGHT_UP" end
        return "LEFT_TO_RIGHT"
    elseif growthDir == "RIGHT_TO_LEFT" then
        if isMultiLine and sp:find("BOTTOM") then return "LEFT_UP" end
        return "RIGHT_TO_LEFT"
    elseif growthDir == "CENTER_HORIZONTAL" then
        if isMultiLine and sp:find("BOTTOM") then return "CENTER_HORIZONTAL_UP" end
        return "CENTER_HORIZONTAL"
    elseif growthDir == "TOP_TO_BOTTOM" then
        if not isMultiLine then return "TOP_TO_BOTTOM" end
        return sp:find("RIGHT") and "DOWN_LEFT" or "DOWN_RIGHT"
    elseif growthDir == "BOTTOM_TO_TOP" then
        if not isMultiLine then return "BOTTOM_TO_TOP" end
        return sp:find("RIGHT") and "UP_LEFT" or "UP_RIGHT"
    elseif growthDir == "CENTER_VERTICAL" then
        if isMultiLine and sp:find("RIGHT") then return "CENTER_VERTICAL_LEFT" end
        return "CENTER_VERTICAL"
    end
    return "LEFT_TO_RIGHT"
end

local function ApplyBarAnchorMigration(barDb, container, oldStart, newStart, optW, optH)
    if oldStart ~= newStart and ns.Utils and ns.Utils.MigratePointCoordinates then
        local w, h = optW, optH
        if not w or not h then
            w, h = GetCurrentBarSize(container)
        end
        barDb.x, barDb.y = ns.Utils.MigratePointCoordinates(oldStart, newStart, barDb.x or 0, barDb.y or 0, w, h)
    end
    barDb.startPoint = newStart
end

function AB:SetBarGrowthDirection(barKey, growthDir)
    self.db[barKey] = self.db[barKey] or {}
    local db = self.db[barKey]
    local oldStart = self:GetBarStartPoint(barKey, db)
    if growthDir == "TOP_TO_BOTTOM" or growthDir == "BOTTOM_TO_TOP" or growthDir == "CENTER_VERTICAL" then
        db.orientation = "VERTICAL"
    else
        db.orientation = "HORIZONTAL"
    end
    db.growthDirection = growthDir
    local normDir = self:NormalizeBarGrowthDirection(db)
    db.growthDirection = normDir
    local newStart = self:ResolveBarStartPoint(oldStart, normDir)
    ApplyBarAnchorMigration(db, self.bars and self.bars[barKey], oldStart, newStart)
    self:LayoutBar(barKey)
end

function AB:SetBarStartPoint(barKey, newStartPoint)
    self.db[barKey] = self.db[barKey] or {}
    local db = self.db[barKey]
    local oldStart = self:GetBarStartPoint(barKey, db)
    ApplyBarAnchorMigration(db, self.bars and self.bars[barKey], oldStart, newStartPoint)
    local cfg = BAR_CONFIGS[barKey]
    if not cfg or (cfg.count or 1) > 1 then
        db.growthDirection = self:ResolveGrowthFromStartPoint(newStartPoint, db.orientation or "HORIZONTAL")
    end
    self:LayoutBar(barKey)
end

function AB:SetBarOrientation(barKey, orientation)
    self.db[barKey] = self.db[barKey] or {}
    local db = self.db[barKey]
    local oldStart = self:GetBarStartPoint(barKey, db)
    db.orientation = (orientation == "VERTICAL") and "VERTICAL" or "HORIZONTAL"
    if db.orientation == "VERTICAL" then
        if db.growthDirection == "CENTER_HORIZONTAL" then
            db.growthDirection = "CENTER_VERTICAL"
        elseif db.growthDirection ~= "TOP_TO_BOTTOM" and db.growthDirection ~= "BOTTOM_TO_TOP" and db.growthDirection ~= "CENTER_VERTICAL" then
            db.growthDirection = oldStart:find("BOTTOM") and "BOTTOM_TO_TOP" or "TOP_TO_BOTTOM"
        end
    else
        if db.growthDirection == "CENTER_VERTICAL" then
            db.growthDirection = "CENTER_HORIZONTAL"
        elseif db.growthDirection ~= "LEFT_TO_RIGHT" and db.growthDirection ~= "RIGHT_TO_LEFT" and db.growthDirection ~= "CENTER_HORIZONTAL" then
            db.growthDirection = oldStart:find("RIGHT") and "RIGHT_TO_LEFT" or "LEFT_TO_RIGHT"
        end
    end
    if barKey == "stance" or db.startPoint then
        local newStart = self:ResolveBarStartPoint(oldStart, db.growthDirection)
        ApplyBarAnchorMigration(db, self.bars and self.bars[barKey], oldStart, newStart)
    end
    self:LayoutBar(barKey)
end

function AB:LayoutBarInternal(barKey)
    local container = self.bars[barKey]
    if not container then return end

    local db = (self.db and self.db[barKey]) or (self.defaultSettings and self.defaultSettings[barKey])
    if self.db and not self.db[barKey] and self.defaultSettings and self.defaultSettings[barKey] then
        local copy = _G.CopyTable or function(t)
            local d = {}
            for k, v in pairs(t) do d[k] = type(v) == "table" and (_G.CopyTable and _G.CopyTable(v) or v) or v end
            return d
        end
        self.db[barKey] = copy(self.defaultSettings[barKey])
        db = self.db[barKey]
    end

    local buttons = self:GetBarButtons(barKey)
    local blizzFrames = BLIZZARD_BAR_FRAMES[barKey]

    -- Suppress Blizzard native frames for this bar without reparenting or mutating internal manager properties
    if blizzFrames then
        for _, fname in ipairs(blizzFrames) do
            local bf = _G[fname]
            if bf then
                if bf.SetAlpha then bf:SetAlpha(0) end
                if bf.EnableMouse then bf:EnableMouse(false) end
                if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                    if not bf.HideOverride and bf.Hide and bf:IsShown() then bf:Hide() end
                    if bf.Selection then
                        if not GetFrameState(bf).selectionHooked and hooksecurefunc then
                            GetFrameState(bf).selectionHooked = true
                            hooksecurefunc(bf.Selection, "Show", function(sel)
                                if (AB.IsEnabled and not AB:IsEnabled()) or (AB.db and AB.db.enabled == false) then return end
                                if not (_G.InCombatLockdown and _G.InCombatLockdown()) and sel.Hide then
                                    sel:Hide()
                                end
                            end)
                        end
                        if bf.Selection.Hide and bf.Selection:IsShown() then bf.Selection:Hide() end
                        if bf.Selection.EnableMouse then bf.Selection:EnableMouse(false) end
                    end
                end
            end
        end
    end

    if not db or db.enabled == false then
        if container.Hide and container:IsShown() then container:Hide() end
        for _, btn in ipairs(buttons) do
            if btn.Hide and btn:IsShown() then btn:Hide() end
            if btn.SetAlpha then btn:SetAlpha(0) end
        end
        if LEM and LEM.frameSelections and LEM.frameSelections[container] then
            local sel = LEM.frameSelections[container]
            if sel and sel.Hide and sel:IsShown() then sel:Hide() end
        end
        return
    end

    local isEditMode = false
    if LEM and LEM.IsInEditMode and LEM:IsInEditMode() then
        isEditMode = true
    elseif _G.EditModeManagerFrame and _G.EditModeManagerFrame:IsShown() then
        isEditMode = true
    end

    -- Class & Capability check:
    -- 1. Pet Bar: Hide if player class does not have an active pet action bar and not in Edit Mode
    if barKey == "pet" and not isEditMode then
        local hasPet = false
        if _G.PetHasActionBar and _G.PetHasActionBar() then
            hasPet = true
        elseif _G.UnitExists and _G.UnitExists("pet") and _G.HasPetUI and _G.HasPetUI() then
            hasPet = true
        end
        if not hasPet then
            if container.Hide then container:Hide() end
            for _, btn in ipairs(buttons) do
                if btn.Hide then btn:Hide() end
            end
            return
        end
    end

    -- 2. Stance Bar: Hide if player class does not have shapeshift/stance forms and not in Edit Mode
    if barKey == "stance" and not isEditMode then
        local numForms = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
        if numForms == 0 then
            if container.Hide then container:Hide() end
            for _, btn in ipairs(buttons) do
                if btn.Hide then btn:Hide() end
            end
            return
        end
    end

    -- 3. Extra Action Bar: Hide if not active and not in Edit Mode
    if barKey == "extraAction" and not isEditMode then
        local active = IsExtraActionActive()
        if _G.ExtraActionBarFrame and _G.ExtraActionBarFrame.EnableMouse then
            _G.ExtraActionBarFrame:EnableMouse(active)
        end
        if not active then
            if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                if _G.ExtraActionBarFrame and _G.ExtraActionBarFrame.Hide then
                    _G.ExtraActionBarFrame:Hide()
                end
            end
            if container.Hide and container:IsShown() then container:Hide() end
            for _, btn in ipairs(buttons) do
                if btn.Hide and btn:IsShown() then btn:Hide() end
                if btn.SetAlpha then btn:SetAlpha(0) end
            end
            return
        end
    end

    -- 4. Zone Action Bar: Hide if not active and not in Edit Mode
    if barKey == "zoneAction" and not isEditMode then
        if not IsZoneActionActive() then
            if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                if _G.ZoneAbilityFrame and _G.ZoneAbilityFrame.Hide then
                    _G.ZoneAbilityFrame:Hide()
                end
            end
            if container.Hide and container:IsShown() then container:Hide() end
            for _, btn in ipairs(buttons) do
                if btn.Hide and btn:IsShown() then btn:Hide() end
                if btn.SetAlpha then btn:SetAlpha(0) end
            end
            return
        end
    end

    if container.Show then container:Show() end

    local btnSize = db.buttonSize or 36
    local spacing = db.spacing or 4
    local isVertical = (db.orientation == "VERTICAL")
    local maxBtns = db.maxButtons or (BAR_CONFIGS[barKey] and BAR_CONFIGS[barKey].count) or #buttons
    if maxBtns < 1 then maxBtns = 1 end
    local displayCount = math.min(#buttons, maxBtns)
    if barKey == "stance" then
        local numForms = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
        if numForms > 0 then
            displayCount = math.min(displayCount, numForms)
        end
    end

    local perLine
    if db.numRows then
        perLine = math.ceil(displayCount / db.numRows)
    else
        perLine = db.buttonsPerRow or #buttons
    end
    if perLine < 1 then perLine = 1 end

    local layoutCount = math.max(1, displayCount)
    local totalW, totalH
    if ns.Utils and ns.Utils.GetGridDimensions then
        local _, _, gridW, gridH = ns.Utils.GetGridDimensions(layoutCount, perLine, btnSize, btnSize, spacing, spacing, isVertical)
        totalW, totalH = gridW, gridH
    else
        local numCols = isVertical and math.ceil(layoutCount / perLine) or math.min(layoutCount, perLine)
        local numRows = isVertical and math.min(layoutCount, perLine) or math.ceil(layoutCount / perLine)
        totalW = (numCols * btnSize) + math.max(0, (numCols - 1) * spacing)
        totalH = (numRows * btnSize) + math.max(0, (numRows - 1) * spacing)
    end
    if container.SetSize then container:SetSize(totalW, totalH) end
    local growthDir = self:NormalizeBarGrowthDirection(db)
    local anchorPoint = db.point or "BOTTOM"
    if barKey == "stance" and not db.startPoint then
        local targetStart = self:ResolveBarStartPoint(anchorPoint, growthDir)
        ApplyBarAnchorMigration(db, container, anchorPoint, targetStart, totalW, totalH)
    end
    local startPt = self:GetBarStartPoint(barKey, db)
    local isMultiLine = (displayCount > perLine)
    local useLegacyDefaultGrid = (not db.startPoint and growthDir == "LEFT_TO_RIGHT" and not isVertical)
    local effectiveGridDir = useLegacyDefaultGrid and "LEFT_TO_RIGHT" or self:ResolveEffectiveGridDirection(growthDir, startPt, isMultiLine)

    local inCombat = (_G.InCombatLockdown and _G.InCombatLockdown()) or false
    if not inCombat and container.ClearAllPoints and container.SetPoint then
        container:ClearAllPoints()
        container:SetPoint(startPt, UIParent, anchorPoint, db.x or 0, db.y or 0)
    end

    if #buttons == 0 then return end

    for i, btn in ipairs(buttons) do
        if i <= displayCount then
            local bSt = GetFrameState(btn)
            bSt.barKey = barKey
            if not bSt.originalParent and btn.GetParent then
                bSt.originalParent = btn:GetParent()
            end
            if not bSt.originalPoints and btn.GetNumPoints then
                bSt.originalPoints = {}
                for p = 1, btn:GetNumPoints() do
                    local pt, relTo, relPt, x, y = btn:GetPoint(p)
                    table.insert(bSt.originalPoints, { point = pt, relTo = relTo, relPt = relPt, x = x, y = y })
                end
                if btn.GetSize then
                    local ok, w, h = ns.Utils.SafeCall(btn.GetSize, btn)
                    if ok and IsSecretSafeNumber(w) and IsSecretSafeNumber(h) then
                        bSt.originalWidth = w
                        bSt.originalHeight = h
                    end
                end
            end
            if btn.SetParent then
                btn:SetParent(container)
            end
            local barCfg = BAR_CONFIGS[barKey]
            if barCfg and barCfg.actionPage and btn.SetAttribute then
                btn:SetAttribute("actionpage", barCfg.actionPage)
            elseif barKey == "bar1" and btn.SetAttribute then
                btn:SetAttribute("actionpage", nil)
            end
            if btn.SetFrameStrata then
                btn:SetFrameStrata("MEDIUM")
            end
            if container.GetFrameLevel and btn.SetFrameLevel then
                btn:SetFrameLevel(container:GetFrameLevel() + 10)
            end
            if btn.SetAlpha then btn:SetAlpha(1) end
            if btn.Show then btn:Show() end
            if btn.ClearAllPoints then btn:ClearAllPoints() end

            local x, y, btnAnchor
            if ns.Utils and ns.Utils.GetGridItemOffset then
                x, y, btnAnchor = ns.Utils.GetGridItemOffset(effectiveGridDir, i, displayCount, perLine, btnSize, btnSize, spacing, spacing, isVertical)
            else
                local col = isVertical and math.floor((i - 1) / perLine) or ((i - 1) % perLine)
                local row = isVertical and ((i - 1) % perLine) or math.floor((i - 1) / perLine)
                x = col * (btnSize + spacing)
                y = -row * (btnSize + spacing)
                btnAnchor = "TOPLEFT"
            end
            if useLegacyDefaultGrid and not isMultiLine then
                btnAnchor = "TOPLEFT"
            else
                btnAnchor = btnAnchor or "TOPLEFT"
            end
            local isCenteredMultiLine = isMultiLine and (growthDir == "CENTER_HORIZONTAL" or growthDir == "CENTER_VERTICAL")
            local btnPoint = isCenteredMultiLine and "CENTER" or btnAnchor

            if btn.SetSize then btn:SetSize(btnSize, btnSize) end
            if btn.SetPoint then btn:SetPoint(btnPoint, container, btnAnchor, x, y) end
            self:UpdateOverlayContainment(btn)
        else
            if btn.Hide then btn:Hide() end
            if btn.SetAlpha then btn:SetAlpha(0) end
            local bBg = GetFrameState(btn).backdrop
            if bBg and bBg.Hide then
                bBg:Hide()
            end
        end
    end

    self:UpdateBarMouseover(barKey)
    self:UpdateEmptyButtons(barKey)
    if barKey == "bar1" and self.SetupVehicleLeaveButton then
        self:SetupVehicleLeaveButton()
    end
end

function AB:LayoutAllBars()
    for barKey in pairs(BAR_CONFIGS) do
        self:LayoutBar(barKey)
    end
end

function AB:RestoreBlizzardBars()
    if InCombatLockdown and InCombatLockdown() then return end
    self.vehicleLeaveRestored = true
    for barKey, container in pairs(self.bars) do
        if container.Hide then container:Hide() end
        local buttons = self:GetBarButtons(barKey)
        for _, btn in ipairs(buttons) do
            local bSt = GetFrameState(btn)
            if (bSt.originalParent or btn.originalParent) and btn.SetParent then
                btn:SetParent(bSt.originalParent or btn.originalParent)
            end
            if bSt.originalPoints and #bSt.originalPoints > 0 then
                if btn.ClearAllPoints then btn:ClearAllPoints() end
                for _, pt in ipairs(bSt.originalPoints) do
                    if btn.SetPoint then
                        btn:SetPoint(pt.point, pt.relTo, pt.relPt, pt.x, pt.y)
                    end
                end
            end
            if bSt.originalWidth and bSt.originalHeight and btn.SetSize then
                btn:SetSize(bSt.originalWidth, bSt.originalHeight)
            end
            if btn.SetAlpha then btn:SetAlpha(1) end
            if btn.Show then btn:Show() end
        end

        local blizzFrames = BLIZZARD_BAR_FRAMES[barKey]
        if blizzFrames then
            for _, fname in ipairs(blizzFrames) do
                local bf = _G[fname]
                if bf then
                    if bf.SetAlpha then bf:SetAlpha(1) end
                    if bf.EnableMouse then bf:EnableMouse(true) end
                    if not bf.ShowOverride and bf.Show then bf:Show() end
                    if bf.Selection and bf.Selection.Show then bf.Selection:Show() end
                    if bf.UpdateGridLayout then
                        ns.Utils.SafeCall(bf.UpdateGridLayout, bf)
                    end
                end
            end
        end
    end

    if _G.EditModeManagerFrame and _G.EditModeManagerFrame.UpdateActionBarLayout then
        for _, blizzFrames in pairs(BLIZZARD_BAR_FRAMES) do
            for _, fname in ipairs(blizzFrames) do
                local bf = _G[fname]
                if bf then
                    ns.Utils.SafeCall(_G.EditModeManagerFrame.UpdateActionBarLayout, _G.EditModeManagerFrame, bf)
                end
            end
        end
    end

    if _G.MultiActionBar_Update then
        ns.Utils.SafeCall(_G.MultiActionBar_Update)
    end
    if _G.UIParent_ManageFramePositions then
        ns.Utils.SafeCall(_G.UIParent_ManageFramePositions)
    end

    if _G.MainMenuBarArtFrame and _G.MainMenuBarArtFrame.Show then
        _G.MainMenuBarArtFrame:Show()
    end

    local vBtn = _G.MainMenuBarVehicleLeaveButton
    if self.vehicleLeaveContainer and self.vehicleLeaveContainer.Hide then
        self.vehicleLeaveContainer:Hide()
    end
    if vBtn then
        local vSt = frameState[vBtn]
        if vSt and vSt.originalParent and vBtn.SetParent then
            vBtn:SetParent(vSt.originalParent)
        end
        if vSt and vSt.originalFixedFrameLevel ~= nil and vBtn.SetFixedFrameLevel then
            vBtn:SetFixedFrameLevel(vSt.originalFixedFrameLevel)
        end
        if vSt and vSt.originalFrameStrata ~= nil and vBtn.SetFrameStrata then
            vBtn:SetFrameStrata(vSt.originalFrameStrata)
        end
        if vSt and vSt.originalFrameLevel ~= nil and vBtn.SetFrameLevel then
            vBtn:SetFrameLevel(vSt.originalFrameLevel)
        end
        if vSt and vSt.originalWidth and vSt.originalHeight and vBtn.SetSize then
            vBtn:SetSize(vSt.originalWidth, vSt.originalHeight)
        end
        if vBtn.Selection then
            if vBtn.Selection.EnableMouse then vBtn.Selection:EnableMouse(true) end
            if _G.EditModeManagerFrame and _G.EditModeManagerFrame.IsShown and _G.EditModeManagerFrame:IsShown() then
                if vBtn.Selection.Show then vBtn.Selection:Show() end
            elseif vBtn.Selection.Hide then
                vBtn.Selection:Hide()
            end
        end
        if vSt and vSt.originalPoints and #vSt.originalPoints > 0 then
            if vBtn.ClearAllPoints then vBtn:ClearAllPoints() end
            for _, pt in ipairs(vSt.originalPoints) do
                if vBtn.SetPoint then
                    vBtn:SetPoint(pt.point, pt.relTo, pt.relPt, pt.x, pt.y)
                end
            end
        end
        if _G.EditModeManagerFrame and _G.EditModeManagerFrame.UpdateActionBarLayout then
            ns.Utils.SafeCall(_G.EditModeManagerFrame.UpdateActionBarLayout, _G.EditModeManagerFrame, vBtn)
        end
        if vBtn.UpdateShownState then
            ns.Utils.SafeCall(vBtn.UpdateShownState, vBtn)
        end
    end
end

AB.UpdateBarLayout = AB.LayoutBar

function AB:SuppressBlizzardBarSelections(forceResuppress)
    if InCombatLockdown and InCombatLockdown() then return end
    if self.blizzardSelectionsSuppressed and not forceResuppress then return end
    self.blizzardSelectionsSuppressed = true
    for _, bFrames in pairs(BLIZZARD_BAR_FRAMES) do
        for _, fname in ipairs(bFrames) do
            SuppressFrameSelection(_G[fname])
        end
    end
    SuppressFrameSelection(_G.MainMenuBarVehicleLeaveButton)
end

local isResettingActionBarPage = false
function AB:DisableActionPageSwitching()
    local db = self.db and (self.db.disableBarPaging ~= nil and self.db.disableBarPaging or (self.db.general and self.db.general.disableBarPaging))
    if _G.MainMenuBar and _G.MainMenuBar.EnableMouseWheel then
        _G.MainMenuBar:EnableMouseWheel(db == false)
    end
    if not self.pageSwitchHooked and hooksecurefunc and _G.ChangeActionBarPage then
        hooksecurefunc("ChangeActionBarPage", function(page)
            if isResettingActionBarPage then return end
            local pagingDisabled = self.db and (self.db.disableBarPaging ~= nil and self.db.disableBarPaging or (self.db.general and self.db.general.disableBarPaging))
            if pagingDisabled ~= false and page ~= 1 then
                if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                    local hasSpecialBar = _G.C_ActionBar and (
                        (_G.C_ActionBar.HasOverrideActionBar and _G.C_ActionBar.HasOverrideActionBar()) or
                        (_G.C_ActionBar.HasVehicleActionBar and _G.C_ActionBar.HasVehicleActionBar()) or
                        (_G.C_ActionBar.HasBonusActionBar and _G.C_ActionBar.HasBonusActionBar()) or
                        (_G.C_ActionBar.HasTempShapeshiftActionBar and _G.C_ActionBar.HasTempShapeshiftActionBar())
                    )
                    if not hasSpecialBar then
                        isResettingActionBarPage = true
                        _G.ChangeActionBarPage(1)
                        isResettingActionBarPage = false
                    end
                end
            end
        end)
        self.pageSwitchHooked = true
    end
end

function AB:SyncBar1Page()
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.queuedPageSync = true
        return
    end
    local bar1 = self.bars and self.bars.bar1
    local page
    if _G.MainActionBar and _G.MainActionBar.GetAttribute then
        page = _G.MainActionBar:GetAttribute("actionpage")
    end
    if not page and _G.C_ActionBar then
        if _G.C_ActionBar.HasBonusActionBar and _G.C_ActionBar.HasBonusActionBar() and _G.C_ActionBar.GetActionBarPage and _G.C_ActionBar.GetActionBarPage() == 1 then
            page = _G.C_ActionBar.GetBonusBarIndex and _G.C_ActionBar.GetBonusBarIndex()
        elseif _G.C_ActionBar.HasOverrideActionBar and _G.C_ActionBar.HasOverrideActionBar() then
            page = _G.C_ActionBar.GetOverrideBarIndex and _G.C_ActionBar.GetOverrideBarIndex()
        elseif _G.C_ActionBar.HasVehicleActionBar and _G.C_ActionBar.HasVehicleActionBar() then
            page = _G.C_ActionBar.GetVehicleBarIndex and _G.C_ActionBar.GetVehicleBarIndex()
        else
            page = _G.C_ActionBar.GetActionBarPage and _G.C_ActionBar.GetActionBarPage()
        end
    end
    page = page or 1
    if bar1 and bar1.SetAttribute and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
        bar1:SetAttribute("actionpage", page)
    end
    local buttons = self:GetBarButtons("bar1")
    for _, btn in ipairs(buttons) do
        if not (_G.InCombatLockdown and _G.InCombatLockdown()) and btn.SetAttribute then
            btn:SetAttribute("actionpage", nil)
        end
        if btn.UpdateAction then
            btn:UpdateAction()
        end
    end
end


