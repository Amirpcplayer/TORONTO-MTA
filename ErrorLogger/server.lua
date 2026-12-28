local logFile = "server_errors.txt"

local function writeLog(level, message, ...)
    local args = {...}
    local details = ""

    if #args > 0 then
        details = " | " .. table.concat(args, " | ")
    end

    local line = string.format(
        "[%s] [%s] %s%s",
        os.date("%Y-%m-%d %H:%M:%S"),
        tostring(level),
        tostring(message),
        details
    )

    outputDebugString(line, 3)

    local file
    if fileExists(logFile) then
        file = fileOpen(logFile)
        if file then
            fileSetPos(file, fileGetSize(file))
        end
    else
        file = fileCreate(logFile)
    end

    if file then
        fileWrite(file, line .. "\r\n")
        fileClose(file)
    end
end

addEventHandler("onDebugMessage", root,
    function(message, level, file, line)
        writeLog(level, message, file or "", line or "")
    end
)

addCommandHandler("clearerrors",
    function(player)
        if player and not hasObjectPermissionTo(player, "command.stop", false) then
            return
        end

        if fileExists(logFile) then
            fileDelete(logFile)
        end

        writeLog("INFO", "Error log cleared.")
    end
)

outputServerLog("[ErrorLogger] Logger started.")