-- Centralized model loader. Missing or incomplete pairs leave the original GTA model untouched.
local function loadModels(folder, firstId, lastId, label)
    local loaded, failed = 0, 0
    for id = firstId, lastId do
        local base = folder .. "/" .. id
        local txdPath, dffPath = base .. ".txd", base .. ".dff"
        if fileExists(txdPath) and fileExists(dffPath) then
            local txd = engineLoadTXD(txdPath)
            local dff = engineLoadDFF(dffPath, 0)
            if txd and dff and engineImportTXD(txd, id) and engineReplaceModel(dff, id) then
                loaded = loaded + 1
            else
                if isElement(txd) then destroyElement(txd) end
                if isElement(dff) then destroyElement(dff) end
                failed = failed + 1
                outputDebugString("[Mods] Failed to load " .. label .. " model " .. id .. "; original GTA model kept.", 2)
            end
        end
    end
    outputDebugString("[Mods] " .. label .. ": " .. loaded .. " loaded, " .. failed .. " failed.", 3)
end
addEventHandler("onClientResourceStart", resourceRoot, function()
    loadModels("Skins", 1, 311, "Skin")
    loadModels("Cars", 400, 611, "Vehicle")
end)
