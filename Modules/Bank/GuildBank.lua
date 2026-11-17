local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local BankMod = RoithiUI:GetModule("Bank")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local Shared = ns.InventoryShared or ns.BankShared

local MAX_GUILDBANK_SLOTS_PER_TAB = 98
local MAX_GUILDBANK_TABS = 8

function BankMod:EnableGuildBank()
    if self.db.enableGuildBank == false then return end
    self:SafeRegisterEvent("GUILDBANKFRAME_OPENED", "OnGuildBankOpened")
    self:SafeRegisterEvent("GUILDBANKFRAME_CLOSED", "OnGuildBankClosed")
    self:SafeRegisterEvent("GUILDBANKBAGSLOTS_CHANGED", "OnGuildBankDataChanged")
    self:SafeRegisterEvent("GUILDBANK_ITEM_LOCK_CHANGED", "OnGuildBankDataChanged")
    self:SafeRegisterEvent("GUILDBANK_UPDATE_TABS", "OnGuildBankTabsChanged")
    self:SafeRegisterEvent("GUILDBANK_UPDATE_MONEY", "OnGuildMoneyChanged")
    self:SafeRegisterEvent("GUILDBANK_UPDATE_WITHDRAWMONEY", "OnGuildMoneyChanged")
    self:SafeRegisterEvent("GUILDBANKLOG_UPDATE", "OnGuildLogUpdated")
    self:SafeRegisterEvent("GUILDBANK_UPDATE_TEXT", "OnGuildTextUpdated")
    self:SafeRegisterEvent("GUILDBANK_TEXT_CHANGED", "OnGuildTextChanged")
    self:HookBlizzardGuildBank()
end

function BankMod:DisableGuildBank()
    self:CloseGuildBank(true)
    self:RestoreBlizzardFrameHelper(_G.GuildBankFrame)
end

function BankMod:HookBlizzardGuildBank()
    local gbf = _G.GuildBankFrame
    if gbf and not self:IsHookedFrame(gbf) then
        self:MarkHookedFrame(gbf)
        if self.db.enabled ~= false and self.db.enableGuildBank ~= false then
            self:SuppressBlizzardFrameHelper(gbf)
        end
        if gbf.HookScript then
            gbf:HookScript("OnShow", function()
                if self:IsEnabled() and self.db.enabled ~= false and self.db.enableGuildBank ~= false then
                    self:SuppressBlizzardFrameHelper(gbf)
                    self:OpenGuildBank()
                end
            end)
            gbf:HookScript("OnHide", function()
                if self.isGuildBankOpen then
                    self:CloseGuildBank(true)
                end
            end)
        end
    end
end

function BankMod:CreateGuildBankFrame()
    if self.guildFrame then return end
    local cfg = self.db.guildBankWindow or self.defaultSettings.guildBankWindow
    local bgC = self.db.bgColor or { r = 0.05, g = 0.05, b = 0.05, a = 0.95 }
    local brC = self.db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }

    local frame = CreateFrame("Frame", "RoithiGuildBankFrame", UIParent, "BackdropTemplate")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(52)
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
    frame:SetSize(530, 380)
    frame:ClearAllPoints()
    frame:SetPoint(cfg.point or "CENTER", UIParent, cfg.point or "CENTER", cfg.x or -120, cfg.y or 40)

    if frame.RegisterForDrag then frame:RegisterForDrag("LeftButton") end
    frame:SetScript("OnDragStart", function(s) s:StartMoving() end)
    frame:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local pt, _, _, x, y = s:GetPoint(1)
        self.db.guildBankWindow = self.db.guildBankWindow or {}
        self.db.guildBankWindow.point = pt
        self.db.guildBankWindow.x = x
        self.db.guildBankWindow.y = y
    end)

    if _G.UISpecialFrames then
        local found = false
        for _, name in ipairs(_G.UISpecialFrames) do
            if name == "RoithiGuildBankFrame" then found = true break end
        end
        if not found then table.insert(_G.UISpecialFrames, "RoithiGuildBankFrame") end
    end
    frame:HookScript("OnHide", function()
        if self.isGuildBankOpen then self:CloseGuildBank() end
    end)

    frame:Hide()
    self.guildFrame = frame
    self.guildMode = "bank"
    self.guildSearchText = ""
    self:CreateGuildHeader()
    self:CreateGuildTabStrip()
    self:CreateGuildSubPanels()
    self:CreateGuildFooter()
end

function BankMod:CreateGuildHeader()
    local header = CreateFrame("Frame", nil, self.guildFrame)
    header:SetHeight(26)
    header:SetPoint("TOPLEFT", self.guildFrame, "TOPLEFT", 6, -6)
    header:SetPoint("TOPRIGHT", self.guildFrame, "TOPRIGHT", -6, -6)
    self.guildHeader = header

    local closeBtn = CreateFrame("Button", nil, header)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 0, 0)
    local closeTex = closeBtn:CreateTexture(nil, "ARTWORK")
    closeTex:SetAllPoints(closeBtn)
    if closeTex.SetAtlas then closeTex:SetAtlas("common-icon-redx") else closeTex:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up") end
    closeBtn:SetScript("OnClick", function() self:CloseGuildBank() end)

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

    local title = header:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, title, 12, "headerFontSize", "OUTLINE")
    title:SetPoint("LEFT", header, "LEFT", 2, 0)
    title:SetText(L["Guild Bank"] or "Guild Bank")
    title:SetTextColor(0.20, 0.80, 1.0, 1)
    self.guildTitle = title

    local search = CreateFrame("EditBox", "RoithiGuildBankSearchBox", header, "BackdropTemplate")
    search:SetHeight(22)
    search:SetPoint("LEFT", title, "RIGHT", 10, 0)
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
    placeholder:SetJustifyH("LEFT")
    placeholder:SetText(L["Search items (e.g. ring or trinket, type:gear)..."] or "Search items...")
    placeholder:SetTextColor(0.78, 0.82, 0.87, 0.70)
    self.guildSearchPlaceholder = placeholder

    search:SetScript("OnTextChanged", function(s)
        local txt = s:GetText() or ""
        self.guildSearchText = txt
        placeholder:SetShown(txt == "")
        self:RefreshGuildBankGrid()
    end)
    search:SetScript("OnEscapePressed", function(s)
        s:SetText("")
        if s.ClearFocus then s:ClearFocus() end
    end)
    self.guildSearchBox = search
end

function BankMod:CreateGuildTabStrip()
    local bar = CreateFrame("Frame", nil, self.guildFrame)
    bar:SetHeight(24)
    bar:SetPoint("TOPLEFT", self.guildHeader, "BOTTOMLEFT", 0, -4)
    bar:SetPoint("TOPRIGHT", self.guildHeader, "BOTTOMRIGHT", 0, -4)
    self.guildTabStrip = bar

    local modes = {
        { id = "bank", name = L["Items"] or "Items", minW = 64 },
        { id = "log", name = L["Transactions"] or "Transactions", minW = 98 },
        { id = "moneylog", name = L["Money Log"] or "Money Log", minW = 84 },
        { id = "tabinfo", name = L["Tab Info"] or "Tab Info", minW = 74 },
    }
    local prev = nil
    for idx = #modes, 1, -1 do
        local m = modes[idx]
        local btn = Shared.CreateFlatButton(bar, m.minW, 20, m.name, self, 10)
        btn.minWidth = m.minW
        Shared.FitFlatButtonWidth(btn, m.minW, 16)
        btn:ClearAllPoints()
        if not prev then
            btn:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        else
            btn:SetPoint("RIGHT", prev, "LEFT", -3, 0)
        end
        btn.modeId = m.id
        btn:SetScript("OnClick", function()
            self:SetGuildBankMode(m.id)
        end)
        self.guildModeButtons[idx] = btn
        prev = btn
    end

    local buyBtn = Shared.CreateFlatButton(bar, 22, 22, "+", self, 12)
    buyBtn:SetScript("OnClick", function()
        if _G.StaticPopup_Show then
            local cost = (_G.GetGuildBankTabCost and _G.GetGuildBankTabCost()) or 0
            local costStr = (_G.GetMoneyString and _G.GetMoneyString(cost)) or Shared.FormatCopper(cost)
            _G.StaticPopup_Show("ROITHI_CONFIRM_BUY_GUILDBANK_TAB", costStr)
        end
    end)
    if _G.StaticPopupDialogs and not _G.StaticPopupDialogs["ROITHI_CONFIRM_BUY_GUILDBANK_TAB"] then
        _G.StaticPopupDialogs["ROITHI_CONFIRM_BUY_GUILDBANK_TAB"] = {
            text = L["Purchase guild bank tab for %s?"] or "Purchase guild bank tab for %s?",
            button1 = L["Yes"] or _G.ACCEPT or "Yes",
            button2 = L["Cancel"] or _G.CANCEL or "Cancel",
            OnAccept = function()
                if _G.BuyGuildBankTab then ns.Utils.SafeCall(_G.BuyGuildBankTab) end
            end,
            timeout = 0,
            whileDead = false,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
    self.guildBuyTabBtn = buyBtn
end

function BankMod:CreateGuildSubPanels()
    local inset = CreateFrame("Frame", nil, self.guildFrame, "BackdropTemplate")
    inset:SetPoint("TOPLEFT", self.guildTabStrip, "BOTTOMLEFT", 0, -6)
    inset:SetPoint("BOTTOMRIGHT", self.guildFrame, "BOTTOMRIGHT", -8, 34)
    if inset.SetBackdrop then
        inset:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        inset:SetBackdropColor(0.05, 0.05, 0.05, 0.90)
        inset:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
    end
    inset:Hide()
    self.guildSubInset = inset

    local logFrame = CreateFrame("ScrollingMessageFrame", "RoithiGuildBankLogFrame", inset)
    logFrame:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -8)
    logFrame:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -8, 8)
    if logFrame.SetFading then logFrame:SetFading(false) end
    if logFrame.SetMaxLines then logFrame:SetMaxLines(200) end
    if logFrame.SetInsertMode then logFrame:SetInsertMode("BOTTOM") end
    if logFrame.SetJustifyH then logFrame:SetJustifyH("LEFT") end
    Shared.ApplyFont(self, logFrame, 12, "searchFontSize", "")
    if logFrame.EnableMouseWheel then logFrame:EnableMouseWheel(true) end
    logFrame:SetScript("OnMouseWheel", function(f, delta)
        if delta > 0 and f.ScrollUp then f:ScrollUp() elseif delta < 0 and f.ScrollDown then f:ScrollDown() end
    end)
    logFrame:Hide()
    self.guildLogFrame = logFrame

    local infoPanel = CreateFrame("Frame", nil, inset)
    infoPanel:SetAllPoints(inset)
    infoPanel:Hide()
    local eb = CreateFrame("EditBox", nil, infoPanel)
    if eb.SetMultiLine then eb:SetMultiLine(true) end
    if eb.SetAutoFocus then eb:SetAutoFocus(false) end
    eb:SetPoint("TOPLEFT", infoPanel, "TOPLEFT", 8, -8)
    eb:SetPoint("BOTTOMRIGHT", infoPanel, "BOTTOMRIGHT", -8, 34)
    Shared.ApplyFont(self, eb, 12, "searchFontSize", "")
    if eb.SetTextColor then eb:SetTextColor(0.92, 0.92, 0.92, 1) end
    eb:SetScript("OnEscapePressed", function(s) if s.ClearFocus then s:ClearFocus() end end)
    infoPanel.editBox = eb

    local saveBtn = Shared.CreateFlatButton(infoPanel, 84, 22, L["Save"] or "Save", self, 11)
    saveBtn:SetPoint("BOTTOMRIGHT", infoPanel, "BOTTOMRIGHT", -8, 6)
    saveBtn:SetScript("OnClick", function()
        local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
        if _G.SetGuildBankText then
            ns.Utils.SafeCall(_G.SetGuildBankText, tab, eb:GetText() or "")
            if RoithiUI and RoithiUI.Print then
                RoithiUI:Print(L["Tab info saved."] or "Tab info saved.")
            end
        end
    end)
    infoPanel.saveBtn = saveBtn
    self.guildInfoPanel = infoPanel
end

function BankMod:CreateGuildFooter()
    local footer = CreateFrame("Frame", nil, self.guildFrame)
    footer:SetHeight(24)
    footer:SetPoint("BOTTOMLEFT", self.guildFrame, "BOTTOMLEFT", 6, 6)
    footer:SetPoint("BOTTOMRIGHT", self.guildFrame, "BOTTOMRIGHT", -6, 6)
    self.guildFooter = footer

    local moneyText = footer:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, moneyText, 12, "goldFontSize", "OUTLINE")
    moneyText:SetPoint("LEFT", footer, "LEFT", 2, 0)
    self.guildMoneyText = moneyText

    local depBtn = Shared.CreateFlatButton(footer, 68, 20, L["Deposit"] or "Deposit", self, 10)
    Shared.FitFlatButtonWidth(depBtn, 68, 16)
    depBtn:SetPoint("LEFT", moneyText, "RIGHT", 6, 0)
    depBtn:SetScript("OnClick", function()
        if _G.StaticPopup_Show then _G.StaticPopup_Show("ROITHI_GUILDBANK_DEPOSIT") end
    end)
    self.guildDepositBtn = depBtn

    local wdBtn = Shared.CreateFlatButton(footer, 78, 20, L["Withdraw"] or "Withdraw", self, 10)
    Shared.FitFlatButtonWidth(wdBtn, 78, 16)
    wdBtn:SetPoint("LEFT", depBtn, "RIGHT", 4, 0)
    wdBtn:SetScript("OnClick", function()
        if _G.StaticPopup_Show then _G.StaticPopup_Show("ROITHI_GUILDBANK_WITHDRAW") end
    end)
    self.guildWithdrawBtn = wdBtn

    local limitText = footer:CreateFontString(nil, "OVERLAY")
    Shared.ApplyFont(self, limitText, 11, "freeSlotsFontSize", "OUTLINE")
    limitText:SetPoint("RIGHT", footer, "RIGHT", -2, 0)
    self.guildLimitText = limitText
end

function BankMod:AcquireGuildTabButton(index)
    if self.guildTabButtons[index] then return self.guildTabButtons[index] end
    local btn = CreateFrame("Button", nil, self.guildTabStrip, "BackdropTemplate")
    btn:SetSize(22, 22)
    if btn.RegisterForClicks then btn:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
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
    self.guildTabButtons[index] = btn
    return btn
end

function BankMod:UpdateGuildTabsStrip()
    local numTabs = (_G.GetNumGuildBankTabs and _G.GetNumGuildBankTabs()) or 0
    local currentTab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    local lastBtn = nil

    for idx = 1, numTabs do
        local btn = self:AcquireGuildTabButton(idx)
        local name, icon, isViewable, _, _, remainingWithdrawals = _G.GetGuildBankTabInfo(idx)
        btn:ClearAllPoints()
        if not lastBtn then
            btn:SetPoint("LEFT", self.guildTabStrip, "LEFT", 0, 0)
        else
            btn:SetPoint("LEFT", lastBtn, "RIGHT", 3, 0)
        end
        btn.icon:SetTexture(icon or 133633)
        if btn.icon.SetDesaturated then btn.icon:SetDesaturated(not isViewable) end
        local isSelected = (idx == currentTab)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(isSelected and 0.30 or 0.20, isSelected and 0.60 or 0.20, isSelected and 1.0 or 0.20, 1.0)
            btn:SetBackdropColor(isSelected and 0.15 or 0.10, isSelected and 0.35 or 0.10, isSelected and 0.60 or 0.10, 0.90)
        end
        btn:SetScript("OnClick", function(_, mouseBtn)
            if _G.SetCurrentGuildBankTab then _G.SetCurrentGuildBankTab(idx) end
            if _G.QueryGuildBankTab then ns.Utils.SafeCall(_G.QueryGuildBankTab, idx) end
            local canEdit = (_G.CanEditGuildBankTabInfo and _G.CanEditGuildBankTabInfo(idx)) or (_G.IsGuildLeader and _G.IsGuildLeader())
            if mouseBtn == "RightButton" and canEdit then
                self:OpenTabSettingsPopup({ isGuildTab = true, id = idx, name = name, icon = icon }, self.guildFrame)
            end
            self:RefreshGuildBankWindow()
        end)
        btn:SetScript("OnEnter", function(b)
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
                _G.GameTooltip:SetText((name and name ~= "") and name or string.format("%s %d", L["Bank Tab"] or "Tab", idx), 1, 1, 1)
                if not isViewable then
                    _G.GameTooltip:AddLine(L["Locked"] or "Locked", 1, 0.3, 0.3)
                elseif remainingWithdrawals and (remainingWithdrawals < 0 or remainingWithdrawals >= 1e9) then
                    _G.GameTooltip:AddLine((L["Remaining Withdrawals:"] or "Remaining Withdrawals:") .. " " .. (L["Unlimited"] or "Unlimited"), 0.2, 0.9, 0.2)
                elseif remainingWithdrawals then
                    _G.GameTooltip:AddLine((L["Remaining Withdrawals:"] or "Remaining Withdrawals:") .. " " .. tostring(remainingWithdrawals), 0.8, 0.8, 0.8)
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
    for idx = numTabs + 1, #self.guildTabButtons do
        self.guildTabButtons[idx]:Hide()
    end

    local canBuy = (numTabs < MAX_GUILDBANK_TABS) and (_G.IsGuildLeader and _G.IsGuildLeader())
    self.guildBuyTabBtn:SetShown(canBuy == true)
    if canBuy then
        self.guildBuyTabBtn:ClearAllPoints()
        if lastBtn then
            self.guildBuyTabBtn:SetPoint("LEFT", lastBtn, "RIGHT", 4, 0)
        else
            self.guildBuyTabBtn:SetPoint("LEFT", self.guildTabStrip, "LEFT", 0, 0)
        end
    end

    for _, btn in ipairs(self.guildModeButtons) do
        local isSel = (btn.modeId == self.guildMode)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(isSel and 0.30 or 0.20, isSel and 0.60 or 0.20, isSel and 1.0 or 0.20, 1.0)
            btn:SetBackdropColor(isSel and 0.15 or 0.10, isSel and 0.35 or 0.10, isSel and 0.60 or 0.10, 0.90)
        end
    end
end

function BankMod:AcquireGuildSlot(index)
    if self.guildSlots[index] then return self.guildSlots[index] end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return nil end
    self:CreateGuildBankFrame()

    local slotParent = CreateFrame("Frame", nil, self.guildFrame)
    slotParent:SetSize(self.db.slotSize or 36, self.db.slotSize or 36)
    slotParent:SetFrameLevel(self.guildFrame:GetFrameLevel() + 5)

    local slot = CreateFrame("ItemButton", "RoithiGuildBankSlot" .. index, slotParent)
    slot:SetAllPoints(slotParent)
    slot:SetFrameLevel(slotParent:GetFrameLevel() + 1)
    slot.slotParent = slotParent
    Shared.StyleSlotFrame(self, slot)

    if slot.RegisterForClicks then slot:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    if slot.RegisterForDrag then slot:RegisterForDrag("LeftButton") end

    slot.SplitStack = function(btn, amount)
        local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
        if _G.SplitGuildBankItem then
            ns.Utils.SafeCall(_G.SplitGuildBankItem, tab, btn.slotID or index, amount)
        end
    end

    slot:SetScript("OnClick", function(s, button)
        self:HandleGuildSlotClick(s, button)
    end)
    slot:SetScript("OnDragStart", function(s)
        local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
        if _G.PickupGuildBankItem then ns.Utils.SafeCall(_G.PickupGuildBankItem, tab, s.slotID) end
    end)
    slot:SetScript("OnReceiveDrag", function(s)
        local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
        if _G.PickupGuildBankItem then ns.Utils.SafeCall(_G.PickupGuildBankItem, tab, s.slotID) end
    end)
    slot:SetScript("OnEnter", function(s)
        self.activeGuildTooltipSlot = s
        if _G.GameTooltip and _G.GameTooltip.SetGuildBankItem then
            local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
            _G.GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            ns.Utils.SafeCall(_G.GameTooltip.SetGuildBankItem, _G.GameTooltip, tab, s.slotID)
            _G.GameTooltip:Show()
        end
    end)
    slot:SetScript("OnLeave", function(s)
        if self.activeGuildTooltipSlot == s then self.activeGuildTooltipSlot = nil end
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        if _G.ResetCursor then _G.ResetCursor() end
    end)

    self.guildSlots[index] = slot
    return slot
end

function BankMod:HandleGuildSlotClick(s, button)
    local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    local slotID = s.slotID
    local link = _G.GetGuildBankItemLink and _G.GetGuildBankItemLink(tab, slotID)
    if _G.HandleModifiedItemClick and link and _G.HandleModifiedItemClick(link) then
        return
    end
    if _G.IsModifiedClick and _G.IsModifiedClick("SPLITSTACK") and not (_G.CursorHasItem and _G.CursorHasItem()) then
        if _G.GetGuildBankItemInfo and _G.StackSplitFrame and _G.StackSplitFrame.OpenStackSplitFrame then
            local _, count, locked = _G.GetGuildBankItemInfo(tab, slotID)
            if not locked and count and count > 1 then
                _G.StackSplitFrame:OpenStackSplitFrame(count, s, "BOTTOMLEFT", "TOPLEFT")
                return
            end
        end
    end
    if button == "RightButton" then
        if _G.IsAltKeyDown and _G.IsAltKeyDown() then
            if s.itemData and s.itemData.itemID then
                local favs = Shared.GetSharedFavorites(self)
                favs[s.itemData.itemID] = not favs[s.itemData.itemID]
                self:RefreshGuildBankGrid()
            end
            return
        end
        if _G.AutoStoreGuildBankItem then
            ns.Utils.SafeCall(_G.AutoStoreGuildBankItem, tab, slotID)
        end
    elseif _G.PickupGuildBankItem then
        ns.Utils.SafeCall(_G.PickupGuildBankItem, tab, slotID)
    end
end

function BankMod:GetGuildSlotItemData(tab, slotID)
    if not _G.GetGuildBankItemInfo then return nil end
    local texture, count, locked, _, quality = _G.GetGuildBankItemInfo(tab, slotID)
    if not texture then return nil end
    local link = _G.GetGuildBankItemLink and _G.GetGuildBankItemLink(tab, slotID)
    local itemID = link and tonumber(link:match("item:(%d+)"))
    local meta = Shared.BuildStaticItemMeta(itemID, link, quality or 1)
    return {
        itemID = itemID,
        name = meta.name or (link and link:match("%[(.-)%]")) or ("Item " .. tostring(itemID or slotID)),
        quality = quality or meta.quality or 1,
        count = count or 1,
        link = link,
        texture = texture,
        classID = meta.classID,
        subclassID = meta.subclassID,
        itemType = meta.itemType,
        itemSubType = meta.itemSubType,
        equipLoc = meta.equipLoc,
        itemLevel = meta.itemLevel,
        isCraftingReagent = meta.isCraftingReagent,
        isLocked = (locked == true),
    }
end

function BankMod:SetGuildBankMode(mode)
    self.guildMode = mode
    local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    if mode == "log" and _G.QueryGuildBankLog then
        ns.Utils.SafeCall(_G.QueryGuildBankLog, tab)
    elseif mode == "moneylog" and _G.QueryGuildBankLog then
        ns.Utils.SafeCall(_G.QueryGuildBankLog, MAX_GUILDBANK_TABS + 1)
    elseif mode == "tabinfo" and _G.QueryGuildBankText then
        ns.Utils.SafeCall(_G.QueryGuildBankText, tab)
    end
    self:RefreshGuildBankWindow()
end

function BankMod:RefreshGuildLogs()
    if not self.guildLogFrame then return end
    if self.guildLogFrame.Clear then self.guildLogFrame:Clear() end
    local addMsg = self.guildLogFrame.AddMessage
    if not addMsg then return end
    local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    if self.guildMode == "log" and _G.GetNumGuildBankTransactions then
        local num = _G.GetNumGuildBankTransactions(tab) or 0
        if num == 0 then
            addMsg(self.guildLogFrame, L["No transactions recorded for this tab."] or "No transactions recorded.")
            return
        end
        for idx = num, 1, -1 do
            local txType, name, itemLink, count, tab1, tab2 = _G.GetGuildBankTransaction(tab, idx)
            local actor = name or L["Unknown"] or _G.UNKNOWN or "Unknown"
            local line = string.format("|cff00ccff%s|r %s %s x%d (T%s->T%s)", actor, tostring(txType or ""), tostring(itemLink or ""), count or 1, tostring(tab1 or tab), tostring(tab2 or tab))
            addMsg(self.guildLogFrame, line)
        end
    elseif self.guildMode == "moneylog" and _G.GetNumGuildBankMoneyTransactions then
        local num = _G.GetNumGuildBankMoneyTransactions() or 0
        if num == 0 then
            addMsg(self.guildLogFrame, L["No money transactions recorded."] or "No money transactions recorded.")
            return
        end
        for idx = num, 1, -1 do
            local txType, name, amount = _G.GetGuildBankMoneyTransaction(idx)
            local actor = name or L["Unknown"] or _G.UNKNOWN or "Unknown"
            addMsg(self.guildLogFrame, string.format("|cff00ccff%s|r %s %s", actor, tostring(txType or ""), Shared.FormatCopper(amount or 0)))
        end
    end
end

function BankMod:UpdateGuildFooter()
    if not self.guildFooter then return end
    local money = (_G.GetGuildBankMoney and _G.GetGuildBankMoney()) or 0
    self.guildMoneyText:SetText(Shared.FormatCopper(money))
    local canWd = (_G.CanWithdrawGuildBankMoney and _G.CanWithdrawGuildBankMoney()) == true
    if self.guildWithdrawBtn.SetEnabled then self.guildWithdrawBtn:SetEnabled(canWd) end
    self.guildWithdrawBtn:SetAlpha(canWd and 1.0 or 0.4)

    local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    local isViewable, remaining
    if _G.GetGuildBankTabInfo then
        local _, _, tabViewable, _, _, tabRemaining = _G.GetGuildBankTabInfo(tab)
        isViewable = tabViewable
        remaining = tabRemaining
    end
    local wdText = ""
    if _G.GetGuildBankWithdrawMoney then
        local goldLimit = _G.GetGuildBankWithdrawMoney()
        -- Forever Classic returns UINT64_MAX (18446744073709551615) for unlimited withdrawals; Retail uses -1
        local isUnlimitedGold = (goldLimit == nil or goldLimit < 0 or goldLimit >= 1e14)
        local isUnlimitedTab = (remaining == nil or remaining < 0 or remaining >= 1e9)
        if not isUnlimitedGold then
            local displayCopper = canWd and math.min(goldLimit, money) or 0
            wdText = (L["Remaining Withdrawals:"] or "Remaining:") .. " " .. Shared.FormatCopper(displayCopper)
        elseif isUnlimitedTab then
            wdText = (L["Remaining Withdrawals:"] or "Remaining:") .. " " .. (L["Unlimited"] or "Unlimited")
        else
            wdText = (L["Remaining Withdrawals:"] or "Remaining:") .. " " .. tostring(remaining)
        end
    end
    if isViewable == false then
        wdText = "|cffff4444" .. (L["Locked"] or "Locked") .. "|r"
    end
    self.guildLimitText:SetText(wdText)
end

function BankMod:RefreshGuildBankWindow()
    if not self.isGuildBankOpen or not self.guildFrame then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingGuildUpdate = true
        return
    end
    self:RefreshGuildBankGrid()
end

function BankMod:RefreshGuildBankGrid()
    if not self.guildFrame then return end
    self:UpdateGuildTabsStrip()
    self:UpdateGuildFooter()

    local cols = math.max(7, self.db.guildColumns or 14)
    local slotSize = self.db.slotSize or 36
    local spacing = self.db.spacing or 2
    local gridW = cols * slotSize + (cols - 1) * spacing
    local rows = math.ceil(MAX_GUILDBANK_SLOTS_PER_TAB / cols)
    local gridH = rows * slotSize + (rows - 1) * spacing
    local headerH = 6 + 26 + 4 + 24 + 6
    local frameW = math.max(460, gridW + 16)
    self.guildFrame:SetSize(frameW, headerH + gridH + 34)

    local isBankView = (self.guildMode == "bank")
    self.guildSubInset:SetShown(not isBankView)
    self.guildLogFrame:SetShown(self.guildMode == "log" or self.guildMode == "moneylog")
    self.guildInfoPanel:SetShown(self.guildMode == "tabinfo")

    if not isBankView then
        for _, slotFrame in ipairs(self.guildSlots) do
            slotFrame:Hide()
            if slotFrame.slotParent then slotFrame.slotParent:Hide() end
        end
        if self.guildMode == "tabinfo" and _G.GetGuildBankText then
            local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
            self.guildInfoPanel.editBox:SetText(_G.GetGuildBankText(tab) or "")
            local canEdit = _G.CanEditGuildBankTabInfo and _G.CanEditGuildBankTabInfo(tab)
            self.guildInfoPanel.saveBtn:SetShown(canEdit == true)
        else
            self:RefreshGuildLogs()
        end
        return
    end

    local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
    if self.guildSearchBox and self.guildSearchBox.GetText then
        local txt = self.guildSearchBox:GetText()
        if txt ~= nil then
            self.guildSearchText = txt
            if self.guildSearchPlaceholder then
                self.guildSearchPlaceholder:SetShown(txt == "")
            end
        end
    end
    local isSearching = (self.guildSearchText and self.guildSearchText ~= "")
    for idx = 1, MAX_GUILDBANK_SLOTS_PER_TAB do
        local slotFrame = self:AcquireGuildSlot(idx)
        if slotFrame then
            local col = math.floor((idx - 1) / 7)
            local row = (idx - 1) % 7
            if cols ~= 14 then
                col = (idx - 1) % cols
                row = math.floor((idx - 1) / cols)
            end
            slotFrame.slotParent:SetSize(slotSize, slotSize)
            slotFrame.slotParent:ClearAllPoints()
            slotFrame.slotParent:SetPoint("TOPLEFT", self.guildFrame, "TOPLEFT", 8 + col * (slotSize + spacing), -(headerH + row * (slotSize + spacing)))
            slotFrame.slotParent:Show()
            slotFrame:Show()
            slotFrame.slotID = idx
            slotFrame:SetID(idx)
            local itemData = self:GetGuildSlotItemData(tab, idx)
            slotFrame.itemData = itemData
            if itemData then
                local matched = (not isSearching) or Shared.MatchesSearchQuery(self, itemData, self.guildSearchText)
                Shared.ApplySlotAdornments(self, slotFrame, itemData, isSearching and not matched, isSearching and matched)
            else
                Shared.ClearSlotAdornments(slotFrame, isSearching)
            end
        end
    end
end

function BankMod:OpenGuildBank()
    if self.db.enabled == false or self.db.enableGuildBank == false then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingGuildOpen = true
        return
    end
    self:CreateGuildBankFrame()
    self:HookBlizzardGuildBank()
    self:SuppressBlizzardFrameHelper(_G.GuildBankFrame)
    self.isGuildBankOpen = true
    self.guildFrame:Show()
    self:RefreshGuildBankGrid()

    if self.db.autoOpenBags ~= false then
        local bagsMod = Shared.GetBagsMod()
        if bagsMod and bagsMod.IsEnabled and bagsMod:IsEnabled() and bagsMod.OpenBags then
            bagsMod:OpenBags()
        end
    end
end

function BankMod:CloseGuildBank(fromBlizzard)
    if not self.isGuildBankOpen then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        self.pendingGuildClose = true
        return
    end
    self.isGuildBankOpen = false
    if self.guildFrame and self.guildFrame:IsShown() then
        self.guildFrame:Hide()
    end
    if not fromBlizzard and _G.CloseGuildBankFrame then
        ns.Utils.SafeCall(_G.CloseGuildBankFrame)
    end
end

function BankMod:OnGuildBankOpened()
    self:OpenGuildBank()
end

function BankMod:OnGuildBankClosed()
    self:CloseGuildBank(true)
end

function BankMod:OnGuildBankDataChanged()
    if self.isGuildBankOpen then self:RefreshGuildBankWindow() end
end

function BankMod:OnGuildBankTabsChanged()
    if self.isGuildBankOpen then self:RefreshGuildBankWindow() end
end

function BankMod:OnGuildMoneyChanged()
    if self.isGuildBankOpen then self:UpdateGuildFooter() end
end

function BankMod:OnGuildLogUpdated()
    if self.isGuildBankOpen and (self.guildMode == "log" or self.guildMode == "moneylog") then
        self:RefreshGuildLogs()
    end
end

function BankMod:OnGuildTextUpdated()
    if self.isGuildBankOpen and self.guildMode == "tabinfo" and self.guildInfoPanel and _G.GetGuildBankText then
        local tab = (_G.GetCurrentGuildBankTab and _G.GetCurrentGuildBankTab()) or 1
        self.guildInfoPanel.editBox:SetText(_G.GetGuildBankText(tab) or "")
    end
end

function BankMod:OnGuildTextChanged()
    self:OnGuildTextUpdated()
end

function BankMod:FlushGuildPendingStates()
    if self.pendingGuildOpen then
        self.pendingGuildOpen = nil
        self:OpenGuildBank()
    end
    if self.pendingGuildClose then
        self.pendingGuildClose = nil
        self:CloseGuildBank()
    end
    if self.pendingGuildUpdate then
        self.pendingGuildUpdate = nil
        self:RefreshGuildBankWindow()
    end
end

function BankMod:UpdateGuildBankTypography()
    local db = self.db or {}
    if self.guildFrame then
        local bgC = db.bgColor or { r = 0.05, g = 0.05, b = 0.05, a = 0.95 }
        local brC = db.borderColor or { r = 0.2, g = 0.2, b = 0.2, a = 1.0 }
        self.guildFrame:SetScale(db.scale or 1.0)
        if self.guildFrame.SetBackdropColor then self.guildFrame:SetBackdropColor(bgC.r, bgC.g, bgC.b, bgC.a) end
        if self.guildFrame.SetBackdropBorderColor then self.guildFrame:SetBackdropBorderColor(brC.r, brC.g, brC.b, brC.a) end
    end
    if self.guildTitle then Shared.ApplyFont(self, self.guildTitle, 12, "headerFontSize", "OUTLINE") end
    if self.guildSearchBox then Shared.ApplyFont(self, self.guildSearchBox, 12, "searchFontSize", "") end
    if self.guildSearchPlaceholder then Shared.ApplyFont(self, self.guildSearchPlaceholder, 12, "searchFontSize", "") end
    if self.guildLogFrame then Shared.ApplyFont(self, self.guildLogFrame, 12, "searchFontSize", "") end
    if self.guildInfoPanel then
        if self.guildInfoPanel.editBox then Shared.ApplyFont(self, self.guildInfoPanel.editBox, 12, "searchFontSize", "") end
        if self.guildInfoPanel.saveBtn and self.guildInfoPanel.saveBtn.label then Shared.ApplyFont(self, self.guildInfoPanel.saveBtn.label, 11, "categoryFontSize", "OUTLINE") end
    end
    if self.guildBuyTabBtn and self.guildBuyTabBtn.label then Shared.ApplyFont(self, self.guildBuyTabBtn.label, 12, "categoryFontSize", "OUTLINE") end
    if self.guildDepositBtn and self.guildDepositBtn.label then
        Shared.ApplyFont(self, self.guildDepositBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.guildDepositBtn, 68, 16)
    end
    if self.guildWithdrawBtn and self.guildWithdrawBtn.label then
        Shared.ApplyFont(self, self.guildWithdrawBtn.label, 10, "categoryFontSize", "OUTLINE")
        Shared.FitFlatButtonWidth(self.guildWithdrawBtn, 78, 16)
    end
    if self.guildModeButtons then
        for _, btn in ipairs(self.guildModeButtons) do
            if btn.label then
                Shared.ApplyFont(self, btn.label, 10, "categoryFontSize", "OUTLINE")
                Shared.FitFlatButtonWidth(btn, btn.minWidth or 64, 16)
            end
        end
    end
    if self.guildMoneyText then Shared.ApplyFont(self, self.guildMoneyText, 12, "goldFontSize", "OUTLINE") end
    if self.guildLimitText then Shared.ApplyFont(self, self.guildLimitText, 11, "freeSlotsFontSize", "OUTLINE") end
    if self.guildSlots then
        for _, slot in ipairs(self.guildSlots) do
            Shared.UpdateSlotBadgeGeometry(self, slot)
        end
    end
end
