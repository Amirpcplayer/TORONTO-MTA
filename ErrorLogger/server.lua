--[[
    TORONTO ErrorLogger
    Captures every onDebugMessage level (0..3), including INFO, WARNING and ERROR.
    Important: never call outputDebugString from the debug callback, otherwise the
    logger would capture its own output and recursively generate more messages.
]]

local LOG_FILE = "server_errors.txt"
local LEVEL_NAMES = {
    [0] = "INFO",
    [1] = "WARNING",
    [2] = "ERROR",
    [3] = "DEBUG"
}

local function appendLog(line)
    local handle
    if fileExists(LOG_FILE) then
        handle = fileOpen(LOG_FILE)
        if handle then
            fileSetPos(handle, fileGetSize(handle))
        end
    else
        handle = fileCreate(LOG_FILE)
    end

    if not handle then
        outputServerLog("[ErrorLogger] Cannot open " .. LOG_FILE .. " for writing.")
        return false
    end

    local ok = fileWrite(handle, line .. "\r\n")
    fileFlush(handle)
    fileClose(handle)
    return ok
end

local function formatDebugMessage(message, level, sourceFile, sourceLine)
    local numericLevel = tonumber(level)
    local levelName = LEVEL_NAMES[numericLevel] or ("LEVEL_" .. tostring(level))
    local timestamp = getRealTime()
    local dateText = timestamp and string.format(
        "%04d-%02d-%02d %02d:%02d:%02d",
        timestamp.year + 1900, timestamp.month + 1, timestamp.monthday,
        timestamp.hour, timestamp.minute, timestamp.second
    ) or "unknown-time"

    return string.format(
        "[%s] [%s] %s | source=%s | line=%s",
        dateText,
        levelName,
        tostring(message or ""),
        tostring(sourceFile or "unknown"),
        tostring(sourceLine or "unknown")
    )
end

addEventHandler("onDebugMessage", root,
    function(message, level, sourceFile, sourceLine)
        appendLog(formatDebugMessage(message, level, sourceFile, sourceLine))
    end
)

-- Forward client-side debug output to the server log.
addEvent("TORONTO:ErrorLogger:clientDebug", true)
local clientRate = {}

addEventHandler("TORONTO:ErrorLogger:clientDebug", resourceRoot,
    function(message, level, sourceFile, sourceLine)
        local player = client
        if not isElement(player) or getElementType(player) ~= "player" or source ~= resourceRoot then
            return
        end

        local now = getTickCount()
        local bucket = clientRate[player]
        if not bucket or now - bucket.started >= 10000 then
            bucket = { started = now, count = 0 }
            clientRate[player] = bucket
        end
        bucket.count = bucket.count + 1
        if bucket.count > 150 then return end

        local numericLevel = tonumber(level)
        if not numericLevel or numericLevel < 0 or numericLevel > 3 then numericLevel = 0 end

        message = tostring(message or "")
        sourceFile = tostring(sourceFile or "unknown")
        sourceLine = tonumber(sourceLine) or 0
        if #message > 4096 then message = message:sub(1, 4096) end
        if #sourceFile > 512 then sourceFile = sourceFile:sub(1, 512) end

        local playerName = (getPlayerName(player) or "unknown-player"):gsub("#%x%x%x%x%x%x", "")
        appendLog("[CLIENT:" .. playerName .. "] " ..
            formatDebugMessage(message, numericLevel, sourceFile, sourceLine))
    end
)

addEventHandler("onPlayerQuit", root,
    function() clientRate[source] = nil end
)

addCommandHandler("clearerrors",
    function(player)
        if isElement(player) and getElementType(player) == "player"
            and not hasObjectPermissionTo(player, "command.stop", false) then
            outputChatBox("[ErrorLogger] You do not have permission.", player, 255, 80, 80)
            return
        end

        if fileExists(LOG_FILE) and not fileDelete(LOG_FILE) then
            if isElement(player) then
                outputChatBox("[ErrorLogger] Could not clear the log file.", player, 255, 80, 80)
            else
                outputServerLog("[ErrorLogger] Could not clear the log file.")
            end
            return
        end

        local line = formatDebugMessage("Log cleared by " ..
            (isElement(player) and getPlayerName(player) or "server console"), 0, "ErrorLogger", 0)
        appendLog(line)

        if isElement(player) then
            outputChatBox("[ErrorLogger] Log cleared.", player, 100, 220, 120)
        else
            outputServerLog("[ErrorLogger] Log cleared.")
        end
    end
)

-- Startup notice goes to the server console only; it is not re-emitted as a debug message.
outputServerLog("[ErrorLogger] Started. Capturing all onDebugMessage levels (0-3) to " .. LOG_FILE .. ".")
