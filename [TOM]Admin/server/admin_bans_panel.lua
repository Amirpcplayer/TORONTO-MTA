-- TORONTO rank-based ban management panel.
-- Access is intentionally independent from ACL permissions.
local function hasBansPanelAccess(player)
    if not isElement(player) or getElementType(player) ~= "player" then
        return false
    end

    if getElementData(player, "loggedIn") ~= true then
        return false
    end

    local ok, rank = pcall(function()
        return exports["[TOM]Accounts"]:GetPlayerData(player, "pAdmin")
    end)

    return ok and (tonumber(rank) or 0) > 13
end

local function sendBansList(player)
    if not hasBansPanelAccess(player) then
        if isElement(player) then
            outputChatBox("Access denied: Admin Rank 14 or higher is required.", player, 255, 80, 80)
        end
        return false
    end

    local result = {}
    for _, ban in ipairs(getBans()) do
        local serial = getBanSerial(ban)
        local ip = getBanIP(ban)
        result[#result + 1] = {
            keyType = serial and "serial" or (ip and "ip" or "none"),
            key = serial or ip or "",
            nickname = getBanUsername(ban) or getBanNick(ban) or "Unknown",
            ip = ip or "-",
            serial = serial or "-",
            admin = getBanAdmin(ban) or "Unknown",
            bannedAt = tonumber(getBanTime(ban)) or 0,
            reason = getBanReason(ban) or "-",
            unbanTime = tonumber(getUnbanTime(ban)) or 0
        }
    end

    triggerClientEvent(player, "toronto:bans:receive", resourceRoot, result)
    return true
end

addCommandHandler("bans", function(player)
    if not hasBansPanelAccess(player) then
        outputChatBox("Access denied: Admin Rank 14 or higher is required.", player, 255, 80, 80)
        return
    end

    triggerClientEvent(player, "toronto:bans:open", resourceRoot)
    sendBansList(player)
end)

addEvent("toronto:bans:request", true)
addEventHandler("toronto:bans:request", resourceRoot, function()
    if not hasBansPanelAccess(client) then return end
    sendBansList(client)
end)

addEvent("toronto:bans:unban", true)
addEventHandler("toronto:bans:unban", resourceRoot, function(keyType, key)
    local player = client
    if not hasBansPanelAccess(player) then return end
    if (keyType ~= "serial" and keyType ~= "ip") or type(key) ~= "string" then return end
    if #key < 1 or #key > 64 then return end

    local target
    for _, ban in ipairs(getBans()) do
        local value
        if keyType == "serial" then
            value = getBanSerial(ban)
        else
            value = getBanIP(ban)
        end
        if value and string.lower(tostring(value)) == string.lower(key) then
            target = ban
            break
        end
    end

    if not target then
        outputChatBox("Selected ban was not found. The list will be refreshed.", player, 255, 190, 80)
        sendBansList(player)
        return
    end

    if removeBan(target, player) then
        outputChatBox("Ban removed successfully.", player, 100, 220, 130)
        if type(aAction) == "function" then
            aAction("bans", keyType == "serial" and "unbanserial" or "unbanip", player, false, key, "")
        end
        triggerEvent("aSync", player, "sync", "bansdirty")
    else
        outputChatBox("Unable to remove this ban.", player, 255, 80, 80)
    end

    sendBansList(player)
end)
