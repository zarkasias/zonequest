-- ZoneQuests
-- Filters the quest tracker to the quests for your current zone.
-- Toggle with the "Current zone only" checkbox above the tracker, or /zq.
-- While the filter is on, your own choices win: untrack a quest and it stays
-- hidden; track one from another zone and it stays pinned.

local addonName, ns = ...

local PREFIX = "|cff33ff99ZoneQuests|r: "

local db       -- saved settings (ZoneQuestsDB)
local checkbox -- the checkbox above the tracker
local pendingApply = false
local refreshQueued = false

----------------------------------------
-- Settings
----------------------------------------
local function InitDB()
    ZoneQuestsDB = ZoneQuestsDB or {}
    db = ZoneQuestsDB
    if db.enabled == nil then
        db.enabled = false
    end
    db.hidden = db.hidden or {} -- questID -> true: untracked by the player
    db.pinned = db.pinned or {} -- questID -> true: tracked by the player
end

----------------------------------------
-- Helpers
----------------------------------------
local function ToSet(list)
    local set = {}
    for _, value in ipairs(list) do
        set[value] = true
    end
    return set
end

-- Every quest currently in the log, as a set.
local function GetLogQuestIDs()
    local set = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID then
            set[info.questID] = true
        end
    end
    return set
end

----------------------------------------
-- Data: which quests belong to the current zone
-- A quest counts if it is filed under this zone in the quest log,
-- or if it has an objective or turn-in on this zone's map.
----------------------------------------
local function GetZoneQuests(zone)
    local quests = {}
    local currentHeader = nil

    local onMap = {}
    local mapID = C_Map.GetBestMapForUnit("player")
    if mapID then
        for _, q in ipairs(C_QuestLog.GetQuestsOnMap(mapID) or {}) do
            onMap[q.questID] = true
        end
    end

    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                currentHeader = info.title
            elseif currentHeader == zone or onMap[info.questID] then
                table.insert(quests, {
                    questID = info.questID,
                    title   = info.title,
                    level   = info.level,
                })
            end
        end
    end

    return quests
end

----------------------------------------
-- Tracker
----------------------------------------
local function GetWatchedQuestIDs()
    local ids = {}
    for i = 1, C_QuestLog.GetNumQuestWatches() do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if id then
            table.insert(ids, id)
        end
    end
    return ids
end

-- Change the tracker to show exactly these quests.
-- Only adds or removes what differs, so it never triggers a refresh loop.
local function SetWatchedQuests(ids)
    local wanted = {}
    for _, id in ipairs(ids) do
        if C_QuestLog.GetLogIndexForQuestID(id) then
            wanted[id] = true
        end
    end

    local current = ToSet(GetWatchedQuestIDs())

    for id in pairs(current) do
        if not wanted[id] then
            C_QuestLog.RemoveQuestWatch(id)
        end
    end

    for id in pairs(wanted) do
        if not current[id] then
            C_QuestLog.AddQuestWatch(id)
        end
    end
end

----------------------------------------
-- Player choices
-- Compare the tracker now with what we set last time. Anything that
-- changed in between was the player's doing, so remember it.
----------------------------------------
local function LearnPlayerChoices(inLog)
    if not db.lastApplied then return end

    local current = ToSet(GetWatchedQuestIDs())

    -- we tracked it, it's gone, and it's still in the log: the player untracked it
    for id in pairs(db.lastApplied) do
        if not current[id] and inLog[id] then
            db.hidden[id] = true
            db.pinned[id] = nil
        end
    end

    -- we didn't track it, now it's tracked, and it was already in the log:
    -- the player tracked it (newly accepted quests don't count)
    for id in pairs(current) do
        if not db.lastApplied[id] and db.lastLog and db.lastLog[id] then
            db.pinned[id] = true
            db.hidden[id] = nil
        end
    end
end

-- Forget choices for quests that have left the log (turned in or abandoned).
local function PruneChoices(inLog)
    for id in pairs(db.hidden) do
        if not inLog[id] then db.hidden[id] = nil end
    end
    for id in pairs(db.pinned) do
        if not inLog[id] then db.pinned[id] = nil end
    end
end

----------------------------------------
-- Filter
----------------------------------------
local function ApplyFilter()
    if InCombatLockdown() then
        pendingApply = true -- apply when combat ends
        return
    end
    pendingApply = false

    if db.enabled then
        local zone = GetRealZoneText()
        if zone == nil or zone == "" then
            C_Timer.After(1, ApplyFilter) -- zone not known yet (loading, boats)
            return
        end

        -- remember the player's own tracking before we change it
        if not db.savedWatches then
            db.savedWatches = GetWatchedQuestIDs()
        end

        local inLog = GetLogQuestIDs()
        LearnPlayerChoices(inLog)
        PruneChoices(inLog)

        local ids = {}
        for _, quest in ipairs(GetZoneQuests(zone)) do
            if not db.hidden[quest.questID] then
                table.insert(ids, quest.questID)
            end
        end
        for id in pairs(db.pinned) do
            table.insert(ids, id)
        end
        SetWatchedQuests(ids)

        -- what the tracker shows now, so next time we can spot the player's changes
        db.lastApplied = ToSet(GetWatchedQuestIDs())
        db.lastLog = inLog
    elseif db.savedWatches then
        -- filter turned off: restore the player's own tracking
        SetWatchedQuests(db.savedWatches)
        db.savedWatches = nil
        db.lastApplied = nil
        db.lastLog = nil
    end
end

-- Collapse bursts of events into a single refresh.
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.5, function()
        refreshQueued = false
        if db and db.enabled then
            ApplyFilter()
        end
    end)
end

-- The one place the setting changes, so the checkbox and /zq stay in sync.
local function SetEnabled(enabled)
    db.enabled = enabled
    if checkbox then
        checkbox:SetChecked(enabled)
    end
    ApplyFilter()
end

----------------------------------------
-- UI
----------------------------------------
local function CreateCheckbox()
    checkbox = CreateFrame("CheckButton", nil, UIParent, "UICheckButtonTemplate")
    checkbox:SetSize(22, 22)
    checkbox:SetPoint("BOTTOMLEFT", ObjectiveTrackerFrame, "TOPLEFT", 0, 0)

    local label = checkbox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", checkbox, "RIGHT", 2, 0)
    label:SetText("Current zone only")

    checkbox:SetChecked(db.enabled)
    checkbox:SetScript("OnClick", function(self)
        SetEnabled(self:GetChecked())
    end)
end

----------------------------------------
-- Debug: /zq debug
----------------------------------------
local function CountKeys(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function PrintDebug()
    local zone = GetRealZoneText()
    local mapID = C_Map.GetBestMapForUnit("player")
    local quests = GetZoneQuests(zone)

    print(PREFIX .. zone .. " (map " .. tostring(mapID) .. "), "
        .. #quests .. " quests, filter " .. (db.enabled and "ON" or "OFF")
        .. ", " .. CountKeys(db.hidden) .. " hidden, "
        .. CountKeys(db.pinned) .. " pinned")

    for _, quest in ipairs(quests) do
        local note = db.hidden[quest.questID] and "  (hidden)" or ""
        print("  [" .. quest.level .. "] " .. quest.title .. note)
    end
end

----------------------------------------
-- Slash command
--   /zq        toggle the filter
--   /zq debug  print details
--   /zq reset  forget hidden and pinned quests
----------------------------------------
SLASH_ZONEQUESTS1 = "/zq"
SlashCmdList.ZONEQUESTS = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "debug" then
        PrintDebug()
    elseif msg == "reset" then
        wipe(db.hidden)
        wipe(db.pinned)
        db.lastApplied = nil
        print(PREFIX .. "hidden and pinned quests cleared")
        ApplyFilter()
    else
        SetEnabled(not db.enabled)
        print(PREFIX .. "zone filter " .. (db.enabled and "ON" or "OFF"))
    end
end

----------------------------------------
-- Events
----------------------------------------
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        InitDB()
        CreateCheckbox()
        ApplyFilter()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then
            ApplyFilter()
        end
    else
        -- zone changes, loading screens, quest log and tracker changes
        QueueRefresh()
    end
end)
