-- TORONTO centralized vehicle and skin model loader.
-- All model files are explicitly registered in meta.xml before this script runs.
local VEHICLE_IDS = {400, 401, 402, 405, 408, 409, 410, 411, 412, 415, 416, 418, 419, 420, 421, 425, 426, 427, 429, 431, 432, 433, 434, 435, 436, 439, 442, 444, 445, 447, 448, 451, 454, 458, 460, 461, 462, 463, 467, 468, 469, 470, 471, 474, 475, 476, 477, 479, 480, 482, 483, 484, 487, 488, 490, 491, 492, 494, 495, 496, 497, 500, 501, 502, 503, 506, 507, 510, 512, 514, 515, 516, 517, 518, 520, 521, 522, 523, 526, 527, 528, 529, 536, 540, 541, 542, 546, 547, 548, 549, 550, 551, 555, 559, 560, 561, 562, 564, 565, 566, 567, 568, 575, 577, 579, 580, 581, 582, 583, 584, 585, 587, 588, 589, 593, 596, 597, 598, 601, 602, 603, 604}
local SKIN_IDS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 60, 61, 62, 63, 64, 66, 67, 68, 69, 70, 71, 72, 75, 76, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 93, 94, 95, 96, 97, 99, 102, 105, 107, 108, 109, 110, 111, 112, 113, 116, 117, 118, 119, 120, 121, 122, 123, 124, 126, 127, 128, 129, 130, 131, 132, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 150, 151, 152, 153, 156, 157, 159, 160, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 176, 177, 180, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 199, 200, 203, 204, 206, 207, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 224, 225, 226, 227, 229, 230, 231, 232, 233, 234, 235, 236, 237, 238, 239, 240, 242, 243, 244, 246, 247, 248, 251, 252, 254, 255, 256, 258, 261, 262, 265, 266, 267, 268, 272, 273, 274, 275, 276, 277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 291, 292, 294, 295, 296, 297, 298, 299, 300, 301, 302, 303, 304, 305, 307, 308, 309, 310, 311}

local function loadOneModel(folder, modelID, label)
    local basePath = folder .. "/" .. modelID
    local txdPath, dffPath = basePath .. ".txd", basePath .. ".dff"
    if not fileExists(txdPath) or not fileExists(dffPath) then
        outputDebugString("[TON:Mods] Missing TXD/DFF pair for " .. label .. " " .. modelID, 2)
        return false
    end
    local dff = engineLoadDFF(dffPath, modelID)
    if not dff then
        outputDebugString("[TON:Mods] engineLoadDFF failed: " .. dffPath, 2)
        return false
    end
    local txd = engineLoadTXD(txdPath)
    if not txd then
        if isElement(dff) then destroyElement(dff) end
        outputDebugString("[TON:Mods] engineLoadTXD failed: " .. txdPath, 2)
        return false
    end
    if not engineImportTXD(txd, modelID) then
        if isElement(txd) then destroyElement(txd) end
        if isElement(dff) then destroyElement(dff) end
        outputDebugString("[TON:Mods] engineImportTXD failed for model " .. modelID, 2)
        return false
    end
    if not engineReplaceModel(dff, modelID) then
        if isElement(dff) then destroyElement(dff) end
        outputDebugString("[TON:Mods] engineReplaceModel failed for model " .. modelID, 2)
        return false
    end
    return true
end

local function loadBatch(folder, ids, label, index, loaded, failed)
    local batchEnd = math.min(index + 7, #ids)
    for i = index, batchEnd do
        if loadOneModel(folder, ids[i], label) then loaded = loaded + 1 else failed = failed + 1 end
    end
    if batchEnd < #ids then
        setTimer(loadBatch, 50, 1, folder, ids, label, batchEnd + 1, loaded, failed)
    else
        outputDebugString("[TON:Mods] " .. label .. " models: " .. loaded .. " loaded, " .. failed .. " failed.", failed > 0 and 2 or 3)
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    loadBatch("Cars", VEHICLE_IDS, "Vehicle", 1, 0, 0)
    loadBatch("Skins", SKIN_IDS, "Skin", 1, 0, 0)
end)
