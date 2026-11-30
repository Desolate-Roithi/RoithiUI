local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local BankMod = RoithiUI:NewModule("Bank", "AceEvent-3.0", "AceHook-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local Shared = ns.InventoryShared or ns.BankShared

local DEPOSIT_FLAG_DEFS = {
    { enumKey = "ClassEquipment", fallback = 0x2, labelKey = "Equipment", fallbackLabel = "Equipment" },
    { enumKey = "ClassConsumables", fallback = 0x4, labelKey = "Consumables", fallbackLabel = "Consumables" },
    { enumKey = "ClassProfessionGoods", fallback = 0x8, labelKey = "Trade Goods", fallbackLabel = "Trade Goods" },
    { enumKey = "ClassReagents", fallback = 0x80, labelKey = "Reagents", fallbackLabel = "Reagents" },
    { enumKey = "ClassJunk", fallback = 0x10, labelKey = "Junk", fallbackLabel = "Junk" },
    { enumKey = "DisableAutoSort", fallback = 0x1, labelKey = "Ignore in Cleanup", fallbackLabel = "Ignore in Cleanup" },
}

local CURATED_BANK_ICONS = {
    133633, 132853, 133648, 134400, 132761, 132849,
    134071, 133784, 133639, 134414, 133626, 134939,
    134075, 134420, 135995, 133730, 134416, 135724,
    134334, 134065, 132622, 134941, 133658, 134440,
}

local cachedBankIcons = nil
local tabMatchCountsScratch = {}

local function ResolveBagSlotFlag(enumKey, fallback)
    local bsf = _G.Enum and _G.Enum.BagSlotFlags
    return (bsf and bsf[enumKey]) or fallback
end

local function GetBankExpansionFlag(mode)
    if mode == "CURRENT" then
        return ResolveBagSlotFlag("ExpansionCurrent", 0x100)
    elseif mode == "LEGACY" then
        return ResolveBagSlotFlag("ExpansionLegacy", 0x200)
    end
    return 0
end

local function GetAvailableBankIcons()
    if cachedBankIcons then return cachedBankIcons end
    cachedBankIcons = {}
    local seen = {}
    local function AppendIcon(iconID)
        if iconID and not seen[iconID] then
            seen[iconID] = true
            cachedBankIcons[#cachedBankIcons + 1] = iconID
        end
    end
    for _, iconID in ipairs(CURATED_BANK_ICONS) do AppendIcon(iconID) end
    local loaders = { _G.GetLooseMacroItemIcons, _G.GetLooseMacroIcons, _G.GetMacroItemIcons, _G.GetMacroIcons }
    for _, fn in ipairs(loaders) do
        if type(fn) == "function" then
            local tmp = {}
            ns.Utils.SafeCall(fn, tmp)
            for idx = 1, math.min(#tmp, 120) do
                AppendIcon(tmp[idx])
            end
        end
    end
    return cachedBankIcons
end

BankMod.displayName = L["Bank"] or "Bank"
BankMod.description = L["Modern unified bank, warbank, and guild bank replacement matching RoithiUI Bags."]
BankMod.order = 81
BankMod.dbKey = "Bank"
BankMod.defaultSettings = ns.BankDefaults

local hookedFrames = setmetatable({}, { __mode = "k" })
local origParentState = setmetatable({}, { __mode = "k" })
local blizzBankHiddenFrame = nil

local function GetBlizzHiddenHolder()
    if not blizzBankHiddenFrame then
        blizzBankHiddenFrame = CreateFrame("Frame", "RoithiUI_BlizzBankHidden", UIParent)
        blizzBankHiddenFrame:Hide()
    end
    return blizzBankHiddenFrame
end

local function SuppressBlizzardFrame(frame)
    if not frame or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
    local holder = GetBlizzHiddenHolder()
    if not origParentState[frame] then
        origParentState[frame] = { parent = frame.GetParent and frame:GetParent() or UIParent }
    end
    if frame.GetParent and frame:GetParent() ~= holder and frame.SetParent then
        ns.Utils.SafeCall(frame.SetParent, frame, holder)
    end
end

local function RestoreBlizzardFrame(frame)
    if not frame or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
    local state = origParentState[frame]
    local targetParent = (state and state.parent) or UIParent
    if frame.GetParent and frame:GetParent() == blizzBankHiddenFrame and frame.SetParent then
        ns.Utils.SafeCall(frame.SetParent, frame, targetParent)
    end
end

function BankMod:SuppressBlizzardFrameHelper(frame)
    SuppressBlizzardFrame(frame)
end

function BankMod:RestoreBlizzardFrameHelper(frame)
    RestoreBlizzardFrame(frame)
end

function BankMod:IsHookedFrame(frame)
    return frame and hookedFrames[frame] == true or false
end

function BankMod:MarkHookedFrame(frame)
    if frame then hookedFrames[frame] = true end
end

function BankMod:OnInitialize()
    self.db = (RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Bank) or self.defaultSettings or {}
    if RoithiUI.db and RoithiUI.db.profile then
        RoithiUI.db.profile.Bank = self.db
    end
    self.bankSlots = {}
    self.bankTabButtons = {}
    self.categoryButtons = {}
    self.subFilterButtons = {}
    self.guildSlots = {}
    self.guildTabButtons = {}
    self.guildModeButtons = {}
    self.tabMatchCounts = tabMatchCountsScratch
    self.activeTabID = nil
    self.activeCategory = "ALL"
    self.activeGearSubFilter = "ALL"
    self.activeReagentSubFilter = "ALL"
    self.searchText = ""
    self:RegisterPopups()
end

function BankMod:SafeRegisterEvent(eventName, method)
    if _G.C_EventUtils and _G.C_EventUtils.IsEventValid and not _G.C_EventUtils.IsEventValid(eventName) then
        return false
    end
    self:RegisterEvent(eventName, method)
    return true
end

function BankMod:OnEnable()
    self.db = (RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Bank) or self.db or self.defaultSettings or {}
    if self.db.enabled == false then return end

    self:SafeRegisterEvent("BANKFRAME_OPENED", "OnBankOpened")
    self:SafeRegisterEvent("BANKFRAME_CLOSED", "OnBankClosed")
    self:SafeRegisterEvent("PLAYERBANKSLOTS_CHANGED", "OnBankSlotsChanged")
    self:SafeRegisterEvent("PLAYERREAGENTBANKSLOTS_CHANGED", "OnBankSlotsChanged")
    self:SafeRegisterEvent("PLAYERBANKBAGSLOTS_CHANGED", "OnBankSlotsChanged")
    self:SafeRegisterEvent("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "OnBankSlotsChanged")
    self:SafeRegisterEvent("BANK_TABS_CHANGED", "OnBankTabsChanged")
    self:SafeRegisterEvent("BANK_TAB_SETTINGS_UPDATED", "OnBankTabsChanged")
    self:SafeRegisterEvent("BAG_UPDATE", "OnBagUpdate")
    self:SafeRegisterEvent("BAG_UPDATE_COOLDOWN", "OnBankCooldownUpdate")
    self:SafeRegisterEvent("ITEM_LOCK_CHANGED", "OnItemLockChanged")
    self:SafeRegisterEvent("ITEM_DATA_LOAD_RESULT", "OnItemDataLoadResult")
    self:SafeRegisterEvent("PLAYER_MONEY", "OnMoneyChanged")
    self:SafeRegisterEvent("ACCOUNT_MONEY", "OnMoneyChanged")
    self:SafeRegisterEvent("TRANSMOG_COLLECTION_UPDATED", "OnTransmogUpdated")
    self:SafeRegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "OnInteractionShow")
    self:SafeRegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "OnInteractionHide")
    self:SafeRegisterEvent("PLAYER_REGEN_ENABLED", "OnRegenEnabled")

    if self.EnableGuildBank then
        self:EnableGuildBank()
    end
    self:HookBlizzardBank()
end

function BankMod:OnDisable()
    self:CloseBank()
    RestoreBlizzardFrame(_G.BankFrame)
    if self.DisableGuildBank then
        self:DisableGuildBank()
    end
end

function BankMod:HookBlizzardBank()
    local bf = _G.BankFrame
    if bf and not hookedFrames[bf] then
        hookedFrames[bf] = true
        SuppressBlizzardFrame(bf)
        if bf.HookScript then
            bf:HookScript("OnShow", function()
                if self:IsEnabled() and self.db.enabled ~= false then
                    SuppressBlizzardFrame(bf)
                    self:OpenBank()
                end
            end)
            bf:HookScript("OnHide", function()
                if self.isBankOpen then
                    self:CloseBank(true)
                end
            end)
        end
    end
end

local function UsesModernBankPurchaseTemplate()
    return (_G.C_Bank and _G.C_Bank.PurchaseBankTab and _G.BankPanelPurchaseTabButtonMixin ~= nil) == true
end

local function SetPurchaseBankTypeAttribute(mod, btn, bankType)
    if not btn or not btn.SetAttribute then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        if mod then mod.pendingBankUpdate = true end
        return
    end
    btn:SetAttribute("overrideBankType", bankType)
end

function BankMod:RegisterPopups()
    if not _G.StaticPopupDialogs then return end
    if not _G.StaticPopupDialogs["ROITHI_CONFIRM_BUY_BANK_SLOT"] then
        _G.StaticPopupDialogs["ROITHI_CONFIRM_BUY_BANK_SLOT"] = {
            text = L["Purchase bank slot for %s?"] or "Purchase bank slot for %s?",
            button1 = L["Yes"] or _G.ACCEPT or "Yes",
            button2 = L["Cancel"] or _G.CANCEL or "Cancel",
            OnAccept = function()
                if _G.PurchaseSlot then ns.Utils.SafeCall(_G.PurchaseSlot) end
            end,
            timeout = 0,
            whileDead = false,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
    if not _G.StaticPopupDialogs["ROITHI_CONFIRM_WARBANK_DEPOSIT_REFUNDABLE"] then
        _G.StaticPopupDialogs["ROITHI_CONFIRM_WARBANK_DEPOSIT_REFUNDABLE"] = {
            text = L["Some Warbound items are still refundable. Depositing them will remove their refund timer. Deposit anyway?"] or "Some Warbound items are still refundable. Deposit anyway?",
            button1 = L["Yes"] or _G.ACCEPT or "Yes",
            button2 = L["Cancel"] or _G.CANCEL or "Cancel",
            OnAccept = function(_, data)
                if data and data.bag ~= nil and data.slot ~= nil then
                    self:DepositSingleBagItemToWarbank(data.bag, data.slot, true, data.guid)
                elseif data and data.mode == "autodeposit" and data.bankType ~= nil then
                    self:AutoDepositFiltered(data.bankType, true)
                else
                    self:DepositWarbankItems(true)
                end
            end,
            timeout = 0,
            whileDead = false,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
    local function CreateMoneyPopup(key, title, onSubmit)
        if _G.StaticPopupDialogs[key] then return end
        _G.StaticPopupDialogs[key] = {
            text = title,
            button1 = L["Yes"] or _G.ACCEPT or "Accept",
            button2 = L["Cancel"] or _G.CANCEL or "Cancel",
            hasEditBox = true,
            maxLetters = 16,
            OnAccept = function(popup, data)
                local eb = popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
                local txt = eb and eb:GetText() or ""
                local copper = Shared.ParseGoldInputToCopper(txt)
                if copper > 0 then onSubmit(copper, data) end
            end,
            EditBoxOnEnterPressed = function(eb)
                local parent = eb:GetParent()
                local btn = parent and (parent.button1 or _G[parent:GetName() .. "Button1"])
                if btn and btn.Click then btn:Click() end
            end,
            OnShow = function(popup)
                local eb = popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
                if eb then
                    eb:SetText("")
                    eb:SetFocus()
                end
            end,
            timeout = 0,
            whileDead = false,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
    CreateMoneyPopup("ROITHI_BANK_DEPOSIT_MONEY", (L["Deposit Money"] or "Deposit Money") .. "\n" .. (L["Enter amount in gold (or gold.silvercopper):"] or "Enter amount in gold:"), function(copper, data)
        if data and data.bankType ~= nil and _G.C_Bank and _G.C_Bank.DepositMoney then
            ns.Utils.SafeCall(_G.C_Bank.DepositMoney, data.bankType, copper)
        end
    end)
    CreateMoneyPopup("ROITHI_BANK_WITHDRAW_MONEY", (L["Withdraw Money"] or "Withdraw Money") .. "\n" .. (L["Enter amount in gold (or gold.silvercopper):"] or "Enter amount in gold:"), function(copper, data)
        if data and data.bankType ~= nil and _G.C_Bank and _G.C_Bank.WithdrawMoney then
            ns.Utils.SafeCall(_G.C_Bank.WithdrawMoney, data.bankType, copper)
        end
    end)
    CreateMoneyPopup("ROITHI_GUILDBANK_DEPOSIT", (L["Deposit Money"] or "Deposit Money") .. "\n" .. (L["Enter amount in gold (or gold.silvercopper):"] or "Enter amount in gold:"), function(copper)
        if _G.DepositGuildBankMoney then ns.Utils.SafeCall(_G.DepositGuildBankMoney, copper) end
    end)
    CreateMoneyPopup("ROITHI_GUILDBANK_WITHDRAW", (L["Withdraw Money"] or "Withdraw Money") .. "\n" .. (L["Enter amount in gold (or gold.silvercopper):"] or "Enter amount in gold:"), function(copper)
        if _G.WithdrawGuildBankMoney then ns.Utils.SafeCall(_G.WithdrawGuildBankMoney, copper) end
    end)
end

function BankMod:HasWarbankSupport()
    local bt = _G.Enum and _G.Enum.BankType
    if not (_G.C_Bank and bt and bt.Account ~= nil) then return false end
    if _G.C_Bank.CanViewBank then
        local ok, canView = ns.Utils.SafeCall(_G.C_Bank.CanViewBank, bt.Account)
        if ok and canView then return true end
    end
    if _G.C_Bank.FetchPurchasedBankTabIDs then
        local ok, ids = ns.Utils.SafeCall(_G.C_Bank.FetchPurchasedBankTabIDs, bt.Account)
        if ok and type(ids) == "table" and #ids > 0 then return true end
    end
    if _G.C_Bank.CanPurchaseBankTab then
        local ok, canBuy = ns.Utils.SafeCall(_G.C_Bank.CanPurchaseBankTab, bt.Account)
        if ok and canBuy then return true end
    end
    return false
end

function BankMod:GetNumContainerSlots(bagID)
    if _G.C_Container and _G.C_Container.GetContainerNumSlots then
        return _G.C_Container.GetContainerNumSlots(bagID) or 0
    elseif _G.GetContainerNumSlots then
        return _G.GetContainerNumSlots(bagID) or 0
    end
    return 0
end

function BankMod:IsCharacterBankOnlyBag(bagID, seenTabs)
    if seenTabs[bagID] then return false end
    local bagIdx = _G.Enum and _G.Enum.BagIndex
    local keyringID = _G.KEYRING_CONTAINER or (bagIdx and bagIdx.Keyring) or -2
    if bagID == keyringID or (bagIdx and bagIdx.Keyring and bagID == bagIdx.Keyring) then
        return false
    end
    if bagIdx and ((bagIdx.Characterbanktab and bagID == bagIdx.Characterbanktab) or (bagIdx.Accountbanktab and bagID == bagIdx.Accountbanktab)) then
        return false
    end
    if Shared.SupportsReagentBag() and bagIdx and bagIdx.ReagentBag and bagID == bagIdx.ReagentBag then
        return false
    end
    return self:GetNumContainerSlots(bagID) > 0
end

function BankMod:IsRetailTabbedBank()
    if not (_G.C_Bank and _G.C_Bank.FetchPurchasedBankTabIDs) then return false end
    if _G.C_Bank.ShouldUsePlayerBagsInBank and _G.C_Bank.ShouldUsePlayerBagsInBank() then
        return false
    end
    return true
end

function BankMod:GetDefaultActiveTabID(tabs)
    if self:IsRetailTabbedBank() then
        return (tabs and tabs[1] and tabs[1].id) or nil
    end
    return "ALL"
end

function BankMod:EnsureValidActiveTab(tabs)
    local isRetail = self:IsRetailTabbedBank()
    if self.activeTabID == nil then
        self.activeTabID = self:GetDefaultActiveTabID(tabs)
        return self.activeTabID
    end
    if self.activeTabID == "ALL" then
        if isRetail then
            self.activeTabID = (tabs and tabs[1] and tabs[1].id) or nil
        end
        return self.activeTabID
    end
    for _, tab in ipairs(tabs or {}) do
        if tab.id == self.activeTabID then
            return self.activeTabID
        end
    end
    self.activeTabID = self:GetDefaultActiveTabID(tabs)
    return self.activeTabID
end

local EMPTY_BAG_SLOT_TEXTURE = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"

local function ResolvePurchasedTabIcon(iconTex, idx, isRetail, charBankTabBag)
    if not isRetail and idx > 1 and charBankTabBag ~= nil and _G.C_Container and _G.C_Container.GetContainerItemInfo then
        local bagInfo = _G.C_Container.GetContainerItemInfo(charBankTabBag, idx)
        local bagTex = bagInfo and (bagInfo.iconFileID or bagInfo.icon)
        if bagTex then return bagTex, true end
        return EMPTY_BAG_SLOT_TEXTURE, false
    end
    local isInvalid = (iconTex == nil or iconTex == 0 or iconTex == "" or iconTex == 134400 or tostring(iconTex) == "134400")
    if isInvalid then
        return (not isRetail and idx > 1) and 133648 or 133633, true
    end
    return iconTex, true
end

local function AppendPurchasedBankTabs(tabs, seenIDs, targetType, isRetail)
    if not (_G.C_Bank and _G.C_Bank.FetchPurchasedBankTabData and targetType ~= nil) then return end
    local ok, data = ns.Utils.SafeCall(_G.C_Bank.FetchPurchasedBankTabData, targetType)
    if not ok or type(data) ~= "table" then return end
    local charBankTabBag = _G.Enum and _G.Enum.BagIndex and _G.Enum.BagIndex.Characterbanktab
    for idx, info in ipairs(data) do
        if info and info.ID then
            seenIDs[info.ID] = true
            local name = (not isRetail and idx == 1 and (L["Bank"] or "Bank"))
                or (not isRetail and idx > 1 and string.format("%s %d", L["Bank Bag"] or "Bag", idx - 1))
                or ((info.name and info.name ~= "") and info.name or (string.format("%s %d", L["Bank Tab"] or "Tab", idx)))
            local resolvedIcon, hasEquippedBag = ResolvePurchasedTabIcon(info.icon, idx, isRetail, charBankTabBag)
            local isBagSlot = (not isRetail and idx > 1)
            local hasEquippedVal = nil
            if isBagSlot then
                hasEquippedVal = (hasEquippedBag == true)
            end
            tabs[#tabs + 1] = {
                id = info.ID,
                bankType = targetType,
                name = name,
                icon = resolvedIcon,
                depositFlags = info.depositFlags or 0,
                isModernTab = isRetail,
                isClassicMain = (not isRetail and idx == 1) or nil,
                isBankBag = isBagSlot or nil,
                camelotBagSlot = isBagSlot and idx or nil,
                hasEquippedBag = hasEquippedVal,
            }
        end
    end
end

function BankMod:GetBankTabs(bankType)
    local tabs = {}
    local seenIDs = {}
    local bt = _G.Enum and _G.Enum.BankType
    local targetType = bankType
    if targetType == nil and bt then
        targetType = bt.Character
    end

    local isRetail = self:IsRetailTabbedBank()
    AppendPurchasedBankTabs(tabs, seenIDs, targetType, isRetail)

    local isCharBank = (bt == nil) or (targetType == bt.Character)
    if isCharBank and not self:IsRetailTabbedBank() then
        local bagIdx = _G.Enum and _G.Enum.BagIndex
        local keyringID = _G.KEYRING_CONTAINER or (bagIdx and bagIdx.Keyring)
        local mainBank = _G.BANK_CONTAINER
        if mainBank == nil and not (_G.C_Bank and _G.C_Bank.FetchPurchasedBankTabData) then
            mainBank = -1
        end
        if mainBank ~= nil and mainBank ~= keyringID and not (bagIdx and bagIdx.Keyring and mainBank == bagIdx.Keyring)
            and not seenIDs[mainBank] and self:GetNumContainerSlots(mainBank) > 0 then
            seenIDs[mainBank] = true
            tabs[#tabs + 1] = { id = mainBank, name = L["Bank"] or "Bank", icon = 133633, isClassicMain = true }
        end
        if Shared.IsRetailClient() then
            local reagentBank = _G.REAGENTBANK_CONTAINER or -3
            if not seenIDs[reagentBank] and self:GetNumContainerSlots(reagentBank) > 0 then
                seenIDs[reagentBank] = true
                tabs[#tabs + 1] = { id = reagentBank, name = L["Reagents"] or "Reagents", icon = 132853, isReagentBank = true }
            end
        end
        local playerBagMax = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
        local bankBagCount = _G.NUM_BANKBAGSLOTS or 7
        local numPurchased = (_G.GetNumBankSlots and _G.GetNumBankSlots()) or 0
        for idx = 1, bankBagCount do
            local bagID = playerBagMax + idx
            local hasBagSlots = self:IsCharacterBankOnlyBag(bagID, seenIDs)
            local invSlot = (_G.BankButtonIDToInvSlotID and _G.BankButtonIDToInvSlotID(idx, 1))
                or (_G.C_Container and _G.C_Container.ContainerIDToInventoryID and _G.C_Container.ContainerIDToInventoryID(bagID))
                or (_G.ContainerIDToInventoryID and _G.ContainerIDToInventoryID(bagID))
            local tex = invSlot and _G.GetInventoryItemTexture and _G.GetInventoryItemTexture("player", invSlot)
            if hasBagSlots or ((not seenIDs[bagID]) and (idx <= numPurchased) and not (_G.C_Bank and _G.C_Bank.FetchPurchasedBankTabData)) then
                seenIDs[bagID] = true
                local hasEquipped = (hasBagSlots == true) or (tex ~= nil)
                tabs[#tabs + 1] = {
                    id = bagID,
                    name = string.format("%s %d", L["Bank Bag"] or "Bag", idx),
                    icon = hasEquipped and (tex or 133648) or EMPTY_BAG_SLOT_TEXTURE,
                    isBankBag = true,
                    bankBagIndex = idx,
                    invSlot = invSlot,
                    hasEquippedBag = hasEquipped,
                }
            end
        end
    end

    return tabs
end

function BankMod:GetActiveBankType()
    local bt = _G.Enum and _G.Enum.BankType
    if self.activeBankType ~= nil then return self.activeBankType end
    return bt and bt.Character or 0
end

function BankMod:SetActiveBankType(bankType)
    if self.activeBankType == bankType then return end
    self.activeBankType = bankType
    self.activeTabID = nil
    self:RefreshBankWindow()
end

function BankMod:CanUseClassicBankBagSlots()
    local bankType = self:GetActiveBankType()
    local bt = _G.Enum and _G.Enum.BankType
    if bt and bankType ~= bt.Character then return false end
    if _G.C_Bank and _G.C_Bank.ShouldUsePlayerBagsInBank then
        return _G.C_Bank.ShouldUsePlayerBagsInBank() == true
    end
    return _G.GetNumBankSlots ~= nil and not (_G.C_Bank and _G.C_Bank.FetchPurchasedBankTabData)
end

--- Equip, swap, or pick up the physical bank bag represented by a top-bar tab.
function BankMod:HandleClassicBankBagSlotAction(tab)
    if not tab or not tab.isBankBag then return false end
    if tab.camelotBagSlot then
        local charBagIndex = _G.Enum and _G.Enum.BagIndex and _G.Enum.BagIndex.Characterbanktab
        if charBagIndex ~= nil and _G.C_Container and _G.C_Container.PickupContainerItem then
            ns.Utils.SafeCall(_G.C_Container.PickupContainerItem, charBagIndex, tab.camelotBagSlot)
            return true
        end
        return false
    end
    local invSlot = tab.invSlot
    if not invSlot and tab.bankBagIndex then
        invSlot = (_G.BankButtonIDToInvSlotID and _G.BankButtonIDToInvSlotID(tab.bankBagIndex, 1))
            or (_G.C_Container and _G.C_Container.ContainerIDToInventoryID and _G.C_Container.ContainerIDToInventoryID(tab.id))
            or (_G.ContainerIDToInventoryID and _G.ContainerIDToInventoryID(tab.id))
    end
    if not invSlot then return false end
    if _G.CursorHasItem and _G.CursorHasItem() and _G.PutItemInBag then
        ns.Utils.SafeCall(_G.PutItemInBag, invSlot)
        return true
    elseif _G.PickupInventoryItem then
        ns.Utils.SafeCall(_G.PickupInventoryItem, invSlot)
        return true
    end
    return false
end

function BankMod:CreateMainBankFrame()
    if self.mainFrame then return end
    local cfg = self.db.bankWindow or self.defaultSettings.bankWindow
    local bgC = self.db.bgColor or { r = 0.05, g = 0.05, b = 0.05, a = 0.95 }
    local brC = self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }

    local frame = CreateFrame("Frame", "RoithiBankFrame", UIParent, "BackdropTemplate")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(50)
    frame:SetScale(self.db.scale or 1.0)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        frame:SetBackdropColor(bgC.r, bgC.g, bgC.b, bgC.a)
        frame:SetBackdropBorderColor(brC.r, brC.g, brC.b, brC.a)
    end
    frame:SetSize(530, 460)
    frame:ClearAllPoints()
    frame:SetPoint(cfg.point or "CENTER", UIParent, cfg.point or "CENTER", cfg.x or -180, cfg.y or 40)

    if frame.RegisterForDrag then frame:RegisterForDrag("LeftButton") end
    frame:SetScript("OnDragStart", function(s) s:StartMoving() end)
    frame:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local pt, _, _, x, y = s:GetPoint(1)
        self.db.bankWindow = self.db.bankWindow or {}
        self.db.bankWindow.point = pt
        self.db.bankWindow.x = x
        self.db.bankWindow.y = y
    end)

    if _G.UISpecialFrames then
        local found = false
        for _, name in ipairs(_G.UISpecialFrames) do
            if name == "RoithiBankFrame" then found = true break end
        end
        if not found then table.insert(_G.UISpecialFrames, "RoithiBankFrame") end
    end
    frame:HookScript("OnHide", function()
        if self.isBankOpen then
            self:CloseBank()
        end
    end)

    frame:Hide()
    self.mainFrame = frame
    self:CreateBankHeader()
    self:CreateBankTabStrip()
    self:CreateBankCategoryBar()
    self:CreateBankSubFilterBar()
    self:CreateBankFooter()

    local purchaseTemplate = UsesModernBankPurchaseTemplate() and "BankPanelPurchaseButtonScriptTemplate" or nil
    local emptyBtn = Shared.CreateFlatButton(frame, 210, 32, L["Purchase Bank Tab"] or "Purchase Bank Tab", self, 12, purchaseTemplate)
    emptyBtn:SetPoint("CENTER", frame, "CENTER", 0, -10)
    if not purchaseTemplate then
        emptyBtn:SetScript("OnClick", function() self:PromptPurchaseTab() end)
    end
    SetPurchaseBankTypeAttribute(self, emptyBtn, self:GetActiveBankType())
    emptyBtn:Hide()
    self.emptyPurchaseBtn = emptyBtn
end

function BankMod:CreateBankHeader()
    local header = CreateFrame("Frame", nil, self.mainFrame)
    header:SetHeight(26)
    header:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 6, -6)
    header:SetPoint("TOPRIGHT", self.mainFrame, "TOPRIGHT", -6, -6)
    self.headerBar = header

    local closeBtn = CreateFrame("Button", nil, header)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 0, 0)
    local closeTex = closeBtn:CreateTexture(nil, "ARTWORK")
    closeTex:SetAllPoints(closeBtn)
    if closeTex.SetAtlas then closeTex:SetAtlas("common-icon-redx") else closeTex:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up") end
    closeBtn:SetScript("OnClick", function() self:CloseBank() end)

    local settingsBtn = CreateFrame("Button", nil, header)
    settingsBtn:SetSize(18, 18)
    settingsBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    local gearTex = settingsBtn:CreateTexture(nil, "ARTWORK")
    gearTex:SetAllPoints(settingsBtn)
    if gearTex.SetAtlas and _G.C_Texture and _G.C_Texture.GetAtlasInfo and _G.C_Texture.GetAtlasInfo("GM-icon-settings") then
        ns.Utils.SafeCall(gearTex.SetAtlas, gearTex, "GM-icon-settings")
    else
        gearTex:SetTexture("Interface\\WorldMap\\Gear_64Grey")
    end
    gearTex:SetVertexColor(0.75, 0.75, 0.75, 1)
    settingsBtn:SetScript("OnClick", function()
        if RoithiUI and RoithiUI.OpenSettings then RoithiUI:OpenSettings("bank") end
    end)
    settingsBtn:SetScript("OnEnter", function(b)
        gearTex:SetVertexColor(0, 0.85, 1, 1)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
            _G.GameTooltip:SetText(L["Bank Settings"] or "Bank Settings", 1, 1, 1)
            _G.GameTooltip:AddLine(L["Click to open RoithiUI Bank Settings."] or "Click to open RoithiUI Bank Settings.", 0.8, 0.8, 0.8, true)
            _G.GameTooltip:Show()
        end
    end)
    settingsBtn:SetScript("OnLeave", function()
        gearTex:SetVertexColor(0.75, 0.75, 0.75, 1)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
    end)

    local search = CreateFrame("EditBox", "RoithiBankSearchBox", header, "BackdropTemplate")
    search:SetHeight(22)
    search:SetPoint("LEFT", header, "LEFT", 0, 0)
    search:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
    if search.SetAutoFocus then search:SetAutoFocus(false) end
    if search.SetBackdrop then
        search:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        search:SetBackdropColor(0.10, 0.10, 0.10, 0.80)
        search:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
    end
    Shared.ApplyFont(self, search, 12, "searchFontSize", "")
    if search.SetTextInsets then search:SetTextInsets(6, 20, 0, 0) end
    if search.SetTextColor then search:SetTextColor(0.93, 0.95, 0.98, 1) end
    if search.SetScript then
        search:SetScript("OnEditFocusGained", function(s)
            if s.SetBackdropBorderColor then s:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0) end
        end)
        search:SetScript("OnEditFocusLost", function(s)
            if s.SetBackdropBorderColor then s:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0) end
        end)
    end

    local placeholder = search:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, placeholder, 12, "searchFontSize", "")
    placeholder:SetPoint("LEFT", search, "LEFT", 6, 0)
    placeholder:SetPoint("RIGHT", search, "RIGHT", -20, 0)
    placeholder:SetJustifyH("LEFT")
    placeholder:SetText(L["Search items (e.g. ring or trinket, type:gear)..."] or "Search items...")
    placeholder:SetTextColor(0.78, 0.82, 0.87, 0.70)
    self.searchPlaceholder = placeholder

    local clearBtn = CreateFrame("Button", nil, search)
    clearBtn:SetSize(14, 14)
    clearBtn:SetPoint("RIGHT", search, "RIGHT", -4, 0)
    local clearTex = clearBtn:CreateTexture(nil, "ARTWORK")
    clearTex:SetAllPoints(clearBtn)
    clearTex:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
    clearBtn:Hide()
    clearBtn:SetScript("OnClick", function()
        search:SetText("")
        if search.ClearFocus then search:ClearFocus() end
    end)
    search:SetScript("OnTextChanged", function(s)
        local txt = s:GetText() or ""
        self.searchText = txt
        placeholder:SetShown(txt == "")
        clearBtn:SetShown(txt ~= "")
        self:RefreshBankGrid()
    end)
    search:SetScript("OnEscapePressed", function(s)
        s:SetText("")
        if s.ClearFocus then s:ClearFocus() end
    end)
    self.searchBox = search
end

function BankMod:CreateBankTabStrip()
    local bar = CreateFrame("Frame", nil, self.mainFrame)
    bar:SetHeight(24)
    bar:SetPoint("TOPLEFT", self.headerBar, "BOTTOMLEFT", 0, -4)
    bar:SetPoint("TOPRIGHT", self.headerBar, "BOTTOMRIGHT", 0, -4)
    self.tabStrip = bar

    local charBtn = Shared.CreateFlatButton(bar, 88, 22, L["Personal Bank"] or "Personal Bank", self, 11)
    Shared.FitFlatButtonWidth(charBtn, 88, 16)
    charBtn:SetPoint("LEFT", bar, "LEFT", 0, 0)
    charBtn:SetScript("OnClick", function()
        local bt = _G.Enum and _G.Enum.BankType
        self:SetActiveBankType(bt and bt.Character or 0)
    end)
    self.charBankBtn = charBtn

    local warBtn = Shared.CreateFlatButton(bar, 68, 22, L["Warbank"] or "Warbank", self, 11)
    Shared.FitFlatButtonWidth(warBtn, 68, 16)
    warBtn:SetPoint("LEFT", charBtn, "RIGHT", 4, 0)
    warBtn:SetScript("OnClick", function()
        local bt = _G.Enum and _G.Enum.BankType
        if bt and bt.Account ~= nil then
            self:SetActiveBankType(bt.Account)
        end
    end)
    self.warbankBtn = warBtn

    local purchaseTemplate = UsesModernBankPurchaseTemplate() and "BankPanelPurchaseButtonScriptTemplate" or nil
    local buyTabBtn = Shared.CreateFlatButton(bar, 22, 22, "+", self, 12, purchaseTemplate)
    if not purchaseTemplate then
        buyTabBtn:SetScript("OnClick", function() self:PromptPurchaseTab() end)
    end
    SetPurchaseBankTypeAttribute(self, buyTabBtn, self:GetActiveBankType())
    buyTabBtn:SetScript("OnEnter", function(b)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
            _G.GameTooltip:SetText(L["Purchase Tab"] or "Purchase Tab", 1, 1, 1)
            local bankType = self:GetActiveBankType()
            local cost = nil
            if _G.C_Bank and _G.C_Bank.FetchNextPurchasableBankTabData then
                local ok, nextData = ns.Utils.SafeCall(_G.C_Bank.FetchNextPurchasableBankTabData, bankType)
                if ok and type(nextData) == "table" and nextData.tabCost then
                    cost = nextData.tabCost
                end
            elseif self:CanUseClassicBankBagSlots() and _G.GetBankSlotCost and _G.GetNumBankSlots then
                cost = _G.GetBankSlotCost(_G.GetNumBankSlots())
            end
            if cost and cost > 0 then
                local affordable = ((_G.GetMoney and _G.GetMoney()) or 0) >= cost
                _G.GameTooltip:AddLine(Shared.FormatCopper(cost), affordable and 0.2 or 1.0, affordable and 0.9 or 0.25, 0.25)
            end
            _G.GameTooltip:Show()
        end
    end)
    buyTabBtn:SetScript("OnLeave", function()
        if _G.GameTooltip then _G.GameTooltip:Hide() end
    end)
    self.buyTabBtn = buyTabBtn
end

function BankMod:PromptPurchaseTab()
    if UsesModernBankPurchaseTemplate() then return end
    if _G.GetNumBankSlots and _G.PurchaseSlot and _G.StaticPopup_Show then
        local numSlots = _G.GetNumBankSlots() or 0
        if numSlots >= (_G.NUM_BANKBAGSLOTS or 7) then return end
        local cost = (_G.GetBankSlotCost and _G.GetBankSlotCost(numSlots)) or 0
        local costStr = (cost > 0 and ((_G.GetMoneyString and _G.GetMoneyString(cost)) or Shared.FormatCopper(cost))) or ""
        _G.StaticPopup_Show("ROITHI_CONFIRM_BUY_BANK_SLOT", costStr)
    end
end

function BankMod:AcquireBankTabButton(index)
    if self.bankTabButtons[index] then return self.bankTabButtons[index] end
    local btn = CreateFrame("Button", nil, self.tabStrip, "BackdropTemplate")
    btn:SetSize(22, 22)
    if btn.RegisterForClicks then btn:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    if btn.RegisterForDrag then btn:RegisterForDrag("LeftButton") end
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
    end
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    btn.icon = icon

    local label = btn:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, label, 11, "categoryFontSize", "OUTLINE")
    label:SetPoint("LEFT", btn, "LEFT", 2, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
    if label.SetJustifyH then label:SetJustifyH("CENTER") end
    btn.label = label

    local countBadge = btn:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, countBadge, 9, nil, "OUTLINE")
    countBadge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    countBadge:SetTextColor(1.0, 0.85, 0.2, 1)
    countBadge:Hide()
    btn.countBadge = countBadge

    self.bankTabButtons[index] = btn
    return btn
end

local function UpdatePopupCheckboxVisual(btn, box, check)
    local isChecked = btn.checked == true
    check:SetShown(isChecked)
    if box.SetBackdropColor then
        if isChecked then
            box:SetBackdropColor(0.15, 0.35, 0.60, 0.55)
        else
            box:SetBackdropColor(0.10, 0.10, 0.10, 0.80)
        end
    end
    if box.SetBackdropBorderColor then
        if btn.hovered then
            box:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        elseif isChecked then
            box:SetBackdropBorderColor(0.30, 0.60, 1.0, 1.0)
        else
            box:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
        end
    end
end

local function CreatePopupCheckbox(parent, mod, labelText)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(130, 18)
    local box = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    box:SetSize(15, 15)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    if box.SetBackdrop then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        box:SetBackdropColor(0.10, 0.10, 0.10, 0.80)
        box:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
    end
    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetSize(13, 13)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    if check.SetTexture then check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check") end
    if check.SetTexCoord then check:SetTexCoord(0.16, 0.84, 0.16, 0.84) end
    if check.SetDesaturated then check:SetDesaturated(true) end
    if check.SetVertexColor then check:SetVertexColor(0.94, 0.96, 1.0, 1.0) end
    check:Hide()

    local lbl = btn:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, lbl, 11, "categoryFontSize", "NONE")
    lbl:SetPoint("LEFT", box, "RIGHT", 6, 0)
    lbl:SetText(labelText or "")
    lbl:SetTextColor(0.93, 0.95, 0.98, 1.0)
    btn.label = lbl

    btn.checked = false
    btn.SetChecked = function(selfBtn, state)
        selfBtn.checked = (state == true)
        UpdatePopupCheckboxVisual(selfBtn, box, check)
    end
    btn:SetScript("OnEnter", function(selfBtn)
        selfBtn.hovered = true
        UpdatePopupCheckboxVisual(selfBtn, box, check)
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        selfBtn.hovered = false
        UpdatePopupCheckboxVisual(selfBtn, box, check)
    end)
    btn:SetScript("OnClick", function(selfBtn)
        selfBtn:SetChecked(not selfBtn.checked)
        if selfBtn.onToggle then selfBtn.onToggle(selfBtn.checked) end
    end)
    return btn
end

local function RefreshPopupIconGrid(f)
    local icons = GetAvailableBankIcons()
    local perPage = 24
    local totalPages = math.max(1, math.ceil(#icons / perPage))
    if f.iconPage < 1 then f.iconPage = 1 end
    if f.iconPage > totalPages then f.iconPage = totalPages end
    local startIdx = (f.iconPage - 1) * perPage + 1
    for i = 1, perPage do
        local btn = f.iconButtons[i]
        local iconID = icons[startIdx + i - 1]
        if iconID then
            btn.iconID = iconID
            btn.tex:SetTexture(iconID)
            local selected = (tostring(f.selectedIcon) == tostring(iconID))
            if btn.SetBackdropBorderColor then
                btn:SetBackdropBorderColor(selected and 0.30 or 0.20, selected and 0.60 or 0.20, selected and 1.0 or 0.20, 1)
            end
            btn:Show()
        else
            btn.iconID = nil
            btn:Hide()
        end
    end
    f.previewIcon:SetTexture(f.selectedIcon or 133633)
    f.pageText:SetText(string.format("%d / %d", f.iconPage, totalPages))
end

local function CreatePopupIconPicker(f, mod)
    local section = CreateFrame("Frame", nil, f)
    section:SetSize(276, 152)
    section:SetPoint("TOPLEFT", f.nameRow, "BOTTOMLEFT", 0, -6)

    local lbl = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, lbl, 11, "categoryFontSize", "OUTLINE")
    lbl:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
    lbl:SetText(L["Select Icon"] or "Select Icon")
    lbl:SetTextColor(0.75, 0.75, 0.75, 1)

    local prevBtn = Shared.CreateFlatButton(section, 22, 16, "<", mod, 10)
    prevBtn:SetPoint("TOPRIGHT", section, "TOPRIGHT", -74, 2)
    local pageText = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, pageText, 10, nil, "OUTLINE")
    pageText:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
    pageText:SetWidth(42)
    local nextBtn = Shared.CreateFlatButton(section, 22, 16, ">", mod, 10)
    nextBtn:SetPoint("TOPRIGHT", section, "TOPRIGHT", 0, 2)

    prevBtn:SetScript("OnClick", function()
        f.iconPage = (f.iconPage or 1) - 1
        RefreshPopupIconGrid(f)
    end)
    nextBtn:SetScript("OnClick", function()
        f.iconPage = (f.iconPage or 1) + 1
        RefreshPopupIconGrid(f)
    end)
    f.pageText = pageText

    f.iconButtons = {}
    for i = 1, 24 do
        local btn = CreateFrame("Button", nil, section, "BackdropTemplate")
        btn:SetSize(30, 30)
        local col = (i - 1) % 8
        local row = math.floor((i - 1) / 8)
        btn:SetPoint("TOPLEFT", section, "TOPLEFT", col * 34, -(18 + row * 34))
        if btn.SetBackdrop then
            btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            btn:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
            btn:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
        end
        local tex = btn:CreateTexture(nil, "ARTWORK")
        tex:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
        tex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        if tex.SetTexCoord then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        btn.tex = tex
        btn:SetScript("OnClick", function(selfBtn)
            if selfBtn.iconID then
                f.selectedIcon = selfBtn.iconID
                RefreshPopupIconGrid(f)
            end
        end)
        f.iconButtons[i] = btn
    end
    f.iconSection = section
end

local function CreatePopupDepositSection(f, mod)
    local section = CreateFrame("Frame", nil, f)
    section:SetSize(276, 118)
    section:SetPoint("TOPLEFT", f.iconSection, "BOTTOMLEFT", 0, -4)

    local hdr = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, hdr, 11, "categoryFontSize", "NONE")
    hdr:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
    hdr:SetText(L["Assign Items"] or "Assign Items")
    hdr:SetTextColor(0.20, 0.80, 1.0, 1)

    f.flagCheckboxes = {}
    for idx, def in ipairs(DEPOSIT_FLAG_DEFS) do
        local cb = CreatePopupCheckbox(section, mod, L[def.labelKey] or def.fallbackLabel)
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        cb:SetPoint("TOPLEFT", section, "TOPLEFT", col * 140, -(16 + row * 20))
        cb.flagDef = def
        f.flagCheckboxes[idx] = cb
    end

    local expHdr = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, expHdr, 10, nil, "NONE")
    expHdr:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -84)
    expHdr:SetText(L["Expansion Filter"] or "Expansion Filter")
    expHdr:SetTextColor(0.78, 0.82, 0.87, 1)
    f.expHeader = expHdr

    local modes = {
        { id = "ALL", label = L["All"] or "All" },
        { id = "CURRENT", label = L["Current"] or "Current" },
        { id = "LEGACY", label = L["Legacy"] or "Legacy" },
    }
    f.expButtons = {}
    f.expMode = "ALL"
    for idx, m in ipairs(modes) do
        local b = Shared.CreateFlatButton(section, 86, 18, m.label, mod, 10)
        b:SetPoint("TOPLEFT", section, "TOPLEFT", (idx - 1) * 92, -100)
        b.modeId = m.id
        b:SetScript("OnClick", function()
            f.expMode = m.id
            for _, ob in ipairs(f.expButtons) do
                local active = (ob.modeId == f.expMode)
                if ob.SetBackdropBorderColor then
                    ob:SetBackdropBorderColor(active and 0.30 or 0.20, active and 0.60 or 0.20, active and 1.0 or 0.20, 1)
                end
                if ob.SetBackdropColor then
                    ob:SetBackdropColor(active and 0.15 or 0.10, active and 0.35 or 0.10, active and 0.60 or 0.10, active and 0.90 or 0.85)
                end
            end
        end)
        f.expButtons[idx] = b
    end
    f.depositSection = section
end

local function SaveCurrentGuildRankSelection(f)
    local info = f.targetTab
    if not (info and info.isGuildTab and _G.IsGuildLeader and _G.IsGuildLeader() and f.selectedRank) then return end
    if _G.GuildControlSetRank then ns.Utils.SafeCall(_G.GuildControlSetRank, f.selectedRank) end
    if _G.SetGuildBankTabPermissions then
        ns.Utils.SafeCall(_G.SetGuildBankTabPermissions, info.id, 1, f.guildViewCB.checked)
        ns.Utils.SafeCall(_G.SetGuildBankTabPermissions, info.id, 2, f.guildDepositCB.checked)
    end
    if _G.SetGuildBankTabItemWithdraw then
        local wd = tonumber(f.guildWithdrawEB:GetText()) or 0
        ns.Utils.SafeCall(_G.SetGuildBankTabItemWithdraw, info.id, math.max(0, math.floor(wd)))
    end
    if _G.GuildControlSaveRank and _G.GuildControlGetRankName then
        local rName = _G.GuildControlGetRankName(f.selectedRank)
        if rName then ns.Utils.SafeCall(_G.GuildControlSaveRank, rName) end
    end
end

local function LoadPopupGuildRank(f, rankIdx)
    local info = f.targetTab
    local numRanks = (_G.GuildControlGetNumRanks and _G.GuildControlGetNumRanks()) or 1
    if numRanks < 2 then
        f.guildRankLabel:SetText("-")
        return
    end
    if rankIdx < 2 then rankIdx = numRanks end
    if rankIdx > numRanks then rankIdx = 2 end
    f.selectedRank = rankIdx
    if _G.GuildControlSetRank then ns.Utils.SafeCall(_G.GuildControlSetRank, rankIdx) end
    local rankName = (_G.GuildControlGetRankName and _G.GuildControlGetRankName(rankIdx)) or ((L["Rank"] or "Rank") .. " " .. rankIdx)
    f.guildRankLabel:SetText(rankName)
    if _G.GetGuildBankTabPermissions and info then
        local isViewable, canDeposit, _, numWithdrawals = _G.GetGuildBankTabPermissions(info.id)
        f.guildViewCB:SetChecked(isViewable == true)
        f.guildDepositCB:SetChecked(canDeposit == true)
        f.guildWithdrawEB:SetText(tostring(numWithdrawals or 0))
    end
end

local function CreatePopupGuildPermsSection(f, mod)
    local section = CreateFrame("Frame", nil, f)
    section:SetSize(276, 90)
    section:SetPoint("TOPLEFT", f.iconSection, "BOTTOMLEFT", 0, -4)

    local hdr = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, hdr, 11, "categoryFontSize", "NONE")
    hdr:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
    hdr:SetText(L["Rank Permissions"] or "Rank Permissions")
    hdr:SetTextColor(0.20, 0.80, 1.0, 1)

    local prevR = Shared.CreateFlatButton(section, 22, 18, "<", mod, 10)
    prevR:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -18)
    local nextR = Shared.CreateFlatButton(section, 22, 18, ">", mod, 10)
    nextR:SetPoint("TOPRIGHT", section, "TOPRIGHT", 0, -18)
    local rLbl = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, rLbl, 11, "categoryFontSize", "OUTLINE")
    rLbl:SetPoint("LEFT", prevR, "RIGHT", 6, 0)
    rLbl:SetPoint("RIGHT", nextR, "LEFT", -6, 0)
    if rLbl.SetJustifyH then rLbl:SetJustifyH("CENTER") end
    f.guildRankLabel = rLbl

    prevR:SetScript("OnClick", function()
        SaveCurrentGuildRankSelection(f)
        LoadPopupGuildRank(f, (f.selectedRank or 2) - 1)
    end)
    nextR:SetScript("OnClick", function()
        SaveCurrentGuildRankSelection(f)
        LoadPopupGuildRank(f, (f.selectedRank or 2) + 1)
    end)

    local viewCB = CreatePopupCheckbox(section, mod, L["View Tab"] or "View Tab")
    viewCB:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -42)
    f.guildViewCB = viewCB

    local depCB = CreatePopupCheckbox(section, mod, L["Deposit Items"] or "Deposit Items")
    depCB:SetPoint("TOPLEFT", section, "TOPLEFT", 140, -42)
    f.guildDepositCB = depCB

    local wdLbl = section:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(mod, wdLbl, 11, "categoryFontSize", "OUTLINE")
    wdLbl:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -68)
    wdLbl:SetText(L["Withdrawals / Day"] or "Withdrawals / Day")

    local wdEB = CreateFrame("EditBox", nil, section, "BackdropTemplate")
    wdEB:SetSize(72, 20)
    wdEB:SetPoint("TOPRIGHT", section, "TOPRIGHT", 0, -64)
    if wdEB.SetTextInsets then wdEB:SetTextInsets(6, 6, 0, 0) end
    if wdEB.SetNumeric then wdEB:SetNumeric(true) end
    if wdEB.SetBackdrop then
        wdEB:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        wdEB:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
        wdEB:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
    end
    Shared.ApplyFont(mod, wdEB, 11, "searchFontSize", "")
    f.guildWithdrawEB = wdEB
    f.guildPermsSection = section
end

local function SaveTabSettingsPopup(f, mod)
    local info = f.targetTab
    if not info then return end
    local newName = f.editBox:GetText()
    local icon = f.selectedIcon or info.icon or 133633
    if info.isGuildTab then
        if _G.SetGuildBankTabInfo and _G.CanEditGuildBankTabInfo and _G.CanEditGuildBankTabInfo(info.id) then
            ns.Utils.SafeCall(_G.SetGuildBankTabInfo, info.id, newName, icon)
        end
        SaveCurrentGuildRankSelection(f)
        f:Hide()
        mod:RefreshGuildBankWindow()
        return
    end
    if info.isBankBag and _G.C_Container and _G.C_Container.SetBagSlotFlag then
        for _, cb in ipairs(f.flagCheckboxes) do
            local flag = ResolveBagSlotFlag(cb.flagDef.enumKey, cb.flagDef.fallback)
            ns.Utils.SafeCall(_G.C_Container.SetBagSlotFlag, info.id, flag, cb.checked)
        end
        f:Hide()
        mod:RefreshBankWindow()
        return
    end
    if info.isModernTab and _G.C_Bank and _G.C_Bank.UpdateBankTabSettings then
        local flags = 0
        for _, cb in ipairs(f.flagCheckboxes) do
            if cb.checked then
                flags = Shared.SetFlag(flags, ResolveBagSlotFlag(cb.flagDef.enumKey, cb.flagDef.fallback), true)
            end
        end
        local expFlag = GetBankExpansionFlag(f.expMode)
        if expFlag > 0 then flags = Shared.SetFlag(flags, expFlag, true) end
        ns.Utils.SafeCall(_G.C_Bank.UpdateBankTabSettings, info.bankType, info.id, newName, tostring(icon), flags)
    end
    f:Hide()
    mod:RefreshBankWindow()
end

function BankMod:OpenTabSettingsPopup(tabData, anchorFrame)
    if not tabData then return end
    local hasGuildPerm = tabData.isGuildTab and ((_G.CanEditGuildBankTabInfo and _G.CanEditGuildBankTabInfo(tabData.id)) or (_G.IsGuildLeader and _G.IsGuildLeader()))
    local hasBagFlags = tabData.isBankBag and _G.C_Container and _G.C_Container.SetBagSlotFlag
    local hasModernTab = tabData.isModernTab and _G.C_Bank and _G.C_Bank.UpdateBankTabSettings
    if not (hasGuildPerm or hasBagFlags or hasModernTab) then return end

    if not self.tabSettingsPopup then
        local f = CreateFrame("Frame", "RoithiBankTabSettingsFrame", UIParent, "BackdropTemplate")
        f:SetSize(292, 344)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        if f.SetBackdrop then
            f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
            f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
        end
        local title = f:CreateFontString(nil, "OVERLAY")
        Shared.ApplyFont(self, title, 13, "headerFontSize", "NONE")
        title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
        title:SetText(L["Tab Settings"] or "Tab Settings")
        if title.SetTextColor then title:SetTextColor(0.94, 0.96, 1.0, 1.0) end
        f.titleText = title

        local nameRow = CreateFrame("Frame", nil, f)
        nameRow:SetSize(276, 26)
        nameRow:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
        local prevIcon = nameRow:CreateTexture(nil, "ARTWORK")
        prevIcon:SetSize(24, 24)
        prevIcon:SetPoint("LEFT", nameRow, "LEFT", 0, 0)
        if prevIcon.SetTexCoord then prevIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        f.previewIcon = prevIcon

        local eb = CreateFrame("EditBox", nil, nameRow, "BackdropTemplate")
        eb:SetSize(246, 24)
        eb:SetPoint("LEFT", prevIcon, "RIGHT", 6, 0)
        if eb.SetAutoFocus then eb:SetAutoFocus(true) end
        if eb.SetTextInsets then eb:SetTextInsets(6, 6, 0, 0) end
        if eb.SetBackdrop then
            eb:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            eb:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
            eb:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
        end
        Shared.ApplyFont(self, eb, 12, "searchFontSize", "")
        f.nameRow = nameRow
        f.editBox = eb

        CreatePopupIconPicker(f, self)
        CreatePopupDepositSection(f, self)
        CreatePopupGuildPermsSection(f, self)

        local saveBtn = Shared.CreateFlatButton(f, 128, 22, L["Save"] or "Save", self, 11)
        saveBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 8)
        saveBtn:SetScript("OnClick", function() SaveTabSettingsPopup(f, self) end)
        f.saveBtn = saveBtn

        local cancelBtn = Shared.CreateFlatButton(f, 128, 22, L["Cancel"] or "Cancel", self, 11)
        cancelBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
        cancelBtn:SetScript("OnClick", function() f:Hide() end)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnEnterPressed", function() SaveTabSettingsPopup(f, self) end)
        self.tabSettingsPopup = f
    end

    local popup = self.tabSettingsPopup
    popup.targetTab = tabData
    popup.selectedIcon = tabData.icon or 133633
    popup.iconPage = 1
    popup.editBox:SetText(tabData.name or "")
    popup.nameRow:SetShown(not tabData.isBankBag)
    popup.iconSection:SetShown(not tabData.isBankBag)
    popup.depositSection:SetShown(tabData.isModernTab == true or tabData.isBankBag == true)

    local showGuildPerms = (tabData.isGuildTab == true) and (_G.IsGuildLeader ~= nil and _G.IsGuildLeader() == true)
    popup.guildPermsSection:SetShown(showGuildPerms)
    local showExpFilter = Shared.IsRetailClient() and (tabData.isModernTab == true)
    if popup.expHeader then popup.expHeader:SetShown(showExpFilter) end
    for _, ob in ipairs(popup.expButtons) do
        ob:SetShown(showExpFilter)
    end
    popup.depositSection:SetHeight(showExpFilter and 122 or 80)

    if tabData.isBankBag then
        popup.depositSection:ClearAllPoints()
        popup.depositSection:SetPoint("TOPLEFT", popup.titleText, "BOTTOMLEFT", 0, -8)
        popup.expMode = "ALL"
        popup:SetHeight(156)
        for _, cb in ipairs(popup.flagCheckboxes) do
            local flag = ResolveBagSlotFlag(cb.flagDef.enumKey, cb.flagDef.fallback)
            local active = (_G.C_Container and _G.C_Container.GetBagSlotFlag and _G.C_Container.GetBagSlotFlag(tabData.id, flag)) == true
            cb:SetChecked(active)
        end
    elseif tabData.isModernTab then
        popup.depositSection:ClearAllPoints()
        popup.depositSection:SetPoint("TOPLEFT", popup.iconSection, "BOTTOMLEFT", 0, -4)
        popup:SetHeight(showExpFilter and 380 or 336)
        local flags = tabData.depositFlags or 0
        for _, cb in ipairs(popup.flagCheckboxes) do
            cb:SetChecked(Shared.HasFlag(flags, ResolveBagSlotFlag(cb.flagDef.enumKey, cb.flagDef.fallback)))
        end
        if showExpFilter then
            if Shared.HasFlag(flags, GetBankExpansionFlag("CURRENT")) then
                popup.expMode = "CURRENT"
            elseif Shared.HasFlag(flags, GetBankExpansionFlag("LEGACY")) then
                popup.expMode = "LEGACY"
            else
                popup.expMode = "ALL"
            end
            for _, ob in ipairs(popup.expButtons) do
                local active = (ob.modeId == popup.expMode)
                if ob.SetBackdropBorderColor then
                    ob:SetBackdropBorderColor(active and 0.30 or 0.20, active and 0.60 or 0.20, active and 1.0 or 0.20, 1)
                end
                if ob.SetBackdropColor then
                    ob:SetBackdropColor(active and 0.15 or 0.10, active and 0.35 or 0.10, active and 0.60 or 0.10, active and 0.90 or 0.85)
                end
            end
        else
            popup.expMode = "ALL"
        end
        RefreshPopupIconGrid(popup)
    else
        popup:SetHeight(showGuildPerms and 348 or 254)
        RefreshPopupIconGrid(popup)
        if showGuildPerms then
            LoadPopupGuildRank(popup, 2)
        end
    end
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", anchorFrame or self.mainFrame, "TOPRIGHT", 6, 0)
    popup:Show()
end

function BankMod:UpdateBankTabStrip(tabs)
    self:EnsureValidActiveTab(tabs)
    local hasWar = self:HasWarbankSupport()
    self.charBankBtn:SetShown(hasWar)
    self.warbankBtn:SetShown(hasWar)
    if hasWar then
        Shared.FitFlatButtonWidth(self.charBankBtn, 88, 16)
        Shared.FitFlatButtonWidth(self.warbankBtn, 68, 16)
    end
    local anchorTarget = hasWar and self.warbankBtn or nil
    local activeType = self:GetActiveBankType()
    local bt = _G.Enum and _G.Enum.BankType
    local isWar = bt and (activeType == bt.Account)
    local isRetail = self:IsRetailTabbedBank()

    if self.charBankBtn.SetBackdropBorderColor then
        self.charBankBtn:SetBackdropBorderColor((not isWar) and 0.30 or 0.20, (not isWar) and 0.60 or 0.20, (not isWar) and 1.0 or 0.20, 1.0)
        self.charBankBtn:SetBackdropColor((not isWar) and 0.15 or 0.10, (not isWar) and 0.35 or 0.10, (not isWar) and 0.60 or 0.10, (not isWar) and 0.90 or 0.85)
    end
    if self.warbankBtn.SetBackdropBorderColor then
        self.warbankBtn:SetBackdropBorderColor(isWar and 0.30 or 0.20, isWar and 0.60 or 0.20, isWar and 1.0 or 0.20, 1.0)
        self.warbankBtn:SetBackdropColor(isWar and 0.15 or 0.10, isWar and 0.35 or 0.10, isWar and 0.60 or 0.10, isWar and 0.90 or 0.85)
    end

    local allBtn = self:AcquireBankTabButton(1)
    local lastBtn = anchorTarget
    local nextBtnPoolIdx = 2
    if not isRetail then
        allBtn:SetSize(44, 22)
        allBtn:ClearAllPoints()
        if anchorTarget then
            allBtn:SetPoint("LEFT", anchorTarget, "RIGHT", 8, 0)
        else
            allBtn:SetPoint("LEFT", self.tabStrip, "LEFT", 0, 0)
        end
        allBtn.icon:Hide()
        allBtn.countBadge:Hide()
        allBtn.label:Show()
        allBtn.label:SetText(L["All Tabs"] or "All")
        Shared.FitFlatButtonWidth(allBtn, 44, 16)
        allBtn:SetScript("OnClick", function()
            self.activeTabID = "ALL"
            self:RefreshBankGrid()
        end)
        allBtn:SetScript("OnDragStart", nil)
        allBtn:SetScript("OnReceiveDrag", nil)
        allBtn:SetScript("OnEnter", nil)
        allBtn:SetScript("OnLeave", nil)
        if allBtn.icon and allBtn.icon.SetVertexColor then allBtn.icon:SetVertexColor(1, 1, 1, 1) end
        allBtn:Show()
        local isAllActive = (self.activeTabID == "ALL")
        if allBtn.SetBackdropBorderColor then
            allBtn:SetBackdropBorderColor(isAllActive and 0.30 or 0.20, isAllActive and 0.60 or 0.20, isAllActive and 1.0 or 0.20, 1.0)
            allBtn:SetBackdropColor(isAllActive and 0.15 or 0.10, isAllActive and 0.35 or 0.10, isAllActive and 0.60 or 0.10, 0.90)
        end
        lastBtn = allBtn
    else
        allBtn:Hide()
    end

    local isCrossFiltering = self:IsCrossTabFilteringActive()
    for idx, tab in ipairs(tabs) do
        local btn = self:AcquireBankTabButton(nextBtnPoolIdx)
        nextBtnPoolIdx = nextBtnPoolIdx + 1
        btn:SetSize(22, 22)
        btn:ClearAllPoints()
        if lastBtn then
            btn:SetPoint("LEFT", lastBtn, "RIGHT", (lastBtn == anchorTarget) and 8 or 3, 0)
        else
            btn:SetPoint("LEFT", self.tabStrip, "LEFT", 0, 0)
        end
        btn.label:Hide()
        btn.icon:Show()
        btn.icon:SetTexture(tab.icon or 133633)
        if btn.icon.SetVertexColor then
            if tab.isBankBag and tab.hasEquippedBag == false then
                btn.icon:SetVertexColor(0.65, 0.65, 0.65, 0.85)
            else
                btn.icon:SetVertexColor(1, 1, 1, 1)
            end
        end

        local matchCount = self.tabMatchCounts[tab.id]
        if isCrossFiltering and matchCount ~= nil then
            btn.countBadge:SetText(tostring(matchCount))
            btn.countBadge:SetShown(matchCount > 0)
            btn.icon:SetAlpha((matchCount > 0) and 1.0 or 0.35)
        else
            btn.countBadge:Hide()
            btn.icon:SetAlpha(1.0)
        end

        local isSelected = (not isCrossFiltering) and (self.activeTabID == tab.id)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(isSelected and 0.30 or 0.20, isSelected and 0.60 or 0.20, isSelected and 1.0 or 0.20, 1.0)
            btn:SetBackdropColor(isSelected and 0.15 or 0.10, isSelected and 0.35 or 0.10, isSelected and 0.60 or 0.10, 0.90)
        end
        local canConfigure = tab.isModernTab or (tab.isBankBag and _G.C_Container and _G.C_Container.SetBagSlotFlag ~= nil)
        btn:SetScript("OnClick", function(_, mouseBtn)
            if mouseBtn == "RightButton" and canConfigure then
                self:OpenTabSettingsPopup(tab)
            elseif tab.isBankBag then
                local hasCursor = _G.CursorHasItem and _G.CursorHasItem()
                local shiftDown = _G.IsShiftKeyDown and _G.IsShiftKeyDown()
                local altDown = _G.IsAltKeyDown and _G.IsAltKeyDown()
                if hasCursor or shiftDown or altDown or tab.hasEquippedBag == false then
                    self:HandleClassicBankBagSlotAction(tab)
                else
                    self.activeTabID = (self.activeTabID == tab.id) and "ALL" or tab.id
                    self:RefreshBankGrid()
                end
            elseif isRetail then
                self.activeTabID = tab.id
                self:RefreshBankGrid()
            else
                self.activeTabID = (self.activeTabID == tab.id) and "ALL" or tab.id
                self:RefreshBankGrid()
            end
        end)
        if tab.isBankBag then
            btn:SetScript("OnDragStart", function()
                self:HandleClassicBankBagSlotAction(tab)
            end)
            btn:SetScript("OnReceiveDrag", function()
                self:HandleClassicBankBagSlotAction(tab)
            end)
        else
            btn:SetScript("OnDragStart", nil)
            btn:SetScript("OnReceiveDrag", nil)
        end
        btn:SetScript("OnEnter", function(b)
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
                if tab.isBankBag then
                    local charBankTabBag = _G.Enum and _G.Enum.BagIndex and _G.Enum.BagIndex.Characterbanktab
                    if tab.camelotBagSlot and charBankTabBag ~= nil and tab.hasEquippedBag ~= false and _G.GameTooltip.SetBagItem then
                        _G.GameTooltip:SetBagItem(charBankTabBag, tab.camelotBagSlot)
                    elseif tab.invSlot and tab.hasEquippedBag ~= false and _G.GameTooltip.SetInventoryItem then
                        _G.GameTooltip:SetInventoryItem("player", tab.invSlot)
                    else
                        _G.GameTooltip:SetText((tab.hasEquippedBag == false) and (L["Empty Bag Slot"] or "Empty Bag Slot") or (tab.name or ""), 1, 1, 1)
                    end
                    local hint = (tab.hasEquippedBag == false)
                        and (L["Drag or click to equip a bag"] or "Drag or click to equip a bag")
                        or (L["Click to filter | Drag or Shift/Alt-click to swap bag"] or "Click to filter | Drag or Shift/Alt-click to swap bag")
                    _G.GameTooltip:AddLine(hint, 0.2, 0.9, 0.2)
                else
                    _G.GameTooltip:SetText(tab.name or "", 1, 1, 1)
                end
                if canConfigure then
                    _G.GameTooltip:AddLine(L["Right-click for Tab Settings"] or "Right-click for Tab Settings", 0.2, 0.8, 1)
                end
                _G.GameTooltip:Show()
            end
        end)
        btn:SetScript("OnLeave", function()
            if _G.GameTooltip then _G.GameTooltip:Hide() end
        end)
        btn:Show()
        lastBtn = btn
    end

    for idx = nextBtnPoolIdx, #self.bankTabButtons do
        self.bankTabButtons[idx]:Hide()
    end

    SetPurchaseBankTypeAttribute(self, self.buyTabBtn, activeType)
    local canBuy = false
    if _G.C_Bank and _G.C_Bank.CanPurchaseBankTab then
        canBuy = (_G.C_Bank.CanPurchaseBankTab(activeType) == true)
    elseif self:CanUseClassicBankBagSlots() and _G.GetNumBankSlots then
        canBuy = (_G.GetNumBankSlots() < (_G.NUM_BANKBAGSLOTS or 7))
    end
    self.buyTabBtn:SetShown(canBuy)
    if canBuy then
        self.buyTabBtn:ClearAllPoints()
        if lastBtn then
            self.buyTabBtn:SetPoint("LEFT", lastBtn, "RIGHT", (lastBtn == anchorTarget) and 8 or 4, 0)
        else
            self.buyTabBtn:SetPoint("LEFT", self.tabStrip, "LEFT", 0, 0)
        end
    end
end

local BASE_BANK_CATEGORIES = {
    { id = "ALL", key = "All" },
    { id = "FAVORITES", key = "Favorites" },
    { id = "GEAR", key = "Gear" },
    { id = "CONSUMABLES", key = "Consumables" },
    { id = "REAGENTS", key = "Reagents" },
    { id = "QUEST", key = "Quest" },
    { id = "JUNK", key = "Junk" },
    { id = "MISC", key = "Misc" },
}

function BankMod:GetOrderedBankCategories()
    local list = {}
    for _, cat in ipairs(BASE_BANK_CATEGORIES) do
        list[#list + 1] = { id = cat.id, name = L[cat.key] or cat.key }
    end
    local bagsMod = Shared.GetBagsMod()
    local custom = (self.db and self.db.customFilters) or (bagsMod and bagsMod.db and bagsMod.db.customFilters)
    if custom and type(custom) == "table" then
        for _, c in ipairs(custom) do
            if c and c.id then
                list[#list + 1] = { id = c.id, name = c.name or c.id }
            end
        end
    end
    return list
end

function BankMod:CreateBankCategoryBar()
    local bar = CreateFrame("Frame", nil, self.mainFrame)
    bar:SetHeight(24)
    bar:SetPoint("TOPLEFT", self.tabStrip, "BOTTOMLEFT", 0, -4)
    bar:SetPoint("TOPRIGHT", self.tabStrip, "BOTTOMRIGHT", 0, -4)
    self.catBar = bar
end

function BankMod:CreateBankSubFilterBar()
    local sub = CreateFrame("Frame", nil, self.mainFrame)
    sub:SetHeight(22)
    sub:SetPoint("TOPLEFT", self.catBar, "BOTTOMLEFT", 0, -2)
    sub:SetPoint("TOPRIGHT", self.catBar, "BOTTOMRIGHT", 0, -2)
    sub:Hide()
    self.subFilterBar = sub
end

local rowReqWidths = {}

local function MeasureTextWidth(fontString, fallbackText)
    local w = 0
    if fontString then
        if fontString.GetUnboundedStringWidth then
            w = fontString:GetUnboundedStringWidth() or 0
        elseif fontString.GetStringWidth then
            w = fontString:GetStringWidth() or 0
        end
    end
    if w <= 0 then
        local txt = fallbackText or (fontString and fontString.GetText and fontString:GetText()) or ""
        txt = tostring(txt):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        w = #txt * 7
    end
    return math.ceil(w)
end

local function LayoutFlatButtonRows(bar, buttons, count, availW, btnH, gap, minW)
    if count <= 0 then
        bar:SetHeight(1)
        return 0
    end
    local totalReqW = 0
    local maxReqW = minW
    for i = 1, count do
        local btn = buttons[i]
        local req = math.min(availW, math.max(minW, MeasureTextWidth(btn and btn.label) + 14))
        rowReqWidths[i] = req
        totalReqW = totalReqW + req
        if req > maxReqW then maxReqW = req end
    end
    totalReqW = totalReqW + math.max(0, count - 1) * gap

    local numRows = 1
    local perRow = count
    if totalReqW > availW then
        numRows = count
        perRow = 1
        for candidateRows = 2, count do
            local candidatePerRow = math.ceil(count / candidateRows)
            local fitsAll = true
            for r = 0, candidateRows - 1 do
                local s = r * candidatePerRow + 1
                local e = math.min(count, s + candidatePerRow - 1)
                if s <= e then
                    local rowSum = math.max(0, e - s) * gap
                    for idx = s, e do
                        rowSum = rowSum + rowReqWidths[idx]
                    end
                    if rowSum > availW then
                        fitsAll = false
                        break
                    end
                end
            end
            if fitsAll then
                numRows = candidateRows
                perRow = candidatePerRow
                break
            end
        end
    end

    local useUniform = (maxReqW * perRow + math.max(0, perRow - 1) * gap) <= availW
    local uniformW = useUniform and math.floor((availW - math.max(0, perRow - 1) * gap) / perRow) or nil

    for r = 0, numRows - 1 do
        local startIdx = r * perRow + 1
        local endIdx = math.min(count, startIdx + perRow - 1)
        if startIdx <= endIdx then
            local rowCount = endIdx - startIdx + 1
            local y = -(2 + r * (btnH + gap))
            if useUniform then
                for idx = startIdx, endIdx do
                    local btn = buttons[idx]
                    btn:ClearAllPoints()
                    btn:SetSize(uniformW, btnH)
                    btn:SetPoint("TOPLEFT", bar, "TOPLEFT", (idx - startIdx) * (uniformW + gap), y)
                end
            else
                local rowReqSum = math.max(0, rowCount - 1) * gap
                for idx = startIdx, endIdx do
                    rowReqSum = rowReqSum + rowReqWidths[idx]
                end
                local extra = math.max(0, availW - rowReqSum)
                local baseAdd = math.floor(extra / rowCount)
                local rem = extra % rowCount
                local x = 0
                for idx = startIdx, endIdx do
                    local offset = idx - startIdx
                    local w = rowReqWidths[idx] + baseAdd + ((offset < rem) and 1 or 0)
                    local btn = buttons[idx]
                    btn:ClearAllPoints()
                    btn:SetSize(w, btnH)
                    btn:SetPoint("TOPLEFT", bar, "TOPLEFT", x, y)
                    x = x + w + gap
                end
            end
        end
    end

    for i = 1, count do rowReqWidths[i] = nil end
    local barH = numRows * btnH + math.max(0, numRows - 1) * gap + 4
    bar:SetHeight(barH)
    return barH
end

function BankMod:UpdateBankCategoryBar(frameW)
    if not self.catBar then return 0 end
    local showCats = (self.db.showCategories ~= false)
    self.catBar:SetShown(showCats)
    if not showCats then
        self.catBar:SetHeight(1)
        return 4
    end
    local cats = self:GetOrderedBankCategories()
    local availW = math.max(300, (frameW or 540) - 12)
    local count = #cats
    for idx, cat in ipairs(cats) do
        local btn = self.categoryButtons[idx]
        if not btn then
            btn = Shared.CreateFlatButton(self.catBar, 60, 20, cat.name, self, 11)
            self.categoryButtons[idx] = btn
        end
        btn.catId = cat.id
        btn.label:SetText(cat.name)
        btn:SetScript("OnClick", function()
            self.activeCategory = cat.id
            self:RefreshBankGrid()
        end)
        local active = (self.activeCategory == cat.id)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(active and 0.30 or 0.20, active and 0.60 or 0.20, active and 1.0 or 0.20, 1.0)
            btn:SetBackdropColor(active and 0.15 or 0.10, active and 0.35 or 0.10, active and 0.60 or 0.10, 0.90)
        end
        btn:Show()
    end
    for idx = count + 1, #self.categoryButtons do
        self.categoryButtons[idx]:Hide()
    end
    local barH = LayoutFlatButtonRows(self.catBar, self.categoryButtons, count, availW, 20, 3, 40)
    return barH + 4
end

function BankMod:UpdateBankSubFilterBar(frameW)
    if not self.subFilterBar then return 0 end
    local showCats = (self.db.showCategories ~= false)
    local activeCat = self.activeCategory or "ALL"
    local defs = nil
    local activeKey = nil
    if showCats and (activeCat == "GEAR" or activeCat == "REAGENTS") then
        defs = (Shared.GetSubFiltersForCategory and Shared.GetSubFiltersForCategory(activeCat))
            or ((activeCat == "GEAR" and Shared.GEAR_SUB_FILTERS) or Shared.REAGENT_SUB_FILTERS)
        activeKey = (activeCat == "GEAR" and self.activeGearSubFilter) or self.activeReagentSubFilter or "ALL"
    end
    if not defs or #defs <= 1 then
        if activeCat == "GEAR" then self.activeGearSubFilter = "ALL"
        elseif activeCat == "REAGENTS" then self.activeReagentSubFilter = "ALL" end
        self.subFilterBar:Hide()
        return 0
    end
    local validActive = false
    for _, sf in ipairs(defs) do
        if sf.id == activeKey then validActive = true break end
    end
    if not validActive then
        activeKey = "ALL"
        if activeCat == "GEAR" then self.activeGearSubFilter = "ALL" else self.activeReagentSubFilter = "ALL" end
    end
    self.subFilterBar:Show()
    local availW = math.max(300, (frameW or 540) - 12)
    local count = #defs
    for idx, sf in ipairs(defs) do
        local btn = self.subFilterButtons[idx]
        if not btn then
            btn = Shared.CreateFlatButton(self.subFilterBar, 60, 18, L[sf.shortKey] or sf.shortKey, self, 10)
            self.subFilterButtons[idx] = btn
        end
        btn.label:SetText(L[sf.shortKey] or sf.shortKey)
        btn:SetScript("OnClick", function()
            if activeCat == "GEAR" then
                self.activeGearSubFilter = sf.id
            else
                self.activeReagentSubFilter = sf.id
            end
            self:RefreshBankGrid()
        end)
        local active = (activeKey == sf.id)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(active and 0.30 or 0.20, active and 0.60 or 0.20, active and 1.0 or 0.20, 1.0)
            btn:SetBackdropColor(active and 0.15 or 0.10, active and 0.35 or 0.10, active and 0.60 or 0.10, 0.90)
        end
        btn:Show()
    end
    for idx = count + 1, #self.subFilterButtons do
        self.subFilterButtons[idx]:Hide()
    end
    local barH = LayoutFlatButtonRows(self.subFilterBar, self.subFilterButtons, count, availW, 18, 3, 40)
    return barH + 2
end

local function GetBagSlotItemID(bag, slot, info, loc)
    if info and info.itemID then return info.itemID end
    if _G.C_Container and _G.C_Container.GetContainerItemInfo then
        local cInfo = _G.C_Container.GetContainerItemInfo(bag, slot)
        if cInfo and cInfo.itemID then return cInfo.itemID end
    end
    if _G.C_Item and _G.C_Item.GetItemID and loc then
        return _G.C_Item.GetItemID(loc)
    end
    return nil
end

local function IsAutoDepositReagentsEnabled()
    if _G.GetCVarBool then
        local ok, enabled = ns.Utils.SafeCall(_G.GetCVarBool, "bankAutoDepositReagents")
        if ok and enabled ~= nil then
            return enabled == true
        end
    end
    return true
end

local function ItemMatchesBankTabDepositFlags(tabs, meta, quality)
    if not tabs or #tabs == 0 then return false end
    local fEquip = ResolveBagSlotFlag("ClassEquipment", 0x2)
    local fCons = ResolveBagSlotFlag("ClassConsumables", 0x4)
    local fProf = ResolveBagSlotFlag("ClassProfessionGoods", 0x8)
    local fReag = ResolveBagSlotFlag("ClassReagents", 0x80)
    local fJunk = ResolveBagSlotFlag("ClassJunk", 0x10)
    local fCurExp = ResolveBagSlotFlag("ExpansionCurrent", 0x100)
    local fLegExp = ResolveBagSlotFlag("ExpansionLegacy", 0x200)
    local classID = meta and meta.classID
    local isReagent = meta and meta.isCraftingReagent == true
    local expID = meta and meta.expID
    local curExp = _G.GetServerExpansionLevel and _G.GetServerExpansionLevel() or nil

    for _, tab in ipairs(tabs) do
        local flags = tab and tab.depositFlags or 0
        if flags > 0 then
            local classMatch = (Shared.HasFlag(flags, fEquip) and (classID == 2 or classID == 4))
                or (Shared.HasFlag(flags, fCons) and classID == 0)
                or (Shared.HasFlag(flags, fProf) and classID == 7)
                or (Shared.HasFlag(flags, fReag) and (isReagent or classID == 5))
                or (Shared.HasFlag(flags, fJunk) and quality == 0)
            if classMatch then
                local wantCur = Shared.HasFlag(flags, fCurExp)
                local wantLeg = Shared.HasFlag(flags, fLegExp)
                if (not wantCur and not wantLeg) or (not curExp) or (expID == nil) then
                    return true
                elseif (wantCur and expID >= curExp) or (wantLeg and expID < curExp) then
                    return true
                end
            end
        end
    end
    return false
end

function BankMod:ShouldIgnoreFavoritesOnAutoDeposit()
    return not (self.db and self.db.ignoreFavoritesOnAutoDeposit == false)
end

function BankMod:IsBagItemEligibleForAutoDeposit(bankType, bag, slot, info, loc, tabs, includeReagents)
    if not info or info.isLocked or not info.itemID then return false end
    if _G.C_Bank and _G.C_Bank.IsItemAllowedInBankType then
        if not _G.C_Bank.IsItemAllowedInBankType(bankType, loc) then
            return false
        end
    end
    local link = info.hyperlink or info.hyperLink
    local meta = Shared.BuildStaticItemMeta(info.itemID, link, info.quality or 1)
    local bt = _G.Enum and _G.Enum.BankType
    if bt and bankType == bt.Account then
        if info.isBound == true or (_G.C_Item and _G.C_Item.IsBoundToAccountUntilEquip and _G.C_Item.IsBoundToAccountUntilEquip(loc)) then
            return true
        end
        if includeReagents and meta and meta.isCraftingReagent == true then
            return true
        end
        if ItemMatchesBankTabDepositFlags(tabs, meta, info.quality) then
            return true
        end
        return false
    end
    if meta and meta.isCraftingReagent == true then
        return true
    end
    return ItemMatchesBankTabDepositFlags(tabs, meta, info.quality)
end

function BankMod:HasRefundableWarboundItems()
    if not (_G.ItemLocation and _G.C_Item and _G.C_Bank) then return false end
    local maxBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    local bt = _G.Enum and _G.Enum.BankType
    if not (bt and bt.Account) then return false end
    local favs = self:ShouldIgnoreFavoritesOnAutoDeposit() and Shared.GetSharedFavorites(self) or nil
    for bag = 0, maxBag do
        local num = self:GetNumContainerSlots(bag)
        for slot = 1, num do
            local loc = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
            if loc and _G.C_Item.DoesItemExist and _G.C_Item.DoesItemExist(loc) then
                local itemID = GetBagSlotItemID(bag, slot, nil, loc)
                if not (favs and itemID and favs[itemID]) then
                    local isWar = _G.C_Item.IsBoundToAccountUntilEquip and _G.C_Item.IsBoundToAccountUntilEquip(loc)
                    local allowed = _G.C_Bank.IsItemAllowedInBankType and _G.C_Bank.IsItemAllowedInBankType(bt.Account, loc)
                    if isWar and allowed and _G.C_Item.CanBeRefunded and _G.C_Item.CanBeRefunded(loc) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function BankMod:DepositWarbankItems(ignoreRefundable, skipRefundableOnly)
    local bt = _G.Enum and _G.Enum.BankType
    if not (_G.C_Bank and _G.C_Container and _G.C_Container.UseContainerItem and bt and bt.Account) then return 0 end
    if (not ignoreRefundable) and (not skipRefundableOnly) and self:HasRefundableWarboundItems() then
        if _G.StaticPopup_Show then
            _G.StaticPopup_Show("ROITHI_CONFIRM_WARBANK_DEPOSIT_REFUNDABLE")
        end
        return 0
    end
    local moved = 0
    local maxBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    local favs = self:ShouldIgnoreFavoritesOnAutoDeposit() and Shared.GetSharedFavorites(self) or nil
    for bag = 0, maxBag do
        local num = self:GetNumContainerSlots(bag)
        for slot = 1, num do
            if _G.ItemLocation and _G.C_Item and _G.C_Item.DoesItemExist then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
                if loc and _G.C_Item.DoesItemExist(loc) then
                    local itemID = GetBagSlotItemID(bag, slot, nil, loc)
                    if not (favs and itemID and favs[itemID]) then
                        local isWar = _G.C_Item.IsBoundToAccountUntilEquip and _G.C_Item.IsBoundToAccountUntilEquip(loc)
                        local allowed = _G.C_Bank.IsItemAllowedInBankType and _G.C_Bank.IsItemAllowedInBankType(bt.Account, loc)
                        local isRefund = _G.C_Item.CanBeRefunded and _G.C_Item.CanBeRefunded(loc)
                        if isWar and allowed and ((not skipRefundableOnly) or (not isRefund)) then
                            ns.Utils.SafeCall(_G.C_Container.UseContainerItem, bag, slot, nil, bt.Account, false)
                            moved = moved + 1
                        end
                    end
                end
            end
        end
    end
    return moved
end

local function CanInteractWithBankType(self, expectedBankType)
    if (self.IsEnabled and not self:IsEnabled()) or (self.db and self.db.enabled == false) then return false end
    if not self.isBankOpen or self.isGuildBankOpen then return false end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return false end
    if expectedBankType ~= nil and self:GetActiveBankType() ~= expectedBankType then return false end
    if (_G.MerchantFrame and _G.MerchantFrame.IsShown and _G.MerchantFrame:IsShown())
        or (_G.MailFrame and _G.MailFrame.IsShown and _G.MailFrame:IsShown())
        or (_G.TradeFrame and _G.TradeFrame.IsShown and _G.TradeFrame:IsShown())
        or (_G.AuctionHouseFrame and _G.AuctionHouseFrame.IsShown and _G.AuctionHouseFrame:IsShown())
        or (_G.AuctionFrame and _G.AuctionFrame.IsShown and _G.AuctionFrame:IsShown()) then
        return false
    end
    return true
end

function BankMod:ShouldDepositBagClickToWarbank()
    local bt = _G.Enum and _G.Enum.BankType
    if not (bt and bt.Account ~= nil) then return false end
    return CanInteractWithBankType(self, bt.Account)
end

function BankMod:DepositSingleBagItemToWarbank(bag, slot, ignoreRefundable, expectedGUID)
    if bag == nil or slot == nil then return false end
    if not self:ShouldDepositBagClickToWarbank() then return false end
    local bt = _G.Enum and _G.Enum.BankType
    if not (_G.C_Container and _G.C_Container.UseContainerItem and bt and bt.Account ~= nil) then
        return false
    end
    if _G.ItemLocation and _G.C_Item and _G.C_Item.DoesItemExist then
        local loc = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
        if not (loc and _G.C_Item.DoesItemExist(loc)) then
            return false
        end
        if expectedGUID ~= nil and _G.C_Item.GetItemGUID and _G.C_Item.GetItemGUID(loc) ~= expectedGUID then
            return false
        end
        if not ignoreRefundable and _G.C_Item.CanBeRefunded and _G.C_Item.CanBeRefunded(loc) then
            local allowed = true
            if _G.C_Bank and _G.C_Bank.IsItemAllowedInBankType then
                allowed = _G.C_Bank.IsItemAllowedInBankType(bt.Account, loc) == true
            end
            if allowed then
                local itemGUID = _G.C_Item.GetItemGUID and _G.C_Item.GetItemGUID(loc) or nil
                if _G.StaticPopup_Show then
                    _G.StaticPopup_Show("ROITHI_CONFIRM_WARBANK_DEPOSIT_REFUNDABLE", nil, nil, { bag = bag, slot = slot, guid = itemGUID })
                end
                return false
            end
        end
    end
    ns.Utils.SafeCall(_G.C_Container.UseContainerItem, bag, slot, nil, bt.Account, false)
    return true
end

function BankMod:HasFavoritedAutoDepositCandidate(bankType)
    if not self:ShouldIgnoreFavoritesOnAutoDeposit() then return false end
    local favs = Shared.GetSharedFavorites(self)
    if not (favs and next(favs)) then return false end
    if not (_G.C_Container and _G.C_Container.GetContainerItemInfo and _G.ItemLocation and _G.C_Item and _G.C_Item.DoesItemExist) then
        return false
    end
    local tabs = self:GetBankTabs(bankType)
    local includeReagents = IsAutoDepositReagentsEnabled()
    local maxBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local num = self:GetNumContainerSlots(bag)
        for slot = 1, num do
            local info = _G.C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and favs[info.itemID] then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
                if loc and _G.C_Item.DoesItemExist(loc) and self:IsBagItemEligibleForAutoDeposit(bankType, bag, slot, info, loc, tabs, includeReagents) then
                    return true
                end
            end
        end
    end
    return false
end

local depositScratchBags = {}
local depositScratchSlots = {}

function BankMod:AutoDepositFiltered(bankType, ignoreRefundable)
    if bankType == nil or not CanInteractWithBankType(self, bankType) then return 0 end
    if not (_G.C_Container and _G.C_Container.UseContainerItem and _G.C_Container.GetContainerItemInfo and _G.ItemLocation and _G.C_Item and _G.C_Item.DoesItemExist) then
        return 0
    end
    local favs = self:ShouldIgnoreFavoritesOnAutoDeposit() and Shared.GetSharedFavorites(self) or nil
    local tabs = self:GetBankTabs(bankType)
    local includeReagents = IsAutoDepositReagentsEnabled()
    local bt = _G.Enum and _G.Enum.BankType
    local isAccount = bt and (bankType == bt.Account)
    local maxBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    local checkRefundable = isAccount and not ignoreRefundable and _G.C_Item.CanBeRefunded ~= nil

    local candidateCount = 0
    for bag = 0, maxBag do
        local num = self:GetNumContainerSlots(bag)
        for slot = 1, num do
            local info = _G.C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not (favs and favs[info.itemID]) then
                local loc = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
                if loc and _G.C_Item.DoesItemExist(loc) and self:IsBagItemEligibleForAutoDeposit(bankType, bag, slot, info, loc, tabs, includeReagents) then
                    if checkRefundable and _G.C_Item.CanBeRefunded(loc) then
                        if _G.StaticPopup_Show then
                            _G.StaticPopup_Show("ROITHI_CONFIRM_WARBANK_DEPOSIT_REFUNDABLE", nil, nil, { mode = "autodeposit", bankType = bankType })
                        end
                        return 0
                    end
                    candidateCount = candidateCount + 1
                    depositScratchBags[candidateCount] = bag
                    depositScratchSlots[candidateCount] = slot
                end
            end
        end
    end

    for idx = 1, candidateCount do
        ns.Utils.SafeCall(_G.C_Container.UseContainerItem, depositScratchBags[idx], depositScratchSlots[idx], nil, bankType, false)
        depositScratchBags[idx] = nil
        depositScratchSlots[idx] = nil
    end
    return candidateCount
end

function BankMod:AutoDepositActiveBank(ignoreRefundable)
    local bankType = self:GetActiveBankType()
    if not CanInteractWithBankType(self, bankType) then return end
    if _G.C_Bank and _G.C_Bank.DoesBankTypeSupportAutoDeposit and _G.C_Bank.DoesBankTypeSupportAutoDeposit(bankType) then
        if self:HasFavoritedAutoDepositCandidate(bankType) then
            self:AutoDepositFiltered(bankType, ignoreRefundable)
        else
            ns.Utils.SafeCall(_G.C_Bank.AutoDepositItemsIntoBank, bankType)
        end
    elseif _G.DepositReagentBank then
        ns.Utils.SafeCall(_G.DepositReagentBank)
    end
end

function BankMod:CreateBankFooter()
    local footer = CreateFrame("Frame", nil, self.mainFrame)
    footer:SetHeight(24)
    footer:SetPoint("BOTTOMLEFT", self.mainFrame, "BOTTOMLEFT", 6, 6)
    footer:SetPoint("BOTTOMRIGHT", self.mainFrame, "BOTTOMRIGHT", -6, 6)
    self.footerBar = footer

    local moneyText = footer:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, moneyText, 12, "goldFontSize", "OUTLINE")
    moneyText:SetPoint("LEFT", footer, "LEFT", 2, 0)
    self.moneyText = moneyText

    local depMoneyBtn = Shared.CreateFlatButton(footer, 56, 20, L["Deposit"] or "Deposit", self, 10)
    Shared.FitFlatButtonWidth(depMoneyBtn, 56, 16)
    depMoneyBtn:SetPoint("LEFT", moneyText, "RIGHT", 6, 0)
    depMoneyBtn:SetScript("OnClick", function()
        if _G.StaticPopup_Show then
            _G.StaticPopup_Show("ROITHI_BANK_DEPOSIT_MONEY", nil, nil, { bankType = self:GetActiveBankType() })
        end
    end)
    self.depositMoneyBtn = depMoneyBtn

    local wdMoneyBtn = Shared.CreateFlatButton(footer, 60, 20, L["Withdraw"] or "Withdraw", self, 10)
    Shared.FitFlatButtonWidth(wdMoneyBtn, 60, 16)
    wdMoneyBtn:SetPoint("LEFT", depMoneyBtn, "RIGHT", 4, 0)
    wdMoneyBtn:SetScript("OnClick", function()
        if _G.StaticPopup_Show then
            _G.StaticPopup_Show("ROITHI_BANK_WITHDRAW_MONEY", nil, nil, { bankType = self:GetActiveBankType() })
        end
    end)
    self.withdrawMoneyBtn = wdMoneyBtn

    local freeText = footer:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, freeText, 12, "freeSlotsFontSize", "OUTLINE")
    freeText:SetPoint("RIGHT", footer, "RIGHT", -2, 0)
    self.freeText = freeText

    local sortBtn = Shared.CreateFlatButton(footer, 56, 20, L["Sort"] or "Sort", self, 11)
    sortBtn:SetPoint("RIGHT", freeText, "LEFT", -8, 0)
    Shared.FitFlatButtonWidth(sortBtn, 56, 16)
    sortBtn:SetScript("OnClick", function() self:SortActiveBank() end)
    sortBtn:SetScript("OnEnter", function(b)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
            _G.GameTooltip:SetText(L["Sort Bank"] or "Sort Bank", 1, 1, 1)
            _G.GameTooltip:AddLine(L["Sort and organize items in the active bank."] or "Sort and organize items in the active bank.", 0.7, 0.7, 0.7, true)
            _G.GameTooltip:Show()
        end
    end)
    sortBtn:SetScript("OnLeave", function()
        if _G.GameTooltip then _G.GameTooltip:Hide() end
    end)
    self.sortBtn = sortBtn

    local depositBtn = Shared.CreateFlatButton(footer, 128, 20, L["Deposit Reagents"] or "Deposit Reagents", self, 10)
    depositBtn:SetPoint("RIGHT", sortBtn, "LEFT", -6, 0)
    Shared.FitFlatButtonWidth(depositBtn, 128, 16)
    depositBtn:SetScript("OnClick", function() self:AutoDepositActiveBank() end)
    depositBtn:SetScript("OnEnter", function(b)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
            _G.GameTooltip:SetText(b.label:GetText() or "", 1, 1, 1)
            _G.GameTooltip:Show()
        end
    end)
    depositBtn:SetScript("OnLeave", function()
        if _G.GameTooltip then _G.GameTooltip:Hide() end
    end)
    self.autoDepositBtn = depositBtn

    local warboundBtn = Shared.CreateFlatButton(footer, 132, 20, L["Deposit Warbound"] or "Deposit Warbound", self, 10)
    warboundBtn:SetPoint("RIGHT", depositBtn, "LEFT", -6, 0)
    Shared.FitFlatButtonWidth(warboundBtn, 132, 16)
    warboundBtn:SetScript("OnClick", function() self:DepositWarbankItems(false, false) end)
    warboundBtn:Hide()
    self.warboundDepositBtn = warboundBtn
end

function BankMod:SortActiveBank()
    local bankType = self:GetActiveBankType()
    if _G.C_Container and _G.C_Container.SortBank then
        ns.Utils.SafeCall(_G.C_Container.SortBank, bankType)
    elseif _G.C_Container and _G.C_Container.SortBankBags then
        ns.Utils.SafeCall(_G.C_Container.SortBankBags)
    elseif _G.SortBankBags then
        ns.Utils.SafeCall(_G.SortBankBags)
    end
end

function BankMod:UpdateBankFooter(frameW)
    if not self.footerBar then return 34 end
    local bankType = self:GetActiveBankType()
    local bt = _G.Enum and _G.Enum.BankType
    local supportsMoney = _G.C_Bank and _G.C_Bank.DoesBankTypeSupportMoneyTransfer and _G.C_Bank.DoesBankTypeSupportMoneyTransfer(bankType)
    if supportsMoney and _G.C_Bank.FetchDepositedMoney then
        local copper = _G.C_Bank.FetchDepositedMoney(bankType) or 0
        self.moneyText:SetText(Shared.FormatCopper(copper))
        Shared.FitFlatButtonWidth(self.depositMoneyBtn, 56, 16)
        Shared.FitFlatButtonWidth(self.withdrawMoneyBtn, 60, 16)
        self.depositMoneyBtn:Show()
        self.withdrawMoneyBtn:Show()
    else
        local copper = (_G.GetMoney and _G.GetMoney()) or 0
        self.moneyText:SetText(Shared.FormatCopper(copper))
        self.depositMoneyBtn:Hide()
        self.withdrawMoneyBtn:Hide()
    end

    Shared.FitFlatButtonWidth(self.sortBtn, 56, 16)
    local supportsAuto = _G.C_Bank and _G.C_Bank.DoesBankTypeSupportAutoDeposit and _G.C_Bank.DoesBankTypeSupportAutoDeposit(bankType)
    local hasLegacyReagent = (not _G.C_Bank) and (_G.IsReagentBankUnlocked and _G.IsReagentBankUnlocked())
    local isWar = bt and (bankType == bt.Account)
    if supportsAuto or hasLegacyReagent then
        self.autoDepositBtn.label:SetText(L["Deposit Reagents"] or "Deposit Reagents")
        Shared.FitFlatButtonWidth(self.autoDepositBtn, 128, 16)
        self.autoDepositBtn:Show()
    else
        self.autoDepositBtn:Hide()
    end

    local showWarboundBtn = (isWar == true) and self:IsRetailTabbedBank() and (_G.C_Item and _G.C_Item.IsBoundToAccountUntilEquip ~= nil)
    self.warboundDepositBtn:SetShown(showWarboundBtn)
    if showWarboundBtn then
        Shared.FitFlatButtonWidth(self.warboundDepositBtn, 132, 16)
    end

    local moneyW = MeasureTextWidth(self.moneyText)
    local leftW = 2 + moneyW
    if self.depositMoneyBtn:IsShown() then
        leftW = leftW + 6 + (self.depositMoneyBtn:GetWidth() or 56)
    end
    if self.withdrawMoneyBtn:IsShown() then
        leftW = leftW + 4 + (self.withdrawMoneyBtn:GetWidth() or 60)
    end

    local freeW = MeasureTextWidth(self.freeText)
    local rightW = 2 + freeW + 8 + (self.sortBtn:GetWidth() or 56)
    if self.autoDepositBtn:IsShown() then
        rightW = rightW + 6 + (self.autoDepositBtn:GetWidth() or 128)
    end
    if self.warboundDepositBtn:IsShown() then
        rightW = rightW + 6 + (self.warboundDepositBtn:GetWidth() or 132)
    end

    local availW = math.max(300, (frameW or (self.mainFrame and self.mainFrame:GetWidth()) or 540) - 12)
    local useTwoRows = (leftW + 12 + rightW) > availW
    local prevTwoRow = self.footerIsTwoRow
    if frameW == nil and prevTwoRow ~= nil and prevTwoRow ~= useTwoRows and _G.InCombatLockdown and _G.InCombatLockdown() then
        useTwoRows = prevTwoRow
        self.pendingBankUpdate = true
    end
    self.footerIsTwoRow = useTwoRows

    self.moneyText:ClearAllPoints()
    self.depositMoneyBtn:ClearAllPoints()
    self.withdrawMoneyBtn:ClearAllPoints()
    self.freeText:ClearAllPoints()
    self.sortBtn:ClearAllPoints()
    self.autoDepositBtn:ClearAllPoints()
    self.warboundDepositBtn:ClearAllPoints()

    if useTwoRows then
        self.footerBar:SetHeight(48)
        self.sortBtn:SetPoint("TOPRIGHT", self.footerBar, "TOPRIGHT", 0, -2)
        local rightAnchor = self.sortBtn
        if self.autoDepositBtn:IsShown() then
            self.autoDepositBtn:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
            rightAnchor = self.autoDepositBtn
        end
        if self.warboundDepositBtn:IsShown() then
            self.warboundDepositBtn:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
        end
        self.moneyText:SetPoint("LEFT", self.footerBar, "BOTTOMLEFT", 2, 11)
        self.depositMoneyBtn:SetPoint("LEFT", self.moneyText, "RIGHT", 6, 0)
        self.withdrawMoneyBtn:SetPoint("LEFT", self.depositMoneyBtn, "RIGHT", 4, 0)
        self.freeText:SetPoint("RIGHT", self.footerBar, "BOTTOMRIGHT", -2, 11)
    else
        self.footerBar:SetHeight(24)
        self.moneyText:SetPoint("LEFT", self.footerBar, "LEFT", 2, 0)
        self.depositMoneyBtn:SetPoint("LEFT", self.moneyText, "RIGHT", 6, 0)
        self.withdrawMoneyBtn:SetPoint("LEFT", self.depositMoneyBtn, "RIGHT", 4, 0)
        self.freeText:SetPoint("RIGHT", self.footerBar, "RIGHT", -2, 0)
        self.sortBtn:SetPoint("RIGHT", self.freeText, "LEFT", -8, 0)
        self.autoDepositBtn:SetPoint("RIGHT", self.sortBtn, "LEFT", -6, 0)
        self.warboundDepositBtn:SetPoint("RIGHT", self.autoDepositBtn:IsShown() and self.autoDepositBtn or self.sortBtn, "LEFT", -6, 0)
    end

    if frameW == nil and prevTwoRow ~= nil and prevTwoRow ~= useTwoRows and self.isBankOpen then
        self:RefreshBankWindow()
    end
    return useTwoRows and 58 or 34
end

function BankMod:GetBankSlotItemData(bag, slot)
    if not (_G.C_Container and _G.C_Container.GetContainerItemInfo) then return nil end
    local info = _G.C_Container.GetContainerItemInfo(bag, slot)
    if not info then return nil end
    local link = info.hyperlink or info.hyperLink or (_G.C_Container.GetContainerItemLink and _G.C_Container.GetContainerItemLink(bag, slot))
    local meta = Shared.BuildStaticItemMeta(info.itemID, link, info.quality or 1)
    return {
        bag = bag,
        slot = slot,
        itemID = info.itemID,
        name = meta.name or (link and link:match("%[(.-)%]")) or ("Item " .. tostring(info.itemID)),
        quality = meta.quality or info.quality or 1,
        count = info.stackCount or 1,
        link = link,
        texture = info.iconFileID or info.icon,
        classID = meta.classID,
        subclassID = meta.subclassID,
        itemType = meta.itemType,
        itemSubType = meta.itemSubType,
        equipLoc = meta.equipLoc,
        itemLevel = meta.itemLevel,
        bindType = meta.bindType,
        expID = meta.expID,
        isCraftingReagent = meta.isCraftingReagent,
        isBound = info.isBound,
        isLocked = (info.isLocked == true),
        isQuest = (meta.classID == 12),
        showQuestBorder = (meta.classID == 12),
    }
end

function BankMod:AcquireBankSlot(index)
    if self.bankSlots[index] then return self.bankSlots[index] end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return nil end
    self:CreateMainBankFrame()

    local slotParent = CreateFrame("Frame", nil, self.mainFrame)
    local size = self.db.slotSize or 36
    slotParent:SetSize(size, size)
    slotParent:SetFrameLevel(self.mainFrame:GetFrameLevel() + 5)

    local slot = CreateFrame("ItemButton", "RoithiBankSlot" .. index, slotParent, "ContainerFrameItemButtonTemplate")
    slot:SetAllPoints(slotParent)
    slot:SetFrameLevel(slotParent:GetFrameLevel() + 1)
    slot.slotParent = slotParent
    Shared.StyleSlotFrame(self, slot)

    if slot.RegisterForClicks then slot:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    if slot.RegisterForDrag then slot:RegisterForDrag("LeftButton") end

    slot:SetScript("OnShow", nil)
    slot:SetScript("OnHide", nil)
    slot:SetScript("OnEvent", nil)
    slot.UpdateTooltip = function(s) self:OnBankSlotEnter(s) end
    slot:SetScript("OnUpdate", nil)

    local hasNativeClick = (slot.GetScript and slot:GetScript("OnClick") ~= nil)
    if slot.HookScript then
        slot:HookScript("PreClick", function(s, button)
            s.pendingFavItemID = nil
            if button == "RightButton" and _G.IsAltKeyDown and _G.IsAltKeyDown() and s.itemData and s.itemData.itemID then
                if hasNativeClick and s.SetID then s:SetID(0) end
                s.pendingFavItemID = s.itemData.itemID
            elseif button == "LeftButton" and s.bag and s.slot then
                local bt = _G.Enum and _G.Enum.BankType
                if bt and self:GetActiveBankType() == bt.Account and _G.C_Cursor and _G.C_Cursor.GetCursorItem and _G.BankUtil_IsAccountBankDepositRefundable then
                    local curLoc = _G.C_Cursor.GetCursorItem()
                    if curLoc and _G.BankUtil_IsAccountBankDepositRefundable(curLoc) and _G.StaticPopup_Show then
                        if hasNativeClick and s.SetID then s:SetID(0) end
                        _G.StaticPopup_Show("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", nil, nil, {
                            itemToDeposit = _G.Item and _G.Item:CreateFromItemGUID(_G.C_Item.GetItemGUID(curLoc)),
                            targetItemLocation = _G.ItemLocation and _G.ItemLocation:CreateFromBagAndSlot(s.bag, s.slot),
                        })
                    end
                end
            end
        end)
        slot:HookScript("PostClick", function(s)
            if s.slot and s.GetID and s:GetID() == 0 and s.SetID then
                s:SetID(s.slot)
            end
            if s.pendingFavItemID then
                local favItemID = s.pendingFavItemID
                s.pendingFavItemID = nil
                local favs = Shared.GetSharedFavorites(self)
                favs[favItemID] = not favs[favItemID]
                self:RefreshBankGrid()
            end
        end)
    end
    if not hasNativeClick then
        slot:SetScript("OnClick", function(s, button)
            if button == "RightButton" and _G.IsAltKeyDown and _G.IsAltKeyDown() then
                if s.itemData and s.itemData.itemID then
                    local favs = Shared.GetSharedFavorites(self)
                    favs[s.itemData.itemID] = not favs[s.itemData.itemID]
                    self:RefreshBankGrid()
                end
                return
            end
            if s.bag and s.slot then
                if button == "LeftButton" and _G.C_Container and _G.C_Container.PickupContainerItem then
                    ns.Utils.SafeCall(_G.C_Container.PickupContainerItem, s.bag, s.slot)
                elseif button == "RightButton" and _G.C_Container and _G.C_Container.UseContainerItem then
                    ns.Utils.SafeCall(_G.C_Container.UseContainerItem, s.bag, s.slot, nil, self:GetActiveBankType())
                end
            end
        end)
    end

    slot:SetScript("OnEnter", function(s) self:OnBankSlotEnter(s) end)
    slot:SetScript("OnLeave", function(s)
        if self.activeTooltipSlot == s then self.activeTooltipSlot = nil end
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        if _G.ResetCursor then _G.ResetCursor() end
    end)

    self.bankSlots[index] = slot
    return slot
end

function BankMod:OnBankSlotEnter(s)
    if not s or not s.bag or not s.slot or not _G.GameTooltip then return end
    self.activeTooltipSlot = s
    _G.GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
    if _G.GameTooltip.SetBagItem then
        ns.Utils.SafeCall(_G.GameTooltip.SetBagItem, _G.GameTooltip, s.bag, s.slot)
    elseif s.itemData and s.itemData.link and _G.GameTooltip.SetHyperlink then
        ns.Utils.SafeCall(_G.GameTooltip.SetHyperlink, _G.GameTooltip, s.itemData.link)
    end
    _G.GameTooltip:Show()
end

function BankMod:IsCrossTabFilteringActive()
    if not self:IsRetailTabbedBank() then return false end
    if self.searchText and self.searchText ~= "" then return true end
    local cat = self.activeCategory or "ALL"
    return cat ~= "ALL"
end

function BankMod:CollectDisplayEntries(tabs)
    for k in pairs(self.tabMatchCounts) do self.tabMatchCounts[k] = nil end
    local entries = {}
    local freeSlots = 0
    local totalSlots = 0
    local activeCat = self.activeCategory or "ALL"
    local activeSub = (activeCat == "GEAR" and self.activeGearSubFilter) or (activeCat == "REAGENTS" and self.activeReagentSubFilter) or nil
    local isCrossFiltering = self:IsCrossTabFilteringActive()

    if isCrossFiltering then
        for tabIdx, t in ipairs(tabs) do
            local num = self:GetNumContainerSlots(t.id)
            totalSlots = totalSlots + num
            local matchCount = 0
            local badge = "T" .. tabIdx
            for slotID = 1, num do
                local itemData = self:GetBankSlotItemData(t.id, slotID)
                if not itemData then
                    freeSlots = freeSlots + 1
                elseif Shared.ItemMatchesFilter(self, itemData, activeCat, self.searchText, activeSub) then
                    matchCount = matchCount + 1
                    entries[#entries + 1] = { bag = t.id, slot = slotID, itemData = itemData, tabBadge = badge }
                end
            end
            self.tabMatchCounts[t.id] = matchCount
        end
        return entries, freeSlots, totalSlots
    end

    local activeContainers = {}
    if self.activeTabID == "ALL" then
        for _, t in ipairs(tabs) do
            activeContainers[#activeContainers + 1] = t.id
        end
    else
        for _, t in ipairs(tabs) do
            if t.id == self.activeTabID then
                activeContainers[#activeContainers + 1] = t.id
                break
            end
        end
    end

    for _, bagID in ipairs(activeContainers) do
        local num = self:GetNumContainerSlots(bagID)
        totalSlots = totalSlots + num
        for slotID = 1, num do
            local itemData = self:GetBankSlotItemData(bagID, slotID)
            if not itemData then
                freeSlots = freeSlots + 1
                if activeCat == "ALL" then
                    entries[#entries + 1] = { bag = bagID, slot = slotID, itemData = nil }
                end
            elseif Shared.ItemMatchesFilter(self, itemData, activeCat, nil, activeSub) then
                entries[#entries + 1] = { bag = bagID, slot = slotID, itemData = itemData }
            end
        end
    end
    return entries, freeSlots, totalSlots
end

function BankMod:RefreshBankWindow()
    if not self.isBankOpen or not self.mainFrame then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingBankUpdate = true
        return
    end
    self:RefreshBankGrid()
end

function BankMod:RefreshBankGrid()
    if not self.mainFrame then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingBankUpdate = true
        return
    end

    local tabs = self:GetBankTabs(self:GetActiveBankType())
    self:EnsureValidActiveTab(tabs)
    local entries, freeSlots, totalSlots = self:CollectDisplayEntries(tabs)
    self:UpdateBankTabStrip(tabs)

    if self.freeText then
        self.freeText:SetText(string.format("%d / %d %s", freeSlots, totalSlots, L["Free"] or "Free"))
    end

    local cols = math.max(8, self.db.columns or 14)
    local slotSize = self.db.slotSize or 36
    local spacing = self.db.spacing or 2
    local gridW = cols * slotSize + (cols - 1) * spacing
    local frameW = math.max(540, gridW + 16)
    local catH = self:UpdateBankCategoryBar(frameW)
    local subH = self:UpdateBankSubFilterBar(frameW)
    local footerH = self:UpdateBankFooter(frameW)

    local headerH = 6 + 26 + 4 + 24 + catH + subH + 6
    local isRetailEmpty = self:IsRetailTabbedBank() and (#tabs == 0)

    local entryCount = #entries
    local gridRows = (entryCount > 0) and math.ceil(entryCount / cols) or 0
    local gridH = (gridRows > 0) and (gridRows * slotSize + (gridRows - 1) * spacing) or 0
    local totalGridH = isRetailEmpty and math.max(110, slotSize * 3) or math.max(slotSize, gridH)
    self.mainFrame:SetSize(frameW, headerH + totalGridH + footerH)

    if self.emptyPurchaseBtn then
        self.emptyPurchaseBtn:SetShown(isRetailEmpty)
        if isRetailEmpty then
            local activeType = self:GetActiveBankType()
            SetPurchaseBankTypeAttribute(self, self.emptyPurchaseBtn, activeType)
            local canBuy = _G.C_Bank and _G.C_Bank.CanPurchaseBankTab and _G.C_Bank.CanPurchaseBankTab(activeType)
            local cost = 0
            if _G.C_Bank and _G.C_Bank.FetchNextPurchasableBankTabData then
                local ok, nextData = ns.Utils.SafeCall(_G.C_Bank.FetchNextPurchasableBankTabData, activeType)
                if ok and type(nextData) == "table" and nextData.tabCost then cost = nextData.tabCost end
            end
            local labelText = L["Purchase Bank Tab"] or "Purchase Bank Tab"
            if cost > 0 then labelText = labelText .. " (" .. Shared.FormatCopper(cost) .. ")" end
            self.emptyPurchaseBtn.label:SetText(labelText)
            Shared.FitFlatButtonWidth(self.emptyPurchaseBtn, 210, 24)
            self.emptyPurchaseBtn:SetEnabled(canBuy == true)
        end
    end

    local isSearching = (self.searchText and self.searchText ~= "")
    local isCrossFiltering = self:IsCrossTabFilteringActive()
    local totalRendered = isRetailEmpty and 0 or entryCount
    for idx = 1, totalRendered do
        local entry = entries[idx]
        local slotFrame = self:AcquireBankSlot(idx)
        if slotFrame then
            local parent = slotFrame.slotParent
            parent:SetSize(slotSize, slotSize)
            local col = (idx - 1) % cols
            local row = math.floor((idx - 1) / cols)
            parent:ClearAllPoints()
            parent:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 8 + col * (slotSize + spacing), -(headerH + row * (slotSize + spacing)))
            parent:Show()
            slotFrame:Show()
            parent:SetID(entry.bag or 0)
            slotFrame:SetID(entry.slot or 0)
            slotFrame.bag = entry.bag
            slotFrame.slot = entry.slot
            slotFrame.itemData = entry.itemData
            if entry.itemData then
                local matched = isCrossFiltering or (not isSearching) or Shared.MatchesSearchQuery(self, entry.itemData, self.searchText)
                Shared.ApplySlotAdornments(self, slotFrame, entry.itemData, isSearching and (not isCrossFiltering) and (not matched), isSearching and matched, entry.tabBadge)
            else
                Shared.ClearSlotAdornments(slotFrame, isSearching)
            end
        end
    end
    for idx = totalRendered + 1, #self.bankSlots do
        local slotFrame = self.bankSlots[idx]
        if slotFrame then
            slotFrame:Hide()
            if slotFrame.slotParent then slotFrame.slotParent:Hide() end
        end
    end
end

function BankMod:OpenBank(preferredBankType)
    if self.db.enabled == false then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingBankOpen = true
        self.pendingBankType = preferredBankType
        return
    end
    self:CreateMainBankFrame()
    SuppressBlizzardFrame(_G.BankFrame)

    local bt = _G.Enum and _G.Enum.BankType
    if preferredBankType ~= nil then
        if self.activeBankType ~= preferredBankType then
            self.activeTabID = nil
        end
        self.activeBankType = preferredBankType
    elseif self.activeBankType == nil then
        self.activeBankType = (bt and bt.Character) or 0
    end
    if bt and self.activeBankType == bt.Character and _G.C_Bank and _G.C_Bank.CanViewBank and not _G.C_Bank.CanViewBank(bt.Character) then
        if self:HasWarbankSupport() then
            self.activeBankType = bt.Account
            self.activeTabID = nil
        end
    end

    self.isBankOpen = true
    self.mainFrame:Show()
    local activeType = self:GetActiveBankType()
    self:RefreshBankGrid()

    if bt and activeType == bt.Account and self.db.autoDepositWarboundOnOpen == true then
        self:DepositWarbankItems(false, true)
    elseif ((not bt) or activeType == bt.Character) and self.db.autoDepositReagentsOnOpen == true then
        self:AutoDepositActiveBank()
    end

    if self.db.autoOpenBags ~= false then
        local bagsMod = Shared.GetBagsMod()
        if bagsMod and bagsMod.IsEnabled and bagsMod:IsEnabled() and bagsMod.OpenBags then
            bagsMod:OpenBags()
        end
    end
end

function BankMod:CloseBank(fromBlizzard)
    if not self.isBankOpen then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingBankClose = true
        return
    end
    self.isBankOpen = false
    if self.tabSettingsPopup then self.tabSettingsPopup:Hide() end
    if self.mainFrame and self.mainFrame:IsShown() then
        self.mainFrame:Hide()
    end
    if not fromBlizzard then
        if _G.C_Bank and _G.C_Bank.CloseBankFrame then
            ns.Utils.SafeCall(_G.C_Bank.CloseBankFrame)
        elseif _G.CloseBankFrame then
            ns.Utils.SafeCall(_G.CloseBankFrame)
        end
    end
end

function BankMod:OnBankOpened()
    self:OpenBank()
end

function BankMod:OnBankClosed()
    self:CloseBank(true)
end

function BankMod:OnBankSlotsChanged()
    if self.isBankOpen then self:RefreshBankWindow() end
end

function BankMod:OnBankTabsChanged()
    if self.isBankOpen then self:RefreshBankWindow() end
end

function BankMod:OnBagUpdate(event, bagID)
    if not self.isBankOpen then return end
    local bagIdx = _G.Enum and _G.Enum.BagIndex
    local charBankBag = bagIdx and bagIdx.Characterbanktab
    local acctBankBag = bagIdx and bagIdx.Accountbanktab
    if (charBankBag ~= nil and bagID == charBankBag) or (acctBankBag ~= nil and bagID == acctBankBag) then
        self:RefreshBankWindow()
        return
    end
    local tabs = self:GetBankTabs(self:GetActiveBankType())
    for _, tab in ipairs(tabs) do
        if tab.id == bagID then
            self:RefreshBankWindow()
            return
        end
    end
end

function BankMod:OnBankCooldownUpdate()
    if self.isBankOpen then
        for _, slot in ipairs(self.bankSlots) do
            if slot:IsShown() and slot.bag and slot.slot and slot.Cooldown and _G.C_Container and _G.C_Container.GetContainerItemCooldown then
                local start, duration, enable = _G.C_Container.GetContainerItemCooldown(slot.bag, slot.slot)
                if start and duration and duration > 0 and enable == 1 and slot.Cooldown.SetCooldown then
                    slot.Cooldown:SetCooldown(start, duration)
                    slot.Cooldown:Show()
                else
                    slot.Cooldown:Hide()
                end
            end
        end
    end
end

function BankMod:OnItemLockChanged()
    if self.isBankOpen then self:RefreshBankWindow() end
end

function BankMod:OnItemDataLoadResult()
    if self.isBankOpen then self:RefreshBankWindow() end
end

function BankMod:OnMoneyChanged()
    if self.isBankOpen then self:UpdateBankFooter() end
    if self.isGuildBankOpen and self.UpdateGuildFooter then self:UpdateGuildFooter() end
end

function BankMod:OnTransmogUpdated()
    Shared.ClearTransmogCache()
    if self.isBankOpen then self:RefreshBankWindow() end
    if self.isGuildBankOpen and self.RefreshGuildBankGrid then self:RefreshGuildBankGrid() end
end

function BankMod:OnInteractionShow(event, interactionType)
    local pit = _G.Enum and _G.Enum.PlayerInteractionType
    local bt = _G.Enum and _G.Enum.BankType
    if not pit or interactionType == nil then return end
    if interactionType == pit.AccountBanker then
        self:OpenBank(bt and bt.Account or 2)
    elseif interactionType == pit.CharacterBanker or interactionType == pit.Banker then
        self:OpenBank(bt and bt.Character or 0)
    elseif interactionType == pit.GuildBanker and self.OpenGuildBank then
        self:OpenGuildBank()
    end
end

function BankMod:OnInteractionHide(event, interactionType)
    local pit = _G.Enum and _G.Enum.PlayerInteractionType
    if not pit or interactionType == nil then return end
    if interactionType == pit.Banker or interactionType == pit.CharacterBanker or interactionType == pit.AccountBanker then
        self:CloseBank(true)
    elseif interactionType == pit.GuildBanker and self.CloseGuildBank then
        self:CloseGuildBank(true)
    end
end

function BankMod:OnRegenEnabled()
    if self.pendingBankOpen then
        self.pendingBankOpen = nil
        self:OpenBank(self.pendingBankType)
        self.pendingBankType = nil
    end
    if self.pendingBankClose then
        self.pendingBankClose = nil
        self:CloseBank()
    end
    if self.pendingBankUpdate then
        self.pendingBankUpdate = nil
        self:RefreshBankWindow()
    end
    if self.FlushGuildPendingStates then
        self:FlushGuildPendingStates()
    end
end

function BankMod:UpdateTypography()
    local db = self.db or {}
    if self.mainFrame then
        local bgC = db.bgColor or { r = 0.05, g = 0.05, b = 0.05, a = 0.95 }
        local brC = db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
        self.mainFrame:SetScale(db.scale or 1.0)
        if self.mainFrame.SetBackdropColor then self.mainFrame:SetBackdropColor(bgC.r, bgC.g, bgC.b, bgC.a) end
        if self.mainFrame.SetBackdropBorderColor then self.mainFrame:SetBackdropBorderColor(brC.r, brC.g, brC.b, brC.a) end
    end
    if self.searchBox then Shared.ApplyFont(self, self.searchBox, 12, "searchFontSize", "") end
    if self.searchPlaceholder then Shared.ApplyFont(self, self.searchPlaceholder, 12, "searchFontSize", "") end
    if self.moneyText then Shared.ApplyFont(self, self.moneyText, 12, "goldFontSize", "OUTLINE") end
    if self.freeText then Shared.ApplyFont(self, self.freeText, 12, "freeSlotsFontSize", "OUTLINE") end
    if self.charBankBtn and self.charBankBtn.label then
        Shared.ApplyFont(self, self.charBankBtn.label, 11, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.charBankBtn, 88, 16)
    end
    if self.warbankBtn and self.warbankBtn.label then
        Shared.ApplyFont(self, self.warbankBtn.label, 11, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.warbankBtn, 68, 16)
    end
    if self.buyTabBtn and self.buyTabBtn.label then Shared.ApplyFont(self, self.buyTabBtn.label, 12, "categoryFontSize", "OUTLINE") end
    if self.emptyPurchaseBtn and self.emptyPurchaseBtn.label then
        Shared.ApplyFont(self, self.emptyPurchaseBtn.label, 12, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.emptyPurchaseBtn, 210, 24)
    end
    if self.bankTabButtons then
        for _, btn in ipairs(self.bankTabButtons) do
            if btn.label then Shared.ApplyFont(self, btn.label, 11, "categoryFontSize", "OUTLINE") end
            if btn.countBadge then Shared.ApplyFont(self, btn.countBadge, 9, nil, "OUTLINE") end
        end
    end
    if self.depositMoneyBtn and self.depositMoneyBtn.label then
        Shared.ApplyFont(self, self.depositMoneyBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.depositMoneyBtn, 56, 16)
    end
    if self.withdrawMoneyBtn and self.withdrawMoneyBtn.label then
        Shared.ApplyFont(self, self.withdrawMoneyBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.withdrawMoneyBtn, 60, 16)
    end
    if self.warboundDepositBtn and self.warboundDepositBtn.label then
        Shared.ApplyFont(self, self.warboundDepositBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.warboundDepositBtn, 132, 16)
    end
    if self.autoDepositBtn and self.autoDepositBtn.label then
        Shared.ApplyFont(self, self.autoDepositBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.autoDepositBtn, 128, 16)
    end
    if self.sortBtn and self.sortBtn.label then
        Shared.ApplyFont(self, self.sortBtn.label, 11, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.sortBtn, 56, 16)
    end
    if self.categoryButtons then
        for _, btn in ipairs(self.categoryButtons) do
            if btn.label then Shared.ApplyFont(self, btn.label, 11, "categoryFontSize", "OUTLINE") end
        end
    end
    if self.subFilterButtons then
        for _, btn in ipairs(self.subFilterButtons) do
            if btn.label then Shared.ApplyFont(self, btn.label, 10, "categoryFontSize", "OUTLINE") end
        end
    end
    if self.bankSlots then
        for _, slot in ipairs(self.bankSlots) do
            Shared.UpdateSlotBadgeGeometry(self, slot)
        end
    end
    if self.isBankOpen then
        self:RefreshBankWindow()
    end
    if self.UpdateGuildBankTypography then
        self:UpdateGuildBankTypography()
    end
end

function BankMod:UpdateFonts()
    self:UpdateTypography()
end
