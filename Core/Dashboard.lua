local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local LibRoithi = LibStub("LibRoithi-1.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI", true)

-- Config Logic
-- ============================================================================
-- THE DASHBOARD WINDOW
-- This file controls the "RoithiUI Dashboard" floating window.
-- ============================================================================
local Config = RoithiUI.Config or {}
RoithiUI.Config = Config

function Config:CreateDashboard()
    if self.dashboard then return end

    -- Main Container
    local f = CreateFrame("Frame", "RoithiUIDashboard", UIParent, "BackdropTemplate")
    f:SetSize(230, 96)
    if EditModeManagerFrame then
        f:SetPoint("TOPLEFT", EditModeManagerFrame, "TOPRIGHT", 2, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    if ns.UI and ns.UI.CreateWindowChrome then
        ns.UI.CreateWindowChrome(f, "RoithiUI", L["Edit Mode"] or "Edit Mode", { hideClose = true, titleSize = 14 })
    else
        LibRoithi.mixins:CreateBackdrop(f)
    end

    -- Content Container
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", 0, -39)
    content:SetPoint("BOTTOMRIGHT", 0, 4)
    f.content = content

    -- Bottom "Open Settings" Button
    local settingsBtn
    if ns.UI and ns.UI.CreateButton then
        settingsBtn = ns.UI.CreateButton(content, 176, 28, L["Open Full Settings"] or "Open Full Settings", "Primary", 11)
    else
        settingsBtn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        settingsBtn:SetSize(176, 28)
        settingsBtn:SetText(L["Open Full Settings"] or "Open Full Settings")
    end
    settingsBtn:SetPoint("CENTER", 0, 0)
    settingsBtn:SetScript("OnClick", function()
        -- Open AceConfig Dialog
        if LibStub("AceConfigDialog-3.0") then
            LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
        else
            print("RoithiUI: Settings not available.")
        end
    end)

    if EditModeManagerFrame then
        local LEM = LibStub("LibEditMode-Roithi", true)
        if LEM then
            LEM:RegisterCallback('enter', function() f:Show() end)
            LEM:RegisterCallback('exit', function() f:Hide() end)
            if not LEM.isEditing then f:Hide() end
        end
    end

    self.dashboard = f
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function()
    Config:CreateDashboard()
end)

