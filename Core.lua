-- ZoneQuests
-- Filters the quest tracker to the quests for your current zone.
-- Toggle with the "Current zone only" checkbox above the tracker, or /zq.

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

    local current = {}
    for _, id in ipairs(GetWatchedQuestIDs()) do
        current[id] = true
    end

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

        local ids = {}
        for _, quest in ipairs(GetZoneQuests(zone)) do
            table.insert(ids, quest.questID)
        end
        SetWatchedQuests(ids)
    elseif db.savedWatches then
        -- filter turned off: restore the player's own tracking
        SetWatchedQuests(db.savedWatches)
        db.savedWatches = nil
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
local function PrintDebug()
    local zone = GetRealZoneText()
    local mapID = C_Map.GetBestMapForUnit("player")
    local quests = GetZoneQuests(zone)

    print(PREFIX .. zone .. " (map " .. tostring(mapID) .. "), "
        .. #quests .. " quests, filter " .. (db.enabled and "ON" or "OFF"))

    for _, quest in ipairs(quests) do
        print("  [" .. quest.level .. "] " .. quest.title)
    end
end

----------------------------------------
-- Slash command: /zq toggles, /zq debug prints details
----------------------------------------
SLASH_ZONEQUESTS1 = "/zq"
SlashCmdList.ZONEQUESTS = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "debug" then
        PrintDebug()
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
        -- zone changes, loading screens and quest log changes
        QueueRefresh()
    end
end)
