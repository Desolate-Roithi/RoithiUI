--[[
===============================================================================
RoithiUI Unified Options & LibEditMode Architecture
===============================================================================
Central configuration coordinator integrating AceConfig-3.0 (Settings GUI) and
LibEditMode-Roithi (Edit Mode Right-Click Popups).

Option Schema Fields:
-------------------------------------------------------------------------------
- type        : string  - AceConfig option type ("toggle", "range", "select", "group", "execute", "header", "description")
- name        : string  - Human-readable label displayed in settings UI
- desc        : string  - Tooltip/description text (optional)
- order       : number  - Sorting order index (optional)
- scope       : string  - Target delivery context: "ace" (AceConfig only), "lem" (Edit Mode only), or "both" (default)
- get         : function(info) -> val - Getter returning the current DB value
- set         : function(info, val)  - Setter updating DB and refreshing UI state
- min / max   : number  - Minimum/Maximum for "range" (Slider) options
- step        : number  - Step value for "range" (Slider) options
- values      : table|function - Key-value map or function returning key-value map for "select" (Dropdown) options
- hidden      : boolean|function - Visibility condition for AceConfig & LEM
- formatter   : function(val) -> str - Number formatter function for LEM sliders (e.g. string.format("%.1f", v))

LEM Structural Extensions (OptionsEngine):
-------------------------------------------------------------------------------
- lemKind     : string  - LEM widget type override:
                          - "expander" / "collapsible" : Section collapsible header in Edit Mode
                          - "divider"                : Horizontal separator bar in Edit Mode
                          - "checkbox" / "slider" / "dropdown" / "colorpicker" / "colorrow"
- lemName     : string  - Display name override for Edit Mode if different from AceConfig name
- lemGet      : function(unit) -> val - Getter override for LEM context
- lemSet      : function(unit, val)  - Setter override for LEM context
- lemSubFrame : string  - Target sub-frame key on the unit frame (e.g. "Power", "ClassPower", "AdditionalPower")
===============================================================================
--]]

local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local Config = RoithiUI.Config or {}
RoithiUI.Config = Config
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI", true)

--- Safe number parser for secret values
local SafeNum = function(val, default)
    if val == nil or (ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(val)) or (issecretvalue and issecretvalue(val)) then
        return default or 0
    end
    local num = tonumber(val)
    return num or default or 0
end
ns.SafeNum = SafeNum

--- Refresh Helpers
function ns.RefreshUnitFrame(unit)
    local UF = RoithiUI:GetModule("UnitFrames") --[[@as UF]]
    if UF and UF.UpdateFrameFromSettings then
        UF:UpdateFrameFromSettings(unit)
    end
end

function ns.RefreshAllUnitFrames()
    local UF = RoithiUI:GetModule("UnitFrames") --[[@as UF]]
    if UF and UF.units then
        for unit in pairs(UF.units) do
            ns.RefreshUnitFrame(unit)
        end
    end
    if UF and UF.UpdateAllCustomAuras then
        UF:UpdateAllCustomAuras()
    end
end

local ACE_WHITELIST = {
    type = true, name = true, desc = true, order = true, width = true,
    hidden = true, disabled = true, get = true, set = true, icon = true,
    iconCoords = true, control = true, dialogControl = true, min = true,
    max = true, step = true, bigStep = true, isPercent = true, values = true,
    sorting = true, style = true, cmdHidden = true, guiHidden = true,
    dropdownHidden = true, cmdName = true, guiName = true, confirm = true,
    confirmText = true, func = true, args = true, pattern = true,
    multiline = true, tristate = true, image = true, imageWidth = true,
    imageHeight = true, imageCoords = true, inline = true, handler = true,
}

local function DeepCopyTable(tbl)
    if type(tbl) ~= "table" then return tbl end
    local copy = {}
    for k, v in pairs(tbl) do
        if type(v) == "table" then
            copy[k] = DeepCopyTable(v)
        else
            copy[k] = v
        end
    end
    return copy
end

local function CleanOptionsTableForAceConfig(tbl)
    if type(tbl) ~= "table" then return end
    for _, item in pairs(tbl) do
        if type(item) == "table" then
            for prop in pairs(item) do
                if not ACE_WHITELIST[prop] then
                    item[prop] = nil
                end
            end
            if item.args and type(item.args) == "table" then
                CleanOptionsTableForAceConfig(item.args)
            end
        end
    end
end

local function GetOptions()
    local profileOptions = LibStub("AceDBOptions-3.0"):GetOptionsTable(RoithiUI.db)
    if profileOptions and profileOptions.args and ns.GetProfileSharingOptions then
        profileOptions.args.sharing = ns.GetProfileSharingOptions()
    end

    local generalOptions = ns.GetGeneralOptions and ns.GetGeneralOptions() or {
        type = "group",
        name = L["General"],
        order = 1,
        args = {},
    }

    -- Add Module Enable/Disable toggles into General options if available
    if generalOptions.args then
        generalOptions.args.modules = {
            type = "group",
            name = L["Enabled Modules"] or "Enabled Modules",
            order = 2,
            inline = true,
            args = {},
        }
        for name, module in RoithiUI:IterateModules() do
            if name ~= "ProfileSharing" and not name:lower():find("testsuite") then
                local key = string.lower(name)
                generalOptions.args.modules.args[key] = {
                    type = "toggle",
                    name = module.displayName or name,
                    desc = module.description or string.format(L["Enables the custom RoithiUI %s module."], name),
                    order = module.order or 10,
                    get = function()
                        if not RoithiUI.db.profile.EnabledModules then RoithiUI.db.profile.EnabledModules = {} end
                        return RoithiUI.db.profile.EnabledModules[name] ~= false
                    end,
                    set = function(_, v)
                        if not RoithiUI.db.profile.EnabledModules then RoithiUI.db.profile.EnabledModules = {} end
                        RoithiUI.db.profile.EnabledModules[name] = v
                        if RoithiUI.ModuleManager and RoithiUI.ModuleManager.SetModuleEnabled then
                            RoithiUI.ModuleManager:SetModuleEnabled(name, v)
                        end
                        if StaticPopup_Show then
                            StaticPopup_Show("ROITHI_RELOAD")
                        end
                    end,
                }
            end
        end
    end

    local rawOptions = {
        type = "group",
        name = L["RoithiUI Settings"],
        args = {
            general = generalOptions,
            unitframes = {
                type = "group",
                name = L["Unit Frames"],
                order = 2,
                args = {
                    intro = {
                        type = "description",
                        name = L["Configure text, auras, and indicators for Unit Frames."],
                        order = 1,
                    },
                },
            },
            customtags = RoithiUI.Config.GetCustomTagsOptions and RoithiUI.Config.GetCustomTagsOptions() or nil,
            castbars = {
                type = "group",
                name = L["Castbars"],
                order = 3,
                args = ns.GetCastbarOptions and ns.GetCastbarOptions() or {},
            },
            auras = ns.GetAurasOptions and ns.GetAurasOptions() or {
                type = "group",
                name = L["Auras"],
                order = 4,
                args = {},
            },
            encounterbar = ns.GetEncounterBarOptions and (ns.GetEncounterBarOptions().encounterbar or ns.GetEncounterBarOptions()) or nil,
        }
    }

    if ns.BuildUnitAndCastbarOptions then
        ns.BuildUnitAndCastbarOptions(rawOptions)
    end

    -- Dynamically attach module options if defined (e.g. Minimap, Actionbars)
    for name, module in RoithiUI:IterateModules() do
        if module.GetOptions then
            local optKey = string.lower(name)
            if optKey == "castbar" then optKey = "castbars" end
            if not rawOptions.args[optKey] then
                rawOptions.args[optKey] = module:GetOptions()
            end
        end
    end

    if ns.OptionsEngine and ns.OptionsEngine.CompileAceConfig then
        local compiled = ns.OptionsEngine:CompileAceConfig()
        for k, v in pairs(compiled) do
            if not rawOptions.args[k] then
                rawOptions.args[k] = v
            end
        end
    end

    local organizedOptions = {
        type = "group",
        name = L["RoithiUI Settings"] or "RoithiUI Settings",
        args = {
            general = rawOptions.args.general,
            combat = {
                type = "group",
                name = L["Combat & Unit Frames"] or "Combat & Unit Frames",
                order = 10,
                childGroups = "tab",
                args = {
                    unitframes = rawOptions.args.unitframes,
                    castbars = rawOptions.args.castbars,
                    auras = rawOptions.args.auras,
                    customtags = rawOptions.args.customtags,
                    encounterbar = rawOptions.args.encounterbar,
                    cooldownmanager = rawOptions.args.cooldownmanager,
                    swingtimer = (ns.IsForever or ns.isTestEnvironment) and rawOptions.args.swingtimer or nil,
                },
            },
            actionbars_group = {
                type = "group",
                name = L["Action Bars"] or "Action Bars",
                order = 20,
                childGroups = "tab",
                args = {
                    actionbars = rawOptions.args.actionbars,
                    totems = rawOptions.args.totems,
                },
            },
            interface_group = {
                type = "group",
                name = L["Interface & Quality of Life"] or "Interface & Quality of Life",
                order = 30,
                childGroups = "tab",
                args = {
                    minimap = rawOptions.args.minimap,
                    bags = rawOptions.args.bags,
                    bank = rawOptions.args.bank,
                    menu = rawOptions.args.menu,
                    chat = rawOptions.args.chat,
                    objectives = rawOptions.args.objectives,
                },
            },
        },
    }

    local options = DeepCopyTable(organizedOptions)
    CleanOptionsTableForAceConfig(options.args)
    options.args.profiles = profileOptions
    return options
end

function Config:GetUnitFramesOptions()
    local opts = GetOptions()
    return opts and opts.args and (opts.args.unitframes or (opts.args.combat and opts.args.combat.args and opts.args.combat.args.unitframes))
end

function Config:GetCastbarsOptions()
    local opts = GetOptions()
    return opts and opts.args and (opts.args.castbars or (opts.args.combat and opts.args.combat.args and opts.args.combat.args.castbars))
end

function Config:RegisterOptions()
    -- Build options early to populate OptionsEngine schemas for Edit Mode
    ns.Utils.SafeCall(GetOptions)

    local AC = LibStub("AceConfig-3.0", true)
    local ACD = LibStub("AceConfigDialog-3.0", true)

    if AC and ACD then
        AC:RegisterOptionsTable("RoithiUI", GetOptions)
        if ns.SettingsShell and ns.SettingsShell.HookAceConfig then
            ns.SettingsShell.HookAceConfig(ACD)
        end
        if not self.optionsFrame then
            local success, frame, categoryID = ns.Utils.SafeCall(ACD.AddToBlizOptions, ACD, "RoithiUI", "RoithiUI")
            if success then
                self.optionsFrame = frame
                RoithiUI.SettingsCategoryID = categoryID
            end
        end
    else
        print("RoithiUI: AceConfig-3.0 not found. Detailed options disabled.")
    end
end
