local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local BankMod = RoithiUI:GetModule("Bank")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")

local function IsNonRetailClient()
    local shared = ns.InventoryShared or ns.BankShared
    return not (shared and shared.IsRetailClient())
end

function BankMod:GetOptions()
    local function RefreshAll()
        self:UpdateTypography()
        self:RefreshBankWindow()
        self:RefreshGuildBankWindow()
    end

    return {
        type = "group",
        name = L["Bank"] or "Bank",
        order = 81,
        childGroups = "tab",
        args = {
            general = {
                type = "group",
                name = L["General Settings"] or "General Settings",
                order = 1,
                args = {
                    enabled = {
                        type = "toggle",
                        name = L["Enable Modern Bank"] or "Enable Modern Bank",
                        desc = L["Modern unified bank, warbank, and guild bank replacement matching RoithiUI Bags."] or "Modern unified bank replacement.",
                        order = 1,
                        width = "full",
                        get = function() return self.db.enabled ~= false end,
                        set = function(_, val)
                            self.db.enabled = val
                            if val then
                                self:Enable()
                            else
                                self:Disable()
                            end
                        end,
                    },
                    enableGuildBank = {
                        type = "toggle",
                        name = L["Enable Modern Guild Bank"] or "Enable Modern Guild Bank",
                        desc = L["Replaces Blizzard's Guild Bank window with a skinned RoithiUI Guild Bank frame."] or "Replaces Blizzard's Guild Bank window.",
                        order = 2,
                        width = "full",
                        get = function() return self.db.enableGuildBank ~= false end,
                        set = function(_, val)
                            self.db.enableGuildBank = val
                            if not val then
                                self:DisableGuildBank()
                            elseif self.db.enabled ~= false then
                                self:EnableGuildBank()
                            end
                        end,
                        disabled = function() return self.db.enabled == false end,
                    },
                    autoOpenBags = {
                        type = "toggle",
                        name = L["Auto-Open Bags at Bank"] or "Auto-Open Bags at Bank",
                        desc = L["Automatically open RoithiUI Bags when opening Personal Bank, Warbank, or Guild Bank."] or "Auto-open RoithiUI Bags at bank.",
                        order = 3,
                        width = "full",
                        get = function() return self.db.autoOpenBags ~= false end,
                        set = function(_, val) self.db.autoOpenBags = val end,
                        disabled = function() return self.db.enabled == false end,
                    },
                    showCategories = {
                        type = "toggle",
                        name = L["Show Bank Categories"] or "Show Bank Categories",
                        desc = L["Display category filter buttons inside the Personal Bank and Warbank window."] or "Display category filter buttons.",
                        order = 4,
                        get = function() return self.db.showCategories ~= false end,
                        set = function(_, val)
                            self.db.showCategories = val
                            self:RefreshBankWindow()
                        end,
                        disabled = function() return self.db.enabled == false end,
                    },
                    autoDepositReagentsOnOpen = {
                        type = "toggle",
                        name = L["Auto-Deposit Reagents on Open"] or "Auto-Deposit Reagents on Open",
                        desc = L["Automatically deposit all crafting reagents when opening your Personal Bank."] or "Automatically deposit reagents when opening Personal Bank.",
                        order = 6,
                        width = "full",
                        get = function() return self.db.autoDepositReagentsOnOpen == true end,
                        set = function(_, val) self.db.autoDepositReagentsOnOpen = val end,
                        disabled = function() return self.db.enabled == false end,
                    },
                    autoDepositWarboundOnOpen = {
                        type = "toggle",
                        name = L["Auto-Deposit Warbound on Open"] or "Auto-Deposit Warbound on Open",
                        desc = L["Automatically deposit non-refundable Warbound items when opening the Warbank."] or "Automatically deposit Warbound items when opening Warbank.",
                        order = 7,
                        width = "full",
                        get = function() return self.db.autoDepositWarboundOnOpen == true end,
                        set = function(_, val) self.db.autoDepositWarboundOnOpen = val end,
                        disabled = function() return self.db.enabled == false or IsNonRetailClient() end,
                        hidden = IsNonRetailClient,
                    },
                    ignoreFavoritesOnAutoDeposit = {
                        type = "toggle",
                        name = L["Ignore Favorites on Auto-Deposit"] or "Ignore Favorites on Auto-Deposit",
                        desc = L["Prevent Bank and Warbank auto-deposit actions from moving items marked as Favorites."] or "Prevent auto-deposit from moving Favorite items.",
                        order = 8,
                        width = "full",
                        get = function() return self.db.ignoreFavoritesOnAutoDeposit ~= false end,
                        set = function(_, val) self.db.ignoreFavoritesOnAutoDeposit = val end,
                        disabled = function() return self.db.enabled == false end,
                    },
                },
            },
            layout = {
                type = "group",
                name = L["Grid & Slot Layout"] or "Grid & Slot Layout",
                order = 2,
                args = {
                    slotSize = {
                        type = "range",
                        name = L["Slot Size"] or "Slot Size",
                        order = 1,
                        min = 24,
                        max = 48,
                        step = 1,
                        get = function() return self.db.slotSize or 36 end,
                        set = function(_, val)
                            self.db.slotSize = val
                            RefreshAll()
                        end,
                    },
                    columns = {
                        type = "range",
                        name = L["Columns"] or "Columns",
                        order = 2,
                        min = 8,
                        max = 20,
                        step = 1,
                        get = function() return self.db.columns or 14 end,
                        set = function(_, val)
                            self.db.columns = val
                            self:RefreshBankWindow()
                        end,
                    },
                    guildColumns = {
                        type = "range",
                        name = L["Guild Bank Columns"] or "Guild Bank Columns",
                        order = 3,
                        min = 7,
                        max = 20,
                        step = 1,
                        get = function() return self.db.guildColumns or 14 end,
                        set = function(_, val)
                            self.db.guildColumns = val
                            self:RefreshGuildBankWindow()
                        end,
                    },
                    spacing = {
                        type = "range",
                        name = L["Slot Spacing"] or "Slot Spacing",
                        order = 4,
                        min = 1,
                        max = 10,
                        step = 1,
                        get = function() return self.db.spacing or 2 end,
                        set = function(_, val)
                            self.db.spacing = val
                            RefreshAll()
                        end,
                    },
                    scale = {
                        type = "range",
                        name = L["Scale"] or "Scale",
                        order = 5,
                        min = 0.6,
                        max = 1.6,
                        step = 0.05,
                        get = function() return self.db.scale or 1.0 end,
                        set = function(_, val)
                            self.db.scale = val
                            RefreshAll()
                        end,
                    },
                },
            },
            appearance = {
                type = "group",
                name = L["Typography & Badges"] or "Typography & Badges",
                order = 3,
                args = {
                    font = {
                        type = "select",
                        name = L["Font Face"] or "Font Face",
                        order = 1,
                        dialogControl = "LSM30_Font",
                        values = function() return ns.Utils.GetLSMKeys("font") end,
                        get = function() return self.db.font or "Friz Quadrata TT" end,
                        set = function(_, val)
                            self.db.font = val
                            RefreshAll()
                        end,
                    },
                    fontOutline = {
                        type = "select",
                        name = L["Font Outline"] or "Font Outline",
                        order = 2,
                        values = {
                            ["NONE"] = L["None"] or "None",
                            ["OUTLINE"] = L["Outline"] or "Outline",
                            ["THICKOUTLINE"] = L["Thick Outline"] or "Thick Outline",
                        },
                        get = function() return self.db.fontOutline or "OUTLINE" end,
                        set = function(_, val)
                            self.db.fontOutline = val
                            RefreshAll()
                        end,
                    },
                    qualityBorders = {
                        type = "toggle",
                        name = L["Color Borders by Quality"] or "Color Borders by Quality",
                        order = 3,
                        get = function() return self.db.qualityBorders ~= false end,
                        set = function(_, val)
                            self.db.qualityBorders = val
                            RefreshAll()
                        end,
                    },
                    showItemLevel = {
                        type = "toggle",
                        name = L["Show Item Level"] or "Show Item Level",
                        order = 4,
                        get = function() return self.db.showItemLevel ~= false end,
                        set = function(_, val)
                            self.db.showItemLevel = val
                            RefreshAll()
                        end,
                    },
                    colorItemLevelByQuality = {
                        type = "toggle",
                        name = L["Color Item Level by Quality"] or "Color Item Level by Quality",
                        order = 5,
                        get = function() return self.db.colorItemLevelByQuality ~= false end,
                        set = function(_, val)
                            self.db.colorItemLevelByQuality = val
                            RefreshAll()
                        end,
                    },
                    showJunkIndicator = {
                        type = "toggle",
                        name = L["Show Junk Indicator"] or "Show Junk Indicator",
                        order = 6,
                        get = function() return self.db.showJunkIndicator ~= false end,
                        set = function(_, val)
                            self.db.showJunkIndicator = val
                            RefreshAll()
                        end,
                    },
                    showReagentQuality = {
                        type = "toggle",
                        name = L["Show Reagent Quality Icon"] or "Show Reagent Quality Icon",
                        order = 7,
                        hidden = IsNonRetailClient,
                        get = function() return self.db.showReagentQuality ~= false end,
                        set = function(_, val)
                            self.db.showReagentQuality = val
                            RefreshAll()
                        end,
                    },
                },
            },
        },
    }
end
