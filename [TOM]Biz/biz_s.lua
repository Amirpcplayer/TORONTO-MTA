local accSys = exports["[TOM]Accounts"]
local adminSys = exports["[TOM]Staff"]
local notfSys = exports["[TOM]Notification"]
local miscSys = exports["[TOM]Core"]
local dbpTime = 500
local inventory = exports["[TOM]Inventory"]
local goldSys = exports["[TOM]Gold-System"]

local function bizDebug(message)
	outputDebugString("[BIZ-DEBUG][SERVER] "..tostring(message), 3)
end

-- دریافت لاگ‌های کلاینت بیز و نمایش آن‌ها در کنسول سرور
addEvent("biz:clientDebug", true)
addEventHandler("biz:clientDebug", root, function(message)
	if not client or source ~= client then return end
	if type(message) ~= "string" then return end
	message = string.sub(message, 1, 1500)
	bizDebug("[CLIENT->SERVER] player="..getPlayerName(client).." "..message)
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

function sendPlayerMessage(Str,player)
	outputChatBox(tostring(Str),player,255,255,255,true)
end

businessCreated = false

Business = {}
BizElements = {}
BizID = {}
lastVisit = {}

TeleportTimer = {}

lastID = 0


function GetPlayerNameFromReferralID(ID)
	local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM accounts;" )
	local result, numrows = dbPoll(query, dbpTime)
	if (result and numrows > 0) then
		for index, row in pairs(result) do
			if tonumber(row["pID"]) == tonumber(ID) then
				if getPlayerFromName(row["pName"]) then
					return row["pName"],getPlayerFromName(row["pName"])
				else
					return row["pName"]
				end
			end
		end
	end
	return "no-one"
end


-- Remove stale business-owned markers/pickups left at the NG inventory exit.
-- Keep the faction elevator itself; only Biz:Entrance elements are removed.
local function cleanupNGBusinessExitDuplicates()
	for _, elementType in ipairs({"marker", "pickup"}) do
		for _, element in ipairs(getElementsByType(elementType, root)) do
			if isElement(element) and getElementData(element, "Biz:Entrance") == true
				and getElementInterior(element) == 10 and getElementDimension(element) == 2 then
				local px, py, pz = getElementPosition(element)
				if getDistanceBetweenPoints2D(px, py, 246.2704, 107.2999) <= 2.0
					and math.abs(pz - 1003.2188) <= 2.5 then
					destroyElement(element)
				end
			end
		end
	end
end

cleanupNGBusinessExitDuplicates()
setTimer(cleanupNGBusinessExitDuplicates, 1000, 60)
addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(cleanupNGBusinessExitDuplicates, 1500, 1)
end)


function buildBusiness(id, x, y, z, interior,dim, intx, inty, intz, money, locked, price, owner, enterprice, forsell,name)
	lastID = id
	
	Business[id] = {}
	Business[id]["bID"] = id
	Business[id]["bOwner"] = owner
	Business[id]["bName"] = name
	Business[id]["bOwnerName"] = (tonumber(owner) or 0) <= 0 and "Malek" or GetPlayerNameFromReferralID(owner)
	Business[id]["bX"] = x
	Business[id]["bY"] = y
	Business[id]["bZ"] = z
	Business[id]["bInterior"] = interior
	Business[id]["bDimension"] = dim
	Business[id]["bIntX"] = intx
	Business[id]["bIntY"] = inty
	Business[id]["bIntZ"] = intz
	Business[id]["bMoney"] = money
	Business[id]["bLock"] = locked
	Business[id]["bPrice"] = price
	Business[id]["bEnter"] = enterprice
	Business[id]["bForSell"] = forsell
	
	BizElements[id] = {}

	-- The FBI ground-floor exit is the ONLY element allowed in this small area.
	-- Business database rows can place either their exterior or interior endpoint here,
	-- so check both endpoints and suppress the matching business marker AND pickup.
	local function isFBIExitArea(px, py, pz)
		px, py, pz = tonumber(px), tonumber(py), tonumber(pz)
		if not px or not py or not pz then return false end
		return getDistanceBetweenPoints2D(px, py, 246.1023, 108.9527) <= 2.0
			and math.abs(pz - 1003.2188) <= 2.0
	end

	local suppressOutsideFBI = isFBIExitArea(x, y, z)
	local suppressInsideFBI = isFBIExitArea(intx, inty, intz)

	-- The NG exit uses the same interior coordinates as the nearby FBI elevator,
	-- but it is in interior 10 / dimension 2. Never create a business entrance there.
	local function isNGExitArea(px, py, pz)
		px, py, pz = tonumber(px), tonumber(py), tonumber(pz)
		if not px or not py or not pz then return false end
		return getDistanceBetweenPoints2D(px, py, 246.3041, 107.3034) <= 2.0
			and math.abs(pz - 1003.2188) <= 2.5
	end
	local suppressOutsideNG = isNGExitArea(x, y, z)
	local suppressInsideNG = isNGExitArea(intx, inty, intz)

	if not suppressOutsideFBI and not suppressOutsideNG then
		BizElements[id]["OutsideMarker"] = createMarker(x,y,z,"cylinder",1.00,0,0,0,0)
		BizElements[id]["OutsidePickup"] = createPickup(x,y,z, 3, 1274, 0)
	end
	if not suppressInsideFBI and not suppressInsideNG then
		BizElements[id]["InsideMarker"] = createMarker(intx,inty,intz,"cylinder",1.00,0,0,0,0)
		BizElements[id]["InsidePickup"] = createPickup(intx,inty,intz, 3, 1318, 0)
	end

	-- علامت‌گذاری اجزای ورودی بیز برای ثابت نگه‌داشتن آن‌ها در سمت کلاینت
	local entranceElements = {}
	for _, entranceElement in pairs({
		BizElements[id]["OutsideMarker"],
		BizElements[id]["OutsidePickup"],
		BizElements[id]["InsideMarker"],
		BizElements[id]["InsidePickup"]
	}) do
		if isElement(entranceElement) then
			table.insert(entranceElements, entranceElement)
		end
	end
	for _, entranceElement in ipairs(entranceElements) do
		if isElement(entranceElement) then
			setElementData(entranceElement, "Biz:Entrance", true)
			setElementData(entranceElement, "Biz:ID", tonumber(id))
		end
	end
	if isElement(BizElements[id]["InsideMarker"]) then
		setElementInterior(BizElements[id]["InsideMarker"],interior)
		setElementDimension(BizElements[id]["InsideMarker"],dim)
		BizID[BizElements[id]["InsideMarker"]] = id
	end
	if isElement(BizElements[id]["InsidePickup"]) then
		setElementInterior(BizElements[id]["InsidePickup"],interior)
		setElementDimension(BizElements[id]["InsidePickup"],dim)
	end

	if isElement(BizElements[id]["OutsideMarker"]) then
		BizID[BizElements[id]["OutsideMarker"]] = id
		addEventHandler("onMarkerHit",BizElements[id]["OutsideMarker"],function(thePlayer)
		if isElement(thePlayer) then
			if getElementType(thePlayer) == "player" then
				if getElementInterior(thePlayer) == 0 then
					if getElementDimension(thePlayer) == 0 then
						if not isPedInVehicle(thePlayer) then
						local nowBizID = tonumber(BizID[source])
						if not TeleportTimer[thePlayer] then
							if lastVisit[thePlayer] then
								lastVisit[thePlayer] = nil
							end
							lastVisit[thePlayer] = tonumber(nowBizID)
							--if nowBizID ~= 4 and nowBizID ~= 5 and nowBizID ~= 9 then
								OpenHouseMenu(thePlayer)
							--end
						end
						end
					end
				end
			end
		end
		end)
		addEventHandler("onMarkerLeave",BizElements[id]["OutsideMarker"],function(thePlayer)
		if isElement(thePlayer) then
			if getElementType(thePlayer) == "player" then
				if lastVisit[thePlayer] then
					lastVisit[thePlayer] = nil
					triggerClientEvent("closeBizPage",thePlayer,thePlayer)
				end
			end
		end
		end)
	end
	
	if isElement(BizElements[id]["InsideMarker"]) then
	addEventHandler("onMarkerHit",BizElements[id]["InsideMarker"],function(thePlayer)
		if isElement(thePlayer) then
			if getElementType(thePlayer) == "player" then
				if getElementInterior(thePlayer) ~= 0 then
					--if getElementDimension(thePlayer) ~= 0 then
						if not isPedInVehicle(thePlayer) then
						local nowBizID = tonumber(BizID[source])
						if lastVisit[thePlayer] then
							lastVisit[thePlayer] = nil
						end
						lastVisit[thePlayer] = nowBizID
						local businessName=tostring(Business[nowBizID] and Business[nowBizID]["bName"] or "BUSINESS")
						triggerClientEvent(thePlayer,"businessElevator:open",resourceRoot,businessName,"exit",nowBizID)
						end
					--end
				end
			end
		end
	end)
	
	
	addEventHandler("onMarkerLeave",BizElements[id]["InsideMarker"],function(thePlayer)
		if isElement(thePlayer) then
			if getElementType(thePlayer) == "player" then
				if lastVisit[thePlayer] then
					lastVisit[thePlayer] = nil
					unbindKey(thePlayer,"E","down",ExitFromBiz)
				end
			end
		end
	end)

	end
	triggerClientEvent("streamBusinessDisplay",getRootElement(),id,Business[id])
end

addEvent("loadbizzesfromsv",true)
addEventHandler("loadbizzesfromsv",getRootElement(),function(thePlayer)
	for id,businessData in pairs(Business) do
		triggerClientEvent("streamBusinessDisplay",thePlayer,id,businessData)
	end
end)


function ExitFromBiz(thePlayer)
	if lastVisit[thePlayer] then
		local ID = lastVisit[thePlayer]
		if not TeleportTimer[thePlayer] then
			triggerClientEvent("hideHousePage",thePlayer,thePlayer,1)
			fadeCamera(thePlayer,false,0.5)
			TeleportTimer[thePlayer] = setTimer(function()
				setElementPosition(thePlayer,Business[ID]["bX"],Business[ID]["bY"],Business[ID]["bZ"])
				setElementDimension(thePlayer,0)
				setElementInterior(thePlayer,0)
				fadeCamera(thePlayer,true,0.5)
				TeleportTimer[thePlayer] = nil
			end,1000,1)
		else
			-- درخواست تکراری بی‌صدا نادیده گرفته می‌شود.
		end
	else
		unbindKey(thePlayer,"E","down",ExitFromBiz)
	end
end


addEvent("businessElevator:exit",true)
addEventHandler("businessElevator:exit",resourceRoot,function(ID)
 local p=client
 ID=tonumber(ID)
 if not isElement(p) or not ID or tonumber(lastVisit[p])~=ID or not Business[ID] or not BizElements[ID] or not isElement(BizElements[ID]["InsideMarker"]) then return end
 if getElementInterior(p)~=tonumber(Business[ID]["bInterior"]) or getElementDimension(p)~=tonumber(Business[ID]["bDimension"]) then return end
 local px,py,pz=getElementPosition(p)
 local mx,my,mz=getElementPosition(BizElements[ID]["InsideMarker"])
 if getDistanceBetweenPoints3D(px,py,pz,mx,my,mz)>4.5 then return end
 ExitFromBiz(p)
end)

function SetupBusiness()
	if(businessCreated == true) then
		error("Business ha Az Ghabl Create Shode Boodand!")
		return
	end
	local connection = accSys:getMySQLC()
	bizDebug("SetupBusiness started; connection="..tostring(connection))
	if not connection then
		bizDebug("ERROR: Accounts:getMySQLC() returned nil")
		return
	end
	local query = dbQuery(connection, "SELECT * FROM business;" )
	if not query then
		bizDebug("ERROR: dbQuery failed for SELECT * FROM business")
		return
	end
	local result, numrows = dbPoll(query, dbpTime)
	bizDebug("Database result="..tostring(result).." rows="..tostring(numrows))
	if (result and numrows > 0) then
		for index, row in pairs(result) do
			local id = tonumber(row['bID'])
			-- 4Life Club has been permanently retired: remove its DB record
			-- and do not recreate any entrance markers, pickups or client display.
			local normalizedBusinessName = string.lower(tostring(row["bName"] or ""))
			normalizedBusinessName = normalizedBusinessName:gsub("%s+", ""):gsub("[^%w]", "")
			if id and normalizedBusinessName:find("4life", 1, true) then
				local deleted = dbExec(connection, "DELETE FROM business WHERE bID = ?", id)
				if deleted then
					bizDebug("Permanently removed retired business id="..tostring(id).." name="..tostring(row["bName"]))
				else
					bizDebug("ERROR: failed to remove retired business id="..tostring(id))
				end
			else
				if id and id > lastID then lastID = id end
				local x, y, z = row['bX'], row['bY'], row['bZ']
			local int, intx, inty, intz, dim = row['bInterior'], row['bIntX'], row['bIntY'], row['bIntZ'],row["bDimension"]
			local price = row['bPrice']
			local owner = row['bOwner']
			local lock = row['bLock']
			local enter = 1000
			if tonumber(row['bEnter']) ~= 1000 then
				local feeUpdate = dbQuery(connection, "UPDATE business SET bEnter = 1000 WHERE bID = ?", id)
				if feeUpdate then dbFree(feeUpdate) end
			end
			local forsell = row['bForSell']
			local money = tonumber(row['bMoney'])

				bizDebug("DB row id="..tostring(id).." name="..tostring(row["bName"]).." owner="..tostring(owner).." price="..tostring(price).." forsell="..tostring(forsell).." entry="..tostring(enter))
				buildBusiness(id, x, y, z, int,dim, intx, inty, intz, money, lock, price, owner, enter, forsell,row["bName"])
			end
		end
		dbFree(query)
	else
		error("Houses Table not Found/empty!")
	end
	businessCreated = true
	bizDebug("SetupBusiness completed; loaded="..tostring(numrows).." lastID="..tostring(lastID))
end

function SetBusinessData(ID, Column, Value)
	Business[ID][Column] = Value
	local query = dbQuery(accSys:getMySQLC(), "UPDATE business SET `"..Column.."` = '"..Value.."' WHERE bID = '"..ID.."';" )
	dbFree(query)
	
	if Column == "bOwner" then
		Business[ID]["bOwnerName"] = (tonumber(Value) or 0) <= 0 and "Malek" or GetPlayerNameFromReferralID(Value)
	end
	
	triggerClientEvent("streamBusinessDisplay",getRootElement(),ID,Business[ID])
end

addEvent("createNewBusiness",true)
addEventHandler("createNewBusiness", getRootElement(), function(x, y, z, int, intx, inty, intz, price)
	local query = dbQuery(accSys:getMySQLC(), "INSERT INTO `business` SET  `bOwner` = ?, `bX` = ?, `bY` = ?, `bZ` = ?, `bInterior` = ?, `bDimension` = ?, `bIntX` = ?, `bIntY` = ?, `bIntZ` = ?, `bPrice` = ?",0, x, y, z, int, 0, intx, inty, intz, price)
	local result, numrows = dbPoll(query, dbpTime)
	if(result) then
		local newid = lastID+1
		sendPlayerMessage("CREATED", source, 0, 255, 0)
		buildBusiness(newid, x, y, z, int,0, intx, inty, intz, 0, 0, price, 0, 1000, 0)
	end
end)

addCommandHandler("createbiz", function(thePlayer)
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
		if(getElementInterior(thePlayer) == 0) and not isPedInVehicle(thePlayer) then
		triggerClientEvent(thePlayer, "showCreateBizPage", thePlayer)
		end
	end
end)

setTimer(SetupBusiness,500,1)


function OpenHouseMenu(thePlayer)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		local biz = Business[ID]
		if not biz then return end

		-- قیمت مطابق منطق واقعی خرید:
		-- بیز بدون مالک از bPrice و بیزِ قابل فروش از bForSell خوانده می‌شود.
		local ownerID = tonumber(biz["bOwner"]) or 0
		local forSalePrice = tonumber(biz["bForSell"]) or 0
		local displayPrice = tonumber(biz["bPrice"]) or 0
		if ownerID > 0 then
			displayPrice = forSalePrice
		end

		local ownerName = (ownerID <= 0) and "Malek" or tostring(biz["bOwnerName"] or "Malek")
		local zoneName = getZoneName(tonumber(biz["bX"]) or 0, tonumber(biz["bY"]) or 0, tonumber(biz["bZ"]) or 0)
		local state = getElementInterior(thePlayer) == 0 and 0 or 1

		bizDebug("OpenHouseMenu player="..getPlayerName(thePlayer).." bizID="..tostring(ID).." owner="..ownerName.." zone="..tostring(zoneName).." price="..tostring(displayPrice).." forsell="..tostring(forSalePrice).." name="..tostring(biz["bName"]).." xyz="..tostring(biz["bX"])..","..tostring(biz["bY"])..","..tostring(biz["bZ"]).." entry="..tostring(biz["bEnter"]).." lock="..tostring(biz["bLock"]))
		-- امضای صحیح triggerClientEvent در MTA: target, eventName, source, arguments...
		local sent = triggerClientEvent(thePlayer, "showHousePage", thePlayer,
			thePlayer, state, ID, ownerName, zoneName, displayPrice,
			biz["bLock"], forSalePrice, biz["bName"],
			biz["bX"], biz["bY"], biz["bZ"], 1000)
		bizDebug("showHousePage trigger result="..tostring(sent).." for="..getPlayerName(thePlayer))
		--unbindKey(thePlayer,HouseKey,"down",OpenHouseMenu)
	else
		unbindKey(thePlayer,HouseKey,"down",OpenHouseMenu)
	end
end


addEvent("requestTeleportToBiz",true)
addEventHandler("requestTeleportToBiz",getRootElement(),function(thePlayer,ID)
	local ID = tonumber(ID)
	if Business[ID] then
		local voroodi = 1000
		if getPlayerMoney(thePlayer) < voroodi then
			notfSys:addNotification(thePlayer,"Baraye Vorood Be Biz Bayad $"..voroodi.." Dashte Bashid!","warning")
			return
		end
		takePlayerMoney(thePlayer,voroodi)
		outputChatBox("#ff0000-"..voroodi.."",thePlayer,255,255,255,true)
		local nowBox = tonumber(Business[ID]["bMoney"]) or 0
		local nextBox = nowBox + voroodi
		Business[ID]["bMoney"] = nextBox
		SetBusinessData(ID,"bMoney",nextBox)
		if not TeleportTimer[thePlayer] then
			if tonumber(Business[ID]["bID"]) == 10 then
				triggerClientEvent("hideHousePage",thePlayer,thePlayer,1)
				fadeCamera(thePlayer,false,0.5)
				TeleportTimer[thePlayer] = setTimer(function()
					setElementDimension(thePlayer,Business[ID]["bDimension"])
					setElementInterior(thePlayer,Business[ID]["bInterior"])
					setElementPosition(thePlayer,Business[ID]["bIntX"],Business[ID]["bIntY"]-1.5,Business[ID]["bIntZ"])
					fadeCamera(thePlayer,true,0.5)
					TeleportTimer[thePlayer] = nil
				end,1000,1)
			else
				triggerClientEvent("hideHousePage",thePlayer,thePlayer,1)
				fadeCamera(thePlayer,false,0.5)
				TeleportTimer[thePlayer] = setTimer(function()
					setElementDimension(thePlayer,Business[ID]["bDimension"])
					setElementInterior(thePlayer,Business[ID]["bInterior"])
					setElementPosition(thePlayer,Business[ID]["bIntX"],Business[ID]["bIntY"]+1.5,Business[ID]["bIntZ"])
					fadeCamera(thePlayer,true,0.5)
					TeleportTimer[thePlayer] = nil
				end,1000,1)
			end
		else
			-- درخواست تکراری بی‌صدا نادیده گرفته می‌شود.
		end
	end
end)

feeMin = 10
feeMax = 100

addCommandHandler("bizfee",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
			if myID == tonumber(Business[ID]["bOwner"]) then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= feeMin and meqdar <= feeMax then
							Business[ID]["bEnter"] = 1000
							SetBusinessData(ID,"bEnter",1000)
							
							sendPlayerMessage("#00ff00Hazine Vorood Be Biz Ba Movafaghiat Be "..meqdar.." Set Shod!",thePlayer)
						else
							sendPlayerMessage("#ff0000Meghdare Fee Bayad Beyne "..feeMin.." ta "..feeMax.." Bashad!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /bizfee <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /bizfee <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)

addCommandHandler("bizwithdraw",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
			if myID == tonumber(Business[ID]["bOwner"]) then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= 1 then
							local boxcash = tonumber(Business[ID]["bMoney"])
							if boxcash >= meqdar then
								local nextcash = boxcash - meqdar
								Business[ID]["bMoney"] = nextcash
								SetBusinessData(ID,"bMoney",nextcash)
								
								givePlayerMoney(thePlayer,meqdar)
								
								sendPlayerMessage("#00ff00Shoma Az Biz $"..meqdar.." Pool Bardashtid!",thePlayer)
							else
								sendPlayerMessage("#FF0000In Meghdar Pool Dar Cash Box'e Biz Nist!",thePlayer)
							end
						else
							sendPlayerMessage("#ff0000Lotfan Yek Meghdare Dorost Pool Bardarid!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /bizwithdraw <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /bizwithdraw <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


addCommandHandler("bizcash",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
			if myID == tonumber(Business[ID]["bOwner"]) then
				sendPlayerMessage("#00ff00Business Cash Box: $"..Business[ID]["bMoney"].."",thePlayer)
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


addCommandHandler("bizforsell",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
			if myID == tonumber(Business[ID]["bOwner"]) then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= 0 then
							local state = tonumber(Business[ID]["bForSell"])
							if meqdar == 0 then
								if state >= 1 then
									Business[ID]["bForSell"] = 0
									SetBusinessData(ID,"bForSell",0)
									
									sendPlayerMessage("#00ff00Shoma In Biz ro Az Foroosh Bardashtid!",thePlayer)
								else
									sendPlayerMessage("#FF0000In Biz Baraye Foroosh Naboode!",thePlayer)
								end
							elseif meqdar >= 1 then
								if state >= 0 then
									local bizprice = tonumber(tonumber(Business[ID]["bPrice"]) * 55) / 100
									local bizpricekol = tonumber(Business[ID]["bPrice"])
									if meqdar >= bizprice and meqdar == bizpricekol then
										Business[ID]["bForSell"] = meqdar
										SetBusinessData(ID,"bForSell",meqdar)

										sendPlayerMessage("#00ff00[Done]:#FFFFFF Shoma In Biz ro Baraye Foroosh Gozashtid!",thePlayer)
										sendPlayerMessage("#00ff00Gheymat: #ffffff$"..meqdar.."",thePlayer)
									else
										sendPlayerMessage("#FF0000Shoma Ejazeye Forooshe Biz Be In Gheymat ra Nadarid!",thePlayer)
									end
								else
									sendPlayerMessage("#FF0000In Biz Baraye Foroosh Hast Alan!",thePlayer)
								end
							end
						else
							sendPlayerMessage("#ff0000Lotfan Yek Meghdare Dorost Vared Konid!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /bizforsell <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /bizforsell <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)

addCommandHandler("bizlock",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
			if myID == tonumber(Business[ID]["bOwner"]) then
				local state = tonumber(Business[ID]["bLock"])
				if state == 1 then
					Business[ID]["bLock"] = 0
					SetBusinessData(ID,"bLock",0)
					
					sendPlayerMessage("#00FF00Biz Baz Shod!",thePlayer)
				else
					Business[ID]["bLock"] = 1
					SetBusinessData(ID,"bLock",1)
					
					sendPlayerMessage("#FF0000Biz Ghofl Shod!",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


function IsAccountAvailable(ReferralID)
	if tonumber(ReferralID) then
		local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM accounts;" )
		local result, numrows = dbPoll(query, dbpTime)
		if (result and numrows > 0) then
			for index, row in pairs(result) do
				if tonumber(row["pBankPass"]) > 0  then
					local meghdar = row["pBank"]
					dbFree(query)
					return meghdar
				end
			end
		end
		dbFree(query)
	end
	return false
end

addEvent("requestBuyBiz",true)
addEventHandler("requestBuyBiz",getRootElement(),function(thePlayer,ID)
	local ID = tonumber(ID)
	if Business[ID] then
		if tonumber(Business[ID]["bOwner"]) == tonumber(accSys:GetPlayerData(thePlayer,"pID")) then
			notfSys:addNotification(thePlayer,"In Biz Male Shomast!","warning")
		else
			if Business[ID]["bOwner"] == 0 then
				local bizprice = tonumber(Business[ID]["bPrice"])
				if getPlayerMoney(thePlayer) >= tonumber(bizprice) then
					triggerClientEvent("hideHousePage",thePlayer,thePlayer,0)
					
					SetBusinessData(ID,"bOwner",tonumber(accSys:GetPlayerData(thePlayer,"pID")))
					
					Business[ID]["bOwner"] = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
					Business[ID]["bOwnerName"] = tostring(getPlayerName(thePlayer))
					
					Business[ID]["bLock"] = 0
					SetBusinessData(ID,"bLock",0)
					
					Business[ID]["bForSell"] = 0
					SetBusinessData(ID,"bForSell",0)
					
					Business[ID]["bEnter"] = 1000
					SetBusinessData(ID,"bEnter",1000)
					
					takePlayerMoney(thePlayer,bizprice)
					
					sendPlayerMessage("#00ff00Mobarake , Shoma In Business ro kharidari Kardid!",thePlayer)
					
				else
					notfSys:addNotification(thePlayer,"Shoma Poole Kafi Baraye Kharide In Biz Nadarid!","warning")
				end
			else
				local forsell = tonumber(Business[ID]["bForSell"])
				if forsell == 0 then
					notfSys:addNotification(thePlayer,"In Biz Saheb Dare!","warning")
				else
					if getPlayerMoney(thePlayer) >= forsell then
						if IsAccountAvailable(ID) then
							local nowOwner = tonumber(Business[ID]["bOwner"])
							local nowName = tostring(Business[ID]["bOwnerName"])
				
							triggerClientEvent("hideHousePage",thePlayer,thePlayer,0)
						
							SetBusinessData(ID,"bOwner",tonumber(accSys:GetPlayerData(thePlayer,"pID")))
							
							Business[ID]["bOwner"] = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
							Business[ID]["bOwnerName"] = tostring(getPlayerName(thePlayer))
							
							Business[ID]["bLock"] = 0
							SetBusinessData(ID,"bLock",0)
							
							Business[ID]["bForSell"] = 0
							SetBusinessData(ID,"bForSell",0)
							
							Business[ID]["bEnter"] = 1000
							SetBusinessData(ID,"bEnter",1000)
							
							takePlayerMoney(thePlayer,forsell)
							
							local CashBox = tonumber(Business[ID]["bMoney"])
							local FinalCash = tonumber(forsell) + tonumber(CashBox)
							Business[ID]["bMoney"] = 0
							SetBusinessData(ID,"bMoney",0)
							
							-- add cash
							local query = dbQuery(accSys:getMySQLC(), "SELECT * FROM accounts;" )
							local result, numrows = dbPoll(query, 500)
							if (result and numrows > 0) then
								for index, row in pairs(result) do
									if tonumber(row["pID"]) == tonumber(nowOwner) then
										local kolanCash = tonumber(row["pBank"]) + FinalCash
										local query2 = dbQuery(accSys:getMySQLC(), "UPDATE accounts SET `pBank` = '"..tonumber(kolanCash).."' WHERE pID = '"..tonumber(nowOwner).."';" )
										dbFree(query2)
									end
								end
							end
							dbFree(query)
							
							sendPlayerMessage("#00ff00Mobarake , Shoma In Business ro Az Sahebesh("..nowName..") kharidari Kardid!",thePlayer)
							
							if getPlayerFromName(nowName) then
								sendPlayerMessage("#00ff00[Info]:#FFFFFF Business("..ID..") Shoma Tavasote "..getPlayerName(thePlayer).." Kharide Shod!",getPlayerFromName(nowName))
								sendPlayerMessage("#00ff00+ $"..forsell.." ( Bank )",getPlayerFromName(nowName))
								sendPlayerMessage("#00ff00+ $"..CashBox.." ( Bank )",getPlayerFromName(nowName))
								
							end
						else
							notfSys:addNotification(thePlayer,"Sahebe Biz Hesabe Banki Nadare!","warning")
						end
					else
						notfSys:addNotification(thePlayer,"Shoma Poole Kafi Baraye Kharide In Biz Nadarid!","warning")
					end
				end
			end
		end
	end
end)


addEvent("requestSellSvBiz",true)
addEventHandler("requestSellSvBiz",getRootElement(),function(thePlayer,ID)
	local ID = tonumber(ID)
	if Business[ID] then
		local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
		if tonumber(Business[ID]["bOwner"]) == tonumber(myID) then
			local bizprice = tonumber(tonumber(Business[ID]["bPrice"]) * 55) / 100
			if bizprice >= 1 then
				triggerClientEvent("hideHousePage",thePlayer,thePlayer,0)
				
				SetBusinessData(ID,"bOwner",0)
				
				Business[ID]["bOwner"] = 0
				Business[ID]["bOwnerName"] = "Malek"
				
				givePlayerMoney(thePlayer,bizprice)
				
				sendPlayerMessage("#ff0000Shoma In Biz ro Be Server Forookhti!",thePlayer)
			end
		else
			notfSys:addNotification(thePlayer,"Shoma Nemitooni Biz ro Sell Bedi!","warning")
		end
	end
end)

-- Markets

marketPeds = {
-- {SkinID,X,Y,Z,RotZ,Dim,Int}
{29,-23.3818359375,-57.3271484375,1003.546875,358,0,6}
}

markets = {
-- {X,Y,Z,Dim,Int},
{-23.41015625,-55.3330078125,1002.6,0,6}
}

market = {
	ped = {
	
	},
	
	marker = {
	
	},
}

ismarket = {}

for i=1,#marketPeds do
	market.ped[i] = createPed(marketPeds[i][1],marketPeds[i][2],marketPeds[i][3],marketPeds[i][4])
	setElementRotation(market.ped[i],0,0,marketPeds[i][5])
	setElementInterior(market.ped[i],marketPeds[i][7])
	setElementDimension(market.ped[i],marketPeds[i][6])
	setElementData(market.ped[i],"PedGM",true)
	setElementFrozen(market.ped[i],true)
end

for i=1,#markets do
	market.marker[i] = createMarker(markets[i][1],markets[i][2],markets[i][3],"cylinder",1.00,0,50,180,110)
	setElementInterior(market.marker[i],markets[i][5])
	setElementDimension(market.marker[i],markets[i][4])
	ismarket[market.marker[i]] = true
end

addEventHandler("onMarkerHit",getRootElement(),function(thePlayer,mc)
	if mc == true then
		if getElementType(thePlayer) == "player" then
			if ismarket[source] then
			triggerClientEvent("iwantmarket",thePlayer,thePlayer,"show")
			end
		end
	end
end)


addEventHandler("onMarkerLeave",getRootElement(),function(thePlayer,mc)
	if mc == true and ismarket[source] and getElementType(thePlayer) == "player" then
		triggerClientEvent("iwantmarket",thePlayer,thePlayer,"hide")
	end
end)

-- Authoritative shop catalogue. Item IDs 20/21/22 remain unchanged for legacy inventory.
local SHOP_CATALOG = {
	[65] = {name="SIM Card - IR-MCI", price=200000, currency="cash", image="1.png"},
	[66] = {name="SIM Card - MTN Irancell", price=200000, currency="cash", image="2.png"},
	[20] = {name="Fandak", price=50000, currency="cash", image="4.png"},
	[21] = {name="Cigar", price=100000, currency="cash", image="5.png"},
	[18] = {name="Ab Madani", price=25000, currency="cash", image="6.png"},
	[67] = {name="Cake", price=15000, currency="cash", image="7.png"},
	[68] = {name="Kerm", price=100000, currency="cash", image="8.png"},
	[69] = {name="Choob Mahigiri - Golden", price=25000, currency="gold", image="9.png"},
	[70] = {name="Choob Mahigiri - Ahani", price=1000000, currency="cash", image="10.png"},
	[71] = {name="Token", price=300000, currency="cash", image="12.png"},
	[72] = {name="Benzin - 10L", price=100000, currency="cash", image="14.png"},
	[73] = {name="Benzin - 30L", price=300000, currency="cash", image="14.png"},
	[74] = {name="Benzin - 60L", price=600000, currency="cash", image="14.png"},
	[75] = {name="Benzin - 90L", price=900000, currency="cash", image="14.png"},
	[76] = {name="Camera - 10 shots", price=100000, currency="cash", image="Camera.png"}
}

local SHOP_DB_READY = false
local TOKEN_TICKET_TABLE = "biz_token_tickets"
local TOKEN_DRAW_TABLE = "biz_token_draws"

local function getShopConnection()
	return accSys:getMySQLC()
end

local function getCurrentHourPeriod()
	local now = getRealTime()
	local timestamp = tonumber(now.timestamp) or 0
	local minute = tonumber(now.minute) or 0
	local second = tonumber(now.second) or 0
	-- Align the period to the server's local clock, including half-hour time zones.
	return timestamp - (minute * 60 + second)
end

local function getShopAccountID(player)
	return tonumber(accSys:GetPlayerData(player, "pID"))
end

local function isPlayerAtMarket(player)
	if not isElement(player) or getElementType(player) ~= "player" then return false end
	for marker in pairs(ismarket) do
		if isElement(marker)
			and getElementInterior(player) == getElementInterior(marker)
			and getElementDimension(player) == getElementDimension(marker) then
			local px, py, pz = getElementPosition(player)
			local mx, my, mz = getElementPosition(marker)
			if getDistanceBetweenPoints3D(px, py, pz, mx, my, mz) <= 3.5 then
				return true
			end
		end
	end
	return false
end



local function randomTokenCode()
	local chars = "ABCDEFGHJKLMNPQRSTUVWXYZ"
	local function part(length)
		local out = {}
		for i=1,length do
			local index = math.random(1,#chars)
			out[i] = chars:sub(index,index)
		end
		return table.concat(out)
	end
	return part(3).."-"..part(4)
end

local function findOnlineAccount(accountID)
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player,"loggedIn") == true
			and tonumber(accSys:GetPlayerData(player,"pID")) == tonumber(accountID) then
			return player
		end
	end
	return false
end

local function clearTokenInventory(accountID)
	local assignments = {}
	for slot = 1, 160 do
		assignments[#assignments+1] = "`Amount"..slot.."` = IF(`Item"..slot.."` = 71, 0, `Amount"..slot.."`)"
		assignments[#assignments+1] = "`Item"..slot.."` = IF(`Item"..slot.."` = 71, 0, `Item"..slot.."`)"
	end
	return dbExec(getShopConnection(),
		"UPDATE inventory SET "..table.concat(assignments,", ").." WHERE InvOwner = ?", accountID)
end

local function drawTokenPeriod(periodStart, callback)
	local connection = getShopConnection()
	if not connection then
		bizDebug("[TOKEN] Cannot draw: database connection unavailable.")
		if callback then callback(false) end
		return
	end

	local qh = dbQuery(connection,
		"SELECT account_id, player_name FROM "..TOKEN_TICKET_TABLE.." WHERE period_start = ?",
		periodStart)
	if not qh then
		bizDebug("[TOKEN] Could not query tickets for period "..tostring(periodStart))
		if callback then callback(false) end
		return
	end
	local tickets = dbPoll(qh, 1000)
	if type(tickets) ~= "table" then
		bizDebug("[TOKEN] Ticket query failed for period "..tostring(periodStart))
		if callback then callback(false) end
		return
	end
	if #tickets == 0 then
		if callback then callback(true) end
		return
	end

	-- Each account receives one entry per hour, so every participant has an equal chance.
	local winner = tickets[math.random(1,#tickets)]
	local winnerID = tonumber(winner.account_id)
	if not winnerID then
		bizDebug("[TOKEN] Invalid winner account in period "..tostring(periodStart))
		if callback then callback(false) end
		return
	end

	local code = randomTokenCode()
	local winnerName = tostring(winner.player_name or "Unknown")
	local connectionOK = dbExec(connection, "START TRANSACTION")
	if not connectionOK then
		bizDebug("[TOKEN] Could not start payout transaction.")
		if callback then callback(false) end
		return
	end

	local already = dbQuery(connection, "SELECT period_start FROM "..TOKEN_DRAW_TABLE.." WHERE period_start = ? LIMIT 1", periodStart)
	local alreadyRows = already and dbPoll(already, 500) or false
	if alreadyRows and alreadyRows[1] then
		dbExec(connection, "DELETE FROM "..TOKEN_TICKET_TABLE.." WHERE period_start = ?", periodStart)
		dbExec(connection, "COMMIT")
		if callback then callback(true) end
		return
	end

	local payoutOK = dbExec(connection,
		"UPDATE accounts SET pMoney = COALESCE(pMoney,0) + 500000 WHERE pID = ?", winnerID)
	local drawOK = payoutOK and dbExec(connection,
		"INSERT INTO "..TOKEN_DRAW_TABLE.." (period_start, winner_account_id, winner_name, token_code, prize) VALUES (?, ?, ?, ?, 500000)",
		periodStart, winnerID, winnerName, code)
	local clearTicketsOK = drawOK and dbExec(connection,
		"DELETE FROM "..TOKEN_TICKET_TABLE.." WHERE period_start = ?", periodStart)

	local accounts = {}
	for _, ticket in ipairs(tickets) do
		local id = tonumber(ticket.account_id)
		if id then accounts[id] = true end
	end
	local clearInventoryOK = clearTicketsOK
	if clearInventoryOK then
		for accountID in pairs(accounts) do
			if not clearTokenInventory(accountID) then
				clearInventoryOK = false
				break
			end
		end
	end

	if not clearInventoryOK then
		dbExec(connection, "ROLLBACK")
		bizDebug("[TOKEN] Transaction rolled back for period "..tostring(periodStart))
		if callback then callback(false) end
		return
	end

	if not dbExec(connection, "COMMIT") then
		dbExec(connection, "ROLLBACK")
		bizDebug("[TOKEN] Commit failed for period "..tostring(periodStart))
		if callback then callback(false) end
		return
	end

	local onlineWinner = findOnlineAccount(winnerID)
	if onlineWinner then
		local newMoney = getPlayerMoney(onlineWinner) + 500000
		accSys:SetPlayerData(onlineWinner, "pMoney", newMoney)
		setPlayerMoney(onlineWinner, newMoney)
	end
	for accountID in pairs(accounts) do
		local onlinePlayer = findOnlineAccount(accountID)
		if onlinePlayer then inventory:RefreshPlayerInventoryFromDatabase(onlinePlayer) end
	end

	outputChatBox("#F0C979[TOKEN DRAW] #FFFFFFBarande In Saat Token #8DB8F5["..code.."] #FFFFFFAst! #79D6A5$500,000 #FFFFFFBe #8DB8F5"..winnerName.." #FFFFFFTalogh Gereft!", root, 255,255,255,true)
	bizDebug("[TOKEN] Draw complete period="..tostring(periodStart).." winner="..tostring(winnerID).." tickets="..tostring(#tickets))
	if callback then callback(true) end
end

local tokenProcessing = false
local function processDueTokenPeriods()
	if not SHOP_DB_READY or tokenProcessing then return end
	local connection = getShopConnection()
	if not connection then return end
	local currentPeriod = getCurrentHourPeriod()
	tokenProcessing = true
	local query = dbQuery(function(handle)
		local rows = dbPoll(handle, 0) or {}
		local index = 1
		local function nextPeriod()
			local row = rows[index]
			index = index + 1
			if not row then
				tokenProcessing = false
				return
			end
			drawTokenPeriod(tonumber(row.period_start), function(success)
				if not success then
					tokenProcessing = false
					return
				end
				nextPeriod()
			end)
		end
		nextPeriod()
	end, {}, connection,
		"SELECT DISTINCT period_start FROM "..TOKEN_TICKET_TABLE.." WHERE period_start < ? ORDER BY period_start ASC",
		currentPeriod)
	if not query then tokenProcessing = false end
end

local tokenDrawTimer
local function scheduleNextTokenDraw()
	if isTimer(tokenDrawTimer) then killTimer(tokenDrawTimer) end
	local now = getRealTime()
	local minute = tonumber(now.minute) or 0
	local second = tonumber(now.second) or 0
	local delay = ((60 - minute) * 60 - second) * 1000
	tokenDrawTimer = setTimer(function()
		processDueTokenPeriods()
		scheduleNextTokenDraw()
	end, math.max(250, delay), 1)
end

local function initializeShopDatabase()
	local connection = getShopConnection()
	if not connection then
		bizDebug("[SHOP] Database unavailable; retrying setup in 5 seconds.")
		setTimer(initializeShopDatabase,5000,1)
		return
	end
	local ok1 = dbExec(connection,
		"CREATE TABLE IF NOT EXISTS "..TOKEN_TICKET_TABLE.." (ticket_id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY, account_id INT NOT NULL, player_name VARCHAR(64) NOT NULL, period_start BIGINT NOT NULL, created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, INDEX idx_period (period_start), INDEX idx_account (account_id), UNIQUE KEY uniq_account_period (account_id, period_start)) ENGINE=InnoDB")
	local ok2 = dbExec(connection,
		"CREATE TABLE IF NOT EXISTS "..TOKEN_DRAW_TABLE.." (period_start BIGINT NOT NULL PRIMARY KEY, winner_account_id INT NOT NULL, winner_name VARCHAR(64) NOT NULL, token_code VARCHAR(16) NOT NULL, prize INT NOT NULL, drawn_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB")
	SHOP_DB_READY = ok1 and ok2
	if SHOP_DB_READY then
		bizDebug("[SHOP] Database tables ready; hourly Token lottery enabled.")
		processDueTokenPeriods()
		scheduleNextTokenDraw()
	else
		bizDebug("[SHOP] Database table setup failed; retrying in 5 seconds.")
		setTimer(initializeShopDatabase,5000,1)
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	math.randomseed(getTickCount() + (getRealTime().timestamp or 0))
	initializeShopDatabase()
end)

addEvent("requestBuyFromMarket", true)
addEventHandler("requestBuyFromMarket", root, function(_, requestedItemID)
	local player = client
	if not isElement(player) or source ~= player or getElementData(player,"loggedIn") ~= true then return end
	if not isPlayerAtMarket(player) then
		bizDebug("[SHOP] Rejected purchase outside market: "..getPlayerName(player))
		return
	end

	local itemID = tonumber(requestedItemID)
	local item = itemID and SHOP_CATALOG[itemID]
	if not item then
		sendPlayerMessage("#ff4040[SHOP] Mahsool entekhab shode motabar nist.", player)
		return
	end
	if not SHOP_DB_READY then
		sendPlayerMessage("#ff4040[SHOP] Database shop hanooz amade nist. Dobare talash konid.", player)
		return
	end

	local accountID = getShopAccountID(player)
	local purchasePeriod = getCurrentHourPeriod()
	if not accountID then
		sendPlayerMessage("#ff4040[SHOP] Shenasayi account shoma anjam nashod.", player)
		return
	end

	local playerTag = tostring(
		accSys:GetPlayerData(player, "pTag")
		or getElementData(player, "pTag")
		or getElementData(player, "TAG")
		or getElementData(player, "tag")
		or "NONE"
	)

	-- Har account dar har saat faghat yek bar mitavanad dar lottery sherkat konad.
	if itemID == 71 then
		local ticketQuery = dbQuery(getShopConnection(),
			"SELECT ticket_id FROM "..TOKEN_TICKET_TABLE.." WHERE account_id = ? AND period_start = ? LIMIT 1",
			accountID, purchasePeriod)
		local ticketRows = ticketQuery and dbPoll(ticketQuery, 500) or false
		if not ticketRows then
			sendPlayerMessage("#ff4040[SHOP] Check sherkat Token anjam nashod. Dobare talash konid.", player)
			return
		end
		if ticketRows[1] then
			sendPlayerMessage("#ffcc55Shoma Ba TAG ["..playerTag.."] Dar Ghore Keshi Kazino In Saat Az Ghabl Sherkat Kardid", player)
			return
		end
	end

	local balance = item.currency == "gold" and (tonumber(goldSys:getPlayerGold(player)) or 0) or getPlayerMoney(player)
	if balance < item.price then
		sendPlayerMessage(item.currency == "gold" and "#ff4040Pool Gold Shoma Kafi Nist." or "#ff4040Pool Cash Shoma Kafi Nist.", player)
		return
	end

	-- Token dar lahze kharid sabt mishavad va hich vaght vared Inventory nemishavad.
	if itemID == 71 then
		local ticketOK = dbExec(getShopConnection(),
			"INSERT INTO "..TOKEN_TICKET_TABLE.." (account_id, player_name, period_start) VALUES (?, ?, ?)",
			accountID, getPlayerName(player), purchasePeriod)
		if not ticketOK then
			sendPlayerMessage("#ff4040Sabet kardan Token anjam nashod. Pool az hesab shoma kam nashod.", player)
			return
		end
		takePlayerMoney(player, item.price)
		-- Token haye ghadimi agar dar Inventory baqi mande bashand, hame pak mishavand.
		if clearTokenInventory(accountID) then
			inventory:RefreshPlayerInventoryFromDatabase(player)
		else
			bizDebug("[TOKEN] Could not clear legacy inventory tokens for account="..tostring(accountID))
		end
		sendPlayerMessage("Token Shoma Ba TAG ["..playerTag.."] Dar Ghore Keshi Kazino Sabt Shod.", player)
		bizDebug("[TOKEN] Entry saved account="..tostring(accountID).." tag="..playerTag.." period="..tostring(purchasePeriod))
		return
	end

	-- Camera mesle /gg mostaghiman be player dade mishavad; Inventory dar in kharid estefade nemishavad.
	if itemID == 76 then
		if not giveWeapon(player, 43, 10, true) then
			sendPlayerMessage("#ff4040Camera be shoma dade nashod. Pool az hesab shoma kam nashod.", player)
			return
		end
		takePlayerMoney(player, item.price)
		sendPlayerMessage("#79D6A5Camera Ba 10 Shot Ba Movafaghiat Baraye Shoma Faal Shod.", player)
		return
	end

	-- Inventory data is loaded asynchronously after login. On slower VPS hosts,
	-- the player can reach the shop before the first database read has completed.
	if not inventory:IsPlayerInventoryLoaded(player) then
		bizDebug("[SHOP] Purchase delayed/rejected because inventory is not loaded yet: player="..getPlayerName(player).." account="..tostring(accountID))
		sendPlayerMessage("#ffcc55[SHOP] Inventory Dar Hal Load Shodan Ast. Chand Lahze Dige Dobare Kharid Konid.", player)
		return
	end

	local freeSlot = inventory:GetPlayerFreeSlot(player, itemID)
	if not freeSlot or freeSlot < 1 then
		sendPlayerMessage("#ff4040Inventory Shoma Por Ast.", player)
		return
	end
	if not inventory:GivePlayerItem(player, itemID, 1, freeSlot) then
		sendPlayerMessage("#ff4040Ezafe Kardan Item Be Inventory Movafagh Nabood.", player)
		return
	end

	if item.currency == "gold" then
		goldSys:takePlayerGold(player, item.price)
	else
		takePlayerMoney(player, item.price)
	end

	sendPlayerMessage("#79D6A5Kharid #8DB8F5"..item.name.." #79D6A5Ba Gheymat #FFFFFF"..convertNumber(item.price).." "..string.upper(item.currency).." Movafagh Bod.", player)
end)

local IsBicycle = {
	[509] = true , [481] = true , [510] = true ,
}


sprayTimer = {}

createPickup(1025.11328125,-1032.4716796875,31.908157348633,3,1239,0)
createPickup(488.4306640625,-1732.5341796875,11.196106910706,3,1239,0)
createPickup(-2714.4072265625,217.4013671875,4.2899112701416,3,1239,0)
createPickup(-1904.521484375,275.804687,41.039070129395,3,1239,0) -- sana land
createPickup(2074.62109375,-1831.486328125,13.546875,3,1239,0)

createPickup(2393.3134765625,1481.955078125,10.8203125,3,1239,0)
createPickup(1965.9580078125,2162.5791015625,10.8203125,3,1239,0)
createPickup(-99.8720703125,1109.17578125,19.7421875,3,1239,0)

local BlipsTable = {
	{1025.11328125,-1032.4716796875,31.908157348633,63},
	{488.4306640625,-1732.5341796875,11.196106910706,63},
	{-2714.4072265625,217.4013671875,4.2899112701416,63},
	{-1906.3349609375,275.5234375,41.039070129395,63},
	{2074.62109375,-1831.486328125,13.546875,63},
	{1965.9580078125,2162.5791015625,10.8203125,63},
	{-99.8720703125,1109.17578125,19.7421875,63},
}
Blips = {}

function setupBlips()
	for i=1 , #BlipsTable do
	Blips[i] = createBlip( BlipsTable[i][1], BlipsTable[i][2], BlipsTable[i][3], BlipsTable[i][4], 0, 0, 0, 255 )
	setBlipVisibleDistance (Blips[i],200)
	end
end
setupBlips()

SprayPrice = 100


addCommandHandler("spray",function(thePlayer,cmd)
	local x,y,z = getElementPosition(thePlayer)
	if getDistanceBetweenPoints3D(x,y,z,1025.11328125,-1032.4716796875,31.908157348633) <= 7 then
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					local nID = 4
					local voroodi = 1000
					if getPlayerMoney(thePlayer) >= 1000 then
						if tonumber(Business[nID]["bOwner"]) >= 1 then
							local nowBox = tonumber(Business[nID]["bMoney"])
							local nextBox = tonumber(nowBox) + tonumber(voroodi)
							
							Business[nID]["bMoney"] = nextBox
							SetBusinessData(nID,"bMoney",nextBox)
						end
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,voroodi)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,488.4306640625,-1732.5341796875,11.196106910706) <= 7 then
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					local nID = 5
					local voroodi = 1000
					if getPlayerMoney(thePlayer) >= 1000 then
						if tonumber(Business[nID]["bOwner"]) >= 1 then
							local nowBox = tonumber(Business[nID]["bMoney"])
							local nextBox = tonumber(nowBox) + tonumber(voroodi)
							
							Business[nID]["bMoney"] = nextBox
							SetBusinessData(nID,"bMoney",nextBox)
						end
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,voroodi)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,2074.62109375,-1831.486328125,13.546875) <= 7 then
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					local nID = 14
					local voroodi = tonumber(Business[nID]["bEnter"])
					if getPlayerMoney(thePlayer) >= tonumber(Business[nID]["bEnter"]) then
						if tonumber(Business[nID]["bOwner"]) >= 1 then
							local nowBox = tonumber(Business[nID]["bMoney"])
							local nextBox = tonumber(nowBox) + tonumber(voroodi)
							
							Business[nID]["bMoney"] = nextBox
							SetBusinessData(nID,"bMoney",nextBox)
						end
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,voroodi)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,-2714.4072265625,217.4013671875,4.2899112701416,14) <= 7 then 
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					if getPlayerMoney(thePlayer) >= SprayPrice then
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,SprayPrice)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,2393.3134765625,1481.955078125,10.8203125,14) <= 7 then 
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					if getPlayerMoney(thePlayer) >= SprayPrice then
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,SprayPrice)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
		elseif getDistanceBetweenPoints3D(x,y,z,1965.9580078125,2162.5791015625,10.8203125,14) <= 7 then 
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					if getPlayerMoney(thePlayer) >= SprayPrice then
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,SprayPrice)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,-99.8720703125,1109.17578125,19.7421875,14) <= 7 then 
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					if getPlayerMoney(thePlayer) >= SprayPrice then
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,SprayPrice)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	elseif getDistanceBetweenPoints3D(x,y,z,-1904.521484375,275.804687,41.039070129395) <= 7 then -- Sana Land
		if isPedInVehicle(thePlayer) then
			local Veh = getPedOccupiedVehicle(thePlayer)
			if not sprayTimer[Veh] then
				local VehID = getElementModel(Veh)
				if not IsBicycle[VehID] then
					local nID = 9
					local voroodi = tonumber(Business[nID]["bEnter"])
					if getPlayerMoney(thePlayer) >= tonumber(Business[nID]["bEnter"]) then
						if tonumber(Business[nID]["bOwner"]) >= 1 then
							local nowBox = tonumber(Business[nID]["bMoney"])
							local nextBox = tonumber(nowBox) + tonumber(voroodi)
							
							Business[nID]["bMoney"] = nextBox
							SetBusinessData(nID,"bMoney",nextBox)
						end
						setElementAlpha(Veh,100)
						takePlayerMoney(thePlayer,voroodi)
						sprayTimer[Veh] = setTimer(function(thePlayer,Vehicle)
							if thePlayer then
								setElementAlpha(Vehicle,255)
								fixVehicle(Vehicle)
								
								sendPlayerMessage("#00FF00Khodro Tamir Shod!",thePlayer)
							end
							sprayTimer[Vehicle] = nil
						end,1500,1,thePlayer,Veh)
					else
						sendPlayerMessage("#fc3600[Error]:#FFFFFFPoole shoma Kafi Nemibashad!",thePlayer)
					end
				else
					sendPlayerMessage("#fc3600[Error]:#FFFFFFDocharkhe ro Nemishe Spray Kard!",thePlayer)
				end
			end
		else
			sendPlayerMessage("#fc3600[Error]:#FFFFFFBayad Savare Yek Khodro Bashid!",thePlayer)
		end
	end
end,false,false)


local gunshopMarker = createMarker(294.8935546875,-37.9775390625,1000.57,"cylinder",1.20,20,85,150,100)
setElementInterior(gunshopMarker,1)
setElementDimension(gunshopMarker,0)

addEventHandler("onMarkerHit",gunshopMarker,function(thePlayer,matchingDimension)
	if matchingDimension then
		if getElementType(thePlayer) == "player" then
			triggerClientEvent("showWeapons",thePlayer,thePlayer)
		end
	end
end)

addEventHandler("onMarkerLeave",gunshopMarker,function(thePlayer,matchingDimension)
	if matchingDimension then
		if getElementType(thePlayer) == "player" then
			triggerClientEvent("hideWeapons",thePlayer,thePlayer)
		end
	end
end)

DefaultAmmo = 100

addEvent("clientWantBuyGun",true)
addEventHandler("clientWantBuyGun",getRootElement(),function(thePlayer,ID,Price)
	local ID = tonumber(ID)
	local Price = tonumber(Price)
	if tonumber(getPlayerMoney(thePlayer)) >= Price then
		giveWeapon(thePlayer,ID,DefaultAmmo,true)
		takePlayerMoney(thePlayer,Price)
		sendPlayerMessage("#ffa700[Weapons]:#FFFFFF Shoma #ffa700"..getWeaponNameFromID(ID).."#FFFFFF Ba #ffa700"..DefaultAmmo.." Tir#FFFFFF Kharidari Kardid!",thePlayer)
		sendPlayerMessage("#ff0000- $"..convertNumber(Price).."",thePlayer)
	else
		exports["[GG]Notification"]:addNotification(thePlayer,"Poole Shoma Kafi Nemibashad!","error")
	end
end)

addCommandHandler("bizhelp",function(thePlayer,cmd)
	local adminLevel = tonumber(accSys:GetPlayerData(thePlayer,"pAdmin"))
	
	sendPlayerMessage("#00FF00[Business-Help]:#FFFFFF CMD: #00FF00/bizfee#FFFFFF Help:#00ff00 Taein Kardane Voroodie Biz!",thePlayer)
	sendPlayerMessage("#00FF00[Business-Help]:#FFFFFF CMD: #00FF00/bizlock#FFFFFF Help:#00ff00 Ghofl/Baz Kardane Biz!",thePlayer)
	sendPlayerMessage("#00FF00[Business-Help]:#FFFFFF CMD: #00FF00/bizforsell#FFFFFF Help:#00ff00 Taeine Gheymate Forooshe Biz!",thePlayer)
	sendPlayerMessage("#00FF00[Business-Help]:#FFFFFF CMD: #00FF00/bizwithdraw#FFFFFF Help:#00ff00 Bardashte Pool Az Cash Box'e Biz!",thePlayer)
	
	if adminLevel >= 10 then
		sendPlayerMessage("#FF0000[Business-Help]:#FFFFFF CMD: #FF0000/abizfee#FFFFFF Help:#FF0000 Taein Kardane Voroodie Biz!",thePlayer)
		sendPlayerMessage("#FF0000[Business-Help]:#FFFFFF CMD: #FF0000/abizlock#FFFFFF Help:#FF0000 Ghofl/Baz Kardane Biz!",thePlayer)
		sendPlayerMessage("#FF0000[Business-Help]:#FFFFFF CMD: #FF0000/abizforsell#FFFFFF Help:#FF0000 Taeine Gheymate Forooshe Biz!",thePlayer)
		sendPlayerMessage("#FF0000[Business-Help]:#FFFFFF CMD: #FF0000/abizwithdraw#FFFFFF Help:#FF0000 Bardashte Pool Az Cash Box'e Biz!",thePlayer)
		sendPlayerMessage("#FF0000[Business-Help]:#FFFFFF CMD: #FF0000/abizowner#FFFFFF Help:#FF0000 Bardashte Pool Az Cash Box'e Biz!",thePlayer)
	end
end)


addCommandHandler("rahnama",function(thePlayer,cmd,whattohelp)
	if whattohelp then
		local helpn = string.lower(whattohelp)
		if helpn == "helper" then
			if tonumber(accSys:GetPlayerData(thePlayer,"pHelper")) >= 1 then
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/hgoto#FFFFFF Help:#00ff00 Goto Kardan Be Player!",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/hback#FFFFFF Help:#00ff00 Bazgasht Be Makane Ghabli",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/hv#FFFFFF Help:#00ff00 Spawn Kardane Mashine Helperi!",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/dhv#FFFFFF Help:#00ff00 Delete Kardane Mashine Helperi!",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/hr#FFFFFF Help:#00ff00 Chat Kardan Ba Playeri Ke Helpesho Baz Kardid!",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/hc#FFFFFF Help:#00ff00 Chat Kardan Ba Helper Haye Digar!",thePlayer)
				sendPlayerMessage("#00FF00[Helper-Help]:#FFFFFF CMD: #00FF00/cmh#FFFFFF Help:#00ff00 Bastane Help!",thePlayer)
			else
				sendPlayerMessage("#FF0000Shoma Helper Nisti!",thePlayer)
			end
		elseif helpn == "leader" then
			if tonumber(accSys:GetPlayerData(thePlayer,"pFactionRank")) >= 6 then
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/lc#FFFFFF Help:#00ff00 Chat Kardan Ba Baghie Leadera!",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/rv#FFFFFF Help:#00ff00 Respawn Kardane Mashin Haye Faction",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/gov#FFFFFF Help:#00ff00 Ersale Government (Department)",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/fkick#FFFFFF Help:#00ff00 Kick Kardane Player Az Faction!",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/finvite#FFFFFF Help:#00ff00 Invite Kardane Player Be Faction!",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/fskin#FFFFFF Help:#00ff00 Taghire Skine Player Haye Faction!",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/setfrank#FFFFFF Help:#00ff00 Set Kardane Ranke Member Haye Faction!",thePlayer)
				sendPlayerMessage("#00FF00[Leader-Help]:#FFFFFF CMD: #00FF00/faction#FFFFFF Help:#00ff00 Panele Modiriate Faction!",thePlayer)
			else
				sendPlayerMessage("#FF0000Shoma Leader Nisti!",thePlayer)
			end
		elseif helpn == "clan" then
			if tonumber(accSys:GetPlayerData(thePlayer,"pClanRank")) >= 4 then
				sendPlayerMessage("#00FF00[Clan-Help]:#FFFFFF CMD: #00FF00/clan#FFFFFF Help:#00ff00 Panele Modiriat Clan!",thePlayer)
				sendPlayerMessage("#00FF00[Clan-Help]:#FFFFFF CMD: #00FF00/clanrv#FFFFFF Help:#00ff00 Respawn Kardane Mashin Haye Clan",thePlayer)
				sendPlayerMessage("#00FF00[Clan-Help]:#FFFFFF CMD: #00FF00/clankick#FFFFFF Help:#00ff00 Kick Kardane Player Az Clan!",thePlayer)
				sendPlayerMessage("#00FF00[Clan-Help]:#FFFFFF CMD: #00FF00/claninv#FFFFFF Help:#00ff00 Invite Kardane Player Be Clan!",thePlayer)
				sendPlayerMessage("#00FF00[Clan-Help]:#FFFFFF CMD: #00FF00/clanrank#FFFFFF Help:#00ff00 Set Kardane Ranke Member Haye Clan!",thePlayer)
			else
				sendPlayerMessage("#FF0000Shoma Leadere Clan Nisti!",thePlayer)
			end
		end
	else
		sendPlayerMessage("#cdcdcdBezan /rahnama <Helper-Leader-Clan>",thePlayer)
	end
end)

-- Admin CMDS

feeMin = 10
feeMax = 100

addCommandHandler("abizfee",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= feeMin and meqdar <= feeMax then
							Business[ID]["bEnter"] = 1000
							SetBusinessData(ID,"bEnter",1000)
							
							sendPlayerMessage("#00ff00Hazine Vorood Be Biz Ba Movafaghiat Be "..meqdar.." Set Shod!",thePlayer)
						else
							sendPlayerMessage("#ff0000Meghdare Fee Bayad Beyne "..feeMin.." ta "..feeMax.." Bashad!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /abizfee <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /abizfee <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Shoma Nemitooni Az In CMD Estefade Koni!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)

addCommandHandler("abizwithdraw",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= 1 then
							local boxcash = tonumber(Business[ID]["bMoney"])
							if boxcash >= meqdar then
								local nextcash = boxcash - meqdar
								Business[ID]["bMoney"] = nextcash
								SetBusinessData(ID,"bMoney",nextcash)
								
								givePlayerMoney(thePlayer,meqdar)
								
								sendPlayerMessage("#00ff00Shoma Az Biz $"..meqdar.." Pool Bardashtid!",thePlayer)
							else
								sendPlayerMessage("#FF0000In Meghdar Pool Dar Cash Box'e Biz Nist!",thePlayer)
							end
						else
							sendPlayerMessage("#ff0000Lotfan Yek Meghdare Dorost Pool Bardarid!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /abizwithdraw <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /abizwithdraw <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Shoma Nemitooni Az In CMD Estefade Koni!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


addCommandHandler("abizforsell",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				if meghdar then
					local meqdar = math.floor(tonumber(meghdar))
					if meqdar then
						if meqdar >= 0 then
							local state = tonumber(Business[ID]["bForSell"])
							if meqdar == 0 then
								if state >= 1 then
									Business[ID]["bForSell"] = 0
									SetBusinessData(ID,"bForSell",0)
									
									sendPlayerMessage("#00ff00Shoma In Biz ro Az Foroosh Bardashtid!",thePlayer)
								else
									sendPlayerMessage("#FF0000In Biz Baraye Foroosh Naboode!",thePlayer)
								end
							elseif meqdar >= 1 then
								if state >= 0 then
									local bizprice = tonumber(tonumber(Business[ID]["bPrice"]) * 55) / 100
									if meqdar >= bizprice then
										Business[ID]["bForSell"] = meqdar
										SetBusinessData(ID,"bForSell",meqdar)

										sendPlayerMessage("#00ff00[Done]:#FFFFFF Shoma In Biz ro Baraye Foroosh Gozashtid!",thePlayer)
										sendPlayerMessage("#00ff00Gheymat: #ffffff$"..meqdar.."",thePlayer)
									else
										sendPlayerMessage("#FF0000Shoma Ejazeye Forooshe Biz Be In Gheymat ra Nadarid!",thePlayer)
									end
								else
									sendPlayerMessage("#FF0000In Biz Baraye Foroosh Hast Alan!",thePlayer)
								end
							end
						else
							sendPlayerMessage("#ff0000Lotfan Yek Meghdare Dorost Vared Konid!",thePlayer)
						end
					else
						sendPlayerMessage("#cdcdcdBezan /abizforsell <Meghdar>",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /abizforsell <Meghdar>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Shoma Nemitooni Az In CMD Estefade Koni!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)

addCommandHandler("abizlock",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				local state = tonumber(Business[ID]["bLock"])
				if state == 1 then
					Business[ID]["bLock"] = 0
					SetBusinessData(ID,"bLock",0)
					
					sendPlayerMessage("#00FF00Biz Baz Shod!",thePlayer)
				else
					Business[ID]["bLock"] = 1
					SetBusinessData(ID,"bLock",1)
					
					sendPlayerMessage("#FF0000Biz Ghofl Shod!",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Shoma Nemitooni Az In CMD Estefade Koni!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


addCommandHandler("abizowner",function(thePlayer,cmd,target)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	        if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				if target then
					local taraf = miscSys:findPlayer(thePlayer,target)
					if taraf then
						local tarafID = tonumber(accSys:GetPlayerData(taraf,"pID"))
						SetBusinessData(ID,"bOwner",tonumber(accSys:GetPlayerData(taraf,"pID")))
						
						Business[ID]["bOwner"] = tonumber(accSys:GetPlayerData(taraf,"pID"))
						Business[ID]["bOwnerName"] = tostring(getPlayerName(taraf))
						
						Business[ID]["bLock"] = 0
						SetBusinessData(ID,"bLock",0)
						
						Business[ID]["bForSell"] = 0
						SetBusinessData(ID,"bForSell",0)
						
						Business[ID]["bEnter"] = 1000
						SetBusinessData(ID,"bEnter",1000)
						
						sendPlayerMessage("#00FF00In Business Be "..getPlayerName(thePlayer).." Dade Shod!",thePlayer)
					else
						SetBusinessData(ID,"bOwner",0)
						
						Business[ID]["bOwner"] = 0
						Business[ID]["bOwnerName"] = "Malek"
						
						Business[ID]["bLock"] = 0
						SetBusinessData(ID,"bLock",0)
						
						Business[ID]["bForSell"] = 0
						SetBusinessData(ID,"bForSell",0)
						
						Business[ID]["bEnter"] = 1000
						SetBusinessData(ID,"bEnter",1000)
						
						sendPlayerMessage("#00FF00In Business Dige Owner Nadare!",thePlayer)
					end
				else
					sendPlayerMessage("#cdcdcdBezan /abizowner <Partofname/ID>",thePlayer)
				end
			else
				sendPlayerMessage("#ff0000Shoma Nemitooni Az In CMD Estefade Koni!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)


addCommandHandler("abizcash",function(thePlayer,cmd,meghdar)
	if lastVisit[thePlayer] then
		local ID = tonumber(lastVisit[thePlayer])
		if Business[ID] then
			local myID = tonumber(accSys:GetPlayerData(thePlayer,"pID"))
	if accSys:GetPlayerData(thePlayer,"pAdmin") >= 10 then
				sendPlayerMessage("#00ff00Business Cash Box: $"..Business[ID]["bMoney"].."",thePlayer)
			else
				sendPlayerMessage("#ff0000Bayad Sahebe Business Bashid!",thePlayer)
			end
		else
			sendPlayerMessage("#FF0000Moshkeli Pish Oomade Lotfan /Report Bedid!",thePlayer)
		end
	else
		sendPlayerMessage("#FF0000Bayad Jeloye Business Bashid!",thePlayer)
	end
end)

local skinshopkeeper = createPed(29,204.853515625,-7.826171875,1001.2109375)
setElementRotation(skinshopkeeper,0,0,270)
setElementInterior(skinshopkeeper,5)
setElementData(skinshopkeeper,"PedGM",true)
setElementFrozen(skinshopkeeper,true)


addEventHandler("onElementClicked",skinshopkeeper,function(p1,p2,thePlayer)
	local x,y,z = getElementPosition(thePlayer)
	if getDistanceBetweenPoints3D(x,y,z,204.853515625,-7.826171875,1001.2109375) <= 15 and getElementInterior(thePlayer) == 5 then
		triggerClientEvent("toggleskinshop",thePlayer,thePlayer,true,tonumber(accSys:GetPlayerData(thePlayer,"pEpic")),tonumber(accSys:GetPlayerData(thePlayer,"pGender")))
		setElementPosition(thePlayer,204.853515625,-7.826171875,1015.2109375)
	end
end)

addEvent("buyskin",true)
addEventHandler("buyskin",getRootElement(),function(thePlayer,skinid)
	setCameraTarget(thePlayer,thePlayer)
	setElementPosition(thePlayer,211.03125,-8.087890625,1001.2109375)
	setElementRotation(thePlayer,0,0,90)
	setElementInterior(thePlayer,5)
	
	setElementModel(thePlayer,tonumber(skinid))
	accSys:SetPlayerData(thePlayer,"pSkin",tonumber(skinid))
	
	outputChatBox("#00ff00Shoma Ba Movafaghiat Skin ID "..tonumber(skinid).." Ra Kharidari Kardid",thePlayer,255,255,255,true)
end)

addEvent("cancelskin",true)
addEventHandler("cancelskin",getRootElement(),function(thePlayer)
	setCameraTarget(thePlayer,thePlayer)
	setElementPosition(thePlayer,211.03125,-8.087890625,1001.2109375)
	setElementRotation(thePlayer,0,0,90)
	setElementInterior(thePlayer,5)
end)


addEventHandler("onPlayerWasted",getRootElement(),function()
	triggerClientEvent("checkskinshop",source,source)
end)



function checkBizToFee(nID,nPrice)
	local ID = tonumber(nID)
	local Price = tonumber(nPrice)
	if tonumber(Business[ID]["bOwner"]) >= 1 then
		local nowBox = tonumber(Business[ID]["bMoney"])
		local nextBox = tonumber(nowBox) + tonumber(Price)
		
		Business[ID]["bMoney"] = nextBox
		SetBusinessData(ID,"bMoney",nextBox)
	end
end

---------------------------------------- Rob Biz ----------------------------------------
function RobBiz ()
local SafeBox1 = createObject(1829,-34.3,-57.55,1003,0,0,180)
local BoxMarker1 = createMarker(-34.3671875,-56.8544921875,1002.54687,"cylinder",1.1,0,255,0,50)
setElementInterior(SafeBox1,6)
setElementInterior(BoxMarker1,6)

addEventHandler("onMarkerHit",BoxMarker1,function(thePlayer)
	notfSys:addNotification(thePlayer,"Baraye Dozdi Az CMD /robbiz Estefade Konid","info")
	addCommandHandler("robbiz",function(thePlayer)
		if getPlayerWantedLevel(thePlayer) == 0 then
			setPedAnimation(thePlayer, 'bomber', 'bom_plant', -1)
			destroyElement(BoxMarker1)
			notfSys:addNotification(thePlayer,"Ta 1 Daghighe Digar Dozdi Tamam Mishavad","info")
			setPlayerWantedLevel(thePlayer,2)
			setTimer(function()
				setPedAnimation(thePlayer)
				local RandomMoney = math.random(40000,80000)
				givePlayerMoney(thePlayer,RandomMoney)
				notfSys:addNotification(thePlayer,"Shoma Dozdi Kardid Va "..RandomMoney.." Pool Daryaft Kardid","success")
				setTimer(function()
					RobBiz()
				end,60000,1)
			end,60000,1)
		else
			notfSys:addNotification(thePlayer,"Shoma Tahte Taghib Hastid","error")
		end
	end)
end)
end
RobBiz()
