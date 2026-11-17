local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local LSM = LibStub("LibSharedMedia-3.0")
local localeLib = LibStub and LibStub("AceLocale-3.0", true)
local L = (localeLib and type(localeLib.GetLocale) == "function" and localeLib:GetLocale("RoithiUI", true)) or setmetatable({}, { __index = function(_, k) return k end })

function ns.GetCastbarFontInfo(unit)
    local profile = RoithiUI and RoithiUI.db and RoithiUI.db.profile
    local general = profile and profile.General
    local cbDB = profile and profile.Castbar and unit and profile.Castbar[unit]
    local fontName = (cbDB and cbDB.font)
        or (general and general.castbarFont)
        or (general and general.font)
        or "Roithi Thick"
    local fontOutline = (cbDB and cbDB.fontOutline)
        or (general and general.fontOutline)
        or "OUTLINE"
    local fontSize = (cbDB and cbDB.fontSize) or 12
    local fontPath = nil
    if fontName and (fontName:find("\\") or fontName:find("/")) then
        fontPath = fontName
    elseif LSM and fontName then
        fontPath = LSM:Fetch("font", fontName)
    end
    if not fontPath then
        fontPath = (LSM and LSM:Fetch("font", "Roithi Thick"))
            or (LSM and LSM:Fetch("font", "Friz Quadrata TT"))
            or [[Fonts\FRIZQT__.TTF]]
    end
    return fontPath, fontSize, fontOutline, fontName
end

function ns.GetCastbarTexture(unit)
    local profile = RoithiUI and RoithiUI.db and RoithiUI.db.profile
    local general = profile and profile.General
    local cbDB = profile and profile.Castbar and unit and profile.Castbar[unit]
    local texName = (cbDB and cbDB.barTexture)
        or (general and general.castbarBar)
        or (general and general.barTexture)
        or "Solid"
    return (LSM and LSM:Fetch("statusbar", texName))
        or "Interface\\TargetingFrame\\UI-StatusBar"
end

-- ----------------------------------------------------------------------------
-- 1. Bar Creation
-- ----------------------------------------------------------------------------
function ns.CreateCastBar(unit)
    local bar = CreateFrame("StatusBar", "MidnightCastBar_" .. unit, UIParent)
    bar.unit = unit

    local texture = ns.GetCastbarTexture(unit)
    bar:SetStatusBarTexture(texture)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar); bg:SetColorTexture(0.05, 0.05, 0.05, 0.85)
    bar.Background = bg

    local border = CreateFrame("Frame", nil, bar, "BackdropTemplate")
    if border.SetPoint then
        border:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    end
    if border.SetBackdrop then
        border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        if border.SetBackdropBorderColor then
            border:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
        end
    end
    bar.Border = border

    local icon = bar:CreateTexture(nil, "OVERLAY"); icon:SetPoint("RIGHT", bar, "LEFT", 0, 0);
    icon:SetTexCoord(0.1, 0.9, 0.1, 0.9) -- Square crop/zoom
    bar.Icon = icon

    local _, fontSize, fontOutline, fontName = ns.GetCastbarFontInfo(unit)
    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)

    -- 1. Create sub-widgets first to allow relative anchoring
    local timeText = bar:CreateFontString(nil, "OVERLAY")
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(timeText, fontName, fontSize, fontOutline, false, "Roithi Thick")
    end
    timeText:SetPoint("RIGHT", -4, 0)
    bar.TimeFS = timeText

    local text = bar:CreateFontString(nil, "OVERLAY");
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(text, fontName, fontSize, fontOutline, false, "Roithi Thick")
    end
    text:SetPoint("LEFT", 4, 0);                      -- Align Left with padding
    text:SetPoint("RIGHT", bar.TimeFS, "LEFT", -4, 0) -- Now valid as TimeFS exists
    bar.Text = text

    -- Spark (Standard Texture)
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    bar.Spark = spark

    bar.StageTicks = {}

    -- Latency Bar (Safe Zone)
    local latency = bar:CreateTexture(nil, "ARTWORK")
    latency:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    latency:SetVertexColor(1, 0, 0, 0.5) -- Red semi-transparent
    latency:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
    local h = bar:GetHeight()
    if h and h > 0 then latency:SetHeight(h) end
    latency:Hide()
    bar.Latency = latency

    bar:Hide()
    bar:SetClampedToScreen(true)
    return bar
end

function ns.UpdateCastBarMedia(bar)
    if not bar then return end
    local unit = bar.unit
    local texture = ns.GetCastbarTexture(unit)
    bar:SetStatusBarTexture(texture)

    local _, fontSize, fontOutline, fontName = ns.GetCastbarFontInfo(unit)
    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
    if bar.Text and utils and utils.ApplyTypography then
        utils.ApplyTypography(bar.Text, fontName, fontSize, fontOutline, false, "Roithi Thick")
    end
    if bar.TimeFS and utils and utils.ApplyTypography then
        utils.ApplyTypography(bar.TimeFS, fontName, fontSize, fontOutline, false, "Roithi Thick")
    end
end

function ns.ClampCastbarCoordinates(bar, point, x, y, db)
    local width = (bar and bar.GetWidth and bar:GetWidth()) or (db and db.width) or 200
    if not width or (issecretvalue and issecretvalue(width)) or width <= 0 then
        width = (db and db.width) or 200
    end
    local height = (bar and bar.GetHeight and bar:GetHeight()) or (db and db.height) or 20
    if not height or (issecretvalue and issecretvalue(height)) or height <= 0 then
        height = (db and db.height) or 20
    end

    local iconScale = (db and db.iconScale) or 1.0
    local showIcon = (db and db.showIcon ~= false)
    local extraLeft = showIcon and (height * iconScale) or 0

    if ns.Utils and ns.Utils.SanitizeAndCenterPoint then
        return ns.Utils.SanitizeAndCenterPoint(point, x, y, width, height, 10, extraLeft)
    end
    return point or "CENTER", x or 0, y or 0
end

function ns.RefreshAllCastbars()
    if not ns.bars then return end
    local cbDB = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Castbar
    for unit, bar in pairs(ns.bars) do
        if ns.UpdateBar then
            ns.UpdateBar(unit)
        else
            ns.UpdateCastBarMedia(bar)
            local db = cbDB and cbDB[unit]
            if db then
                if not db.enabled then
                    bar:Hide()
                end
                local finalW = db.width or 200
                local finalH = db.height or 20
                if bar.SetSize then bar:SetSize(finalW, finalH) end
                if db.detached then
                    if bar.SetParent then bar:SetParent(UIParent) end
                    if bar.SetMovable then bar:SetMovable(true) end
                    if bar.SetClampedToScreen then bar:SetClampedToScreen(true) end
                    local iconExtra = (db.showIcon ~= false) and (finalH * (db.iconScale or 1.0)) or 0
                    if bar.SetClampRectInsets then bar:SetClampRectInsets(-iconExtra - 5, 0, 0, 0) end
                    local point, x, y = db.point, db.x, db.y
                    if ns.ClampCastbarCoordinates then
                        point, x, y = ns.ClampCastbarCoordinates(bar, db.point, db.x, db.y, db)
                    end
                    db.point = point
                    db.x = x
                    db.y = y
                    if not bar.isInEditMode then
                        if bar.ClearAllPoints then bar:ClearAllPoints() end
                        if bar.SetPoint then bar:SetPoint(point, UIParent, point, x, y) end
                    end
                else
                    if ns.SetCastbarAttachment then
                        ns.SetCastbarAttachment(unit, true)
                    end
                end
            end
        end
    end
end

function ns.InitializeBars()
    if not ns.bars then ns.bars = {} end
    for unit, _ in pairs(ns.DEFAULTS) do
        local bar = ns.bars[unit]
        if not bar then
            bar = ns.CreateCastBar(unit)
            ns.bars[unit] = bar
            if ns.RegisterBarUnitEvents then
                ns.RegisterBarUnitEvents(bar)
            end
            if ns.RegisterCastbarLEM then
                ns.RegisterCastbarLEM(bar, unit)
            end
        else
            if ns.RegisterBarUnitEvents then
                ns.RegisterBarUnitEvents(bar)
            end
        end
        if ns.UpdateBar then
            ns.UpdateBar(unit)
        end
    end
end

-- ----------------------------------------------------------------------------
-- 1.5. Safety Wrappers (12.0.1+ Helper mocks)
-- ----------------------------------------------------------------------------
local function FormatDuration(val)
    if not val then return "" end
    -- Secret Safety: If issecretvalue(val), we can't do math, but string.format works natively.
    if (issecretvalue and issecretvalue(val)) or (canaccessvalue and not canaccessvalue(val)) then
        local success, str = ns.Utils.SafeCall(string.format, "%.1f", val)
        if success then return str end
        return ""
    end

    if type(val) == "number" then
        if val >= 60 then
            return string.format("%d:%02d", math.floor(val / 60), val % 60)
        end
        return string.format("%.1f", val)
    end
    -- Fallback
    return val
end

local function GetSafeLatency()
    -- Try C_Castbar first (12.0.1)
    if C_Castbar and C_Castbar.GetLatencyAspect then
        local success, latency = ns.Utils.SafeCall(C_Castbar.GetLatencyAspect)
        if success and latency then return latency / 1000 end
    end
    -- Fallback: Network World Latency
    local _, _, home, world = GetNetStats()
    return (world or home) / 1000
end

-- ----------------------------------------------------------------------------
-- 1.6. Player Class Interrupt Tracking
-- ----------------------------------------------------------------------------
local INTERRUPT_SPELLS = {
    -- Warrior
    [6552] = true, -- Pummel
    -- Death Knight
    [47528] = true, -- Mind Freeze
    -- Demon Hunter
    [183752] = true, -- Disrupt
    -- Druid
    [106839] = true, -- Skull Bash
    [78675] = true, -- Solar Beam
    -- Evoker
    [351338] = true, -- Quell
    -- Hunter
    [147362] = true, -- Counter Shot
    [187707] = true, -- Muzzle
    -- Mage
    [2139] = true, -- Counterspell
    -- Monk
    [116705] = true, -- Spear Hand Strike
    -- Paladin
    [96231] = true, -- Rebuke
    [31935] = true, -- Avenger's Shield
    -- Priest
    [15487] = true, -- Silence
    -- Rogue
    [1766] = true, -- Kick
    -- Shaman
    [57994] = true, -- Wind Shear
    -- Warlock
    [19647] = true, -- Spell Lock (Pet)
    [119910] = true, -- Spell Lock (Command Demon)
    [119898] = true, -- Command Demon
    [132409] = true, -- Spell Lock (Grimoire)
    [171138] = true, -- Shadow Lock
    [89766] = true, -- Axe Toss (Felguard)
}

local cachedInterruptSpellID = nil

local function UpdatePlayerInterruptSpell()
    cachedInterruptSpellID = nil
    for spellID in pairs(INTERRUPT_SPELLS) do
        if (_G.C_SpellBook and _G.C_SpellBook.IsSpellKnownOrInSpellBook and (_G.C_SpellBook.IsSpellKnownOrInSpellBook(spellID) or (_G.Enum and _G.Enum.SpellBookSpellBank and _G.C_SpellBook.IsSpellKnownOrInSpellBook(spellID, _G.Enum.SpellBookSpellBank.Pet))))
            or (_G.IsSpellKnownOrOverridesKnown and _G.IsSpellKnownOrOverridesKnown(spellID))
            or (_G.IsPlayerSpell and _G.IsPlayerSpell(spellID)) then
            cachedInterruptSpellID = spellID
            return spellID
        end
    end
    if _G.IsSpellKnownOrOverridesKnown and _G.IsSpellKnownOrOverridesKnown(119898) then
        cachedInterruptSpellID = 119898
        return 119898
    end
    return nil
end

ns.UpdatePlayerInterruptSpell = UpdatePlayerInterruptSpell

local function GetPlayerInterruptCooldownState()
    local spellID = cachedInterruptSpellID or UpdatePlayerInterruptSpell()
    if not spellID then return false, nil end

    -- 1. Try C_Spell.GetSpellCooldownDuration(spellID, true) first (12.0.1+ Native API)
    if C_Spell and C_Spell.GetSpellCooldownDuration then
        local success, durObj = ns.Utils.SafeCall(C_Spell.GetSpellCooldownDuration, spellID, true)
        if success and durObj and durObj.IsZero then
            local isZeroSuccess, isZero = ns.Utils.SafeCall(durObj.IsZero, durObj)
            if isZeroSuccess and isZero ~= nil then
                local isZeroSecret = (issecretvalue and issecretvalue(isZero)) or (canaccessvalue and not canaccessvalue(isZero))
                if isZeroSecret then
                    -- isZero is a SECRET boolean (true = 0 CD / Ready, false = on CD)
                    return nil, isZero
                else
                    return not isZero, nil
                end
            end
        end
    end

    -- 2. Fallback to C_Spell.GetSpellCooldown
    local startTime, duration, isEnabled
    if C_Spell and C_Spell.GetSpellCooldown then
        local success, info = ns.Utils.SafeCall(C_Spell.GetSpellCooldown, spellID)
        if success and info then
            startTime = info.startTime
            duration = info.duration
            isEnabled = info.isEnabled
        end
    elseif _G.GetSpellCooldown then
        local success, sT, dur, en = ns.Utils.SafeCall(_G.GetSpellCooldown, spellID)
        if success then
            startTime = sT
            duration = dur
            isEnabled = en
        end
    end

    if isEnabled == 0 or isEnabled == false then
        return false, nil
    end

    local isDurationSecret = (issecretvalue and issecretvalue(duration)) or (canaccessvalue and not canaccessvalue(duration))
    local isStartSecret = (issecretvalue and issecretvalue(startTime)) or (canaccessvalue and not canaccessvalue(startTime))
    if isDurationSecret or isStartSecret then
        return false, nil
    end

    if not duration or duration <= 1.5 or not startTime or startTime <= 0 then
        return false, nil
    end

    local curTime = _G.GetTime and _G.GetTime() or 0
    if curTime > 0 and startTime > 0 then
        local rem = (startTime + duration) - curTime
        return rem > 0.1, nil
    end

    return true, nil
end

ns.GetPlayerInterruptCooldownState = GetPlayerInterruptCooldownState

-- ----------------------------------------------------------------------------
-- 2. Update Logic
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- 2. Update Logic (Matching castbar_example.lua)
-- ----------------------------------------------------------------------------
-- ----------------------------------------------------------------------------
-- 2. Update Logic (Pure Combat-Safe durationObj Engine)
-- ----------------------------------------------------------------------------
local function OnCastbarUpdate(self, elapsed)
    if self.isInEditMode or self.isInterrupted then return end
    if not self.casting and not self.channeling then return end
    if not self.durationObj then return end

    if not self.SetTimerDuration then
        local total = self.durationObj:GetTotalDuration()
        local rem = self.durationObj:GetRemainingDuration()
        local isSecret = (issecretvalue and issecretvalue(total)) or (canaccessvalue and not canaccessvalue(total))
        if not isSecret and total and total > 0 then
            self.maxValue = total
            self.value = self.channeling and rem or (total - rem)
            self:SetMinMaxValues(0, total)
            self:SetValue(self.value)
        end
    end

    if self.isEmpower and ns.OnEmpowerUpdate then
        ns.OnEmpowerUpdate(self)
    end

    if self.TimeFS then
        self.timeThrottle = (self.timeThrottle or 0) + (elapsed or 0.016)
        if self.timeThrottle >= 0.05 then
            self.timeThrottle = 0
            local rem = self.durationObj:GetRemainingDuration()
            self.TimeFS:SetText(FormatDuration(rem))
        end
    end
end

function ns.UpdateCast(bar, unitOverride)
    if not bar then return end
    if bar.isInEditMode then return end

    local unit = unitOverride or bar.unit
    if not unit then return end

    local db = RoithiUI.db.profile.Castbar[bar.unit]
    if not db or not db.enabled then
        bar:Hide(); bar:SetScript("OnUpdate", nil)
        return
    end

    if not db.detached and not (InCombatLockdown and InCombatLockdown()) and ns.SetCastbarAttachment then
        ns.SetCastbarAttachment(bar.unit, true)
    end

    local name, text, texture, notInterruptible, castID
    local durationObj
    local isChannel = false
    local state = "cast"

    -- Check Channel / Empowered
    local chName, chText, chTexture, _, _, _, chNotInt, _, isEmpowered, numEmpowerStages = UnitChannelInfo(unit)
    if chName then
        name = chName
        text = chText
        texture = chTexture
        notInterruptible = chNotInt
        isChannel = true
        local isEmpoweredSecret = (ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(isEmpowered)) or (issecretvalue and issecretvalue(isEmpowered))
        local isNumStagesSecret = (ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(numEmpowerStages)) or (issecretvalue and issecretvalue(numEmpowerStages))
        local isEmp = (not isEmpoweredSecret and isEmpowered == true) or (not isNumStagesSecret and numEmpowerStages and numEmpowerStages > 0)
        state = isEmp and "empowered" or "channel"
        if isEmp then
            durationObj = UnitEmpoweredChannelDuration and UnitEmpoweredChannelDuration(unit, true)
            if not bar.isEmpower and ns.SetupEmpower then
                ns.SetupEmpower(bar)
            end
        else
            if bar.isEmpower and ns.StopEmpower then
                ns.StopEmpower(bar)
            end
            durationObj = UnitChannelDuration and UnitChannelDuration(unit)
        end
    else
        if bar.isEmpower and ns.StopEmpower then
            ns.StopEmpower(bar)
        end
        local cName, cText, cTexture, _, _, _, cID, cNotInt = UnitCastingInfo(unit)
        if cName then
            name = cName
            text = cText
            texture = cTexture
            castID = cID
            notInterruptible = cNotInt
            isChannel = false
            state = "cast"
            durationObj = UnitCastingDuration and UnitCastingDuration(unit)
        end
    end

    if not name or not durationObj then
        if bar.isEmpower and ns.StopEmpower then ns.StopEmpower(bar) end
        if not bar.isInterrupted and not bar.isInEditMode then
            bar.casting = false
            bar.channeling = false
            bar.durationObj = nil
            bar.castID = nil
            bar:Hide()
            bar:SetScript("OnUpdate", nil)
        end
        return
    end

    local totalSec = durationObj:GetTotalDuration()
    local remSec = durationObj:GetRemainingDuration()
    local isTotalSecret = (issecretvalue and issecretvalue(totalSec)) or (canaccessvalue and not canaccessvalue(totalSec)) or type(totalSec) ~= "number"
    local isRemSecret = (issecretvalue and issecretvalue(remSec)) or (canaccessvalue and not canaccessvalue(remSec)) or type(remSec) ~= "number"

    local curVal = 0
    if not isTotalSecret and not isRemSecret then
        if not totalSec or totalSec <= 0 then totalSec = 1 end
        curVal = isChannel and remSec or (totalSec - remSec)
        if curVal < 0 then curVal = 0 end
        if curVal > totalSec then curVal = totalSec end
    end

    bar.isInterrupted = false
    bar.casting = not isChannel
    bar.channeling = isChannel
    bar.value = curVal
    bar.maxValue = totalSec
    bar.durationObj = durationObj
    bar.castID = castID

    -- Visual Setup
    local colors = db.colors
    local shieldC = (colors and colors.shield) or { 0.5, 0.5, 0.5, 1 }
    local kickCDC = (colors and colors.interruptOnCD) or { 0.9, 0.5, 0.1, 1 }
    local normC = (colors and (colors[state] or colors.cast)) or { 1, 0.95, 0, 1 }

    local isKickOnCD, isKickZeroSecret
    if bar.unit ~= "player" and db.colorOnInterruptCD then
        isKickOnCD, isKickZeroSecret = GetPlayerInterruptCooldownState()
    end

    local isNotIntSecret = (issecretvalue and issecretvalue(notInterruptible)) or (canaccessvalue and not canaccessvalue(notInterruptible))
    local hasKickZeroSecret = (issecretvalue and issecretvalue(isKickZeroSecret)) or (canaccessvalue and not canaccessvalue(isKickZeroSecret))

    if db.showIcon then
        bar.Icon:Show(); bar.Icon:SetTexture(texture)
    else
        bar.Icon:Hide()
    end

    if bar.Spark and bar.Spark.Show then bar.Spark:Show() end

    local isSecretText = (issecretvalue and issecretvalue(text)) or (canaccessvalue and not canaccessvalue(text))
    if not isSecretText and text and string.len(text) > 22 then
        text = string.sub(text, 1, 22) .. "..."
    end
    if bar.Text then bar.Text:SetText(text) end

    -- Color Evaluation Pipeline (Pure Combat-Safe with C_CurveUtil)
    if (isNotIntSecret or hasKickZeroSecret) and C_CurveUtil and (C_CurveUtil.EvaluateColorValueFromBoolean or C_CurveUtil.EvaluateColorFromBoolean) then
        local rBase, gBase, bBase, aBase
        if hasKickZeroSecret then
            -- isKickZeroSecret: true = 0 CD (Ready) -> normC, false = active CD -> kickCDC
            if C_CurveUtil.EvaluateColorValueFromBoolean then
                rBase = C_CurveUtil.EvaluateColorValueFromBoolean(isKickZeroSecret, normC[1], kickCDC[1])
                gBase = C_CurveUtil.EvaluateColorValueFromBoolean(isKickZeroSecret, normC[2], kickCDC[2])
                bBase = C_CurveUtil.EvaluateColorValueFromBoolean(isKickZeroSecret, normC[3], kickCDC[3])
                aBase = C_CurveUtil.EvaluateColorValueFromBoolean(isKickZeroSecret, normC[4] or 1, kickCDC[4] or 1)
            else
                local baseObj = C_CurveUtil.EvaluateColorFromBoolean(isKickZeroSecret, _G.CreateColor(normC[1], normC[2], normC[3], normC[4] or 1), _G.CreateColor(kickCDC[1], kickCDC[2], kickCDC[3], kickCDC[4] or 1))
                rBase, gBase, bBase, aBase = baseObj:GetRGBA()
            end
        else
            local baseC = (isKickOnCD == true) and kickCDC or normC
            rBase, gBase, bBase, aBase = baseC[1], baseC[2], baseC[3], baseC[4] or 1
        end

        local rFinal, gFinal, bFinal, aFinal
        if isNotIntSecret then
            -- notInterruptible: true = shielded -> shieldC, false = kickable -> base color
            if C_CurveUtil.EvaluateColorValueFromBoolean then
                rFinal = C_CurveUtil.EvaluateColorValueFromBoolean(notInterruptible, shieldC[1], rBase)
                gFinal = C_CurveUtil.EvaluateColorValueFromBoolean(notInterruptible, shieldC[2], gBase)
                bFinal = C_CurveUtil.EvaluateColorValueFromBoolean(notInterruptible, shieldC[3], bBase)
                aFinal = C_CurveUtil.EvaluateColorValueFromBoolean(notInterruptible, shieldC[4] or 1, aBase)
            else
                local finalObj = C_CurveUtil.EvaluateColorFromBoolean(notInterruptible, _G.CreateColor(shieldC[1], shieldC[2], shieldC[3], shieldC[4] or 1), _G.CreateColor(rBase, gBase, bBase, aBase))
                rFinal, gFinal, bFinal, aFinal = finalObj:GetRGBA()
            end
        elseif notInterruptible == true then
            rFinal, gFinal, bFinal, aFinal = shieldC[1], shieldC[2], shieldC[3], shieldC[4] or 1
        else
            rFinal, gFinal, bFinal, aFinal = rBase, gBase, bBase, aBase
        end

        if state == "channel" then
            bar:SetReverseFill(true)
            bar:SetStatusBarColor(0, 0, 0, 1)
            if bar.Background then
                if bar.Background.SetColorTexture then
                    bar.Background:SetColorTexture(rFinal, gFinal, bFinal, aFinal)
                elseif bar.Background.SetVertexColor then
                    bar.Background:SetVertexColor(rFinal, gFinal, bFinal, aFinal)
                end
            end
        else
            bar:SetReverseFill(false)
            bar:SetStatusBarColor(rFinal, gFinal, bFinal, aFinal)
            if bar.Background then bar.Background:SetColorTexture(0.05, 0.05, 0.05, 0.85) end
        end
    else
        local isShield = (not isNotIntSecret and notInterruptible == true)
        local baseC = (isKickOnCD == true) and kickCDC or normC
        local c = isShield and shieldC or baseC

        if state == "channel" then
            bar:SetReverseFill(true)
            bar:SetStatusBarColor(0, 0, 0, 1)
            if bar.Background then bar.Background:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
        else
            bar:SetReverseFill(false)
            bar:SetStatusBarColor(c[1], c[2], c[3], c[4] or 1)
            if bar.Background then bar.Background:SetColorTexture(0.05, 0.05, 0.05, 0.85) end
        end
    end

    -- Latency Ping Bar
    if bar.Latency then
        if not isTotalSecret and totalSec and totalSec > 0 then
            local latencySec = GetSafeLatency()
            if latencySec > 0 then
                local barW = bar.GetWidth and bar:GetWidth()
                if not barW or (issecretvalue and issecretvalue(barW)) then barW = (db and db.width) or 200 end
                local width = barW * (latencySec / totalSec)
                if width > barW then width = barW end
                bar.Latency:SetWidth(width)
                bar.Latency:SetHeight(bar:GetHeight())
                bar.Latency:ClearAllPoints()
                if isChannel then
                    bar.Latency:SetPoint("LEFT", bar, "LEFT", 0, 0)
                else
                    bar.Latency:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
                end
                bar.Latency:Show()
            else
                bar.Latency:Hide()
            end
        else
            bar.Latency:Hide()
        end
    end

    if bar.SetTimerDuration then
        local dir = isChannel and (_G.Enum and _G.Enum.StatusBarTimerDirection and _G.Enum.StatusBarTimerDirection.RemainingTime or 1) or (_G.Enum and _G.Enum.StatusBarTimerDirection and _G.Enum.StatusBarTimerDirection.ElapsedTime or 0)
        local interp = _G.Enum and _G.Enum.StatusBarInterpolation and _G.Enum.StatusBarInterpolation.Immediate or 0
        bar:SetTimerDuration(durationObj, interp, dir)
    elseif not isTotalSecret then
        bar:SetMinMaxValues(0, totalSec)
        bar:SetValue(curVal)
    end

    if bar.TimeFS then
        bar.TimeFS:SetText(FormatDuration(remSec))
    end

    bar:SetScript("OnUpdate", OnCastbarUpdate)
    bar:Show()
end

function ns.HandleInterrupt(bar)
    if bar.isEmpower then ns.StopEmpower(bar) end

    -- 1. Visual Updates FIRST (Ensure Text/Color always apply)
    bar.Text:SetText(L["INTERRUPTED"] or "INTERRUPTED"); bar.Spark:Hide()

    local cbDB = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Castbar and RoithiUI.db.profile.Castbar[bar.unit]
    local c = cbDB and cbDB.colors and cbDB.colors.interrupted
    if bar.Background and c then
        bar.Background:SetColorTexture(c[1], c[2], c[3], c[4])
        -- Fix V3: Visual Mask (Foreground == Background) to hide filling
        bar:SetStatusBarColor(c[1], c[2], c[3], c[4])
    end


    -- 2. Freeze progress
    bar.isInterrupted = true; bar:SetScript("OnUpdate", nil)
    local frozenVal = bar:GetValue()
    bar:SetValue(frozenVal) -- Explicitly freeze visual state

    -- 4. Vanish after 1 second
    C_Timer.After(1.0, function()
        -- Only hide if we are STILL interrupted (didn't start a new cast)
        -- and not in Edit Mode
        if bar.isInterrupted and not bar.isInEditMode then
            bar.isInterrupted = false
            bar:Hide()
        end
    end)
end
