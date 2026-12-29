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
        engineType="electric",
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
    local active=tostring(kits.active or ""); local base=kits.baseHandling or (kits.drift and kits.drift.base) or {}
    local h=getVehicleHandling(vehicle)
    local function baseValue(key)
        local value=tonumber(base[key]) or tonumber(h[key])
        return value or 1
    end
    if active=="drift" and kits.drift and kits.drift.installed then
        -- Drift setup: rear-wheel drive with near-normal overall grip and only a mild
        -- rear bias. The kit should slide when the driver steers and applies throttle,
        -- not spin by itself while travelling straight.
        local isModel562=getElementModel(vehicle)==562
        -- Keep model 562 AWD: all four wheels participate in the slide, while
        -- GTA's normal front steering remains responsible for direction.
        safeSetHandling(vehicle,"driveType",isModel562 and "awd" or "rwd")
        -- Keep the axle balance close to neutral to avoid snap oversteer.
        safeSetHandling(vehicle,"tractionBias",math.max(0.46,math.min(0.50,baseValue("tractionBias")-0.02)))
        -- A mild grip reduction allows controllable drift without a sudden spin.
        safeSetHandling(vehicle,"tractionMultiplier",math.max(0.82,baseValue("tractionMultiplier")*(isModel562 and 0.94 or 0.92)))
        safeSetHandling(vehicle,"tractionLoss",math.max(0.82,baseValue("tractionLoss")*(isModel562 and 0.96 or 0.95)))
        -- Keep the requested model 562 speed and acceleration even when old
        -- saved kit baseHandling values exist from an earlier profile.
        if isModel562 then
            -- Model 562 uses the responsive lightweight setup while Drift Kit is active.
            safeSetHandling(vehicle,"mass",1800)
            safeSetHandling(vehicle,"turnMass",4000)
            safeSetHandling(vehicle,"maxVelocity",300)
            safeSetHandling(vehicle,"engineAcceleration",220)
            safeSetHandling(vehicle,"engineInertia",20)
        else
            safeSetHandling(vehicle,"maxVelocity",baseValue("maxVelocity")*1.35)
            safeSetHandling(vehicle,"engineAcceleration",baseValue("engineAcceleration")*1.30)
            safeSetHandling(vehicle,"engineInertia",math.max(10,baseValue("engineInertia")*0.95))
        end
        safeSetHandling(vehicle,"steeringLock",math.min(52,baseValue("steeringLock")+8))
        -- Lower and soften the suspension only while Drift is active.
        safeSetHandling(vehicle,"suspensionLowerLimit",baseValue("suspensionLowerLimit")-0.08)
        safeSetHandling(vehicle,"suspensionForceLevel",math.max(0.1,baseValue("suspensionForceLevel")*0.88))
        safeSetHandling(vehicle,"suspensionDamping",math.max(0.1,baseValue("suspensionDamping")*0.92))
        safeSetHandling(vehicle,"suspensionHighSpeedDamping",math.max(0.1,baseValue("suspensionHighSpeedDamping")*0.92))
        -- Lower center of mass to reduce roll-over while the car is sideways.
        local com=base.centerOfMass
        if type(com)=="table" then
            safeSetHandling(vehicle,"centerOfMass",{com[1] or 0,com[2] or 0,(com[3] or 0)-0.15})
        end
    elseif active=="shoty" and kits.shoty and kits.shoty.installed then
        safeSetHandling(vehicle,"maxVelocity",baseValue("maxVelocity")*1.12)
        safeSetHandling(vehicle,"engineAcceleration",baseValue("engineAcceleration")*1.20)
        safeSetHandling(vehicle,"brakeDeceleration",baseValue("brakeDeceleration")*1.08)
    elseif active=="sport" and kits.sport and kits.sport.installed then
        safeSetHandling(vehicle,"maxVelocity",baseValue("maxVelocity")*1.10)
        safeSetHandling(vehicle,"engineAcceleration",baseValue("engineAcceleration")*1.10)
        safeSetHandling(vehicle,"tractionMultiplier",baseValue("tractionMultiplier")*1.08)
        safeSetHandling(vehicle,"tractionLoss",baseValue("tractionLoss")*1.04)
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

-- /sell <drift|shoty|sport> <playerID> <price> (alias: /sellkit).
-- Sales work on every persistent vehicle, including the seller's own vehicle.
local function sellKitCommand(seller,_,kit,targetID,price)
    kit=tostring(kit or ""):lower()
    targetID,price=tonumber(targetID),tonumber(price)
    if not mechanic(seller) then
        outputChatBox("Only Mechanic faction members can sell kits.",seller,255,70,70)
        return
    end
    if not KIT_NAMES[kit] or not targetID or not price or price<1 or price~=math.floor(price) then
        outputChatBox("Use: /sell <drift|shoty|sport> <PlayerID> <Price>",seller,255,190,60)
        return
    end
    local target
    for _,p in ipairs(getElementsByType("player")) do
        if getElementData(p,"loggedIn")==true and tonumber(getElementData(p,"ID"))==targetID then
            target=p
            break
        end
    end
    if not target or not isPedInVehicle(target) or getPedOccupiedVehicleSeat(target)~=0 then
        outputChatBox("Target must be online and driving the vehicle.",seller,255,70,70)
        return
    end
    local v=getPedOccupiedVehicle(target)
    if not validSaleVehicle(v) or not nearby(seller,v,6) then
        outputChatBox("Stand next to the target vehicle. This vehicle cannot receive persistent tuning data.",seller,255,70,70)
        return
    end
    local kits=getSaleEquipment(v)
    if not kits or (kits[kit] and kits[kit].installed) then
        outputChatBox("This vehicle already has this kit installed or its data could not be loaded.",seller,255,70,70)
        return
    end
    if pendingSales[target] then
        outputChatBox("This player already has a pending kit offer.",seller,255,70,70)
        return
    end
    local offer={seller=seller,vehicle=v,vehicleID=saleVehicleID(v),kit=kit,price=price}
    pendingSales[target]=offer
    outputChatBox("Mechanic offered "..kit.." kit for $"..price..". Type /acceptkit within 30 seconds.",target,80,220,130)
    outputChatBox("Kit offer sent.",seller,80,220,130)
    setTimer(function(p,o)
        if pendingSales[p]==o then
            pendingSales[p]=nil
            if isElement(p) then outputChatBox("Kit offer expired.",p,255,170,60) end
            if isElement(o.seller) then outputChatBox("Kit offer expired.",o.seller,255,170,60) end
        end
    end,30000,1,target,offer)
end
addCommandHandler("sell",sellKitCommand)
addCommandHandler("sellkit",sellKitCommand)

addCommandHandler("acceptkit",function(player)
    local o=pendingSales[player]
    if not o then outputChatBox("You have no pending kit offer.",player,255,70,70); return end
    pendingSales[player]=nil
    local v,seller,kit,price=o.vehicle,o.seller,o.kit,o.price
    if not isElement(seller) or not mechanic(seller) or not validSaleVehicle(v)
        or saleVehicleID(v)~=o.vehicleID or not isPedInVehicle(player)
        or getPedOccupiedVehicle(player)~=v or getPedOccupiedVehicleSeat(player)~=0
        or not nearby(seller,v,6) then
        outputChatBox("Kit offer is no longer valid.",player,255,70,70)
        return
    end
    local kits,neon=getSaleEquipment(v)
    if not kits or (kits[kit] and kits[kit].installed) then
        outputChatBox("Kit is already installed or vehicle data could not be loaded.",player,255,70,70)
        return
    end
    if getPlayerMoney(player)<price then outputChatBox("Not enough cash.",player,255,70,70); return end
    kits[kit]=kits[kit] or {}
    kits[kit].installed=true
    if kit=="drift" then
        local h=getVehicleHandling(v)
        kits.drift.base={tractionMultiplier=tonumber(h.tractionMultiplier) or 1,tractionLoss=tonumber(h.tractionLoss) or 1}
    end
    if not takePlayerMoney(player,price) then outputChatBox("Payment failed.",player,255,70,70); return end
    if not saveEquipment(o.vehicleID,kits,neon) then
        givePlayerMoney(player,price)
        outputChatBox("Database save failed; your cash was refunded.",player,255,70,70)
        return
    end
    -- A self-sale charges the mechanic once without transferring the money back to them.
    if seller~=player then givePlayerMoney(seller,price) end
    setElementData(v,"Tune:Kits",kits,true)
    setElementData(v,"Tune:Neon",neon,true)
    applyActiveKit(v,kits)
    outputChatBox(kit.." kit installed. Manage it from the vehicle panel.",player,80,220,130)
    if seller==player then
        outputChatBox("You installed "..kit.." kit on your own vehicle for $"..price..".",seller,80,220,130)
    else
        outputChatBox("Kit sale completed for $"..price..".",seller,80,220,130)
    end
end)
local function toggleKit(player,kit)
    if not isPedInVehicle(player) or getPedOccupiedVehicleSeat(player)~=0 then outputChatBox("You must be driving your personal vehicle.",player,255,70,70); return end
    local v=getPedOccupiedVehicle(player)
    if not validVehicle(v) or not isOwner(player,v) then outputChatBox("This is not your personal vehicle.",player,255,70,70); return end
    local kits,neon=getEquipment(v)
    if not kits or not (kits[kit] and kits[kit].installed) then outputChatBox("This vehicle does not have this kit installed.",player,255,70,70); return end
    local old=tostring(kits.active or "")
    if old==kit then restoreKitBase(v,kits); kits.active=false; kits.baseHandling=nil
    else
        if old~="" then restoreKitBase(v,kits) end
        captureKitBase(v,kits); kits.active=kit
    end
    saveEquipment(vehicleID(v),kits,neon); setEquipmentData(v,kits,neon); applyActiveKit(v,kits)
    outputChatBox(kits.active==kit and (kit.." mode enabled.") or (kit.." mode disabled."),player,90,210,140)
end
addCommandHandler("drift",function(p) toggleKit(p,"drift") end)
addCommandHandler("shoty",function(p) toggleKit(p,"shoty") end)
addCommandHandler("sport",function(p) toggleKit(p,"sport") end)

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
