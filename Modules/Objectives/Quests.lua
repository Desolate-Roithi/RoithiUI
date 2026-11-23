local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:GetModule("Objectives")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local objState = ns.Objectives or {}
ns.Objectives = objState

local titleFSCache = objState.titleFSCache
local blockBaseTitles = objState.blockBaseTitles or setmetatable({}, { __mode = "k" })
objState.blockBaseTitles = blockBaseTitles
local blockQuestIDs = objState.blockQuestIDs or setmetatable({}, { __mode = "k" })
objState.blockQuestIDs = blockQuestIDs

local questZoneCache = objState.questZoneCache or {}
objState.questZoneCache = questZoneCache
local questTitleCache = {}

local IsSecret = ns.Utils.IsSecret
objState.IsSecret = IsSecret

local function WipeTable(tbl)
    if _G.wipe then
        _G.wipe(tbl)
    else
        for k in pairs(tbl) do
            tbl[k] = nil
        end
    end
    return tbl
end

local function SafeTrim(str)
    if not str or IsSecret(str) or type(str) ~= "string" then return "" end
    return (str:match("^%s*(.-)%s*$") or str)
end

local function UpdateQuestLogData()
    WipeTable(questZoneCache)
    WipeTable(questTitleCache)
    local numEntries = (_G.C_QuestLog and _G.C_QuestLog.GetNumQuestLogEntries and _G.C_QuestLog.GetNumQuestLogEntries())
        or (_G.GetNumQuestLogEntries and _G.GetNumQuestLogEntries())
        or 0

    local currentHeader = ""
    for i = 1, numEntries do
        if _G.C_QuestLog and _G.C_QuestLog.GetInfo then
            local info = _G.C_QuestLog.GetInfo(i)
            if info then
                if info.isHeader then
                    currentHeader = info.title or ""
                elseif info.questID and info.questID > 0 then
                    questZoneCache[info.questID] = currentHeader
                    if info.title and info.title ~= "" then
                        questTitleCache[info.questID] = info.title
                    end
                end
            end
        elseif _G.GetQuestLogTitle then
            local title, _, _, isHeader, _, _, _, questID = _G.GetQuestLogTitle(i)
            if isHeader then
                currentHeader = title or ""
            elseif questID and questID > 0 then
                questZoneCache[questID] = currentHeader
                if title and title ~= "" then
                    questTitleCache[questID] = title
                end
            end
        end
    end
end

local function GetQuestZone(questID)
    if not questID then return "" end
    if _G.C_QuestLog and _G.C_QuestLog.GetHeaderIndexForQuest then
        local headerIndex = _G.C_QuestLog.GetHeaderIndexForQuest(questID)
        if headerIndex then
            local info = _G.C_QuestLog.GetInfo and _G.C_QuestLog.GetInfo(headerIndex)
            if info and info.title and info.title ~= "" then
                return info.title
            end
        end
    end
    if questZoneCache[questID] and questZoneCache[questID] ~= "" then
        return questZoneCache[questID]
    end
    return ""
end

local cachedSubzoneNames = {}
local cachedZoneNames = {}
local cachedZoneKeySub = nil
local cachedZoneKeyReal = nil
local cachedZoneKeyZone = nil
local cachedZoneKeyMapID = nil
local cachedSubzoneMapID = nil
local cachedZoneMapID = nil

local function GetMapTypeZone()
    return (_G.Enum and _G.Enum.UIMapType and _G.Enum.UIMapType.Zone) or 3
end

local function AddLowerName(tbl, name)
    if name and not IsSecret(name) and type(name) == "string" and name ~= "" then
        local trimmed = string.lower(SafeTrim(name))
        if trimmed ~= "" then
            tbl[trimmed] = true
        end
    end
end

local function ResolveZoneHierarchyMaps(currentMapID)
    if not currentMapID or not (_G.C_Map and _G.C_Map.GetMapInfo) then
        return nil, nil
    end
    local mapInfo = _G.C_Map.GetMapInfo(currentMapID)
    if not mapInfo then
        return nil, nil
    end

    local zoneType = GetMapTypeZone()
    if mapInfo.mapType ~= nil then
        if mapInfo.mapType > zoneType then
            -- Dungeon/Micro subzone map: record subzone and walk up to enclosing Zone (never Continent/World)
            AddLowerName(cachedSubzoneNames, mapInfo.name)
            local zoneID = nil
            local cursor = mapInfo.parentMapID
            for _ = 1, 4 do
                if not cursor or cursor <= 0 then break end
                local pInfo = _G.C_Map.GetMapInfo(cursor)
                if not pInfo then break end
                if pInfo.mapType == zoneType then
                    zoneID = cursor
                    AddLowerName(cachedZoneNames, pInfo.name)
                    break
                elseif pInfo.mapType and pInfo.mapType < zoneType then
                    break
                end
                cursor = pInfo.parentMapID
            end
            return currentMapID, zoneID
        elseif mapInfo.mapType == zoneType then
            -- Outdoor Zone map: currentMapID is the Zone itself, never a Subzone, and parent is Continent
            AddLowerName(cachedZoneNames, mapInfo.name)
            return nil, currentMapID
        else
            -- Continent / World / Cosmic map: never treat as Zone or Subzone
            return nil, nil
        end
    end

    -- Fallback when mapType is absent: only treat parentMapID as Zone if parent has no Continent/World grandparent
    if mapInfo.parentMapID and mapInfo.parentMapID > 0 then
        local parentInfo = _G.C_Map.GetMapInfo(mapInfo.parentMapID)
        if parentInfo and (not parentInfo.mapType or parentInfo.mapType >= zoneType)
            and (not parentInfo.parentMapID or parentInfo.parentMapID <= 0) then
            AddLowerName(cachedSubzoneNames, mapInfo.name)
            AddLowerName(cachedZoneNames, parentInfo.name)
            return currentMapID, mapInfo.parentMapID
        end
    end
    AddLowerName(cachedZoneNames, mapInfo.name)
    return nil, currentMapID
end

local function GetCurrentZoneHierarchy()
    local subZone = (_G.GetSubZoneText and _G.GetSubZoneText()) or ""
    local realZone = (_G.GetRealZoneText and _G.GetRealZoneText()) or ""
    local zone = (_G.GetZoneText and _G.GetZoneText()) or ""
    local currentMapID = _G.C_Map and _G.C_Map.GetBestMapForUnit and _G.C_Map.GetBestMapForUnit("player")

    if subZone == cachedZoneKeySub and realZone == cachedZoneKeyReal and zone == cachedZoneKeyZone and currentMapID == cachedZoneKeyMapID then
        return cachedSubzoneNames, cachedZoneNames, cachedSubzoneMapID, cachedZoneMapID
    end

    cachedZoneKeySub = subZone
    cachedZoneKeyReal = realZone
    cachedZoneKeyZone = zone
    cachedZoneKeyMapID = currentMapID
    cachedSubzoneMapID = nil
    cachedZoneMapID = nil
    WipeTable(cachedSubzoneNames)
    WipeTable(cachedZoneNames)

    AddLowerName(cachedSubzoneNames, subZone)
    AddLowerName(cachedZoneNames, realZone)
    AddLowerName(cachedZoneNames, zone)

    cachedSubzoneMapID, cachedZoneMapID = ResolveZoneHierarchyMaps(currentMapID)

    return cachedSubzoneNames, cachedZoneNames, cachedSubzoneMapID, cachedZoneMapID
end

local function GetQuestMapID(questID)
    if not questID then return nil end
    if _G.GetQuestUiMapID then
        local uMap = _G.GetQuestUiMapID(questID)
        if uMap and uMap > 0 then return uMap end
    end
    if _G.C_TaskQuest and _G.C_TaskQuest.GetQuestZoneID then
        local qMap = _G.C_TaskQuest.GetQuestZoneID(questID)
        if qMap and qMap > 0 then return qMap end
    end
    if _G.C_QuestLog and _G.C_QuestLog.GetQuestTagInfo then
        local tag = _G.C_QuestLog.GetQuestTagInfo(questID)
        if tag and tag.mapID and tag.mapID > 0 then return tag.mapID end
    end
    return nil
end

local function IsQuestEntryComplete(questID, questObj)
    if questObj and questObj.IsComplete and type(questObj.IsComplete) == "function" then
        local comp = questObj:IsComplete()
        if comp ~= nil then return (comp == true or comp == 1) end
    end
    if ObjectivesMod and ObjectivesMod.IsQuestComplete then
        return ObjectivesMod:IsQuestComplete(questID)
    end
    return false
end

local function GetQuestSortTitle(questID, questObj)
    if questObj and questObj.title and questObj.title ~= "" then
        return questObj.title
    end
    if _G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID then
        local t = _G.C_QuestLog.GetTitleForQuestID(questID)
        if t and t ~= "" then return t end
    end
    if questTitleCache[questID] and questTitleCache[questID] ~= "" then
        return questTitleCache[questID]
    end
    return ""
end

local function GetQuestSortTier(questID, questZone, questObj, subzoneNames, zoneNames, subzoneMapID, zoneMapID)
    local isComplete = IsQuestEntryComplete(questID, questObj)
    local qMap = GetQuestMapID(questID)
    local cleanZone = questZone and string.lower(SafeTrim(questZone)) or ""

    local inCurrentZone = (zoneMapID and qMap == zoneMapID)
        or (subzoneMapID and qMap == subzoneMapID)
        or (cleanZone ~= "" and zoneNames and zoneNames[cleanZone])
        or (cleanZone ~= "" and subzoneNames and subzoneNames[cleanZone])
    if inCurrentZone then
        return isComplete and 3 or 1
    end

    return isComplete and 4 or 2
end

local function GetQuestLevel(questID)
    if not questID then return 0 end
    if _G.C_QuestLog and _G.C_QuestLog.GetQuestDifficultyLevel then
        local lvl = _G.C_QuestLog.GetQuestDifficultyLevel(questID)
        if lvl and lvl > 0 then return lvl end
    end
    if _G.C_QuestLog and _G.C_QuestLog.GetQuestLevel then
        local lvl = _G.C_QuestLog.GetQuestLevel(questID)
        if lvl and lvl > 0 then return lvl end
    end
    return 0
end

local sortMetaPool = {}
local sortMetaByItem = setmetatable({}, { __mode = "k" })

local function CompareQuestInfosByZone(a, b)
    local mA = sortMetaByItem[a]
    local mB = sortMetaByItem[b]
    if not mA or not mB then
        return (a.index or 0) < (b.index or 0)
    end

    if mA.tier ~= mB.tier then
        return mA.tier < mB.tier
    end

    if mA.level ~= mB.level then
        if mA.level == 0 then return false end
        if mB.level == 0 then return true end
        return mA.level < mB.level
    end

    if (mA.tier == 2 or mA.tier == 4) and mA.zoneLower ~= mB.zoneLower then
        if mA.zoneLower == "" then return false end
        if mB.zoneLower == "" then return true end
        return mA.zoneLower < mB.zoneLower
    end

    if mA.titleLower ~= mB.titleLower then
        if mA.titleLower == "" then return false end
        if mB.titleLower == "" then return true end
        return mA.titleLower < mB.titleLower
    end

    if mA.index ~= mB.index then
        return mA.index < mB.index
    end

    local qidA = a.questID or (a.quest and a.quest.questID) or 0
    local qidB = b.questID or (b.quest and b.quest.questID) or 0
    return qidA < qidB
end

local function NeedsQuestZoneCacheRefresh(infos)
    if not next(questZoneCache) then
        return true
    end
    for _, item in ipairs(infos) do
        local qObj = item.quest
        local qID = (type(qObj) == "table" and (qObj.questID or qObj.id))
            or (type(item) == "table" and (item.questID or item.id))
        if qID and questZoneCache[qID] == nil then
            return true
        end
    end
    return false
end

local function SortInfosByCurrentZone(infos)
    if not infos or #infos <= 1 then return infos end

    if NeedsQuestZoneCacheRefresh(infos) then
        UpdateQuestLogData()
    end
    local subzoneNames, zoneNames, subzoneMapID, zoneMapID = GetCurrentZoneHierarchy()

    WipeTable(sortMetaByItem)
    for index, item in ipairs(infos) do
        local qObj = item.quest
        local qID = (type(qObj) == "table" and (qObj.questID or qObj.id))
            or (type(item) == "table" and (item.questID or item.id))
        local zName = GetQuestZone(qID) or ""
        if qID and questZoneCache[qID] == nil then
            questZoneCache[qID] = zName
        end
        local tier = GetQuestSortTier(qID, zName, qObj, subzoneNames, zoneNames, subzoneMapID, zoneMapID)
        local title = GetQuestSortTitle(qID, qObj) or ""
        local level = GetQuestLevel(qID)
        local m = sortMetaPool[index]
        if not m then
            m = {}
            sortMetaPool[index] = m
        end
        m.tier = tier
        m.level = level
        m.zone = zName
        m.zoneLower = ((tier == 2 or tier == 4) and zName ~= "") and string.lower(zName) or ""
        m.title = title
        m.titleLower = (title ~= "") and string.lower(title) or ""
        m.index = item.index or index
        sortMetaByItem[item] = m
    end

    table.sort(infos, CompareQuestInfosByZone)
    WipeTable(sortMetaByItem)

    return infos
end

local function IsQuestInCurrentZone(questID, questZone)
    local subzoneNames, zoneNames, subzoneMapID, zoneMapID = GetCurrentZoneHierarchy()
    local tier = GetQuestSortTier(questID, questZone, nil, subzoneNames, zoneNames, subzoneMapID, zoneMapID)
    return tier == 1 or tier == 3
end

ObjectivesMod.GetQuestSortTier = GetQuestSortTier
ObjectivesMod.GetQuestZone = GetQuestZone
ObjectivesMod.IsQuestInCurrentZone = IsQuestInCurrentZone
ObjectivesMod.SortInfosByCurrentZone = SortInfosByCurrentZone
ObjectivesMod.UpdateQuestLogData = UpdateQuestLogData
objState.SortInfosByCurrentZone = SortInfosByCurrentZone
objState.UpdateQuestLogData = UpdateQuestLogData
objState.GetQuestZone = GetQuestZone
objState.GetQuestLevel = GetQuestLevel

local seenLinesScratch = {}
local function ForEachBlockLine(selfOrBlock, blockOrFunc, maybeFunc)
    local block = (type(selfOrBlock) == "table" and type(blockOrFunc) == "table" and blockOrFunc) or selfOrBlock
    local func = maybeFunc or (type(blockOrFunc) == "function" and blockOrFunc)
    if not block or not func then return end
    for k in pairs(seenLinesScratch) do seenLinesScratch[k] = nil end
    if block.usedLines then
        for _, line in pairs(block.usedLines) do
            if line and not seenLinesScratch[line] then
                seenLinesScratch[line] = true
                func(line)
            end
        end
    end
    if block.lines then
        for _, line in pairs(block.lines) do
            if line and not seenLinesScratch[line] then
                seenLinesScratch[line] = true
                func(line)
            end
        end
    end
end
objState.ForEachBlockLine = ForEachBlockLine
ObjectivesMod.ForEachBlockLine = ForEachBlockLine

local function GetBlockTitleFS(selfOrBlock, block)
    local b = (type(selfOrBlock) == "table" and type(block) == "table" and block) or selfOrBlock
    if not b or type(b) ~= "table" then return nil end
    if titleFSCache[b] then return titleFSCache[b] end
    local fs = b.HeaderText or b.Title or b.Text or b.label
    if not fs and b.GetRegions then
        local regCount = select("#", b:GetRegions())
        for i = 1, regCount do
            local r = select(i, b:GetRegions())
            if r and ((r.GetObjectType and r:GetObjectType() == "FontString") or (r.IsObjectType and r:IsObjectType("FontString"))) then
                fs = r
                break
            end
        end
    end
    if fs then
        titleFSCache[b] = fs
    end
    return fs
end
ObjectivesMod.GetBlockTitleFS = GetBlockTitleFS

function ObjectivesMod:GetBlockQuestID(block)
    if not block then return nil end
    if type(block) == "number" then return block end
    if type(block) ~= "table" then return tonumber(block) end
    local qid = block.id or block.questID or (block.quest and (block.quest.questID or block.quest.id))
    if not qid and block.GetQuestID then
        qid = block:GetQuestID()
    end
    return tonumber(qid)
end

function ObjectivesMod:IsQuestPinned(block)
    local qid = self:GetBlockQuestID(block)
    if not qid or not self.db or not self.db.pinnedQuests then return false end
    return self.db.pinnedQuests[qid] == true
end

function ObjectivesMod:TogglePinQuest(block)
    local qid = self:GetBlockQuestID(block)
    if not qid or not self.db then return false end
    if not self.db.pinnedQuests then
        self.db.pinnedQuests = {}
    end
    local newState = not self.db.pinnedQuests[qid]
    if newState then
        self.db.pinnedQuests[qid] = true
    else
        self.db.pinnedQuests[qid] = nil
    end

    if self.RenderCustomQuestTracker then
        self:RenderCustomQuestTracker()
    end
end

function ObjectivesMod:ToggleSuperTrackQuest(block)
    local qid = self:GetBlockQuestID(block)
    if not qid then return end
    if _G.C_SuperTrack and _G.C_SuperTrack.GetSuperTrackedQuestID and _G.C_SuperTrack.SetSuperTrackedQuestID then
        local current = _G.C_SuperTrack.GetSuperTrackedQuestID()
        local targetID = (current == qid) and 0 or qid
        if _G.InCombatLockdown and _G.InCombatLockdown() then
            self.pendingSuperTrackQuestID = targetID
            return
        end
        _G.C_SuperTrack.SetSuperTrackedQuestID(targetID)
        if self.RenderCustomQuestTracker then
            self:RenderCustomQuestTracker()
        end
    end
end

function ObjectivesMod:IsQuestComplete(questID, block)
    local qid = questID or self:GetBlockQuestID(block)
    if not qid then return false end
    if block then
        if block.poiIsComplete then return true end
        if block.quest and block.quest.IsComplete and block.quest:IsComplete() then return true end
    end
    if _G.C_QuestLog then
        if _G.C_QuestLog.IsComplete and _G.C_QuestLog.IsComplete(qid) then
            return true
        end
        if _G.C_QuestLog.ReadyForTurnIn and _G.C_QuestLog.ReadyForTurnIn(qid) then
            return true
        end
        if _G.C_QuestLog.GetLogIndexForQuestID and _G.C_QuestLog.GetInfo then
            local idx = _G.C_QuestLog.GetLogIndexForQuestID(qid)
            if idx then
                local info = _G.C_QuestLog.GetInfo(idx)
                if info and (info.isComplete == true or info.isComplete == 1) then
                    return true
                end
            end
        end
    end
    if _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
        for i = 1, _G.GetNumQuestLogEntries() do
            local _, _, _, isHeader, _, isComplete, _, id = _G.GetQuestLogTitle(i)
            if not isHeader and id == qid then
                if isComplete == 1 or isComplete == true then
                    return true
                end
            end
        end
    end
    return false
end

local function IsForeverQuest(questID)
    if ns.IsRetail or (_G.WOW_PROJECT_ID and _G.WOW_PROJECT_MAINLINE and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MAINLINE) then
        return false
    end
    if not questID or type(questID) ~= "number" then return false end
    if _G.GetQuestExpansion then
        local exp = _G.GetQuestExpansion(questID)
        if exp and exp > 0 then
            return true
        end
    end
    return questID > 9550
end

local function GetCleanQuestTitle(block, questID, curText)
    if _G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID then
        local t = _G.C_QuestLog.GetTitleForQuestID(questID)
        if t and not IsSecret(t) and type(t) == "string" and t ~= "" then
            if block then
                blockBaseTitles[block] = t
                blockQuestIDs[block] = questID
            end
            return t
        end
    end
    if block and blockBaseTitles[block] and blockQuestIDs[block] == questID then
        return blockBaseTitles[block]
    end
    if not curText or IsSecret(curText) or type(curText) ~= "string" then
        return ""
    end
    local clean = curText
    local changed = true
    while changed do
        local before = clean
        clean = clean:gsub("^%s*|T[^|]+|t%s*", "")
        clean = clean:gsub("^%s*|A[^|]+|a%s*", "")
        clean = clean:gsub("^%s*|c%x%x%x%x%x%x%x%x%[[^%]]+%]%|r%s*", "")
        clean = clean:gsub("^%s*%[[^%]]+%]%s*", "")
        clean = clean:gsub("^%s*|c%x%x%x%x%x%x%x%x\226\136\158%|r%s*", "")
        clean = clean:gsub("^%s*\226\136\158%s*", "")
        clean = clean:gsub("^%s*|c%x%x%x%x%x%x%x%x%*%|r%s*", "")
        clean = clean:gsub("^%s*%*%s*", "")
        changed = (clean ~= before)
    end
    clean = clean:gsub("%s*|T[^|]+|t%s*$", "")
    clean = clean:gsub("%s*|A[^|]+|a%s*$", "")
    clean = clean:gsub("%s*|c%x%x%x%x%x%x%x%x%[✓%]%|r%s*$", "")
    clean = clean:gsub("%s*%[✓%]%s*$", "")
    if block then
        blockBaseTitles[block] = clean
        blockQuestIDs[block] = questID
    end
    return clean
end

local function ResolveQuestDifficultyColor(questID, lvl)
    if _G.C_QuestLog and _G.C_QuestLog.IsQuestDisabledForSession and _G.C_QuestLog.IsQuestDisabledForSession(questID) then
        local disabled = _G.QuestDifficultyColors and _G.QuestDifficultyColors["disabled"]
        if type(disabled) == "table" and disabled.r and not IsSecret(disabled.r) then
            return disabled
        end
    end
    if _G.C_PlayerInfo and _G.C_PlayerInfo.GetContentDifficultyQuestForPlayer and _G.GetDifficultyColor then
        local difficulty = _G.C_PlayerInfo.GetContentDifficultyQuestForPlayer(questID)
        if difficulty ~= nil and not IsSecret(difficulty) then
            local diff = _G.GetDifficultyColor(difficulty)
            if type(diff) == "table" and diff.r and not IsSecret(diff.r) then
                return diff
            end
        end
    end
    if lvl and lvl > 0 and _G.GetQuestDifficultyColor then
        local diff = _G.GetQuestDifficultyColor(lvl, nil, questID)
        if type(diff) == "table" and diff.r and not IsSecret(diff.r) then
            return diff
        end
    end
    return nil
end
objState.IsForeverQuest = IsForeverQuest
objState.GetCleanQuestTitle = GetCleanQuestTitle
objState.ResolveQuestDifficultyColor = ResolveQuestDifficultyColor

function ObjectivesMod:ShowQuestTooltip(block)
    if not block or not _G.GameTooltip then return end
    local qid = self:GetBlockQuestID(block)
    if not qid or type(qid) ~= "number" then return end

    local tooltip = _G.GameTooltip
    tooltip:SetOwner(block, "ANCHOR_NONE")
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPRIGHT", block, "TOPLEFT", -8, 0)

    local title = (block.HeaderText and block.HeaderText.GetText and block.HeaderText:GetText())
    if not title or IsSecret(title) or type(title) ~= "string" or title == "" then
        if _G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID then
            local t = _G.C_QuestLog.GetTitleForQuestID(qid)
            if t and not IsSecret(t) and type(t) == "string" and t ~= "" then
                title = t
            end
        end
    end
    local cleanTitle = L["Quest"] or "Quest"
    if title and not IsSecret(title) and type(title) == "string" and title ~= "" then
        cleanTitle = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    end

    tooltip:AddLine(cleanTitle, 1, 0.85, 0.35, true)

    local zone = GetQuestZone(qid)
    if zone and not IsSecret(zone) and type(zone) == "string" and zone ~= "" then
        tooltip:AddLine(zone, 0.6, 0.6, 0.6)
    end

    if _G.C_QuestLog and _G.C_QuestLog.GetQuestObjectives then
        local ok, objs = ns.Utils.SafeCall(_G.C_QuestLog.GetQuestObjectives, qid)
        if ok and objs and #objs > 0 then
            tooltip:AddLine(" ")
            for _, obj in ipairs(objs) do
                if obj.text and not IsSecret(obj.text) and type(obj.text) == "string" and obj.text ~= "" then
                    local r, g, b = 0.85, 0.85, 0.85
                    local prefix = " • "
                    if obj.finished then
                        r, g, b = 0.35, 1.0, 0.45
                        prefix = " |TInterface\\RaidFrame\\ReadyCheck-Ready:11:11:0:0|t "
                    end
                    tooltip:AddLine(prefix .. obj.text, r, g, b, true)
                end
            end
        end
    end

    if _G.IsInGroup and _G.IsInGroup() and tooltip.SetQuestPartyProgress then
        ns.Utils.SafeCall(tooltip.SetQuestPartyProgress, tooltip, qid)
    end

    tooltip:AddLine(" ")
    local trackHint = L["|cff9e9e9eAlt+Click:|r |cffffffffTrack|r"] or "|cff9e9e9eAlt+Click:|r |cffffffffTrack|r"
    local pinHint = L["|cff9e9e9eCtrl+Click:|r |cffffffffPin|r"] or "|cff9e9e9eCtrl+Click:|r |cffffffffPin|r"
    tooltip:AddDoubleLine(trackHint, pinHint, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)

    tooltip:Show()
end

function ObjectivesMod:HideQuestTooltip(block)
    if not _G.GameTooltip then return end
    if _G.GameTooltip:GetOwner() == block then
        _G.GameTooltip:Hide()
    end
end

