-- Unified vehicle tuning equipment. All persistent state lives in the existing tunes table.
-- Legacy vehicle_drift_kits records are migrated once and the old table is then removed.
local DB = CanactionMysql
local DB_NAME = tostring(DataBaseName or "mysv")
local TABLE = "`"..DB_NAME.."`.`tunes`"
local KIT_NAMES = { drift = true, shoty = true, sport = true }
local pendingSales = {}

local function validVehicle(vehicle)
    return isElement(vehicle) and getElementType(vehicle) == "vehicle"
        and not isFactionOrGangTuneVehicle(vehicle)
        and not isVehicleTypeMotor(getElementModel(vehicle))
        and tonumber(getVehicleDataID(vehicle)) ~= nil
end
local function vehicleID(vehicle) return validVehicle(vehicle) and tonumber(getVehicleDataID(vehicle)) or false end
-- Kit sales may target any server vehicle (including faction vehicles and bikes),
-- provided it has a persistent vehicle ID. Keep the stricter validVehicle()
-- rules for personal-vehicle panels and kit toggles.
local function validSaleVehicle(vehicle)
    return isElement(vehicle) and getElementType(vehicle)=="vehicle"
        and tonumber(getVehicleDataID(vehicle))~=nil
end
local function saleVehicleID(vehicle)
    return validSaleVehicle(vehicle) and tonumber(getVehicleDataID(vehicle)) or false
end
local function ownerOf(vehicle) return tostring(getVehicleOwner(vehicle) or "") end
local function isOwner(player, vehicle)
    return isElement(player) and ownerOf(vehicle) ~= "" and ownerOf(vehicle) == getPlayerName(player)
end
local function nearby(a,b,d)
    if not isElement(a) or not isElement(b) then return false end
    if getElementDimension(a)~=getElementDimension(b) or getElementInterior(a)~=getElementInterior(b) then return false end
    local ax,ay,az=getElementPosition(a); local bx,by,bz=getElementPosition(b)
    return getDistanceBetweenPoints3D(ax,ay,az,bx,by,bz)<=(d or 6)
end
local function mechanic(p) return isPlayerinMechanicFaction(p)==true end
local function decode(raw,fallback)
    if type(raw)=="table" then return raw end
    local value=raw and fromJSON(raw)
    return type(value)=="table" and value or fallback
end
local function ensureTuneRow(id)
    return dbExec(DB,"INSERT INTO "..TABLE.." (vehID, Engine) SELECT ?, 0 WHERE NOT EXISTS (SELECT 1 FROM "..TABLE.." WHERE vehID = ?)",id,id)
end
local function getTuneRow(id)
    local q=dbQuery(DB,"SELECT * FROM "..TABLE.." WHERE vehID = ? LIMIT 1",id)
    local rows=dbPoll(q,-1)
    if not rows or not rows[1] then return false end
    return rows[1]
end
local function saveEquipment(id,kits,neon)
    return dbExec(DB,"UPDATE "..TABLE.." SET Kits = ?, Neon = ? WHERE vehID = ?",toJSON(kits or {}),toJSON(neon or {}),id)
end
local function getEquipment(vehicle)
    local id=vehicleID(vehicle); if not id then return false end
    local row=getTuneRow(id)
    if not row then ensureTuneRow(id); row=getTuneRow(id) end
    if not row then return false end
    return decode(row.Kits,{drift={installed=false},shoty={installed=false},sport={installed=false},active=false}),
        decode(row.Neon,{installed=false,enabled=false,color={255,255,255}})
end
local function getSaleEquipment(vehicle)
    local id=saleVehicleID(vehicle); if not id then return false end
    local row=getTuneRow(id)
    if not row then ensureTuneRow(id); row=getTuneRow(id) end
    if not row then return false end
    return decode(row.Kits,{drift={installed=false},shoty={installed=false},sport={installed=false},active=false}),
        decode(row.Neon,{installed=false,enabled=false,color={255,255,255}})
end
local function setEquipmentData(vehicle,kits,neon)
    setElementData(vehicle,"Tune:Kits",kits,true); setElementData(vehicle,"Tune:Neon",neon,true)
end
-- Preserve every property touched by the kit system, including suspension and
-- center-of-mass values, so disabling Drift restores the exact pre-kit setup.
-- Complete writable handling reference for the unified tune/kit layer.
-- Read-only/disabled properties from the MTA reference (monetary, headLight,
-- tailLight, animGroup) and ABS (documented as having no effect) are excluded.
local HANDLING_SCHEMA = {
    mass={min=1,max=100000}, turnMass={min=0,max=1000000}, dragCoeff={min=-200,max=200},
    centerOfMass={kind="vector",min=-10,max=10}, percentSubmerged={min=1,max=99999,integer=true},
    tractionMultiplier={min=-100000,max=100000}, tractionLoss={min=0,max=100},
    tractionBias={min=0,max=1}, numberOfGears={min=1,max=5,integer=true},
    maxVelocity={min=0.1,max=200000}, engineAcceleration={min=0,max=100000},
    engineInertia={min=-1000,max=1000}, driveType={kind="enum",values={rwd=true,fwd=true,awd=true}},
    engineType={kind="enum",values={petrol=true,diesel=true,electric=true}},
    brakeDeceleration={min=0.1,max=100000}, brakeBias={min=0,max=1},
    steeringLock={min=0,max=360}, suspensionForceLevel={min=0,max=100},
    suspensionDamping={min=0,max=100}, suspensionHighSpeedDamping={min=0,max=600},
    suspensionUpperLimit={min=-50,max=50}, suspensionLowerLimit={min=-50,max=50},
    suspensionFrontRearBias={min=0,max=1}, suspensionAntiDiveMultiplier={min=0,max=30},
    seatOffsetDistance={min=-20,max=20}, collisionDamageMultiplier={min=0,max=10},
    modelFlags={kind="flags"}, handlingFlags={kind="flags"}
}
local KIT_HANDLING_KEYS = {}
for key in pairs(HANDLING_SCHEMA) do KIT_HANDLING_KEYS[#KIT_HANDLING_KEYS+1]=key end
table.sort(KIT_HANDLING_KEYS)

-- Drift Kit uses the user's selected 2-exhaust RWD handling profile.
-- These are the writable handling.cfg fields; the original handling is captured
-- before activation and restored when the kit is disabled or another kit is selected.
-- High-performance arcade RWD drift profile.
-- Lower cornering grip lets the rear rotate progressively; strong engine output
-- and reduced (but non-zero) inertia keep acceleration responsive under load.
local DRIFT_HANDLING = {
    -- Stable RWD drift profile: predictable in a straight line, progressive
    -- rear slip under steering/throttle input, without sudden snap oversteer.
    mass = 1800,
    turnMass = 4000,
    dragCoeff = 0,
    centerOfMass = {0, 0, -0.25},
    percentSubmerged = 70,
    tractionMultiplier = 1.0,
    tractionLoss = 0.75,
    tractionBias = 0.50,
    numberOfGears = 5,
    maxVelocity = 600,
    -- Reduce instant wheel torque so the rear does not break loose abruptly.
    engineAcceleration = 250,
    engineInertia = 15,
    driveType = "rwd",
    engineType = "petrol",
    brakeDeceleration = 8,
    brakeBias = 0.45,
    steeringLock = 40,
    suspensionForceLevel = 1.0,
    suspensionDamping = 0.35,
    suspensionHighSpeedDamping = 0.15,
    suspensionUpperLimit = 0.25,
    suspensionLowerLimit = -0.15,
    suspensionFrontRearBias = 0.50,
    suspensionAntiDiveMultiplier = 0.20,
    seatOffsetDistance = 1,
    collisionDamageMultiplier = 0
}

-- Vincent (model 540) gets a dedicated drift setup. Its stock FWD character is
-- changed to progressive RWD, while power and grip stay far below the old
-- one-size-fits-all profile to prevent snap oversteer on straight roads.
local MODEL_DRIFT_HANDLING = {
    [540] = {
        mass = 1650,
        -- Keep enough rotational resistance for stability while allowing
        -- the front end to respond more readily during high-angle countersteer.
        turnMass = 3400,
        dragCoeff = 2.0,
        centerOfMass = {0, 0.15, -0.30},
        percentSubmerged = 70,
        -- Increase cornering and longitudinal grip so the rear slides
        -- progressively instead of breaking away in one sudden step.
        tractionMultiplier = 1.10,
        tractionLoss = 1.05,
        tractionBias = 0.50,
        numberOfGears = 5,
        maxVelocity = 210,
        -- Keep engine output close to stock and smooth its response.
        engineAcceleration = 7.2,
        engineInertia = 35,
        driveType = "rwd",
        engineType = "petrol",
        -- Keep service braking progressive instead of making it feel like a handbrake.
        brakeDeceleration = 5.4,
        brakeBias = 0.60,
        -- Slightly wider steering range improves response at large drift angles.
        steeringLock = 48,
        suspensionForceLevel = 1.0,
        suspensionDamping = 0.18,
        suspensionHighSpeedDamping = 0.10,
        suspensionUpperLimit = 0.25,
        suspensionLowerLimit = -0.15,
        suspensionFrontRearBias = 0.50,
        suspensionAntiDiveMultiplier = 0.20,
        seatOffsetDistance = 1,
        collisionDamageMultiplier = 0.25
    }
}

local function safeSetHandling(vehicle,key,value)
    local rule=HANDLING_SCHEMA[key]
    if not rule or not isElement(vehicle) then return false end
    if rule.kind=="enum" then
        if type(value)~="string" then return false end
        value=value:lower()
        if not rule.values[value] then return false end
    elseif rule.kind=="vector" then
        if type(value)~="table" then return false end
        local x,y,z=tonumber(value[1] or value.x),tonumber(value[2] or value.y),tonumber(value[3] or value.z)
        if not x or not y or not z then return false end
        value={math.max(rule.min,math.min(rule.max,x)),math.max(rule.min,math.min(rule.max,y)),math.max(rule.min,math.min(rule.max,z))}
    elseif rule.kind=="flags" then
        if type(value)=="string" then value=tonumber(value,16) else value=tonumber(value) end
        if not value then return false end
    else
        value=tonumber(value)
        if not value then return false end
        if rule.min then value=math.max(rule.min,value) end
        if rule.max then value=math.min(rule.max,value) end
        if rule.integer then value=math.floor(value+0.5) end
    end
    return setVehicleHandling(vehicle,key,value)
end

-- Permanent Elegy (model 562) handling profile.
-- This is the model's normal handling, not a Drift Kit effect: it is applied
-- whenever a model-562 vehicle is created or the resource starts.
local MODEL_HANDLING_PROFILES = {
    [562] = {
        -- First handling preset supplied by the user (handling.cfg order).
        mass=1800,
        turnMass=4000,
        dragCoeff=0,
        centerOfMass={0,-0.15,-0.55},
        percentSubmerged=70,
        tractionMultiplier=0.6,
        tractionLoss=0.5,
        tractionBias=0.45,
        numberOfGears=5,
        maxVelocity=300,
        engineAcceleration=220,
        engineInertia=20,
        driveType="rwd",
        -- Elegy is a petrol-powered drift platform; electric changes the
        -- throttle/gear response and was suppressing the expected drift feel.
        engineType="petrol",
        brakeDeceleration=8,
        brakeBias=0.45,
        steeringLock=60,
        suspensionForceLevel=0.7,
        suspensionDamping=0.1,
        suspensionHighSpeedDamping=0,
        suspensionUpperLimit=0.34,
        suspensionLowerLimit=-0.1,
        suspensionFrontRearBias=0.29,
        suspensionAntiDiveMultiplier=0.24,
        seatOffsetDistance=1,
        collisionDamageMultiplier=0.25,
        modelFlags=tonumber("40000804",16),
        handlingFlags=tonumber("E18880",16)
        -- ABS=false, headlights=0, taillights=0 and animGroup=1 are not
        -- writable handling properties through setVehicleHandling().
    }
}
local function applyModelHandlingProfile(vehicle)
    if not isElement(vehicle) or getElementType(vehicle)~="vehicle" then return false end
    local profile=MODEL_HANDLING_PROFILES[getElementModel(vehicle)]
    if not profile then return false end
    local applied=true
    for key,value in pairs(profile) do
        if not safeSetHandling(vehicle,key,value) then applied=false end
    end
    if not applied then
        outputDebugString("[Tune] One or more model handling values could not be applied to vehicle model "..getElementModel(vehicle)..".",2)
    end
    return applied
end
local function copyHandlingValue(value)
    if type(value)=="table" then
        return {value[1] or value.x or 0,value[2] or value.y or 0,value[3] or value.z or 0}
    end
    return value
end
local function captureKitBase(vehicle,kits)
    local handling=getVehicleHandling(vehicle); kits.baseHandling={}
    for _,key in ipairs(KIT_HANDLING_KEYS) do
        local value=handling[key]
        if type(value)=="number" or type(value)=="string" or (key=="centerOfMass" and type(value)=="table") then
            kits.baseHandling[key]=copyHandlingValue(value)
        end
    end
end
local function restoreKitBase(vehicle,kits)
    local base=kits.baseHandling or (kits.drift and kits.drift.base) or {}
    for _,key in ipairs(KIT_HANDLING_KEYS) do
        local value=base[key]
        -- driveType is a string; centerOfMass is a three-number array.
        if type(value)=="number" or type(value)=="string" then
            safeSetHandling(vehicle,key,value)
        elseif key=="centerOfMass" and type(value)=="table" then
            safeSetHandling(vehicle,key,copyHandlingValue(value))
        end
    end
end
local function applyActiveKit(vehicle,kits)
    local active=tostring(kits.active or "")
    local base=kits.baseHandling or (kits.drift and kits.drift.base) or {}
    local h=getVehicleHandling(vehicle) or {}
    local function baseValue(key)
        local value=base[key]
        if type(value)=="table" then return value end
        return tonumber(value) or tonumber(h[key])
    end
    if active=="drift" and kits.drift and kits.drift.installed then
        local driftProfile = MODEL_DRIFT_HANDLING[getElementModel(vehicle)] or DRIFT_HANDLING
        for key,value in pairs(driftProfile) do
            safeSetHandling(vehicle,key,value)
        end
    elseif active=="shoty" and kits.shoty and kits.shoty.installed then
        local maxVelocity=baseValue("maxVelocity") or 1
        local acceleration=baseValue("engineAcceleration") or 1
        local brake=baseValue("brakeDeceleration") or 1
        safeSetHandling(vehicle,"maxVelocity",maxVelocity*1.12)
        safeSetHandling(vehicle,"engineAcceleration",acceleration*1.20)
        safeSetHandling(vehicle,"brakeDeceleration",brake*1.08)
    elseif active=="sport" and kits.sport and kits.sport.installed then
        local maxVelocity=baseValue("maxVelocity") or 1
        local acceleration=baseValue("engineAcceleration") or 1
        local traction=baseValue("tractionMultiplier") or 1
        local loss=baseValue("tractionLoss") or 1
        safeSetHandling(vehicle,"maxVelocity",maxVelocity*1.10)
        safeSetHandling(vehicle,"engineAcceleration",acceleration*1.10)
        safeSetHandling(vehicle,"tractionMultiplier",traction*1.08)
        safeSetHandling(vehicle,"tractionLoss",loss*1.04)
    end
    setElementData(vehicle,"DriftKit:Installed",kits.drift and kits.drift.installed==true or false,true)
    setElementData(vehicle,"DriftKit:Enabled",active=="drift",true)
    setElementData(vehicle,"Tune:ActiveKit",active~="" and active or false,true)
end
local function loadVehicleEquipment(vehicle)
    if not validVehicle(vehicle) then return end
    local kits,neon=getEquipment(vehicle); if not kits then return end
    if kits.active=="drift" then
        local row=getTuneRow(vehicleID(vehicle))
        local base=kits.baseHandling or (kits.drift and kits.drift.base) or {}
        -- Backfill missing values for kits created by the previous version.
        local original=getOriginalHandling(getElementModel(vehicle)) or {}
        for _,key in ipairs(KIT_HANDLING_KEYS) do
            local originalValue=original[key]
            if base[key]==nil and (type(originalValue)=="number" or type(originalValue)=="string" or (key=="centerOfMass" and type(originalValue)=="table")) then
                base[key]=copyHandlingValue(originalValue)
            end
        end
        -- Reapply the player's saved handling tune over the model defaults.
        if row and row.RightPanel and row.RightPanel~="[]" then
            local saved=decode(row.RightPanel,{})
            for _,key in ipairs(KIT_HANDLING_KEYS) do
                local savedValue=saved[key]
                if type(savedValue)=="number" or type(savedValue)=="string" or (key=="centerOfMass" and type(savedValue)=="table") then
                    base[key]=copyHandlingValue(savedValue)
                end
            end
        end
        -- Normalize legacy Elegy records that captured the old electric profile.
        -- Persist only when the saved baseline actually needs correction.
        if getElementModel(vehicle)==562 and base.engineType~="petrol" then
            base.engineType="petrol"
            kits.baseHandling=base
            saveEquipment(vehicleID(vehicle),kits,neon)
        end
        kits.baseHandling=base
    end
    setEquipmentData(vehicle,kits,neon); applyActiveKit(vehicle,kits)
end
local function migrateLegacyDrift()
    local existsQ=dbQuery(DB,"SHOW TABLES FROM `"..DB_NAME.."` LIKE 'vehicle_drift_kits'")
    local exists=dbPoll(existsQ,-1)
    if not exists or not exists[1] then return end
    local q=dbQuery(DB,"SELECT * FROM `"..DB_NAME.."`.`vehicle_drift_kits`")
    local rows=dbPoll(q,-1)
    if type(rows)~="table" then
        outputDebugString("[Tune] Legacy drift migration query failed; keeping old table for safety.",1)
        return
    end
    local migrationOK=true
    for _,old in ipairs(rows) do
        local id=tonumber(old.vehID)
        if id and id>0 then
            if not ensureTuneRow(id) then migrationOK=false end
            local row=getTuneRow(id)
            if not row then
                migrationOK=false
            else
                local kits=decode(row.Kits,{drift={installed=false},shoty={installed=false},sport={installed=false},active=false})
                kits.drift={installed=true,base={tractionMultiplier=tonumber(old.baseTractionMultiplier) or 1,tractionLoss=tonumber(old.baseTractionLoss) or 1}}
                if tonumber(old.enabled)==1 then kits.active="drift"; kits.baseHandling={tractionMultiplier=tonumber(old.baseTractionMultiplier) or 1,tractionLoss=tonumber(old.baseTractionLoss) or 1} end
                if not saveEquipment(id,kits,decode(row.Neon,{installed=false,enabled=false,color={255,255,255}})) then migrationOK=false end
            end
        end
    end
    if not migrationOK then outputDebugString("[Tune] Drift migration incomplete; legacy table retained.",1); return end
    if dbExec(DB,"DROP TABLE IF EXISTS `"..DB_NAME.."`.`vehicle_drift_kits`") then
        outputDebugString("[Tune] Migrated "..#rows.." legacy drift records into tunes; old table dropped.",3)
    else
        outputDebugString("[Tune] Records migrated, but legacy table could not be dropped.",2)
    end
end
local function ensureColumns()
    local q=dbQuery(DB,"SHOW COLUMNS FROM "..TABLE)
    local columns=dbPoll(q,-1)
    if type(columns)~="table" then return false end
    local found={}
    for _,column in ipairs(columns) do found[tostring(column.Field)]=true end
    if not found.Kits and not dbExec(DB,"ALTER TABLE "..TABLE.." ADD COLUMN Kits JSON NULL") then return false end
    if not found.Neon and not dbExec(DB,"ALTER TABLE "..TABLE.." ADD COLUMN Neon JSON NULL") then return false end
    local verifyQ=dbQuery(DB,"SHOW COLUMNS FROM "..TABLE)
    local verify=dbPoll(verifyQ,-1)
    if type(verify)~="table" then return false end
    found={}
    for _,column in ipairs(verify) do found[tostring(column.Field)]=true end
    return found.Kits==true and found.Neon==true
end
addEventHandler("onResourceStart",resourceRoot,function()
    if not DB then outputDebugString("[Tune] Missing MySQL connection.",1); return end
    if not ensureColumns() then outputDebugString("[Tune] Could not prepare tunes equipment columns; migration aborted.",1); return end
    migrateLegacyDrift()
    for _,v in ipairs(getElementsByType("vehicle")) do
        applyModelHandlingProfile(v)
        loadVehicleEquipment(v)
    end
end)
-- Apply the permanent model profile to newly created vehicles as well.
addEventHandler("onElementCreate",root,function()
    if getElementType(source)=="vehicle" then
        applyModelHandlingProfile(source)
    end
end)
-- Re-apply if another resource changes a vehicle's model to a profiled model.
addEventHandler("onElementModelChange",root,function()
    if getElementType(source)=="vehicle" then
        applyModelHandlingProfile(source)
        loadVehicleEquipment(source)
    end
end)
addEventHandler("onVehicleEnter",root,function() loadVehicleEquipment(source) end)
addEventHandler("onVehicleRespawn",root,function()
    applyModelHandlingProfile(source)
    loadVehicleEquipment(source)
end)
-- Keep installed kit multipliers layered over ordinary mechanic tune upgrades.
local originalRefreshVehicleUpGrade = refreshVehicleUpGrade
function refreshVehicleUpGrade(vehicle)
    if not isElement(vehicle) then return false end
    local kits,neon = getEquipment(vehicle)
    local active = kits and kits.active and kits.active ~= false
    if active then restoreKitBase(vehicle,kits) end
    local result
    if type(originalRefreshVehicleUpGrade) == "function" then
        result = originalRefreshVehicleUpGrade(vehicle)
    end
    -- The legacy Tune_S.lua refresh function reapplies handling saved in the
    -- database. For model 562, enforce the requested performance afterwards
    -- so an old saved maxVelocity/engineAcceleration cannot cap it near 80.
    if getElementModel(vehicle)==562 then
        safeSetHandling(vehicle,"maxVelocity",300)
        safeSetHandling(vehicle,"engineAcceleration",220)
        safeSetHandling(vehicle,"engineType","petrol")
        safeSetHandling(vehicle,"mass",1800)
        safeSetHandling(vehicle,"turnMass",4000)
        safeSetHandling(vehicle,"engineInertia",20)
    end
    if active then
        captureKitBase(vehicle,kits)
        saveEquipment(vehicleID(vehicle),kits,neon)
        setEquipmentData(vehicle,kits,neon)
        applyActiveKit(vehicle,kits)
    end
    return result
end

-- Kit purchase/installation is available only through the CEF offer and approval flow.
-- Kit installation and activation are controlled by the mechanic tuning CEF panel.

-- Dedicated mechanic CEF color picker: /neonpanel <playerID>
addCommandHandler("neonpanel",function(mech,_,targetID)
    targetID=tonumber(targetID)
    if not mechanic(mech) then outputChatBox("Only mechanics can open the neon tuning panel.",mech,255,70,70); return end
    if not targetID then outputChatBox("Use: /neonpanel <PlayerID>",mech,255,190,60); return end
    local target
    for _,p in ipairs(getElementsByType("player")) do
        if getElementData(p,"loggedIn")==true and tonumber(getElementData(p,"ID"))==targetID then target=p; break end
    end
    if not target or not isPedInVehicle(target) or getPedOccupiedVehicleSeat(target)~=0 then
        outputChatBox("Target must be driving their personal vehicle.",mech,255,70,70); return
    end
    local v=getPedOccupiedVehicle(target)
    if not validVehicle(v) or not isOwner(target,v) or not nearby(mech,v,6) then
        outputChatBox("Stand next to the customer's personal vehicle.",mech,255,70,70); return
    end
    local kits,neon=getEquipment(v)
    triggerClientEvent(mech,"Tune:OpenMechanicNeonPanel",resourceRoot,vehicleID(v),getPlayerName(target),kits,neon)
end)
addEvent("Tune:MechanicSetNeon",true)
addEventHandler("Tune:MechanicSetNeon",root,function(id,targetName,hex)
    local mech=client; id=tonumber(id); hex=tostring(hex or "")
    if source~=mech or not mechanic(mech) or not id or not hex:match("^#%x%x%x%x%x%x$") then return end
    local target
    for _,p in ipairs(getElementsByType("player")) do
        if getElementData(p,"loggedIn")==true and getPlayerName(p)==tostring(targetName) then target=p; break end
    end
    if not target or not isPedInVehicle(target) or getPedOccupiedVehicleSeat(target)~=0 then return end
    local v=getPedOccupiedVehicle(target)
    if vehicleID(v)~=id or not validVehicle(v) or not isOwner(target,v) or not nearby(mech,v,6) then return end
    local r=tonumber(hex:sub(2,3),16); local g=tonumber(hex:sub(4,5),16); local b=tonumber(hex:sub(6,7),16)
    local kits,neon=getEquipment(v)
    neon={installed=true,enabled=true,color={r,g,b}}
    if not saveEquipment(id,kits,neon) then outputChatBox("Could not save neon color.",mech,255,70,70); return end
    setEquipmentData(v,kits,neon)
    triggerClientEvent(mech,"Tune:VehiclePanelUpdated",resourceRoot,id,kits,neon)
    outputChatBox("Neon color installed / replaced successfully.",mech,80,220,130)
    outputChatBox("Your vehicle neon color was updated by a mechanic.",target,80,220,130)
end)
-- Mechanic-selected neon color. /installneon <playerID> <R> <G> <B>
addCommandHandler("installneon",function(mech,_,targetID,r,g,b)
    targetID,r,g,b=tonumber(targetID),tonumber(r),tonumber(g),tonumber(b)
    if not mechanic(mech) then outputChatBox("Only mechanics can install neon.",mech,255,70,70); return end
    if not targetID or not r or not g or not b or r<0 or r>255 or g<0 or g>255 or b<0 or b>255 then
        outputChatBox("Use: /installneon <PlayerID> <R> <G> <B>",mech,255,190,60); return
    end
    local target
    for _,p in ipairs(getElementsByType("player")) do if getElementData(p,"loggedIn")==true and tonumber(getElementData(p,"ID"))==targetID then target=p; break end end
    if not target or not isPedInVehicle(target) or getPedOccupiedVehicleSeat(target)~=0 then outputChatBox("Target must be driving.",mech,255,70,70); return end
    local v=getPedOccupiedVehicle(target)
    if not validVehicle(v) or not isOwner(target,v) or not nearby(mech,v,6) then outputChatBox("Stand next to the customer's personal vehicle.",mech,255,70,70); return end
    local kits,neon=getEquipment(v); neon={installed=true,enabled=true,color={math.floor(r),math.floor(g),math.floor(b)}}
    if not saveEquipment(vehicleID(v),kits,neon) then outputChatBox("Could not save neon.",mech,255,70,70); return end
    setEquipmentData(v,kits,neon)
    outputChatBox("Neon installed / color updated.",mech,80,220,130)
    outputChatBox("Neon installed on your vehicle. Toggle it from the vehicle panel.",target,80,220,130)
end)

addEvent("Tune:RequestQuickKitPanel",true)
addEventHandler("Tune:RequestQuickKitPanel",root,function(v)
    local p=client
    local function reject(reason)
        outputDebugString("[Tune QUICK KIT SERVER] Rejected player="..tostring(isElement(p) and getPlayerName(p) or p).." reason="..tostring(reason),2)
        if isElement(p) then outputChatBox("[TORONTO] پنل کیت باز نشد: "..tostring(reason),p,255,150,90) end
    end
    if not isElement(p) or getElementType(p)~="player" then
        outputDebugString("[Tune QUICK KIT SERVER] Rejected request without valid client player.",2)
        return
    end
    if source~=p then return reject("اعتبار مبدأ درخواست نامعتبر است.") end
    if not isElement(v) or getElementType(v)~="vehicle" then return reject("ماشین انتخاب‌شده معتبر نیست.") end
    if not validVehicle(v) then return reject("این ماشین در سیستم Tune قابل پشتیبانی نیست یا شناسه دیتابیس ندارد.") end
    if not isOwner(p,v) then return reject("این ماشین متعلق به حساب شما نیست.") end
    if not nearby(p,v,8) then return reject("باید حداکثر ۸ متر از ماشین فاصله داشته باشی.") end
    local kits=getEquipment(v)
    if not kits then return reject("اطلاعات کیت ماشین از دیتابیس دریافت نشد.") end
    local id=vehicleID(v)
    local sent=triggerClientEvent(p,"Tune:OpenQuickKitPanel",resourceRoot,id,kits)
    outputDebugString("[Tune QUICK KIT SERVER] Accepted player="..getPlayerName(p).." vehicleID="..tostring(id).." eventSent="..tostring(sent),3)
    if not sent then reject("ارسال پنل به کلاینت ناموفق بود.") end
end)

addEvent("Tune:RequestVehiclePanel",true)
addEventHandler("Tune:RequestVehiclePanel",root,function(v)
    local p=client
    if source~=p or not isElement(v) or not validVehicle(v) or not isOwner(p,v) or not nearby(p,v,8) then return end
    local kits,neon=getEquipment(v); if not kits then return end
    triggerClientEvent(p,"Tune:OpenVehiclePanel",resourceRoot,vehicleID(v),kits,neon)
end)
addEvent("Tune:VehiclePanelAction",true)
addEventHandler("Tune:VehiclePanelAction",root,function(id,action,value)
    local p=client; id=tonumber(id); if source~=p or not id then return end
    local v
    for _,candidate in ipairs(getElementsByType("vehicle")) do if tonumber(getVehicleDataID(candidate))==id then v=candidate; break end end
    if not v or not validVehicle(v) or not isOwner(p,v) or not nearby(p,v,8) then return end
    local kits,neon=getEquipment(v); if not kits then return end
    if action=="kit" then
        local kit=tostring(value or "")
        if not KIT_NAMES[kit] or not (kits[kit] and kits[kit].installed) then return end
        local old=tostring(kits.active or "")
        if old==kit then restoreKitBase(v,kits); kits.active=false; kits.baseHandling=nil
        else
            if old~="" then restoreKitBase(v,kits) end
            captureKitBase(v,kits); kits.active=kit
        end
    elseif action=="neon" then
        if not neon.installed then return end
        neon.enabled=value==true
    else return end
    saveEquipment(id,kits,neon); setEquipmentData(v,kits,neon); applyActiveKit(v,kits)
    triggerClientEvent(p,"Tune:VehiclePanelUpdated",resourceRoot,id,kits,neon)
end)
addEventHandler("onPlayerQuit",root,function() pendingSales[source]=nil end)


-- Panel-based kit offers. The customer approves/rejects inside the same CEF UI;
-- no /sell or /acceptkit chat commands are required.
local function findLoggedPlayerByName(name)
    name = tostring(name or "")
    for _, player in ipairs(getElementsByType("player")) do
        if getElementData(player,"loggedIn")==true and getPlayerName(player)==name then
            return player
        end
    end
    return false
end

addEvent("Tune:MechanicToggleKit", true)
addEventHandler("Tune:MechanicToggleKit", root, function(id, targetName, kit)
    local mech=client
    id,kit=tonumber(id),tostring(kit or ""):lower()
    if not mech or source~=mech or not mechanic(mech) or not isPlayerInGrage(mech)
        or not id or not KIT_NAMES[kit] or not isPedInVehicle(mech) then return end
    local target=findLoggedPlayerByName(targetName)
    local vehicle=getPedOccupiedVehicle(mech)
    if not target or not isElement(vehicle) or not validVehicle(vehicle) or vehicleID(vehicle)~=id
        or not isPedInVehicle(target) or getPedOccupiedVehicle(target)~=vehicle
        or getPedOccupiedVehicleSeat(target)~=0 or not isOwner(target,vehicle)
        or (target~=mech and getPedOccupiedVehicleSeat(mech)==0)
        or not nearby(mech,vehicle,6) then return end
    local kits,neon=getEquipment(vehicle)
    if not kits or not (kits[kit] and kits[kit].installed) then return end

    local previousHandling=getVehicleHandling(vehicle)
    local oldActive=tostring(kits.active or "")
    if oldActive==kit then
        restoreKitBase(vehicle,kits)
        kits.active=false
        kits.baseHandling=nil
    else
        if oldActive~="" then restoreKitBase(vehicle,kits) end
        captureKitBase(vehicle,kits)
        kits.active=kit
    end
    if not saveEquipment(id,kits,neon) then
        for _,key in ipairs(KIT_HANDLING_KEYS) do
            if previousHandling[key]~=nil then safeSetHandling(vehicle,key,previousHandling[key]) end
        end
        outputChatBox("[Mechanic] Could not save kit state; vehicle settings were restored.",mech,255,80,80)
        return
    end
    setEquipmentData(vehicle,kits,neon)
    applyActiveKit(vehicle,kits)
    triggerClientEvent(mech,"Tune:LegacyKitStateUpdated",resourceRoot,id,kits)
    outputChatBox("[Mechanic] "..kit.." kit "..(kits.active==kit and "activated." or "deactivated."),mech,80,220,130)
end)

addEvent("Tune:MechanicOfferKit", true)
addEventHandler("Tune:MechanicOfferKit", root, function(id, targetName, kit, price)
    local mech = client
    id, kit, price = tonumber(id), tostring(kit or ""):lower(), tonumber(price)
    if not mech or source~=mech or not mechanic(mech) or not isPlayerInGrage(mech)
        or not KIT_NAMES[kit] or not price or price<1 or price>10000000 or price%1~=0 then return end
    local target = findLoggedPlayerByName(targetName)
    if not target or pendingSales[target] then
        outputChatBox("[Mechanic] Customer is unavailable or already has a pending offer.",mech,255,90,90)
        return
    end
    local vehicle = getPedOccupiedVehicle(mech)
    if not isElement(vehicle) or not validVehicle(vehicle) or vehicleID(vehicle)~=id
        or not isPedInVehicle(target) or getPedOccupiedVehicle(target)~=vehicle
        or getPedOccupiedVehicleSeat(target)~=0 or not isOwner(target,vehicle)
        or (target~=mech and getPedOccupiedVehicleSeat(mech)==0)
        or not nearby(mech,vehicle,6) then return end
    local kits, neon = getEquipment(vehicle)
    if not kits or (kits[kit] and kits[kit].installed) then
        outputChatBox("[Mechanic] This kit is already installed or equipment data is unavailable.",mech,255,90,90)
        return
    end
    local offer={seller=mech,vehicle=vehicle,vehicleID=id,kit=kit,price=price}
    pendingSales[target]=offer
    triggerClientEvent(target,"Tune:OpenKitOffer",resourceRoot,{
        sellerName=getPlayerName(mech),kit=kit,price=price,vehicleID=id
    })
    setTimer(function(customer,pending)
        if pendingSales[customer]==pending then
            pendingSales[customer]=nil
            if isElement(customer) then outputChatBox("[Mechanic] Kit offer expired.",customer,255,170,60) end
            if isElement(pending.seller) then outputChatBox("[Mechanic] Kit offer expired.",pending.seller,255,170,60) end
        end
    end,30000,1,target,offer)
    outputChatBox("[Mechanic] Kit offer sent to "..getPlayerName(target)..".",mech,80,220,130)
end)

addEvent("Tune:KitOfferDecision", true)
addEventHandler("Tune:KitOfferDecision", root, function(accepted)
    local customer=client
    if not customer or source~=customer then return end
    local offer=pendingSales[customer]
    if not offer then return end
    pendingSales[customer]=nil
    local seller,vehicle,kit,price=offer.seller,offer.vehicle,offer.kit,offer.price
    if accepted~=true then
        if isElement(seller) then outputChatBox("[Mechanic] Customer declined the kit offer.",seller,255,170,60) end
        outputChatBox("[Mechanic] Kit offer declined.",customer,255,170,60)
        return
    end
    if not isElement(seller) or not mechanic(seller) or not isElement(vehicle)
        or not validVehicle(vehicle) or vehicleID(vehicle)~=offer.vehicleID
        or not isPedInVehicle(customer) or getPedOccupiedVehicle(customer)~=vehicle
        or getPedOccupiedVehicleSeat(customer)~=0 or not isOwner(customer,vehicle)
        or not isPedInVehicle(seller) or getPedOccupiedVehicle(seller)~=vehicle
        or (seller~=customer and getPedOccupiedVehicleSeat(seller)==0)
        or not nearby(seller,vehicle,6) then
        outputChatBox("[Mechanic] Kit offer is no longer valid.",customer,255,80,80)
        return
    end
    local kits,neon=getEquipment(vehicle)
    if not kits or (kits[kit] and kits[kit].installed) then
        outputChatBox("[Mechanic] Kit is already installed or data could not be loaded.",customer,255,80,80)
        return
    end
    if getPlayerMoney(customer)<price or not takePlayerMoney(customer,price) then
        outputChatBox("[Mechanic] Not enough money to accept this offer.",customer,255,80,80)
        return
    end
    kits[kit]=kits[kit] or {}
    kits[kit].installed=true
    if kit=="drift" then
        local handling=getVehicleHandling(vehicle)
        kits.drift.base={}
        for _,key in ipairs(KIT_HANDLING_KEYS) do
            local value=handling[key]
            if type(value)=="number" or type(value)=="string" or (key=="centerOfMass" and type(value)=="table") then
                kits.drift.base[key]=copyHandlingValue(value)
            end
        end
    end
    if not saveEquipment(offer.vehicleID,kits,neon) then
        givePlayerMoney(customer,price)
        outputChatBox("[Mechanic] Database save failed; payment was refunded.",customer,255,80,80)
        return
    end
    if seller~=customer then givePlayerMoney(seller,price) end
    triggerClientEvent(seller,"Tune:LegacyKitStateUpdated",resourceRoot,offer.vehicleID,kits)
    setElementData(vehicle,"Tune:Kits",kits,true)
    setElementData(vehicle,"Tune:Neon",neon,true)
    applyActiveKit(vehicle,kits)
    outputChatBox("[Mechanic] "..kit.." kit installed successfully.",customer,80,220,130)
    if seller~=customer then outputChatBox("[Mechanic] Kit sale completed for $"..price..".",seller,80,220,130) end
end)
