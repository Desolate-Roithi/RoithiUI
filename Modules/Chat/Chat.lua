local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ChatMod = RoithiUI:NewModule("Chat", "AceEvent-3.0", "AceHook-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local LibRoithi = LibStub("LibRoithi-1.0")
local LSM = LibStub("LibSharedMedia-3.0", true)
local LEM = LibStub("LibEditMode-Roithi", true) or LibStub("LibEditMode-1.0", true)

ChatMod.displayName = L["Chat"] or "Chat"
ChatMod.description = L["Modern minimalist chat reskin with restylable background, edit box, and tabs."] or "Modern minimalist chat reskin with restylable background, edit box, and tabs."
ChatMod.order = 86
ChatMod.dbKey = "Chat"
ChatMod.defaultSettings = ns.ChatDefaults or (ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Chat)

local hiddenParent = nil
local skinnedFrames = setmetatable({}, { __mode = "k" })
local skinnedTabs = setmetatable({}, { __mode = "k" })
local skinnedEditBoxes = setmetatable({}, { __mode = "k" })
local tabTextures = setmetatable({}, { __mode = "k" })
local editBoxBackdrops = setmetatable({}, { __mode = "k" })
local editBoxShowHooked = setmetatable({}, { __mode = "k" })
local editBoxFocusHooked = setmetatable({}, { __mode = "k" })
local editBoxSetFocusHooked = setmetatable({}, { __mode = "k" })
local editBoxDeactivateHooked = setmetatable({}, { __mode = "k" })
local tabHoverHooked = setmetatable({}, { __mode = "k" })
local wheelHookedFrames = setmetatable({}, { __mode = "k" })
local frameBaseY = setmetatable({}, { __mode = "k" })
local frameBaseHeight = setmetatable({}, { __mode = "k" })
local frameBasePoint = setmetatable({}, { __mode = "k" })
local editModeSelectionHooked = setmetatable({}, { __mode = "k" })
local editModeRegistered = setmetatable({}, { __mode = "k" })
local editModePositionHooked = setmetatable({}, { __mode = "k" })
local editModeSysChangeHooked = setmetatable({}, { __mode = "k" })
local editModeManagerHooked = setmetatable({}, { __mode = "k" })
local editModeResetHooked = setmetatable({}, { __mode = "k" })
local clampHookedFrames = setmetatable({}, { __mode = "k" })
local sizeHookedFrames = setmetatable({}, { __mode = "k" })
local addMessageHooked = setmetatable({}, { __mode = "k" })
local blizzFrameState = setmetatable({}, { __mode = "k" })
local function GetChatFrameState(f)
    local st = blizzFrameState[f]
    if not st then
        st = {}
        blizzFrameState[f] = st
    end
    return st
end

function ChatMod:GetButtonState(btn)
    return btn and blizzFrameState[btn] or nil
end
local isDisplacing = false
local isApplyingChatPosition = false
local isUpdatingButtonsDock = false

local function IsUserEditingChat(chatMod)
    if isApplyingChatPosition or isDisplacing then return false end
    local em = _G.EditModeManagerFrame
    if em then
        if em.layoutApplyInProgress then return false end
        local isShown = em.IsShown and em:IsShown()
        local isActive = (em.IsEditModeActive and em:IsEditModeActive()) or (em.editModeActive == true)
        if not isShown and not isActive then
            return false
        end
        return true
    end
    return chatMod and chatMod.isEditModeActive == true
end

function ChatMod:GetFontPath()
    local f = (self.db and self.db.font)
        or (RoithiUI and RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General and RoithiUI.db.profile.General.font)
        or "Expressway"
    if LSM and LSM:Fetch("font", f, true) then
        return LSM:Fetch("font", f)
    end
    if LSM and LSM:Fetch("font", "Expressway", true) then
        return LSM:Fetch("font", "Expressway")
    end
    return f
end

local function NormalizeFontFlags(outline)
    if ns.Utils and ns.Utils.NormalizeFontFlags then
        return ns.Utils.NormalizeFontFlags(outline)
    end
    if not outline or outline == "NONE" or outline == "None" or outline == "none" or outline == "" then
        return ""
    end
    return outline
end

local function GetHiddenParent()
    if not hiddenParent then
        hiddenParent = CreateFrame("Frame")
        hiddenParent:Hide()
    end
    return hiddenParent
end

local CHAT_FRAME_TEXTURES = {
    "Background",
    "TopLeftTexture",
    "BottomLeftTexture",
    "TopRightTexture",
    "BottomRightTexture",
    "LeftTexture",
    "RightTexture",
    "BottomTexture",
    "TopTexture",
    "MiddleTexture",
    "ButtonFrameBackground",
    "ButtonFrameTopLeftTexture",
    "ButtonFrameBottomLeftTexture",
    "ButtonFrameTopRightTexture",
    "ButtonFrameBottomRightTexture",
    "ButtonFrameLeftTexture",
    "ButtonFrameRightTexture",
    "ButtonFrameBottomTexture",
    "ButtonFrameTopTexture",
}

-- Channel abbreviation filter
local CHAT_FILTER_EVENTS = {
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_COMMUNITIES_CHANNEL",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM",
}
ChatMod.CHAT_FILTER_EVENTS = CHAT_FILTER_EVENTS


local RACE_ATLAS_OVERRIDES = {
    scourge = "undead",
    highmountaintauren = "highmountain",
    lightforgeddraenei = "lightforged",
    magharorc = "maghar",
    zandalaritroll = "zandalari",
    darkirondwarf = "darkiron",
    kul_tiran = "kultiran",
    earthendwarf = "earthen",
}

local GROUP_CHANNELS = {
    { format = "CHAT_PARTY_LEADER_GET", default = "Party Leader", short = "PL", token = "PARTY", aliases = { "Gruppenanführer", "Party Leader" } },
    { format = "CHAT_PARTY_GET", default = "Party", short = "P", token = "PARTY", aliases = { "Gruppe", "Party" } },
    { format = "CHAT_RAID_LEADER_GET", default = "Raid Leader", short = "RL", token = "RAID", aliases = { "Schlachtzugleiter", "Raid Leader" } },
    { format = "CHAT_RAID_WARNING_GET", default = "Raid Warning", short = "RW", token = "RAID_WARNING", aliases = { "Schlachtzugswarnung", "Raid Warning" } },
    { format = "CHAT_RAID_GET", default = "Raid", short = "R", token = "RAID", aliases = { "Schlachtzug", "Raid" } },
    { format = "CHAT_INSTANCE_CHAT_LEADER_GET", default = "Instance Leader", short = "IL", token = "INSTANCE_CHAT", aliases = { "Instanzgruppenanführer", "Instance Leader" } },
    { format = "CHAT_INSTANCE_CHAT_GET", default = "Instance", short = "I", token = "INSTANCE_CHAT", aliases = { "Instanz", "Instance" } },
    { format = "CHAT_GUILD_GET", default = "Guild", short = "G", token = "GUILD", aliases = { "Gilde", "Guild" } },
    { format = "CHAT_OFFICER_GET", default = "Officer", short = "O", token = "OFFICER", aliases = { "Offizier", "Officer" } },
}

local atlasCache = {}
local function HasAtlas(name)
    if not name then return false end
    if atlasCache[name] ~= nil then
        return atlasCache[name]
    end
    local cTexture = _G.C_Texture
    if cTexture and cTexture.GetAtlasInfo then
        local ok, info = ns.Utils.SafeCall(cTexture.GetAtlasInfo, name)
        atlasCache[name] = (ok and type(info) == "table") or false
    else
        atlasCache[name] = true
    end
    return atlasCache[name]
end

local function GetRaceAtlas(race, sex)
    if not race or race == "" then return nil end
    local r = race:lower():gsub("%s+", "")
    r = RACE_ATLAS_OVERRIDES[r] or r
    local s = (sex == 3) and "female" or "male"

    local atlas = "raceicon128-" .. r .. "-" .. s
    if HasAtlas(atlas) then return atlas end

    atlas = "raceicon-" .. r .. "-" .. s
    if HasAtlas(atlas) then return atlas end

    atlas = "raceicon128-" .. r
    if HasAtlas(atlas) then return atlas end

    atlas = "raceicon-" .. r
    if HasAtlas(atlas) then return atlas end

    return nil
end

local function GetClassAtlas(class)
    if not class or class == "" then return nil end
    local c = class:lower():gsub("%s+", "")
    local atlas = "classicon-" .. c
    if HasAtlas(atlas) then return atlas end
    return nil
end

local speakers = {}
local speakerCount = 0
local MAX_SPEAKERS = 2000
local playerNameToGuid = {}

local IsSecret = ns.Utils.IsSecret

local function GetSpeakerInfo(guid)
    if not guid or IsSecret(guid) or type(guid) ~= "string" or guid == "" then return nil end
    if speakers[guid] then return speakers[guid] end
    local getInfo = _G.GetPlayerInfoByGUID
    if not getInfo then return nil end

    local ok, _, class, _, race, sex = ns.Utils.SafeCall(getInfo, guid)
    if not ok or (not class and not race) or IsSecret(class) or IsSecret(race) then return nil end

    speakerCount = speakerCount + 1
    if speakerCount > MAX_SPEAKERS then
        local wipeFunc = _G.wipe
        if wipeFunc then wipeFunc(speakers) else speakers = {} end
        speakerCount = 1
    end

    speakers[guid] = {
        class = class,
        race = race,
        sex = sex,
    }
    return speakers[guid]
end

local function GetFormatBracketText(formatName, defaultText)
    local fmt = _G[formatName]
    if type(fmt) == "string" then
        local text = fmt:match("%[(.-)%]")
        if text and text ~= "" then
            return text
        end
    end
    return defaultText
end

function ChatMod:GetSpeakerIcons(guid)
    if not guid or IsSecret(guid) or type(guid) ~= "string" or guid == "" then return nil end
    local showClass = self.db and self.db.showClassIcons ~= false
    local showRace = self.db and self.db.showRaceIcons ~= false
    if not (showClass or showRace) then return nil end

    local info = GetSpeakerInfo(guid)
    if not info then return nil end

    local size = math.floor(tonumber(self.db and self.db.chatIconSize) or 14)
    local out = ""

    if showRace and info.race then
        local atlas = GetRaceAtlas(info.race, info.sex)
        if atlas then
            out = out .. string.format("|A:%s:%d:%d|a", atlas, size, size)
        end
    end

    if showClass and info.class then
        local atlas = GetClassAtlas(info.class)
        if atlas then
            out = out .. string.format("|A:%s:%d:%d|a", atlas, size, size)
        end
    end

    return (out ~= "") and (out .. " ") or nil
end

local function IsSecretString(str)
    if not str then return false end
    if _G.issecretvalue and _G.issecretvalue(str) then return true end
    if _G.canaccessvalue and not _G.canaccessvalue(str) then return true end
    if type(str) == "userdata" then return true end
    return false
end

local cachedNoticeGlobals = nil
local function GetNoticeGlobals()
    if not cachedNoticeGlobals then
        cachedNoticeGlobals = {
            _G.CHAT_YOU_JOINED_NOTICE,
            _G.CHAT_YOU_JOINED_NOTICE_BN,
            _G.CHAT_YOU_LEFT_NOTICE,
            _G.CHAT_YOU_LEFT_NOTICE_BN,
            _G.CHAT_YOU_CHANGED_NOTICE,
            _G.CHAT_YOU_CHANGED_NOTICE_BN,
            _G.CHAT_SUSPENDED_NOTICE,
        }
    end
    return cachedNoticeGlobals
end

local function IsChannelNoticeMessage(text, eventArgs)
    if not text or type(text) ~= "string" then return false end
    if eventArgs then
        if eventArgs.event == "CHAT_MSG_CHANNEL_NOTICE" or eventArgs.event == "CHAT_MSG_CHANNEL_NOTICE_USER" then
            return true
        end
        if eventArgs[1] == "CHAT_MSG_CHANNEL_NOTICE" or eventArgs[1] == "CHAT_MSG_CHANNEL_NOTICE_USER" then
            return true
        end
    end
    local noticeGlobals = GetNoticeGlobals()
    for _, gStr in ipairs(noticeGlobals) do
        if gStr and gStr ~= "" then
            local prefix = gStr:match("^([^|]+)")
            if prefix and text:find(prefix, 1, true) then
                return true
            end
        end
    end
    if text:find("Joined Channel", 1, true)
        or text:find("Left Channel", 1, true)
        or text:find("Changed Channel", 1, true)
        or text:find("Channel beigetreten", 1, true)
        or text:find("Channel verlassen", 1, true)
        or text:find("Channel gewechselt", 1, true)
        or text:find("Kanal beigetreten", 1, true)
        or text:find("Kanal verlassen", 1, true)
        or text:find("Kanal gewechselt", 1, true) then
        return true
    end
    return false
end

local parsedQuestCache = {}
local parsedQuestCacheCount = 0
local MAX_PARSED_QUESTS = 500

local function CacheParsedQuest(questID, levelTag, cleanTitle)
    if not questID or not cleanTitle then return end
    if not parsedQuestCache[questID] then
        parsedQuestCacheCount = parsedQuestCacheCount + 1
        if parsedQuestCacheCount > MAX_PARSED_QUESTS then
            if _G.wipe then
                _G.wipe(parsedQuestCache)
            else
                parsedQuestCache = {}
            end
            parsedQuestCacheCount = 1
        end
    end
    parsedQuestCache[questID] = { title = cleanTitle, level = levelTag }
end

local function IsValidQuestieLevelTag(levelTag)
    if type(levelTag) ~= "string" or levelTag == "" or #levelTag > 6 then return false end
    return levelTag:match("^%d+[%+%a]*$") ~= nil or levelTag:match("^%?+$") ~= nil
end

local function BuildQuestHyperlink(levelTag, title, questIDStr)
    if not IsValidQuestieLevelTag(levelTag) then return nil end
    local questID = tonumber(questIDStr)
    local cleanTitle = type(title) == "string" and title:match("^%s*(.-)%s*$") or nil
    if not questID or questID <= 0 or not cleanTitle or cleanTitle == "" then
        return nil
    end

    CacheParsedQuest(questID, levelTag, cleanTitle)

    if type(_G.GetQuestLink) == "function" then
        local ok, nativeLink = ns.Utils.SafeCall(_G.GetQuestLink, questID)
        if ok and type(nativeLink) == "string" and nativeLink:find("|Hquest:", 1, true) then
            return nativeLink
        end
    end

    local questLog = _G.C_QuestLog
    if questLog and type(questLog.RequestLoadQuestByID) == "function" then
        ns.Utils.SafeCall(questLog.RequestLoadQuestByID, questID)
    end

    local levelNum = tonumber(levelTag:match("^(%d+)")) or 0
    local colorHex = "|cffffff00"
    if levelNum > 0 and type(_G.GetQuestDifficultyColor) == "function" then
        local okCol, col = ns.Utils.SafeCall(_G.GetQuestDifficultyColor, levelNum)
        if okCol and type(col) == "table" and type(col.r) == "number" and type(col.g) == "number" and type(col.b) == "number" then
            colorHex = string.format("|cff%02x%02x%02x",
                math.floor(math.max(0, math.min(1, col.r)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, col.g)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, col.b)) * 255 + 0.5))
        end
    end

    local displayText = string.format("[%s] %s", levelTag, cleanTitle)
    return string.format("%s|Hquest:%d:%d|h[%s]|h|r", colorHex, questID, levelNum, displayText)
end

local function TransformQuestieSegment(segment)
    local out = segment:gsub("%[%[([^%]|]+)%]%s+([^%|%[%]]+)%s+%((%d+)%)%]", BuildQuestHyperlink)
    if out:find("%[%(") then
        out = out:gsub("%[%(([^%)|]+)%)%s+([^%|%[%]]+)%s+%((%d+)%)%]", BuildQuestHyperlink)
    end
    return out
end

function ChatMod:ParseQuestieLinks(text)
    if not text or IsSecretString(text) or type(text) ~= "string" then return text end
    if not text:find("[", 1, true) or not text:find("(", 1, true) then return text end
    if not (text:find("[[", 1, true) or text:find("[(", 1, true)) then return text end

    if not text:find("|H", 1, true) then
        return TransformQuestieSegment(text)
    end

    local parts = {}
    local pos = 1
    local len = #text
    while pos <= len do
        local hStart = text:find("|H", pos, true)
        if not hStart then
            parts[#parts + 1] = TransformQuestieSegment(text:sub(pos))
            break
        end
        if hStart > pos then
            parts[#parts + 1] = TransformQuestieSegment(text:sub(pos, hStart - 1))
        end
        local _, hFirstEnd = text:find("|h", hStart + 2, true)
        local hSecondEnd = nil
        if hFirstEnd then
            local _, endPos = text:find("|h", hFirstEnd + 1, true)
            hSecondEnd = endPos
        end
        if not hSecondEnd then
            parts[#parts + 1] = text:sub(hStart)
            break
        end
        parts[#parts + 1] = text:sub(hStart, hSecondEnd)
        pos = hSecondEnd + 1
    end
    return table.concat(parts)
end

function ChatMod:FormatChatMessageText(text, eventArgs)
    if not text or IsSecretString(text) or type(text) ~= "string" or text == "" then return text end
    local out = text

    -- 1. Channel Resolution & Shortening
    local isNotice = IsChannelNoticeMessage(out, eventArgs)
    if isNotice then
        -- Exclude channel notices from number shortening; resolve full channel name
        out = out:gsub("(|Hchannel:[^|]*(%d+)|h)%[(.-)%](|h)", function(linkOpen, chanNumStr, innerText, linkClose)
            local chanNum = tonumber(chanNumStr)
            local chanName = innerText
            if chanNum and _G.GetChannelName then
                local _, resolvedName = _G.GetChannelName(chanNum)
                if resolvedName and resolvedName ~= "" then
                    chanName = resolvedName
                end
            end
            local cleanName = chanName:match("^%d+%.%s*(.+)$") or chanName
            local formattedLabel = chanNumStr .. ". " .. cleanName
            return linkOpen .. "[" .. formattedLabel .. "]" .. linkClose
        end)
    elseif self.db and self.db.shortenChannels ~= false then
        -- 1. Shorten group and community channels first to [G], [O], [P], [R], [I], etc.
        for _, grp in ipairs(GROUP_CHANNELS) do
            local tagsToMatch = {}
            local label = GetFormatBracketText(grp.format, grp.default)
            if label and label ~= "" then table.insert(tagsToMatch, label) end
            if grp.default and grp.default ~= label then table.insert(tagsToMatch, grp.default) end
            if grp.aliases then
                for _, alias in ipairs(grp.aliases) do
                    table.insert(tagsToMatch, alias)
                end
            end

            for _, tag in ipairs(tagsToMatch) do
                local escaped = tag:gsub("(%W)", "%%%1")
                if grp.token then
                    out = out:gsub("(|Hchannel:" .. grp.token .. "|h)%[" .. escaped .. "%](|h)", "%1[" .. grp.short .. "]%2")
                end
                out = out:gsub("(|Hchannel:[^|]+|h)%[" .. escaped .. "%](|h)", "%1[" .. grp.short .. "]%2")
                out = out:gsub("^%[" .. escaped .. "%]", "[" .. grp.short .. "]")
                out = out:gsub("(%s+)%[" .. escaped .. "%]", "%1[" .. grp.short .. "]")
            end
        end

        -- 2. Shorten numbered default channels (e.g. [1. General] -> [1], [2. Trade] -> [2])
        -- Explicitly match ONLY standard numbered channels (channel:%d+ or channel:channel:%d+),
        -- NEVER community streams (community:%d+:%d+) which have already been handled or are custom!
        out = out:gsub("(|Hchannel:channel:(%d+)|h)%[(.-)%](|h)", "%1[%2]%4")
        out = out:gsub("(|Hchannel:(%d+)|h)%[(.-)%](|h)", "%1[%2]%4")
        out = out:gsub("^%[(%d+)%.%s*[^%]]-%]", "[%1]")
        out = out:gsub("(%s+)%[(%d+)%.%s*[^%]]-%]", "%1[%2]")
    end

    -- 2. Race and Class Icons
    local showClass = self.db and self.db.showClassIcons ~= false
    local showRace = self.db and self.db.showRaceIcons ~= false
    if showClass or showRace then
        local guid = nil
        if type(eventArgs) == "table" then
            guid = rawget(eventArgs, 12)
        end

        local playerAt = out:find("|Hplayer:", 1, true)
        if playerAt then
            if not guid then
                local senderName = out:match("|Hplayer:([^:|]+)")
                if senderName and playerNameToGuid[senderName] then
                    guid = playerNameToGuid[senderName]
                end
            end

            if guid then
                local lead = out:sub(1, playerAt - 1)
                if not (lead:find("|A:raceicon", 1, true) or lead:find("|A:classicon%-", 1, true)) then
                    local icons = self:GetSpeakerIcons(guid)
                    if icons and icons ~= "" then
                        out = out:sub(1, playerAt - 1) .. icons .. out:sub(playerAt)
                    end
                end
            end
        end
    end

    -- 3. Unlinked Questie quest text -> clickable native quest link
    if not self.db or self.db.linkQuestieQuests ~= false then
        out = self:ParseQuestieLinks(out)
    end

    return out
end

function ChatMod:FormatChatMessage(frame, text, eventArgs)
    if not self.db or self.db.enabled == false then return end
    if not text or IsSecretString(text) or type(text) ~= "string" or text == "" then return end

    local newText = self:FormatChatMessageText(text, eventArgs)
    if newText and newText ~= text then
        if type(frame.TransformMessages) == "function" then
            ns.Utils.SafeCall(frame.TransformMessages, frame,
                function(msg)
                    if not msg or IsSecretString(msg) then return false end
                    return msg == text
                end,
                function(msg, ...)
                    return newText, ...
                end
            )
        end
    end
end

local function ShortenChannelFilter(frame, event, msg, sender, ...)
    if ns.Utils.IsSecret(msg) or ns.Utils.IsSecret(sender) then
        return false, msg, sender, ...
    end
    -- GUID is at offset 9 of ... (after msg+sender consumed: lang=1, chanStr=2,
    -- target=3, flags=4, unk=5, chanNum=6, chanName=7, lineID=8, guid=9)
    local guid = select(9, ...)
    if sender and guid and type(sender) == "string" and type(guid) == "string" and not ns.Utils.IsSecret(guid) then
        playerNameToGuid[sender] = guid
    end
    if ChatMod.db and ChatMod.db.linkURLs and msg and type(msg) == "string" then
        msg = msg:gsub("((https?://%S+))", "|cff1e90ff|Hurl:%1|h[%1]|h|r")
        msg = msg:gsub("((www%.%S+))", "|cff1e90ff|Hurl:%1|h[%1]|h|r")
    end
    -- CRITICAL: sender must be included in the return or all positional args shift
    -- left by one, landing the GUID in lineID position and crashing IsChatLineCensored.
    return false, msg, sender, ...
end

local activeFallbackQuestLink = nil
local closedFallbackQuestLink = nil
local hookedFallbackTooltips = setmetatable({}, { __mode = "k" })

function ChatMod:HandleQuestItemRefFallback(link, text)
    if not link or IsSecretString(link) or type(link) ~= "string" then return end
    local questIDStr, levelStr = link:match("^quest:(%d+):?(%-?%d*)")
    if not questIDStr then return end
    if _G.IsModifiedClick and _G.IsModifiedClick() then return end
    if self.db and (self.db.enabled == false or self.db.linkQuestieQuests == false) then return end

    local tip = _G.ItemRefTooltip
    if not tip then return end

    if tip.HookScript and not hookedFallbackTooltips[tip] then
        hookedFallbackTooltips[tip] = true
        tip:HookScript("OnHide", function()
            if activeFallbackQuestLink then
                closedFallbackQuestLink = activeFallbackQuestLink
                activeFallbackQuestLink = nil
                if _G.C_Timer and _G.C_Timer.After then
                    _G.C_Timer.After(0, function()
                        closedFallbackQuestLink = nil
                    end)
                end
            end
        end)
    end

    -- Respect toggle-close click when the user clicks the currently-open fallback quest link
    if closedFallbackQuestLink == link then
        closedFallbackQuestLink = nil
        return
    end
    closedFallbackQuestLink = nil

    if activeFallbackQuestLink == link and tip.IsShown and tip:IsShown() then
        activeFallbackQuestLink = nil
        if tip.Hide then tip:Hide() end
        return
    end

    -- Never interfere when Blizzard natively resolved (opened or toggle-closed) this quest link
    local tooltipInfo = _G.C_TooltipInfo
    if tooltipInfo and type(tooltipInfo.GetHyperlink) == "function" then
        local okData, nativeData = ns.Utils.SafeCall(tooltipInfo.GetHyperlink, link)
        if okData and nativeData ~= nil then
            activeFallbackQuestLink = nil
            return
        end
    end

    local isShown = tip.IsShown and tip:IsShown()
    local numLines = tip.NumLines and tip:NumLines() or 0
    if isShown and numLines > 0 then return end

    local questID = tonumber(questIDStr)
    if not questID or questID <= 0 then return end

    local questLog = _G.C_QuestLog
    if questLog and type(questLog.RequestLoadQuestByID) == "function" then
        ns.Utils.SafeCall(questLog.RequestLoadQuestByID, questID)
    end

    local cached = parsedQuestCache[questID]
    local displayTitle = nil
    if questLog and type(questLog.GetTitleForQuestID) == "function" then
        local okTitle, liveTitle = ns.Utils.SafeCall(questLog.GetTitleForQuestID, questID)
        if okTitle and type(liveTitle) == "string" and not IsSecretString(liveTitle) and liveTitle ~= "" then
            displayTitle = liveTitle
        end
    end
    if not displayTitle and cached and cached.title then
        displayTitle = cached.title
    end
    if not displayTitle and text and not IsSecretString(text) and type(text) == "string" then
        local rawLabel = text:match("|Hquest:" .. questIDStr .. ":[^|]*|h%[(.-)%]|h")
            or text:match("|Hquest:" .. questIDStr .. ":[^|]*|h(.-)|h")
        if rawLabel and rawLabel ~= "" then
            local stripped = rawLabel:match("^%[[^%]]+%]%s*(.+)$")
            displayTitle = stripped or rawLabel
        end
    end
    displayTitle = displayTitle or (string.format("%s #%d", _G.QUESTS_LABEL or "Quest", questID))

    local levelTag = (cached and cached.level) or (levelStr and levelStr ~= "" and tonumber(levelStr) and tonumber(levelStr) > 0 and levelStr) or nil

    if not (tip.IsShown and tip:IsShown()) and tip.SetOwner and _G.UIParent then
        tip:SetOwner(_G.UIParent, "ANCHOR_PRESERVE")
    end
    if tip.ClearLines and tip.AddLine and tip.Show then
        activeFallbackQuestLink = link
        tip:ClearLines()
        tip:AddLine(displayTitle, 1, 0.82, 0, true)
        if levelTag and tip.AddDoubleLine then
            tip:AddDoubleLine((_G.LEVEL or "Level") .. " " .. levelTag, "ID: " .. questID, 0.8, 0.8, 0.8, 0.6, 0.6, 0.6)
        elseif levelTag then
            tip:AddLine((_G.LEVEL or "Level") .. " " .. levelTag .. " (ID: " .. questID .. ")", 0.8, 0.8, 0.8)
        else
            tip:AddLine("ID: " .. questID, 0.6, 0.6, 0.6)
        end
        tip:Show()
    end
end

function ChatMod:OnInitialize()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Chat or self.defaultSettings
    if self.db then
        for k, v in pairs(self.defaultSettings) do
            if self.db[k] == nil then
                self.db[k] = v
            end
        end
        -- Sanitize corrupted TOPLEFT profile settings from previous bug
        if self.db.point == "TOPLEFT" then
            self.db.point = "BOTTOMLEFT"
            self.db.x = self.defaultSettings.x or 0
            self.db.y = self.defaultSettings.y or 0
        end
    end

    if _G.StaticPopupDialogs and not _G.StaticPopupDialogs["ROITHI_CHAT_COPY_URL"] then
        _G.StaticPopupDialogs["ROITHI_CHAT_COPY_URL"] = {
            text = L["URL: (Ctrl+C to Copy)"],
            button1 = _G.OKAY or "OK",
            hasEditBox = true,
            hasWideEditBox = true,
            editBoxWidth = 350,
            OnShow = function(dlg, data)
                local eb = dlg.wideEditBox or dlg.editBox
                if eb then
                    eb:SetText(data or "")
                    eb:SetFocus()
                    eb:HighlightText()
                end
            end,
            EditBoxOnEnterPressed = function(dlg)
                dlg:GetParent():Hide()
            end,
            EditBoxOnEscapePressed = function(dlg)
                dlg:GetParent():Hide()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
        }
    end

    if not self.urlHooked and hooksecurefunc then
        hooksecurefunc("SetItemRef", function(link, text)
            if not link or IsSecretString(link) or type(link) ~= "string" then return end
            if link:sub(1, 4) == "url:" then
                local url = link:sub(5)
                if _G.StaticPopup_Show then
                    _G.StaticPopup_Show("ROITHI_CHAT_COPY_URL", url, nil, url)
                end
                return
            end
            ChatMod:HandleQuestItemRefFallback(link, text)
        end)
        self.urlHooked = true
    end
end

function ChatMod:OnEnable()
    if self.db.enabled == false then return end

    self:CreateChatBackground()
    self:ApplyChatPosition()
    self:SkinAllChatFrames()
    self:ApplyTimestampFormat()
    self:UpdateButtonsDock()
    self:ApplyScreenClamping()
    self:RegisterWithEditMode()

    -- Listen to EditMode Enter/Exit via EventRegistry (avoids tainting EditModeManagerFrame OnShow/OnHide script slots)
    if _G.EventRegistry and _G.EventRegistry.RegisterCallback and not self.editModeHooked then
        self.editModeHooked = true
        _G.EventRegistry:RegisterCallback("EditMode.Enter", function()
            self.isEditModeActive = true
            self:ApplyScreenClamping()
            if self.UpdateChatSelectionBounds then
                self:UpdateChatSelectionBounds(_G.ChatFrame1)
            end
        end, self)
        _G.EventRegistry:RegisterCallback("EditMode.Exit", function()
            self.isEditModeActive = false
            self:ApplyScreenClamping()
            self:ApplyChatPosition()
            self:UpdateBackgroundPosition()
        end, self)
    end

    -- Voice Chat events to refresh button dock
    self:RegisterEvent("VOICE_CHAT_LOGIN", "OnVoiceStateChanged")
    self:RegisterEvent("VOICE_CHAT_LOGOUT", "OnVoiceStateChanged")
    self:RegisterEvent("VOICE_CHAT_MUTED_CHANGED", "OnVoiceStateChanged")
    self:RegisterEvent("VOICE_CHAT_DEAFENED_CHANGED", "OnVoiceStateChanged")

    -- Events for dynamic whisper windows without hooking FCF_OpenTemporaryWindow
    self:RegisterEvent("CHAT_MSG_WHISPER", "OnWhisperEvent")
    self:RegisterEvent("CHAT_MSG_WHISPER_INFORM", "OnWhisperEvent")
    self:RegisterEvent("CHAT_MSG_BN_WHISPER", "OnWhisperEvent")
    self:RegisterEvent("CHAT_MSG_BN_WHISPER_INFORM", "OnWhisperEvent")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
    -- Re-apply timestamp CVar after Blizzard has fully initialized all CVars
    self:RegisterEvent("PLAYER_LOGIN", "OnPlayerLogin")
    self:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    self:RegisterEvent("UPDATE_CHAT_WINDOWS")
    self:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS", "UPDATE_CHAT_WINDOWS")
    self:ApplyWhisperMode()

    if _G.FCF_OpenNewWindow and not self:IsHooked("FCF_OpenNewWindow") then
        self:SecureHook("FCF_OpenNewWindow", function()
            C_Timer.After(0.1, function()
                if self.SkinAllChatFrames then
                    self:SkinAllChatFrames()
                end
            end)
        end)
    end

    if _G.FloatingChatFrame_Update and not self:IsHooked("FloatingChatFrame_Update") then
        self:SecureHook("FloatingChatFrame_Update", function()
            if self.UpdateButtonsDock then
                self:UpdateButtonsDock()
            end
        end)
    end
    if _G.FCFDock_UpdateTabs and not self:IsHooked("FCFDock_UpdateTabs") then
        self:SecureHook("FCFDock_UpdateTabs", function(dock)
            if self.IsEnabled and not self:IsEnabled() then return end
            if self.isUpdatingTabs then return end
            self.isUpdatingTabs = true
            if self.AutoFitChatTabs and dock then
                self:AutoFitChatTabs(dock)
            end
            if self.UpdateButtonsDock then
                self:UpdateButtonsDock()
            end
            self.isUpdatingTabs = nil
        end)
    end
    if _G.FCFDock_ScrollToSelectedTab and not self:IsHooked("FCFDock_ScrollToSelectedTab") then
        self:SecureHook("FCFDock_ScrollToSelectedTab", function(dock)
            if self.ScrollToSelectedTab then
                self:ScrollToSelectedTab(dock)
            end
        end)
    end
    if _G.FCFDockScrollFrame_JumpToTab and not self:IsHooked("FCFDockScrollFrame_JumpToTab") then
        self:SecureHook("FCFDockScrollFrame_JumpToTab", function(scrollFrame)
            if self.IsEnabled and not self:IsEnabled() then return end
            local dock = (scrollFrame and scrollFrame.GetParent and scrollFrame:GetParent()) or _G.GENERAL_CHAT_DOCK
            if self.ScrollToSelectedTab and dock then
                self:ScrollToSelectedTab(dock)
            end
        end)
    end
    -- NOTE: FCF_OpenTemporaryWindow must NEVER be hooked; dynamic whisper windows
    -- are skinned and auto-fitted asynchronously via OnWhisperEvent below to prevent
    -- tainting FloatingChatFrameManager_OnEvent and crashing HistoryKeeper.lua in combat.

    if _G.ChatFrame_AddMessageEventFilter and not self.filterRegistered then
        for _, ev in ipairs(CHAT_FILTER_EVENTS) do
            _G.ChatFrame_AddMessageEventFilter(ev, ShortenChannelFilter)
        end
        self.filterRegistered = true
    end

    self:AdjustToastFrameStrata()
end

function ChatMod:AdjustToastFrameStrata()
    local targetStrata = "DIALOG"
    local toastFrames = {
        _G.BNToastFrame,
        _G.QuickJoinToastButton and _G.QuickJoinToastButton.Toast,
        _G.QuickJoinToastButton and _G.QuickJoinToastButton.Toast2,
    }
    for _, toast in ipairs(toastFrames) do
        if toast and toast.SetFrameStrata then
            toast:SetFrameStrata(targetStrata)
            if toast.SetFrameLevel and toast.GetFrameLevel then
                toast:SetFrameLevel(math.max(toast:GetFrameLevel(), 100))
            end
            local tSt = GetChatFrameState(toast)
            if not tSt.strataHooked and _G.hooksecurefunc then
                tSt.strataHooked = true
                _G.hooksecurefunc(toast, "SetFrameStrata", function(f, strata)
                    local fSt = GetChatFrameState(f)
                    if strata ~= targetStrata and not fSt.settingStrata then
                        fSt.settingStrata = true
                        f:SetFrameStrata(targetStrata)
                        fSt.settingStrata = nil
                    end
                end)
            end
            if not tSt.showHooked and toast.HookScript then
                tSt.showHooked = true
                toast:HookScript("OnShow", function(f)
                    if f.SetFrameStrata then
                        f:SetFrameStrata(targetStrata)
                    end
                end)
            end
        end
    end
end

function ChatMod:OnDisable()
    if self.bgPanel then
        self.bgPanel:Hide()
    end
    if self.buttonDock then
        self.buttonDock:Hide()
    end
    if self.copyWindow then
        self.copyWindow:Hide()
    end
    if self.newTabBtn then
        self.newTabBtn:Hide()
    end
    self:UnregisterAllEvents()
    self:UnhookAll()
end

function ChatMod:EDIT_MODE_LAYOUTS_UPDATED()
    if self.db and self.db.enabled == false then return end
    self:RegisterWithEditMode()
    if not IsUserEditingChat(self) then
        self:ApplyChatPosition()
        self:UpdateBackgroundPosition()
    end
end

function ChatMod:UPDATE_CHAT_WINDOWS()
    if not self.db or self.db.enabled ~= false then
        if not IsUserEditingChat(self) then
            self:ApplyChatPosition()
            self:UpdateBackgroundPosition()
        end
        self:UpdateChatFonts()
        self:UpdateAllChatTabFonts()
    end
end
ChatMod.UPDATE_FLOATING_CHAT_WINDOWS = ChatMod.UPDATE_CHAT_WINDOWS

function ChatMod:OnPlayerEnteringWorld()
    C_Timer.After(0.2, function()
        if self.ApplyChatPosition then
            self:ApplyChatPosition()
        end
        if self.SkinAllChatFrames then
            self:SkinAllChatFrames()
        end
        if self.UpdateBackgroundPosition then
            self:UpdateBackgroundPosition()
        end
        if self.UpdateButtonsDock then
            self:UpdateButtonsDock()
        end
        if self.ApplyTimestampFormat then
            self:ApplyTimestampFormat()
        end
        if self.AdjustToastFrameStrata then
            self:AdjustToastFrameStrata()
        end
    end)
end

function ChatMod:OnPlayerLogin()
    -- CVars are fully initialized at PLAYER_LOGIN; force-apply timestamp format here
    -- to guarantee it takes effect even if OnEnable fired before CVar tables were ready.
    C_Timer.After(0, function()
        if self.ApplyTimestampFormat then
            self:ApplyTimestampFormat()
        end
        if self.AdjustToastFrameStrata then
            self:AdjustToastFrameStrata()
        end
    end)

    -- Settings.SetValue only works after Blizzard_SettingsDefinitions_Frame loads.
    -- Hook ADDON_LOADED to catch it if it loads after PLAYER_LOGIN (e.g. on-demand).
    if not self.settingsAddonHooked then
        self.settingsAddonHooked = true
        local function OnAddonLoaded(_, loadedAddon)
            if loadedAddon == "Blizzard_SettingsDefinitions_Frame" then
                C_Timer.After(0, function()
                    if self.ApplyTimestampFormat then
                        self:ApplyTimestampFormat()
                    end
                    if self.ApplyWhisperMode then
                        self:ApplyWhisperMode()
                    end
                end)
            end
        end
        local f = CreateFrame("Frame")
        f:RegisterEvent("ADDON_LOADED")
        f:SetScript("OnEvent", OnAddonLoaded)
        self.settingsAddonFrame = f
    end
end

function ChatMod:OnWhisperEvent()
    C_Timer.After(0.05, function()
        if self.SkinAllChatFrames then
            self:SkinAllChatFrames()
        end
        if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
            self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
        end
    end)
end

function ChatMod:OnVoiceStateChanged()
    if self.UpdateButtonsDock then
        self:UpdateButtonsDock()
    end
end

-------------------------------------------------------------------------------
-- Background Panel
-------------------------------------------------------------------------------
function ChatMod:CreateChatBackground()
    if self.bgPanel then return end

    local panel = CreateFrame("Frame", "RoithiChatBackground", UIParent, "BackdropTemplate")
    panel:SetFrameStrata("BACKGROUND")
    panel:SetFrameLevel(1)
    panel:EnableMouse(false)

    LibRoithi.mixins:CreateBackdrop(panel)
    self.bgPanel = panel
    self:UpdateBackgroundStyle()
    self:UpdateBackgroundPosition()
end

function ChatMod:UpdateBackgroundStyle()
    if not self.bgPanel then return end
    if not self.db.showBackground then
        self.bgPanel:Hide()
        return
    end

    self.bgPanel:Show()
    local bg = self.db.backgroundColor or self.defaultSettings.backgroundColor
    self.bgPanel:SetBackdropColor(bg.r or 0.05, bg.g or 0.05, bg.b or 0.05, bg.a or 0.75)

    if self.db.showBorder then
        local border = self.db.borderColor or self.defaultSettings.borderColor
        self.bgPanel:SetBackdropBorderColor(border.r or 0.20, border.g or 0.20, border.b or 0.20, border.a or 1.0)
    else
        self.bgPanel:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

function ChatMod:SetChatEditBoxDisplacement(cf, isShown)
    if not cf then return end
    if self.IsEnabled and not self:IsEnabled() then return end
    if self.db and self.db.enabled == false then return end
    cf = cf or _G.ChatFrame1
    if not cf then return end

    if _G.InCombatLockdown and _G.InCombatLockdown() then
        return
    end

    local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
    if not isInside then
        return
    end

    local ebHeight = self.db.editBoxHeight or 24
    local displaceY = ebHeight + 4

    local isDocked = (cf == _G.ChatFrame1) or (cf.isDocked == true)
    local baseX = (isDocked and (self.baseX or self.db.x or 0)) or select(4, cf:GetPoint(1)) or 0
    local baseY = (isDocked and (self.baseY or self.db.y or 0)) or frameBaseY[cf] or select(5, cf:GetPoint(1)) or 0
    local baseW = (isDocked and (self.db.width or 460)) or (cf.GetWidth and cf:GetWidth()) or 460
    local baseH = (isDocked and (self.db.height or 200)) or frameBaseHeight[cf] or (cf.GetHeight and cf:GetHeight()) or 200
    if ns.Utils and ns.Utils.IsSecret and (ns.Utils.IsSecret(baseW) or ns.Utils.IsSecret(baseH) or ns.Utils.IsSecret(baseY)) then return end

    isDisplacing = true
    if isShown then
        frameBaseY[cf] = baseY
        frameBaseHeight[cf] = baseH
        local newH = math.max(60, baseH - displaceY)
        if cf.SetSize then cf:SetSize(baseW, newH) end
        cf:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", baseX, baseY + displaceY)
        if cf.ScrollToBottom then ns.Utils.SafeCall(cf.ScrollToBottom, cf) end
    else
        if frameBaseY[cf] or frameBaseHeight[cf] then
            frameBaseY[cf] = nil
            frameBaseHeight[cf] = nil
            if cf.SetSize then cf:SetSize(baseW, baseH) end
            cf:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", baseX, baseY)
            if cf.ScrollToBottom then ns.Utils.SafeCall(cf.ScrollToBottom, cf) end
        end
    end
    isDisplacing = false
end

function ChatMod:UpdateBackgroundPosition()
    if not self.bgPanel then return end
    local cf1 = _G.ChatFrame1
    if not cf1 then return end

    local ebHeight = self.db.editBoxHeight or 24
    local isTop = (self.db.editBoxPosition == "TOP")
    local isBottom = (self.db.editBoxPosition == "BOTTOM")
    local padX = (self.db.backgroundPaddingX ~= nil) and self.db.backgroundPaddingX or 4
    local padY = (self.db.backgroundPaddingY ~= nil) and self.db.backgroundPaddingY or 4
    local tabH = (self.db.styleTabs ~= false) and (self.db.tabHeight or 22) or 0
    local topExtra = tabH + (isTop and (ebHeight + 4) or 0) + 2
    local bottomExtra = (isBottom and (ebHeight + 4) or 0)

    local baseX = self.baseX or (self.db and self.db.x) or 0
    local baseY = self.baseY or (self.db and self.db.y) or 0
    local baseW = (self.db and self.db.width) or 460
    local baseH = (self.db and self.db.height) or 200

    -- Outer chat box (self.bgPanel) is anchored permanently to UIParent using base coordinates:
    -- Covers tabs at top, edit box at bottom, and messages with 100% stationary zero movement
    self.bgPanel:ClearAllPoints()
    self.bgPanel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", baseX - padX, baseY - (bottomExtra + padY))
    self.bgPanel:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", baseX + baseW + padX, (baseY + baseH) + topExtra + padY)

    if _G.ChatFrame1EditBox and self.RepositionEditBox then
        self:RepositionEditBox(_G.ChatFrame1EditBox, cf1)
    end

    if self.UpdateButtonsDock then
        self:UpdateButtonsDock()
    end

    if self.UpdateChatSelectionBounds then
        self:UpdateChatSelectionBounds(cf1)
    end
end

function ChatMod:UpdateChatSelectionBounds(cf)
    cf = cf or _G.ChatFrame1
    if not cf or not cf.Selection or cf.isDragging or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end

    local padX = (self.db and self.db.showBackground and self.db.backgroundPaddingX ~= nil) and self.db.backgroundPaddingX or (self.db and self.db.showBackground and 4 or 0)
    local padY = (self.db and self.db.showBackground and self.db.backgroundPaddingY ~= nil) and self.db.backgroundPaddingY or (self.db and self.db.showBackground and 4 or 0)
    local tabH = (self.db and self.db.styleTabs ~= false) and (self.db.tabHeight or 22) or 0
    local isTop = (self.db and self.db.editBoxPosition == "TOP")
    local isBottom = (self.db and self.db.editBoxPosition == "BOTTOM")
    local ebHeight = self.db and self.db.editBoxHeight or 24
    local topExtra = tabH + (isTop and (ebHeight + 4) or 0) + 2
    local bottomExtra = (isBottom and (ebHeight + 4) or 0)

    local leftOffset = -padX
    local rightOffset = padX
    local topOffset = topExtra + padY
    local bottomOffset = -(bottomExtra + padY)

    cf.Selection:ClearAllPoints()
    cf.Selection:SetPoint("TOPLEFT", cf, "TOPLEFT", leftOffset, topOffset)
    cf.Selection:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", rightOffset, bottomOffset)

    if cf.UpdateClampOffsets and cf.GetLeft and cf:GetLeft() and cf.Selection.GetLeft and cf.Selection:GetLeft() then
        cf:UpdateClampOffsets()
    end
end

function ChatMod:ApplyChatPosition(forceInEditMode)
    local cf1 = _G.ChatFrame1
    if not cf1 then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        if not self.positionCombatPending then
            self.positionCombatPending = true
            self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnPlayerRegenEnabledPosition")
        end
        return
    end

    -- Do not override position while Blizzard Edit Mode is actively shown unless explicitly resetting
    if not forceInEditMode and _G.EditModeManagerFrame and _G.EditModeManagerFrame:IsShown() then
        return
    end

    local pt = self.db.point or "BOTTOMLEFT"
    if pt == "TOPLEFT" then
        pt = "BOTTOMLEFT"
        self.db.point = "BOTTOMLEFT"
    end
    local x = self.db.x or 0
    local y = self.db.y or 0
    self.baseX = x
    self.baseY = y
    frameBaseY[cf1] = nil
    frameBaseHeight[cf1] = nil
    frameBasePoint[cf1] = nil
    local w = self.db.width or 460
    local h = self.db.height or 200

    -- Unlock size constraints
    isApplyingChatPosition = true
    if cf1.SetResizeBounds then
        cf1:SetResizeBounds(100, 50, 2500, 2500)
    elseif cf1.SetMinResize and cf1.SetMaxResize then
        cf1:SetMinResize(100, 50)
        cf1:SetMaxResize(2500, 2500)
    end
    if cf1.SetClampRectInsets then
        cf1:SetClampRectInsets(0, 0, 0, 0)
    end

    cf1:ClearAllPoints()
    cf1:SetPoint(pt, UIParent, pt, x, y)
    if cf1.SetSize then
        cf1:SetSize(w, h)
    end
    if cf1.SetWidth then cf1:SetWidth(w) end
    if cf1.SetHeight then cf1:SetHeight(h) end

    local eb = _G.ChatFrame1EditBox
    if eb and eb.IsShown and eb:IsShown() and eb.HasFocus and eb:HasFocus() and self.SetChatEditBoxDisplacement then
        self:SetChatEditBoxDisplacement(cf1, true)
    end

    -- Mark frame as user placed to prevent UIParent layout reset
    if cf1.SetUserPlaced then
        cf1:SetUserPlaced(true)
    end

    -- Sync with Blizzard C-engine chat window persistence
    local chatID = cf1.GetID and cf1:GetID() or 1
    if _G.SetChatWindowSavedDimensions then
        _G.SetChatWindowSavedDimensions(chatID, w, h)
    end
    if _G.SetChatWindowSavedPosition then
        _G.SetChatWindowSavedPosition(chatID, pt, x, y)
    end

    -- Force re-anchoring of docked frames
    if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
        self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
    end
    isApplyingChatPosition = false

    self:UpdateBackgroundPosition()
    if self.UpdateButtonsDock then
        self:UpdateButtonsDock()
    end
end

function ChatMod:SyncChatPositionFromFrame()
    if isDisplacing then return end
    local cf1 = _G.ChatFrame1
    if not cf1 then return end

    local left = cf1.GetLeft and cf1:GetLeft()
    local bottom = cf1.GetBottom and cf1:GetBottom()

    local trueX, rawY
    if left and bottom then
        local cfScale = (cf1.GetEffectiveScale and cf1:GetEffectiveScale()) or 1
        local uiScale = (_G.UIParent and _G.UIParent.GetEffectiveScale and _G.UIParent:GetEffectiveScale()) or 1
        local scaleRatio = (uiScale > 0) and (cfScale / uiScale) or 1
        trueX = math.floor(left * scaleRatio + 0.5)
        rawY = math.floor(bottom * scaleRatio + 0.5)
    else
        local point, _, _, x, y = cf1:GetPoint(1)
        if point and x and y then
            trueX = math.floor(x + 0.5)
            rawY = math.floor(y + 0.5)
        end
    end

    if trueX and rawY then
        local isDisplaced = (frameBaseY[cf1] ~= nil)
        local ebHeight = self.db.editBoxHeight or 24
        local displaceY = isDisplaced and (ebHeight + 4) or 0
        local trueY = rawY - displaceY

        self.db.point = "BOTTOMLEFT"
        self.db.x = trueX
        self.db.y = trueY
        self.baseX = trueX
        self.baseY = trueY

        local w = cf1:GetWidth()
        local h = cf1:GetHeight()
        if w and w > 0 then
            self.db.width = math.floor(w + 0.5)
        end
        if h and h > 0 then
            local trueH = h + displaceY
            self.db.height = math.floor(trueH + 0.5)
        end
    end
end

function ChatMod:OnPlayerRegenEnabledPosition()
    self.positionCombatPending = nil
    if self.UnregisterEvent then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
    self:ApplyChatPosition()
end

function ChatMod:RegisterWithEditMode()
    local cf1 = _G.ChatFrame1
    if not cf1 then return end

    if cf1.SetMovable then cf1:SetMovable(true) end
    if cf1.SetClampedToScreen then cf1:SetClampedToScreen(self.db.clampToScreen == true) end

    -- EditMode label passed via LEM:AddFrame fourth argument
    local defaults = { point = "BOTTOMLEFT", x = 0, y = 0 }

    local function OnPositionChanged()
        self:SyncChatPositionFromFrame()
        self:UpdateBackgroundPosition()
    end

    local function HandleSystemPositionChange()
        if self.IsEnabled and not self:IsEnabled() then return end
        if isApplyingChatPosition or isDisplacing then return end
        if IsUserEditingChat(self) then
            self:SyncChatPositionFromFrame()
            self:UpdateBackgroundPosition()
        else
            local em = _G.EditModeManagerFrame
            if em and em.layoutApplyInProgress then
                if _G.C_Timer and _G.C_Timer.After then
                    _G.C_Timer.After(0, function()
                        if self.IsEnabled and not self:IsEnabled() then return end
                        if not IsUserEditingChat(self) then
                            self:ApplyChatPosition()
                        end
                    end)
                end
            else
                self:ApplyChatPosition()
            end
        end
    end

    -- Hook Blizzard AnchorSelectionFrame to ensure Selection tightly hugs RoithiUI chat bounds
    if cf1.AnchorSelectionFrame and hooksecurefunc and not editModeSelectionHooked[cf1] then
        editModeSelectionHooked[cf1] = true
        hooksecurefunc(cf1, "AnchorSelectionFrame", function(frame)
            if self.IsEnabled and not self:IsEnabled() then return end
            self:UpdateChatSelectionBounds(frame)
        end)
    end
    self:UpdateChatSelectionBounds(cf1)

    -- Synchronize Blizzard native Edit Mode movements
    if not editModePositionHooked[cf1] and cf1.HookScript then
        editModePositionHooked[cf1] = true
        cf1:HookScript("OnDragStop", function()
            if self.IsEnabled and not self:IsEnabled() then return end
            self:SyncChatPositionFromFrame()
            self:UpdateBackgroundPosition()
        end)
    end

    if cf1.OnSystemPositionChange and hooksecurefunc and not editModeSysChangeHooked[cf1] then
        editModeSysChangeHooked[cf1] = true
        hooksecurefunc(cf1, "OnSystemPositionChange", function()
            HandleSystemPositionChange()
        end)
    end

    local em = _G.EditModeManagerFrame
    if em and em.OnSystemPositionChange and hooksecurefunc and not editModeManagerHooked[em] then
        editModeManagerHooked[em] = true
        hooksecurefunc(em, "OnSystemPositionChange", function(_, systemFrame)
            if systemFrame == _G.ChatFrame1 then
                HandleSystemPositionChange()
            end
        end)
    end

    if cf1.ResetToDefaultPosition and hooksecurefunc and not editModeResetHooked[cf1] then
        editModeResetHooked[cf1] = true
        hooksecurefunc(cf1, "ResetToDefaultPosition", function()
            if self.IsEnabled and not self:IsEnabled() then return end
            local def = self.defaultSettings or ns.ChatDefaults or {}
            self.db.point = def.point or "BOTTOMLEFT"
            self.db.x = def.x or 0
            self.db.y = def.y or 0
            self.db.width = def.width or 460
            self.db.height = def.height or 200
            self.baseX = self.db.x
            self.baseY = self.db.y
            self:ApplyChatPosition(true)
            if LEM and LEM.RefreshFrameSettings then
                LEM:RefreshFrameSettings(cf1)
            end
        end)
    end

    if _G.EventRegistry and _G.EventRegistry.RegisterCallback and not self.savedLayoutsHooked then
        self.savedLayoutsHooked = true
        _G.EventRegistry:RegisterCallback("EditMode.SavedLayouts", function()
            if self.IsEnabled and not self:IsEnabled() then return end
            if IsUserEditingChat(self) then
                self:SyncChatPositionFromFrame()
                self:UpdateBackgroundPosition()
            end
        end, self)
    end

    if not LEM or editModeRegistered[cf1] then return end
    editModeRegistered[cf1] = true

    if _G.Enum and _G.Enum.EditModeSystem and _G.Enum.EditModeSystem.ChatFrame and LEM.AddSystemSettings and self.GetLEMFrameSettings then
        LEM:AddSystemSettings(_G.Enum.EditModeSystem.ChatFrame, self:GetLEMFrameSettings())
        local addSysBtn = LEM.AddSystemSettingsButtons or LEM.AddSystemButtons
        if addSysBtn then
            addSysBtn(LEM, _G.Enum.EditModeSystem.ChatFrame, {
                {
                    text = L["Open Full Settings"] or "Open Full Settings",
                    click = function()
                        if RoithiUI and RoithiUI.OpenSettings then
                            RoithiUI:OpenSettings("chat")
                        elseif LibStub("AceConfigDialog-3.0") then
                            LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "interface_group", "chat")
                            LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
                        end
                    end,
                },
            })
        end
    end

    if not (_G.Enum and _G.Enum.EditModeSystem and _G.Enum.EditModeSystem.ChatFrame) then
        LEM:AddFrame(cf1, OnPositionChanged, defaults, L["Chat"] or "Chat")
        if LEM.AddFrameSettings and self.GetLEMFrameSettings then
            LEM:AddFrameSettings(cf1, self:GetLEMFrameSettings())
        end
        if LEM.AddFrameSettingsButtons then
            LEM:AddFrameSettingsButtons(cf1, {
                {
                    text = L["Open Full Settings"] or "Open Full Settings",
                    click = function()
                        if RoithiUI and RoithiUI.OpenSettings then
                            RoithiUI:OpenSettings("chat")
                        elseif LibStub("AceConfigDialog-3.0") then
                            LibStub("AceConfigDialog-3.0"):SelectGroup("RoithiUI", "interface_group", "chat")
                            LibStub("AceConfigDialog-3.0"):Open("RoithiUI")
                        end
                    end,
                },
            })
        end
    end
end

-------------------------------------------------------------------------------
-- Frame Skinning & Typography Synchronization
-------------------------------------------------------------------------------
function ChatMod:UpdateChatFonts()
    if self.db.enabled == false then return end

    local font = self:GetFontPath()
    local size = self.db.fontSize or 12
    local outline = NormalizeFontFlags(self.db.fontOutline)
    local showShadow = (self.db.showFontShadow == true)
    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown()

    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)

    -- 1. Synchronize Blizzard Global Font Objects
    if _G.ChatFontNormal and utils and utils.ApplyTypography then
        utils.ApplyTypography(_G.ChatFontNormal, font, size, outline, showShadow)
    end
    if _G.ChatFontSmall and utils and utils.ApplyTypography then
        utils.ApplyTypography(_G.ChatFontSmall, font, math.max(8, size - 2), outline, showShadow)
    end

    -- 2. Synchronize all Chat Frames & EditBoxes
    for i = 1, 20 do
        local cf = _G["ChatFrame" .. i]
        if cf then
            if utils and utils.ApplyTypography then
                utils.ApplyTypography(cf, font, size, outline, showShadow)
            end
            if not inCombat and cf.GetID then
                local id = cf:GetID()
                if id and id > 0 then
                    if _G.FCF_SetChatWindowFontSize then
                        ns.Utils.SafeCall(_G.FCF_SetChatWindowFontSize, nil, cf, size)
                    elseif _G.SetChatWindowSize then
                        ns.Utils.SafeCall(_G.SetChatWindowSize, id, size)
                    end
                end
            end
            if not showShadow and cf.SetShadowColor then
                cf:SetShadowColor(0, 0, 0, 0)
            end
        end

        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and utils and utils.ApplyTypography then
            utils.ApplyTypography(eb, font, size, outline, showShadow)
            if eb.header then
                utils.ApplyTypography(eb.header, font, size, outline, showShadow)
            end
            if eb.headerSuffix then
                utils.ApplyTypography(eb.headerSuffix, font, size, outline, showShadow)
            end
        end
    end
end

function ChatMod:SkinAllChatFrames()
    if self.db.enabled == false then return end

    self:UpdateChatFonts()

    for i = 1, 20 do
        local cf = _G["ChatFrame" .. i]
        if cf then
            self:SkinChatFrame(cf, i)
        end
    end

    self:UpdateAllChatTabFonts()

    if not self.fcfColorsHooked and hooksecurefunc then
        hooksecurefunc("FCFTab_UpdateColors", function(selectedTab, selected)
            local enabled = (ChatMod.IsEnabled and ChatMod:IsEnabled()) or (ChatMod.db and ChatMod.db.enabled ~= false)
            if enabled and ChatMod.UpdateTabVisuals then
                ChatMod:UpdateTabVisuals(selectedTab, selected)
            end
        end)
        self.fcfColorsHooked = true
    end

    if not self.fcfSelectDockHooked and hooksecurefunc then
        hooksecurefunc("FCF_SelectDockFrame", function(dock, selectedChatFrame)
            local enabled = (ChatMod.IsEnabled and ChatMod:IsEnabled()) or (ChatMod.db and ChatMod.db.enabled ~= false)
            if not enabled or not dock or not dock.DOCKED_CHAT_FRAMES then return end
            for _, dockedFrame in ipairs(dock.DOCKED_CHAT_FRAMES) do
                local t = _G[dockedFrame:GetName() .. "Tab"]
                if t and ChatMod.UpdateTabVisuals then
                    ChatMod:UpdateTabVisuals(t, dockedFrame == selectedChatFrame)
                end
            end
        end)
        self.fcfSelectDockHooked = true
    end

    if not self.fcfAlphaHooked and hooksecurefunc then
        hooksecurefunc("FCFTab_UpdateAlpha", function(chatFrame)
            local enabled = (ChatMod.IsEnabled and ChatMod:IsEnabled()) or (ChatMod.db and ChatMod.db.enabled ~= false)
            if not enabled or ChatMod.db.styleTabs == false then return end
            local chatTab = chatFrame and _G[chatFrame:GetName() .. "Tab"]
            if chatTab then
                local isSel = not chatFrame.isDocked or (chatFrame == (_G.FCFDock_GetSelectedWindow and _G.FCFDock_GetSelectedWindow(_G.GENERAL_CHAT_DOCK)))
                local alpha = isSel and (ChatMod.db.tabAlphaActive or 1.0) or (ChatMod.db.tabAlphaInactive or 0.5)
                chatTab:SetAlpha(alpha)
            end
        end)
        self.fcfAlphaHooked = true
    end

    local dock = _G.GENERAL_CHAT_DOCK
    if dock and not wheelHookedFrames[dock] then
        wheelHookedFrames[dock] = true
        if dock.EnableMouseWheel then dock:EnableMouseWheel(true) end
        if dock.HookScript then
            dock:HookScript("OnMouseWheel", function(_, delta)
                self:OnTabMouseWheel(delta)
            end)
        end
    end
    if dock and dock.scrollFrame and not wheelHookedFrames[dock.scrollFrame] then
        wheelHookedFrames[dock.scrollFrame] = true
        if dock.scrollFrame.EnableMouseWheel then dock.scrollFrame:EnableMouseWheel(true) end
        if dock.scrollFrame.HookScript then
            dock.scrollFrame:HookScript("OnMouseWheel", function(_, delta)
                self:OnTabMouseWheel(delta)
            end)
        end
    end

    if self.db.hideBlizzardChrome then
        self:HideBlizzardChrome()
    end
end

function ChatMod:SkinScrollToBottomButton(btn)
    if not btn then return end
    local st = GetChatFrameState(btn)
    if st.restyled then return end
    st.restyled = true

    if btn.SetSize then btn:SetSize(20, 20) end

    -- Strip default Blizzard textures (beveled borders, corner notches)
    local nt = btn.GetNormalTexture and btn:GetNormalTexture()
    if nt then
        if nt.SetTexture then nt:SetTexture("") end
        if nt.SetAlpha then nt:SetAlpha(0) end
    end
    local pt = btn.GetPushedTexture and btn:GetPushedTexture()
    if pt then
        if pt.SetTexture then pt:SetTexture("") end
        if pt.SetAlpha then pt:SetAlpha(0) end
    end
    local dt = btn.GetDisabledTexture and btn:GetDisabledTexture()
    if dt then
        if dt.SetTexture then dt:SetTexture("") end
        if dt.SetAlpha then dt:SetAlpha(0) end
    end
    if btn.Flash and btn.Flash.SetTexture then
        btn.Flash:SetTexture("")
        if btn.Flash.SetAlpha then btn.Flash:SetAlpha(0) end
    end

    -- Clean RoithiUI backdrop tile
    if not st.backdrop then
        local bg = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        bg:SetAllPoints(btn)
        bg:SetFrameLevel(math.max(0, btn:GetFrameLevel() - 1))
        bg:EnableMouse(false)
        LibRoithi.mixins:CreateBackdrop(bg)
        bg:SetBackdropColor(0.10, 0.10, 0.10, 0.85)
        bg:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
        st.backdrop = bg
    end

    -- Clean downward chevron icon
    if not st.arrow then
        local arrow = btn:CreateTexture(nil, "ARTWORK")
        arrow:SetPoint("CENTER", btn, "CENTER", 0, 0)
        arrow:SetSize(12, 12)
        local hasChevron = _G.C_Texture and _G.C_Texture.GetAtlasInfo and _G.C_Texture.GetAtlasInfo("uitools-icon-chevron-down")
        if hasChevron and arrow.SetAtlas then
            arrow:SetAtlas("uitools-icon-chevron-down")
            if arrow.SetVertexColor then arrow:SetVertexColor(0.78, 0.82, 0.87, 1) end
        else
            arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up")
            arrow:SetTexCoord(0.33, 0.67, 0.33, 0.67)
        end
        st.arrow = arrow
    end

    if btn.HookScript and not st.pushedHooked then
        st.pushedHooked = true
        btn:HookScript("OnMouseDown", function()
            if st.arrow then
                st.arrow:SetPoint("CENTER", btn, "CENTER", 0, -1)
            end
        end)
        btn:HookScript("OnMouseUp", function()
            if st.arrow then
                st.arrow:SetPoint("CENTER", btn, "CENTER", 0, 0)
            end
        end)
    end

    if btn.SetHighlightTexture then
        btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
        local ht = btn.GetHighlightTexture and btn:GetHighlightTexture()
        if ht then
            if ht.ClearAllPoints then ht:ClearAllPoints() end
            if ht.SetAllPoints then ht:SetAllPoints(btn) end
        end
    end
end

function ChatMod:SkinChatFrame(cf, idx)
    if not cf then return end

    local cfName = cf:GetName()
    if not cfName then return end

    -- Strip all Blizzard background and border textures (eliminates black shadow on right)
    for _, suffix in ipairs(CHAT_FRAME_TEXTURES) do
        local tex = _G[cfName .. suffix] or (cf and cf[suffix])
        if tex then
            if tex.SetTexture then tex:SetTexture("") end
            if tex.SetAlpha then tex:SetAlpha(0) end
            if tex.Hide then tex:Hide() end
        end
    end

    -- Hook cf.Background so Blizzard cannot re-fade it back on mouseover or window alpha updates
    local bg = cf.Background or _G[cfName .. "Background"]
    if bg then
        if bg.SetTexture then bg:SetTexture("") end
        if bg.SetAlpha then bg:SetAlpha(0) end
        if bg.Hide then bg:Hide() end
        if not GetChatFrameState(bg).hooked and hooksecurefunc then
            hooksecurefunc(bg, "SetAlpha", function(f, a)
                if a ~= 0 and ChatMod.db and ChatMod.db.enabled then
                    f:SetAlpha(0)
                end
            end)
            hooksecurefunc(bg, "Show", function(f)
                if ChatMod.db and ChatMod.db.enabled then
                    f:Hide()
                end
            end)
            GetChatFrameState(bg).hooked = true
        end
    end

    -- Sweep stray ChatFrame texture regions
    if cf.GetRegions then
        for _, region in ipairs({ cf:GetRegions() }) do
            if region and region:GetObjectType() == "Texture" then
                local texPath = region.GetTexture and region:GetTexture()
                if texPath and type(texPath) == "string" and (texPath:find("ChatFrame") or texPath:find("UI%-ChatFrame")) then
                    if region.SetTexture then region:SetTexture("") end
                    if region.SetAlpha then region:SetAlpha(0) end
                end
            end
        end
    end

    -- Completely hide per-frame button frame and its textures
    local btnFrame = cf.buttonFrame or _G[cfName .. "ButtonFrame"]
    if btnFrame then
        btnFrame:SetParent(GetHiddenParent())
        btnFrame:Hide()
        btnFrame:SetAlpha(0)
        if btnFrame.GetRegions then
            for _, region in ipairs({ btnFrame:GetRegions() }) do
                if region and region:GetObjectType() == "Texture" then
                    if region.SetTexture then region:SetTexture("") end
                    if region.SetAlpha then region:SetAlpha(0) end
                end
            end
        end
    end

    -- Completely hide Blizzard scrollbar and all its texture elements
    local bar = cf.ScrollBar or _G[cfName .. "ScrollBar"]
    if bar then
        bar:SetParent(GetHiddenParent())
        bar:Hide()
        bar:SetAlpha(0)
        if bar.GetRegions then
            for _, region in ipairs({ bar:GetRegions() }) do
                if region and region:GetObjectType() == "Texture" then
                    if region.SetTexture then region:SetTexture("") end
                    if region.SetAlpha then region:SetAlpha(0) end
                end
            end
        end
        if bar.ThumbTexture then
            bar.ThumbTexture:SetTexture("")
            bar.ThumbTexture:SetAlpha(0)
        end
    end

    -- Restyle Blizzard's default ScrollToBottomButton (Classic & Retail)
    local scrollBottom = cf.ScrollToBottomButton
        or cf.bottomButton
        or cf.BottomButton
        or (cf.buttonFrame and (cf.buttonFrame.bottomButton or cf.buttonFrame.BottomButton))
        or _G[cfName .. "ScrollToBottomButton"]
        or _G[cfName .. "BottomButton"]
    if scrollBottom then
        self:SkinScrollToBottomButton(scrollBottom)
        if scrollBottom.ClearAllPoints and scrollBottom.SetPoint then
            scrollBottom:ClearAllPoints()
            scrollBottom:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -2, 2)
        end
    end

    -- Apply font and shadow
    if cf.SetFont then
        local font = self:GetFontPath()
        local size = self.db.fontSize or 12
        local outline = self.db.fontOutline or "OUTLINE"
        local showShadow = (self.db.showFontShadow == true)
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(cf, font, size, outline, showShadow)
        end
        if cf.GetID and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
            local id = cf:GetID()
            if id and id > 0 then
                if _G.FCF_SetChatWindowFontSize then
                    ns.Utils.SafeCall(_G.FCF_SetChatWindowFontSize, nil, cf, size)
                elseif _G.SetChatWindowSize then
                    ns.Utils.SafeCall(_G.SetChatWindowSize, id, size)
                end
            end
        end
        if not showShadow and cf.SetShadowColor then
            cf:SetShadowColor(0, 0, 0, 0)
        end
    end

    -- Skin EditBox
    local eb = _G[cfName .. "EditBox"]
    if eb then
        self:SkinEditBox(eb, cf, idx)
    end

    -- Skin Tab
    local tab = _G[cfName .. "Tab"]
    if tab then
        self:SkinTab(tab, cf, idx)
    end

    -- Re-anchor Blizzard ResizeButton to bottom right of chat frame
    local resizeBtn = cf.ResizeButton or _G[cfName .. "ResizeButton"]
    if resizeBtn then
        resizeBtn:ClearAllPoints()
        resizeBtn:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -1, 1)
        resizeBtn:SetFrameLevel(cf:GetFrameLevel() + 10)
    end

    -- Scroll chat to bottom so messages sit flush against the bottom
    if cf.ScrollToBottom then
        ns.Utils.SafeCall(cf.ScrollToBottom, cf)
    end

    -- Screen Clamping (allow moving directly to the screen edge)
    local clamp = (self.db.clampToScreen == true)
    if cf.SetClampedToScreen then
        cf:SetClampedToScreen(clamp)
    end
    if cf.SetClampRectInsets then
        cf:SetClampRectInsets(0, 0, 0, 0)
    end

    if cf.UpdateClampOffsets and not clampHookedFrames[cf] and hooksecurefunc then
        clampHookedFrames[cf] = true
        hooksecurefunc(cf, "UpdateClampOffsets", function(s)
            if not self.IsEnabled or self:IsEnabled() then
                if self.db.clampToScreen == false and s.SetClampedToScreen then
                    s:SetClampedToScreen(false)
                end
                if s.SetClampRectInsets then
                    s:SetClampRectInsets(0, 0, 0, 0)
                end
            end
        end)
    end

    if cf == _G.ChatFrame1 and cf.AnchorSelectionFrame and hooksecurefunc and not editModeSelectionHooked[cf] then
        editModeSelectionHooked[cf] = true
        hooksecurefunc(cf, "AnchorSelectionFrame", function(frame)
            if not self:IsEnabled() then return end
            self:UpdateChatSelectionBounds(frame)
        end)
    end

    if cf.HookScript and not sizeHookedFrames[cf] then
        sizeHookedFrames[cf] = true
        cf:HookScript("OnSizeChanged", function()
            if not self.IsEnabled or self:IsEnabled() then
                if self.UpdateBackgroundPosition then
                    self:UpdateBackgroundPosition()
                end
                local editBox = _G[cfName .. "EditBox"]
                if editBox and self.RepositionEditBox then
                    self:RepositionEditBox(editBox, cf)
                end
            end
        end)
    end

    if not addMessageHooked[cf] and hooksecurefunc then
        addMessageHooked[cf] = true
        hooksecurefunc(cf, "AddMessage", function(frame, text, ...)
            local argCount = select("#", ...)
            local eventArgs = nil
            for argIdx = 1, argCount do
                local candidate = select(argIdx, ...)
                if type(candidate) == "table" and rawget(candidate, 12) ~= nil then
                    eventArgs = candidate
                    break
                end
            end
            if not eventArgs and argCount >= 8 then
                local candidate = select(8, ...)
                if type(candidate) == "table" then eventArgs = candidate end
            end
            self:FormatChatMessage(frame, text, eventArgs)
        end)
    end

    skinnedFrames[cf] = true
end

function ChatMod:ApplyScreenClamping()
    local clamp = (self.db.clampToScreen == true)
    for i = 1, 20 do
        local cf = _G["ChatFrame" .. i]
        if cf then
            if cf.SetClampedToScreen then
                cf:SetClampedToScreen(clamp)
            end
            if cf.SetClampRectInsets then
                cf:SetClampRectInsets(0, 0, 0, 0)
            end
        end
    end
end

-------------------------------------------------------------------------------
-- EditBox Skinning
-------------------------------------------------------------------------------
function ChatMod:GetEditBoxBackdrop(eb)
    return eb and editBoxBackdrops[eb]
end

function ChatMod:RepositionEditBox(eb, cf)
    if not eb then return end
    cf = cf or eb.chatFrame or (eb.GetParent and eb:GetParent()) or _G.ChatFrame1
    if not cf then return end

    local ebHeight = self.db.editBoxHeight or 24
    local isTop = (self.db.editBoxPosition == "TOP")
    local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
    local padX = (self.db.backgroundPaddingX ~= nil) and self.db.backgroundPaddingX or 4
    local padY = (self.db.backgroundPaddingY ~= nil) and self.db.backgroundPaddingY or 4

    local isDocked = (cf == _G.ChatFrame1) or (cf.isDocked == true)
    local anchorFrame = (isDocked and self.bgPanel and self.db.showBackground) and self.bgPanel or cf

    eb:ClearAllPoints()
    if isTop then
        if anchorFrame == self.bgPanel then
            eb:SetPoint("TOPLEFT", anchorFrame, "TOPLEFT", padX, -padY)
            eb:SetPoint("TOPRIGHT", anchorFrame, "TOPRIGHT", -padX, -padY)
        else
            eb:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -padX, 28)
            eb:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", padX, 28)
        end
    elseif isInside then
        if anchorFrame == self.bgPanel then
            eb:SetPoint("BOTTOMLEFT", anchorFrame, "BOTTOMLEFT", padX, padY)
            eb:SetPoint("BOTTOMRIGHT", anchorFrame, "BOTTOMRIGHT", -padX, padY)
        else
            local displaceOffset = (frameBaseY[cf] ~= nil) and (ebHeight + 4) or 0
            eb:SetPoint("BOTTOMLEFT", cf, "BOTTOMLEFT", 0, -displaceOffset)
            eb:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 0, -displaceOffset)
        end
    else
        -- Classic BOTTOM mode
        if anchorFrame == self.bgPanel then
            eb:SetPoint("BOTTOMLEFT", anchorFrame, "BOTTOMLEFT", padX, padY)
            eb:SetPoint("BOTTOMRIGHT", anchorFrame, "BOTTOMRIGHT", -padX, padY)
        else
            local displaceOffset = (frameBaseY[cf] ~= nil) and (ebHeight + 4) or 0
            eb:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", -padX, -6 - displaceOffset)
            eb:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", padX, -6 - displaceOffset)
        end
    end
    eb:SetHeight(ebHeight)
end

function ChatMod:UpdateEditBoxStyle(eb)
    if not eb then return end
    local bg = editBoxBackdrops[eb]
    local cfgBg = self.db.editBoxBgColor or self.defaultSettings.editBoxBgColor
    local cfgBorder = self.db.editBoxBorderColor or self.defaultSettings.editBoxBorderColor
    if bg then
        bg:SetBackdropColor(cfgBg.r or 0.05, cfgBg.g or 0.05, cfgBg.b or 0.05, cfgBg.a or 1.0)
        bg:SetBackdropBorderColor(cfgBorder.r or 0.20, cfgBorder.g or 0.20, cfgBorder.b or 0.20, cfgBorder.a or 1.0)
    end
    local ebHeight = self.db.editBoxHeight or 24
    if eb.SetHeight then
        eb:SetHeight(ebHeight)
    end
    local font = self:GetFontPath()
    local size = self.db.fontSize or 12
    local outline = NormalizeFontFlags(self.db.fontOutline)
    local showShadow = (self.db.showFontShadow == true or self.db.fontShadow == true)
    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(eb, font, size, outline, showShadow)
        if eb.header then utils.ApplyTypography(eb.header, font, size, outline, showShadow) end
        if eb.headerSuffix then utils.ApplyTypography(eb.headerSuffix, font, size, outline, showShadow) end
    end
end

function ChatMod:SkinEditBox(eb, cf, idx)
    if not eb then return end
    if skinnedEditBoxes[eb] then
        self:RepositionEditBox(eb, cf)
        self:UpdateEditBoxStyle(eb)
        local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
        local bg = editBoxBackdrops[eb]
        if isInside and not (eb.HasFocus and eb:HasFocus()) then
            if bg then bg:Hide() end
            if eb.EnableMouse then eb:EnableMouse(false) end
            eb:SetAlpha(0)
        elseif not isInside then
            if bg then bg:Show() end
            if eb.EnableMouse then eb:EnableMouse(true) end
            eb:SetAlpha(1.0)
        end
        return
    end
    skinnedEditBoxes[eb] = true

    local name = cf:GetName()
    if not name then return end

    -- Strip default Blizzard textures
    local texList = {
        name .. "EditBoxLeft", name .. "EditBoxMid", name .. "EditBoxRight",
        name .. "EditBoxFocusLeft", name .. "EditBoxFocusMid", name .. "EditBoxFocusRight",
    }
    for _, texName in ipairs(texList) do
        local tex = _G[texName]
        if tex and tex.SetAlpha then tex:SetAlpha(0) end
    end
    if eb.focusLeft then eb.focusLeft:SetAlpha(0) end
    if eb.focusMid then eb.focusMid:SetAlpha(0) end
    if eb.focusRight then eb.focusRight:SetAlpha(0) end

    -- Reposition EditBox
    self:RepositionEditBox(eb, cf)

    -- Create backdrop frame behind editbox (stored in module-scoped weak table)
    local bg = editBoxBackdrops[eb]
    if not bg then
        bg = CreateFrame("Frame", nil, eb, "BackdropTemplate")
        bg:SetAllPoints(eb)
        bg:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
        bg:EnableMouse(false)
        LibRoithi.mixins:CreateBackdrop(bg)

        local cfgBg = self.db.editBoxBgColor or self.defaultSettings.editBoxBgColor
        local cfgBorder = self.db.editBoxBorderColor or self.defaultSettings.editBoxBorderColor
        bg:SetBackdropColor(cfgBg.r or 0.05, cfgBg.g or 0.05, cfgBg.b or 0.05, cfgBg.a or 1.0)
        bg:SetBackdropBorderColor(cfgBorder.r or 0.20, cfgBorder.g or 0.20, cfgBorder.b or 0.20, cfgBorder.a or 1.0)
        editBoxBackdrops[eb] = bg
    end

    -- Hook focus gained/lost for retail IM & classic focus lifecycles
    if not editBoxFocusHooked[eb] and eb.HookScript then
        editBoxFocusHooked[eb] = true
        eb:HookScript("OnEditFocusGained", function(editBox)
            if not self.IsEnabled or self:IsEnabled() then
                local b = editBoxBackdrops[editBox]
                if b then b:Show() end
                if editBox.EnableMouse then editBox:EnableMouse(true) end
                editBox:SetAlpha(1.0)
                if self.RepositionEditBox then
                    self:RepositionEditBox(editBox, cf)
                end
                self:SetChatEditBoxDisplacement(cf, true)
            end
        end)
        eb:HookScript("OnEditFocusLost", function(editBox)
            if not self.IsEnabled or self:IsEnabled() then
                local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
                if isInside then
                    local b = editBoxBackdrops[editBox]
                    if b then b:Hide() end
                    if editBox.EnableMouse then editBox:EnableMouse(false) end
                    editBox:SetAlpha(0)
                end
                self:SetChatEditBoxDisplacement(cf, false)
            end
        end)
    end

    if not editBoxShowHooked[eb] and hooksecurefunc then
        editBoxShowHooked[eb] = true
        hooksecurefunc(eb, "Show", function(editBox)
            if not self.IsEnabled or self:IsEnabled() then
                if self.RepositionEditBox then
                    self:RepositionEditBox(editBox, cf)
                end
            end
        end)
        hooksecurefunc(eb, "Hide", function(editBox)
            if not self.IsEnabled or self:IsEnabled() then
                local b = editBoxBackdrops[editBox]
                if b then b:Hide() end
                self:SetChatEditBoxDisplacement(cf, false)
            end
        end)
    end

    if eb.Deactivate and hooksecurefunc and not editBoxDeactivateHooked[eb] then
        editBoxDeactivateHooked[eb] = true
        hooksecurefunc(eb, "Deactivate", function(editBox)
            if not self.IsEnabled or self:IsEnabled() then
                local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
                if isInside then
                    local b = editBoxBackdrops[editBox]
                    if b then b:Hide() end
                    if editBox.EnableMouse then editBox:EnableMouse(false) end
                    editBox:SetAlpha(0)
                end
            end
        end)
    end

    local isInside = (self.db.editBoxPosition == "INSIDE" or self.db.editBoxPosition == nil)
    if isInside and not (eb.HasFocus and eb:HasFocus()) then
        bg:Hide()
        if eb.EnableMouse then eb:EnableMouse(false) end
        eb:SetAlpha(0)
    elseif not isInside then
        bg:Show()
        if eb.EnableMouse then eb:EnableMouse(true) end
        eb:SetAlpha(1.0)
    end

    -- Font & insets
    local font = self:GetFontPath()
    local size = self.db.fontSize or 12
    local outline = NormalizeFontFlags(self.db.fontOutline)
    local showShadow = (self.db.showFontShadow == true or self.db.fontShadow == true)
    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(eb, font, size, outline, showShadow)
    end
    eb:SetTextInsets(6, 6, 0, 0)

    -- Alt arrow key handling
    if eb.SetAltArrowKeyMode then
        eb:SetAltArrowKeyMode(false)
    end

    -- Header text styling
    if eb.header and utils and utils.ApplyTypography then
        utils.ApplyTypography(eb.header, font, size, outline, showShadow)
    end
    if eb.headerSuffix and utils and utils.ApplyTypography then
        utils.ApplyTypography(eb.headerSuffix, font, size, outline, showShadow)
    end
    -- Style Language Button
    local langBtn = _G[name .. "Language"] or eb.Language
    if langBtn then
        local ebHeight = self.db.editBoxHeight or 24
        local btnSize = math.max(16, ebHeight - 6)
        langBtn:SetSize(btnSize, btnSize)
        langBtn:ClearAllPoints()
        langBtn:SetPoint("LEFT", eb, "RIGHT", 4, 0)

        local nt = langBtn.GetNormalTexture and langBtn:GetNormalTexture()
        if nt then
            nt:ClearAllPoints()
            nt:SetAllPoints(langBtn)
            nt:SetTexCoord(0.15, 0.85, 0.15, 0.85)
        end
        local pt = langBtn.GetPushedTexture and langBtn:GetPushedTexture()
        if pt then
            pt:ClearAllPoints()
            pt:SetAllPoints(langBtn)
            pt:SetTexCoord(0.15, 0.85, 0.15, 0.85)
        end
        local ht = langBtn.GetHighlightTexture and langBtn:GetHighlightTexture()
        if ht then
            ht:ClearAllPoints()
            ht:SetAllPoints(langBtn)
            ht:SetTexCoord(0.15, 0.85, 0.15, 0.85)
        end
    end

    if idx <= 10 and not editBoxSetFocusHooked[eb] and hooksecurefunc then
        editBoxSetFocusHooked[eb] = true
        hooksecurefunc(eb, "SetFocus", function()
            local f = self:GetFontPath()
            local sz = self.db.fontSize or 12
            local out = NormalizeFontFlags(self.db.fontOutline)
            local sh = (self.db.showFontShadow == true or self.db.fontShadow == true)
            local u = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
            if eb.header and u and u.ApplyTypography then
                u.ApplyTypography(eb.header, f, sz, out, sh)
            end
            if eb.headerSuffix and u and u.ApplyTypography then
                u.ApplyTypography(eb.headerSuffix, f, sz, out, sh)
            end
        end)
    end
end

-------------------------------------------------------------------------------
-- Tab Skinning
-------------------------------------------------------------------------------
function ChatMod:UpdateTabVisuals(tab, isSelected)
    if not tab then return end
    local texs = tabTextures[tab]
    local tabName = tab.GetName and tab:GetName()
    local tabText = (texs and texs.text) or tab.Text or (tabName and _G[tabName .. "Text"])
    local cfTarget = (texs and texs.cf) or tab.chatFrame or (tabName and _G[tabName:gsub("Tab$", "")])

    local isSel = isSelected
    if isSel == nil then
        if _G.SELECTED_CHAT_FRAME and cfTarget then
            isSel = (_G.SELECTED_CHAT_FRAME == cfTarget)
        else
            isSel = (cfTarget and cfTarget:IsShown())
        end
    end

    local alpha = isSel and (self.db.tabAlphaActive or 1.0) or (self.db.tabAlphaInactive or 0.5)
    if tab.SetAlpha then tab:SetAlpha(alpha) end

    if tabText and tabText.SetTextColor then
        if isSel then
            tabText:SetTextColor(0.94, 0.96, 1.0, 1.0)
        else
            tabText:SetTextColor(0.78, 0.82, 0.87, 0.85)
        end
    end

    if texs then
        local bgColor = self.db.backgroundColor or self.defaultSettings.backgroundColor
        local borderColor = self.db.borderColor or self.defaultSettings.borderColor

        if isSel then
            -- Selected tab: ObsidianMuted surface with Cobalt top accent line
            texs.bg:SetColorTexture(0.10, 0.10, 0.10, 0.90)
            texs.top:SetHeight(2)
            texs.top:SetColorTexture(0.30, 0.60, 1.00, 1.0)
            texs.bottom:SetColorTexture(0, 0, 0, 0)
            texs.left:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.9)
            texs.right:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.9)
        else
            -- Inactive tab: subtle ObsidianSurface
            texs.bg:SetColorTexture(bgColor.r or 0.05, bgColor.g or 0.05, bgColor.b or 0.05, 0.45)
            texs.top:SetHeight(1)
            texs.top:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.5)
            texs.bottom:SetHeight(1)
            texs.bottom:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.5)
            texs.left:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.4)
            texs.right:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.4)
        end
    end
end

function ChatMod:UpdateTabFont(tab)
    if not tab then return end

    local tabName = tab.GetName and tab:GetName()
    local tabText = tab.Text or (tabName and _G[tabName .. "Text"])
    if tabText and tabText.SetFont then
        local font = self:GetFontPath()
        local size = self.db.tabFontSize or 11
        local outline = NormalizeFontFlags(self.db.fontOutline)
        local showShadow = (self.db.showFontShadow == true or self.db.fontShadow == true)
        local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
        if utils and utils.ApplyTypography then
            utils.ApplyTypography(tabText, font, size, outline, showShadow)
        end
        -- Center tabText inside tab away from the bottom edge so it doesn't collide with chat text
        if tabText.ClearAllPoints and tabText.SetPoint then
            tabText:ClearAllPoints()
            tabText:SetPoint("CENTER", tab, "CENTER", 0, 1)
        end
    end

    local tabHeight = self.db.tabHeight or 22
    if tab.SetHeight then
        tab:SetHeight(tabHeight)
    end
end

function ChatMod:UpdateAllChatTabFonts()
    if self.db.enabled == false or self.db.styleTabs == false then return end

    for i = 1, 20 do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then
            self:UpdateTabFont(tab)
        end
    end

    if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
        self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
    end
end

function ChatMod:SkinTab(tab, cf, idx)
    if not tab then return end

    if skinnedTabs[tab] then
        self:UpdateTabFont(tab)
        local isSel = (_G.SELECTED_CHAT_FRAME == cf) or (cf and cf:IsShown())
        self:UpdateTabVisuals(tab, isSel)
        return
    end
    skinnedTabs[tab] = true

    -- Strip default tab textures
    local regions = { tab:GetRegions() }
    for _, region in ipairs(regions) do
        if region and region:GetObjectType() == "Texture" then
            if region.SetTexture then
                region:SetTexture("")
            end
        end
    end

    local tabName = tab.GetName and tab:GetName()
    local tabText = tab.Text or (tabName and _G[tabName .. "Text"])

    -- Tab background and border textures
    if not tabTextures[tab] and tab.CreateTexture then
        local bg = tab:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
        bg:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)

        local top = tab:CreateTexture(nil, "BACKGROUND", nil, -7)
        top:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
        top:SetHeight(1)

        local bottom = tab:CreateTexture(nil, "BACKGROUND", nil, -7)
        bottom:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        bottom:SetHeight(1)

        local left = tab:CreateTexture(nil, "BACKGROUND", nil, -7)
        left:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
        left:SetWidth(1)

        local right = tab:CreateTexture(nil, "BACKGROUND", nil, -7)
        right:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
        right:SetWidth(1)

        tabTextures[tab] = { bg = bg, top = top, bottom = bottom, left = left, right = right, text = tabText, cf = cf }
    end

    -- Apply font and tab height
    self:UpdateTabFont(tab)

    -- Tab hover hooks (idempotent per-tab guard)
    if tab.HookScript and not tabHoverHooked[tab] then
        tabHoverHooked[tab] = true
        tab:HookScript("OnEnter", function()
            self:UpdateTabVisuals(tab, true)
        end)
        tab:HookScript("OnLeave", function()
            local cfTarget = cf or (tabName and _G[tabName:gsub("Tab$", "")])
            local isSel = (_G.SELECTED_CHAT_FRAME == cfTarget) or (cfTarget and cfTarget:IsShown())
            self:UpdateTabVisuals(tab, isSel)
        end)
    end

    -- Enable mousewheel on every tab button for ubiquitous tab cycling across all heights
    if tab.EnableMouseWheel then
        tab:EnableMouseWheel(true)
    end
    if tab.HookScript and not wheelHookedFrames[tab] then
        wheelHookedFrames[tab] = true
        tab:HookScript("OnMouseWheel", function(_, delta)
            self:OnTabMouseWheel(delta)
        end)
    end

    local isInitSel = (_G.SELECTED_CHAT_FRAME == cf) or (cf and cf:IsShown())
    self:UpdateTabVisuals(tab, isInitSel)

    if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
        self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
    end
end

function ChatMod:UpdateAllTabVisuals()
    if self.db.enabled == false or self.db.styleTabs == false then return end
    local dock = _G.GENERAL_CHAT_DOCK
    local selFrame = dock and _G.FCFDock_GetSelectedWindow and _G.FCFDock_GetSelectedWindow(dock)

    for i = 1, 20 do
        local cf = _G["ChatFrame" .. i]
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab and cf then
            local isSel = (not cf.isDocked) or (selFrame and cf == selFrame) or (cf == _G.SELECTED_CHAT_FRAME) or (cf.IsShown and cf:IsShown())
            self:UpdateTabVisuals(tab, isSel)
        end
    end
end

function ChatMod:OnTabMouseWheel(delta)
    if self.db.enabled == false or self.db.styleTabs == false then return end
    local dock = _G.GENERAL_CHAT_DOCK
    if not dock or not dock.scrollFrame then return end

    local scrollFrame = dock.scrollFrame
    local scrollChild = scrollFrame.GetScrollChild and scrollFrame:GetScrollChild()
    if not scrollChild then return end

    local isSecretFn = ns.Utils and ns.Utils.IsSecret
    local visibleWidth = (scrollFrame.GetWidth and scrollFrame:GetWidth()) or 0
    local totalWidth = (scrollChild.GetWidth and scrollChild:GetWidth()) or 0
    if isSecretFn and (isSecretFn(visibleWidth) or isSecretFn(totalWidth)) then return end
    local maxScroll = math.max(0, totalWidth - visibleWidth)
    if maxScroll <= 0 then return end

    local curScroll = (scrollFrame.GetHorizontalScroll and scrollFrame:GetHorizontalScroll()) or 0
    if isSecretFn and isSecretFn(curScroll) then return end
    local step = 35

    local newScroll
    if delta > 0 then
        newScroll = math.max(0, curScroll - step)
    else
        newScroll = math.min(maxScroll, curScroll + step)
    end

    if scrollFrame.SetHorizontalScroll then
        scrollFrame:SetHorizontalScroll(newScroll)
    end
end

function ChatMod:ScrollToSelectedTab(dock)
    if self.db.enabled == false or self.db.styleTabs == false then return end
    dock = dock or _G.GENERAL_CHAT_DOCK
    if not dock or not dock.scrollFrame then return end

    local scrollFrame = dock.scrollFrame
    local scrollChild = scrollFrame.GetScrollChild and scrollFrame:GetScrollChild()
    if not scrollChild then return end

    local isSecretFn = ns.Utils and ns.Utils.IsSecret
    local childWidth = (scrollChild.GetWidth and scrollChild:GetWidth()) or 0
    local frameWidth = (scrollFrame.GetWidth and scrollFrame:GetWidth()) or 0
    local curScroll = (scrollFrame.GetHorizontalScroll and scrollFrame:GetHorizontalScroll()) or 0
    if isSecretFn and (isSecretFn(childWidth) or isSecretFn(frameWidth) or isSecretFn(curScroll)) then return end
    local maxScroll = math.max(0, childWidth - frameWidth)

    local selFrame = (_G.FCFDock_GetSelectedWindow and _G.FCFDock_GetSelectedWindow(dock)) or dock.selected
    if not selFrame then
        if curScroll > maxScroll and scrollFrame.SetHorizontalScroll then
            scrollFrame:SetHorizontalScroll(maxScroll)
        end
        return
    end

    local cfName = selFrame.GetName and selFrame:GetName()
    local selTab = cfName and _G[cfName .. "Tab"]
    if not selTab or not selTab:IsShown() then
        if curScroll > maxScroll and scrollFrame.SetHorizontalScroll then
            scrollFrame:SetHorizontalScroll(maxScroll)
        end
        return
    end

    local tabLeft = selTab.GetLeft and selTab:GetLeft()
    local tabRight = selTab.GetRight and selTab:GetRight()
    local frameLeft = scrollFrame.GetLeft and scrollFrame:GetLeft()
    local frameRight = scrollFrame.GetRight and scrollFrame:GetRight()
    if isSecretFn and (isSecretFn(tabLeft) or isSecretFn(tabRight) or isSecretFn(frameLeft) or isSecretFn(frameRight)) then
        return
    end

    if tabLeft and frameLeft and tabRight and frameRight and scrollFrame.SetHorizontalScroll then
        if tabLeft < frameLeft then
            local diff = frameLeft - tabLeft
            scrollFrame:SetHorizontalScroll(math.max(0, curScroll - diff))
        elseif tabRight > frameRight then
            local diff = tabRight - frameRight
            scrollFrame:SetHorizontalScroll(math.min(maxScroll, curScroll + diff))
        elseif curScroll > maxScroll then
            scrollFrame:SetHorizontalScroll(maxScroll)
        end
    elseif curScroll > maxScroll and scrollFrame.SetHorizontalScroll then
        scrollFrame:SetHorizontalScroll(maxScroll)
    end
end

function ChatMod:UpdateNewTabButton(dock, lastTab)
    dock = dock or _G.GENERAL_CHAT_DOCK
    if not dock then return end

    if self.db.showNewTabButton == false or self.db.styleTabs == false or not self.db.enabled then
        if self.newTabBtn then
            self.newTabBtn:Hide()
        end
        return
    end

    local tabHeight = self.db.tabHeight or 22
    local btnWidth = 18
    local bgColor = self.db.backgroundColor or self.defaultSettings.backgroundColor
    local borderColor = self.db.borderColor or self.defaultSettings.borderColor

    if not self.newTabBtn then
        local btn = CreateFrame("Button", "RoithiChatNewTabButton", dock)
        btn:SetSize(btnWidth, tabHeight)
        if btn.EnableMouseWheel then btn:EnableMouseWheel(true) end
        if btn.SetScript then
            btn:SetScript("OnMouseWheel", function(_, delta)
                self:OnTabMouseWheel(delta)
            end)
        end

        local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        bg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        bg:SetColorTexture(bgColor.r or 0.05, bgColor.g or 0.05, bgColor.b or 0.05, 0.45)
        btn.roithiBg = bg

        local top = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        top:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
        top:SetHeight(1)
        top:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.5)
        btn.roithiTop = top

        local bottom = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        bottom:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        bottom:SetHeight(1)
        bottom:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.5)
        btn.roithiBottom = bottom

        local left = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        left:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        left:SetWidth(1)
        left:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.4)
        btn.roithiLeft = left

        local right = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        right:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        right:SetWidth(1)
        right:SetColorTexture(borderColor.r or 0.20, borderColor.g or 0.20, borderColor.b or 0.20, 0.4)
        btn.roithiRight = right

        -- Razor-sharp geometric vector crossbars
        local hBar = btn:CreateTexture(nil, "ARTWORK")
        hBar:SetSize(8, 2)
        hBar:SetPoint("CENTER", btn, "CENTER", 0, 0)
        hBar:SetColorTexture(0.78, 0.82, 0.87, 0.85)
        btn.roithiHBar = hBar

        local vBar = btn:CreateTexture(nil, "ARTWORK")
        vBar:SetSize(2, 8)
        vBar:SetPoint("CENTER", btn, "CENTER", 0, 0)
        vBar:SetColorTexture(0.78, 0.82, 0.87, 0.85)
        btn.roithiVBar = vBar

        btn:SetScript("OnEnter", function(b)
            if b.roithiBg then b.roithiBg:SetColorTexture(0.10, 0.10, 0.10, 0.90) end
            if b.roithiTop then b.roithiTop:SetColorTexture(1.0, 0.82, 0.0, 1.0) b.roithiTop:SetHeight(2) end
            if b.roithiHBar then b.roithiHBar:SetColorTexture(1.0, 0.82, 0.0, 1.0) end
            if b.roithiVBar then b.roithiVBar:SetColorTexture(1.0, 0.82, 0.0, 1.0) end
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(b, "ANCHOR_TOP")
                _G.GameTooltip:SetText(L["Create New Chat Tab"] or "Create New Chat Tab", 1, 1, 1)
                _G.GameTooltip:AddLine(L["Click to create and name a new chat window."] or "Click to create and name a new chat window.", 0.8, 0.8, 0.8)
                _G.GameTooltip:Show()
            end
        end)
        btn:SetScript("OnLeave", function(b)
            local curBg = ChatMod.db.backgroundColor or ChatMod.defaultSettings.backgroundColor
            local curBorder = ChatMod.db.borderColor or ChatMod.defaultSettings.borderColor
            if b.roithiBg then b.roithiBg:SetColorTexture(curBg.r or 0.05, curBg.g or 0.05, curBg.b or 0.05, 0.45) end
            if b.roithiTop then b.roithiTop:SetColorTexture(curBorder.r or 0.20, curBorder.g or 0.20, curBorder.b or 0.20, 0.5) b.roithiTop:SetHeight(1) end
            if b.roithiHBar then b.roithiHBar:SetColorTexture(0.78, 0.82, 0.87, 0.85) end
            if b.roithiVBar then b.roithiVBar:SetColorTexture(0.78, 0.82, 0.87, 0.85) end
            if _G.GameTooltip and _G.GameTooltip.Hide then _G.GameTooltip:Hide() end
        end)
        btn:SetScript("OnClick", function()
            if _G.FCF_NewChatWindow then
                _G.FCF_NewChatWindow()
            elseif _G.StaticPopup_Show then
                _G.StaticPopup_Show("NAME_CHAT")
            end
        end)

        self.newTabBtn = btn
    end

    local scrollChild = dock.scrollFrame and dock.scrollFrame.GetScrollChild and dock.scrollFrame:GetScrollChild()
    local btn = self.newTabBtn
    if scrollChild then
        btn:SetParent(scrollChild)
    else
        btn:SetParent(dock)
    end
    btn:SetSize(btnWidth, tabHeight)
    btn:Show()
    btn:ClearAllPoints()
    if lastTab then
        btn:SetPoint("TOPLEFT", lastTab, "TOPRIGHT", 0, 0)
        btn:SetPoint("BOTTOMLEFT", lastTab, "BOTTOMRIGHT", 0, 0)
    elseif scrollChild then
        btn:SetPoint("TOPLEFT", scrollChild, "BOTTOMLEFT", 0, tabHeight)
        btn:SetPoint("BOTTOMLEFT", scrollChild, "BOTTOMLEFT", 0, 0)
    else
        btn:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 0, 0)
    end
end

function ChatMod:AutoFitChatTabs(dock)
    if self.db.enabled == false or self.db.styleTabs == false then return end
    dock = dock or _G.GENERAL_CHAT_DOCK
    if not dock or not dock.DOCKED_CHAT_FRAMES then return end

    local tabHeight = self.db.tabHeight or 22
    if dock.SetHeight then
        dock:SetHeight(tabHeight + 4)
    end

    local scrollFrame = dock.scrollFrame
    local scrollChild = scrollFrame and scrollFrame.GetScrollChild and scrollFrame:GetScrollChild()

    local lastStaticTab = nil
    local lastDynamicTab = nil
    local totalDynamicWidth = 0

    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown()
    local isSecretFn = ns.Utils and ns.Utils.IsSecret

    for idx, chatFrame in ipairs(dock.DOCKED_CHAT_FRAMES) do
        local cfName = chatFrame.GetName and chatFrame:GetName()
        local chatTab = cfName and _G[cfName .. "Tab"]

        -- On-demand skinning for newly created or unskinned tabs/frames (deferred in combat to avoid FCF_OpenTemporaryWindow taint)
        if not inCombat then
            if chatTab and not skinnedTabs[chatTab] then
                self:SkinTab(chatTab, chatFrame, idx)
            end
            if chatFrame and not skinnedFrames[chatFrame] then
                self:SkinChatFrame(chatFrame, idx)
            end
        end

        if chatTab then
            local fullWidth = 80
            local tabText = chatTab.Text or (cfName and _G[cfName .. "TabText"])
            if tabText then
                if tabText.SetWidth then
                    tabText:SetWidth(0)
                end
                local strWidth = (tabText.GetStringWidth and tabText:GetStringWidth()) or 0
                local isSecretWidth = (isSecretFn and isSecretFn(strWidth)) or type(strWidth) ~= "number"
                if isSecretWidth then
                    fullWidth = 80
                    if tabText.SetWidth then
                        tabText:SetWidth(68)
                    end
                else
                    fullWidth = math.max(36, math.ceil(strWidth) + 12)
                    if tabText.SetWidth then
                        tabText:SetWidth(strWidth + 2)
                    end
                end
                if chatTab.SetWidth then
                    chatTab:SetWidth(fullWidth)
                end
                if tabText.ClearAllPoints and tabText.SetPoint then
                    tabText:ClearAllPoints()
                    tabText:SetPoint("CENTER", chatTab, "CENTER", 0, 1)
                end
            end
            if chatTab.SetHeight then
                chatTab:SetHeight(tabHeight)
            end

            chatTab:ClearAllPoints()
            if chatFrame.isStaticDocked then
                -- Static tab parented to dock
                chatTab:SetParent(dock)
                if lastStaticTab then
                    chatTab:SetPoint("TOPLEFT", lastStaticTab, "TOPRIGHT", 0, 0)
                    chatTab:SetPoint("BOTTOMLEFT", lastStaticTab, "BOTTOMRIGHT", 0, 0)
                else
                    chatTab:SetPoint("TOPLEFT", dock, "BOTTOMLEFT", 0, tabHeight)
                    chatTab:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 0, 0)
                end
                lastStaticTab = chatTab
            else
                -- Dynamic tab parented to scrollChild
                if scrollChild then
                    chatTab:SetParent(scrollChild)
                end
                if lastDynamicTab then
                    chatTab:SetPoint("TOPLEFT", lastDynamicTab, "TOPRIGHT", 0, 0)
                    chatTab:SetPoint("BOTTOMLEFT", lastDynamicTab, "BOTTOMRIGHT", 0, 0)
                elseif scrollChild then
                    chatTab:SetPoint("TOPLEFT", scrollChild, "BOTTOMLEFT", 0, tabHeight)
                    chatTab:SetPoint("BOTTOMLEFT", scrollChild, "BOTTOMLEFT", 0, 0)
                else
                    chatTab:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 0, 0)
                end
                lastDynamicTab = chatTab
                local curTabW = chatTab.GetWidth and chatTab:GetWidth()
                if curTabW and not (isSecretFn and isSecretFn(curTabW)) and type(curTabW) == "number" then
                    totalDynamicWidth = totalDynamicWidth + curTabW
                else
                    totalDynamicWidth = totalDynamicWidth + fullWidth
                end
            end
        end
    end

    -- Anchor dock.scrollFrame to right edge of lastStaticTab (or dock left if no static tabs)
    if scrollFrame and scrollFrame.ClearAllPoints and scrollFrame.SetPoint then
        scrollFrame:ClearAllPoints()

        local pos = self.db.buttonDockPosition or "INSIDE_TOP_RIGHT"
        local dockW = (self.buttonDock and self.buttonDock.GetWidth and self.buttonDock:GetWidth()) or 0
        if pos == "INSIDE_TOP_RIGHT" and self.buttonDock and self.buttonDock:IsShown() and dockW > 0 then
            scrollFrame:SetPoint("RIGHT", self.buttonDock, "LEFT", -5, 0)
        else
            scrollFrame:SetPoint("RIGHT", dock, "RIGHT", -5, 0)
        end

        if lastStaticTab then
            scrollFrame:SetPoint("TOPLEFT", lastStaticTab, "TOPRIGHT", 0, 0)
            scrollFrame:SetPoint("BOTTOMLEFT", lastStaticTab, "BOTTOMRIGHT", 0, 0)
        else
            scrollFrame:SetPoint("TOPLEFT", dock, "BOTTOMLEFT", 0, tabHeight)
            scrollFrame:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 0, 0)
        end
        if scrollFrame.SetHeight then
            scrollFrame:SetHeight(tabHeight)
        end
    end

    if scrollChild and scrollChild.SetHeight then
        scrollChild:SetHeight(tabHeight)
    end

    -- Update New Tab (+) button immediately after last dynamic tab (or at scrollChild origin)
    self:UpdateNewTabButton(dock, lastDynamicTab)
    if self.newTabBtn and self.newTabBtn.IsShown and self.newTabBtn:IsShown() then
        totalDynamicWidth = totalDynamicWidth + (self.newTabBtn.GetWidth and self.newTabBtn:GetWidth() or 18)
    end

    if scrollChild and scrollChild.SetWidth then
        scrollChild:SetWidth(math.max(1, totalDynamicWidth + 10))
    end

    -- Hide Blizzard native overflowButton if present
    if dock.overflowButton and dock.overflowButton.Hide then
        dock.overflowButton:Hide()
    end
end

local function ApplyBlizzardSetting(variable, value)
    if _G.Settings and _G.Settings.SetValue and (not _G.Settings.GetSetting or _G.Settings.GetSetting(variable)) then
        ns.Utils.SafeCall(_G.Settings.SetValue, variable, value)
    end
end

function ChatMod:ApplyWhisperMode()
    local mode = self.db.whisperMode or "inline"
    local setCVar = _G.SetCVar or (_G.C_CVar and _G.C_CVar.SetCVar)
    if setCVar then
        ns.Utils.SafeCall(setCVar, "whisperMode", mode)
    end
    ApplyBlizzardSetting("whisperMode", mode)
end

-------------------------------------------------------------------------------
-- Timestamps & Button Dock
-------------------------------------------------------------------------------
function ChatMod:ApplyTimestampFormat()
    local fmt = self.db.timestampFormat or "%H:%M "
    if fmt == "" then fmt = "none" end

    -- Primary: Settings framework (only when setting variable is registered by Blizzard UI)
    -- This is the path ChatFrameUtil.GetTimestampFormat() reads from.
    ApplyBlizzardSetting("showTimestamps", fmt)

    -- Fallback: direct CVar write (takes effect if Settings framework not yet registered)
    local setCVar = _G.SetCVar or (_G.C_CVar and _G.C_CVar.SetCVar)
    if setCVar then
        ns.Utils.SafeCall(setCVar, "showTimestamps", fmt)
    end
end

function ChatMod:UpdateButtonsDock()
    if isUpdatingButtonsDock then return end
    local cf1 = _G.ChatFrame1
    if not cf1 then return end

    local pos = self.db.buttonDockPosition or "INSIDE_TOP_RIGHT"
    if pos == "HIDDEN" or not self.db.enabled then
        if self.buttonDock then
            self.buttonDock:Hide()
        end
        if self.HideBlizzardChrome then
            self:HideBlizzardChrome()
        end
        return
    end

    if not self.buttonDock then
        local dock = CreateFrame("Frame", "RoithiChatButtonDock", UIParent)
        dock:SetFrameStrata("MEDIUM")
        dock:SetFrameLevel(cf1:GetFrameLevel() + 10)
        self.buttonDock = dock
    end
    if self.scrollBtn and self.scrollBtn.Hide then
        self.scrollBtn:Hide()
    end

    local dock = self.buttonDock

    if not self.copyBtn then
        local copyBtn = CreateFrame("Button", "RoithiChatCopyButton", dock)
        if copyBtn.SetSize then copyBtn:SetSize(20, 20) end
        if copyBtn.SetNormalTexture then copyBtn:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up") end
        if copyBtn.SetPushedTexture then copyBtn:SetPushedTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Down") end
        if copyBtn.SetHighlightTexture then copyBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight") end
        if copyBtn.SetScript then
            copyBtn:SetScript("OnClick", function()
                local cf = _G.SELECTED_CHAT_FRAME or _G.ChatFrame1
                self:OpenChatCopyWindow(cf)
            end)
            copyBtn:SetScript("OnEnter", function(btn)
                if _G.GameTooltip then
                    _G.GameTooltip:SetOwner(btn, "ANCHOR_TOP")
                    _G.GameTooltip:SetText(L["Copy Chat"] or "Copy Chat", 1, 1, 1)
                    _G.GameTooltip:AddLine(L["Click to open copyable chat window."] or "Click to open copyable chat window.", 0.8, 0.8, 0.8)
                    _G.GameTooltip:Show()
                end
            end)
            copyBtn:SetScript("OnLeave", function()
                if _G.GameTooltip and _G.GameTooltip.Hide then
                    _G.GameTooltip:Hide()
                end
            end)
        end
        self.copyBtn = copyBtn
    end

    -- Ensure copyBtn textures are active and visible
    if self.copyBtn then
        if self.copyBtn.SetNormalTexture then
            self.copyBtn:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
            local nt = self.copyBtn:GetNormalTexture()
            if nt and nt.SetAlpha then nt:SetAlpha(1) end
        end
        if self.copyBtn.SetPushedTexture then
            self.copyBtn:SetPushedTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Down")
            local pt = self.copyBtn:GetPushedTexture()
            if pt and pt.SetAlpha then pt:SetAlpha(1) end
        end
    end

    local voiceLoggedIn = false
    if _G.C_VoiceChat and _G.C_VoiceChat.IsLoggedIn then
        local ok, loggedIn = ns.Utils.SafeCall(_G.C_VoiceChat.IsLoggedIn)
        voiceLoggedIn = ok and (loggedIn == true)
    end

    local activeButtons = {}
    local function AddActiveButton(btn)
        if btn then
            table.insert(activeButtons, btn)
        end
    end

    AddActiveButton(_G.ChatFrameChannelButton)
    AddActiveButton(_G.ChatFrameMenuButton)
    AddActiveButton(self.copyBtn)
    AddActiveButton(_G.QuickJoinToastButton)

    if voiceLoggedIn then
        AddActiveButton(_G.ChatFrameToggleVoiceDeafenButton)
        AddActiveButton(_G.ChatFrameToggleVoiceMuteButton)
    else
        if _G.ChatFrameToggleVoiceDeafenButton and _G.ChatFrameToggleVoiceDeafenButton.Hide then
            _G.ChatFrameToggleVoiceDeafenButton:Hide()
        end
        if _G.ChatFrameToggleVoiceMuteButton and _G.ChatFrameToggleVoiceMuteButton.Hide then
            _G.ChatFrameToggleVoiceMuteButton:Hide()
        end
    end

    local numBtns = #activeButtons
    local totalDockWidth = (numBtns > 0) and (numBtns * 20 + (numBtns - 1) * 2) or 0
    local tabH = (self.db.styleTabs ~= false) and (self.db.tabHeight or 22) or 22

    if numBtns == 0 then
        dock:Hide()
        if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
            self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
        end
        return
    end

    dock:SetFrameStrata("HIGH")
    dock:SetFrameLevel(300)
    dock:Show()
    dock:ClearAllPoints()

    local isOutside = (pos == "OUTSIDE_LEFT")
    local isTopLeft = (pos == "INSIDE_TOP_LEFT")
    local isAbove = (pos == "ABOVE_CHAT")

    if isOutside then
        dock:SetPoint("TOPRIGHT", cf1, "TOPLEFT", -4, 0)
        dock:SetSize(22, math.max(1, totalDockWidth))
    elseif isTopLeft then
        dock:SetPoint("TOPLEFT", cf1, "TOPLEFT", 4, -2)
        dock:SetSize(math.max(1, totalDockWidth), tabH)
    elseif isAbove then
        local fps = _G.ForeverPlus and _G.ForeverPlusChatSearch
        if fps and fps:IsShown() then
            dock:SetPoint("BOTTOMRIGHT", fps, "TOPRIGHT", 0, 4)
        elseif self.bgPanel and self.bgPanel:IsShown() then
            dock:SetPoint("BOTTOMRIGHT", self.bgPanel, "TOPRIGHT", 0, 4)
        else
            dock:SetPoint("BOTTOMRIGHT", cf1, "TOPRIGHT", -2, 4)
        end
        dock:SetSize(math.max(1, totalDockWidth), tabH)
    else -- "INSIDE_TOP_RIGHT" (Default)
        local fps = _G.ForeverPlus and _G.ForeverPlusChatSearch
        if fps and fps:IsShown() then
            dock:SetPoint("BOTTOMRIGHT", fps, "TOPRIGHT", 0, 4)
        else
            dock:SetPoint("BOTTOMRIGHT", cf1, "TOPRIGHT", 0, 2)
        end
        dock:SetSize(math.max(1, totalDockWidth), tabH)
    end

    -- Ensure fallback atlases if channel or voice buttons exist
    local channelBtn = _G.ChatFrameChannelButton
    if channelBtn and channelBtn.Icon then
        local atlas = (channelBtn.Icon.GetAtlas and channelBtn.Icon:GetAtlas()) or ""
        if atlas == "" and channelBtn.Icon.SetAtlas then
            channelBtn.Icon:SetAtlas("chatframe-button-icon-voicechat")
        end
        channelBtn.Icon:Show()
        channelBtn.Icon:SetAlpha(1)
    end

    local deafenBtn = _G.ChatFrameToggleVoiceDeafenButton
    if deafenBtn and deafenBtn.Icon then
        local atlas = (deafenBtn.Icon.GetAtlas and deafenBtn.Icon:GetAtlas()) or ""
        if atlas == "" and deafenBtn.Icon.SetAtlas then
            deafenBtn.Icon:SetAtlas("chatframe-button-icon-speaker-on")
        end
        deafenBtn.Icon:Show()
        deafenBtn.Icon:SetAlpha(1)
    end

    local muteBtn = _G.ChatFrameToggleVoiceMuteButton
    if muteBtn and muteBtn.Icon then
        local atlas = (muteBtn.Icon.GetAtlas and muteBtn.Icon:GetAtlas()) or ""
        if atlas == "" and muteBtn.Icon.SetAtlas then
            muteBtn.Icon:SetAtlas("chatframe-button-icon-mic-on")
        end
        muteBtn.Icon:Show()
        muteBtn.Icon:SetAlpha(1)
    end

    local function StripChatButtonBorder(btn)
        if not btn then return end
        if btn == self.copyBtn then return end

        -- 1. ChatFrameMenuButton (Speech bubble / chat menu button)
        if btn == _G.ChatFrameMenuButton then
            if btn.Icon then
                btn.Icon:Hide()
                btn.Icon:SetTexture(nil)
                btn.Icon:ClearAllPoints()
                btn.Icon:SetSize(0.001, 0.001)
            end

            local function ApplyMenuButtonTextures(b)
                local nt = b.GetNormalTexture and b:GetNormalTexture()
                if nt then
                    nt:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
                    nt:SetTexCoord(0.28, 0.72, 0.28, 0.72)
                    nt:ClearAllPoints()
                    nt:SetAllPoints(b)
                    nt:SetAlpha(1)
                end
                local pt = b.GetPushedTexture and b:GetPushedTexture()
                if pt then
                    pt:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Down")
                    pt:SetTexCoord(0.28, 0.72, 0.28, 0.72)
                    pt:ClearAllPoints()
                    pt:SetAllPoints(b)
                    pt:SetAlpha(1)
                end
                local dt = b.GetDisabledTexture and b:GetDisabledTexture()
                if dt then
                    dt:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Disabled")
                    dt:SetTexCoord(0.28, 0.72, 0.28, 0.72)
                    dt:ClearAllPoints()
                    dt:SetAllPoints(b)
                end
            end

            ApplyMenuButtonTextures(btn)

            if not GetChatFrameState(btn).menuHooked then
                GetChatFrameState(btn).menuHooked = true
                local isApplying = false
                if _G.hooksecurefunc and btn.SetNormalTexture then
                    _G.hooksecurefunc(btn, "SetNormalTexture", function(b)
                        if not ChatMod:IsEnabled() or isApplying then return end
                        isApplying = true
                        ApplyMenuButtonTextures(b)
                        isApplying = false
                    end)
                end
                if _G.hooksecurefunc and btn.SetPushedTexture then
                    _G.hooksecurefunc(btn, "SetPushedTexture", function(b)
                        if not ChatMod:IsEnabled() or isApplying then return end
                        isApplying = true
                        ApplyMenuButtonTextures(b)
                        isApplying = false
                    end)
                end
            end

            if btn.SetHighlightTexture then
                btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
            end
            return
        end

        -- 2. QuickJoinToastButton (Friends list button)
        if btn == _G.QuickJoinToastButton then
            if btn.FriendsButton then
                btn.FriendsButton:ClearAllPoints()
                btn.FriendsButton:SetAllPoints(btn)
                if not GetChatFrameState(btn).friendsHooked then
                    GetChatFrameState(btn).friendsHooked = true
                    local settingFriendsAtlas = false
                    if _G.hooksecurefunc and btn.FriendsButton.SetAtlas then
                        _G.hooksecurefunc(btn.FriendsButton, "SetAtlas", function(tex, atlas)
                            if settingFriendsAtlas then return end
                            if atlas == "quickjoin-button-friendslist-up" or atlas == "quickjoin-button-friendslist-down" then
                                settingFriendsAtlas = true
                                tex:SetAtlas("friends-icon-tab-friends")
                                settingFriendsAtlas = false
                            end
                        end)
                    end
                end
                if btn.FriendsButton.SetAtlas then
                    btn.FriendsButton:SetAtlas("friends-icon-tab-friends")
                end
                btn.FriendsButton:Show()
            end
            if btn.QueueButton then
                btn.QueueButton:ClearAllPoints()
                btn.QueueButton:SetAllPoints(btn)
            end
            if btn.FriendCount then
                btn.FriendCount:ClearAllPoints()
                btn.FriendCount:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
                btn.FriendCount:Show()
            end
            local nt = btn.GetNormalTexture and btn:GetNormalTexture()
            if nt then if nt.SetTexture then nt:SetTexture("") end if nt.SetAlpha then nt:SetAlpha(0) end end
            local pt = btn.GetPushedTexture and btn:GetPushedTexture()
            if pt then if pt.SetTexture then pt:SetTexture("") end if pt.SetAlpha then pt:SetAlpha(0) end end
            if btn.SetHighlightTexture then
                btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
            end
            return
        end

        -- 3. Voice Toggle Buttons with btn.Icon
        if btn.Icon then
            local nt = btn.GetNormalTexture and btn:GetNormalTexture()
            if nt then
                if nt.SetTexture then nt:SetTexture("") end
                if nt.SetAlpha then nt:SetAlpha(0) end
            end
            local pt = btn.GetPushedTexture and btn:GetPushedTexture()
            if pt then
                if pt.SetTexture then pt:SetTexture("") end
                if pt.SetAlpha then pt:SetAlpha(0) end
            end
            local dt = btn.GetDisabledTexture and btn:GetDisabledTexture()
            if dt then
                if dt.SetTexture then dt:SetTexture("") end
                if dt.SetAlpha then dt:SetAlpha(0) end
            end

            if not GetChatFrameState(btn).borderStripped then
                GetChatFrameState(btn).borderStripped = true
                if _G.hooksecurefunc and btn.SetNormalTexture then
                    _G.hooksecurefunc(btn, "SetNormalTexture", function(b)
                        if not ChatMod:IsEnabled() then return end
                        local bnt = b:GetNormalTexture()
                        if bnt and bnt.GetAlpha and bnt:GetAlpha() > 0 then
                            if bnt.SetTexture then bnt:SetTexture("") end
                            if bnt.SetAlpha then bnt:SetAlpha(0) end
                        end
                    end)
                end
                if _G.hooksecurefunc and btn.SetPushedTexture then
                    _G.hooksecurefunc(btn, "SetPushedTexture", function(b)
                        if not ChatMod:IsEnabled() then return end
                        local bpt = b:GetPushedTexture()
                        if bpt and bpt.GetAlpha and bpt:GetAlpha() > 0 then
                            if bpt.SetTexture then bpt:SetTexture("") end
                            if bpt.SetAlpha then bpt:SetAlpha(0) end
                        end
                    end)
                end
            end

            btn.Icon:ClearAllPoints()
            btn.Icon:SetAllPoints(btn)
            btn.Icon:Show()
            btn.Icon:SetAlpha(1)

            local currentAtlas = (btn.Icon.GetAtlas and btn.Icon:GetAtlas()) or ""
            if currentAtlas == "" and btn.Icon.SetAtlas then
                if btn == _G.ChatFrameChannelButton then
                    btn.Icon:SetAtlas("chatframe-button-icon-voicechat")
                elseif btn == _G.ChatFrameToggleVoiceDeafenButton then
                    btn.Icon:SetAtlas("chatframe-button-icon-speaker-on")
                elseif btn == _G.ChatFrameToggleVoiceMuteButton then
                    btn.Icon:SetAtlas("chatframe-button-icon-mic-on")
                end
            end
        else
            -- 4. Classic buttons without btn.Icon: keep NormalTexture with cropped border
            local nt = btn.GetNormalTexture and btn:GetNormalTexture()
            if nt then
                nt:SetAlpha(1)
                nt:SetTexCoord(0.18, 0.82, 0.18, 0.82)
                nt:ClearAllPoints()
                nt:SetAllPoints(btn)
            end
            local pt = btn.GetPushedTexture and btn:GetPushedTexture()
            if pt then
                pt:SetAlpha(1)
                pt:SetTexCoord(0.18, 0.82, 0.18, 0.82)
                pt:ClearAllPoints()
                pt:SetAllPoints(btn)
            end
        end

        if btn.SetHighlightTexture then
            btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
        end
    end

    local prevBtn = nil
    isUpdatingButtonsDock = true
    for _, btn in ipairs(activeButtons) do
        StripChatButtonBorder(btn)
        btn:SetParent(dock)
        btn:SetFrameStrata("HIGH")
        btn:SetFrameLevel(310)
        btn:Show()
        btn:SetAlpha(1)
        btn:ClearAllPoints()
        btn:SetSize(20, 20)
        if not prevBtn then
            if isTopLeft then
                btn:SetPoint("TOPLEFT", dock, "TOPLEFT", 0, 0)
            else
                btn:SetPoint("TOPRIGHT", dock, "TOPRIGHT", 0, 0)
            end
        else
            if isOutside then
                btn:SetPoint("TOP", prevBtn, "BOTTOM", 0, -2)
            elseif isTopLeft then
                btn:SetPoint("LEFT", prevBtn, "RIGHT", 2, 0)
            else
                btn:SetPoint("RIGHT", prevBtn, "LEFT", -2, 0)
            end
        end
        prevBtn = btn

        if not GetChatFrameState(btn).dockHooked and hooksecurefunc then
            GetChatFrameState(btn).dockHooked = true
            hooksecurefunc(btn, "SetPoint", function(b, _, relTo)
                if isUpdatingButtonsDock then return end
                if ChatMod.IsEnabled and not ChatMod:IsEnabled() then return end
                if ChatMod.db and ChatMod.db.enabled ~= false and ChatMod.db.buttonDockPosition ~= "HIDDEN" and ChatMod.buttonDock then
                    local isForeignParent = (b:GetParent() ~= ChatMod.buttonDock)
                    local isForeignAnchor = (relTo ~= ChatMod.buttonDock and (type(relTo) ~= "table" or relTo:GetParent() ~= ChatMod.buttonDock))
                    if isForeignParent or isForeignAnchor then
                        ChatMod:UpdateButtonsDock()
                    end
                end
            end)
        end
    end
    isUpdatingButtonsDock = false

    local chatAlert = _G.ChatAlertFrame
    if chatAlert and chatAlert.UpdateAnchors and not GetChatFrameState(chatAlert).updateAnchorsHooked and hooksecurefunc then
        GetChatFrameState(chatAlert).updateAnchorsHooked = true
        hooksecurefunc(chatAlert, "UpdateAnchors", function()
            if isUpdatingButtonsDock then return end
            if ChatMod.IsEnabled and not ChatMod:IsEnabled() then return end
            if ChatMod.db and ChatMod.db.enabled ~= false and ChatMod.db.buttonDockPosition ~= "HIDDEN" and ChatMod.buttonDock then
                ChatMod:UpdateButtonsDock()
            end
        end)
    end

    local qjBtn = _G.QuickJoinToastButton
    if qjBtn then
        if not GetChatFrameState(qjBtn).hideHooked and qjBtn.HookScript then
            GetChatFrameState(qjBtn).hideHooked = true
            qjBtn:HookScript("OnHide", function(b)
                if isUpdatingButtonsDock then return end
                if ChatMod.IsEnabled and not ChatMod:IsEnabled() then return end
                if ChatMod.db and ChatMod.db.enabled ~= false and ChatMod.db.buttonDockPosition ~= "HIDDEN" and ChatMod.buttonDock and b:GetParent() == ChatMod.buttonDock then
                    if not b:IsShown() then
                        b:Show()
                        b:SetAlpha(1)
                    end
                end
            end)
        end
        if qjBtn.SetToastDirection then
            local right = qjBtn.GetRight and qjBtn:GetRight()
            local screenW = _G.GetScreenWidth and _G.GetScreenWidth()
            local isSec = (ns.Utils and ns.Utils.IsSecret and (ns.Utils.IsSecret(right) or ns.Utils.IsSecret(screenW)))
                or (issecretvalue and (issecretvalue(right) or issecretvalue(screenW)))
            if not isSec and right and screenW and (right + 250 < screenW) then
                qjBtn:SetToastDirection(true)
            else
                qjBtn:SetToastDirection(false)
            end
        end
    end

    if self.scrollBtn and self.scrollBtn.Hide then
        self.scrollBtn:Hide()
    end

    if self.AutoFitChatTabs and _G.GENERAL_CHAT_DOCK then
        self:AutoFitChatTabs(_G.GENERAL_CHAT_DOCK)
    end
end

-------------------------------------------------------------------------------
-- Blizzard Chrome Suppression
-------------------------------------------------------------------------------
function ChatMod:HideBlizzardChrome()
    if not self.db or not self.db.hideBlizzardChrome then return end
    if self.db.buttonDockPosition == "HIDDEN" then
        local hp = GetHiddenParent()
        local framesToHide = {
            _G.ChatFrameChannelButton,
            _G.ChatFrameMenuButton,
            _G.QuickJoinToastButton,
            _G.ChatAlertFrame,
        }
        for _, frame in ipairs(framesToHide) do
            if frame then
                frame:SetParent(hp)
            end
        end
    else
        if _G.ChatAlertFrame and _G.ChatAlertFrame:GetParent() == GetHiddenParent() then
            _G.ChatAlertFrame:SetParent(UIParent)
        end
        self:UpdateButtonsDock()
    end
end

function ChatMod:GetOrCreateChatCopyWindow()
    if self.copyWindow then return self.copyWindow end

    local win = CreateFrame("Frame", "RoithiChatCopyWindow", UIParent, "BackdropTemplate")
    win:SetSize(600, 420)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    win:SetFrameStrata("DIALOG")
    win:SetFrameLevel(500)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(f) if f.StartMoving then f:StartMoving() end end)
    win:SetScript("OnDragStop", function(f) if f.StopMovingOrSizing then f:StopMovingOrSizing() end end)

    if ns.UI and ns.UI.CreateWindowChrome then
        local chrome = ns.UI.CreateWindowChrome(win, "RoithiUI", L["Copy Chat"] or "Copy Chat")
        win.title = chrome and chrome.title
        win.sub = chrome and chrome.subtitle
        win.closeBtn = chrome and chrome.closeBtn
    else
        LibRoithi.mixins:CreateBackdrop(win)
        win:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
        win:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
    end

    if _G.UISpecialFrames then
        table.insert(_G.UISpecialFrames, "RoithiChatCopyWindow")
    end

    if not win.title then
        local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalMed2")
        title:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -10)
        title:SetText(L["Copy Chat"] or "Copy Chat")
        win.title = title

        local sub = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, 0)
        sub:SetText("(" .. (L["Ctrl+C to Copy | ESC to Close"] or "Ctrl+C to Copy | ESC to Close") .. ")")
        win.sub = sub

        local closeBtn = CreateFrame("Button", nil, win, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4)
        closeBtn:SetScript("OnClick", function() win:Hide() end)
        win.closeBtn = closeBtn
    end

    -- ScrollFrame container
    local scrollArea = CreateFrame("ScrollFrame", "RoithiChatCopyScrollFrame", win, "UIPanelScrollFrameTemplate")
    scrollArea:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -46)
    scrollArea:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -24, 42)
    if ns.UI and ns.UI.StyleScrollBar then ns.UI.StyleScrollBar(scrollArea) end

    local eb = CreateFrame("EditBox", "RoithiChatCopyEditBox", scrollArea)
    eb:SetMultiLine(true)
    eb:SetMaxLetters(0)
    eb:SetAutoFocus(false)
    eb:SetFontObject("ChatFontNormal")
    if eb.SetSpacing then eb:SetSpacing(0) end
    if eb.SetTextInsets then eb:SetTextInsets(4, 4, 4, 4) end
    eb:SetWidth(550)
    eb:SetScript("OnEscapePressed", function() win:Hide() end)

    if eb.SetScript then
        eb:SetScript("OnCursorChanged", function(editBoxObj, x, y, w, h)
            if not y or not h or not scrollArea then return end
            local offset = -y
            local currentScroll = scrollArea.GetVerticalScroll and scrollArea:GetVerticalScroll() or 0
            local height = scrollArea.GetHeight and scrollArea:GetHeight() or 0
            if height > 0 then
                if offset < currentScroll and scrollArea.SetVerticalScroll then
                    scrollArea:SetVerticalScroll(offset)
                elseif offset + h > currentScroll + height and scrollArea.SetVerticalScroll then
                    scrollArea:SetVerticalScroll(offset + h - height)
                end
            end
        end)
    end

    if scrollArea.SetScript then
        scrollArea:SetScript("OnSizeChanged", function(s, w)
            if w and w > 20 and eb and eb.SetWidth then
                eb:SetWidth(w - 8)
            end
        end)
    end

    scrollArea:SetScrollChild(eb)

    win.editBox = eb
    win.scrollArea = scrollArea

    -- Bottom action buttons: "Select All" and "Close"
    local selectAllBtn
    if ns.UI and ns.UI.CreateButton then
        selectAllBtn = ns.UI.CreateButton(win, 100, 24, L["Select All"] or "Select All", "Primary", 11)
    else
        selectAllBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        selectAllBtn:SetSize(100, 24)
        selectAllBtn:SetText(L["Select All"] or "Select All")
    end
    selectAllBtn:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 10)
    selectAllBtn:SetScript("OnClick", function()
        eb:SetFocus()
        eb:HighlightText()
    end)
    win.selectAllBtn = selectAllBtn

    local bottomCloseBtn
    if ns.UI and ns.UI.CreateButton then
        bottomCloseBtn = ns.UI.CreateButton(win, 84, 24, _G.CLOSE or "Close", "Default", 11)
    else
        bottomCloseBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        bottomCloseBtn:SetSize(84, 24)
        bottomCloseBtn:SetText(_G.CLOSE or "Close")
    end
    bottomCloseBtn:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 10)
    bottomCloseBtn:SetScript("OnClick", function() win:Hide() end)
    win.bottomCloseBtn = bottomCloseBtn

    win:Hide()
    self.copyWindow = win
    return win
end

function ChatMod:SanitizeChatTextForCopy(text)
    if not text then return "" end
    local isSecret = (_G.issecretvalue and _G.issecretvalue(text)) or (_G.canaccessvalue and not _G.canaccessvalue(text))
    if isSecret then return "" end
    local clean = tostring(text)
    -- 1. Unwrap hyperlinks to display text
    clean = clean:gsub("|H.-|h(.-)|h", "%1")
    -- 2. Strip textures, atlases, keybinds, and widgets
    clean = clean:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", ""):gsub("|W.-|w", "")
    -- 3. Resolve pluralization: "30 |4day:days;" -> "30 days"
    clean = clean:gsub("(%d+)%s*|4(.-):(.-);", function(cnt, sing, plur)
        return cnt .. " " .. ((tonumber(cnt) == 1) and sing or plur)
    end)
    clean = clean:gsub("|4(.-):(.-);", "%2")
    -- 4. Strip all color escapes (hex, named colors like |cnIQ4:, uppercase, lowercase) and resets
    clean = clean:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|C%x%x%x%x%x%x%x%x", "")
    clean = clean:gsub("|cn[%w_]+:", ""):gsub("|Cn[%w_]+:", "")
    clean = clean:gsub("|c%x+", ""):gsub("|C%x+", "")
    clean = clean:gsub("|r", ""):gsub("|R", "")
    return clean
end

function ChatMod:OpenChatCopyWindow(cf)
    cf = cf or _G.SELECTED_CHAT_FRAME or _G.ChatFrame1
    if not cf then return end

    local win = self:GetOrCreateChatCopyWindow()
    local cfName = cf.GetName and cf:GetName() or "Chat"
    local tabText = _G[cfName .. "Tab"] and _G[cfName .. "Tab"].GetText and _G[cfName .. "Tab"]:GetText()
    local isSecretTab = tabText and ((_G.issecretvalue and _G.issecretvalue(tabText)) or (_G.canaccessvalue and not _G.canaccessvalue(tabText)))
    if tabText and not isSecretTab and tabText ~= "" then
        win.title:SetText((L["Copy Chat"] or "Copy Chat") .. " - " .. tabText)
    else
        win.title:SetText(L["Copy Chat"] or "Copy Chat")
    end

    local lines = {}
    local num = cf.GetNumMessages and cf:GetNumMessages() or 0
    if num > 0 and cf.GetMessageInfo then
        for i = 1, num do
            local text = cf:GetMessageInfo(i)
            if text then
                local clean = self:SanitizeChatTextForCopy(text)
                if clean ~= "" then
                    table.insert(lines, clean)
                end
            end
        end
    end

    local fullText = table.concat(lines, "\n")
    if win.editBox.SetTextColor then win.editBox:SetTextColor(0.95, 0.95, 0.95, 1) end
    win.editBox:SetText(fullText)
    win:Show()

    local w = win.scrollArea:GetWidth()
    if w and w > 20 then
        win.editBox:SetWidth(w - 8)
    else
        win.editBox:SetWidth(550)
    end

    if win.scrollArea.SetVerticalScroll and win.scrollArea.GetVerticalScrollRange then
        win.scrollArea:SetVerticalScroll(win.scrollArea:GetVerticalScrollRange() or 0)
    end

    win.editBox:SetFocus()
    win.editBox:HighlightText()
end

function ChatMod:RefreshSettings()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Chat or self.defaultSettings
    self:ApplyChatPosition()
    self:UpdateBackgroundStyle()
    self:UpdateBackgroundPosition()
    self:SkinAllChatFrames()
    self:ApplyTimestampFormat()
    self:UpdateButtonsDock()
    local cf1 = _G.ChatFrame1
    if cf1 and _G.ChatFrame1EditBox and self.RepositionEditBox then
        self:RepositionEditBox(_G.ChatFrame1EditBox, cf1)
    end
    if LEM and LEM.RefreshFrameSettings and cf1 then
        LEM:RefreshFrameSettings(cf1)
    end
end
ChatMod.RefreshProfile = ChatMod.RefreshSettings

function ChatMod:UpdateFonts()
    self:UpdateChatFonts()
    self:UpdateAllChatTabFonts()
    self:SkinAllChatFrames()
end

