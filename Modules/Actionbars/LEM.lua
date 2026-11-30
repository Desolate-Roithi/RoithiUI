local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local AB = RoithiUI:GetModule("Actionbars")
local LEM = LibStub("LibEditMode-Roithi", true)
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")

local BAR_DISPLAY_NAMES = {
    bar1 = "Action Bar 1",
    bar2 = "Action Bar 2",
    bar3 = "Action Bar 3",
    bar4 = "Action Bar 4",
    bar5 = "Action Bar 5",
    bar6 = "Action Bar 6",
    bar7 = "Action Bar 7",
    bar8 = "Action Bar 8",
    pet = "Pet Action Bar",
    stance = "Stance / Shapeshift Bar",
    extraAction = "Extra Action Button",
    zoneAction = "Zone Ability Button",
}

local function OpenActionbarsSettings()
    if RoithiUI and RoithiUI.OpenSettings then
        RoithiUI:OpenSettings("actionbars")
    elseif LibStub("AceConfigDialog-3.0") then
        LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "actionbars_group", "actionbars")
        LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
    end
end

function AB:SetupVehicleLeaveLEM()
    if InCombatLockdown and InCombatLockdown() then return end
    if not LEM then return end
    local vContainer = self.vehicleLeaveContainer
    if not vContainer or vContainer.lemRegistered then return end

    vContainer.lemRegistered = true
    vContainer.editModeName = L["Leave Vehicle Button"] or "Leave Vehicle Button"
    local defaults = { point = "BOTTOM", x = 238, y = 30 }

    LEM:AddFrame(vContainer, function(f, _, point, x, y)
        if InCombatLockdown and InCombatLockdown() then return end
        self.db.vehicleLeave = self.db.vehicleLeave or {}
        self.db.vehicleLeave.point = point
        self.db.vehicleLeave.x = x
        self.db.vehicleLeave.y = y
        if self.AnchorVehicleLeaveButton then
            self:AnchorVehicleLeaveButton()
        elseif f and f.ClearAllPoints and f.SetPoint then
            f:ClearAllPoints()
            f:SetPoint(point, UIParent, point, x, y)
        end
    end, defaults)

    if LEM.AddFrameSettings then
        local settings = {
            {
                name = L["X Position"] or "X Position",
                kind = LEM.SettingType.Slider,
                minValue = -2500,
                maxValue = 2500,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.vehicleLeave and self.db.vehicleLeave.x or defaults.x end,
                set = function(_, val)
                    self.db.vehicleLeave = self.db.vehicleLeave or {}
                    self.db.vehicleLeave.point = self.db.vehicleLeave.point or defaults.point
                    self.db.vehicleLeave.x = val
                    if self.db.vehicleLeave.y == nil then
                        self.db.vehicleLeave.y = defaults.y
                    end
                    if self.AnchorVehicleLeaveButton then
                        self:AnchorVehicleLeaveButton()
                    end
                end,
            },
            {
                name = L["Y Position"] or "Y Position",
                kind = LEM.SettingType.Slider,
                minValue = -1500,
                maxValue = 1500,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.vehicleLeave and self.db.vehicleLeave.y or defaults.y end,
                set = function(_, val)
                    self.db.vehicleLeave = self.db.vehicleLeave or {}
                    self.db.vehicleLeave.point = self.db.vehicleLeave.point or defaults.point
                    if self.db.vehicleLeave.x == nil then
                        self.db.vehicleLeave.x = defaults.x
                    end
                    self.db.vehicleLeave.y = val
                    if self.AnchorVehicleLeaveButton then
                        self:AnchorVehicleLeaveButton()
                    end
                end,
            },
            {
                name = L["Button Size"] or "Button Size",
                kind = LEM.SettingType.Slider,
                minValue = 20,
                maxValue = 60,
                valueStep = 1,
                formatter = function(v) return string.format("%.0f", v) end,
                get = function() return self.db.vehicleLeave and self.db.vehicleLeave.buttonSize or 32 end,
                set = function(_, val)
                    self.db.vehicleLeave = self.db.vehicleLeave or {}
                    self.db.vehicleLeave.buttonSize = val
                    if self.AnchorVehicleLeaveButton then
                        self:AnchorVehicleLeaveButton()
                    end
                end,
            },
        }
        LEM:AddFrameSettings(vContainer, settings)
    end

    if LEM.AddFrameSettingsButtons then
        LEM:AddFrameSettingsButtons(vContainer, {
            {
                text = L["Reset to Action Bar 1"] or "Reset to Action Bar 1",
                click = function()
                    if InCombatLockdown and InCombatLockdown() then return end
                    self.db.vehicleLeave = self.db.vehicleLeave or {}
                    self.db.vehicleLeave.point = nil
                    self.db.vehicleLeave.x = nil
                    self.db.vehicleLeave.y = nil
                    if self.AnchorVehicleLeaveButton then
                        self:AnchorVehicleLeaveButton()
                    end
                end,
            },
            {
                text = L["Open Full Settings"] or "Open Full Settings",
                click = OpenActionbarsSettings,
            },
        })
    end
end

function AB:SetupLEM()
    if InCombatLockdown and InCombatLockdown() then return end
    if not LEM then return end

    for barKey, container in pairs(self.bars) do
        if not container.lemRegistered then
            container.lemRegistered = true
            local displayName = L[BAR_DISPLAY_NAMES[barKey] or barKey] or barKey
            container.editModeName = displayName

            local defBar = ns.Defaults.profile.Actionbars[barKey]
            local defaults = { point = defBar.point, x = defBar.x, y = defBar.y }

            LEM:AddFrame(container, function(f, _, point, x, y)
                if InCombatLockdown and InCombatLockdown() then return end
                self.db[barKey] = self.db[barKey] or {}
                local barDb = self.db[barKey]
                local relPt = point or barDb.point or defaults.point or "BOTTOM"
                local startPt = relPt
                local finalX, finalY = x or 0, y or 0
                if (barKey == "stance" or barDb.startPoint) and self.GetBarStartPoint then
                    startPt = self:GetBarStartPoint(barKey, barDb)
                    if startPt ~= relPt and ns.Utils and ns.Utils.MigratePointCoordinates then
                        local w = (f.GetWidth and f:GetWidth()) or 36
                        local h = (f.GetHeight and f:GetHeight()) or 36
                        finalX, finalY = ns.Utils.MigratePointCoordinates(relPt, startPt, finalX, finalY, w, h)
                    end
                    barDb.startPoint = startPt
                end
                f:ClearAllPoints()
                f:SetPoint(startPt, UIParent, relPt, finalX, finalY)
                barDb.point = relPt
                barDb.x = finalX
                barDb.y = finalY
            end, defaults)

        if LEM.AddFrameSettings then
            local maxBarCount = self.BAR_CONFIGS and self.BAR_CONFIGS[barKey] and self.BAR_CONFIGS[barKey].count or 12
            local settings = {
                {
                    name = L["X Position"] or "X Position",
                    kind = LEM.SettingType.Slider,
                    minValue = -2500,
                    maxValue = 2500,
                    valueStep = 1,
                    formatter = function(v) return string.format("%.0f", v) end,
                    get = function() return self.db[barKey] and self.db[barKey].x or defaults.x end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].x = val
                        if not (InCombatLockdown and InCombatLockdown()) then
                            local relPt = self.db[barKey].point or defaults.point or "BOTTOM"
                            local startPt = self.GetBarStartPoint and self:GetBarStartPoint(barKey, self.db[barKey]) or relPt
                            local py = self.db[barKey].y or defaults.y
                            container:ClearAllPoints()
                            container:SetPoint(startPt, UIParent, relPt, val, py)
                        end
                    end,
                },
                {
                    name = L["Y Position"] or "Y Position",
                    kind = LEM.SettingType.Slider,
                    minValue = -1500,
                    maxValue = 1500,
                    valueStep = 1,
                    formatter = function(v) return string.format("%.0f", v) end,
                    get = function() return self.db[barKey] and self.db[barKey].y or defaults.y end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].y = val
                        if not (InCombatLockdown and InCombatLockdown()) then
                            local relPt = self.db[barKey].point or defaults.point or "BOTTOM"
                            local startPt = self.GetBarStartPoint and self:GetBarStartPoint(barKey, self.db[barKey]) or relPt
                            local px = self.db[barKey].x or defaults.x
                            container:ClearAllPoints()
                            container:SetPoint(startPt, UIParent, relPt, px, val)
                        end
                    end,
                },
                {
                    name = L["Button Size"],
                    kind = LEM.SettingType.Slider,
                    minValue = 20,
                    maxValue = 60,
                    valueStep = 1,
                    formatter = function(v) return string.format("%.0f", v) end,
                    get = function() return self.db[barKey] and self.db[barKey].buttonSize or 36 end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].buttonSize = val
                        self:LayoutBar(barKey)
                    end,
                },
                {
                    name = L["Button Spacing"],
                    kind = LEM.SettingType.Slider,
                    minValue = 0,
                    maxValue = 20,
                    valueStep = 1,
                    formatter = function(v) return string.format("%.0f", v) end,
                    get = function() return self.db[barKey] and self.db[barKey].spacing or 4 end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].spacing = val
                        self:LayoutBar(barKey)
                    end,
                },
            }
            if maxBarCount > 1 then
                table.insert(settings, {
                    name = L["Number of Rows"] or "Number of Rows",
                    kind = LEM.SettingType.Slider,
                    minValue = 1,
                    maxValue = maxBarCount,
                    valueStep = 1,
                    formatter = function(v)
                        local maxBtn = self.db[barKey] and self.db[barKey].maxButtons or maxBarCount
                        local nearest = self:GetNearestDivisor(v, maxBtn)
                        return string.format("%.0f", nearest)
                    end,
                    get = function()
                        local maxBtn = self.db[barKey] and self.db[barKey].maxButtons or maxBarCount
                        local cur = self.db[barKey] and self.db[barKey].numRows or 1
                        return self:GetNearestDivisor(cur, maxBtn)
                    end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        local maxBtn = self.db[barKey] and self.db[barKey].maxButtons or maxBarCount
                        val = self:GetNearestDivisor(val, maxBtn)
                        self.db[barKey].numRows = val
                        self.db[barKey].buttonsPerRow = math.floor(maxBtn / val)
                        self:LayoutBar(barKey)
                    end,
                })
            end
            if maxBarCount > 1 then
                table.insert(settings, {
                    name = L["Max Buttons"],
                    kind = LEM.SettingType.Slider,
                    minValue = 1,
                    maxValue = maxBarCount,
                    valueStep = 1,
                    formatter = function(v) return string.format("%.0f", v) end,
                    get = function() return self.db[barKey] and self.db[barKey].maxButtons or maxBarCount end,
                    set = function(_, val)
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].maxButtons = val
                        local curRows = self.db[barKey].numRows or 1
                        local newRows = self:GetNearestDivisor(curRows, val)
                        self.db[barKey].numRows = newRows
                        self.db[barKey].buttonsPerRow = math.floor(val / newRows)
                        self:LayoutBar(barKey)
                    end,
                })
            end
            if maxBarCount > 1 then
                table.insert(settings, {
                    name = L["Grow Direction"] or "Grow Direction",
                    kind = LEM.SettingType.Dropdown,
                    values = {
                        { text = L["Left to Right (Grow Right)"] or "Left to Right (Grow Right)", value = "LEFT_TO_RIGHT" },
                        { text = L["Right to Left (Grow Left)"] or "Right to Left (Grow Left)", value = "RIGHT_TO_LEFT" },
                        { text = L["Centered Horizontal"] or "Centered Horizontal", value = "CENTER_HORIZONTAL" },
                        { text = L["Top to Bottom (Grow Down)"] or "Top to Bottom (Grow Down)", value = "TOP_TO_BOTTOM" },
                        { text = L["Bottom to Top (Grow Up)"] or "Bottom to Top (Grow Up)", value = "BOTTOM_TO_TOP" },
                        { text = L["Centered Vertical"] or "Centered Vertical", value = "CENTER_VERTICAL" },
                    },
                    get = function()
                        local db = self.db[barKey] or {}
                        if self.NormalizeBarGrowthDirection then
                            return self:NormalizeBarGrowthDirection(db)
                        end
                        return db.growthDirection or (db.orientation == "VERTICAL" and "TOP_TO_BOTTOM" or "LEFT_TO_RIGHT")
                    end,
                    set = function(_, val)
                        if self.SetBarGrowthDirection then
                            self:SetBarGrowthDirection(barKey, val)
                        else
                            self.db[barKey] = self.db[barKey] or {}
                            self.db[barKey].growthDirection = val
                            self:LayoutBar(barKey)
                        end
                        if LEM.RefreshFrameSettings then
                            LEM:RefreshFrameSettings(container)
                        end
                    end,
                })
            end
            table.insert(settings, {
                name = L["Start Point"] or "Start Point",
                kind = LEM.SettingType.Dropdown,
                values = (ns.Utils and ns.Utils.GetAnchorLEMValues) and ns.Utils.GetAnchorLEMValues() or {},
                get = function()
                    if self.GetBarStartPoint then
                        return self:GetBarStartPoint(barKey, self.db[barKey])
                    end
                    return self.db[barKey] and (self.db[barKey].startPoint or self.db[barKey].point) or defaults.point or "BOTTOM"
                end,
                set = function(_, val)
                    if self.SetBarStartPoint then
                        self:SetBarStartPoint(barKey, val)
                    else
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].startPoint = val
                        self:LayoutBar(barKey)
                    end
                    if LEM.RefreshFrameSettings then
                        LEM:RefreshFrameSettings(container)
                    end
                end,
            })
            table.insert(settings, {
                name = L["Vertical Orientation"] or "Vertical Orientation",
                kind = LEM.SettingType.Checkbox,
                get = function() return self.db[barKey] and self.db[barKey].orientation == "VERTICAL" end,
                set = function(_, val)
                    if self.SetBarOrientation then
                        self:SetBarOrientation(barKey, val and "VERTICAL" or "HORIZONTAL")
                    else
                        self.db[barKey] = self.db[barKey] or {}
                        self.db[barKey].orientation = val and "VERTICAL" or "HORIZONTAL"
                        self:LayoutBar(barKey)
                    end
                    if LEM.RefreshFrameSettings then
                        LEM:RefreshFrameSettings(container)
                    end
                end,
            })
            LEM:AddFrameSettings(container, settings)
        end
        if LEM.AddFrameSettingsButtons then
            LEM:AddFrameSettingsButtons(container, {
                {
                    text = L["Open Full Settings"] or "Open Full Settings",
                    click = OpenActionbarsSettings,
                },
            })
        end
        end
    end

    self:SetupVehicleLeaveLEM()

    if LEM.RegisterCallback and not self.lemCallbackRegistered then
        LEM:RegisterCallback("enter", function()
            if self.OnEditModeEnter then
                self:OnEditModeEnter()
            else
                self:SetButtonsMouseInteractivity(false)
            end
        end)
        LEM:RegisterCallback("exit", function()
            if self.OnEditModeExit then
                self:OnEditModeExit()
            else
                self:SetButtonsMouseInteractivity(true)
            end
        end)
        self.lemCallbackRegistered = true
    end
end

function AB:TeardownLEM()
    if self.SetButtonsMouseInteractivity then
        self:SetButtonsMouseInteractivity(true)
    end
    if not LEM or not LEM.frameSelections then return end
    for _, container in pairs(self.bars) do
        local sel = LEM.frameSelections[container]
        if sel and sel.Hide then
            sel:Hide()
        end
    end
    if self.vehicleLeaveContainer then
        local vSel = LEM.frameSelections[self.vehicleLeaveContainer]
        if vSel and vSel.Hide then
            vSel:Hide()
        end
    end
end
