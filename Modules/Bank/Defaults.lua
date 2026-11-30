local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI

local defaultSettings = {
    enabled = true,
    enableGuildBank = true,
    autoOpenBags = true,
    showCategories = true,
    autoDepositReagentsOnOpen = false,
    autoDepositWarboundOnOpen = false,
    ignoreFavoritesOnAutoDeposit = true,
    activeCategory = "ALL",
    favorites = {},
    columns = 14,
    guildColumns = 14,
    slotSize = 36,
    spacing = 2,
    qualityBorders = true,
    showItemLevel = true,
    colorItemLevelByQuality = true,
    showJunkIndicator = true,
    showReagentQuality = true,
    showFontShadow = false,
    font = "Expressway",
    fontOutline = "OUTLINE",
    categoryFontSize = 11,
    headerFontSize = 12,
    freeSlotsFontSize = 12,
    goldFontSize = 12,
    searchFontSize = 12,
    itemCountFont = "Roithi Thick",
    itemCountFontOutline = "OUTLINE",
    itemCountFontSize = 12,
    itemCountAnchor = "BOTTOMRIGHT",
    itemCountX = -2,
    itemCountY = 2,
    itemLevelFont = "Roithi Thick",
    itemLevelFontOutline = "OUTLINE",
    itemLevelFontSize = 12,
    itemLevelAnchor = "TOPLEFT",
    itemLevelX = 2,
    itemLevelY = -2,
    questIndicatorSize = 16,
    questIndicatorAnchor = "BOTTOMLEFT",
    questIndicatorX = 1,
    questIndicatorY = 1,
    junkIndicatorSize = 14,
    junkIndicatorAnchor = "BOTTOMLEFT",
    junkIndicatorX = 1,
    junkIndicatorY = 1,
    reagentQualitySize = 32,
    reagentQualityAnchor = "TOPLEFT",
    reagentQualityX = -6,
    reagentQualityY = 6,
    bankWindow = { point = "CENTER", x = -180, y = 40 },
    guildBankWindow = { point = "CENTER", x = -120, y = 40 },
    bgColor = { r = 0.05, g = 0.05, b = 0.05, a = 0.95 },
    borderColor = { r = 0.2, g = 0.2, b = 0.2, a = 1.0 },
    scale = 1.0,
}

local mod = RoithiUI and RoithiUI:GetModule("Bank", true)
if mod then
    mod.defaultSettings = defaultSettings
    mod.dbKey = "Bank"
end
if ns.Defaults and ns.Defaults.profile then
    ns.Defaults.profile.Bank = defaultSettings
end
ns.BankDefaults = defaultSettings
