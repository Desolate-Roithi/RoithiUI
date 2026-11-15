local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local BagsMod = RoithiUI:NewModule("Bags", "AceEvent-3.0", "AceHook-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")

BagsMod.displayName = L["Bags"]
BagsMod.description = L["Modern unified bag display with category filter buttons and expandable bag bar."]
BagsMod.order = 80
BagsMod.dbKey = "Bags"
BagsMod.defaultSettings = ns.BagsDefaults or (ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Bags)

-- Category IDs
local CATEGORY_ALL = "ALL"
local CATEGORY_NEW = "NEW"
local CATEGORY_FAVORITES = "FAVORITES"
local CATEGORY_GEAR = "GEAR"
local CATEGORY_CONSUMABLES = "CONSUMABLES"
local CATEGORY_REAGENTS = "REAGENTS"
local CATEGORY_QUEST = "QUEST"
local CATEGORY_JUNK = "JUNK"
local CATEGORY_MISC = "MISC"
local CATEGORY_KEYRING = "KEYRING"

local shared = ns.InventoryShared or {}
local categories = {}
for idx, cat in ipairs(shared.CATEGORIES or {}) do
    categories[idx] = { id = cat.id, name = cat.name or L[cat.key] or cat.key, order = idx }
end

if _G.WOW_PROJECT_ID == _G.WOW_PROJECT_CLASSIC or _G.KeyRingButton then
    table.insert(categories, { id = CATEGORY_KEYRING, name = L["Keyring"] or "Keyring", order = 10 })
end

BagsMod.CATEGORIES = categories

BagsMod.GEAR_SUB_FILTERS = shared.GEAR_SUB_FILTERS or {}
BagsMod.REAGENT_SUB_FILTERS = shared.REAGENT_SUB_FILTERS or {}

local filterDefaults = {
    enabled = true,
    slotSize = 36,
    spacing = 4,
    columns = 10,
    showItemLevel = true,
    qualityBorders = true,
    autoSellJunk = false,
    favorites = {},
    customFilters = {},
    font = "Friz Quadrata TT",
    fontOutline = "OUTLINE",
    categoryFontSize = 12,
    freeSlotsFontSize = 12,
    freeSlotsAnchor = "RIGHT",
    goldFontSize = 12,
    searchFontSize = 12,
    itemCountFontSize = 12,
    itemCountAnchor = "BOTTOMRIGHT",
    itemCountX = -2,
    itemCountY = 2,
    itemLevelFontSize = 12,
    itemLevelAnchor = "TOPLEFT",
    itemLevelX = 2,
    itemLevelY = -2,
    questIndicatorSize = 16,
    questIndicatorAnchor = "BOTTOMLEFT",
    questIndicatorX = 1,
    questIndicatorY = 1,
    activeCategory = CATEGORY_ALL,
    categoryOrder = {
        CATEGORY_ALL,
        CATEGORY_NEW,
        CATEGORY_FAVORITES,
        CATEGORY_GEAR,
        CATEGORY_CONSUMABLES,
        CATEGORY_REAGENTS,
        CATEGORY_QUEST,
        CATEGORY_JUNK,
        CATEGORY_MISC,
    },
    enabledCategories = {
        [CATEGORY_ALL] = true,
        [CATEGORY_NEW] = true,
        [CATEGORY_FAVORITES] = true,
        [CATEGORY_GEAR] = true,
        [CATEGORY_CONSUMABLES] = true,
        [CATEGORY_REAGENTS] = true,
        [CATEGORY_QUEST] = true,
        [CATEGORY_JUNK] = true,
        [CATEGORY_MISC] = true,
        [CATEGORY_KEYRING] = true,
    },
    bagBar = {
        enabled = true,
        expanded = false,
        buttonSize = 30,
        spacing = 4,
        point = "BOTTOMLEFT",
        x = 290,
        y = 250,
    },
    bagWindow = {
        point = "BOTTOMRIGHT",
        x = -10,
        y = 10,
        width = 380,
        height = 420,
    },
}

if not BagsMod.defaultSettings then
    BagsMod.defaultSettings = filterDefaults
else
    for k, v in pairs(filterDefaults) do
        if BagsMod.defaultSettings[k] == nil then
            BagsMod.defaultSettings[k] = v
        end
    end
end

function BagsMod:GetOrderedCategories()
    local order = (self.db and self.db.categoryOrder) or self.defaultSettings.categoryOrder
    local enabled = (self.db and self.db.enabledCategories) or self.defaultSettings.enabledCategories
    local catMap = {}
    for _, cat in ipairs(self.CATEGORIES) do
        catMap[cat.id] = cat
    end

    local result = {}
    if order then
        for _, catId in ipairs(order) do
            if (not enabled or enabled[catId] ~= false) and catMap[catId] then
                table.insert(result, catMap[catId])
            end
        end
    end

    if #result == 0 then
        for _, cat in ipairs(self.CATEGORIES) do
            table.insert(result, cat)
        end
    end

    -- Append saved custom search filters
    local customFilters = self.db and self.db.customFilters
    if customFilters and type(customFilters) == "table" then
        for _, custom in ipairs(customFilters) do
            if custom.id and custom.name then
                table.insert(result, {
                    id = custom.id,
                    name = custom.name,
                    query = custom.query or custom.name,
                    isCustom = true,
                })
            end
        end
    end

    return result
end

function BagsMod:GetItemAssignedCategory(itemData)
    if not itemData then return nil end
    local custom = self.db and self.db.customCategoryAssignments
    if not custom then return nil end

    if type(itemData) == "table" then
        -- 1. Exact instance match via itemGUID
        if itemData.itemGUID and custom[itemData.itemGUID] then
            return custom[itemData.itemGUID]
        end

        -- 2. Exact variant match via link
        if itemData.link and custom[itemData.link] then
            return custom[itemData.link]
        end

        -- 3. Generic itemID match (STRICTLY BLOCKED FOR JUNK)
        if itemData.itemID and custom[itemData.itemID] then
            local assigned = custom[itemData.itemID]
            if assigned ~= CATEGORY_JUNK and assigned ~= "JUNK" then
                return assigned
            end
        end
    elseif type(itemData) == "string" then
        return custom[itemData]
    elseif type(itemData) == "number" then
        local assigned = custom[itemData]
        if assigned ~= CATEGORY_JUNK and assigned ~= "JUNK" then
            return assigned
        end
    end

    return nil
end

function BagsMod:IsItemJunk(itemData)
    if not itemData or not itemData.itemID then return false end
    local assigned = self:GetItemAssignedCategory(itemData)
    if assigned then
        return assigned == CATEGORY_JUNK or assigned == "JUNK"
    end
    local favs = self.db and self.db.favorites
    if favs and favs[itemData.itemID] then
        return false
    end
    return itemData.quality == 0
end

function BagsMod:AssignItemCategory(itemDataOrID, catID)
    if not itemDataOrID or not catID then return end
    self.db.customCategoryAssignments = self.db.customCategoryAssignments or {}

    if catID == "JUNK" or catID == CATEGORY_JUNK then
        -- For JUNK, NEVER assign by generic numeric itemID alone!
        local key = nil
        if type(itemDataOrID) == "table" then
            key = itemDataOrID.itemGUID or itemDataOrID.link
            if not key and itemDataOrID.bag and itemDataOrID.slot and _G.C_Item and _G.C_Item.GetItemGUID and _G.ItemLocation and _G.ItemLocation.CreateFromBagAndSlot then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(itemDataOrID.bag, itemDataOrID.slot)
                if loc and _G.C_Item.DoesItemExist and _G.C_Item.DoesItemExist(loc) then
                    key = _G.C_Item.GetItemGUID(loc)
                end
            end
            if not key and itemDataOrID.link then
                key = itemDataOrID.link
            end
            if not key and itemDataOrID.itemID then
                key = "ITEM_INSTANCE:" .. tostring(itemDataOrID.itemID) .. ":" .. tostring(itemDataOrID.bag or 0) .. ":" .. tostring(itemDataOrID.slot or 0)
            end
        elseif type(itemDataOrID) == "string" then
            key = itemDataOrID
        end

        if key then
            self.db.customCategoryAssignments[key] = catID
        end
    else
        -- For non-junk categories (Reagents, Consumables, Gear, etc.), allow assigning by itemID
        local key = (type(itemDataOrID) == "table" and itemDataOrID.itemID) or itemDataOrID
        self.db.customCategoryAssignments[key] = catID
    end

    self:UpdateInventory(true)
end

function BagsMod:ResetItemCategory(itemDataOrID)
    if not itemDataOrID or not self.db.customCategoryAssignments then return end
    if type(itemDataOrID) == "table" then
        if itemDataOrID.itemGUID then
            self.db.customCategoryAssignments[itemDataOrID.itemGUID] = nil
        end
        if itemDataOrID.link then
            self.db.customCategoryAssignments[itemDataOrID.link] = nil
        end
        if itemDataOrID.itemID then
            self.db.customCategoryAssignments[itemDataOrID.itemID] = nil
            local fallbackKey = "ITEM_INSTANCE:" .. tostring(itemDataOrID.itemID) .. ":" .. tostring(itemDataOrID.bag or 0) .. ":" .. tostring(itemDataOrID.slot or 0)
            self.db.customCategoryAssignments[fallbackKey] = nil
        end
    else
        self.db.customCategoryAssignments[itemDataOrID] = nil
    end
    self:UpdateInventory(true)
end

function BagsMod:ClassifyItem(itemData)
    if not itemData or not itemData.itemID then return CATEGORY_MISC end

    local assigned = self:GetItemAssignedCategory(itemData)
    if assigned then
        return assigned
    end

    local favs = self.db and self.db.favorites
    if favs and favs[itemData.itemID] then
        return CATEGORY_FAVORITES
    end

    if itemData.quality == 0 then
        return CATEGORY_JUNK
    end
    if itemData.isQuest or (itemData.classID == 12) then
        return CATEGORY_QUEST
    end
    if itemData.classID == 2 or itemData.classID == 4 then
        return CATEGORY_GEAR
    end
    if itemData.classID == 0 then
        return CATEGORY_CONSUMABLES
    end
    if itemData.classID == 7 or itemData.isCraftingReagent or itemData.bag == 5 then
        return CATEGORY_REAGENTS
    end
    if itemData.bag == -2 or itemData.classID == 13 then
        return CATEGORY_KEYRING
    end

    return CATEGORY_MISC
end

function BagsMod:ItemMatchesCategory(itemData, activeCategory)
    return ns.InventoryShared.ItemMatchesCategory(self, itemData, activeCategory)
end

function BagsMod:MatchesSubFilter(itemData, activeCategory, subFilterID)
    return ns.InventoryShared.MatchesSubFilter(self, itemData, activeCategory, subFilterID)
end

--- Checks whether an item matches an advanced search query.
--- Supports partial matching, tokenized key:value tags, and boolean logic.
function BagsMod:MatchesSearchQuery(itemData, query)
    return ns.InventoryShared.MatchesSearchQuery(self, itemData, query)
end

function BagsMod:ItemMatchesFilter(itemData, activeCategory, searchText)
    return ns.InventoryShared.ItemMatchesFilter(self, itemData, activeCategory, searchText)
end
