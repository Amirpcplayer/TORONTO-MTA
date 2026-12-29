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
        id = tostring(account("pID", getElementData(target, "ID") or "?")),
        faction = faction .. rankText,
        skin = tonumber(getElementModel(target)) or 0,
        savedSkin = tonumber(account("pSkin", 0)) or 0
    }
end

-- Deep diagnostic command: /debugid [player ID/name]
-- It reports the exact values read from Accounts and the payload sent to CEF.
addCommandHandler("debugid", function(requester, _, search)
    local target = requester
    if search and search ~= "" then
        local wanted = string.lower(cleanName(search))
        target = nil
        for _, candidate in ipairs(getElementsByType("player")) do
            if getElementData(candidate, "loggedIn") == true then
                local pid = tonumber(getElementData(candidate, "ID"))
                local accID = tonumber(getElementData(candidate, "pID"))
                local name = string.lower(cleanName(getPlayerName(candidate)))
                if name == wanted or (pid and tostring(pid) == wanted)
                    or (accID and tostring(accID) == wanted) then
                    target = candidate
                    break
                end
            end
        end
    end

    if not isElement(target) then
        send(requester, "DEBUG: target not found.", 255, 80, 80)
        return
    end

    local resource = getResourceFromName("[TOM]Accounts")
    local state = resource and getResourceState(resource) or "missing"
    local keys = {"pID","pLevel","pSkin","pGender","pRegisterDate","pFaction","pFactionRank"}
    local raw = {}
    for _, key in ipairs(keys) do
        local ok, value = pcall(function()
            return accSys:GetPlayerData(target, key)
        end)
        raw[key] = ok and tostring(value) or ("EXPORT_ERROR: "..tostring(value))
    end

    local card = getPlayerCardData(target) or {}
    outputDebugString("[ID-DEBUG] requester="..getPlayerName(requester)
        .." target="..getPlayerName(target)
        .." AccountsState="..tostring(state)
        .." loggedIn="..tostring(getElementData(target,"loggedIn"))
        .." elementID="..tostring(getElementData(target,"ID"))
        .." levelPlayer="..tostring(getElementData(target,"levelPlayer"))
        .." model="..tostring(getElementModel(target))
        .." account={"..table.concat({
            "pID="..raw.pID, "pLevel="..raw.pLevel, "pSkin="..raw.pSkin,
            "pGender="..raw.pGender, "pRegisterDate="..raw.pRegisterDate,
            "pFaction="..raw.pFaction, "pFactionRank="..raw.pFactionRank
        }, ", ").."}"
        .." payload={"..table.concat({
            "id="..tostring(card.id), "level="..tostring(card.level),
            "skin="..tostring(card.skin), "savedSkin="..tostring(card.savedSkin),
            "faction="..tostring(card.faction)
        }, ", ").."}", 3)

    send(requester, "DEBUG target: "..cleanName(getPlayerName(target))
        .." | Accounts: "..tostring(state)
        .." | loggedIn: "..tostring(getElementData(target,"loggedIn")), 100,220,255)
    for _, key in ipairs(keys) do
        send(requester, key.." = "..tostring(raw[key]), 220,220,220)
    end
    send(requester, "Element ID="..tostring(getElementData(target,"ID"))
        .." | levelPlayer="..tostring(getElementData(target,"levelPlayer"))
        .." | model="..tostring(getElementModel(target)), 100,220,255)
    send(requester, "Payload ID="..tostring(card.id)
        .." | Level="..tostring(card.level)
        .." | Skin="..tostring(card.skin)
        .." | SavedSkin="..tostring(card.savedSkin), 100,220,255)

    triggerClientEvent(requester, "id:debugClient", resourceRoot, {
        target = getPlayerName(target),
        browserReady = false
    })
end)

addCommandHandler("id", function(player, _, search)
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
            local accountID = tonumber(accSys:GetPlayerData(target, "pID"))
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
            send(player, cleanName(getPlayerName(matched)) .. " (ID: " .. tostring(accSys:GetPlayerData(matched, "pID") or getElementData(matched, "ID") or "?") .. ")")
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
    triggerClientEvent(player, "showPlayerInfo", player, data)
end)
