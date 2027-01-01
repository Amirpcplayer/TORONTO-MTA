-- TORONTO ErrorLogger - client-side debug forwarder.
-- Never output debug strings from this handler; that would cause recursion.

addEventHandler("onClientDebugMessage", root,
    function(message, level, sourceFile, sourceLine)
        triggerServerEvent(
            "TORONTO:ErrorLogger:clientDebug",
            resourceRoot,
            tostring(message or ""),
            tonumber(level) or 0,
            tostring(sourceFile or "unknown"),
            tonumber(sourceLine) or 0
        )
    end
)
