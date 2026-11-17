local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI", true)
local ColorPickerFrame = _G.ColorPickerFrame

local function GetCastbarDB(unit)
    if not RoithiUI.db.profile.Castbar then RoithiUI.db.profile.Castbar = {} end
    if not RoithiUI.db.profile.Castbar[unit] then RoithiUI.db.profile.Castbar[unit] = {} end
    return RoithiUI.db.profile.Castbar[unit]
end

local UpdateBar

local function UpdateCastbar(unit)
    if UpdateBar then UpdateBar(unit) end
    if ns.UpdateCast and ns.bars and ns.bars[unit] then
        ns.UpdateCast(ns.bars[unit])
    end
end

local nonBossUnits = { "player", "target", "targettarget", "focus", "focustarget", "pet" }
local bossUnits    = { "boss1", "boss2", "boss3", "boss4", "boss5" }

local castbarLabels = {
    player       = L["Player Castbar"],
    target       = L["Target Castbar"],
    targettarget = L["Target of Target Castbar"],
    focus        = L["Focus Castbar"],
    focustarget  = L["Focus Target Castbar"],
    pet          = L["Pet Castbar"],
    boss1        = L["Boss 1 Castbar"],
    boss2        = L["Boss 2 Castbar"],
    boss3        = L["Boss 3 Castbar"],
    boss4        = L["Boss 4 Castbar"],
    boss5        = L["Boss 5 Castbar"],
}

--- Build one castbar settings group for a given uKey
local function BuildCastbarGroup(uKey, orderIdx)
    return {
        type = "group",
        name = castbarLabels[uKey] or (uKey .. " Castbar"),
        order = orderIdx,
        args = {
            enabled = {
                type = "toggle",
                name = L["Enable Castbar"],
                order = 1,
                scope = "both",
                get = function() return GetCastbarDB(uKey).enabled ~= false end,
                set = function(_, v)
                    GetCastbarDB(uKey).enabled = v
                    UpdateCastbar(uKey)
                    if ns.UpdateBlizzardVisibility then
                        ns.UpdateBlizzardVisibility()
                    end
                end,
            },
            detached = {
                type = "toggle",
                name = L["Detach (Move in Edit Mode)"],
                order = 2,
                scope = "both",
                get = function() return GetCastbarDB(uKey).detached == true end,
                set = function(_, v)
                    local db = GetCastbarDB(uKey)
                    if v and not db.detached then
                        local bar = ns.bars and ns.bars[uKey]
                        if bar then
                            local cX, cY = bar:GetCenter()
                            if cX and cY then
                                local screenWidth, screenHeight = UIParent:GetSize()
                                db.point = "CENTER"
                                db.x = math.floor(cX - (screenWidth / 2) + 0.5)
                                db.y = math.floor(cY - (screenHeight / 2) + 0.5)
                            else
                                db.point = "CENTER"
                                db.x = 0
                                db.y = 0
                            end
                            if ns.ClampCastbarCoordinates then
                                local pt, cx, cy = ns.ClampCastbarCoordinates(bar, db.point, db.x, db.y, db)
                                db.point = pt
                                db.x = cx
                                db.y = cy
                            end
                        end
                    end
                    db.detached = v
                    UpdateBar(uKey)
                end,
            },
            width = {
                type = "range",
                name = L["Width"],
                order = 3,
                min = 50, max = 600, step = 1,
                scope = "both",
                get = function() return GetCastbarDB(uKey).width or 250 end,
                set = function(_, v)
                    GetCastbarDB(uKey).width = v
                    UpdateCastbar(uKey)
                end,
            },
            height = {
                type = "range",
                name = L["Height"],
                order = 4,
                min = 10, max = 80, step = 1,
                scope = "both",
                get = function() return GetCastbarDB(uKey).height or 25 end,
                set = function(_, v)
                    GetCastbarDB(uKey).height = v
                    UpdateCastbar(uKey)
                end,
            },
            showIcon = {
                type = "toggle",
                name = L["Show Spell Icon"],
                order = 5,
                scope = "both",
                get = function() return GetCastbarDB(uKey).showIcon ~= false end,
                set = function(_, v)
                    GetCastbarDB(uKey).showIcon = v
                    UpdateCastbar(uKey)
                end,
            },
            fontSize = {
                type = "range",
                name = L["Font Size"],
                order = 6,
                min = 8, max = 32, step = 1,
                scope = "ace",
                get = function() return GetCastbarDB(uKey).fontSize or 12 end,
                set = function(_, v)
                    GetCastbarDB(uKey).fontSize = v
                    UpdateCastbar(uKey)
                end,
            },
            font = {
                type = "select",
                dialogControl = "LSM30_Font",
                name = L["Font"] or "Font",
                order = 6.1,
                scope = "ace",
                values = function()
                    local LSM3 = LibStub and LibStub("LibSharedMedia-3.0", true)
                    return (LSM3 and LSM3:HashTable("font")) or (_G.AceGUIWidgetLSMlists and _G.AceGUIWidgetLSMlists.font) or {}
                end,
                get = function()
                    local db = GetCastbarDB(uKey)
                    local general = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General
                    return db.font or (general and general.castbarFont) or (general and general.font) or "Roithi Thick"
                end,
                set = function(_, v)
                    GetCastbarDB(uKey).font = v
                    UpdateCastbar(uKey)
                end,
            },
            fontOutline = {
                type = "select",
                name = L["Font Outline"] or "Font Outline",
                order = 6.2,
                scope = "ace",
                values = {
                    ["NONE"] = L["None"] or "None",
                    ["OUTLINE"] = L["Outline"] or "Outline",
                    ["THICKOUTLINE"] = L["Thick Outline"] or "Thick Outline",
                    ["MONOCHROME"] = "MONOCHROME",
                },
                get = function()
                    local db = GetCastbarDB(uKey)
                    local general = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General
                    return db.fontOutline or (general and general.fontOutline) or "OUTLINE"
                end,
                set = function(_, v)
                    GetCastbarDB(uKey).fontOutline = v
                    UpdateCastbar(uKey)
                end,
            },
            colorOnInterruptCD = (uKey ~= "player") and {
                type = "toggle",
                name = L["Color when Interrupt on Cooldown"],
                desc = L["Change the castbar color if the cast is interruptible but your interrupt ability is currently on cooldown."],
                order = 7,
                scope = "both",
                get = function() return GetCastbarDB(uKey).colorOnInterruptCD == true end,
                set = function(_, v)
                    GetCastbarDB(uKey).colorOnInterruptCD = v
                    UpdateCastbar(uKey)
                end,
            } or nil,
            colorsGroup = {
                type = "group",
                name = L["Colors"],
                order = 10,
                inline = true,
                scope = "ace",
                args = {
                    castColor = {
                        type = "color",
                        name = L["Cast Color"],
                        order = 1,
                        hasAlpha = true,
                        get = function()
                            local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.cast or { 1, 1, 0, 1 }
                            return c[1], c[2], c[3], c[4] or 1
                        end,
                        set = function(_, r, g, b, a)
                            local db = GetCastbarDB(uKey)
                            if not db.colors then db.colors = {} end
                            db.colors.cast = { r, g, b, a }
                            UpdateCastbar(uKey)
                        end,
                    },
                    channelColor = {
                        type = "color",
                        name = L["Channel Color"],
                        order = 2,
                        hasAlpha = true,
                        get = function()
                            local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.channel or { 0, 0.98, 1, 1 }
                            return c[1], c[2], c[3], c[4] or 1
                        end,
                        set = function(_, r, g, b, a)
                            local db = GetCastbarDB(uKey)
                            if not db.colors then db.colors = {} end
                            db.colors.channel = { r, g, b, a }
                            UpdateCastbar(uKey)
                        end,
                    },
                    interruptedColor = {
                        type = "color",
                        name = L["Interrupted Color"],
                        order = 3,
                        hasAlpha = true,
                        get = function()
                            local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.interrupted or { 1, 0, 0, 1 }
                            return c[1], c[2], c[3], c[4] or 1
                        end,
                        set = function(_, r, g, b, a)
                            local db = GetCastbarDB(uKey)
                            if not db.colors then db.colors = {} end
                            db.colors.interrupted = { r, g, b, a }
                            UpdateCastbar(uKey)
                        end,
                    },
                    shieldColor = {
                        type = "color",
                        name = L["Shield Color"],
                        order = 4,
                        hasAlpha = true,
                        get = function()
                            local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.shield or { 0.5, 0.5, 0.5, 1 }
                            return c[1], c[2], c[3], c[4] or 1
                        end,
                        set = function(_, r, g, b, a)
                            local db = GetCastbarDB(uKey)
                            if not db.colors then db.colors = {} end
                            db.colors.shield = { r, g, b, a }
                            UpdateCastbar(uKey)
                        end,
                    },
                    interruptOnCDColor = (uKey ~= "player") and {
                        type = "color",
                        name = L["Interrupt on Cooldown Color"],
                        order = 5,
                        hasAlpha = true,
                        get = function()
                            local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.interruptOnCD or { 0.9, 0.5, 0.1, 1 }
                            return c[1], c[2], c[3], c[4] or 1
                        end,
                        set = function(_, r, g, b, a)
                            local db = GetCastbarDB(uKey)
                            if not db.colors then db.colors = {} end
                            db.colors.interruptOnCD = { r, g, b, a }
                            UpdateCastbar(uKey)
                        end,
                    } or nil,
                    empowerGroup = {
                        type = "group",
                        name = L["Empower Stage Colors"],
                        order = 6,
                        inline = true,
                        scope = "ace",
                        args = {
                            empower1 = {
                                type = "color",
                                name = " ",
                                desc = L["Empower Stage 1"],
                                order = 1,
                                hasAlpha = true,
                                width = 0.25,
                                get = function()
                                    local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.empower1 or { 0.8, 0.5, 0.1, 1 }
                                    return c[1], c[2], c[3], c[4] or 1
                                end,
                                set = function(_, r, g, b, a)
                                    local db = GetCastbarDB(uKey)
                                    if not db.colors then db.colors = {} end
                                    db.colors.empower1 = { r, g, b, a }
                                    UpdateCastbar(uKey)
                                end,
                            },
                            empower2 = {
                                type = "color",
                                name = " ",
                                desc = L["Empower Stage 2"],
                                order = 2,
                                hasAlpha = true,
                                width = 0.25,
                                get = function()
                                    local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.empower2 or { 0.9, 0.9, 0.2, 1 }
                                    return c[1], c[2], c[3], c[4] or 1
                                end,
                                set = function(_, r, g, b, a)
                                    local db = GetCastbarDB(uKey)
                                    if not db.colors then db.colors = {} end
                                    db.colors.empower2 = { r, g, b, a }
                                    UpdateCastbar(uKey)
                                end,
                            },
                            empower3 = {
                                type = "color",
                                name = " ",
                                desc = L["Empower Stage 3"],
                                order = 3,
                                hasAlpha = true,
                                width = 0.25,
                                get = function()
                                    local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.empower3 or { 0.2, 0.7, 0.1, 1 }
                                    return c[1], c[2], c[3], c[4] or 1
                                end,
                                set = function(_, r, g, b, a)
                                    local db = GetCastbarDB(uKey)
                                    if not db.colors then db.colors = {} end
                                    db.colors.empower3 = { r, g, b, a }
                                    UpdateCastbar(uKey)
                                end,
                            },
                            empower4 = {
                                type = "color",
                                name = " ",
                                desc = L["Empower Stage 4"],
                                order = 4,
                                hasAlpha = true,
                                width = 0.25,
                                get = function()
                                    local c = GetCastbarDB(uKey).colors and GetCastbarDB(uKey).colors.empower4 or { 0.6, 0.2, 0.8, 1 }
                                    return c[1], c[2], c[3], c[4] or 1
                                end,
                                set = function(_, r, g, b, a)
                                    local db = GetCastbarDB(uKey)
                                    if not db.colors then db.colors = {} end
                                    db.colors.empower4 = { r, g, b, a }
                                    UpdateCastbar(uKey)
                                end,
                            },
                        },
                    },
                },
            },
            quickLinks = {
                type = "group",
                name = L["Quick Links"],
                inline = true,
                order = 999,
                args = {
                    unitframe = {
                        type = "execute",
                        name = L["> Unit Frames"],
                        order = 1,
                        func = function() LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "combat", "unitframes", uKey) end,
                    },
                    auras = {
                        type = "execute",
                        name = L["> Auras"],
                        order = 2,
                        func = function()
                            local isBoss = uKey:match("^boss%d$")
                            if isBoss then
                                LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "combat", "auras", "units", "bossFrames", uKey)
                            else
                                LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "combat", "auras", "units", uKey)
                            end
                        end,
                    },
                }
            },
        }
    }
end

local castbarOptionsArgs = {}

for idx, uKey in ipairs(nonBossUnits) do
    castbarOptionsArgs[uKey] = BuildCastbarGroup(uKey, idx)
end

-- Boss castbars grouped under a single parent at the bottom
castbarOptionsArgs.bosses = {
    type = "group",
    name = L["Boss Castbars"],
    order = 99,
    args = {}
}
for idx, uKey in ipairs(bossUnits) do
    castbarOptionsArgs.bosses.args[uKey] = BuildCastbarGroup(uKey, idx)
end

ns.GetCastbarOptions = function()
    return castbarOptionsArgs
end


local castbarSchema = {
    name = L["Castbars"],
    order = 3,
    options = castbarOptionsArgs,
}

if ns.OptionsEngine then
    ns.OptionsEngine:RegisterModuleOptions("castbars", castbarSchema)
end

-- ============================================================================
-- EDIT MODE (LIBEDITMODE) CONFIGURATION FOR CASTBARS
-- Single Source of Truth - Moved from Config/LEMConfig/
-- ============================================================================

local LEM = LibStub("LibEditMode-Roithi", true)

if LEM and not LEM.SettingType.ColorRow then
    LEM.SettingType.ColorRow = "colorrow"

    local function onRowSwatchClick(swatch)
        local parent = swatch:GetParent()
        local idx = swatch.swatchIndex
        local colorInfo = parent.colorInfos and parent.colorInfos[idx]
        if colorInfo then
            ColorPickerFrame:SetupColorPickerAndShow(colorInfo)
        end
    end

    local colorRowMixin = {}
    function colorRowMixin:Setup(data)
        self.setting = data
        self.Label:SetText(data.name or "Empower")
        self.colorInfos = {}
        self:Show()
        self:Refresh()

        local layoutName = LEM:GetActiveLayoutName()
        for i = 1, 4 do
            local swatch = self.Swatches[i]
            local item = data.colors and data.colors[i]
            if item and swatch then
                swatch:Show()
                local val = item.get and item.get(layoutName) or CreateColor(1, 1, 1, 1)
                local r, g, b, a = val:GetRGBA()

                local function onColorChanged()
                    local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                    local na = item.hasOpacity and ColorPickerFrame:GetColorAlpha() or 1
                    local newColor = CreateColor(nr, ng, nb, na)
                    if item.set then item.set(layoutName, newColor, false) end
                    swatch:SetColorRGB(nr, ng, nb)
                end

                self.colorInfos[i] = {
                    swatchFunc = onColorChanged,
                    opacityFunc = onColorChanged,
                    cancelFunc = onColorChanged,
                    r = r, g = g, b = b, opacity = a,
                    hasOpacity = item.hasOpacity ~= false,
                }
                swatch:SetColorRGB(r, g, b)
            elseif swatch then
                swatch:Hide()
            end
        end
    end

    function colorRowMixin:Refresh()
        local data = self.setting
        if not data then return end
        if type(data.hidden) == "function" then
            self:SetShown(not data.hidden(LEM:GetActiveLayoutName()))
        else
            self:SetShown(not data.hidden)
        end
    end

    LEM.internal:CreatePool(LEM.SettingType.ColorRow, function()
        local frame = CreateFrame("Frame", nil, UIParent, "ResizeLayoutFrame")
        frame.fixedHeight = 32
        frame:Hide()

        local Label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
        Label:SetPoint("LEFT")
        Label:SetSize(100, 32)
        Label:SetJustifyH("LEFT")
        frame.Label = Label

        frame.Swatches = {}
        local prev = Label
        for i = 1, 4 do
            local swatch = CreateFrame("Button", nil, frame, "ColorSwatchTemplate")
            swatch:SetSize(24, 24)
            swatch:SetPoint("LEFT", prev, "RIGHT", i == 1 and 5 or 6, 0)
            swatch.swatchIndex = i
            swatch:SetScript("OnClick", onRowSwatchClick)
            frame.Swatches[i] = swatch
            prev = swatch
        end

        return Mixin(frame, colorRowMixin)
    end, function(_, frame)
        frame:Hide()
        frame.layoutIndex = nil
    end)
end

function UpdateBar(unit)
    local db = RoithiUI.db.profile.Castbar and RoithiUI.db.profile.Castbar[unit]
    local bar = ns.bars and ns.bars[unit]
    if not bar or not db then return end

    local finalWidth = db.width or 200
    local finalHeight = db.height or 20
    local iconScale = db.iconScale or 1.0
    local iconSize = finalHeight * iconScale

    if db.detached then
        if bar.SetParent and UIParent then bar:SetParent(UIParent) end
        if bar.SetMovable then bar:SetMovable(true) end
        if bar.SetClampedToScreen then bar:SetClampedToScreen(true) end
        local iconExtra = (db.showIcon ~= false) and iconSize or 0
        if bar.SetClampRectInsets then bar:SetClampRectInsets(-iconExtra - 5, 0, 0, 0) end

        local point, x, y = db.point or "CENTER", db.x or 0, db.y or 0
        if ns.ClampCastbarCoordinates then
            point, x, y = ns.ClampCastbarCoordinates(bar, point, x, y, db)
            db.point = point
            db.x = x
            db.y = y
        end

        if bar.ClearAllPoints then bar:ClearAllPoints() end
        if bar.SetPoint and UIParent then bar:SetPoint(point, UIParent, point, x, y) end
    else
        if ns.SetCastbarAttachment then
            ns.SetCastbarAttachment(unit, true)
        end

        local UF = RoithiUI:GetModule("UnitFrames") --[[@as UF]]
        ---@diagnostic disable-next-line: undefined-field
        local uFrame = UF and UF.units and UF.units[unit]
        if uFrame and uFrame.GetWidth then
            finalWidth = uFrame:GetWidth()
            if db.showIcon ~= false then
                finalWidth = finalWidth - iconSize
                if finalWidth < 1 then finalWidth = 1 end
            end
        end
        local AL = ns.AttachmentLogic
        if AL and AL.GlobalLayoutRefresh then AL:GlobalLayoutRefresh(unit) end
    end

    if bar.SetSize then bar:SetSize(finalWidth, finalHeight) end

    if db.showIcon ~= false and bar.Icon then
        if bar.Icon.Show then bar.Icon:Show() end
        if bar.Icon.SetSize then bar.Icon:SetSize(iconSize, iconSize) end
        if bar.isInEditMode and bar.Icon.SetTexture then bar.Icon:SetTexture(136243) end
    elseif bar.Icon then
        if bar.Icon.Hide then bar.Icon:Hide() end
    end

    if bar.Spark and bar.Spark.SetSize then bar.Spark:SetSize(20, finalHeight * 2.2) end

    -- Real-time Media Update
    if ns.UpdateCastBarMedia then
        ns.UpdateCastBarMedia(bar)
    end

    -- Real-time Edit Mode Color & Preview Update
    if bar.isInEditMode then
        local c = db.colors and db.colors.cast or { 1, 1, 0, 1 }
        bar:SetStatusBarColor(c[1], c[2], c[3], c[4] or 1)
        if LEM and LEM.RefreshFrame then
            LEM:RefreshFrame(bar)
        end
    end
end
ns.UpdateBar = UpdateBar

local colorSectionsExpanded = {}

function ns.ApplyLEMCastbarConfiguration(bar, unit)
    if not LEM then return end

    local function GetSettings()
        local db = GetCastbarDB(unit)
        local settings = {
            {
                name = L["Detached"],
                kind = LEM.SettingType.Checkbox,
                default = false,
                get = function() return db.detached end,
                set = function(_, value)
                    if value == true and not db.detached then
                        if bar then
                            local cX, cY = bar:GetCenter()
                            if cX and cY then
                                local screenWidth, screenHeight = UIParent:GetSize()
                                db.point = "CENTER"
                                db.x = math.floor(cX - (screenWidth / 2) + 0.5)
                                db.y = math.floor(cY - (screenHeight / 2) + 0.5)
                            else
                                db.point = "CENTER"
                                db.x = 0
                                db.y = 0
                            end
                            if ns.ClampCastbarCoordinates then
                                local pt, cx, cy = ns.ClampCastbarCoordinates(bar, db.point, db.x, db.y, db)
                                db.point = pt
                                db.x = cx
                                db.y = cy
                            end
                        end
                    end
                    db.detached = value
                    UpdateBar(unit)
                    LEM:AddFrameSettings(bar, GetSettings())
                    LEM:RefreshFrameSettings(bar)
                end,
            },
        }

        if db.detached then
            table.insert(settings, {
                name = L["Width"],
                kind = LEM.SettingType.Slider,
                default = 200,
                minValue = 50,
                maxValue = 600,
                valueStep = 1,
                get = function() return db.width or 200 end,
                set = function(_, value)
                    db.width = value
                    UpdateBar(unit)
                end,
                formatter = function(v) return string.format("%.1f", v) end,
            })

            table.insert(settings, {
                name = L["X Position"],
                kind = LEM.SettingType.Slider,
                default = 0,
                minValue = -2500,
                maxValue = 2500,
                valueStep = 1,
                get = function() return db.x or 0 end,
                set = function(_, value)
                    db.x = value
                    UpdateBar(unit)
                end,
                formatter = function(v) return string.format("%.1f", v) end,
            })

            table.insert(settings, {
                name = L["Y Position"],
                kind = LEM.SettingType.Slider,
                default = 0,
                minValue = -1500,
                maxValue = 1500,
                valueStep = 1,
                get = function() return db.y or 0 end,
                set = function(_, value)
                    db.y = value
                    UpdateBar(unit)
                end,
                formatter = function(v) return string.format("%.1f", v) end,
            })
        end

        table.insert(settings, {
            name = L["Height"],
            kind = LEM.SettingType.Slider,
            default = 20,
            minValue = 10,
            maxValue = 100,
            valueStep = 1,
            get = function() return db.height or 20 end,
            set = function(_, value)
                db.height = value
                UpdateBar(unit)
            end,
            formatter = function(v) return string.format("%.1f", v) end,
        })

        table.insert(settings, {
            name = L["Font Size"],
            kind = LEM.SettingType.Slider,
            defaultValue = 12,
            minValue = 8,
            maxValue = 32,
            valueStep = 1,
            get = function() return db.fontSize or 12 end,
            set = function(_, value)
                db.fontSize = value
                UpdateBar(unit)
            end,
        })

        table.insert(settings, {
            name = L["Show Icon"],
            kind = LEM.SettingType.Checkbox,
            default = true,
            get = function() return db.showIcon ~= false end,
            set = function(_, value)
                db.showIcon = value
                UpdateBar(unit)
                if LEM then
                    LEM:AddFrameSettings(bar, GetSettings())
                    LEM:RefreshFrameSettings(bar)
                end
            end,
        })

        if db.showIcon ~= false then
            table.insert(settings, {
                name = L["Icon Scale"],
                kind = LEM.SettingType.Slider,
                default = 1.0,
                minValue = 0.5,
                maxValue = 2.5,
                valueStep = 0.05,
                get = function() return db.iconScale or 1.0 end,
                set = function(_, value)
                    db.iconScale = value
                    UpdateBar(unit)
                end,
                formatter = function(v) return string.format("%.2f", v) end,
            })
        end

        if unit ~= "player" then
            table.insert(settings, {
                name = L["Color when Interrupt on Cooldown"] or "Color when Interrupt on Cooldown",
                kind = LEM.SettingType.Checkbox,
                default = false,
                get = function() return db.colorOnInterruptCD == true end,
                set = function(_, value)
                    db.colorOnInterruptCD = value
                    UpdateBar(unit)
                end,
            })
        end

        table.insert(settings, { kind = LEM.SettingType.Divider })

        table.insert(settings, {
            name = L["Colors"],
            expandedLabel = L["Collapse colors"],
            collapsedLabel = L["Expand colors"],
            kind = LEM.SettingType.Expander,
            default = false,
            get = function() return colorSectionsExpanded[unit] end,
            set = function(_, value)
                colorSectionsExpanded[unit] = value
                LEM:AddFrameSettings(bar, GetSettings())
                LEM:RefreshFrameSettings(bar)
            end,
        })

        if colorSectionsExpanded[unit] then
            local colorKeys = {
                { key = "cast",        name = L["Cast"] },
                { key = "channel",     name = L["Channel"] },
                { key = "interrupted", name = L["Interrupted"] },
                { key = "shield",      name = L["Shield"] },
            }
            if unit ~= "player" then
                table.insert(colorKeys, { key = "interruptOnCD", name = L["Interrupt on CD"] or "Interrupt on CD" })
            end

            for _, info in ipairs(colorKeys) do
                table.insert(settings, {
                    name = info.name,
                    kind = LEM.SettingType.ColorPicker,
                    hasOpacity = true,
                    get = function()
                        local c = db.colors and db.colors[info.key] or { 1, 1, 1, 1 }
                        return CreateColor(c[1], c[2], c[3], c[4] or 1)
                    end,
                    set = function(_, color)
                        local r, g, b, a = color:GetRGBA()
                        if not db.colors then db.colors = {} end
                        db.colors[info.key] = { r, g, b, a }
                        if bar.isInEditMode and info.key == "cast" then
                            bar:SetStatusBarColor(r, g, b, 1)
                        end
                        UpdateBar(unit)
                    end,
                })
            end

            local empowerRow = {
                name = L["Empower"],
                kind = LEM.SettingType.ColorRow,
                colors = {}
            }
            for i = 1, 4 do
                local key = "empower" .. i
                table.insert(empowerRow.colors, {
                    hasOpacity = true,
                    get = function()
                        local c = db.colors and db.colors[key] or { 1, 1, 1, 1 }
                        return CreateColor(c[1], c[2], c[3], c[4] or 1)
                    end,
                    set = function(_, color)
                        local r, g, b, a = color:GetRGBA()
                        if not db.colors then db.colors = {} end
                        db.colors[key] = { r, g, b, a }
                        UpdateBar(unit)
                    end,
                })
            end
            table.insert(settings, empowerRow)
        end

        return settings
    end

    LEM:AddFrameSettings(bar, GetSettings())
    bar.extraButtons = nil
    LEM:AddFrameSettingsButtons(bar, {
        {
            text = L["Open Full Settings"],
            click = function()
                if RoithiUI and RoithiUI.OpenSettings then
                    if unit and unit:match("^boss%d$") then
                        RoithiUI:OpenSettings("castbars", "bosses", unit)
                    else
                        RoithiUI:OpenSettings("castbars", unit)
                    end
                elseif LibStub("AceConfigDialog-3.0") then
                    if unit and unit:match("^boss%d$") then
                        LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "combat", "castbars", "bosses", unit)
                    else
                        LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "combat", "castbars", unit)
                    end
                    LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
                end
            end
        }
    })
end

function ns.InitializeCastbarConfig()
    if not ns.bars or not LEM then return end
    if ns.castbarConfigInitialized then return end
    ns.castbarConfigInitialized = true

    for unit, bar in pairs(ns.bars) do
        bar.editModeName = "Roithi " .. unit:gsub("^%l", string.upper) .. " Castbar"

        local defCB = ns.Defaults.profile.Castbar[unit]
        local defaults = { point = defCB.point, x = defCB.x, y = defCB.y }

        local function OnPositionChanged(movedBar, _, point, x, y)
            local posDB = GetCastbarDB(unit)
            if not posDB.detached then
                if ns.SetCastbarAttachment then
                    ns.SetCastbarAttachment(unit, true)
                end
                if LEM and LEM.RefreshFrameSettings then
                    LEM:RefreshFrameSettings(movedBar)
                end
                return
            end

            x = math.floor(x * 100 + 0.5) / 100
            y = math.floor(y * 100 + 0.5) / 100

            if ns.ClampCastbarCoordinates then
                point, x, y = ns.ClampCastbarCoordinates(movedBar, point, x, y, posDB)
            end

            posDB.point = point
            posDB.x = x
            posDB.y = y

            movedBar:ClearAllPoints()
            movedBar:SetPoint(point, UIParent, point, x, y)
            if LEM and LEM.RefreshFrameSettings then
                LEM:RefreshFrameSettings(movedBar)
            end
        end

        LEM:AddFrame(bar, OnPositionChanged, defaults)
        ns.ApplyLEMCastbarConfiguration(bar, unit)
        UpdateBar(unit)
    end

    if LEM and LEM.IsInEditMode and LEM:IsInEditMode() and ns.ForceCastbarsOnScreen then
        ns.ForceCastbarsOnScreen()
    end
end

if LEM then
    local function ForceCastbarsOnScreen()
        if not ns.bars then return end
        for unit, bar in pairs(ns.bars) do
            local db = GetCastbarDB(unit)
            if db and db.enabled ~= false then
                bar.isInEditMode = true
                bar.isInterrupted = false
                bar.casting = false
                bar.channeling = false
                bar.durationObj = nil
                bar.castID = nil
                if bar.SetScript then bar:SetScript("OnUpdate", nil) end

                -- Apply base sizing and styling
                UpdateBar(unit)

                -- Ensure coordinates are valid and on screen
                local defCB = ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Castbar and ns.Defaults.profile.Castbar[unit]
                local defPoint = (defCB and defCB.point) or "CENTER"
                local defX = (defCB and defCB.x) or 0
                local defY = (defCB and defCB.y) or 0

                local point = db.point or defPoint
                local x = db.x or defX
                local y = db.y or defY

                if ns.ClampCastbarCoordinates then
                    point, x, y = ns.ClampCastbarCoordinates(bar, point, x, y, db)
                end
                db.point = point
                db.x = x
                db.y = y

                -- FORCE ON SCREEN: If attached frame is hidden/missing, fallback to UIParent on screen
                local isAttached = not db.detached
                local UF = RoithiUI and RoithiUI.GetModule and RoithiUI:GetModule("UnitFrames", true)
                local uFrame = UF and UF.units and UF.units[unit]
                if isAttached and uFrame and uFrame:IsShown() then
                    if ns.SetCastbarAttachment then
                        ns.SetCastbarAttachment(unit, true)
                    end
                else
                    bar:SetParent(UIParent)
                    bar:ClearAllPoints()
                    bar:SetPoint(point, UIParent, point, x, y)
                end

                if bar.SetFrameStrata then bar:SetFrameStrata("MEDIUM") end
                local curLevel = (bar.GetFrameLevel and bar:GetFrameLevel()) or 20
                if curLevel < 30 and bar.SetFrameLevel then bar:SetFrameLevel(30) end
                if bar.SetMovable then bar:SetMovable(true) end
                if bar.SetClampedToScreen then bar:SetClampedToScreen(true) end

                -- Force visibility and visual preview
                if bar.SetAlpha then bar:SetAlpha(1) end
                if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
                if bar.SetValue then bar:SetValue(1) end
                local c = db.colors and db.colors.cast or { 1, 1, 0, 1 }
                if bar.SetStatusBarColor then bar:SetStatusBarColor(c[1], c[2], c[3], 1) end
                if bar.Background then
                    if bar.Background.SetColorTexture then bar.Background:SetColorTexture(0.05, 0.05, 0.05, 0.85) end
                    if bar.Background.Show then bar.Background:Show() end
                end
                if bar.Icon then
                    if db.showIcon ~= false then
                        if bar.Icon.SetTexture then bar.Icon:SetTexture(136243) end
                        if bar.Icon.Show then bar.Icon:Show() end
                    else
                        if bar.Icon.Hide then bar.Icon:Hide() end
                    end
                end
                if bar.Text then
                    if bar.Text.SetText then bar.Text:SetText(unit:upper() .. " CASTBAR") end
                    if bar.Text.Show then bar.Text:Show() end
                end
                if bar.TimeFS then
                    if bar.TimeFS.SetText then bar.TimeFS:SetText("1.5 / 2.0") end
                    if bar.TimeFS.Show then bar.TimeFS:Show() end
                end
                if bar.Spark and bar.Spark.Hide then
                    bar.Spark:Hide()
                end

                if bar.Show then bar:Show() end

                if LEM and LEM.RefreshFrame then
                    LEM:RefreshFrame(bar)
                end
                if LEM and LEM.RefreshFrameSettings then
                    LEM:RefreshFrameSettings(bar)
                end
            end
        end
    end
    ns.ForceCastbarsOnScreen = ForceCastbarsOnScreen

    LEM:RegisterCallback('enter', function()
        ForceCastbarsOnScreen()
    end)

    LEM:RegisterCallback('exit', function()
        if not ns.bars then return end
        for unit, bar in pairs(ns.bars) do
            bar.isInEditMode = false
            local db = GetCastbarDB(unit)
            if db and not db.detached then
                if ns.SetCastbarAttachment then
                    ns.SetCastbarAttachment(unit, true)
                end
            end
            bar:Hide()
        end
    end)
end
