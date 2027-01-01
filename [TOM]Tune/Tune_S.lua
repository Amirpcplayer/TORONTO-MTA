local accSys = exports["[TOM]Accounts"]
addEventHandler("onResourceStart",resourceRoot,function(res)
	if res ~= getThisResource() then return false end
    if dbExec(CanactionMysql,"CREATE TABLE IF NOT EXISTS `"..DataBaseName.."`.`tunes` ( `vehID` INT NOT NULL , `Engine` INT NOT NULL , `RightPanel` JSON NOT NULL DEFAULT '[ {} ]', `LeftPanel` JSON NOT NULL DEFAULT '[ {} ]') ENGINE = InnoDB;") then 
       -- dbExec(CanactionMysql,"ALTER TABLE `"..DataBaseName.."`.`tunes` ADD PRIMARY KEY(`vehID`);")
		print("[Panel-Tune]: DataBase Connected")
        print("Tel: Thunderking")
	else
        print("DataBase Error")
        cancelEvent()
	end
end)
TestSystem = {
    Testes = {},
    Timers = {},
}
TestSystemTable = {
    Testes = {},
    Timers = {},
}

local function finishTuneTest(vehicleID, message)
    local test = TestSystemTable.Testes[vehicleID]
    if type(test) ~= "table" then return false end
    local vehicle = test[3] and test[3].vehicle
    local mechanicPlayer = test[3] and test[3].mechanic
    local customer = test[3] and test[3].customer

    if isElement(customer) and isTimer(TestSystemTable.Timers[customer]) then
        killTimer(TestSystemTable.Timers[customer])
    end
    if isElement(customer) then TestSystemTable.Timers[customer] = nil end

    if isElement(vehicle) then
        for key, value in pairs(test[2] or {}) do
            setVehicleHandling(vehicle, key, value)
        end
        for _, upgrade in ipairs(getVehicleUpgrades(vehicle)) do
            removeVehicleUpgrade(vehicle, upgrade)
        end
        for _, upgrade in ipairs(test[1] or {}) do
            addVehicleUpgrade(vehicle, upgrade)
        end
        setElementData(vehicle, "Tune:Tested", false)
    end

    if isElement(mechanicPlayer) then
        setElementData(mechanicPlayer, "Tune:Tested", false)
        if message then outputChatBox(message, mechanicPlayer, 0, 0, 0, true) end
    end
    if isElement(customer) then
        setElementData(customer, "Tune:Tested", false)
        if message then outputChatBox(message, customer, 0, 0, 0, true) end
    end

    TestSystemTable.Testes[vehicleID] = nil
    return true
end

function SendAdmin(Str)
	for index,allAdmins in ipairs(getElementsByType("player")) do
		if getElementData(allAdmins,"loggedIn") == true then
		local rank = tonumber(accSys:GetPlayerData(allAdmins, "pAdmin"))
			if rank >= 1 then
				outputChatBox(tostring(Str),allAdmins,255,255,255,true)
			end
		end
	end
end


addEvent("Tune:AdvancedClientAck", true)
addEventHandler("Tune:AdvancedClientAck", root, function(vehicleID, stage, details)
    if client ~= source and source ~= client then
        -- The client element is authoritative for this acknowledgement.
    end
    outputDebugString("[Tune Server ACK] client="..tostring(client).." vehicle="..tostring(vehicleID).." stage="..tostring(stage).." details="..tostring(details), 3)
end)

addEvent("Tune:ClientRenderReport", true)
addEventHandler("Tune:ClientRenderReport", root, function(vehicleID, stage, details)
    -- Diagnostic-only event: log sender/source explicitly instead of silently
    -- discarding a report if the event source differs from the client element.
    local senderName = isElement(client) and getPlayerName(client) or "NO_CLIENT"
    outputDebugString("[Tune Client Report RX] sender="..tostring(senderName).." source="..tostring(source).." client="..tostring(client).." vehicle="..tostring(vehicleID).." stage="..tostring(stage).." details="..tostring(details), 3)
end)

addCommandHandler("tune",function(player,cmd)
    if isPlayerInGrage(player) ~= true then
        outputChatBox("Shoma Dar Garage Nistid !", player, 255, 0, 0, true)
        return
    end
    if isPlayerinMechanicFaction(player) ~= true then
        outputChatBox("Shoma Mechanic Nistid !", player, 255, 0, 0, true)
        return
    end
    if not isPedInVehicle(player) then
        outputChatBox("Shoma Savar Mashin Nistid !", player, 255, 0, 0, true)
        return
    end

    local vehicle = getPedOccupiedVehicle(player)
    local controller = getVehicleController(vehicle)
    if not controller then
        outputChatBox("Kasi Ranande Nis !", player, 255, 0, 0, true)
        return
    end
    if isVehicleTypeMotor(getElementModel(vehicle)) then
        outputChatBox("Motor Ro Nemishe Tune Zad !", player, 255, 0, 0, true)
        return
    end

    -- Allow the mechanic to tune their own personal vehicle from the driver
    -- seat, or a customer's vehicle while seated as a passenger.
    if isFactionOrGangTuneVehicle(vehicle) then
        outputChatBox("Tune Faghat Baraye Mashin Shakhsi Mojaz Ast !", player, 255, 0, 0, true)
        return
    end

    local owner = tostring(getVehicleOwner(vehicle) or "")
    if owner == "" or owner ~= getPlayerName(controller) then
        outputChatBox("Mashin Bayad Maleke Ranande Bashad !", player, 255, 0, 0, true)
        return
    end
    if getPedOccupiedVehicleSeat(player) == 0 and controller ~= player then
        outputChatBox("Shoma Nabayd Ranande Bashid !", player, 255, 0, 0, true)
        return
    end

    local vehicleID = getVehicleDataID(vehicle)
    if not vehicleID or vehicleID == false then
        outputChatBox("Vehicle ID is not valid.", player, 255, 0, 0, true)
        return
    end

    dbExec(CanactionMysql,
        "INSERT INTO tunes (vehID, Engine) SELECT ?, 0 WHERE NOT EXISTS (SELECT 1 FROM tunes WHERE vehID = ?)",
        vehicleID, vehicleID
    )
    local supportedUpgrades=tunining_suport[getElementModel(vehicle)] or {}
    local installedUpgrades=getVehicleUpgrades(vehicle) or {}
    local currentEngine=tonumber(getElementData(vehicle,"Tune:Motor")) or 0
    local comboCount=type(RightSideG)=="table" and type(RightSideG.ComboBox)=="table" and #RightSideG.ComboBox or -1
    local editCount=0
    if type(RightSideG)=="table" and type(RightSideG.EditBox)=="table" then for _ in pairs(RightSideG.EditBox) do editCount=editCount+1 end end
    local engineCount=type(RightSideG)=="table" and type(RightSideG.Engines)=="table" and #RightSideG.Engines or -1
    outputDebugString("[Tune Server] /tune payload vehicle="..tostring(vehicleID).." model="..tostring(getElementModel(vehicle)).." supported="..tostring(#supportedUpgrades).." installed="..tostring(#installedUpgrades).." engine="..tostring(currentEngine).." config="..tostring(type(RightSideG)).." combos="..tostring(comboCount).." edits="..tostring(editCount).." engines="..tostring(engineCount),3)
    local kitState=getElementData(vehicle,"Tune:Kits")
    if type(kitState)~="table" then kitState={drift={installed=false},shoty={installed=false},sport={installed=false},active=false} end
    local sent=triggerClientEvent(player, "Tune:OpenAdvancedCEF_V2", root, player,
        getPlayerName(controller), vehicleID, getVehicleHandling(vehicle),
        supportedUpgrades, LeftSidePrices, RightSidePrices, RightSideG, installedUpgrades, currentEngine, kitState)
    outputDebugString("[Tune Server] /tune event dispatch result="..tostring(sent),3)
end)

function refreshVehicleUpGrade(theVehcile)
    if theVehcile and isElement(theVehcile) then
        if getVehicleDataID(theVehcile) == false then return false end
        Query = dbQuery(CanactionMysql, "SELECT * FROM tunes WHERE vehID = "..getVehicleDataID(theVehcile)..";" )
	    result, rows = dbPoll(Query, 500)
        if (result and rows > 0) then
            for index, row in pairs(result) do
                if row["RightPanel"] ~= "[]" then 
                    RightPanelForTuneRefreshVehicle = fromJSON(row["RightPanel"])
                    for i,v in pairs(RightPanelForTuneRefreshVehicle) do
						setVehicleHandling(theVehcile,i,v)
                    end
                end 
                if row["LeftPanel"] ~= "[]" then 
                    LeftPanelForTuneRefreshVehicle = fromJSON(row["LeftPanel"])
                    for i,v in pairs(LeftPanelForTuneRefreshVehicle) do 
                        if v == true then 
                            addVehicleUpgrade(theVehcile,i)
                        end
                    end
                end
                if tonumber(row["Engine"]) ~= 0 then 
                    if getElementData(theVehcile,"Tune:Motor") == 0 or getElementData(theVehcile,"Tune:Motor") == false then 
                        setElementData(theVehcile,"Tune:Motor",tonumber(row["Engine"]))
                        local engineConfig = RightSideG.Engines[tonumber(row["Engine"])]
                        local currentHandling = getVehicleHandling(theVehcile)
                        local speedKey, accelerationKey = engineConfig[4], engineConfig[5]
                        local oldSpeed = tonumber(currentHandling[speedKey]) or 0
                        local oldAcceleration = tonumber(currentHandling[accelerationKey]) or 0
                        setVehicleHandling(theVehcile, speedKey, oldSpeed + (tonumber(engineConfig[6]) or 0))
                        setVehicleHandling(theVehcile, accelerationKey, oldAcceleration + (tonumber(engineConfig[7]) or 0))
                        currentHandling = nil
                    end
                else 
                    setElementData(theVehcile,"Tune:Motor",0)
                end
            end
            LeftPanelForTuneRefreshVehicle = nil
            RightPanelForTuneRefreshVehicle = nil
        end
        dbFree(Query)
    end
end
function getPlayerMoneys(LeftSide,RightSide,Engine)
    Jame = 0
    for i=1,#LeftSide do 
        if getVehicleUpgradeSlotName(LeftSide[i][1]) ~= "Nitro" then 
            Jame = Jame+tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][1]+LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][2])
        else
            Jame = Jame+tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][1]+LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][2])
        end
    end
    for i=1,#RightSide do 
        if getHandelingSpeckFa(RightSide[i][1]) == "DragMultipler" or getHandelingSpeckFa(RightSide[i][1]) == "TractionMultipler" or getHandelingSpeckFa(RightSide[i][1]) == "TractionLoss" or getHandelingSpeckFa(RightSide[i][1]) == "Ertefa" or getHandelingSpeckFa(RightSide[i][1]) == "SuspensionHSDamping" or getHandelingSpeckFa(RightSide[i][1]) == "SuspensionADMultipler" then
            Jame = Jame+tonumber(RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][1]+RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][2])
        else 
            Jame = Jame+tonumber(RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][RightSide[i][2]][1]+RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][RightSide[i][2]][2])
        end
    end
    if Engine ~= 0 then 
        Jame = Jame+RightSideG.Engines[Engine][2]+RightSideG.Engines[Engine][3]
    end
    return Jame
end

function table.contains(table, element)
  for _, value in pairs(table) do
    if value == element then
      return true
    end
  end
  return false
end
 
addCommandHandler("atune",function(Player,Cmd)
    if getElementData(Player,"Tune:TuneResusit") == false then outputChatBox("Shoma Az Kasi Darkhasti Nadarid !",Player,255,0,0,true) return end
    MechanicRequsit = FindPlayer(getElementData(Player,"Tune:TuneResusit"))
    if not MechanicRequsit then outputChatBox("Player Dar Server Nist !",Player,255,0,0,true) setElementData(Player,"Tune:LeftSideTunes",false) setElementData(Player,"Tune:RightSideTunes",false) setElementData(Player,"Tune:TuneResusit",false) setElementData(Player,"Tune:VehicleID",false) return end
    if isPedInVehicle(Player) ~= true then outputChatBox("Shoma Bayad Savar Mashin Bashid !",Player,255,0,0,true) return end 
    if isPedInVehicle(MechanicRequsit) ~= true then outputChatBox("Mechanic Bayad Savar Mashin Bashad !",Player,255,0,0,true) return end
    if getVehicleDataID(getPedOccupiedVehicle(Player)) ~= getElementData(Player,"Tune:VehicleID") then outputChatBox("Shoma Savar Mashini Ke Darkhast Tune Darad Savar Nashodid !",Player,255,0,0,true) return end
    if getVehicleDataID(getPedOccupiedVehicle(MechanicRequsit)) ~= getElementData(Player,"Tune:VehicleID") then outputChatBox("Mechanic Bayad Savar Mashini Ke Darkhast Tune Darad Savar Bashad !",Player,255,0,0,true) return end
    LeftSide = getElementData(Player,"Tune:LeftSideTunes")
    RightSide = getElementData(Player,"Tune:RightSideTunes")
    Engine = getElementData(Player,"Tune:EngineSelected")
    if getPlayerMoney(Player) < getPlayerMoneys(getElementData(Player,"Tune:LeftSideTunes"),getElementData(Player,"Tune:RightSideTunes"),Engine) then outputChatBox("Shoma Pool'e Kafi Nadarid !",Player,255,0,0,true) return end 
    Query = dbQuery(CanactionMysql, "SELECT * FROM tunes WHERE vehID = "..getVehicleDataID(getPedOccupiedVehicle(MechanicRequsit))..";" )
    result, rows = dbPoll(Query, 500)
    if (result and rows > 0) then
        for index, row in pairs(result) do
            RightPanelVehicleMoshtari = fromJSON(row["RightPanel"])
            for i=1,#RightSide do 
                RightPanelVehicleMoshtari[RightSide[i][1]] = RightSide[i][2]
                if #RightSidePrices[tostring(getHandelingSpeckFa(RightSide[i][1]))] ~= 2 then 
                    takePlayerMoney(Player,RightSidePrices[tostring(getHandelingSpeckFa(RightSide[i][1]))][RightSide[i][2]][1])
                    givePlayerMoney(MechanicRequsit,RightSidePrices[tostring(getHandelingSpeckFa(RightSide[i][1]))][RightSide[i][2]][2])
                else
                    takePlayerMoney(Player,RightSidePrices[tostring(getHandelingSpeckFa(RightSide[i][1]))][1])
                    givePlayerMoney(MechanicRequsit,RightSidePrices[tostring(getHandelingSpeckFa(RightSide[i][1]))][2])
                end
            end
            LeftPanelVehicleMoshtari = fromJSON(row["LeftPanel"])
            for i=1,#LeftSide do 
				wheels = {1025, 1073, 1074, 1075, 1076, 1077, 1078, 1079, 1080, 1081, 1082, 1083, 1084, 1085, 1096, 1097, 1098}
				spoilers = {1000, 1001, 1002, 1003, 1014, 1015, 1016, 1023, 1049, 1050, 1058, 1060, 1138, 1139, 1146, 1147, 1158, 1162, 1163, 1164}
				nitros = {1008, 1009, 1010}
				if table.contains(wheels, LeftSide[i][1]) then
					for _,b in pairs(wheels) do
						if LeftPanelVehicleMoshtari[tostring(b)] == true then
							LeftPanelVehicleMoshtari[tostring(b)] = false
						end
					end
				elseif table.contains(spoilers, LeftSide[i][1]) then
					for _,b in pairs(spoilers) do
						if LeftPanelVehicleMoshtari[tostring(b)] == true then
							LeftPanelVehicleMoshtari[tostring(b)] = false
						end
					end
				elseif table.contains(nitros, LeftSide[i][1]) then
					for _,b in pairs(nitros) do
						if LeftPanelVehicleMoshtari[tostring(b)] == true then
							LeftPanelVehicleMoshtari[tostring(b)] = false
						end
					end
				end
				LeftPanelVehicleMoshtari[tostring(LeftSide[i][1])] = true
                if getVehicleUpgradeSlotName(LeftSide[i][1]) ~= "Nitro" then 
                    takePlayerMoney(Player,tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][1]+LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][2]))
                    givePlayerMoney(MechanicRequsit,tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][2]))
                else
                    takePlayerMoney(Player,tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][1]+LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][2]))
                    givePlayerMoney(MechanicRequsit,tonumber(LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][2]))
                end
            end
        end
        if RightPanelVehicleMoshtari then 
            RightPanelVehicleMoshtariSaved = toJSON(RightPanelVehicleMoshtari)
            dbExec(CanactionMysql,"UPDATE `tunes` SET `RightPanel` = '"..RightPanelVehicleMoshtariSaved.."' WHERE vehID = "..getVehicleDataID(getPedOccupiedVehicle(Player)).."")
            RightPanelVehicleMoshtari = nil
            RightPanelVehicleMoshtariSaved = nil
        end 
        if LeftPanelVehicleMoshtari then 
            LeftPanelVehicleMoshtariSaved = toJSON(LeftPanelVehicleMoshtari)
            dbExec(CanactionMysql,"UPDATE `tunes` SET `LeftPanel` = '"..LeftPanelVehicleMoshtariSaved.."' WHERE vehID = "..getVehicleDataID(getPedOccupiedVehicle(Player)).."")
            LeftPanelVehicleMoshtari = nil
            LeftPanelVehicleMoshtariSaved = nil
        end
        if Engine ~= 0 then 
            takePlayerMoney(Player,RightSideG.Engines[tonumber(Engine)][2])
            givePlayerMoney(MechanicRequsit,RightSideG.Engines[tonumber(Engine)][3])
            dbExec(CanactionMysql,"UPDATE `tunes` SET `Engine` = '"..tonumber(Engine).."' WHERE vehID = "..getVehicleDataID(getPedOccupiedVehicle(Player)).."")
        end
    end
    dbFree(Query)
    RightSide,LeftSide = nil,nil
    refreshVehicleUpGrade(getPedOccupiedVehicle(Player))
    outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Tune Anjam Shod !#ff0000 -"..getPlayerMoneys(getElementData(Player,"Tune:LeftSideTunes"),getElementData(Player,"Tune:RightSideTunes"),Engine).."$",Player,0,0,0,true)
    outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Tune Anjam Shod !",MechanicRequsit,0,0,0,true)
	--givePlayerMoney(MechanicRequsit, tonumber(getElementData(Player,"Tune:LeftSideTunes"),getElementData(Player,"Tune:RightSideTunes"),Engine)/2.5)
    setElementData(Player,"Tune:VehicleID",false)
    setElementData(Player,"Tune:LeftSideTunes",false)
    setElementData(Player,"Tune:RightSideTunes",false)
    setElementData(MechanicRequsit,"Tune:SendTuneRequsit",false)
    setElementData(Player,"Tune:TuneResusit",false)
    setElementData(Player,"Tune:EngineSelected",false)
    setElementData(Player,"Tune:VehicleID",false)
    MechanicRequsit = nil
end)
addCommandHandler("rtune",function(Player,cmd)
    if getElementData(Player,"Tune:TuneResusit") == false then outputChatBox("Shoma Az Kasi Darkhasti Nadarid !",Player,255,0,0,true) return end
    MechanicRequsitForRejectTune = FindPlayer(getElementData(Player,"Tune:TuneResusit"))
    if MechanicRequsitForRejectTune then 
        setElementData(MechanicRequsitForRejectTune,"Tune:SendTuneRequsit",false)
        outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: DarKhast Tune Tavasot "..TuneSystemThem.outputChatBoxColor[1]..""..getPlayerName(Player).."#ffffff Rad Shod !",MechanicRequsitForRejectTune,0,0,0,true)
        MechanicRequsitForRejectTune = nil
    end
    setElementData(Player,"Tune:VehicleID",false)
    setElementData(Player,"Tune:LeftSideTunes",false)
    setElementData(Player,"Tune:RightSideTunes",false)
    setElementData(Player,"Tune:TuneResusit",false)
    setElementData(Player,"Tune:VehicleID",false)
    setElementData(Player,"Tune:EngineSelected",false)
    outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Darkhast Tune Ra Rad Kardid !",Player,0,0,0,true)
end)
local sanitizeTuneTestSelection
function addVehicleHandelingAndUpGrade(Player,Moshtari,VehicleID,LeftSide,RightSide,EngineSelected)
    -- Do not trust a player element supplied in a remote-event payload.
    if not client or Player ~= client then return end
    if isPlayerinMechanicFaction(Player) ~= true then
        outputChatBox("Only mechanics can request vehicle tuning.",Player,255,0,0,true)
        return
    end
    if isPlayerInGrage(Player) ~= true then outputChatBox("Shoma Dar Garage Nistid !",Player,255,0,0,true) return end
    if type(Moshtari) ~= "string" or #Moshtari < 1 or #Moshtari > 64 then return end
    Find = FindPlayer(Moshtari)
	Vehicle = getPedOccupiedVehicle(Player)
    if not isElement(Vehicle) or type(LeftSide) ~= "table" or type(RightSide) ~= "table" then
        outputChatBox("Tune request data is invalid.",Player,255,0,0,true)
        Find = nil
        return
    end
    if tonumber(VehicleID) ~= tonumber(getVehicleDataID(Vehicle)) then
        outputChatBox("Vehicle data does not match the current vehicle.",Player,255,0,0,true)
        Find = nil
        return
    end
    LeftSide, RightSide = sanitizeTuneTestSelection(Vehicle,LeftSide,RightSide)
    EngineSelected = tonumber(EngineSelected) or 0
    local engineCount = type(RightSideG.Engines) == "table" and #RightSideG.Engines or 0
    if EngineSelected < 0 or EngineSelected > engineCount or EngineSelected % 1 ~= 0 then
        EngineSelected = 0
    end
    -- Restore any live, non-persistent preview before committing the selected tune.
    if type(restoreTuneLivePreview)=="function" then restoreTuneLivePreview(VehicleID) end
    if Find then 
	    if getElementData(Vehicle,"Tune:Tested") == true then outputChatBox("In Mashin Dar Hale Hazer Tune Test Khorde Ast !",Player,255,0,0,true) return end
        if getElementData(Find,"Tune:Tested") == true then outputChatBox("Ghablan Yeki Dighe Barash Test Tune Ro Zade !",Player,255,0,0,true) return end 
        if getElementData(Find,"Tune:TuneResusit") ~= false then outputChatBox("Ishon Yek Darkhast Darand !",Player,255,0,0,true) return end
        if getElementData(Player,"Tune:SendTuneRequsit") ~= false then outputChatBox("Shoma Ghabalan Be Yek Nafar Dighar DarKhast Dadid !",Player,255,0,0,true) return end
        setElementData(Find,"Tune:LeftSideTunes",LeftSide)
        setElementData(Find,"Tune:RightSideTunes",RightSide)
        setElementData(Player,"Tune:SendTuneRequsit",getPlayerName(Find))
        setElementData(Find,"Tune:TuneResusit",getPlayerName(Player))
        setElementData(Find,"Tune:VehicleID",VehicleID)
        setElementData(Find,"Tune:EngineSelected",EngineSelected)
        outputChatBox("#ffffffDarKhast Baraye Player #00ff00"..getPlayerName(Find).."#ffffff Ersal Shod !",Player,0,255,0,true)
        if EngineSelected > 0 then 
            outputChatBox("#00ff00-|"..TuneSystemThem.outputChatBoxColor[1]..""..RightSideG.Engines[EngineSelected][1].."#ffffff , #00ff00 (#ffffffHazine:#00ff00 "..RightSideG.Engines[EngineSelected][2].."$#ffffff + #00ff00"..RightSideG.Engines[EngineSelected][3].."$#ffffff (Dastmozd) #00ff00) #ffffff!",Find,0,0,0,true)
        end
        for i=1,#LeftSide do 
            if getVehicleUpgradeSlotName(LeftSide[i][1]) ~= "Nitro" then 
                outputChatBox("#00ff00-|"..TuneSystemThem.outputChatBoxColor[1]..""..getVehicleUpgradeSlotName(LeftSide[i][1]).."#ffffff , #00ff00 (#ffffffHazine:#00ff00 "..LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][1].."$#ffffff + #00ff00"..LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][2].."$#ffffff (Dastmozd) #00ff00) #ffffff!",Find,0,0,0,true)
            else
                local NoeNitroe = "nil"
                if LeftSide[i][1] == 1008 then 
                    NoeNitroe = "1X"
                elseif LeftSide[i][1] == 1009 then 
                    NoeNitroe = "2X"
                elseif LeftSide[i][1] == 1010 then 
                    NoeNitroe = "3X"
                end
                outputChatBox("#00ff00-|"..TuneSystemThem.outputChatBoxColor[1]..""..getVehicleUpgradeSlotName(LeftSide[i][1]).." #ffffff"..NoeNitroe.."#ffffff , #00ff00 (#ffffffHazine:#00ff00 "..LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][1].."$#ffffff + #00ff00"..LeftSidePrices[getVehicleUpgradeSlotName(LeftSide[i][1])][LeftSide[i][1]][2].."$#ffffff (Dastmozd)#00ff00 )#ffffff !",Find,0,0,0,true)
                NoeNitroe = nil
            end
        end
        for i=1,#RightSide do 			
            if getHandelingSpeckFa(RightSide[i][1]) == "DragMultipler" or getHandelingSpeckFa(RightSide[i][1]) == "TractionMultipler" or getHandelingSpeckFa(RightSide[i][1]) == "TractionLoss" or getHandelingSpeckFa(RightSide[i][1]) == "Ertefa" or getHandelingSpeckFa(RightSide[i][1]) == "SuspensionHSDamping" or getHandelingSpeckFa(RightSide[i][1]) == "SuspensionADMultipler" then
				outputChatBox(TuneSystemThem.outputChatBoxColor[1].."    "..getHandelingSpeckFa(RightSide[i][1]).."#ffffff ,#00ff00 (#ffffffHazine:#00ff00"..RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][1].."$#ffffff + #00ff00 "..RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][2].."$#ffffff (Dastmozd)#00ff00 )#ffffff !",Find,0,0,0,true)
			else 
                outputChatBox(TuneSystemThem.outputChatBoxColor[1].."    "..getHandelingSpeckFa(RightSide[i][1]).."#ffffff ,#00ff00 (#ffffffHazine:#00ff00"..RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][RightSide[i][2]][1].."$#ffffff + #00ff00 "..RightSidePrices[getHandelingSpeckFa(RightSide[i][1])][RightSide[i][2]][2].."$#ffffff (Dastmozd)#00ff00 )#ffffff !",Find,0,0,0,true)
            end
        end
        outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]:#ffffff Baraye Takmil'e Tune Az Cmd "..TuneSystemThem.outputChatBoxColor[1].."(( /atune ))#ffffff Esteafade Konid , Baraye Rad Kardan Darkhast "..TuneSystemThem.outputChatBoxColor[1].."(( /rtune ))!",Find,0,0,0,true)
    end
    Find = nil
end
addEvent("TuneSystem:TuneVehicle",true)
addEventHandler("TuneSystem:TuneVehicle",root,addVehicleHandelingAndUpGrade)
sanitizeTuneTestSelection = function(vehicle, leftSide, rightSide)
    local supported = tunining_suport[getElementModel(vehicle)] or {}
    local allowedUpgrades = {}
    for _, upgradeID in ipairs(supported) do
        allowedUpgrades[tonumber(upgradeID)] = true
    end

    local cleanLeft = {}
    for _, entry in ipairs(type(leftSide) == "table" and leftSide or {}) do
        local upgradeID = type(entry) == "table" and tonumber(entry[1]) or nil
        if upgradeID and allowedUpgrades[upgradeID] and getVehicleUpgradeSlotName(upgradeID) then
            cleanLeft[#cleanLeft + 1] = {upgradeID}
        end
    end

    local allowedValues = {}
    for _, config in pairs(type(RightSideG.ComboBox) == "table" and RightSideG.ComboBox or {}) do
        local key = config[8]
        if type(key) == "string" and type(config[7]) == "table" then
            allowedValues[key] = {}
            for _, option in ipairs(config[7]) do
                if option[4] ~= nil then
                    allowedValues[key][tostring(option[4])] = option[4]
                end
            end
        end
    end
    for _, config in pairs(type(RightSideG.EditBox) == "table" and RightSideG.EditBox or {}) do
        local key, minimum, maximum = config[9], tonumber(config[10]), tonumber(config[11])
        if type(key) == "string" and minimum and maximum then
            allowedValues[key] = {numeric = true, min = minimum, max = maximum}
        end
    end

    local cleanRight = {}
    for _, entry in ipairs(type(rightSide) == "table" and rightSide or {}) do
        if type(entry) == "table" and type(entry[1]) == "string" then
            local rule = allowedValues[entry[1]]
            if type(rule) == "table" and rule.numeric then
                local value = tonumber(entry[2])
                if value and value > rule.min and value < rule.max then
                    cleanRight[#cleanRight + 1] = {entry[1], value}
                end
            elseif type(rule) == "table" then
                local value = rule[tostring(entry[2])]
                if value ~= nil then cleanRight[#cleanRight + 1] = {entry[1], value} end
            end
        end
    end
    return cleanLeft, cleanRight
end

function TestSystem(Player,Moshtari,pLeftSide,pRightSide)
    -- Remote events must only act on the player that actually sent them.
    if not client or Player ~= client then return end
    if not isElement(Player) or getElementType(Player)~="player" then return end
    if isPlayerInGrage(Player) ~= true then
        outputChatBox("Shoma Dar Garage Nistid !",Player,255,0,0,true)
        return
    end

    local customer = FindPlayer(Moshtari)
    if not isElement(customer) or not isPedInVehicle(Player) or not isPedInVehicle(customer) then
        outputChatBox("Mechanic and customer must both be in a vehicle.",Player,255,0,0,true)
        return
    end

    local testVehicle = getPedOccupiedVehicle(Player)
    if not isElement(testVehicle) or tostring(getVehicleOwner(testVehicle)) ~= getPlayerName(customer) then
        outputChatBox("Bayad Maleke In Mashin Savar Bashad !",Player,255,0,0,true)
        return
    end
    if getElementData(customer,"Tune:Tested") == true or getElementData(testVehicle,"Tune:Tested") == true then
        outputChatBox("In mashin ya moshtari dar hale test ast.",Player,255,0,0,true)
        return
    end
    if type(pLeftSide)~="table" or type(pRightSide)~="table" then
        outputChatBox("Test setup is invalid.",Player,255,0,0,true)
        return
    end
    if isPlayerinMechanicFaction(Player) ~= true then
        outputChatBox("Only mechanics can run a tune test.",Player,255,0,0,true)
        return
    end
    pLeftSide, pRightSide = sanitizeTuneTestSelection(testVehicle, pLeftSide, pRightSide)

    local vehicleID = getVehicleDataID(testVehicle)
    if not vehicleID then
        outputChatBox("Vehicle data is unavailable; test cancelled.",Player,255,0,0,true)
        return
    end
    if type(TestSystemTable.Testes[vehicleID])=="table" then
        outputChatBox("This vehicle already has an active test.",Player,255,0,0,true)
        return
    end

    if type(restoreTuneLivePreview)=="function" then restoreTuneLivePreview(vehicleID) end
    local originalUpgrades = getVehicleUpgrades(testVehicle)
    local originalHandling = getVehicleHandling(testVehicle)
    if type(originalUpgrades)~="table" or type(originalHandling)~="table" then return end

    -- Keep the test state local to this request. Global Vehicle/Find variables
    -- allowed a second mechanic test to overwrite the first test's timer context.
    TestSystemTable.Testes[vehicleID] = {
        originalUpgrades, originalHandling,
        {vehicle=testVehicle, mechanic=Player, customer=customer}
    }
    setElementData(Player,"Tune:Tested",getPlayerName(customer))
    setElementData(customer,"Tune:Tested",getPlayerName(Player))
    setElementData(testVehicle,"Tune:Tested",true)

    for _,upgrade in ipairs(pLeftSide) do
        local upgradeID = type(upgrade)=="table" and tonumber(upgrade[1]) or nil
        if upgradeID then addVehicleUpgrade(testVehicle,upgradeID) end
    end
    for _,handlingChange in ipairs(pRightSide) do
        if type(handlingChange)=="table" and type(handlingChange[1])=="string" then
            setVehicleHandling(testVehicle,handlingChange[1],handlingChange[2])
        end
    end

    outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Test Car Shoro Shod !",Player,0,0,0,true)
    outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Test Car Shoro Shod !",customer,0,0,0,true)

    TestSystemTable.Timers[customer] = setTimer(function()
        finishTuneTest(vehicleID, TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Test Car Be Etmam Resid !")
    end,TestTuningTimer,1)
end
addEvent("TuneSystem:Test",true)
addEventHandler("TuneSystem:Test",root,TestSystem)
-- Cancel the active test for the vehicle currently being tested.
addCommandHandler("testcancel", function(mechanic)
    if isPlayerInGrage(mechanic) ~= true then
        outputChatBox("Shoma Dar Garage Nistid !",mechanic,255,0,0,true)
        return
    end
    if isPlayerinMechanicFaction(mechanic) ~= true then
        outputChatBox("Shoma Mechanic Nistid !",mechanic,255,0,0,true)
        return
    end
    if not isPedInVehicle(mechanic) then
        outputChatBox("Shoma Savar Mashin Nistid !",mechanic,255,0,0,true)
        return
    end

    local vehicle = getPedOccupiedVehicle(mechanic)
    local vehicleID = getVehicleDataID(vehicle)
    local test = vehicleID and TestSystemTable.Testes[vehicleID]
    if not test or not test[3] or test[3].mechanic ~= mechanic then
        outputChatBox("Shoma Dar Hale Test Nistid !",mechanic,255,0,0,true)
        return
    end
    finishTuneTest(vehicleID, TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Test Car Cancel Shod !")
end)

addEventHandler("onResourceStop",resourceRoot,function()
    -- Never leave temporary handling/upgrades behind when Tune is restarted.
    local activeTests = {}
    for vehicleID in pairs(TestSystemTable.Testes) do
        activeTests[#activeTests + 1] = vehicleID
    end
    for _, vehicleID in ipairs(activeTests) do
        finishTuneTest(vehicleID, nil)
    end
end)

addEventHandler("onPlayerQuit",root,function(quitType)
    -- A test must restore the vehicle even if either participant disconnects.
    for vehicleID, test in pairs(TestSystemTable.Testes) do
        local participants = test[3]
        if type(participants)=="table" and (participants.mechanic==source or participants.customer==source) then
            finishTuneTest(vehicleID, nil)
        end
    end
    if getElementData(source,"Tune:TuneResusit") == false then return end
    MechanicRequsitForQuitPlayeer = FindPlayer(getElementData(source,"Tune:TuneResusit"))
    if MechanicRequsitForQuitPlayeer then 
        setElementData(MechanicRequsitForQuitPlayeer,"Tune:SendTuneRequsit",false)
        --outputChatBox(TuneSystemThem.outputChatBoxColor[1].."[Tune-System]#ffffff: Player "..TuneSystemThem.outputChatBoxColor[1]..""..getPlayerName(source).."#ffffff Az Server Raft !",MechanicRequsitForQuitPlayeer,0,0,0,true)
        MechanicRequsitForQuitPlayeer = nil
    end
    setElementData(source,"Tune:VehicleID",false)
    setElementData(source,"Tune:LeftSideTunes",false)
    setElementData(source,"Tune:RightSideTunes",false)
    setElementData(source,"Tune:TuneResusit",false)
    setElementData(source,"Tune:VehicleID",false)
end)

-- Live, non-persistent tuning preview. Every update starts from the captured
-- baseline so changing a selection never stacks handling multipliers/upgrades.
local liveTunePreviewSessions = {}
local livePreviewHandlingKeys = {}
for _, config in pairs(RightSideG.ComboBox or {}) do
    if type(config[8]) == "string" then livePreviewHandlingKeys[config[8]] = true end
end
for _, config in pairs(RightSideG.EditBox or {}) do
    if type(config[9]) == "string" then livePreviewHandlingKeys[config[9]] = true end
end
for _, config in ipairs(RightSideG.Engines or {}) do
    if type(config[4]) == "string" then livePreviewHandlingKeys[config[4]] = true end
    if type(config[5]) == "string" then livePreviewHandlingKeys[config[5]] = true end
end

local function restoreTunePreviewSession(id)
    id = tonumber(id)
    local session = id and liveTunePreviewSessions[id]
    if not session then return false end
    liveTunePreviewSessions[id] = nil
    local vehicle = session.vehicle
    if not isElement(vehicle) then return true end
    for key in pairs(livePreviewHandlingKeys) do
        local value = session.handling and session.handling[key]
        if value ~= nil then setVehicleHandling(vehicle, key, value) end
    end
    for _, upgrade in ipairs(getVehicleUpgrades(vehicle) or {}) do
        removeVehicleUpgrade(vehicle, upgrade)
    end
    for _, upgrade in ipairs(session.upgrades or {}) do
        addVehicleUpgrade(vehicle, upgrade)
    end
    if tonumber(session.engine) and tonumber(session.engine) > 0 then
        setElementData(vehicle, "Tune:Motor", tonumber(session.engine), false)
    end
    return true
end

function restoreTuneLivePreview(id)
    return restoreTunePreviewSession(id)
end

local function copyTunePreviewBaseline(vehicle, mechanic, customer)
    local id = tonumber(getVehicleDataID(vehicle))
    if not id then return false end
    local existing = liveTunePreviewSessions[id]
    if existing and existing.vehicle == vehicle and existing.mechanic == mechanic
        and existing.customer == customer then
        return existing
    end
    if existing then restoreTunePreviewSession(id) end
    local session = {
        vehicle = vehicle,
        mechanic = mechanic,
        customer = customer,
        handling = getVehicleHandling(vehicle) or {},
        upgrades = getVehicleUpgrades(vehicle) or {},
        engine = tonumber(getElementData(vehicle, "Tune:Motor")) or 0
    }
    liveTunePreviewSessions[id] = session
    return session
end

local function applyTunePreviewSelection(vehicle, session, left, right, engine)
    for key in pairs(livePreviewHandlingKeys) do
        local value = session.handling and session.handling[key]
        if value ~= nil then setVehicleHandling(vehicle, key, value) end
    end
    for _, upgrade in ipairs(getVehicleUpgrades(vehicle) or {}) do
        removeVehicleUpgrade(vehicle, upgrade)
    end
    for _, upgrade in ipairs(session.upgrades or {}) do
        addVehicleUpgrade(vehicle, upgrade)
    end

    for _, entry in ipairs(left or {}) do
        local upgradeID = tonumber(type(entry) == "table" and entry[1] or nil)
        if upgradeID then
            local slot = getVehicleUpgradeSlotName(upgradeID)
            if slot then
                for _, current in ipairs(getVehicleUpgrades(vehicle) or {}) do
                    if getVehicleUpgradeSlotName(current) == slot then
                        removeVehicleUpgrade(vehicle, current)
                    end
                end
            end
            addVehicleUpgrade(vehicle, upgradeID)
        end
    end
    for _, entry in ipairs(right or {}) do
        if type(entry) == "table" and type(entry[1]) == "string" then
            setVehicleHandling(vehicle, entry[1], entry[2])
        end
    end

    engine = tonumber(engine) or 0
    if engine > 0 and type(RightSideG.Engines[engine]) == "table" then
        local config = RightSideG.Engines[engine]
        local base = session.handling or {}
        local speed = tonumber(base[config[4]]) or tonumber(getVehicleHandling(vehicle)[config[4]]) or 0
        local acceleration = tonumber(base[config[5]]) or tonumber(getVehicleHandling(vehicle)[config[5]]) or 0
        setVehicleHandling(vehicle, config[4], speed + (tonumber(config[6]) or 0))
        setVehicleHandling(vehicle, config[5], acceleration + (tonumber(config[7]) or 0))
    end
end

addEvent("TuneSystem:Preview", true)
addEventHandler("TuneSystem:Preview", root, function(raw)
    local mechanic = client
    if not mechanic or source ~= mechanic or not isPlayerinMechanicFaction(mechanic)
        or isPlayerInGrage(mechanic) ~= true or not isPedInVehicle(mechanic) then return end
    local payload = type(raw) == "string" and fromJSON(raw) or nil
    if type(payload) ~= "table" then return end
    local vehicle = getPedOccupiedVehicle(mechanic)
    if not isElement(vehicle) or isFactionOrGangTuneVehicle(vehicle)
        or isVehicleTypeMotor(getElementModel(vehicle)) then return end
    local id = tonumber(getVehicleDataID(vehicle))
    if not id or tonumber(payload.vehicleID) ~= id then return end

    local customer = getVehicleController(vehicle)
    if not isElement(customer) or getPedOccupiedVehicleSeat(customer) ~= 0 then return end
    if getVehicleOwner(vehicle) ~= getPlayerName(customer) then return end
    if mechanic ~= customer and getPedOccupiedVehicleSeat(mechanic) == 0 then return end

    local rawLeft, rawRight = {}, {}
    for _, idValue in ipairs(type(payload.left) == "table" and payload.left or {}) do
        local upgradeID = tonumber(idValue)
        if upgradeID then rawLeft[#rawLeft + 1] = {upgradeID} end
    end
    for _, entry in ipairs(type(payload.right) == "table" and payload.right or {}) do
        if type(entry) == "table" then
            rawRight[#rawRight + 1] = {tostring(entry.key or ""), entry.value}
        end
    end
    local left, right = sanitizeTuneTestSelection(vehicle, rawLeft, rawRight)
    local engine = tonumber(payload.engine) or 0
    if engine < 0 or engine > #RightSideG.Engines or engine % 1 ~= 0 then engine = 0 end

    local session = copyTunePreviewBaseline(vehicle, mechanic, customer)
    if not session then return end
    applyTunePreviewSelection(vehicle, session, left, right, engine)
end)

addEvent("TuneSystem:PreviewCancel", true)
addEventHandler("TuneSystem:PreviewCancel", root, function(vehicleID)
    local mechanic = client
    if not mechanic or source ~= mechanic then return end
    local id = tonumber(vehicleID)
    local session = id and liveTunePreviewSessions[id]
    if session and session.mechanic == mechanic then restoreTunePreviewSession(id) end
end)

addEventHandler("onPlayerQuit", root, function()
    for id, session in pairs(liveTunePreviewSessions) do
        if session.mechanic == source or session.customer == source then
            restoreTunePreviewSession(id)
        end
    end
end)

addEventHandler("onResourceStop", resourceRoot, function()
    local ids = {}
    for id in pairs(liveTunePreviewSessions) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do restoreTunePreviewSession(id) end
end)
