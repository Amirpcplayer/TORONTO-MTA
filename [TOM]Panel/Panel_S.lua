local accSys = exports["[TOM]Accounts"]

addEvent("[Stats]buyLevel",true)
addEventHandler("[Stats]buyLevel",root,function()
    local player=client
    if not isElement(player) or getElementType(player)~="player" or getElementData(player,"loggedIn")~=true then return end

    -- Match the respect requirement displayed in the F1 Player Stats panel.
    local level=tonumber(accSys:GetPlayerData(player,"pLevel")) or 0
    local respect=tonumber(accSys:GetPlayerData(player,"pRespect")) or 0
    local nextLevel=level+1
    local requiredRespect=nextLevel>=20 and nextLevel*3 or nextLevel*2
    local missingRespect=math.max(0,requiredRespect-respect)

    if missingRespect>0 then
        exports["[TOM]Notification"]:addNotification(player,
            "Baraye Level Up Be "..missingRespect.." Respect Digar Niyaz Darid!",
            "error")
    end

    -- Keep the original command responsible for the actual level-up flow and chat feedback.
    executeCommandHandler("buylevel",player)
end)

function convertNumber( number )  
	local formatted = number  
	while true do      
		formatted, k = string.gsub( formatted, "^(-?%d+)(%d%d%d)", '%1,%2' )    
		if ( k==0 ) then      
			break   
		end  
	end  
	return formatted
end

StatsData = {}
addEvent("requestDataFromServer",true)
addEventHandler("requestDataFromServer",root,function()
    local player=client
    if not isElement(player) or getElementType(player)~="player" then
        outputDebugString("[TOM]Panel SERVER: invalid stats requester.",2)
        return
    end
    if source~=player then
        outputDebugString("[TOM]Panel SERVER: rejected stats request with mismatched source from "..getPlayerName(player),2)
        return
    end
    if getElementData(player,"loggedIn")~=true then
        outputDebugString("[TOM]Panel SERVER: stats request before login for "..getPlayerName(player),2)
        return
    end

    -- Fallback to one complete account-row read if the live Accounts cache is
    -- temporarily unavailable. The ID is assigned by Accounts at successful login.
    local fallbackAccount, fallbackAccountLoaded = nil, false
    local function readAccount(key)
        local ok,value=pcall(function()
            return accSys:GetPlayerData(player,key)
        end)
        if ok and value~=false and value~=nil then
            return value
        end

        if not fallbackAccountLoaded then
            fallbackAccountLoaded = true
            local accountID = tonumber(getElementData(player,"ID"))
            local connection
            pcall(function() connection = accSys:getMySQLC() end)
            if accountID and connection then
                local query = dbQuery(connection,
                    "SELECT * FROM `accounts` WHERE `pID` = ? LIMIT 1", accountID)
                if query then
                    local rows = dbPoll(query,500)
                    dbFree(query)
                    if rows and rows[1] then fallbackAccount = rows[1] end
                end
            end
        end

        if fallbackAccount and fallbackAccount[key]~=nil then
            return fallbackAccount[key]
        end
        if not ok then
            outputDebugString("[TOM]Panel SERVER: GetPlayerData error for "..key..": "..tostring(value),1)
        else
            outputDebugString("[TOM]Panel SERVER: account field unavailable: "..key.." for "..getPlayerName(player),2)
        end
        return nil
    end
    local function number(key,default)
        local value=tonumber(readAccount(key))
        if value==nil then return default or 0 end
        return value
    end
    local function commas(value)
        local formatted=tostring(value or 0)
        while true do
            local changed,count=string.gsub(formatted,"^(-?%d+)(%d%d%d)","%1,%2")
            formatted=changed
            if count==0 then break end
        end
        return formatted
    end

    -- Reuse the exact same account/skin source as the ID resource.
    -- The shared export is authoritative for name, account ID, level, faction,
    -- registration date, gender and the live GTA skin model.
    local idCardData
    local idOK, idResult = pcall(function()
        return exports["ID"]:getPlayerCardData(player)
    end)
    if idOK and type(idResult) == "table" then
        idCardData = idResult
    else
        outputDebugString("[TOM]Panel SERVER: ID shared profile lookup failed for "
            ..getPlayerName(player)..": "..tostring(idResult),1)
        idCardData = {
            name=getPlayerName(player),
            id=tostring(readAccount("pID") or getElementData(player,"ID") or "-"),
            level=tostring(number("pLevel",0)),
            faction="Civilian",
            registered="-",
            gender="Namaloom",
            skin=tonumber(getElementModel(player)) or 0
        }
    end

    local factionNames={[1]="PD",[2]="FBI",[3]="NG",[4]="Medic",[5]="Civilian",[6]="Training",[7]="Khabar Negari",[9]="Mechanic"}
    local factionID=number("pFaction",0)
    local mafiaID=number("pMafia",0)
    local memberships={}
    if factionNames[factionID] then memberships[#memberships+1]=factionNames[factionID] end
    if mafiaID>0 then
        local connection=accSys:getMySQLC()
        local query=connection and dbQuery(connection,"SELECT mName FROM mafia WHERE mID=? LIMIT 1",mafiaID)
        local rows=query and dbPoll(query,500) or {}
        if rows[1] and rows[1].mName then memberships[#memberships+1]=tostring(rows[1].mName) end
    end

    local level=tonumber(idCardData.level) or number("pLevel",0)
    local nextLevel=level+1
    local needed=nextLevel>=20 and nextLevel*3 or nextLevel*2
    local spawnNames={[0]="Civilian",[1]="Fac/Fam",[2]="House"}
    local epic=number("pEpic",0)
    local activeSkin=tonumber(idCardData.skin) or tonumber(getElementModel(player)) or 0

    local money="$"..commas(number("pMoney",0))
    local bank="$"..commas(number("pBank",0))
    local gold=commas(number("pGold",0))
    local factionText=#memberships>0 and table.concat(memberships," / ") or tostring(idCardData.faction or "Civilian")
    local spawnText=spawnNames[number("pSpawn",0)] or "Civilian"
    local respect=number("pRespect",0).."/"..needed
    local phone=tostring(readAccount("pNumber") or "-")
    local carSlots=tostring(number("pCarSlot",0))
    local warns=tostring(number("pWarns",0)).."/3"
    local fp=tostring(math.max(0,number("pFactionPunish",0)))
    local memberText=epic>0 and (epic.." Days") or "No"
    -- The F1 field is labelled REFERRAL and must show the permanent database account ID,
    -- never the temporary session ID exposed as id by the ID resource.
    local accountID=tostring(idCardData.reff or readAccount("pID") or getElementData(player,"ID") or "-")

    -- Named payload: avoids positional argument / JSON array ambiguity between Lua and CEF.
    local payload={
        name=tostring(idCardData.name or getPlayerName(player)),
        id=accountID,
        skin=tonumber(idCardData.skin) or tonumber(activeSkin) or 0,
        registered=tostring(idCardData.registered or "-"),
        gender=tostring(idCardData.gender or "Namaloom"),
        money=money,
        bank=bank,
        gold=gold,
        level=tostring(idCardData.level or level),
        faction=factionText,
        fp=fp,
        membership=memberText,
        spawn=spawnText,
        respect=respect,
        phone=phone,
        cars=carSlots,
        warns=warns
    }

    outputDebugString("[TOM]Panel SERVER: F1 payload from ID shared source for "..getPlayerName(player)
        .." | accountID="..accountID
        .." | skin="..tostring(payload.skin)
        .." | registered="..tostring(payload.registered)
        .." | gender="..tostring(payload.gender)
        .." | fields=17",3)
    triggerClientEvent(player,"SendDataToClientForStats",player,payload)
    outputDebugString("[TOM]Panel SERVER: sent named F1 payload to "..getPlayerName(player),3)
end)

addEvent("CarSlot",true)
addEventHandler("CarSlot",getRootElement(),function()
    local thePlayer=client
    if not isElement(thePlayer) then return end
	if accSys:GetPlayerData(thePlayer,"pGold") >= 1600 then
		accSys:SetPlayerData(thePlayer,"pGold",tonumber(accSys:GetPlayerData(thePlayer,"pGold"))-1600)
		exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Movafaghiat 1 Slot Car Kharidari Kardid","success")
		accSys:SetPlayerData(thePlayer,"pCarSlot",tonumber(accSys:GetPlayerData(thePlayer,"pCarSlot"))+1)
	else
		exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Gold Kafi Nadarid!","error")
	end
end)

--Change Name 
local houseSys = exports["[TOM]House"]
local dbpTime = 500
function IsNameAvailabe( NewName )
	local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM accounts;" )
	local result, numrows = dbPoll(query, dbpTime)
	if (result and numrows > 0) then
		for index, row in pairs(result) do
			local NowName = row['pName']
			if string.lower(NowName) == string.lower(NewName) then
				dbFree(query)
				return false
			end
		end
		dbFree(query)
	end
	return true
end	
function UpdateMyNameForHouses( MyNowName , NewName )	
	local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM houses;" )
	local result, numrows = dbPoll(query, dbpTime)
	if (result and numrows > 0) then
           for index, row in pairs(result) do
			local owner = row['OWNER']
			local rent1 = row['RENT1']
			local rent2 = row['RENT2']
			local rent3 = row['RENT3']
			local rent4 = row['RENT4']
			local rent5 = row['RENT5']
			local rent6 = row['RENT6']
			local rent7 = row['RENT7']
			local rent8 = row['RENT8']
			local rent9 = row['RENT9']
			local rent10 = row['RENT10']
			local rent11 = row['RENT11']
			local rent12 = row['RENT12']
			local rent13 = row['RENT13']
			local rent14 = row['RENT14']
			local rent15 = row['RENT15']
			local rent16 = row['RENT16']
			local rent17 = row['RENT17']
			local rent18 = row['RENT18']
			local rent19 = row['RENT19']
			local rent20 = row['RENT20']
			local id = row['ID']
			if owner == MyNowName then
				houseSys:setHouseData(id, "OWNER", NewName)
			elseif rent1 == MyNowName then
				houseSys:setHouseData(id, "RENT1", NewName)
			elseif rent2 == MyNowName then
				houseSys:setHouseData(id, "RENT2", NewName)
			elseif rent3 == MyNowName then
				houseSys:setHouseData(id, "RENT3", NewName)
			elseif rent4 == MyNowName then
				houseSys:setHouseData(id, "RENT4", NewName)
			elseif rent5 == MyNowName then
				houseSys:setHouseData(id, "RENT5", NewName)
			elseif rent6 == MyNowName then
				houseSys:setHouseData(id, "RENT6", NewName)
			elseif rent7 == MyNowName then
				houseSys:setHouseData(id, "RENT7", NewName)
			elseif rent8 == MyNowName then
				houseSys:setHouseData(id, "RENT8", NewName)
			elseif rent9 == MyNowName then
				houseSys:setHouseData(id, "RENT9", NewName)
			elseif rent10 == MyNowName then
				houseSys:setHouseData(id, "RENT10", NewName)
			elseif rent11 == MyNowName then
				houseSys:setHouseData(id, "RENT11", NewName)
			elseif rent12 == MyNowName then
				houseSys:setHouseData(id, "RENT12", NewName)
			elseif rent13 == MyNowName then
				houseSys:setHouseData(id, "RENT13", NewName)
			elseif rent14 == MyNowName then
				houseSys:setHouseData(id, "RENT14", NewName)
			elseif rent15 == MyNowName then
				houseSys:setHouseData(id, "RENT15", NewName)
			elseif rent16 == MyNowName then
				houseSys:setHouseData(id, "RENT16", NewName)
			elseif rent17 == MyNowName then
				houseSys:setHouseData(id, "RENT17", NewName)
			elseif rent18 == MyNowName then
				houseSys:setHouseData(id, "RENT18", NewName)
			elseif rent19 == MyNowName then
				houseSys:setHouseData(id, "RENT19", NewName)
			elseif rent20 == MyNowName then
				houseSys:setHouseData(id, "RENT20", NewName)
			end
		end
		dbFree(query)
	end
end
vehSys = exports["[TOM]DS"]


function UpdateMyNameForDsCars( MyNowName , NewName )	
	local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM vehicles;" )
	local result, numrows = dbPoll(query, dbpTime)
	if (result and numrows > 0) then
		for index, row in pairs(result) do
			local vOwner = row['vOwner']
			local vID = row['vID']
			if MyNowName == vOwner then 
				local ChangeVehOwnerQuery = dbQuery(accSys:getMySQLC(), "UPDATE `vehicles` SET `vOwner` = '"..NewName.."' WHERE `vID` = '"..vID.."'")
				dbFree(ChangeVehOwnerQuery)
			end
		end
		dbFree(query)
	end
	for _, vehs in ipairs(getElementsByType("vehicle")) do
		if vehs then
			if vehSys:getVehicleData(vehs,"vOwner") and vehSys:getVehicleData(vehs,"vOwner") == MyNowName then
				vehSys:setVehicleData(vehs,"vOwner",NewName)
			end
		end
	end
end

addEvent("RequestCheckName",true)
addEventHandler("RequestCheckName", root,
function ( NewName )
	if type(NewName) ~= "string" or #NewName < 3 or #NewName > 22 or not NewName:match("^[%w#@%.%-%_]+$") then
        exports["[TOM]Notification"]:addNotification(client, "* Name is invalid! *", "error")
        return
    end
	if NewName then
		if IsNameAvailabe( NewName ) then
			exports["[TOM]Notification"]:addNotification(client, "*"..NewName.."* Motabar Ast!" , 'success')
		else
			exports["[TOM]Notification"]:addNotification(client, "*"..NewName.."* Dar Dastress Nist!" , 'error')
		end
	end
end)

addEvent("RequestChangeName",true)
addEventHandler("RequestChangeName", root,
function ( NewName )
	if type(NewName) ~= "string" or #NewName < 3 or #NewName > 22 or not NewName:match("^[%w#@%.%-%_]+$") then
        exports["[TOM]Notification"]:addNotification(client, "* Name is invalid! *", "error")
        return
    end
	pGold = exports["[TOM]Gold-System"]:getPlayerGold(client)
	if pGold < 500 then
		exports["[TOM]Notification"]:addNotification(client, "Shoma Baraye inkar Be "..(500-tonumber(pGold)).." Gold Digar Niyaz Darid! " , 'error')
		return
	end
	if NewName then
		if IsNameAvailabe( NewName ) then
			exports["[TOM]Gold-System"]:takePlayerGold( client , 500 )
			local MyNowName = getPlayerName(client)
			UpdateMyNameForHouses( MyNowName , NewName )
			UpdateMyNameForDsCars( MyNowName , NewName )
			accSys:SetPlayerData(client, "pName", NewName)
			setPlayerName(client,NewName)
			setPlayerNametagText(client,""..getPlayerName(client).."("..getElementData(client,"ID")..")")
			exports["[TOM]Notification"]:addNotification(client, "Shoma Ba Movafaghiat Name Khod Ra Be *"..NewName.."* Taghiir Dadid!" , 'success')
            triggerClientEvent(client,"CloseNameDialog",client)
		else
			exports["[TOM]Notification"]:addNotification(client, "*"..NewName.."* Dar Dastress Nist!" , 'error')
		end
	end
end)

addEvent("VIP7",true)
addEventHandler("VIP7",root,function()
    local thePlayer=client
    if not isElement(thePlayer) or getElementData(thePlayer,"loggedIn")~=true then return end
    local currentDays=tonumber(accSys:GetPlayerData(thePlayer,"pEpic")) or 0
    if currentDays>0 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"VIP Shoma Hanooz Faal Ast! Ta Payan Moddat Nemitoonid Dobare Kharid Konid.","error")
        return
    end
    local gold=tonumber(accSys:GetPlayerData(thePlayer,"pGold")) or 0
    if gold<500 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Gold Kafi Nadarid!","error")
        return
    end
    accSys:SetPlayerData(thePlayer,"pGold",gold-500)
    accSys:SetPlayerData(thePlayer,"pEpic",7)
    exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Movafaghiat 7 Rooz VIP Kharidari Kardid","success")
end)

addEvent("VIP30",true)
addEventHandler("VIP30",root,function()
    local thePlayer=client
    if not isElement(thePlayer) or getElementData(thePlayer,"loggedIn")~=true then return end
    local currentDays=tonumber(accSys:GetPlayerData(thePlayer,"pEpic")) or 0
    if currentDays>0 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"VIP Shoma Hanooz Faal Ast! Ta Payan Moddat Nemitoonid Dobare Kharid Konid.","error")
        return
    end
    local gold=tonumber(accSys:GetPlayerData(thePlayer,"pGold")) or 0
    if gold<1200 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Gold Kafi Nadarid!","error")
        return
    end
    accSys:SetPlayerData(thePlayer,"pGold",gold-1200)
    accSys:SetPlayerData(thePlayer,"pEpic",30)
    exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Movafaghiat 30 Rooz VIP Kharidari Kardid","success")
end)

addEvent("ColorName",true)
addEventHandler("ColorName",getRootElement(),function()
    local thePlayer=client
    if not isElement(thePlayer) then return end
	pGold = exports["[TOM]Gold-System"]:getPlayerGold(client)
	if pGold < 500 then
				exports["[TOM]Notification"]:addNotification(client, "Shoma Baraye inkar Be "..(500-tonumber(pGold)).." Gold Digar Niyaz Darid! " , 'error')
				return false
			end
			--exports["[TOM]Gold-System"]:takePlayerGold(client,500)
		   exports["[TOM]Notification"]:addNotification(client, "Rang Mored Nazar Kod Ra Entekhab Konid!" , 'success')
			-- Test Color Name: register the command once, outside the ColorName event.
function TestColorName(root)
    if not isElement(root) or getElementType(root) ~= "player" then return end
    local coloresh = getElementData(root, "colornamep")
    if coloresh and coloresh ~= false then
        outputChatBox(tostring(coloresh)..getPlayerName(root)..": #ffffffColor Name Test <3", root, 255, 255, 255, true)
    end
end
addCommandHandler("testcolorname", TestColorName)

-- Set Color Name
function setNahayColorName(root,hex)
	if getElementData(root,"colornamep") ~= false then
	if pGold < 500 then
	return false
	end
	local coloresh = getElementData(root,"colornamep")
	exports["[TOM]Gold-System"]:takePlayerGold(root,500)
	accSys:SetPlayerData(root, "pColor", coloresh)
	accSys:SetPlayerData(root, "pColorDays", 720)
	setElementData(root,"colornamep", false)
	outputChatBox("#ffffffRange Mored Nazar Shoma Set Shod!", root, 255, 255, 255, true)
	else
	setElementData(root,"colornamep", false)
	end
end
addCommandHandler("setcolorname", setNahayColorName)
end)
function setColorName(root,hex)
	root=client
	if not isElement(root) then return end
	setElementData(root,"colornamep",hex)
	exports["[TOM]Notification"]:addNotification(root, "Baraye Test Va Kharid Nahai Be Chat Deghat Konid." , 'info')
	outputChatBox("#ffff00[Tavajoh]: #e9ffa2Range Esme Shoma Entekhab Shod Baraye Sabte Nahai Va Kharid Az Dastor #83f23f/setcolorname #e9ffa2Va Baraye Teste Rang Az Dastor #ebe63a/testcolorname #e9ffa2Estefade Konid.", root, 255, 255, 255, true)
end
addEvent("setColorName",true)
addEventHandler("setColorName", root, function(hex) setColorName(client,hex) end)

addEvent("ClearFP",true)
addEventHandler("ClearFP",root,function()
    local thePlayer=client
    if not isElement(thePlayer) or getElementData(thePlayer,"loggedIn")~=true then return end
    local currentFP=math.max(0,tonumber(accSys:GetPlayerData(thePlayer,"pFactionPunish")) or 0)
    local clearAmount=math.min(currentFP,30)
    if clearAmount<=0 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Hich FP Baraye Pak Kardan Nadarid!","info")
        return
    end
    local gold=tonumber(accSys:GetPlayerData(thePlayer,"pGold")) or 0
    if gold<400 then
        exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Gold Kafi Nadarid!","error")
        return
    end
    accSys:SetPlayerData(thePlayer,"pGold",gold-400)
    accSys:SetPlayerData(thePlayer,"pFactionPunish",currentFP-clearAmount)
    exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Movafaghiat "..clearAmount.." FP Khod Ra Pak Kardid!","success")
end)

addEvent("Money",true)
addEventHandler("Money",getRootElement(),function(thePlayer)
	if accSys:GetPlayerData(thePlayer,"pGold") >= 1700 then
		accSys:SetPlayerData(thePlayer,"pGold",tonumber(accSys:GetPlayerData(thePlayer,"pGold"))-1700)
		exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Movafaghiat 1,000,000 Kharidari Kardid","success")
		givePlayerMoney(thePlayer,1000000)
	else
		exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Gold Kafi Nadarid!","error")
	end
end)

addEvent("House",true)
addEventHandler("House",getRootElement(),function()
    local thePlayer=client
    if not isElement(thePlayer) then return end
	accSys:SetPlayerData(thePlayer,"pSpawn",2)
	exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Spawn Khod Ra Be House Kardid","success")
end)
addEvent("Civilian",true)
addEventHandler("Civilian",getRootElement(),function()
    local thePlayer=client
    if not isElement(thePlayer) then return end
	accSys:SetPlayerData(thePlayer,"pSpawn",0)
	exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Spawn Khod Ra Be Civilian Kardid","success")
end)
addEvent("Faction",true)
addEventHandler("Faction",getRootElement(),function()
    local thePlayer=client
    if not isElement(thePlayer) then return end
	accSys:SetPlayerData(thePlayer,"pSpawn",1)
	exports["[TOM]Notification"]:addNotification(thePlayer,"Shoma Ba Spawn Khod Ra Be Faction Kardid","success")
end)

local Makets = {}
local KharidMaket = {}

addCommandHandler("maket",function(thePlayer)
	local Maketesh = tonumber(accSys:GetPlayerData(thePlayer,"pMaket"))
	if Maketesh >= 1 then
		if Makets[thePlayer] ~= nil then
			destroyElement(Makets[thePlayer])
			Makets[thePlayer] = nil
		else
			if Maketesh == 1 then -- Katana
				Makets[thePlayer] = createObject(339,0,0,5)
				setElementDoubleSided(Makets[thePlayer],true)
				exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.1,0.3,-0.2,0,50,270)
			elseif Maketesh == 2 then -- Sniper
				Makets[thePlayer] = createObject(358,0,0,5)
				setElementDoubleSided(Makets[thePlayer],true)
				exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.02,-0.425,0,0,210,250)
			elseif Maketesh == 3 then -- Minigun
				Makets[thePlayer] = createObject(362,0,0,5)
				setElementDoubleSided(Makets[thePlayer],true)
				exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.5,-0.45,-0.2,55,315,180)
			elseif Maketesh == 4 then -- Money
				Makets[thePlayer] = createObject(1550,0,0,5)
				setElementDoubleSided(Makets[thePlayer],true)
				exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.15,-0.25,0,-100,0,0)
			end
		end
	else
		outputChatBox("#ff0000(Error): Shoma Maket Nadarid!",thePlayer,255,255,255,true)
	end
end)

addEvent("Katana",true)
addEventHandler("Katana",getRootElement(),function(thePlayer)
	if getPlayerMoney(thePlayer) >= 10000000 then
		destroyElement(Makets[thePlayer])
		Makets[thePlayer] = createObject(339,0,0,5)
		setElementDoubleSided(Makets[thePlayer],true)
		exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.1,0.3,-0.2,0,50,270)
		KharidMaket[thePlayer] = 1
		takePlayerMoney(thePlayer,10000000)
		outputChatBox("#00ff00(Macket): #ffffffShoma Maket #00ff00[Katana] #ffffffKharidid",thePlayer,255,255,255,true)
	else
		outputChatBox("#ff0000(Error): Shoma 10,000,000 Pool Nadarid!",thePlayer,255,255,255,true)
	end
end)

addEvent("Sniper",true)
addEventHandler("Sniper",getRootElement(),function(thePlayer)
	if getPlayerMoney(thePlayer) >= 20000000 then
		destroyElement(Makets[thePlayer])
		Makets[thePlayer] = createObject(358,0,0,5)
		setElementDoubleSided(Makets[thePlayer],true)
		exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.02,-0.425,0,0,210,250)
		KharidMaket[thePlayer] = 2
		takePlayerMoney(thePlayer,20000000)
		outputChatBox("#00ff00(Macket): #ffffffShoma Maket #00ff00[Sniper] #ffffffKharidid",thePlayer,255,255,255,true)
	else
		outputChatBox("#ff0000(Error): Shoma 20,000,000 Pool Nadarid!",thePlayer,255,255,255,true)
	end
end)

addEvent("Minigun",true)
addEventHandler("Minigun",getRootElement(),function(thePlayer)
	if getPlayerMoney(thePlayer) >= 50000000 then
		destroyElement(Makets[thePlayer])
		Makets[thePlayer] = createObject(362,0,0,5)
		setElementDoubleSided(Makets[thePlayer],true)
		exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.5,-0.45,-0.2,55,315,180)
		KharidMaket[thePlayer] = 3
		takePlayerMoney(thePlayer,50000000)
		outputChatBox("#00ff00(Macket): #ffffffShoma Maket #00ff00[Minigun] #ffffffKharidid",thePlayer,255,255,255,true)
	else
		outputChatBox("#ff0000(Error): Shoma 50,000,000 Pool Nadarid!",thePlayer,255,255,255,true)
	end
end)

addEvent("MoneyMaket",true)
addEventHandler("MoneyMaket",getRootElement(),function(thePlayer)
	if getPlayerMoney(thePlayer) >= 90000000 then
		if Makets[thePlayer] ~= nil then
			destroyElement(Makets[thePlayer])
		end
		Makets[thePlayer] = createObject(1550,0,0,5)
		setElementDoubleSided(Makets[thePlayer],true)
		exports["[TOM]Attach"]:attachElementToBone(Makets[thePlayer],thePlayer,5,0.15,-0.25,0,-100,0,0)
		KharidMaket[thePlayer] = 4
		takePlayerMoney(thePlayer,90000000)
		outputChatBox("#00ff00(Macket): #ffffffShoma Maket #00ff00[Money] #ffffffKharidid",thePlayer,255,255,255,true)
	else
		outputChatBox("#ff0000(Error): Shoma 90,000,000 Pool Nadarid!",thePlayer,255,255,255,true)
	end
end)

addEventHandler("onPlayerQuit",getRootElement(),function()
	if Makets[source] ~= nil then
		destroyElement(Makets[source])
	end
	if KharidMaket[source] ~= nil then
		accSys:SetPlayerData(source,"pMaket",KharidMaket[source])
	end
end)

addEventHandler("onPlayerLoggedIn",getRootElement(),function()
	setPlayerBlurLevel(source,0)
end)
addEventHandler("onResourceStart",getRootElement(),function()
	for i,allpl in ipairs(getElementsByType("player")) do
		setPlayerBlurLevel(allpl,0)
	end
end)

-- Speaker subscription purchases: expiration is persisted as a Unix timestamp.
local function buySpeakerSubscription(player, days, price)
    if not isElement(player) or getElementType(player) ~= "player" then return end
    if getElementData(player, "loggedIn") ~= true then return end

    local expiryValue = accSys:GetPlayerData(player, "pSpeakerExpire")
    local legacyValue = accSys:GetPlayerData(player, "pSpeaker")
    local goldValue = accSys:GetPlayerData(player, "pGold")
    if expiryValue == false or legacyValue == false or goldValue == false then
        exports["[TOM]Notification"]:addNotification(player, "Tanzimate database-ye Speaker kamel nist. Lotfan be Admin khabar bedid.","error")
        outputDebugString("[TOM]Panel] pSpeakerExpire/pSpeaker/pGold column is missing from accounts table.", 1)
        return
    end

    local now = os.time()
    if (tonumber(expiryValue) or 0) > now then
        exports["[TOM]Notification"]:addNotification(player, "Shoma Hanooz Speaker Faal Darid!","error")
        return
    end

    local gold = tonumber(goldValue) or 0
    if gold < price then
        exports["[TOM]Notification"]:addNotification(player, "Shoma Baraye Kharid Speaker Be "..tostring(price).." Gold Niyaz Darid!","error")
        return
    end

    local newExpiry = now + (days * 24 * 60 * 60)
    if not accSys:SetPlayerData(player, "pSpeakerExpire", newExpiry) then
        exports["[TOM]Notification"]:addNotification(player, "Kharid Speaker anjam nashod. Database ra barrasi konid!","error")
        return
    end
    if not accSys:SetPlayerData(player, "pSpeaker", days) then
        accSys:SetPlayerData(player, "pSpeakerExpire", 0)
        exports["[TOM]Notification"]:addNotification(player, "Kharid Speaker anjam nashod. Database ra barrasi konid!","error")
        return
    end
    if not accSys:SetPlayerData(player, "pGold", gold - price) then
        accSys:SetPlayerData(player, "pSpeakerExpire", 0)
        accSys:SetPlayerData(player, "pSpeaker", 0)
        exports["[TOM]Notification"]:addNotification(player, "Kharid Speaker anjam nashod. Database ra barrasi konid!","error")
        return
    end

    exports["[TOM]Notification"]:addNotification(player, "Shoma ba movafaghiat Speaker ro baraye "..days.." rooz kharidari kardid!","success")
end

addEvent("SpeakerMonth", true)
addEventHandler("SpeakerMonth", root, function()
    buySpeakerSubscription(client, 30, 5000)
end)

addEvent("SpeakerYear", true)
addEventHandler("SpeakerYear", root, function()
    buySpeakerSubscription(client, 365, 35000)
end)
