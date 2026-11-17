local addonName, ns = ...
if ns.skipLoad then return end

-- [MIGRATION:TEMPORARY:ObsidianIce]
-- One-time profile migration upgrading untouched legacy defaults to Obsidian & Ice.
-- Delete this file (and the `migratedObsidianIce` field) once adoption is complete.

local Migrations = {}
ns.Migrations = Migrations

local function IsColorClose(c, r, g, b, a)
    if type(c) ~= "table" then return false end
    local cr = c.r or c[1]
    local cg = c.g or c[2]
    local cb = c.b or c[3]
    local ca = c.a or c[4] or 1
    if cr == nil or cg == nil or cb == nil then return false end
    local tol = 0.01
    if math.abs(cr - r) > tol or math.abs(cg - g) > tol or math.abs(cb - b) > tol then
        return false
    end
    if a ~= nil and math.abs(ca - a) > tol then
        return false
    end
    return true
end

local function SetColorTable(tbl, r, g, b, a)
    if type(tbl) ~= "table" then return end
    tbl.r, tbl.g, tbl.b, tbl.a = r, g, b, a
end

local function MigrateChat(chat)
    if type(chat) ~= "table" then return end
    if IsColorClose(chat.backgroundColor, 0.03, 0.045, 0.05, 0.65) then
        SetColorTable(chat.backgroundColor, 0.05, 0.05, 0.05, 0.75)
    end
    if IsColorClose(chat.borderColor, 0.15, 0.15, 0.15, 1.0) then
        SetColorTable(chat.borderColor, 0.20, 0.20, 0.20, 1.0)
    end
    if IsColorClose(chat.editBoxBgColor, 0.05, 0.065, 0.08, 1.0) then
        SetColorTable(chat.editBoxBgColor, 0.05, 0.05, 0.05, 1.0)
    end
end

local function MigrateCooldownManager(cdm)
    if type(cdm) ~= "table" then return end
    if IsColorClose(cdm.borderColor, 0, 0, 0, 1) then
        SetColorTable(cdm.borderColor, 0.20, 0.20, 0.20, 1.0)
    end
    if cdm.viewers and cdm.viewers.BuffBar and IsColorClose(cdm.viewers.BuffBar.barBgColor, 0.1, 0.1, 0.1, 0.8) then
        SetColorTable(cdm.viewers.BuffBar.barBgColor, 0.05, 0.05, 0.05, 0.85)
    end
end

local function MigrateInventoryAndBars(p)
    if p.Bags and p.Bags.font == "Friz Quadrata TT" then
        p.Bags.font = "Expressway"
    end
    if p.Bank and p.Bank.font == "Friz Quadrata TT" then
        p.Bank.font = "Expressway"
    end
    if p.Totems then
        if p.Totems.font == "Friz Quadrata TT" then p.Totems.font = "Roithi Thick" end
        if IsColorClose(p.Totems.activeBorderColor, 0.2, 0.8, 0.2, 1.0) then
            SetColorTable(p.Totems.activeBorderColor, 0.20, 0.90, 0.60, 1.0)
        end
        if IsColorClose(p.Totems.selectionBorderColor, 1.0, 0.85, 0.0, 1.0) then
            SetColorTable(p.Totems.selectionBorderColor, 1.00, 0.82, 0.00, 1.0)
        end
    end
    if p.Minimap then
        if IsColorClose(p.Minimap.addonBarBgColor, 0, 0, 0, 0.6) then
            SetColorTable(p.Minimap.addonBarBgColor, 0.05, 0.05, 0.05, 0.85)
        end
        if IsColorClose(p.Minimap.dataTextBgColor, 0.05, 0.05, 0.05, 0.6) then
            SetColorTable(p.Minimap.dataTextBgColor, 0.05, 0.05, 0.05, 0.85)
        end
    end
end

--- Upgrade untouched legacy profile defaults to Obsidian & Ice tokens once per profile.
function Migrations.ApplyObsidianIceMigration(profile)
    if type(profile) ~= "table" or profile.migratedObsidianIce then return end
    if profile.General and profile.General.font == "Friz Quadrata TT" then
        profile.General.font = "Roithi Thick"
    end
    MigrateChat(profile.Chat)
    MigrateCooldownManager(profile.CooldownManager)
    MigrateInventoryAndBars(profile)
    profile.migratedObsidianIce = true
end
