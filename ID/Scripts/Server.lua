local accSys = exports["[TOM]Accounts"]

-- /id uses the live account fields maintained by the Accounts resource.
-- The old script queried obsolete pMember/pRank fields and used getPlayerAcc,
-- which did not match this gamemode's current pFaction/pFactionRank schema.
local factionNames = {
    [0] = "Civilian",
    [1] = "PD",
    [2] = "FBI",
    [3] = "NG",
    [4] = "Medic",
    [5] = "Civilian",
    [6] = "Training",
    [7] = "Khabar Negari",
    [9] = "Mechanic"
}

local function cleanName(name)
    return tostring(name or ""):gsub("#%x%x%x%x%x%x", "")
end

local function send(player, message, r, g, b)
    outputChatBox("#55c8ff[ID] #ffffff" .. message, player, r or 255, g or 255, b or 255, true)
end

local function idLog(stage, details, level)
    outputDebugString("[ID-SOURCE][" .. tostring(stage) .. "] " .. tostring(details or ""), level or 3)
end

local function safeAccountValue(target, key)
    local ok, value = pcall(function()
        return accSys:GetPlayerData(target, key)
    end)
    if not ok then
        idLog("ACCOUNT_EXPORT_ERROR", key .. " => " .. tostring(value), 1)
        return nil, tostring(value)
    end
    if value == nil or value == false then
        idLog("ACCOUNT_EMPTY", key .. " returned " .. tostring(value), 2)
    end
    return value
end

local function runIDDiagnostics(requester, target)
    if not isElement(target) or getElementType(target) ~= "player" then
        idLog("DEBUG_TARGET_INVALID", tostring(target), 2)
        send(requester, "DEBUG FAILED: target invalid.", 255, 80, 80)
        return
    end

    local res = getResourceFromName("[TOM]Accounts")
    local state = res and getResourceState(res) or "resource-not-found"
    local keys = {"pID","pLevel","pSkin","pGender","pRegisterDate","pFaction","pFactionRank"}
    local values = {}
    for _, key in ipairs(keys) do
        local value, err = safeAccountValue(target, key)
        values[key] = value
        idLog("ACCOUNT_VALUE", key .. "=" .. tostring(value) .. (err and (" error="..err) or ""))
    end

    local payload = getPlayerCardData(target)
    idLog("DIAGNOSTIC_SUMMARY",
        "requester="..getPlayerName(requester)
        .." target="..getPlayerName(target)
        .." Accounts="..tostring(state)
        .." loggedIn="..tostring(getElementData(target,"loggedIn"))
        .." elementID="..tostring(getElementData(target,"ID"))
        .." levelPlayer="..tostring(getElementData(target,"levelPlayer"))
        .." model="..tostring(getElementModel(target))
        .." payload="..(payload and toJSON(payload) or "false"), 3)

    send(requester, "DEBUG: Accounts="..tostring(state)
        .." | loggedIn="..tostring(getElementData(target,"loggedIn")), 100,220,255)
    for _, key in ipairs(keys) do
        send(requester, key.." = "..tostring(values[key]), 220,220,220)
    end
    send(requester, "Element ID="..tostring(getElementData(target,"ID"))
        .." | levelPlayer="..tostring(getElementData(target,"levelPlayer"))
        .." | currentModel="..tostring(getElementModel(target)), 100,220,255)
    send(requester, "Card payload: "..(payload and toJSON(payload) or "FAILED"), 100,220,255)

    triggerClientEvent(requester, "id:debugClient", resourceRoot, {
        target = getPlayerName(target),
        serverPayload = payload
    })
end

-- Authenticated client telemetry for the ID/CEF diagnostic pipeline.
addEvent("id:clientDiagnostic", true)
addEventHandler("id:clientDiagnostic", root, function(stage, details)
    local player = client
    if not isElement(player) or source ~= resourceRoot then return end
    idLog("CLIENT_"..tostring(stage), "player="..cleanName(getPlayerName(player)).." details="..tostring(details), 3)
end)
addEventHandler("onResourceStart", resourceRoot, function()
    local accountsResource = getResourceFromName("[TOM]Accounts")
    local accountsState = accountsResource and getResourceState(accountsResource) or "resource-not-found"
    idLog("RESOURCE_START", "ID server script loaded; Accounts state="..tostring(accountsState), 3)
end)

addEventHandler("onPlayerLogin", root, function()
    local target = source
    setTimer(function()
        if isElement(target) then
            idLog("PLAYER_LOGIN", getPlayerName(target)
                .." loggedIn="..tostring(getElementData(target,"loggedIn"))
                .." pID="..tostring(safeAccountValue(target,"pID"))
                .." pLevel="..tostring(safeAccountValue(target,"pLevel"))
                .." levelPlayer="..tostring(getElementData(target,"levelPlayer")), 3)
        end
    end, 1500, 1)
end)

-- Shared player-card data source used by both /id and the F1 profile.
-- Keep account field names and skin selection identical to the ID card.
function getPlayerCardData(target)
    if not isElement(target) or getElementType(target) ~= "player"
        or getElementData(target, "loggedIn") ~= true then
        return false
    end

    local function account(key, fallback)
        local ok, value = pcall(function()
            return accSys:GetPlayerData(target, key)
        end)
        if not ok or value == nil or value == false then
            return fallback
        end
        return value
    end

    local factionID = tonumber(account("pFaction", 0)) or 0
    local factionRank = tonumber(account("pFactionRank", 0)) or 0
    local sexID = tonumber(account("pGender"))
    local faction = factionNames[factionID] or "Civilian"
    local rankText = (factionID == 0 or factionID == 5) and ""
        or (factionRank >= 7 and " (Leader)"
        or (factionRank > 0 and (" (Rank " .. factionRank .. ")") or ""))

    return {
        name = getPlayerName(target),
        level = tostring(account("pLevel", getElementData(target, "levelPlayer") or "?")),
        registered = tostring(account("pRegisterDate", "?")),
        gender = sexID == 1 and "Mard" or (sexID == 2 and "Zan" or "Namaloom"),
        reff = tostring(account("pReferral", account("pReferal", account("pRefferal", account("pReff",
            getElementData(target, "Referral") or getElementData(target, "referral") or "?"))))),
        id = tostring(account("pID", getElementData(target, "ID") or "?")),
        faction = faction .. rankText,
        skin = tonumber(getElementModel(target)) or 0,
        savedSkin = tonumber(account("pSkin", 0)) or 0
    }
end

-- /debug source ID and /debugid both run the same full diagnostic.
local function debugIDCommand(requester, _, scope, resourceName)
    local target = requester
    if scope and scope ~= "" and scope ~= "source" then
        local wanted = string.lower(cleanName(scope))
        target = nil
        for _, candidate in ipairs(getElementsByType("player")) do
            local pid = tostring(getElementData(candidate,"ID") or "")
            local accID = tostring(safeAccountValue(candidate,"pID") or "")
            if string.lower(cleanName(getPlayerName(candidate))) == wanted
                or pid == scope or accID == scope then
                target = candidate
                break
            end
        end
    elseif scope == "source" and resourceName and string.lower(resourceName) ~= "id" then
        send(requester, "Usage: /debug source ID", 255,190,60)
        return
    end
    if not target then
        send(requester, "DEBUG: target not found.", 255,80,80)
        idLog("DEBUG_TARGET_NOT_FOUND", "query="..tostring(scope), 2)
        return
    end
    idLog("DEBUG_COMMAND", "requested by "..getPlayerName(requester).." for "..getPlayerName(target), 3)
    runIDDiagnostics(requester, target)
end
addCommandHandler("debugid", debugIDCommand)
addCommandHandler("debug", function(player, _, arg1, arg2)
    if string.lower(tostring(arg1 or "")) == "source"
        and string.lower(tostring(arg2 or "")) == "id" then
        send(player, "ID source diagnostic started. Check server console and F8.", 100,220,255)
        debugIDCommand(player, "debugid")
    end
end)

addCommandHandler("id", function(player, _, search)
    idLog("ID_COMMAND", "caller="..getPlayerName(player).." query="..tostring(search), 3)
    if not search or search == "" then
        send(player, "Estefade: /id <ID ya esm player>", 255, 190, 60)
        return
    end

    local query = string.lower(cleanName(search))
    local matches, exact = {}, nil

    for _, target in ipairs(getElementsByType("player")) do
        if getElementData(target, "loggedIn") == true then
            local targetName = cleanName(getPlayerName(target))
            local visibleID = tonumber(getElementData(target, "ID"))
            local accountID = tonumber(safeAccountValue(target, "pID"))
            local isID = (visibleID and tostring(visibleID) == query)
                or (accountID and tostring(accountID) == query)
            local lowerName = string.lower(targetName)

            if isID or lowerName == query then
                exact = target
                break
            elseif lowerName:find(query, 1, true) then
                matches[#matches + 1] = target
            end
        end
    end

    local target = exact
    if not target and #matches == 1 then
        target = matches[1]
    elseif not target and #matches > 1 then
        send(player, "Chand player ba in esm peyda shod. Lotfan esm daghigh-tar vared konid:", 255, 190, 60)
        for _, matched in ipairs(matches) do
            send(player, cleanName(getPlayerName(matched)) .. " (ID: " .. tostring(safeAccountValue(matched, "pID") or getElementData(matched, "ID") or "?") .. ")")
        end
        return
    end

    if not isElement(target) then
        send(player, "Player peyda nashod. ID ya esm ra check konid.", 255, 90, 90)
        return
    end

    -- Use the same complete data builder as the F1 profile. This prevents
    -- positional event arguments and account fields from getting out of sync.
    local data = getPlayerCardData(target)
    if not data then
        send(player, "Etelaate account-e in player dar dastres nist.", 255, 90, 90)
        return
    end
    idLog("ID_TARGET_FOUND", "caller="..getPlayerName(player).." target="..getPlayerName(target), 3)
    idLog("ID_PAYLOAD", toJSON(data), 3)
    local sent = triggerClientEvent(player, "showPlayerInfo", player, data)
    idLog("ID_EVENT_SENT", "targetClient="..getPlayerName(player).." result="..tostring(sent), sent and 3 or 1)
end)
