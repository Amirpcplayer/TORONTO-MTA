local accSys = exports["[4L]Accounts"]
local coreSys = exports["[4L]Core"]

function SendMedic(Str)
	for _,allMafia in ipairs(getElementsByType("player")) do
		if getElementData(allMafia,"loggedIn") == true then
			if tonumber(accSys:GetPlayerData(allMafia, "pFaction")) == 4 then
				outputChatBox(tostring(Str),allMafia,255,255,255,true)
			end
		end
	end
end

local Faction = {
	[1]={80,125,222}, [2]={47,100,225}, [3]={25,83,230},
	[4]={255,119,0}, [5]={255,255,255}, [6]={47,161,214},
	[7]={205,92,92}, [9]={100,156,158}
}

local knockTimers = {}

local function isStaffPlayer(player)
	local adminRank = tonumber(accSys:GetPlayerData(player,"pAdmin")) or 0
	local helperRank = tonumber(accSys:GetPlayerData(player,"pHelper")) or 0
	return adminRank >= 1 or helperRank >= 1
end

local function isFactionPlayerOnDuty(player)
	local factionID = tonumber(accSys:GetPlayerData(player,"pFaction")) or 0
	if factionID < 1 then return false end
	local factionResource = getResourceFromName("[4L]Faction")
	if not factionResource or getResourceState(factionResource) ~= "running" then return false end
	local ok, result = pcall(function()
		return exports["[4L]Faction"]:getPlayerDutyStatus(player)
	end)
	return ok and result == true
end

local function isMafiaEventActive()
	-- Shared flags are set by the Mafia truck and AirDrop resources.
	-- The ship event can use Mafia:ShipActive through the same shared flag.
	return getElementData(root,"Mafia:TruckActive") == true
		or getElementData(root,"Mafia:AirDropActive") == true
		or getElementData(root,"Mafia:CaptureActive") == true
		or getElementData(root,"Mafia:ShipActive") == true
		or getElementData(root,"Mafia:MaterialAirDropActive") == true
		or getElementData(root,"Mafia:PublicEventActive") == true
		or getElementData(root,"Mafia:EventActive") == true
end

local function clearKnockTimer(player)
	if isTimer(knockTimers[player]) then killTimer(knockTimers[player]) end
	knockTimers[player] = nil
end

local function getPlayerSpawnSkin(player)
	local factionID = tonumber(accSys:GetPlayerData(player,"pFaction")) or 0
	local skinKey = factionID >= 1 and "pFactionSkin" or "pSkin"
	local skin = tonumber(accSys:GetPlayerData(player,skinKey)) or 0
	if skin <= 0 then skin = tonumber(accSys:GetPlayerData(player,"pSkin")) or 0 end
	if skin <= 0 then skin = getElementModel(player) end
	return skin
end

local function setNormalNametag(player)
	local factionID = tonumber(accSys:GetPlayerData(player,"pFaction")) or 0
	setPlayerNametagText(player,getPlayerName(player).."("..tostring(getElementData(player,"ID") or "?")..")")
	local color = Faction[factionID]
	if not color then color = {255,255,255} end
	setPlayerNametagColor(player,color[1],color[2],color[3])
end

local function respawnWithoutKnock(player)
	if not isElement(player) then return end
	clearKnockTimer(player)
	setTimer(function(p)
		if not isElement(p) or getElementData(p,"loggedIn") ~= true then return end
		setElementFrozen(p,false)
		setElementData(p,"inDie",false)
		setElementData(p,"PedGM",false)
		accSys:SetPlayerData(p,"pNock",0)
		coreSys:SpawnThatPlayer(p)
		setTimer(function(target)
			if not isElement(target) then return end
			setElementHealth(target,100)
			setElementAlpha(target,255)
			setElementFrozen(target,false)
			setElementData(target,"inDie",false)
			setElementData(target,"PedGM",false)
			accSys:SetPlayerData(target,"pNock",0)
			toggleAllControls(target,true)
			setPedAnimation(target,false)
			setCameraTarget(target,target)
			setNormalNametag(target)
			triggerClientEvent(target,"ReviveShodCancelKon",target,target,target)
		end,150,1,p)
	end,50,1,player)
end

local function startKnock(player,duration)
	if not isElement(player) then return end
	clearKnockTimer(player)
	local x,y,z = getElementPosition(player)
	local _,_,rotation = getElementRotation(player)
	local factionID = tonumber(accSys:GetPlayerData(player,"pFaction")) or 0
	local skin = getPlayerSpawnSkin(player)
	local interior,dimension,team = getElementInterior(player),getElementDimension(player),getPlayerTeam(player)

	triggerClientEvent(player,"Mord",player,player,player,duration)
	fadeCamera(player,false,0.1)
	spawnPlayer(player,x,y,z,rotation,skin,interior,dimension,team)
	setElementInterior(player,interior)
	setElementDimension(player,dimension)
	setElementModel(player,skin)
	toggleAllControls(player,false)
	toggleControl(player,"chatbox",true)
	setTimer(function(p)
		if not isElement(p) then return end
		setPlayerNametagColor(p,150,0,0)
		setPlayerNametagText(p,getPlayerName(p).."("..tostring(getElementData(p,"ID") or "?")..")(Nock)")
		setPedArmor(p,100)
		setElementHealth(p,100)
		setElementAlpha(p,255)
		setElementFrozen(p,true)
		setElementData(p,"inDie",true)
		setElementData(p,"PedGM",true)
		accSys:SetPlayerData(p,"pNock",1)
		setPedAnimation(p,"CRACK","crckdeth"..math.random(1,4),1000,false,false)
		setCameraTarget(p,p)
		fadeCamera(p,true,0.2)
		if isPedHeadless(p) then setPedHeadless(p,false) end
	end,100,1,player)
	SendMedic("#ff0000(Medic-Log): #ffffffPlayer #c0c0c0"..getPlayerName(player).." #ffffffMord, (Player Bamerda)")
end

local function getDeathRule(player)
	if isStaffPlayer(player) then
		return "respawn"
	end
	local factionID = tonumber(accSys:GetPlayerData(player,"pFaction")) or 0
	if factionID >= 1 then
		if isFactionPlayerOnDuty(player) then
			return "respawn"
		end
		return "knock",20
	end
	local mafiaID = tonumber(accSys:GetPlayerData(player,"pMafia")) or 0
	if mafiaID >= 1 then
		if isMafiaEventActive() then
			return "respawn"
		end
		return "knock",60
	end
	return "knock",600
end

addEventHandler("onPlayerQuit",root,function()
	clearKnockTimer(source)
	if getElementData(source,"inDie") == true then
		accSys:SetPlayerData(source,"pNock",1)
	elseif getElementData(source,"inDie") == false then
		accSys:SetPlayerData(source,"pNock",0)
	end
end)

addEventHandler("onPlayerLoggedIn",root,function()
	local player = source
	if not isElement(player) or (tonumber(accSys:GetPlayerData(player,"pNock")) or 0) < 1 then return end
	if getElementData(player,"inCarFight") or getElementData(player,"inPaintBall")
		or (tonumber(getElementData(player,"inCapture")) or 0) >= 1 then return end
	setTimer(function(p)
		if not isElement(p) or getElementData(p,"loggedIn") ~= true then return end
		local action,duration = getDeathRule(p)
		if action == "respawn" then
			respawnWithoutKnock(p)
		else
			triggerClientEvent(p,"Mord",p,p,p,duration)
			local x,y,z = 2002.6,-1445,13.5
			fadeCamera(p,false,0.1)
			spawnPlayer(p,x,y,z,135,getPlayerSpawnSkin(p),0,0)
			setElementDimension(p,0)
			setElementInterior(p,0)
			setCameraTarget(p,p)
			toggleAllControls(p,false)
			toggleControl(p,"chatbox",true)
			setTimer(function(target)
				if not isElement(target) then return end
				setPlayerNametagColor(target,150,0,0)
				setPlayerNametagText(target,getPlayerName(target).."("..tostring(getElementData(target,"ID") or "?")..")(Nock)")
				setPedArmor(target,100)
				setElementHealth(target,100)
				setElementAlpha(target,255)
				setElementFrozen(target,true)
				setElementData(target,"inDie",true)
				setPedAnimation(target,"CRACK","crckdeth"..math.random(1,4),1000,false,false)
				setCameraTarget(target,target)
				fadeCamera(target,true,0.2)
			end,100,1,p)
		end
	end,100,1,player)
end)

addEventHandler("onPlayerWasted",root,function()
	local player = source
	if not isElement(player) then return end
	if (tonumber(accSys:GetPlayerData(player,"pJail")) or 0) >= 1 then return end
	if getElementData(player,"inCarFight") or getElementData(player,"inPaintBall")
		or (tonumber(getElementData(player,"inCapture")) or 0) >= 1
		or getElementData(player,"joinCapture") == true then return end

	local action,duration = getDeathRule(player)
	if action == "respawn" then
		respawnWithoutKnock(player)
	else
		startKnock(player,duration)
	end
end)

addEvent("TimeMargTamom",true)
addEventHandler("TimeMargTamom",root,function()
	local player = client or source
	if not isElement(player) or source ~= player or getElementData(player,"inDie") ~= true then return end
	clearKnockTimer(player)
	setElementFrozen(player,false)
	setElementData(player,"PedGM",false)
	coreSys:SpawnThatPlayer(player)
	toggleAllControls(player,true)
	setElementData(player,"inDie",false)
	accSys:SetPlayerData(player,"pNock",0)
	setPedArmor(player,0)
	setNormalNametag(player)
	triggerClientEvent(player,"ReviveShodCancelKon",player,player,player)
end)

local MedicDarkhast = {}
local MarkerDarkhast = {}
local BlipDarkhast = {}

addCommandHandler("medic",function(thePlayer,cmd)
	if getElementData(thePlayer,"inDie") == true then
		outputChatBox("#ff0000(Medic): #ffffffDarkhast Shoma Baraye Medic Ersal Shod",thePlayer,255,255,255,true)
		SendMedic("#ff0000(Medic-Log): #ffffffPlayer #c0c0c0"..getPlayerName(thePlayer).." #ffffffDarkhast Ersal Kard")
		MedicDarkhast[getPlayerName(thePlayer)] = getPlayerName(thePlayer)
	else
		outputChatBox("#ff0000(Error): Shoma Zende Hastid!",thePlayer,255,255,255,true)
	end
end)

addCommandHandler("adarkhast",function(thePlayer,cmd,Name)
	if accSys:GetPlayerData(thePlayer,"pFaction") == 4 then
		if Name then
			if getElementData(getPlayerFromName(Name),"loggedIn") == true then
				MedicDarkhast[Name] = MedicDarkhast[Name][getPlayerName(thePlayer)]
				outputChatBox("#ff0000(Medic): #ffffffShoma Darkhast #c1c1c1"..Name.." #ffffffRa #00ff00Ghabool #ffffffKardid",thePlayer,255,255,255,true)
				outputChatBox("#ff0000(Medic): #c1c1c1"..getPlayerName(thePlayer).." #ffffffDarkhast Shoma Ra #00ff00Ghabool #ffffffKardid",getPlayerFromName(Name),255,255,255,true)
				x,y,z = getElementPosition(getPlayerFromName(Name))
				MarkerDarkhast[Name] = createMarker(x,y,z-2,"checkpoint",2,255,255,0,0,thePlayer)
				BlipDarkhast[Name] = createBlipAttachedTo(MarkerDarkhast[Name],0,2,255,0,0,255,0,99999.0,thePlayer)
				setElementData(BlipDarkhast[Name],"exclusiveBlip",true)
				pl = thePlayer
				setTimer(function() 
					destroyElement(MarkerDarkhast[Name])
					destroyElement(BlipDarkhast[Name])
					outputChatBox("#ff0000(Medic): #ffffffMarker Pak Shod",pl,255,255,255,true)
				end,60000,1)
			else
				outputChatBox("#ff0000(Error): In Player Dar Server Hozoor Nadarad!",thePlayer,255,255,255,true)
			end
		else
			outputChatBox("Bezan: /"..cmd.." <Name>",thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#ff0000(Error): Shoma Ozv Medic Nistid!",thePlayer,255,255,255,true)
	end
end)

addCommandHandler("revive",function(thePlayer,cmd,Name)
	if accSys:GetPlayerData(thePlayer,"pFaction") == 4 then
		if Name then
			if getElementData(getPlayerFromName(Name),"loggedIn") == true then
				local x,y,z = getElementPosition(thePlayer)
				local xp,yp,zp = getElementPosition(getPlayerFromName(Name))
				dis = getDistanceBetweenPoints3D(xp,yp,zp,x,y,z)
				if dis <= 2 then
					if isPedInVehicle(thePlayer) then
						outputChatBox("#ff0000(Error): Dar Mashin Nemitavanid Revive Konid!",thePlayer,255,255,255,true)
					else
						if getElementData(thePlayer,"inDie") == true then
							outputChatBox("#ff0000(Error): Shoma Mordid Va Nemitavanid Revive Konid!",thePlayer,255,255,255,true)
						else
							setPedAnimation(thePlayer,"MEDIC","cpr",-1,false,false)
							setTimer(function()
								setPedAnimation(thePlayer,false)
								setElementFrozen(getPlayerFromName(Name),false)
								setElementData(getPlayerFromName(Name),"PedGM",false)
								toggleAllControls(getPlayerFromName(Name),true)
								spawnPlayer(getPlayerFromName(Name),xp,yp,zp)
								setCameraTarget(getPlayerFromName(Name),getPlayerFromName(Name))
								setPlayerNametagText(getPlayerFromName(Name),""..getPlayerName(getPlayerFromName(Name)).."("..getElementData(getPlayerFromName(Name),"ID")..")")
								if tonumber(accSys:GetPlayerData(getPlayerFromName(Name),"pFaction")) == 0 then
									setPlayerNametagColor(getPlayerFromName(Name),255,255,255)
								else
									setPlayerNametagColor(getPlayerFromName(Name),Faction[tonumber(accSys:GetPlayerData(getPlayerFromName(Name),"pFaction"))][1],Faction[tonumber(accSys:GetPlayerData(getPlayerFromName(Name),"pFaction"))][2],Faction[tonumber(accSys:GetPlayerData(getPlayerFromName(Name),"pFaction"))][3])
								end
								setElementModel(getPlayerFromName(Name),accSys:GetPlayerData(getPlayerFromName(Name),"pSkin"))
								if tonumber(accSys:GetPlayerData(getPlayerFromName(Name),"pFaction")) >= 1 then
									setElementModel(getPlayerFromName(Name),accSys:GetPlayerData(getPlayerFromName(Name),"pFactionSkin"))
								else
									setElementModel(getPlayerFromName(Name),accSys:GetPlayerData(getPlayerFromName(Name),"pSkin"))
								end
								triggerClientEvent("ReviveShodCancelKon",getPlayerFromName(Name),getPlayerFromName(Name),getPlayerFromName(Name))
								setElementData(getPlayerFromName(Name),"inDie",false)
								outputChatBox("#ff0000(Medic): #ffffffShoma #c1c1c1"..Name.." #ffffffRa #00ff00Revive #ffffffKardid",thePlayer,255,255,255,true)
								SendMedic("#ff0000(Medic-Log): #c1c1c1"..getPlayerName(thePlayer).." #ffffffPlayer #c1c1c1"..Name.." #ffffffRa #00ff00Revive #ffffffKard")
							end,8000,1)
						end
					end
				else
					outputChatBox("#ff0000(Error): Fasele Shoma Ba In Player Ziad Ast!",thePlayer,255,255,255,true)
				end
			else
				outputChatBox("#ff0000(Error): In Player Dar Server Hozoor Nadarad!",thePlayer,255,255,255,true)
			end
		else
			outputChatBox("Bezan: /"..cmd.." <Name>",thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#ff0000(Error): Shoma Ozv Medic Nistid!",thePlayer,255,255,255,true)
	end
end)

-- Admin instant revive. The supported command is /arevive <ID>.
local function adminReviveCommand(admin, commandName, targetArg)
	if not isElement(admin) or getElementType(admin) ~= "player" then return end
	if getElementData(admin,"loggedIn") ~= true then return end

	local adminRank = tonumber(accSys:GetPlayerData(admin,"pAdmin")) or 0
	if adminRank < 1 then
		outputChatBox("#ff0000[Error]:#ffffff Shoma dastresi estefade az in dastoor ra nadarid.",admin,255,255,255,true)
		return
	end

	local target = false
	if targetArg and tostring(targetArg) ~= "" then
		local numericID = tonumber(targetArg)
		if numericID then
			for _, player in ipairs(getElementsByType("player")) do
				if getElementData(player,"loggedIn") == true and tonumber(getElementData(player,"ID")) == numericID then
					target = player
					break
				end
			end
		else
			target = coreSys:findPlayer(admin,tostring(targetArg))
		end
	elseif getElementData(admin,"inDie") == true then
		-- If the admin is knocked and omits the ID, revive themselves.
		target = admin
	else
		outputChatBox("#ff0000[Syntax]:#ffffff /"..commandName.." <ID>",admin,255,255,255,true)
		return
	end

	if not isElement(target) or getElementData(target,"loggedIn") ~= true then
		outputChatBox("#ff0000[Error]:#ffffff Player peyda nashod.",admin,255,255,255,true)
		return
	end
	if getElementData(target,"inDie") ~= true then
		outputChatBox("#ff0000[Error]:#ffffff In player dar halate Nock nist.",admin,255,255,255,true)
		return
	end

	local x,y,z = getElementPosition(target)
	local _,_,rotation = getElementRotation(target)
	local interior = getElementInterior(target)
	local dimension = getElementDimension(target)
	local factionID = tonumber(accSys:GetPlayerData(target,"pFaction")) or 0
	local skin = getPlayerSpawnSkin(target)
	local team = getPlayerTeam(target)

	-- Restore the player in the same world location, immediately.
	spawnPlayer(target,x,y,z,rotation,skin,interior,dimension,team)
	setElementInterior(target,interior)
	setElementDimension(target,dimension)
	setElementModel(target,skin)
	setElementHealth(target,100)
	setPedArmor(target,0)
	setElementAlpha(target,255)
	setElementFrozen(target,false)
	setElementData(target,"PedGM",false)
	setElementData(target,"inDie",false)
	accSys:SetPlayerData(target,"pNock",0)
	toggleAllControls(target,true)
	setPedAnimation(target,false)
	setCameraTarget(target,target)
	setPlayerNametagText(target,getPlayerName(target).."("..tostring(getElementData(target,"ID") or "?")..")")

	if factionID == 0 then
		setPlayerNametagColor(target,255,255,255)
	elseif factionID == 5 then
		-- ICA member nametags are white in the current faction setup.
		setPlayerNametagColor(target,255,255,255)
	elseif Faction[factionID] then
		setPlayerNametagColor(target,Faction[factionID][1],Faction[factionID][2],Faction[factionID][3])
	end

	triggerClientEvent(target,"ReviveShodCancelKon",target,target,target)
	outputChatBox("#00ff00[Admin]:#ffffff "..getPlayerName(target).." revive shod.",admin,255,255,255,true)
	if target ~= admin then
		outputChatBox("#00ff00[Admin]:#ffffff Shoma tavasote "..getPlayerName(admin).." revive shodid.",target,255,255,255,true)
	end
	outputServerLog("[AREV] "..getPlayerName(admin).." revived "..getPlayerName(target)..".")
end

addCommandHandler("arevive",adminReviveCommand,false,false)
