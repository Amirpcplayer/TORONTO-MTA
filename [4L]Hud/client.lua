-- [4L]Hud - Stage 1 diagnostic client.
-- Keep this deliberately minimal: no fonts, textures, element-data reads,
-- player scans, browser creation, or native HUD changes.
local screenW, screenH = guiGetScreenSize()

addEventHandler("onClientResourceStart", resourceRoot, function()
    screenW, screenH = guiGetScreenSize()
    outputDebugString("[4L]Hud stage 1 loaded: minimal DX rectangle test.", 3)
end)

addEventHandler("onClientRender", root, function()
    dxDrawRectangle(screenW - 250, 24, 220, 54, tocolor(7, 13, 20, 220), true)
    dxDrawRectangle(screenW - 250, 24, 220, 2, tocolor(121, 201, 232, 220), true)
    dxDrawText("4L HUD - STAGE 1", screenW - 238, 37, screenW - 30, 62,
        tocolor(237, 245, 250, 255), 1, "default-bold", "left", "center",
        false, false, true, false)
end)

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
end)
