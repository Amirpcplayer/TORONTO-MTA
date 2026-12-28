-- [TOM]Hud server-side account ID bridge.
-- The account resource keeps pID in its own account table, so publish it as
-- synced element data for the CEF client HUD.
local function syncPlayerAccountID(player)
    if not isElement(player) or getElementType(player) ~= "player" then
        return false
    end

    if getElementData(player, "loggedIn") ~= true then
        return false
    end

    local ok, accountID = pcall(function()
        return exports["[TOM]Accounts"]:GetPlayerData(player, "pID")
    end)

    accountID = ok and tonumber(accountID) or nil
    if not accountID then
        return false
    end

    setElementData(player, "ID", accountID, true)
    return true
end

addEventHandler("onResourceStart", resourceRoot, function()
    -- Let the account resource finish its start sequence before reading its exports.
    setTimer(function()
        for _, player in ipairs(getElementsByType("player")) do
            syncPlayerAccountID(player)
        end
    end, 1200, 1)
end)

addEventHandler("onPlayerLogin", root, function()
    setTimer(syncPlayerAccountID, 500, 1, source)
end)
