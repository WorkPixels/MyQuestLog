-- =============================================================
-- MyQuestLog - Enhanced Default Quest Log for WoW Forever
-- =============================================================
local ADDON_NAME, MQS = ...
_G["MyQuestLog"] = MQS

local ADDON_PREFIX = "MYQUESTLOG"
local LEGACY_PREFIX = "MQS"

MQS.queue = {}
MQS.isProcessingQueue = false
MQS.originalSelection = nil
MQS.matchingQuests = {}
MQS.groupAccepted = {}
MQS.groupShared = {}
MQS.currentlySharingQuest = nil
MQS.waitingForShareResponse = false
MQS.waitingForCombatEnd = false
MQS.shareTimeoutTimer = nil
MQS.shareDispatchTimer = nil
MQS.activeShareRecipients = nil
MQS.receivedAnyFeedback = false
MQS.shareRecipientTimerReset = false
MQS.lastSharedZone = nil
MQS.peerQuests = {}
MQS.peerVersions = {}
MQS.currentFilter = nil
MQS.readyToTurnInFilter = false

local defaultSettings = {
    autoShare = true,
    autoShareOnAccept = false,
    smartShare = true,
    silentShare = false,
    showLevels = true,
}

-- -------------------------------------------------------------
-- Strict Dungeon to Quest Header Mapping (Dungeon category only)
-- -------------------------------------------------------------
MQS.DUNGEON_TO_QUEST_HEADERS = {
    -- Classic Era Dungeons
    ["Ragefire Chasm"] = { "Ragefire Chasm" },
    ["The Deadmines"] = { "Deadmines", "The Deadmines" },
    ["Deadmines"] = { "Deadmines", "The Deadmines" },
    ["Wailing Caverns"] = { "Wailing Caverns" },
    ["Shadowfang Keep"] = { "Shadowfang Keep" },
    ["Blackfathom Deeps"] = { "Blackfathom Deeps" },
    ["The Stockade"] = { "The Stockade", "Stockade" },
    ["Stockade"] = { "The Stockade", "Stockade" },
    ["Gnomeregan"] = { "Gnomeregan" },
    ["Razorfen Kraul"] = { "Razorfen Kraul" },
    ["Razorfen Downs"] = { "Razorfen Downs" },
    ["Scarlet Monastery"] = { "Scarlet Monastery" },
    ["Uldaman"] = { "Uldaman" },
    ["Zul'Farrak"] = { "Zul'Farrak" },
    ["Maraudon"] = { "Maraudon" },
    ["The Temple of Atal'Hakkar"] = { "Sunken Temple", "The Temple of Atal'Hakkar" },
    ["Sunken Temple"] = { "Sunken Temple", "The Temple of Atal'Hakkar" },
    ["Blackrock Depths"] = { "Blackrock Depths" },
    ["Lower Blackrock Spire"] = { "Blackrock Spire", "Lower Blackrock Spire" },
    ["Upper Blackrock Spire"] = { "Blackrock Spire", "Upper Blackrock Spire" },
    ["Blackrock Spire"] = { "Blackrock Spire" },
    ["Scholomance"] = { "Scholomance" },
    ["Stratholme"] = { "Stratholme" },
    ["Dire Maul"] = { "Dire Maul" },
    
    -- Classic Era Raids
    ["Molten Core"] = { "Molten Core" },
    ["Onyxia's Lair"] = { "Onyxia's Lair" },
    ["Blackwing Lair"] = { "Blackwing Lair" },
    ["Zul'Gurub"] = { "Zul'Gurub" },
    ["Ruins of Ahn'Qiraj"] = { "Ahn'Qiraj", "Ruins of Ahn'Qiraj" },
    ["Temple of Ahn'Qiraj"] = { "Ahn'Qiraj", "Temple of Ahn'Qiraj" },
    ["Naxxramas"] = { "Naxxramas" },

    -- TBC Dungeons & Raids
    ["Hellfire Ramparts"] = { "Hellfire Ramparts" },
    ["The Blood Furnace"] = { "Blood Furnace", "The Blood Furnace" },
    ["The Shattered Halls"] = { "Shattered Halls", "The Shattered Halls" },
    ["Magtheridon's Lair"] = { "Magtheridon's Lair" },
    ["The Slave Pens"] = { "Slave Pens", "The Slave Pens" },
    ["The Underbog"] = { "Underbog", "The Underbog" },
    ["The Steamvault"] = { "Steamvault", "The Steamvault" },
    ["Serpentshrine Cavern"] = { "Serpentshrine Cavern", "Serpentshrine" },
    ["Mana-Tombs"] = { "Mana-Tombs", "Mana Tombs" },
    ["Auchenai Crypts"] = { "Auchenai Crypts" },
    ["Sethekk Halls"] = { "Sethekk Halls" },
    ["Shadow Labyrinth"] = { "Shadow Labyrinth" },
    ["The Botanica"] = { "The Botanica", "Botanica" },
    ["The Mechanar"] = { "The Mechanar", "Mechanar" },
    ["The Arcatraz"] = { "The Arcatraz", "Arcatraz" },
    ["The Eye"] = { "The Eye", "Tempest Keep" },
    ["Escape from Durnholde Keep"] = { "Old Hillsbrad", "Durnholde", "Escape from Durnholde Keep" },
    ["Old Hillsbrad Foothills"] = { "Old Hillsbrad", "Old Hillsbrad Foothills" },
    ["The Black Morass"] = { "Black Morass", "The Black Morass" },
    ["Opening of the Dark Portal"] = { "Black Morass", "Opening of the Dark Portal" },
    ["Battle for Mount Hyjal"] = { "Mount Hyjal", "Hyjal", "Battle for Mount Hyjal" },
    ["Hyjal Summit"] = { "Mount Hyjal", "Hyjal Summit" },
    ["Black Temple"] = { "Black Temple" },
    ["Gruul's Lair"] = { "Gruul's Lair" },
    ["Sunwell Plateau"] = { "Sunwell Plateau", "Sunwell" },
    ["Magisters' Terrace"] = { "Magisters' Terrace" },
}

-- -------------------------------------------------------------
-- Secret Value Protection & Safe Wrappers (WoW Forever / 11.0+)
-- -------------------------------------------------------------
local function IsSecret(v)
    return (issecretvalue and issecretvalue(v)) or false
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if not ok then return nil end
    if IsSecret(a) then
        return nil
    end
    return a
end

-- -------------------------------------------------------------
-- Compatibility Layer for Classic & Modern API
-- -------------------------------------------------------------
function MQS:GetNumEntries()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        return C_QuestLog.GetNumQuestLogEntries()
    elseif GetNumQuestLogEntries then
        return GetNumQuestLogEntries()
    end
    return 0
end
local GetNumEntries = function() return MQS:GetNumEntries() end

function MQS:GetQuestInfo(index)
    if C_QuestLog and C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(index)
        if info then
            local isHeader = info.isHeader
            if isHeader == nil then
                isHeader = (info.questID == 0 or info.questID == nil)
            end
            local isCollapsed = info.isCollapsed or false
            local isComplete = false
            if info.questID then
                isComplete = (C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)) or (info.isComplete == 1 or info.isComplete == true)
            end
            local level = info.level or 0
            return info.title, isHeader, info.questID, isCollapsed, isComplete, level
        end
    elseif GetQuestLogTitle then
        local title, level, questTag, isHeader, isCollapsed, isComplete, frequency, questID = GetQuestLogTitle(index)
        local complete = (isComplete == 1 or isComplete == true)
        return title, isHeader, questID, isCollapsed, complete, level or 0
    end
    return nil, nil, nil, false, false, 0
end
local GetQuestInfo = function(index) return MQS:GetQuestInfo(index) end

function MQS:GetDifficultyColorHex(level)
    if not level or level == 0 then return "|cFFFFFFFF" end
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    if color then
        local rHex = string.format("%02x", math.floor(color.r * 255))
        local gHex = string.format("%02x", math.floor(color.g * 255))
        local bHex = string.format("%02x", math.floor(color.b * 255))
        return "|cFF" .. rHex .. gHex .. bHex
    end
    return "|cFFFFFFFF"
end
local GetDifficultyColorHex = function(level) return MQS:GetDifficultyColorHex(level) end

local function IsQuestShareable(index, questID)
    if not questID and index and C_QuestLog and C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(index)
        if info then questID = info.questID end
    end
    
    if questID and C_QuestLog and C_QuestLog.IsPushableQuest then
        local pushable = C_QuestLog.IsPushableQuest(questID)
        if pushable ~= nil then
            return pushable == true or pushable == 1
        end
    end
    
    local logIndex = index
    if questID and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local fetched = C_QuestLog.GetLogIndexForQuestID(questID)
        if fetched and fetched > 0 then logIndex = fetched end
    end
    
    if GetQuestLogPushable then
        if logIndex and SelectQuestLogEntry then
            local cur = GetQuestLogSelection and GetQuestLogSelection()
            SelectQuestLogEntry(logIndex)
            local pushable = GetQuestLogPushable()
            if cur then SelectQuestLogEntry(cur) end
            if pushable ~= nil then return pushable == true or pushable == 1 end
        end
        if questID and C_QuestLog and C_QuestLog.SetSelectedQuest then
            local cur = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
            C_QuestLog.SetSelectedQuest(questID)
            local pushable = GetQuestLogPushable()
            if cur then C_QuestLog.SetSelectedQuest(cur) end
            if pushable ~= nil then return pushable == true or pushable == 1 end
        end
    end
    return true
end

local function GetSelectedQuestIndexOrID()
    if C_QuestLog and C_QuestLog.GetSelectedQuest then
        return C_QuestLog.GetSelectedQuest()
    elseif GetQuestLogSelection then
        return GetQuestLogSelection()
    end
    return nil
end

local function RestoreSelectedQuest(saved)
    if not saved then return end
    if C_QuestLog and C_QuestLog.SetSelectedQuest then
        pcall(C_QuestLog.SetSelectedQuest, saved)
    elseif SelectQuestLogEntry then
        pcall(SelectQuestLogEntry, saved)
    end
end

local function IsPlayerInCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    if UnitAffectingCombat and SafeCall(UnitAffectingCombat, "player") == true then return true end
    return false
end

local function PushQuestToGroup(index, questID)
    if IsPlayerInCombat() then
        return false
    end
    
    if not questID and index and C_QuestLog and C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(index)
        if info and info.questID and info.questID > 0 then
            questID = info.questID
        end
    end
    
    local logIndex = index
    if questID and type(questID) == "number" and questID > 0 and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local fetched = C_QuestLog.GetLogIndexForQuestID(questID)
        if fetched and fetched > 0 then
            logIndex = fetched
        end
    end
    
    -- 1. Select the quest in the quest log across all modern and classic API generations
    if questID and type(questID) == "number" and questID > 0 and C_QuestLog and C_QuestLog.SetSelectedQuest then
        pcall(C_QuestLog.SetSelectedQuest, questID)
    end
    if logIndex and type(logIndex) == "number" and logIndex > 0 and SelectQuestLogEntry then
        pcall(SelectQuestLogEntry, logIndex)
    end
    
    -- 2. Call Blizzard's modern QuestMapFrame helper or QuestLogPushQuest (never both)
    if questID and type(questID) == "number" and questID > 0 and QuestMapQuestOptions_ShareQuest then
        pcall(QuestMapQuestOptions_ShareQuest, questID)
        return true
    elseif QuestLogPushQuest then
        if C_QuestLog and logIndex and type(logIndex) == "number" and logIndex > 0 then
            pcall(QuestLogPushQuest, logIndex)
        else
            pcall(QuestLogPushQuest)
        end
        return true
    end
    
    return false
end

local function SendAddonMsg(prefix, msg, target)
    if not C_ChatInfo or not C_ChatInfo.SendAddOnMessage then
        if SendAddonMessage then
            if target then
                SendAddonMessage(prefix, msg, "WHISPER", target)
            elseif IsInRaid() then
                SendAddonMessage(prefix, msg, "RAID")
            elseif IsInGroup() then
                SendAddonMessage(prefix, msg, "PARTY")
            end
        end
        return
    end
    
    if target then
        C_ChatInfo.SendAddOnMessage(prefix, msg, "WHISPER", target)
    elseif IsInRaid() then
        C_ChatInfo.SendAddOnMessage(prefix, msg, "RAID")
    elseif IsInGroup() then
        C_ChatInfo.SendAddOnMessage(prefix, msg, "PARTY")
    end
end

local function RegisterPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    elseif RegisterAddonMessagePrefix then
        RegisterAddonMessagePrefix(prefix)
    end
end

local function GetShortName(fullName)
    if not fullName or IsSecret(fullName) or type(fullName) ~= "string" then return nil end
    local name = string.match(fullName, "^([^-]+)")
    return name or fullName
end

-- -------------------------------------------------------------
-- Quest Tag Helper
-- -------------------------------------------------------------
local function GetQuestTag(index, questID, parentHeader)
    local tag = ""
    
    if GetQuestLogTitle and index then
        local title, level, questTag = GetQuestLogTitle(index)
        if questTag and type(questTag) == "string" then
            if questTag == "Elite" or questTag == "+" or questTag == "+ " then
                tag = "+"
            elseif questTag == "Dungeon" then
                tag = "D"
            elseif questTag == "Raid" then
                tag = "R"
            elseif questTag == "PvP" then
                tag = "P"
            end
        elseif type(questTag) == "number" and questTag > 0 then
            tag = "+"
        end
    end
    
    if tag == "" and C_QuestLog and C_QuestLog.GetQuestTagInfo and questID then
        local tagInfo = C_QuestLog.GetQuestTagInfo(questID)
        if tagInfo and tagInfo.tagName then
            if tagInfo.tagName == "Elite" or tagInfo.isElite then
                tag = "+"
            elseif tagInfo.tagName == "Dungeon" then
                tag = "D"
            elseif tagInfo.tagName == "Raid" then
                tag = "R"
            elseif tagInfo.tagName == "PvP" then
                tag = "P"
            end
        end
    end
    
    if tag == "" and parentHeader then
        local pLower = string.lower(parentHeader)
        if pLower:find("dungeon") or MQS.DUNGEON_TO_QUEST_HEADERS[parentHeader] then
            tag = "D"
        elseif pLower:find("raid") then
            tag = "R"
        end
    end
    
    return tag
end

-- -------------------------------------------------------------
-- Proximity and Group Cache Helpers
-- -------------------------------------------------------------
local function IsAnyGroupMemberNearby()
    if not IsInGroup() then return false end
    
    local numMembers = GetNumGroupMembers() or 0
    if numMembers <= 1 then return false end
    
    local isRaid = IsInRaid()
    local prefix = isRaid and "raid" or "party"
    local limit = isRaid and numMembers or (numMembers - 1)
    local playerName = UnitName("player")
    
    for i = 1, limit do
        local unit = prefix .. i
        local rawName = UnitName(unit)
        if rawName and rawName ~= "" and rawName ~= playerName then
            local isConn = SafeCall(UnitIsConnected, unit)
            if isConn ~= false then
                return true
            end
        end
    end
    
    return false
end

local function HasEveryoneAccepted(questTitle)
    if not questTitle or not IsInGroup() then return false end
    local accepted = MQS.groupAccepted[questTitle]
    if not accepted then return false end
    
    local numMembers = GetNumGroupMembers() or 0
    if numMembers <= 1 then return false end
    
    local isRaid = IsInRaid()
    local prefix = isRaid and "raid" or "party"
    local limit = isRaid and numMembers or (numMembers - 1)
    local playerName = UnitName("player")
    
    local connectedCount = 0
    local acceptedCount = 0
    
    for i = 1, limit do
        local unit = prefix .. i
        local rawName = UnitName(unit)
        if rawName and rawName ~= "" and rawName ~= playerName then
            local isConn = SafeCall(UnitIsConnected, unit)
            if isConn ~= false then
                connectedCount = connectedCount + 1
                local name = GetShortName(rawName)
                if name and accepted[name] then
                    acceptedCount = acceptedCount + 1
                end
            end
        end
    end
    
    return connectedCount > 0 and acceptedCount >= connectedCount
end

local function HasEveryoneOrPeerGotQuest(questID, questTitle)
    if HasEveryoneAccepted(questTitle) then
        return true
    end
    
    if not IsInGroup() or not questID then
        return false
    end
    
    local numMembers = GetNumGroupMembers() or 0
    if numMembers <= 1 then return false end
    
    local isRaid = IsInRaid()
    local prefix = isRaid and "raid" or "party"
    local limit = isRaid and numMembers or (numMembers - 1)
    local playerName = UnitName("player")
    
    local peersWithData = 0
    local peersHaveIt = 0
    
    for i = 1, limit do
        local unit = prefix .. i
        local rawName = UnitName(unit)
        if rawName and rawName ~= "" and rawName ~= playerName then
            local isConn = SafeCall(UnitIsConnected, unit)
            if isConn ~= false then
                local name = GetShortName(rawName)
                if name and MQS.peerQuests[name] then
                    peersWithData = peersWithData + 1
                    if MQS.peerQuests[name][questID] then
                        peersHaveIt = peersHaveIt + 1
                    end
                end
            end
        end
    end
    
    return peersWithData > 0 and peersHaveIt >= peersWithData
end

function MQS:CleanGroupAcceptedCache()
    if not IsInGroup() then
        MQS.groupAccepted = {}
        MQS.peerQuests = {}
        MQS.peerVersions = {}
        return
    end
    
    local currentMembers = {}
    local numMembers = GetNumGroupMembers() or 0
    local isRaid = IsInRaid()
    local prefix = isRaid and "raid" or "party"
    local limit = isRaid and numMembers or (numMembers - 1)
    
    for i = 1, limit do
        local unit = prefix .. i
        local rawName = UnitName(unit)
        if rawName and rawName ~= "" then
            local name = GetShortName(rawName)
            if name then
                currentMembers[name] = true
            end
        end
    end
    
    for questTitle, members in pairs(MQS.groupAccepted) do
        for memberName in pairs(members) do
            if not currentMembers[memberName] then
                members[memberName] = nil
            end
        end
    end
    
    for peerName in pairs(MQS.peerQuests) do
        if not currentMembers[peerName] then
            MQS.peerQuests[peerName] = nil
            MQS.peerVersions[peerName] = nil
        end
    end
end

-- -------------------------------------------------------------
-- Zone & Header Matching
-- -------------------------------------------------------------
function MQS.IsHeaderMatchingZone(headerName, currentZone)
    if not headerName or not currentZone then return false end
    if IsSecret(headerName) or IsSecret(currentZone) then return false end
    if type(headerName) ~= "string" or type(currentZone) ~= "string" or headerName == "" or currentZone == "" then
        return false
    end
    
    local headerLower = headerName:gsub("^%s*(.-)%s*$", "%1"):lower()
    local zoneLower = currentZone:gsub("^%s*(.-)%s*$", "%1"):lower()
    
    if headerLower == zoneLower then
        return true
    end
    
    local headerClean = headerLower:gsub("^the%s+", "")
    local zoneClean = zoneLower:gsub("^the%s+", "")
    if headerClean == zoneClean then
        return true
    end
    
    local mappings = MQS.DUNGEON_TO_QUEST_HEADERS[currentZone]
    if not mappings then
        for dzName, mapList in pairs(MQS.DUNGEON_TO_QUEST_HEADERS) do
            local dzClean = dzName:gsub("^the%s+", ""):lower()
            if dzClean == zoneClean then
                mappings = mapList
                break
            end
        end
    end
    
    if mappings then
        for _, mappedHeader in ipairs(mappings) do
            local mappedClean = mappedHeader:gsub("^%s*(.-)%s*$", "%1"):gsub("^the%s+", ""):lower()
            if headerClean == mappedClean then
                return true
            end
        end
    end
    
    return false
end

local function GetCurrentZoneQuests()
    local quests = {}
    local numEntries = GetNumEntries()
    local currentZone = GetRealZoneText()
    if not currentZone or IsSecret(currentZone) or type(currentZone) ~= "string" or currentZone == "" then
        return quests
    end
    
    local currentHeader = ""
    for i = 1, numEntries do
        local title, isHeader, questID, isCollapsed, isComplete, level = GetQuestInfo(i)
        if title then
            if isHeader then
                currentHeader = title
            else
                if MQS.IsHeaderMatchingZone(currentHeader, currentZone) then
                    local tag = GetQuestTag(i, questID, currentHeader)
                    table.insert(quests, {
                        index = i,
                        questID = questID,
                        title = title,
                        level = level,
                        tag = tag,
                        isComplete = isComplete,
                        isShareable = IsQuestShareable(i, questID),
                    })
                end
            end
        end
    end
    return quests
end

local function GetQuestsForHeader(targetHeaderName, targetHeaderIndex)
    local quests = {}
    if not targetHeaderName or IsSecret(targetHeaderName) or type(targetHeaderName) ~= "string" or targetHeaderName == "" then
        return quests
    end
    
    local targetLower = targetHeaderName:gsub("^%s*(.-)%s*$", "%1"):lower()
    if targetLower == "" then
        return quests
    end
    
    local function ScanHeaderQuests()
        local found = {}
        local numEntries = GetNumEntries()
        local currentHeader = ""
        for i = 1, numEntries do
            local title, isHeader, questID, isCollapsed, isComplete, level = GetQuestInfo(i)
            if title and not IsSecret(title) and type(title) == "string" then
                if isHeader then
                    currentHeader = title
                else
                    local headerLower = currentHeader:gsub("^%s*(.-)%s*$", "%1"):lower()
                    if headerLower == targetLower then
                        local tag = GetQuestTag(i, questID, currentHeader)
                        table.insert(found, {
                            index = i,
                            questID = questID,
                            title = title,
                            level = level,
                            tag = tag,
                            isComplete = isComplete,
                            isShareable = IsQuestShareable(i, questID),
                        })
                    end
                end
            end
        end
        return found
    end
    
    quests = ScanHeaderQuests()
    
    -- Classic fallback when a header is collapsed and GetQuestLogTitle hides child entries
    if #quests == 0 and not (C_QuestLog and C_QuestLog.GetInfo) and type(targetHeaderIndex) == "number" and targetHeaderIndex > 0 then
        if ExpandQuestHeader and CollapseQuestHeader and not (InCombatLockdown and InCombatLockdown()) then
            local _, _, _, isHeader, isCollapsed = GetQuestLogTitle(targetHeaderIndex)
            if isHeader and isCollapsed then
                pcall(ExpandQuestHeader, targetHeaderIndex)
                quests = ScanHeaderQuests()
                pcall(CollapseQuestHeader, targetHeaderIndex)
            end
        end
    end
    
    return quests
end

-- -------------------------------------------------------------
-- Sharing Queue Engine
-- -------------------------------------------------------------
local ProcessQueue

local function BuildSystemPattern(template)
    if not template or IsSecret(template) or type(template) ~= "string" or template == "" then
        return nil
    end
    local escaped = template:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    escaped = escaped:gsub("%%%%s", "(.+)")
    return "^" .. escaped .. "$"
end

local function CancelShareTimers()
    if MQS.shareTimeoutTimer then
        MQS.shareTimeoutTimer:Cancel()
        MQS.shareTimeoutTimer = nil
    end
    if MQS.shareDispatchTimer then
        MQS.shareDispatchTimer:Cancel()
        MQS.shareDispatchTimer = nil
    end
end

local function AdvanceSharingQueueSoon()
    if not MQS.currentlySharingQuest or not MQS.waitingForShareResponse then
        return
    end
    
    local finishedQuest = MQS.currentlySharingQuest
    MQS.waitingForShareResponse = false
    MQS.activeShareRecipients = nil
    MQS.receivedAnyFeedback = false
    MQS.shareRecipientTimerReset = false
    CancelShareTimers()
    
    C_Timer.After(0.5, function()
        if MQS.currentlySharingQuest == finishedQuest then
            MQS:ProceedSharingQueue()
        end
    end)
end

local function HandleQuestShareFeedback(msg)
    if not MQS.currentlySharingQuest or not MQS.waitingForShareResponse then
        return
    end
    if not msg or IsSecret(msg) or type(msg) ~= "string" or msg == "" then
        return
    end
    
    local okLower, lowerMsg = pcall(string.lower, msg)
    
    -- 1. Live popup sent to a party member ("Sharing quest with <Name>...")
    local recipientName = nil
    local pushSuccessPat = BuildSystemPattern(ERR_QUEST_PUSH_SUCCESS_S)
    if pushSuccessPat then
        local ok, matchedName = pcall(string.match, msg, pushSuccessPat)
        if ok and matchedName and not IsSecret(matchedName) and type(matchedName) == "string" then
            recipientName = matchedName
        end
    end
    if not recipientName and okLower and type(lowerMsg) == "string" then
        local okSub, subName = pcall(string.match, lowerMsg, "^sharing quest with%s+(.+)$")
        if okSub and subName and subName ~= "" then
            recipientName = subName
        end
    end
    
    if recipientName then
        local cleanName = recipientName:gsub("%.+$", ""):gsub("^%s*(.-)%s*$", "%1")
        local shortName = GetShortName(cleanName)
        MQS.activeShareRecipients = MQS.activeShareRecipients or {}
        if shortName and shortName ~= "" then
            MQS.activeShareRecipients[string.lower(shortName)] = true
        else
            MQS.activeShareRecipients["__unknown__"] = true
        end
        
        if MQS.shareDispatchTimer then
            MQS.shareDispatchTimer:Cancel()
            MQS.shareDispatchTimer = nil
        end
        
        if not MQS.shareRecipientTimerReset then
            MQS.shareRecipientTimerReset = true
            if MQS.shareTimeoutTimer then
                MQS.shareTimeoutTimer:Cancel()
            end
            local activeQuestTitle = MQS.currentlySharingQuest
            MQS.shareTimeoutTimer = C_Timer.NewTimer(5.0, function()
                if MQS.currentlySharingQuest == activeQuestTitle and MQS.waitingForShareResponse then
                    MQS.waitingForShareResponse = false
                    MQS.activeShareRecipients = nil
                    MQS.receivedAnyFeedback = false
                    MQS.shareRecipientTimerReset = false
                    MQS:ProceedSharingQueue()
                end
            end)
        end
        return
    end
    
    -- 2. Accept or Decline responses from a recipient with a live popup
    local isAcceptOrDecline = false
    local isAccepted = false
    local responderName = nil
    
    local acceptPat = BuildSystemPattern(ERR_QUEST_PUSH_ACCEPTED_S)
    if acceptPat then
        local ok, name = pcall(string.match, msg, acceptPat)
        if ok and name and not IsSecret(name) and type(name) == "string" then
            isAcceptOrDecline = true
            isAccepted = true
            responderName = name
        end
    end
    if not isAcceptOrDecline then
        local declinePat = BuildSystemPattern(ERR_QUEST_PUSH_DECLINED_S)
        if declinePat then
            local ok, name = pcall(string.match, msg, declinePat)
            if ok and name and not IsSecret(name) and type(name) == "string" then
                isAcceptOrDecline = true
                responderName = name
            end
        end
    end
    if not isAcceptOrDecline and okLower and type(lowerMsg) == "string" then
        if string.find(lowerMsg, "accepted your quest", 1, true) then
            isAcceptOrDecline = true
            isAccepted = true
        elseif string.find(lowerMsg, "declined your quest", 1, true) then
            isAcceptOrDecline = true
        end
    end
    
    if isAcceptOrDecline then
        MQS.receivedAnyFeedback = true
        local shortName = nil
        if responderName then
            local cleanName = responderName:gsub("'s$", ""):gsub("'$", ""):gsub("^%s*(.-)%s*$", "%1")
            shortName = GetShortName(cleanName)
        end
        if isAccepted and shortName and shortName ~= "" then
            if not MQS.groupAccepted[MQS.currentlySharingQuest] then
                MQS.groupAccepted[MQS.currentlySharingQuest] = {}
            end
            MQS.groupAccepted[MQS.currentlySharingQuest][shortName] = true
        end
        if MQS.activeShareRecipients then
            if shortName and shortName ~= "" then
                local lowerKey = string.lower(shortName)
                if MQS.activeShareRecipients[lowerKey] then
                    MQS.activeShareRecipients[lowerKey] = nil
                elseif MQS.activeShareRecipients["__unknown__"] then
                    MQS.activeShareRecipients["__unknown__"] = nil
                end
            elseif MQS.activeShareRecipients["__unknown__"] then
                MQS.activeShareRecipients["__unknown__"] = nil
            end
            if next(MQS.activeShareRecipients) == nil then
                AdvanceSharingQueueSoon()
            end
        else
            AdvanceSharingQueueSoon()
        end
        return
    end
    
    -- 3. Immediate non-popup rejections (already on quest, already done, too far, log full, etc.)
    local ownedTemplates = {
        ERR_QUEST_PUSH_ONQUEST_S,
        ERR_QUEST_PUSH_ALREADY_DONE_S,
        ERR_QUEST_PUSH_ALREADY_DONE_TO_S,
    }
    local rejectTemplates = {
        ERR_QUEST_PUSH_LOG_FULL_S,
        ERR_QUEST_PUSH_TOO_FAR_S,
        ERR_QUEST_PUSH_BUSY_S,
        ERR_QUEST_PUSH_INVALID_S,
        ERR_QUEST_PUSH_INVALID_TO_S,
        ERR_QUEST_PUSH_NOT_IN_PARTY_S,
        ERR_QUEST_PUSH_NOT_ALLOWED_S,
        ERR_QUEST_PUSH_DIFFERENT_SERVER_DAILY_S,
        ERR_QUEST_PUSH_CROSS_FACTION_RESTRICTED_S,
    }
    
    local matchedImmediate = false
    local isOwned = false
    local immediateName = nil
    
    for _, template in ipairs(ownedTemplates) do
        local pattern = BuildSystemPattern(template)
        if pattern then
            local ok, name = pcall(string.match, msg, pattern)
            if ok and name and not IsSecret(name) and type(name) == "string" then
                matchedImmediate = true
                isOwned = true
                immediateName = name
                break
            end
        end
    end
    
    if not matchedImmediate then
        for _, template in ipairs(rejectTemplates) do
            local pattern = BuildSystemPattern(template)
            if pattern then
                local ok, name = pcall(string.match, msg, pattern)
                if ok and name and not IsSecret(name) and type(name) == "string" then
                    matchedImmediate = true
                    immediateName = name
                    break
                end
            end
        end
    end
    
    if not matchedImmediate and okLower and type(lowerMsg) == "string" then
        local ownedSubstrings = {
            "already on that quest",
            "completed that quest",
            "already completed",
        }
        for _, sub in ipairs(ownedSubstrings) do
            if string.find(lowerMsg, sub, 1, true) then
                matchedImmediate = true
                isOwned = true
                break
            end
        end
        if not matchedImmediate then
            local rejectSubstrings = {
                "not eligible",
                "cannot accept",
                "unable to",
                "quest log is full",
                "too far away",
                "is busy",
            }
            for _, sub in ipairs(rejectSubstrings) do
                if string.find(lowerMsg, sub, 1, true) then
                    matchedImmediate = true
                    break
                end
            end
        end
    end
    
    if matchedImmediate then
        MQS.receivedAnyFeedback = true
        if isOwned and immediateName then
            local cleanName = immediateName:gsub("'s$", ""):gsub("'$", ""):gsub("^%s*(.-)%s*$", "%1")
            local shortName = GetShortName(cleanName)
            if shortName and shortName ~= "" then
                if not MQS.groupAccepted[MQS.currentlySharingQuest] then
                    MQS.groupAccepted[MQS.currentlySharingQuest] = {}
                end
                MQS.groupAccepted[MQS.currentlySharingQuest][shortName] = true
            end
        end
        -- Do not advance immediately; let shareDispatchTimer (1.2s) check if anyone else got a popup
    end
end

function MQS:ProceedSharingQueue()
    MQS.currentlySharingQuest = nil
    MQS.waitingForShareResponse = false
    MQS.activeShareRecipients = nil
    MQS.receivedAnyFeedback = false
    MQS.shareRecipientTimerReset = false
    CancelShareTimers()
    ProcessQueue()
end

ProcessQueue = function()
    if #MQS.queue == 0 then
        MQS.isProcessingQueue = false
        MQS.currentlySharingQuest = nil
        MQS.waitingForShareResponse = false
        MQS.waitingForCombatEnd = false
        MQS.activeShareRecipients = nil
        MQS.receivedAnyFeedback = false
        MQS.shareRecipientTimerReset = false
        CancelShareTimers()
        if MQS.originalSelection then
            RestoreSelectedQuest(MQS.originalSelection)
            MQS.originalSelection = nil
        end
        if not MyQuestLogSettings.silentShare then
            print("|cFF00FF00[MyQuestLog]|r Completed sharing quests.")
        end
        return
    end
    
    if not IsAnyGroupMemberNearby() then
        MQS.isProcessingQueue = false
        MQS.queue = {}
        MQS.currentlySharingQuest = nil
        MQS.waitingForShareResponse = false
        MQS.waitingForCombatEnd = false
        MQS.activeShareRecipients = nil
        MQS.receivedAnyFeedback = false
        MQS.shareRecipientTimerReset = false
        CancelShareTimers()
        if MQS.originalSelection then
            RestoreSelectedQuest(MQS.originalSelection)
            MQS.originalSelection = nil
        end
        print("|cFFFF0000[MyQuestLog] Error: Group members left range. Sharing queue cancelled.|r")
        return
    end
    
    if IsPlayerInCombat() then
        MQS.isProcessingQueue = false
        MQS.currentlySharingQuest = nil
        MQS.waitingForShareResponse = false
        MQS.activeShareRecipients = nil
        MQS.receivedAnyFeedback = false
        MQS.shareRecipientTimerReset = false
        CancelShareTimers()
        if not MQS.waitingForCombatEnd then
            MQS.waitingForCombatEnd = true
            if not MyQuestLogSettings.silentShare then
                print(string.format("|cFFFFD100[MyQuestLog]|r In combat — paused sharing (%d quest(s) queued). Will resume automatically after combat.", #MQS.queue))
            end
        end
        return
    end
    
    local quest = table.remove(MQS.queue, 1)
    MQS.isProcessingQueue = true
    MQS.currentlySharingQuest = quest.title
    MQS.waitingForShareResponse = true
    MQS.activeShareRecipients = {}
    MQS.receivedAnyFeedback = false
    MQS.shareRecipientTimerReset = false
    CancelShareTimers()
    
    if not MyQuestLogSettings.silentShare then
        print(string.format("|cFF00FF00[MyQuestLog]|r Sharing: |cFFFFD100%s|r (%d remaining)", quest.title, #MQS.queue))
    end
    
    PushQuestToGroup(quest.index, quest.questID)
    MQS.groupShared[quest.title] = true
    
    -- After 1.2s, if everyone immediately rejected (no live popups sent), move on cleanly
    MQS.shareDispatchTimer = C_Timer.NewTimer(1.2, function()
        MQS.shareDispatchTimer = nil
        if MQS.currentlySharingQuest == quest.title and MQS.waitingForShareResponse then
            if MQS.activeShareRecipients and next(MQS.activeShareRecipients) == nil and MQS.receivedAnyFeedback then
                AdvanceSharingQueueSoon()
            end
        end
    end)
    
    -- Safety timeout (5.0s) so AFK or unresponsive players never stall the queue
    MQS.shareTimeoutTimer = C_Timer.NewTimer(5.0, function()
        if MQS.currentlySharingQuest == quest.title and MQS.waitingForShareResponse then
            MQS.waitingForShareResponse = false
            MQS.activeShareRecipients = nil
            MQS.receivedAnyFeedback = false
            MQS.shareRecipientTimerReset = false
            MQS:ProceedSharingQueue()
        end
    end)
end

local function ShareQuests(quests, zoneLabel)
    if not IsInGroup() then
        print("|cFFFF0000[MyQuestLog] Error: You must be in a party or raid to share quests.|r")
        return
    end
    
    if not IsAnyGroupMemberNearby() then
        print("|cFFFF0000[MyQuestLog] Error: No group members are nearby to receive quests.|r")
        return
    end
    
    local currentZone = GetRealZoneText()
    if not currentZone or IsSecret(currentZone) or type(currentZone) ~= "string" or currentZone == "" then
        currentZone = "this zone"
    end
    local displayZone = (zoneLabel and not IsSecret(zoneLabel) and type(zoneLabel) == "string" and zoneLabel ~= "") and zoneLabel or currentZone
    
    local shareable = {}
    for _, q in ipairs(quests) do
        if q.isShareable or IsQuestShareable(q.index, q.questID) then
            table.insert(shareable, q)
        end
    end
    
    if #shareable == 0 then
        if not MyQuestLogSettings.silentShare then
            print(string.format("|cFFFFD100[MyQuestLog]|r No shareable quests found for |cFFFFFFFF%s|r.", displayZone))
        end
        return
    end
    
    if zoneLabel == nil then
        MQS.lastSharedZone = currentZone
    end
    
    local toShare = {}
    local skippedCount = 0
    
    if MyQuestLogSettings.smartShare ~= false then
        for _, q in ipairs(shareable) do
            if HasEveryoneOrPeerGotQuest(q.questID, q.title) then
                skippedCount = skippedCount + 1
            else
                table.insert(toShare, q)
            end
        end
        
        if #toShare == 0 and skippedCount > 0 then
            if not MyQuestLogSettings.silentShare then
                print(string.format("|cFF00FF00[MyQuestLog]|r Smart Share: All nearby party members already have quests for |cFFFFD100%s|r!", displayZone))
            end
            return
        end
    else
        toShare = shareable
    end
    
    for _, q in ipairs(toShare) do
        table.insert(MQS.queue, q)
    end
    
    if not MQS.isProcessingQueue then
        MQS.originalSelection = GetSelectedQuestIndexOrID()
        ProcessQueue()
    end
end

-- -------------------------------------------------------------
-- Inter-Addon Sync & Questie Bridge
-- -------------------------------------------------------------
function MQS:SendPing()
    if IsInGroup() then
        SendAddonMsg(ADDON_PREFIX, "PING:1.0.0")
    end
end

function MQS:SendQuestSync()
    if not IsInGroup() then return end
    local syncList = {}
    local numEntries = GetNumEntries()
    for i = 1, numEntries do
        local title, isHeader, questID, _, isComplete = GetQuestInfo(i)
        if title and not isHeader and questID and questID > 0 then
            table.insert(syncList, string.format("%d=%d", questID, isComplete and 1 or 0))
        end
    end
    if #syncList > 0 then
        local packet = table.concat(syncList, ";")
        SendAddonMsg(ADDON_PREFIX, "SYNC:" .. packet)
    end
end

function MQS:RequestQuestSync()
    if IsInGroup() then
        MQS:SendQuestSync()
    end
end

function MQS:AutoSyncQuestie()
    if not IsInGroup() then return end
    SendAddonMsg("Questie", "QC:request_log")
    SendAddonMsg("questie", "QC:request_log")
end

function MQS:RequestQuestieShare()
    if not IsInGroup() then
        print("|cFFFF0000[MyQuestLog] Error: You must be in a party or raid to request Questie sharing.|r")
        return
    end
    
    local zoneText = GetRealZoneText()
    if not zoneText or IsSecret(zoneText) or type(zoneText) ~= "string" or zoneText == "" then
        zoneText = "Current Zone"
    end
    
    -- Request sharing from MyQuestLog peers
    SendAddonMsg(ADDON_PREFIX, "REQ_SHARE:" .. zoneText)
    
    -- Trigger Questie's own full quest-list sync if Questie is loaded
    if _G.Questie and _G.Questie.SendMessage then
        pcall(_G.Questie.SendMessage, _G.Questie, "QC_ID_REQUEST_FULL_QUESTLIST")
    end
    
    -- Send a single polite group chat message only upon explicit user confirmation
    if not MyQuestLogSettings.silentShare and SendChatMessage then
        local chatType = IsInRaid() and "RAID" or "PARTY"
        pcall(SendChatMessage, "[MyQuestLog] Could someone with Questie please share quests for " .. zoneText .. "?", chatType)
    end
    
    print(string.format("|cFF00FF00[MyQuestLog]|r Sent Questie share request to group for |cFFFFD100%s|r.", zoneText))
end

function MQS:RequestMQSShare()
    if not IsInGroup() then
        print("|cFFFF0000[MyQuestLog] Error: You must be in a party or raid to request sharing.|r")
        return
    end
    local zoneText = GetRealZoneText() or ""
    if IsSecret(zoneText) or type(zoneText) ~= "string" then
        zoneText = ""
    end
    SendAddonMsg(ADDON_PREFIX, "REQ_SHARE:" .. zoneText)
    print(string.format("|cFF00FF00[MyQuestLog]|r Requested quest share from party members for |cFFFFD100%s|r.", zoneText))
end

StaticPopupDialogs["MQS_CONFIRM_QUESTIE_REQ"] = {
    text = "|cFFFFD100[MyQuestLog]|r Request Questie Share\n\nAsk party members running Questie or MyQuestLog to share their quests for |cFFFFD100%s|r?",
    button1 = "Request",
    button2 = "Cancel",
    OnAccept = function(self, data)
        MQS:RequestQuestieShare()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["MQS_CONFIRM_MQS_REQ"] = {
    text = "|cFFFFD100[MyQuestLog]|r Request AddOn Share\n\nSend quest share request to party members running MyQuestLog for |cFFFFD100%s|r?",
    button1 = "Request",
    button2 = "Cancel",
    OnAccept = function(self, data)
        MQS:RequestMQSShare()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- -------------------------------------------------------------
-- Quick Abandon Quest Helpers
-- -------------------------------------------------------------
local function CanAbandonQuestSafe(questID)
    if questID and type(questID) == "number" and questID > 0 and C_QuestLog and C_QuestLog.CanAbandonQuest then
        return SafeCall(C_QuestLog.CanAbandonQuest, questID) ~= false
    end
    return true
end

local function AbandonQuestByIDOrIndex(questID, logIndex, questTitle)
    local resolvedIndex = logIndex
    if questID and type(questID) == "number" and questID > 0 and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local fetched = C_QuestLog.GetLogIndexForQuestID(questID)
        if fetched and fetched > 0 then
            resolvedIndex = fetched
        end
    end
    
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest and questID and type(questID) == "number" and questID > 0 then
        pcall(C_QuestLog.SetSelectedQuest, questID)
        pcall(C_QuestLog.SetAbandonQuest)
        pcall(C_QuestLog.AbandonQuest)
    elseif SelectQuestLogEntry and SetAbandonQuest and AbandonQuest and resolvedIndex and type(resolvedIndex) == "number" and resolvedIndex > 0 then
        pcall(SelectQuestLogEntry, resolvedIndex)
        pcall(SetAbandonQuest)
        pcall(AbandonQuest)
    end
    
    local displayTitle = (questTitle and not IsSecret(questTitle) and type(questTitle) == "string" and questTitle ~= "") and questTitle or "Quest"
    print("|cFFFF5555[MyQuestLog]|r Abandoned quest: |cFFFFD100" .. displayTitle .. "|r")
end

StaticPopupDialogs["MQS_CONFIRM_ABANDON_QUEST"] = {
    text = "|cFFFF5555[MyQuestLog]|r Abandon Quest?\n\n|cFFFFD100%s|r",
    button1 = "Abandon",
    button2 = "Cancel",
    OnAccept = function(self, data)
        if data then
            AbandonQuestByIDOrIndex(data.questID, data.logIndex, data.title)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- =============================================================
-- Native Blizzard QuestLog & WorldMapFrame Enhancements
-- =============================================================
local shareZoneBtn = nil
local shareAllBtn = nil
local reqQuestieBtn = nil
local cbAutoShare = nil
local cbReadyFilter = nil
local searchBox = nil
local expandAllBtn = nil
local collapseAllBtn = nil
local EnsureQuestMapUI = nil
local UpdateQuestMapHeaderShareButtons = nil
local questMapHeaderShareButtons = setmetatable({}, { __mode = "k" })
local classicHeaderShareButtons = setmetatable({}, { __mode = "k" })
local questMapAbandonButtons = setmetatable({}, { __mode = "k" })
local classicAbandonButtons = setmetatable({}, { __mode = "k" })
local questMapHeaderHooksInstalled = false

local function IsQuestReadyToTurnIn(questID, logIndex)
    if questID and type(questID) == "number" and questID > 0 and C_QuestLog then
        if C_QuestLog.IsFailed and SafeCall(C_QuestLog.IsFailed, questID) == true then
            return false
        end
        if C_QuestLog.IsComplete and SafeCall(C_QuestLog.IsComplete, questID) == true then
            return true
        end
    end
    if type(logIndex) == "number" and logIndex > 0 then
        local _, isHeader, _, _, isComplete = GetQuestInfo(logIndex)
        return (not isHeader) and (isComplete == true)
    end
    return false
end

local function GetReadyToTurnInData()
    local readyCount = 0
    local readyQuestIDs = {}
    local readyHeaders = {}
    local numEntries = GetNumEntries()
    local currentHeaderLower = ""
    
    for i = 1, numEntries do
        local title, isHeader, questID = GetQuestInfo(i)
        if title and not IsSecret(title) and type(title) == "string" then
            if isHeader then
                currentHeaderLower = title:gsub("^%s*(.-)%s*$", "%1"):lower()
            elseif type(questID) == "number" and questID > 0 then
                if IsQuestReadyToTurnIn(questID, i) then
                    readyCount = readyCount + 1
                    readyQuestIDs[questID] = true
                    if currentHeaderLower ~= "" then
                        readyHeaders[currentHeaderLower] = true
                    end
                end
            end
        end
    end
    
    return readyCount, readyQuestIDs, readyHeaders
end

local function UpdateBottomButtons()
    if EnsureQuestMapUI then
        EnsureQuestMapUI()
    end
    
    local currentZone = GetRealZoneText()
    if not currentZone or IsSecret(currentZone) or type(currentZone) ~= "string" then
        currentZone = "Current Zone"
    end
    local isDungeon = MQS.DUNGEON_TO_QUEST_HEADERS[currentZone] ~= nil
    
    MQS.matchingQuests = GetCurrentZoneQuests()
    local count = #MQS.matchingQuests
    local zoneType = isDungeon and "Dungeon" or "Zone"
    local btnText = string.format("Share %s (%d)", zoneType, count)
    
    local readyCount = GetReadyToTurnInData()
    
    if shareZoneBtn then
        shareZoneBtn:SetText(btnText)
    end
    if MQS.qmShareZoneBtn then
        MQS.qmShareZoneBtn:SetText(btnText)
    end
    if MQS.qmCbAuto and MyQuestLogSettings then
        MQS.qmCbAuto:SetChecked(MyQuestLogSettings.autoShare)
    end
    if MQS.qmCbAutoAccept and MyQuestLogSettings then
        MQS.qmCbAutoAccept:SetChecked(MyQuestLogSettings.autoShareOnAccept == true)
    end
    if MQS.qmCbReady then
        MQS.qmCbReady:SetChecked(MQS.readyToTurnInFilter == true)
    end
    if MQS.qmCbReadyText then
        if MQS.readyToTurnInFilter then
            MQS.qmCbReadyText:SetText(string.format("|cFF00FF00Ready to Turn In (%d)|r", readyCount))
        elseif readyCount > 0 then
            MQS.qmCbReadyText:SetText(string.format("|cFFFFD100Ready to Turn In (%d)|r", readyCount))
        else
            MQS.qmCbReadyText:SetText("|cFFAAAAAAReady to Turn In (0)|r")
        end
    end
    if cbReadyFilter then
        cbReadyFilter:SetChecked(MQS.readyToTurnInFilter == true)
    end
    if cbAutoShare and MyQuestLogSettings then
        cbAutoShare:SetChecked(MyQuestLogSettings.autoShare)
    end
    if UpdateQuestMapHeaderShareButtons then
        UpdateQuestMapHeaderShareButtons()
    end
end

-- -------------------------------------------------------------
-- Window Unlocking & Dragging (WorldMapFrame & QuestLogFrame)
-- -------------------------------------------------------------
local function SaveMapPosition()
    if InCombatLockdown and InCombatLockdown() then return end
    if not WorldMapFrame then return end
    if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
    
    local left = WorldMapFrame:GetLeft()
    local top = WorldMapFrame:GetTop()
    local scale = WorldMapFrame:GetEffectiveScale()
    local uiScale = UIParent:GetEffectiveScale()
    local screenTop = UIParent:GetTop()
    
    if issecretvalue and (issecretvalue(left) or issecretvalue(top)) then return end
    if not left or not top or not scale or scale <= 0 or not screenTop or not uiScale then return end
    
    local x = left
    local y = top - (screenTop * uiScale / scale)
    
    if not MyQuestLogSettings then MyQuestLogSettings = {} end
    MyQuestLogSettings.mapPosition = { a = "TOPLEFT", r = "TOPLEFT", x = x, y = y }
    
    -- Sync with Leatrix_Maps if present
    if LeaMapsLC then
        LeaMapsLC["MapPosA"] = "TOPLEFT"
        LeaMapsLC["MapPosR"] = "TOPLEFT"
        LeaMapsLC["MapPosX"] = x
        LeaMapsLC["MapPosY"] = y
        if LeaMapsDB then
            LeaMapsDB["MapPosA"] = "TOPLEFT"
            LeaMapsDB["MapPosR"] = "TOPLEFT"
            LeaMapsDB["MapPosX"] = x
            LeaMapsDB["MapPosY"] = y
        end
    end
end

local function RestoreMapPosition()
    if InCombatLockdown and InCombatLockdown() then return end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
    
    local pos = MyQuestLogSettings and MyQuestLogSettings.mapPosition
    if pos and pos.x and pos.y then
        WorldMapFrame:ClearAllPoints()
        WorldMapFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", pos.x, pos.y)
    end
end

local function MakeWorldMapMovable()
    if not WorldMapFrame or WorldMapFrame._mqsMovableInit then return end
    WorldMapFrame._mqsMovableInit = true
    
    WorldMapFrame:SetMovable(true)
    WorldMapFrame:SetClampedToScreen(true)
    
    local function StartDrag()
        if InCombatLockdown and InCombatLockdown() then return end
        if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
        WorldMapFrame:StartMoving()
    end
    
    local function StopDrag()
        WorldMapFrame:StopMovingOrSizing()
        WorldMapFrame:SetUserPlaced(false)
        SaveMapPosition()
    end
    
    local function HookDragOnFrame(frame)
        if not frame or frame._mqsDraggable then return end
        frame._mqsDraggable = true
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:HookScript("OnDragStart", StartDrag)
        frame:HookScript("OnDragStop", StopDrag)
    end
    
    HookDragOnFrame(WorldMapFrame)
    if WorldMapTitleButton then HookDragOnFrame(WorldMapTitleButton) end
    if WorldMapFrame.BorderFrame and WorldMapFrame.BorderFrame.TitleContainer then
        HookDragOnFrame(WorldMapFrame.BorderFrame.TitleContainer)
    end
    if WorldMapFrame.TitleCanvas then
        HookDragOnFrame(WorldMapFrame.TitleCanvas)
    end
    if LeaMapsCB and LeaMapsCB["MapTitleFrame"] then
        HookDragOnFrame(LeaMapsCB["MapTitleFrame"])
    end
    
    -- Dedicated top-bar drag grip
    local topDragBar = CreateFrame("Frame", "MQS_WorldMapTopDragBar", WorldMapFrame)
    topDragBar:SetHeight(26)
    topDragBar:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 10, 0)
    topDragBar:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -90, 0)
    topDragBar:SetFrameLevel((WorldMapFrame:GetFrameLevel() or 10) + 12)
    topDragBar:EnableMouse(true)
    topDragBar:RegisterForDrag("LeftButton")
    topDragBar:SetScript("OnDragStart", StartDrag)
    topDragBar:SetScript("OnDragStop", StopDrag)
    
    if WorldMapFrame.SynchronizeDisplayState then
        hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", RestoreMapPosition)
    end
    WorldMapFrame:HookScript("OnShow", RestoreMapPosition)
end

local function MakeQuestLogMovable()
    if not QuestLogFrame or QuestLogFrame._mqsMovableInit then return end
    QuestLogFrame._mqsMovableInit = true
    
    QuestLogFrame:SetMovable(true)
    QuestLogFrame:SetClampedToScreen(true)
    QuestLogFrame:EnableMouse(true)
    QuestLogFrame:RegisterForDrag("LeftButton")
    QuestLogFrame:HookScript("OnDragStart", function()
        if not InCombatLockdown or not InCombatLockdown() then
            QuestLogFrame:StartMoving()
        end
    end)
    QuestLogFrame:HookScript("OnDragStop", function()
        QuestLogFrame:StopMovingOrSizing()
        local pt, rel, relPt, x, y = QuestLogFrame:GetPoint()
        if not MyQuestLogSettings then MyQuestLogSettings = {} end
        MyQuestLogSettings.questLogPosition = { pt = pt, relPt = relPt, x = x, y = y }
    end)
    QuestLogFrame:HookScript("OnShow", function()
        local pos = MyQuestLogSettings and MyQuestLogSettings.questLogPosition
        if pos and pos.x and pos.y then
            QuestLogFrame:ClearAllPoints()
            QuestLogFrame:SetPoint(pos.pt or "CENTER", UIParent, pos.relPt or "CENTER", pos.x, pos.y)
        end
    end)
end

-- -------------------------------------------------------------
-- Build QuestMapFrame UI (WoW Forever Modern Map & Quest Log)
-- -------------------------------------------------------------
local isAdjustingPoints = false
local function AdjustQuestScrollBottom()
    if not QuestScrollFrame or not QuestScrollFrame:GetParent() then return end
    if isAdjustingPoints then return end
    isAdjustingPoints = true
    QuestScrollFrame:SetPoint("BOTTOMRIGHT", QuestScrollFrame:GetParent(), "BOTTOMRIGHT", 0, 78)
    isAdjustingPoints = false
end

local function GetOrCreateZoneHeaderShareButton(headerFrame, buttonMap, width, height)
    if buttonMap[headerFrame] then
        return buttonMap[headerFrame]
    end
    
    local btn = CreateFrame("Button", nil, headerFrame, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    btn:SetText("Share")
    local fs = btn:GetFontString()
    if fs then
        fs:SetFontObject("GameFontHighlightSmall")
    end
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetFrameLevel((headerFrame:GetFrameLevel() or 10) + 5)
    
    btn:SetScript("OnClick", function(self)
        local hdrName = self._mqsHeaderName
        local hdrIndex = self._mqsHeaderIndex
        if not hdrName then return end
        
        local quests = GetQuestsForHeader(hdrName, hdrIndex)
        if #quests == 0 then
            print("|cFFFFD100[MyQuestLog]|r No quests found under |cFFFFFFFF" .. hdrName .. "|r.")
            return
        end
        ShareQuests(quests, hdrName)
    end)
    
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local hdrName = self._mqsHeaderName or "Zone"
        GameTooltip:AddLine("Share " .. hdrName .. " Quests", 1, 0.82, 0)
        local quests = GetQuestsForHeader(hdrName, self._mqsHeaderIndex)
        if #quests == 0 then
            GameTooltip:AddLine("  (No quests visible - expand header)", 0.6, 0.6, 0.6)
        else
            for _, q in ipairs(quests) do
                local status = q.isShareable and "|cFF00FF00(Shareable)|r" or "|cFFFF0000(Solo)|r"
                GameTooltip:AddLine(string.format("  • [%s] %s %s", q.level or "?", q.title, status), 0.9, 0.9, 0.9)
            end
        end
        GameTooltip:AddLine(" ")
        if IsInGroup() then
            GameTooltip:AddLine("Click to share quests for this zone.", 0.2, 1, 0.2, true)
        else
            GameTooltip:AddLine("Join a party or raid to share.", 1, 0.5, 0, true)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    buttonMap[headerFrame] = btn
    return btn
end

local function GetOrCreateQuestAbandonButton(parentFrame, buttonMap, size)
    if buttonMap[parentFrame] then
        return buttonMap[parentFrame]
    end
    
    local btn = CreateFrame("Button", nil, parentFrame)
    btn:SetSize(size, size)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetFrameLevel((parentFrame:GetFrameLevel() or 10) + 6)
    
    local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    txt:SetPoint("CENTER", 0, 0)
    txt:SetText("X")
    txt:SetTextColor(0.88, 0.22, 0.22, 0.95)
    btn._mqsLabel = txt
    
    btn:SetScript("OnEnter", function(self)
        if self._mqsLabel then
            self._mqsLabel:SetTextColor(1, 0.38, 0.38, 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Quick Abandon Quest", 1, 0.3, 0.3)
        GameTooltip:AddLine(self._mqsQuestTitle or "Quest", 1, 0.82, 0)
        GameTooltip:AddLine("Click: Abandon quest (with confirmation)", 1, 1, 1)
        GameTooltip:AddLine("Shift + Click: Instant abandon (no prompt)", 0.6, 1, 0.6)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self)
        if self._mqsLabel then
            self._mqsLabel:SetTextColor(0.88, 0.22, 0.22, 0.95)
        end
        GameTooltip:Hide()
    end)
    btn:SetScript("OnClick", function(self)
        local qID, qIdx, qTitle = self._mqsQuestID, self._mqsLogIndex, self._mqsQuestTitle
        if not qID and not qIdx then return end
        
        if IsShiftKeyDown and IsShiftKeyDown() then
            AbandonQuestByIDOrIndex(qID, qIdx, qTitle)
        else
            StaticPopup_Show("MQS_CONFIRM_ABANDON_QUEST", qTitle or "this quest", nil, {
                questID = qID,
                logIndex = qIdx,
                title = qTitle,
            })
        end
    end)
    
    buttonMap[parentFrame] = btn
    return btn
end

local function BuildQuestMapUI()
    if not QuestMapFrame then return end
    if _G["MQS_QuestMapBottomBar"] then return end
    
    -- Dedicated bottom control bar for QuestMapFrame
    local bottomBar = CreateFrame("Frame", "MQS_QuestMapBottomBar", QuestMapFrame)
    bottomBar:SetHeight(74)
    bottomBar:SetPoint("BOTTOMLEFT", QuestMapFrame, "BOTTOMLEFT", 4, 3)
    bottomBar:SetPoint("BOTTOMRIGHT", QuestMapFrame, "BOTTOMRIGHT", -4, 3)
    bottomBar:SetFrameStrata("HIGH")
    bottomBar:SetFrameLevel(50)
    
    local bg = bottomBar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.04, 0.04, 0.92)
    
    local topBorder = bottomBar:CreateTexture(nil, "ARTWORK")
    topBorder:SetHeight(1)
    topBorder:SetPoint("TOPLEFT", bottomBar, "TOPLEFT", 0, 0)
    topBorder:SetPoint("TOPRIGHT", bottomBar, "TOPRIGHT", 0, 0)
    topBorder:SetColorTexture(0.45, 0.38, 0.18, 0.95) -- Clean gold separator
    
    -- Row 1, Left: Ready to Turn In Filter Checkbox
    local qmCbReady = CreateFrame("CheckButton", "MQS_QMCbReadyFilter", bottomBar, "UICheckButtonTemplate")
    qmCbReady:SetSize(20, 20)
    qmCbReady:SetPoint("TOPLEFT", bottomBar, "TOPLEFT", 6, -4)
    local cbReadyText = qmCbReady:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbReadyText:SetPoint("LEFT", qmCbReady, "RIGHT", 3, 0)
    cbReadyText:SetText("Ready to Turn In (0)")
    qmCbReady:SetScript("OnClick", function(self)
        MQS.readyToTurnInFilter = self:GetChecked() and true or false
        if QuestLogQuests_Update then
            pcall(QuestLogQuests_Update)
        elseif QuestMapFrame_UpdateAll then
            pcall(QuestMapFrame_UpdateAll)
        end
        UpdateBottomButtons()
    end)
    qmCbReady:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Ready to Turn In Filter", 1, 0.82, 0)
        GameTooltip:AddLine("When checked, hides incomplete quests and empty zone headers so only completed quests ready to turn in are shown.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmCbReady:SetScript("OnLeave", function() GameTooltip:Hide() end)
    qmCbReady:SetChecked(MQS.readyToTurnInFilter == true)
    
    -- Row 2, Left: Share Zone / Share Dungeon Button
    local qmShareZoneBtn = CreateFrame("Button", "MQS_QMShareZoneBtn", bottomBar, "UIPanelButtonTemplate")
    qmShareZoneBtn:SetSize(116, 22)
    qmShareZoneBtn:SetPoint("TOPLEFT", bottomBar, "TOPLEFT", 6, -26)
    qmShareZoneBtn:SetText("Share Zone (0)")
    local font1 = qmShareZoneBtn:GetFontString()
    if font1 then font1:SetFontObject("GameFontHighlightSmall") end
    
    qmShareZoneBtn:SetScript("OnClick", function()
        ShareQuests(MQS.matchingQuests)
    end)
    qmShareZoneBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local currentZone = GetRealZoneText() or "Current Zone"
        local isDungeon = MQS.DUNGEON_TO_QUEST_HEADERS[currentZone] ~= nil
        GameTooltip:AddLine(isDungeon and "Share Dungeon Quests" or "Share Zone Quests", 1, 0.82, 0)
        GameTooltip:AddLine("Matching for |cFFFFFFFF" .. currentZone .. "|r:", 1, 1, 1)
        if #MQS.matchingQuests == 0 then
            GameTooltip:AddLine("  (No matching quests in log)", 0.6, 0.6, 0.6)
        else
            for _, q in ipairs(MQS.matchingQuests) do
                local status = q.isShareable and "|cFF00FF00(Shareable)|r" or "|cFFFF0000(Solo)|r"
                GameTooltip:AddLine(string.format("  • [%s] %s %s", q.level, q.title, status), 0.9, 0.9, 0.9)
            end
        end
        GameTooltip:AddLine(" ")
        if IsInGroup() then
            local count = GetNumGroupMembers() or 1
            GameTooltip:AddLine(string.format("|cFF00FF00In Group:|r %d members", count), 0.2, 1, 0.2)
            GameTooltip:AddLine("Click to share matching quests with group.", 1, 1, 1, true)
        else
            GameTooltip:AddLine("|cFFFF8800In Group:|r Solo (Join a party to share)", 1, 0.5, 0)
        end
        GameTooltip:Show()
    end)
    qmShareZoneBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Row 2, Right: Req Questie Button
    local qmReqQuestieBtn = CreateFrame("Button", "MQS_QMReqQuestieBtn", bottomBar, "UIPanelButtonTemplate")
    qmReqQuestieBtn:SetSize(84, 22)
    qmReqQuestieBtn:SetPoint("TOPRIGHT", bottomBar, "TOPRIGHT", -6, -26)
    qmReqQuestieBtn:SetText("Req Questie")
    local fontReq = qmReqQuestieBtn:GetFontString()
    if fontReq then fontReq:SetFontObject("GameFontHighlightSmall") end
    
    qmReqQuestieBtn:SetScript("OnClick", function()
        if not IsInGroup() then
            print("|cFFFF0000[MyQuestLog] Error: You must be in a party or raid to request Questie sharing.|r")
            return
        end
        local zoneText = GetRealZoneText()
        if not zoneText or IsSecret(zoneText) or type(zoneText) ~= "string" or zoneText == "" then
            zoneText = "Current Zone"
        end
        StaticPopup_Show("MQS_CONFIRM_QUESTIE_REQ", zoneText)
    end)
    qmReqQuestieBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Request Questie Share", 1, 0.82, 0)
        GameTooltip:AddLine("Opens a confirmation dialog to ask group members running Questie or MyQuestLog to share quests for the current zone or dungeon.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmReqQuestieBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Row 2, Middle: Share All Button (stretches between Share Zone and Req Questie)
    local qmShareAllBtn = CreateFrame("Button", "MQS_QMShareAllBtn", bottomBar, "UIPanelButtonTemplate")
    qmShareAllBtn:SetHeight(22)
    qmShareAllBtn:SetPoint("LEFT", qmShareZoneBtn, "RIGHT", 4, 0)
    qmShareAllBtn:SetPoint("RIGHT", qmReqQuestieBtn, "LEFT", -4, 0)
    qmShareAllBtn:SetText("Share All")
    local font2 = qmShareAllBtn:GetFontString()
    if font2 then font2:SetFontObject("GameFontHighlightSmall") end
    
    qmShareAllBtn:SetScript("OnClick", function()
        local allQuests = {}
        local num = GetNumEntries()
        for i = 1, num do
            local qTitle, isHeader, qID, _, isComplete, qLevel = GetQuestInfo(i)
            if qTitle and not isHeader then
                table.insert(allQuests, { index = i, questID = qID, title = qTitle, level = qLevel, isComplete = isComplete })
            end
        end
        ShareQuests(allQuests, "your quest log")
    end)
    qmShareAllBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Share All Quests", 1, 0.82, 0)
        GameTooltip:AddLine("Pushes all eligible quests currently in your quest log to group members.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmShareAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Row 3, Left: Auto-Share on Zone Checkbox
    local qmCbAuto = CreateFrame("CheckButton", "MQS_QMCbAuto", bottomBar, "UICheckButtonTemplate")
    qmCbAuto:SetSize(20, 20)
    qmCbAuto:SetPoint("TOPLEFT", bottomBar, "TOPLEFT", 6, -50)
    local cbText = qmCbAuto:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbText:SetPoint("LEFT", qmCbAuto, "RIGHT", 3, 0)
    cbText:SetText("On Zone")
    qmCbAuto:SetScript("OnClick", function(self)
        MyQuestLogSettings.autoShare = self:GetChecked()
        print("|cFF00FF00[MyQuestLog]|r Auto-share is now: " .. (MyQuestLogSettings.autoShare and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
    end)
    qmCbAuto:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auto-Share on Zone Change", 1, 0.82, 0)
        GameTooltip:AddLine("Automatically shares matching dungeon or zone quests with group members upon zoning into a new area.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmCbAuto:SetScript("OnLeave", function() GameTooltip:Hide() end)
    qmCbAuto:SetChecked(MyQuestLogSettings.autoShare)
    
    -- Row 3, Middle: Auto-Share on Pickup Checkbox
    local qmCbAutoAccept = CreateFrame("CheckButton", "MQS_QMCbAutoAccept", bottomBar, "UICheckButtonTemplate")
    qmCbAutoAccept:SetSize(20, 20)
    qmCbAutoAccept:SetPoint("LEFT", cbText, "RIGHT", 10, 0)
    local cbAcceptText = qmCbAutoAccept:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbAcceptText:SetPoint("LEFT", qmCbAutoAccept, "RIGHT", 3, 0)
    cbAcceptText:SetText("On Pickup")
    qmCbAutoAccept:SetScript("OnClick", function(self)
        MyQuestLogSettings.autoShareOnAccept = self:GetChecked() and true or false
        print("|cFF00FF00[MyQuestLog]|r Auto-share on quest pickup is now: " .. (MyQuestLogSettings.autoShareOnAccept and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
    end)
    qmCbAutoAccept:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auto-Share on Quest Pickup", 1, 0.82, 0)
        GameTooltip:AddLine("Automatically shares newly picked up quests with your group if they are shareable.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmCbAutoAccept:SetScript("OnLeave", function() GameTooltip:Hide() end)
    qmCbAutoAccept:SetChecked(MyQuestLogSettings.autoShareOnAccept == true)
    
    -- Row 3, Right: Reset Map Position Button
    local qmResetPosBtn = CreateFrame("Button", "MQS_QMResetPosBtn", bottomBar, "UIPanelButtonTemplate")
    qmResetPosBtn:SetSize(76, 20)
    qmResetPosBtn:SetPoint("TOPRIGHT", bottomBar, "TOPRIGHT", -6, -50)
    qmResetPosBtn:SetText("Reset Pos")
    local font3 = qmResetPosBtn:GetFontString()
    if font3 then font3:SetFontObject("GameFontHighlightSmall") end
    qmResetPosBtn:SetScript("OnClick", function()
        if WorldMapFrame then
            WorldMapFrame:ClearAllPoints()
            WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            MyQuestLogSettings.mapPosition = nil
            print("|cFF00FF00[MyQuestLog]|r Map position reset to center.")
        end
    end)
    qmResetPosBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Reset Map Position", 1, 0.82, 0)
        GameTooltip:AddLine("Re-centers the World Map window to the middle of the screen.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    qmResetPosBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Ensure QuestScrollFrame bottom terminates above the 74px bottom bar
    if QuestScrollFrame and not QuestScrollFrame._mqsScrollHooked then
        QuestScrollFrame._mqsScrollHooked = true
        hooksecurefunc(QuestScrollFrame, "SetPoint", function(self, point, relTo, relPoint, x, y)
            if isAdjustingPoints then return end
            if point == "BOTTOMRIGHT" and (y == nil or y < 78) then
                AdjustQuestScrollBottom()
            end
        end)
    end
    AdjustQuestScrollBottom()
    
    -- Hide bottomBar when DetailsFrame is shown (viewing specific quest details), show when returning to list
    if QuestMapFrame.DetailsFrame then
        QuestMapFrame.DetailsFrame:HookScript("OnShow", function()
            bottomBar:Hide()
        end)
        QuestMapFrame.DetailsFrame:HookScript("OnHide", function()
            bottomBar:Show()
            AdjustQuestScrollBottom()
            UpdateBottomButtons()
        end)
    end
    
    MQS.qmCbReady = qmCbReady
    MQS.qmCbReadyText = cbReadyText
    MQS.qmShareZoneBtn = qmShareZoneBtn
    MQS.qmReqQuestieBtn = qmReqQuestieBtn
    MQS.qmCbAuto = qmCbAuto
    MQS.qmCbAutoAccept = qmCbAutoAccept
end

UpdateQuestMapHeaderShareButtons = function()
    if not QuestScrollFrame or not QuestMapFrame or not QuestMapFrame:IsShown() then
        return
    end
    
    local validHeaders = {}
    local numEntries = GetNumEntries()
    for i = 1, numEntries do
        local title, isHeader = GetQuestInfo(i)
        if isHeader and title and not IsSecret(title) and type(title) == "string" and title ~= "" then
            local key = title:gsub("^%s*(.-)%s*$", "%1"):lower()
            if key ~= "" then
                validHeaders[key] = { title = title, index = i }
            end
        end
    end
    
    local activeHeaderFrames = {}
    
    local function ResolveHeaderInfo(frame)
        if not frame or not frame:IsShown() then return nil, nil end
        if type(frame.questID) == "number" and frame.questID > 0 then
            return nil, nil
        end
        
        if type(frame.questLogIndex) == "number" and frame.questLogIndex > 0 then
            local title, isHeader = GetQuestInfo(frame.questLogIndex)
            if isHeader and title and not IsSecret(title) and type(title) == "string" and title ~= "" then
                return title, frame.questLogIndex
            end
        end
        
        if frame.GetID then
            local id = frame:GetID()
            if type(id) == "number" and id > 0 then
                local title, isHeader = GetQuestInfo(id)
                if isHeader and title and not IsSecret(title) and type(title) == "string" and title ~= "" then
                    return title, id
                end
            end
        end
        
        local txt = nil
        if frame.ButtonText and frame.ButtonText.GetText then
            txt = frame.ButtonText:GetText()
        elseif frame.Text and frame.Text.GetText then
            txt = frame.Text:GetText()
        elseif frame.GetText then
            txt = frame:GetText()
        end
        if txt and not IsSecret(txt) and type(txt) == "string" and txt ~= "" then
            local key = txt:gsub("^%s*(.-)%s*$", "%1"):lower()
            local entry = validHeaders[key]
            if entry then
                return entry.title, entry.index
            end
        end
        
        return nil, nil
    end
    
    local pools = {
        QuestScrollFrame.headerFramePool,
        QuestScrollFrame.campaignHeaderFramePool,
        QuestScrollFrame.campaignHeaderMinimalFramePool,
    }
    
    -- Apply "Ready to Turn In" filter before attaching Share / X buttons
    if MQS.readyToTurnInFilter then
        local _, readyQuestIDs, readyHeaders = GetReadyToTurnInData()
        if QuestScrollFrame.titleFramePool and QuestScrollFrame.titleFramePool.EnumerateActive then
            for qFrame in QuestScrollFrame.titleFramePool:EnumerateActive() do
                if not (qFrame.questID and readyQuestIDs[qFrame.questID]) then
                    qFrame:Hide()
                end
            end
        end
        if QuestScrollFrame.objectiveFramePool and QuestScrollFrame.objectiveFramePool.EnumerateActive then
            for objFrame in QuestScrollFrame.objectiveFramePool:EnumerateActive() do
                if not (objFrame.questID and readyQuestIDs[objFrame.questID]) then
                    objFrame:Hide()
                end
            end
        end
        for _, pool in pairs(pools) do
            if pool and pool.EnumerateActive then
                for hdr in pool:EnumerateActive() do
                    local hdrTitle = ResolveHeaderInfo(hdr)
                    if hdrTitle then
                        local key = hdrTitle:gsub("^%s*(.-)%s*$", "%1"):lower()
                        if not readyHeaders[key] then
                            hdr:Hide()
                        end
                    end
                end
            end
        end
        if QuestScrollFrame.Contents and QuestScrollFrame.Contents.Layout then
            pcall(QuestScrollFrame.Contents.Layout, QuestScrollFrame.Contents)
        end
    end
    
    local function AttachToHeader(header)
        if not header or activeHeaderFrames[header] then return end
        local hdrTitle, hdrIndex = ResolveHeaderInfo(header)
        if not hdrTitle then return end
        
        activeHeaderFrames[header] = true
        local btn = GetOrCreateZoneHeaderShareButton(header, questMapHeaderShareButtons, 44, 18)
        btn._mqsHeaderName = hdrTitle
        btn._mqsHeaderIndex = hdrIndex
        btn:SetFrameLevel((header:GetFrameLevel() or 10) + 5)
        
        btn:ClearAllPoints()
        if header.CollapseButton and header.CollapseButton:IsShown() then
            local cbLeft = header.CollapseButton:GetLeft()
            local hdrLeft = header:GetLeft()
            local hdrWidth = header:GetWidth()
            if cbLeft and hdrLeft and hdrWidth and cbLeft < (hdrLeft + hdrWidth * 0.5) then
                btn:SetPoint("RIGHT", header, "RIGHT", -6, 0)
            else
                btn:SetPoint("RIGHT", header.CollapseButton, "LEFT", -4, 0)
            end
        else
            btn:SetPoint("RIGHT", header, "RIGHT", -24, 0)
        end
        btn:Show()
    end
    
    for _, pool in pairs(pools) do
        if pool and pool.EnumerateActive then
            for hdr in pool:EnumerateActive() do
                AttachToHeader(hdr)
            end
        end
    end
    
    local containers = {}
    if QuestScrollFrame.Contents then
        table.insert(containers, QuestScrollFrame.Contents)
    end
    if QuestScrollFrame.GetScrollChild then
        local scrollChild = QuestScrollFrame:GetScrollChild()
        if scrollChild and scrollChild ~= QuestScrollFrame.Contents then
            table.insert(containers, scrollChild)
        end
    end
    for _, container in ipairs(containers) do
        for _, child in ipairs({ container:GetChildren() }) do
            if not activeHeaderFrames[child] then
                AttachToHeader(child)
            end
        end
    end
    
    for hdr, btn in pairs(questMapHeaderShareButtons) do
        if not activeHeaderFrames[hdr] then
            btn:Hide()
        end
    end
    
    local activeQuestFrames = {}
    local seenQuestIDs = {}
    
    local function AttachAbandonToQuestFrame(frame)
        if not frame or not frame:IsShown() or activeQuestFrames[frame] then return end
        
        local questID = frame.questID
        local logIndex = frame.questLogIndex
        if (type(questID) ~= "number" or questID <= 0) and type(logIndex) == "number" and logIndex > 0 then
            local _, isHeader, fetchedID = GetQuestInfo(logIndex)
            if not isHeader and type(fetchedID) == "number" and fetchedID > 0 then
                questID = fetchedID
            end
        end
        if type(questID) ~= "number" or questID <= 0 then return end
        if seenQuestIDs[questID] then return end
        
        if (type(logIndex) ~= "number" or logIndex <= 0) and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
            local fetchedIdx = C_QuestLog.GetLogIndexForQuestID(questID)
            if type(fetchedIdx) == "number" and fetchedIdx > 0 then
                logIndex = fetchedIdx
            end
        end
        
        local title, isHeader = nil, false
        if type(logIndex) == "number" and logIndex > 0 then
            title, isHeader = GetQuestInfo(logIndex)
        end
        if isHeader then return end
        if not CanAbandonQuestSafe(questID) then return end
        
        if not title or IsSecret(title) or type(title) ~= "string" or title == "" then
            if C_QuestLog and C_QuestLog.GetTitleForQuestID then
                local fetchedTitle = C_QuestLog.GetTitleForQuestID(questID)
                if fetchedTitle and not IsSecret(fetchedTitle) and type(fetchedTitle) == "string" and fetchedTitle ~= "" then
                    title = fetchedTitle
                end
            end
        end
        if IsSecret(title) or type(title) ~= "string" or title == "" then
            title = "Quest"
        end
        
        seenQuestIDs[questID] = true
        activeQuestFrames[frame] = true
        local xBtn = GetOrCreateQuestAbandonButton(frame, questMapAbandonButtons, 16)
        xBtn._mqsQuestID = questID
        xBtn._mqsLogIndex = logIndex
        xBtn._mqsQuestTitle = title
        xBtn:SetFrameLevel((frame:GetFrameLevel() or 10) + 6)
        
        xBtn:ClearAllPoints()
        local h = frame:GetHeight() or 0
        if h == 0 or h >= 30 then
            xBtn:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -24)
        else
            if frame.Checkbox and frame.Checkbox:IsShown() then
                xBtn:SetPoint("RIGHT", frame.Checkbox, "LEFT", -4, 0)
            else
                xBtn:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
            end
        end
        xBtn:Show()
    end
    
    if QuestScrollFrame.titleFramePool and QuestScrollFrame.titleFramePool.EnumerateActive then
        for qFrame in QuestScrollFrame.titleFramePool:EnumerateActive() do
            AttachAbandonToQuestFrame(qFrame)
        end
    else
        for _, container in ipairs(containers) do
            for _, child in ipairs({ container:GetChildren() }) do
                if not activeQuestFrames[child] and child.Checkbox ~= nil and type(child.questID) == "number" and child.questID > 0 then
                    AttachAbandonToQuestFrame(child)
                end
            end
        end
    end
    
    for qFrame, xBtn in pairs(questMapAbandonButtons) do
        if not activeQuestFrames[qFrame] then
            xBtn:Hide()
        end
    end
end

EnsureQuestMapUI = function()
    if QuestMapFrame and not _G["MQS_QuestMapBottomBar"] then
        BuildQuestMapUI()
    end
    
    if not questMapHeaderHooksInstalled then
        if QuestLogQuests_Update then
            hooksecurefunc("QuestLogQuests_Update", function()
                if UpdateQuestMapHeaderShareButtons then
                    UpdateQuestMapHeaderShareButtons()
                end
            end)
            questMapHeaderHooksInstalled = true
        end
        if QuestMapFrame_UpdateAll then
            hooksecurefunc("QuestMapFrame_UpdateAll", function()
                if UpdateQuestMapHeaderShareButtons then
                    UpdateQuestMapHeaderShareButtons()
                end
            end)
            questMapHeaderHooksInstalled = true
        end
    end
    
    if QuestScrollFrame and not QuestScrollFrame._mqsHeaderShowHooked then
        QuestScrollFrame._mqsHeaderShowHooked = true
        QuestScrollFrame:HookScript("OnShow", function()
            C_Timer.After(0, function()
                if UpdateQuestMapHeaderShareButtons then
                    UpdateQuestMapHeaderShareButtons()
                end
            end)
        end)
    end
end

-- -------------------------------------------------------------
-- Hook QuestLog_Update to inject Level & Difficulty Tags (Classic)
-- -------------------------------------------------------------
local function EnhanceQuestLogTitles()
    if not QuestLogFrame or not QuestLogFrame:IsShown() then return end
    
    local scrollOffset = FauxScrollFrame_GetOffset and FauxScrollFrame_GetOffset(QuestLogListScrollFrame) or 0
    local numEntries = GetNumEntries()
    local filter = MQS.currentFilter
    
    for i = 1, 25 do
        local btn = _G["QuestLogTitle" .. i]
        if not btn then break end
        
        local questIndex = scrollOffset + i
        if questIndex <= numEntries and btn:IsShown() then
            local title, level, questTag, isHeader, isCollapsed, isComplete = GetQuestLogTitle(questIndex)
            if isHeader and title and not IsSecret(title) and type(title) == "string" and title ~= "" then
                local sBtn = GetOrCreateZoneHeaderShareButton(btn, classicHeaderShareButtons, 40, 15)
                sBtn._mqsHeaderName = title
                sBtn._mqsHeaderIndex = questIndex
                sBtn:ClearAllPoints()
                sBtn:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
                sBtn:SetFrameLevel((btn:GetFrameLevel() or 5) + 5)
                sBtn:Show()
                if classicAbandonButtons[btn] then
                    classicAbandonButtons[btn]:Hide()
                end
            else
                if classicHeaderShareButtons[btn] then
                    classicHeaderShareButtons[btn]:Hide()
                end
                if title and not isHeader and not IsSecret(title) then
                    local _, _, qID = GetQuestInfo(questIndex)
                    if CanAbandonQuestSafe(qID) then
                        local xBtn = GetOrCreateQuestAbandonButton(btn, classicAbandonButtons, 14)
                        xBtn._mqsQuestID = qID
                        xBtn._mqsLogIndex = questIndex
                        xBtn._mqsQuestTitle = title
                        xBtn:ClearAllPoints()
                        xBtn:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
                        xBtn:SetFrameLevel((btn:GetFrameLevel() or 5) + 6)
                        xBtn:Show()
                    elseif classicAbandonButtons[btn] then
                        classicAbandonButtons[btn]:Hide()
                    end
                    if MyQuestLogSettings.showLevels ~= false then
                        local tag = GetQuestTag(questIndex)
                        local tagStr = (tag ~= "") and ("[" .. level .. tag .. "] ") or ("[" .. level .. "] ")
                        local color = GetQuestDifficultyColor(level)
                        
                        local isMatch = true
                        if filter and filter ~= "" then
                            local lowerTitle = string.lower(title)
                            isMatch = string.find(lowerTitle, filter, 1, true) ~= nil or tostring(level) == filter
                        end
                        if MQS.readyToTurnInFilter then
                            isMatch = isMatch and (isComplete == 1 or isComplete == true)
                        end
                        
                        local displayTitle = tagStr .. title
                        if isComplete then
                            displayTitle = displayTitle .. " (Complete)"
                        end
                        
                        btn:SetText(displayTitle)
                        
                        local fontString = btn:GetFontString()
                        if fontString then
                            if isMatch then
                                fontString:SetTextColor(color.r, color.g, color.b)
                            else
                                fontString:SetTextColor(0.4, 0.4, 0.4)
                            end
                        end
                    end
                elseif classicAbandonButtons[btn] then
                    classicAbandonButtons[btn]:Hide()
                end
            end
        else
            if classicHeaderShareButtons[btn] then
                classicHeaderShareButtons[btn]:Hide()
            end
            if classicAbandonButtons[btn] then
                classicAbandonButtons[btn]:Hide()
            end
        end
    end
    
    if MyQuestLogSettings.showLevels ~= false then
        local numQuests = 0
        for idx = 1, numEntries do
            local _, _, _, isHeader = GetQuestLogTitle(idx)
            if not isHeader then
                numQuests = numQuests + 1
            end
        end
        if QuestLogTitleText then
            QuestLogTitleText:SetText(string.format("Quest Log (%d/25)", numQuests))
        end
    end
    
    UpdateBottomButtons()
end

-- -------------------------------------------------------------
-- Build Classic In-Frame UI Elements (QuestLogFrame Fallback)
-- -------------------------------------------------------------
local function BuildMQSUI()
    if not QuestLogFrame then return end
    if shareZoneBtn then return end
    
    -- Share Zone / Share Dungeon Button
    shareZoneBtn = CreateFrame("Button", "MQS_InFrameShareZoneBtn", QuestLogFrame, "UIPanelButtonTemplate")
    shareZoneBtn:SetSize(106, 22)
    shareZoneBtn:SetPoint("BOTTOMLEFT", QuestLogFrame, "BOTTOMLEFT", 18, 38)
    shareZoneBtn:SetText("Share Zone (0)")
    local fontSz = shareZoneBtn:GetFontString()
    if fontSz then fontSz:SetFontObject("GameFontHighlightSmall") end
    shareZoneBtn:SetScript("OnClick", function()
        ShareQuests(MQS.matchingQuests)
    end)
    shareZoneBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local currentZone = GetRealZoneText() or "Current Zone"
        local isDungeon = MQS.DUNGEON_TO_QUEST_HEADERS[currentZone] ~= nil
        GameTooltip:AddLine(isDungeon and "Share Dungeon Quests" or "Share Zone Quests", 1, 0.82, 0)
        GameTooltip:AddLine("Matching for |cFFFFFFFF" .. currentZone .. "|r:", 1, 1, 1)
        if #MQS.matchingQuests == 0 then
            GameTooltip:AddLine("  (No matching quests in log)", 0.6, 0.6, 0.6)
        else
            for _, q in ipairs(MQS.matchingQuests) do
                local status = q.isShareable and "|cFF00FF00(Shareable)|r" or "|cFFFF0000(Solo)|r"
                GameTooltip:AddLine(string.format("  • [%s] %s %s", q.level, q.title, status), 0.9, 0.9, 0.9)
            end
        end
        GameTooltip:AddLine("Click to share matching quests with group.", 0.2, 1, 0.2, true)
        GameTooltip:Show()
    end)
    shareZoneBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Share All Button
    shareAllBtn = CreateFrame("Button", "MQS_InFrameShareAllBtn", QuestLogFrame, "UIPanelButtonTemplate")
    shareAllBtn:SetSize(62, 22)
    shareAllBtn:SetPoint("LEFT", shareZoneBtn, "RIGHT", 3, 0)
    shareAllBtn:SetText("Share All")
    local fontSa = shareAllBtn:GetFontString()
    if fontSa then fontSa:SetFontObject("GameFontHighlightSmall") end
    shareAllBtn:SetScript("OnClick", function()
        local allQuests = {}
        local num = GetNumEntries()
        for i = 1, num do
            local qTitle, isHeader, qID, _, isComplete, qLevel = GetQuestInfo(i)
            if qTitle and not isHeader then
                table.insert(allQuests, { index = i, questID = qID, title = qTitle, level = qLevel, isComplete = isComplete })
            end
        end
        ShareQuests(allQuests, "your quest log")
    end)
    shareAllBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Share All Quests", 1, 0.82, 0)
        GameTooltip:AddLine("Pushes all eligible quests in your log to group members.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    shareAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Req Questie Button
    reqQuestieBtn = CreateFrame("Button", "MQS_InFrameReqQuestieBtn", QuestLogFrame, "UIPanelButtonTemplate")
    reqQuestieBtn:SetSize(76, 22)
    reqQuestieBtn:SetPoint("LEFT", shareAllBtn, "RIGHT", 3, 0)
    reqQuestieBtn:SetText("Req Questie")
    local fontRq = reqQuestieBtn:GetFontString()
    if fontRq then fontRq:SetFontObject("GameFontHighlightSmall") end
    reqQuestieBtn:SetScript("OnClick", function()
        if not IsInGroup() then
            print("|cFFFF0000[MyQuestLog] Error: You must be in a party or raid to request Questie sharing.|r")
            return
        end
        local zoneText = GetRealZoneText()
        if not zoneText or IsSecret(zoneText) or type(zoneText) ~= "string" or zoneText == "" then
            zoneText = "Current Zone"
        end
        StaticPopup_Show("MQS_CONFIRM_QUESTIE_REQ", zoneText)
    end)
    reqQuestieBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Request Questie Share", 1, 0.82, 0)
        GameTooltip:AddLine("Opens a confirmation dialog to ask group members running Questie or MyQuestLog to share quests for the current zone or dungeon.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    reqQuestieBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    -- Auto-Share Checkbox
    cbAutoShare = CreateFrame("CheckButton", "MQS_InFrameAutoShareCB", QuestLogFrame, "UICheckButtonTemplate")
    cbAutoShare:SetSize(18, 18)
    cbAutoShare:SetPoint("LEFT", reqQuestieBtn, "RIGHT", 3, 0)
    local cbText = cbAutoShare:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbText:SetPoint("LEFT", cbAutoShare, "RIGHT", 1, 0)
    cbText:SetText("Auto")
    cbAutoShare:SetScript("OnClick", function(self)
        MyQuestLogSettings.autoShare = self:GetChecked()
        print("|cFF00FF00[MyQuestLog]|r Auto-share is now: " .. (MyQuestLogSettings.autoShare and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
    end)
    cbAutoShare:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auto-Share on Zone/Dungeon Change", 1, 0.82, 0)
        GameTooltip:AddLine("Automatically shares matching dungeon or zone quests when zoning with a group.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cbAutoShare:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cbAutoShare:SetChecked(MyQuestLogSettings.autoShare)
    
    -- Header Controls: Expand All, Collapse All & Search
    expandAllBtn = CreateFrame("Button", "MQS_InFrameExpandBtn", QuestLogFrame, "UIPanelButtonTemplate")
    expandAllBtn:SetSize(18, 18)
    expandAllBtn:SetPoint("TOPLEFT", QuestLogFrame, "TOPLEFT", 18, -40)
    expandAllBtn:SetText("+")
    expandAllBtn:SetScript("OnClick", function()
        ExpandQuestHeader(0)
        if QuestLog_Update then QuestLog_Update() end
    end)
    expandAllBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Expand All", 1, 0.82, 0)
        GameTooltip:AddLine("Expand all quest zone headers.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    expandAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    collapseAllBtn = CreateFrame("Button", "MQS_InFrameCollapseBtn", QuestLogFrame, "UIPanelButtonTemplate")
    collapseAllBtn:SetSize(18, 18)
    collapseAllBtn:SetPoint("LEFT", expandAllBtn, "RIGHT", 2, 0)
    collapseAllBtn:SetText("-")
    collapseAllBtn:SetScript("OnClick", function()
        CollapseQuestHeader(0)
        if QuestLog_Update then QuestLog_Update() end
    end)
    collapseAllBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Collapse All", 1, 0.82, 0)
        GameTooltip:AddLine("Collapse all quest zone headers.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    collapseAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    
    searchBox = CreateFrame("EditBox", "MQS_InFrameSearchBox", QuestLogFrame, "InputBoxTemplate")
    searchBox:SetSize(105, 18)
    searchBox:SetPoint("LEFT", collapseAllBtn, "RIGHT", 12, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject("GameFontHighlightSmall")
    
    cbReadyFilter = CreateFrame("CheckButton", "MQS_InFrameReadyFilterCB", QuestLogFrame, "UICheckButtonTemplate")
    cbReadyFilter:SetSize(18, 18)
    cbReadyFilter:SetPoint("LEFT", searchBox, "RIGHT", 4, 0)
    local cbReadyClassicText = cbReadyFilter:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbReadyClassicText:SetPoint("LEFT", cbReadyFilter, "RIGHT", 1, 0)
    cbReadyClassicText:SetText("Ready")
    cbReadyFilter:SetScript("OnClick", function(self)
        MQS.readyToTurnInFilter = self:GetChecked() and true or false
        if QuestLog_Update then QuestLog_Update() end
    end)
    cbReadyFilter:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Ready to Turn In Filter", 1, 0.82, 0)
        GameTooltip:AddLine("Highlight only completed quests ready to turn in.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cbReadyFilter:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cbReadyFilter:SetChecked(MQS.readyToTurnInFilter == true)
    
    local searchPlaceholder = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchPlaceholder:SetPoint("LEFT", searchBox, "LEFT", 2, 0)
    searchPlaceholder:SetText("Search quests...")
    
    local searchClearBtn = CreateFrame("Button", nil, searchBox)
    searchClearBtn:SetSize(14, 14)
    searchClearBtn:SetPoint("RIGHT", searchBox, "RIGHT", 0, 0)
    local clearText = searchClearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    clearText:SetPoint("CENTER")
    clearText:SetText("|cFF888888x|r")
    searchClearBtn:Hide()
    
    searchClearBtn:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
        MQS.currentFilter = nil
        searchPlaceholder:Show()
        searchClearBtn:Hide()
        if QuestLog_Update then QuestLog_Update() end
    end)
    
    searchBox:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        local trimmed = string.lower(text:gsub("^%s*(.-)%s*$", "%1"))
        if trimmed ~= "" then
            searchPlaceholder:Hide()
            searchClearBtn:Show()
            MQS.currentFilter = trimmed
        else
            searchPlaceholder:Show()
            searchClearBtn:Hide()
            MQS.currentFilter = nil
        end
        if QuestLog_Update then QuestLog_Update() end
    end)
    
    searchBox:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        MQS.currentFilter = nil
        searchPlaceholder:Show()
        searchClearBtn:Hide()
        if QuestLog_Update then QuestLog_Update() end
    end)
    
    if QuestLog_Update then
        hooksecurefunc("QuestLog_Update", EnhanceQuestLogTitles)
    end
    
    QuestLogFrame:HookScript("OnShow", function()
        UpdateBottomButtons()
        EnhanceQuestLogTitles()
    end)
end

-- =============================================================
-- Event Handlers
-- =============================================================
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
eventFrame:RegisterEvent("UI_INFO_MESSAGE")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("QUEST_ACCEPTED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

local function InitAddon()
    if not MyQuestLogSettings then
        MyQuestLogSettings = {}
    end
    for k, v in pairs(defaultSettings) do
        if MyQuestLogSettings[k] == nil then
            MyQuestLogSettings[k] = v
        end
    end
    
    RegisterPrefix(ADDON_PREFIX)
    RegisterPrefix(LEGACY_PREFIX)
    RegisterPrefix("Questie")
    RegisterPrefix("questie")
    
    MakeWorldMapMovable()
    MakeQuestLogMovable()
    EnsureQuestMapUI()
    BuildMQSUI()
    RestoreMapPosition()
    UpdateBottomButtons()
    
    if WorldMapFrame and not WorldMapFrame._mqsShowHooked then
        WorldMapFrame._mqsShowHooked = true
        WorldMapFrame:HookScript("OnShow", function()
            EnsureQuestMapUI()
            UpdateBottomButtons()
            C_Timer.After(0, function()
                if UpdateQuestMapHeaderShareButtons then
                    UpdateQuestMapHeaderShareButtons()
                end
            end)
        end)
    end
end

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3, arg4)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            InitAddon()
        else
            EnsureQuestMapUI()
            UpdateBottomButtons()
        end
        
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        InitAddon()
        
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        local currentZone = GetRealZoneText()
        if not currentZone or IsSecret(currentZone) or type(currentZone) ~= "string" or currentZone == "" then return end
        
        if currentZone ~= MQS.lastSharedZone then
            MQS.lastSharedZone = currentZone
            
            if MyQuestLogSettings.autoShare and IsInGroup() then
                C_Timer.After(3.0, function()
                    local delayedZone = GetRealZoneText()
                    if not delayedZone or IsSecret(delayedZone) or type(delayedZone) ~= "string" then return end
                    if IsInGroup() then
                        local currentQuests = GetCurrentZoneQuests()
                        local shareList = {}
                        for _, q in ipairs(currentQuests) do
                            if not HasEveryoneAccepted(q.title) and not MQS.groupShared[q.title] then
                                table.insert(shareList, q)
                            end
                        end
                        
                        if #shareList > 0 and IsAnyGroupMemberNearby() then
                            if not MyQuestLogSettings.silentShare then
                                print("|cFF00FF00[MyQuestLog]|r Auto-sharing quests for " .. delayedZone .. "...")
                            end
                            ShareQuests(shareList)
                        end
                    end
                end)
            end
        end
        
        UpdateBottomButtons()
        
    elseif event == "GROUP_ROSTER_UPDATE" then
        if not IsInGroup() then
            MQS.lastSharedZone = nil
            MQS.groupAccepted = {}
            MQS.groupShared = {}
            MQS.peerQuests = {}
            MQS.peerVersions = {}
            MQS.queue = {}
            MQS.isProcessingQueue = false
            MQS.currentlySharingQuest = nil
            MQS.waitingForShareResponse = false
            MQS.waitingForCombatEnd = false
            MQS.activeShareRecipients = nil
            MQS.receivedAnyFeedback = false
            MQS.shareRecipientTimerReset = false
            CancelShareTimers()
        else
            MQS:CleanGroupAcceptedCache()
        end
        UpdateBottomButtons()
        
    elseif event == "PLAYER_REGEN_ENABLED" then
        if MQS.waitingForCombatEnd then
            MQS.waitingForCombatEnd = false
            if #MQS.queue > 0 and IsInGroup() and not MQS.isProcessingQueue then
                C_Timer.After(0.5, function()
                    if not IsPlayerInCombat() and #MQS.queue > 0 and IsInGroup() and not MQS.isProcessingQueue then
                        ProcessQueue()
                    end
                end)
            end
        end
        
    elseif event == "QUEST_LOG_UPDATE" then
        UpdateBottomButtons()
        
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, text, channel, sender = arg1, arg2, arg3, arg4
        if IsSecret(prefix) or IsSecret(text) or IsSecret(sender) then return end
        if (prefix == ADDON_PREFIX or prefix == LEGACY_PREFIX) and type(text) == "string" then
            local playerName = UnitName("player")
            local shortSender = GetShortName(sender)
            local shortPlayer = GetShortName(playerName)
            
            if shortSender and shortSender ~= shortPlayer then
                local cmd, data = string.match(text, "^([^:]+):?(.*)$")
                if cmd == "PING" then
                    MQS.peerVersions[shortSender] = data or "1.0.0"
                    SendAddonMsg(ADDON_PREFIX, "PONG:1.0.0")
                    MQS:SendQuestSync()
                elseif cmd == "PONG" then
                    MQS.peerVersions[shortSender] = data or "1.0.0"
                    MQS:SendQuestSync()
                elseif cmd == "SYNC" then
                    MQS.peerQuests[shortSender] = {}
                    if data and data ~= "" and not IsSecret(data) then
                        for pair in string.gmatch(data, "([^;]+)") do
                            local qIDStr, statusStr = string.match(pair, "^(%d+)=(%d+)$")
                            if qIDStr and statusStr then
                                local qID = tonumber(qIDStr)
                                local status = tonumber(statusStr)
                                MQS.peerQuests[shortSender][qID] = { status = status }
                            end
                        end
                    end
                elseif cmd == "REQ_SHARE" then
                    local requestedZone = (data and data ~= "" and not IsSecret(data)) and data or GetRealZoneText()
                    local currentQuests = GetCurrentZoneQuests()
                    local shareList = {}
                    for _, q in ipairs(currentQuests) do
                        if not HasEveryoneAccepted(q.title) and not MQS.groupShared[q.title] then
                            table.insert(shareList, q)
                        end
                    end
                    if #shareList > 0 and IsAnyGroupMemberNearby() then
                        if not MyQuestLogSettings.silentShare and not IsSecret(requestedZone) then
                            print("|cFF00FF00[MyQuestLog]|r Auto-responding to quest share request for " .. tostring(requestedZone) .. "...")
                        end
                        ShareQuests(shareList)
                    end
                end
            end
        end
        
    elseif event == "CHAT_MSG_SYSTEM" then
        local msg = arg1
        if not msg or IsSecret(msg) or type(msg) ~= "string" then return end
        
        if ERR_QUEST_ACCEPTED_S and not IsSecret(ERR_QUEST_ACCEPTED_S) then
            local acceptedPattern = ERR_QUEST_ACCEPTED_S:gsub("%%s", "(.+)")
            local ok, name, quest = pcall(string.match, msg, acceptedPattern)
            if ok and name and quest and not IsSecret(name) and not IsSecret(quest) then
                name = name:gsub("^%s*(.-)%s*$", "%1")
                quest = quest:gsub("^%s*(.-)%s*$", "%1")
                local shortName = GetShortName(name)
                if not MQS.groupAccepted[quest] then
                    MQS.groupAccepted[quest] = {}
                end
                MQS.groupAccepted[quest][shortName] = true
            end
        end
        
        if ERR_QUEST_ALREADY_DONE_S and not IsSecret(ERR_QUEST_ALREADY_DONE_S) then
            local donePattern = ERR_QUEST_ALREADY_DONE_S:gsub("%%s", "(.+)")
            local ok, name = pcall(string.match, msg, donePattern)
            if ok and name and not IsSecret(name) and MQS.currentlySharingQuest then
                local shortName = GetShortName(name:gsub("^%s*(.-)%s*$", "%1"))
                if not MQS.groupAccepted[MQS.currentlySharingQuest] then
                    MQS.groupAccepted[MQS.currentlySharingQuest] = {}
                end
                MQS.groupAccepted[MQS.currentlySharingQuest][shortName] = true
            end
        end
        
        HandleQuestShareFeedback(msg)
        
    elseif event == "UI_INFO_MESSAGE" then
        HandleQuestShareFeedback(arg2)
        
    elseif event == "QUEST_ACCEPTED" then
        if IsSecret(arg1) or IsSecret(arg2) then return end
        
        local questIndex, questID = nil, nil
        if type(arg2) == "number" and arg2 > 0 then
            questIndex = arg1
            questID = arg2
        elseif type(arg1) == "number" and arg1 > 0 then
            questID = arg1
            if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
                local fetched = C_QuestLog.GetLogIndexForQuestID(questID)
                if type(fetched) == "number" and fetched > 0 then
                    questIndex = fetched
                end
            end
        end
        
        if questIndex and type(questIndex) == "number" and questIndex > 0 then
            local title, _, qID, _, _, level = GetQuestInfo(questIndex)
            if title and not IsSecret(title) then
                local colorHex = GetDifficultyColorHex(level)
                print(string.format("|cFF00FF00[MyQuestLog]|r Quest Accepted: %s[%s] %s|r", colorHex, tostring(level or "?"), title))
            end
        end
        
        if MyQuestLogSettings and MyQuestLogSettings.autoShareOnAccept and IsInGroup() and (questID or questIndex) then
            C_Timer.After(0.5, function()
                if not MyQuestLogSettings or not MyQuestLogSettings.autoShareOnAccept or not IsInGroup() then return end
                if not IsAnyGroupMemberNearby() then return end
                
                local idx = questIndex
                if questID and type(questID) == "number" and questID > 0 and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
                    local fetched = C_QuestLog.GetLogIndexForQuestID(questID)
                    if type(fetched) == "number" and fetched > 0 then
                        idx = fetched
                    end
                end
                if not idx or type(idx) ~= "number" or idx <= 0 then return end
                
                local title, isHeader, qID, _, isComplete, level = GetQuestInfo(idx)
                if not title or isHeader or IsSecret(title) or type(title) ~= "string" or title == "" then return end
                
                local effectiveID = qID or questID
                if not IsQuestShareable(idx, effectiveID) then return end
                if MQS.groupShared[title] or HasEveryoneAccepted(title) then return end
                
                ShareQuests({
                    {
                        index = idx,
                        questID = effectiveID,
                        title = title,
                        level = level,
                        isComplete = isComplete,
                        isShareable = true,
                    },
                }, title)
            end)
        end
    end
end)

-- =============================================================
-- Slash Commands
-- =============================================================
SLASH_MYQUESTLOG1 = "/mql"
SLASH_MYQUESTLOG2 = "/myquestlog"
SLASH_MYQUESTLOG3 = "/mqs"
SLASH_MYQUESTLOG4 = "/myquestshare"
SlashCmdList["MYQUESTLOG"] = function(msg)
    local cmd = string.lower(string.match(msg or "", "^%s*(%S*)") or "")
    if cmd == "share" then
        local quests = GetCurrentZoneQuests()
        ShareQuests(quests)
    elseif cmd == "all" then
        local allQuests = {}
        local num = GetNumEntries()
        for i = 1, num do
            local qTitle, isHeader, qID, _, isComplete, qLevel = GetQuestInfo(i)
            if qTitle and not isHeader then
                table.insert(allQuests, { index = i, questID = qID, title = qTitle, level = qLevel, isComplete = isComplete })
            end
        end
        ShareQuests(allQuests, "your quest log")
    elseif cmd == "questie" or cmd == "reqquestie" then
        MQS:RequestQuestieShare()
    elseif cmd == "req" or cmd == "reqmql" or cmd == "reqmqs" or cmd == "mqlshare" then
        MQS:RequestMQSShare()
    elseif cmd == "auto" then
        MyQuestLogSettings.autoShare = not MyQuestLogSettings.autoShare
        print("|cFF00FF00[MyQuestLog]|r Auto-share is now: " .. (MyQuestLogSettings.autoShare and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        if cbAutoShare then
            cbAutoShare:SetChecked(MyQuestLogSettings.autoShare)
        end
        if MQS.qmCbAuto then
            MQS.qmCbAuto:SetChecked(MyQuestLogSettings.autoShare)
        end
    elseif cmd == "pickup" or cmd == "autoaccept" then
        MyQuestLogSettings.autoShareOnAccept = not MyQuestLogSettings.autoShareOnAccept
        print("|cFF00FF00[MyQuestLog]|r Auto-share on quest pickup is now: " .. (MyQuestLogSettings.autoShareOnAccept and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        if MQS.qmCbAutoAccept then
            MQS.qmCbAutoAccept:SetChecked(MyQuestLogSettings.autoShareOnAccept == true)
        end
    elseif cmd == "ready" or cmd == "turnin" then
        MQS.readyToTurnInFilter = not MQS.readyToTurnInFilter
        print("|cFF00FF00[MyQuestLog]|r Ready to Turn In filter is now: " .. (MQS.readyToTurnInFilter and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        if QuestLogQuests_Update then
            pcall(QuestLogQuests_Update)
        elseif QuestMapFrame_UpdateAll then
            pcall(QuestMapFrame_UpdateAll)
        elseif QuestLog_Update then
            QuestLog_Update()
        end
        UpdateBottomButtons()
    elseif cmd == "levels" then
        MyQuestLogSettings.showLevels = not MyQuestLogSettings.showLevels
        print("|cFF00FF00[MyQuestLog]|r Quest level tags are now: " .. (MyQuestLogSettings.showLevels and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        if QuestLog_Update then QuestLog_Update() end
    elseif cmd == "resetmap" or cmd == "reset" then
        if WorldMapFrame then
            WorldMapFrame:ClearAllPoints()
            WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            if MyQuestLogSettings then
                MyQuestLogSettings.mapPosition = nil
            end
            print("|cFF00FF00[MyQuestLog]|r Quest & Map window position reset to screen center.|r")
        end
    elseif cmd == "status" then
        local zone = GetRealZoneText() or "Unknown"
        local matching = GetCurrentZoneQuests()
        local readyCount = GetReadyToTurnInData()
        print("|cFFFFD100[MyQuestLog Status]|r")
        print("  Current Zone: |cFFFFFFFF" .. zone .. "|r")
        print("  Matching Quests: |cFFFFFFFF" .. #matching .. "|r")
        print("  Ready to Turn In: |cFFFFFFFF" .. readyCount .. "|r")
        print("  Ready to Turn In Filter: " .. (MQS.readyToTurnInFilter and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        print("  Auto-Share on Zone: " .. (MyQuestLogSettings.autoShare and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        print("  Auto-Share on Pickup: " .. (MyQuestLogSettings.autoShareOnAccept and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        print("  Smart-Share: " .. (MyQuestLogSettings.smartShare and "|cFF00FF00Enabled|r" or "|cFFFF0000Disabled|r"))
        print("  In Group: " .. (IsInGroup() and "|cFF00FF00Yes|r" or "|cFFFF0000No|r"))
    else
        print("|cFFFFD100[MyQuestLog Commands]|r |cFFAAAAAA(aliases: /myquestlog, /mqs)|r")
        print("  |cFFFFFFFF/mql share|r - Share current zone/dungeon quests with group")
        print("  |cFFFFFFFF/mql all|r - Share all shareable quests in log")
        print("  |cFFFFFFFF/mql ready|r - Toggle Ready to Turn In quest filter")
        print("  |cFFFFFFFF/mql auto|r - Toggle automatic sharing on zone change")
        print("  |cFFFFFFFF/mql pickup|r - Toggle automatic sharing when picking up a new quest")
        print("  |cFFFFFFFF/mql resetmap|r - Reset quest/map window position to center")
        print("  |cFFFFFFFF/mql levels|r - Toggle quest levels & difficulty tags")
        print("  |cFFFFFFFF/mql questie|r - Request quest shares from Questie users")
        print("  |cFFFFFFFF/mql req|r - Request quest shares from MyQuestLog users")
        print("  |cFFFFFFFF/mql status|r - Display current zone matching status")
    end
end
