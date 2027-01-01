adminSys = exports["[TOM]Staff"]
notfSys = exports["[TOM]Notification"]
coreSys = exports["[TOM]Core"]
miscSys = exports["[TOM]Core"]
facSys = exports["[TOM]Faction"]
tempElement = {}
addEvent("onPlayerLoggedIn",true)

-- Tables
-- VPS/XAMPP database settings are configured in this resource's meta.xml settings.
local dbHost = tostring(get("dbHost") or "127.0.0.1")
local dbUser = tostring(get("dbUser") or "root")
local dbPassword = tostring(get("dbPassword") or "")
local dbName = tostring(get("dbName") or "mysv")
local dbPort = tonumber(get("dbPort")) or 3306
Database = {dbHost, dbUser, dbPassword, dbName, dbPort}
MultiAccountSerials = {}
AccountsTable = {}
loggedIn = {}
loginSpamTimer = {}
playerID = {}
playerName = {}
wrongpass = {}
spamkick = {}

-- Temporary in-session player IDs: always allocate the lowest free positive number.
local function allocateSessionID(player)
    local used = {}
    for _, onlinePlayer in ipairs(getElementsByType("player")) do
        if onlinePlayer ~= player then
            local currentID = tonumber(getElementData(onlinePlayer, "sessionID"))
            if currentID and currentID > 0 then used[currentID] = true end
        end
    end
    local nextID = 1
    while used[nextID] do nextID = nextID + 1 end
    setElementData(player, "sessionID", nextID, true)
    return nextID
end

-- Defines
joinAllowed = false

addEventHandler("onResourceStart",resourceRoot,function(defaultResource)
	if defaultResource == getThisResource() then
		Connection = dbConnect(
            "mysql",
            "dbname=" .. Database[4] .. ";host=" .. Database[1] .. ";port=" .. Database[5] .. ";charset=utf8",
            Database[2],
            Database[3],
            "share=1;autoreconnect=1;tag=Accounts"
        )
		if Connection then
			joinAllowed = true
			print("(( Database Connect Shod ))")

            -- Enforce startup order: Accounts initializes first, then starts
            -- the client loading overlay before any login page is allowed.
            local loadScreenResource = getResourceFromName("[TOM]LoadScreen")
            if loadScreenResource and getResourceState(loadScreenResource) ~= "running"
                and getResourceState(loadScreenResource) ~= "starting" then
                local started = startResource(loadScreenResource)
                outputDebugString("[Accounts] Starting [TOM]LoadScreen after Accounts: " .. tostring(started), started and 3 or 1)
            elseif not loadScreenResource then
                outputDebugString("[Accounts] [TOM]LoadScreen resource was not found.", 1)
            end

			-- Resource restarts must never disconnect connected players.
			-- Rebuild temporary session state and return authenticated players to login.
			for _, onlinePlayer in ipairs(getElementsByType("player")) do
				loggedIn[onlinePlayer] = nil
				setElementData(onlinePlayer, "loggedIn", false, true)
				setElementData(onlinePlayer, "toronto:accountsRestartKick", false, true)
				setElementData(onlinePlayer, "sessionID", false, true)
				setElementFrozen(onlinePlayer, false)
				allocateSessionID(onlinePlayer)
			end
		else
			joinAllowed = false
			cancelEvent(true,"<< Database Can Not Connect >>")
		end
	end
end)

addEventHandler("onPlayerConnect",getRootElement(),function()
	if joinAllowed == false then
		cancelEvent(true,"Server is Loading!")
	end
end)

-- Signal account clients only after the server's resource-start queue has gone quiet.
-- Every later resource start restarts the quiet window, so dependent resources get time
-- to finish initializing before the login interface is allowed to appear.
local serverReady = false
local serverReadyTimer = nil
-- Do not infer completion from a short quiet window: Startup deliberately
-- starts resources in several batches separated by 10-second timers.
local startupSequenceComplete = getElementData(root, "toronto:startupComplete") == true

local function scheduleServerReady()
    if serverReady or not startupSequenceComplete then return end
    if isTimer(serverReadyTimer) then killTimer(serverReadyTimer) end
    serverReadyTimer = setTimer(function()
        serverReadyTimer = nil
        if not startupSequenceComplete then return end
        if not Connection or not joinAllowed then
            scheduleServerReady()
            return
        end
        serverReady = true
        outputDebugString("[Accounts] Startup sequence completed and resources settled; releasing login screens.", 3)
        triggerClientEvent(root, "accounts:serverReady", resourceRoot)
    end, 3000, 1)
end

-- Startup owns the authoritative begin/complete signal. This also handles a
-- Startup resource restart while Accounts is already running.
addEventHandler("onElementDataChange", root, function(dataName)
    if source ~= root or dataName ~= "toronto:startupComplete" then return end
    startupSequenceComplete = getElementData(root, "toronto:startupComplete") == true
    if not startupSequenceComplete then
        serverReady = false
        if isTimer(serverReadyTimer) then killTimer(serverReadyTimer); serverReadyTimer = nil end
        outputDebugString("[Accounts] Startup sequence began; login remains blocked.", 3)
    else
        outputDebugString("[Accounts] Startup sequence reported complete; waiting for final resource settle.", 3)
        scheduleServerReady()
    end
end)

addEventHandler("onResourceStart", root, function()
    -- A late-starting resource invalidates the previous settled state.
    serverReady = false
    scheduleServerReady()
end)
addEventHandler("onResourceStop", root, function()
    serverReady = false
    scheduleServerReady()
end)
addEventHandler("onPlayerJoin", root, function()
    local joiningPlayer = source
    if serverReady then
        setTimer(function(player)
            if isElement(player) and serverReady then
                triggerClientEvent(player, "accounts:serverReady", resourceRoot)
            end
        end, 750, 1, joiningPlayer)
    end
end)

-- Clients retry this request after finishing their file transfer. This prevents
-- the readiness signal from being lost if the client resource/CEF starts later.
addEvent("accounts:requestServerReady", true)
addEventHandler("accounts:requestServerReady", root, function()
    if not client then return end
    if serverReady and Connection and joinAllowed then
        triggerClientEvent(client, "accounts:serverReady", resourceRoot)
    end
end)


function getMySQLC()
	if Connection then
		return Connection
	end
end


function OnPlayerLogin(thePlayer,username, password, checkbox)
	if not isElement(thePlayer) or type(username) ~= "string" or type(password) ~= "string" then return end
	if not getMySQLC() then
		notfSys:addNotification(thePlayer,"Database Vasl Nist. Lotfan Be Modir Etela Dahid.","error")
		return
	end
	if not loginSpamTimer[thePlayer] then
		if #username >= 1 then
			if #password >= 1 then
				dbQuery(onLoginStepTwo, {username, password, checkbox, thePlayer}, getMySQLC(), "SELECT * FROM `accounts` WHERE `pName` = ? LIMIT 1", username)
				loginSpamTimer[thePlayer] = setTimer(function(thePlayer)
					loginSpamTimer[thePlayer] = nil
				end,2000,1,thePlayer)
			else
				notfSys:addNotification(thePlayer,"Lotfan Password Ra Vared Konid","info")
			end
		else
			notfSys:addNotification(thePlayer,"Lotfan Username Ra Vared Konid","info")
		end
	end
end
addEvent("accounts:onLogin",true)
addEventHandler("accounts:onLogin",getRootElement(),function(target, username, password, checkbox)
    if not client or target ~= client then return end
    OnPlayerLogin(client, username, password, checkbox)
end)


function isValidMail( mail )
    assert( type( mail ) == "string", "Bad argument @ isValidMail [string expected, got " .. tostring( mail ) .. "]" )
    return mail:match( "[A-Za-z0-9%.%%%+%-]+@[A-Za-z0-9%.%%%+%-]+%.%w%w%w?%w?" ) ~= nil
end

function OnPlayerRegister(thePlayer,username, password, email)
	if not isElement(thePlayer) or type(username) ~= "string" or type(password) ~= "string" or type(email) ~= "string" then return end
	if not getMySQLC() then
		notfSys:addNotification(thePlayer,"Database Vasl Nist. Lotfan Be Modir Etela Dahid.","error")
		return
	end
	if not string.find(string.lower(username)," ") then
		if #username >= 1 then
			if #password >= 1 and not string.find(string.lower(password)," ") then
				if #email >= 1 and isValidMail(email) then
					if not IsMultiMail(email) then
						if IsMultiAccount(getPlayerSerial(thePlayer)) then
							if MultiAccountSerials[getPlayerSerial(thePlayer)] then
								dbQuery(function (qh)
									local res = dbPoll(qh, 0) or {}
									if type(res[1]) ~= "nil" then
										exports["[TOM]Notification"]:addNotification(thePlayer, "In Account Dar Server Vojood Darad" , 'error')
										return
									else
										local RegQuery = dbExec(getMySQLC(), "INSERT INTO `accounts` (`pName`,`pPassword`,`pEmail`,`pSkin`,`pRegisterDate`,`pLevel`,`pSpawn`,`pSerial`,`pTemp`,`pMoney`) VALUES (?,?,?, ?,NOW(),?,?,?,?,?)",username,password,email,309,1,1,getPlayerSerial(thePlayer),0,50000)
										if RegQuery then
										notfSys:addNotification(thePlayer,"Accounte Shoma Sakhte Shod!","success")
									else
										notfSys:addNotification(thePlayer,"Sakht Account Movafagh Nashod. Database Ra Check Konid.","error")
									end
									end
								end, getMySQLC(), "SELECT `pID` FROM `accounts` WHERE `pName`=?", username)
							else
								exports["[TOM]Notification"]:addNotification(thePlayer, "Bishtar Az 1 Account Nemitavanid Besazid!" , 'error')
							end
						else
							dbQuery(function (qh)
								local res = dbPoll(qh, 0) or {}
								if type(res[1]) ~= "nil" then
									exports["[TOM]Notification"]:addNotification(thePlayer, "In Account Dar Server Vojood Darad" , 'error')
									return
								else
									local RegQuery = dbExec(getMySQLC(), "INSERT INTO `accounts` (`pName`,`pPassword`,`pEmail`,`pSkin`,`pRegisterDate`,`pLevel`,`pSpawn`,`pSerial`,`pTemp`,`pMoney`) VALUES (?,?,?, ?,NOW(),?,?,?,?,?)",username,password,email,309,1,1,getPlayerSerial(thePlayer),0,50000)
									if RegQuery then
									notfSys:addNotification(thePlayer,"Account Shoma Ba Movafaghiat Sakhte Shod!","success")
								else
									notfSys:addNotification(thePlayer,"Sakht Account Movafagh Nashod. Database Ra Check Konid.","error")
								end
								end
							end, getMySQLC(), "SELECT `pID` FROM `accounts` WHERE `pName`=?", username)
						end
					else
						notfSys:addNotification(thePlayer,"In Email Az Ghabl Dar Server Vojood Darad!","error")
					end
				else
					notfSys:addNotification(thePlayer, "Lotfan Email Khod Ra Vared Konid!" , "error")
				end
			else
				notfSys:addNotification(thePlayer, "Lotfan Yek Passworde Sahih Vared Konid" , "error")
			end
		else
			notfSys:addNotification(thePlayer, "Username Ra Vared Konid" , "error")
		end
	else
		notfSys:addNotification(thePlayer, "Lotfan Yek Username Sahih Vared Konid" , "error")
	end
end
addEvent("accounts:onRegister",true)
addEventHandler("accounts:onRegister",getRootElement(),function(target, username, password, email, rules)
    if not client or target ~= client then return end
    if rules ~= true and rules ~= 1 and rules ~= "1" then return end
    OnPlayerRegister(client, username, password, email)
end)


-- A matching player name only means the account is online when it belongs
-- to a different player who is currently authenticated. After an Accounts
-- resource restart, the same player's GTA nickname remains unchanged while
-- their session is deliberately cleared; that must not block their own login.
function IsMultiName(Name, requester)
	local wantedName = string.lower(tostring(Name or ""))
	for _, allplayers in ipairs(getElementsByType("player")) do
		if allplayers ~= requester
			and getElementData(allplayers, "loggedIn") == true
			and string.lower(getPlayerName(allplayers)) == wantedName then
			return true
		end
	end
	return false
end

function IsAccountSerialLocked(AccountName)
	local query = dbQuery(getMySQLC(), "SELECT `pSerialLock` FROM `accounts` WHERE `pName` = ? LIMIT 1", AccountName)
	if not query then return false end
	local rows = dbPoll(query, 500)
	dbFree(query)
	return rows and rows[1] and tonumber(rows[1]["pSerialLock"]) == 1 or false
end

function IsMultiMail(Mail)
	local query = dbQuery(getMySQLC(), "SELECT `pID` FROM `accounts` WHERE LOWER(`pEmail`) = LOWER(?) LIMIT 1", Mail)
	if not query then return false end
	local rows = dbPoll(query, 500)
	dbFree(query)
	return rows and rows[1] ~= nil or false
end

function getAccountSerialFromName(AccountName)
	local query = dbQuery(getMySQLC(), "SELECT `pSerial` FROM `accounts` WHERE `pName` = ? LIMIT 1", AccountName)
	if not query then return false end
	local rows = dbPoll(query, 500)
	dbFree(query)
	return rows and rows[1] and rows[1]["pSerial"] or false
end

function IsMultiAccount(DefinedSerial)
	local query = dbQuery(getMySQLC(), "SELECT `pID` FROM `accounts` WHERE `pSerial` = ? LIMIT 1", DefinedSerial)
	if not query then return false end
	local rows = dbPoll(query, 500)
	dbFree(query)
	return rows and rows[1] ~= nil or false
end

function onLoginStepTwo(qh,Username,Password,Checkbox,thePlayer)
	local res = dbPoll(qh, 0) or {}
	if type(res[1]) ~= "nil" then
		if not IsMultiName(Username, thePlayer) then
			if IsAccountSerialLocked(Username) then
				if getAccountSerialFromName(Username) == getPlayerSerial(thePlayer) then
					onLoginStepThree(res,Username,Password,Checkbox,thePlayer)
				else
					notfSys:addNotification(thePlayer,"In Account Serial Lock Shode va Seriale Shoma Ba Account Motabeghat Nadarad","error")
				end
			else
				onLoginStepThree(res,Username,Password,Checkbox,thePlayer)
			end
		else
			notfSys:addNotification(thePlayer,"In Account Online Mibashad","error")
		end
	else
		notfSys:addNotification(thePlayer,"In Account Dar Server Vojood Nadarad!","error")
	end
end

function onLoginStepThree(res,user,pass,checkbox,thePlayer)
	if type(res) ~= "table" or not res[1] then
		notfSys:addNotification(thePlayer,"Account Dar Database Peyda Nashod!","error")
		return
	end
	if pass == res[1]["pPassword"] then
		if loggedIn[thePlayer] ~= true then
			local dbName = res[1]["pName"]
			local NameCheck = tostring(res[1]["pName"])
			local ID = tonumber(res[1]["pID"])
			wrongpass[thePlayer] = 0
			setPlayerName(thePlayer, dbName)
			playerID[thePlayer] = tonumber(ID)
			-- Keep the database account ID private for internal systems; expose only a reusable session ID.
			setElementData(thePlayer, "ID", tonumber(ID), true)
			local sessionID = tonumber(getElementData(thePlayer, "sessionID")) or allocateSessionID(thePlayer)
			setPlayerNametagText(thePlayer, getPlayerName(thePlayer) .. " [" .. tostring(sessionID) .. "]")
			playerName[thePlayer] = tostring(NameCheck)
			AccountsTable[tonumber(ID)] = {}
			for column, value in pairs(res[1]) do
				AccountsTable[tonumber(ID)][column] = value
			end
			
			local isPlayerAnAdmin = nil
			local account = getAccount ( dbName, pass )
			if ( account ~= false ) then 
				logIn ( thePlayer, account, pass )
				local clientAccountName = getAccountName( getPlayerAccount( thePlayer ) )
				if not isObjectInACLGroup ( "user." .. clientAccountName, aclGetGroup ( "Admin" ) ) then
					logOut(thePlayer)
				end
			end
			loggedIn[thePlayer] = true
			AccountsTable[tonumber(ID)]["Player"] = thePlayer
			setPlayerWantedLevel(thePlayer, AccountsTable[tonumber(ID)]["pWanted"])
			setPlayerMoney(thePlayer, AccountsTable[tonumber(ID)]["pMoney"])
			setPedStat (thePlayer, 78, tonumber(res[1]["pSkill31"]))
			setPedStat (thePlayer, 77, tonumber(res[1]["pSkill30"]))
			setPedStat (thePlayer, 71, tonumber(res[1]["pSkill24"]))
			setPedStat (thePlayer, 72, tonumber(res[1]["pSkill25"]))
			--setPedStat (thePlayer, 74, tonumber(res[1]["pSpasSkill"]))
			setPedStat (thePlayer, 69, tonumber(res[1]["pSkill22"]))
			--setPedStat (thePlayer, 70, tonumber(res[1]["pSpistolSkill"]))
			setPedStat (thePlayer, 79, tonumber(res[1]["pSkill33"]))
			setPedStat (thePlayer, 73, tonumber(res[1]["pSkill26"]))
			setPedStat (thePlayer, 75, tonumber(res[1]["pSkill32"]))
			setPedStat (thePlayer, 76, tonumber(res[1]["pSkill29"]))
			
			-- Complete account/session setup first. Spawn is deferred until every
			-- onPlayerLoggedIn handler has finished, so another resource cannot
			-- overwrite the login camera or move the player before the spawn.
			setElementData(thePlayer, "levelPlayer", tonumber(AccountsTable[tonumber(ID)]["pLevel"]))
			dbExec(getMySQLC(), "UPDATE `accounts` SET `pLastLogin` = NOW(), `pIp` = ? WHERE `pName` = ?", getPlayerIP(thePlayer), dbName)

			triggerClientEvent(thePlayer, "onClientPlayerLoginX", resourceRoot)
			if checkbox == true or checkbox == 1 or checkbox == "1" then
				triggerClientEvent(thePlayer, "useLoginFile", resourceRoot, "set", user, pass)
			else
				triggerClientEvent(thePlayer, "useLoginFile", resourceRoot, "remove", user, pass)
			end

			setElementData(thePlayer, "loggedIn", true)

			for i = 1, 20 do outputChatBox(" ", thePlayer) end

			local adminRank = tonumber(GetPlayerData(thePlayer, "pAdmin")) or 0
			local helperRank = tonumber(GetPlayerData(thePlayer, "pHelper")) or 0
			if adminRank >= 1 then
				outputChatBox("#8068c1** Admin Rank " .. adminRank .. " #ffffff(( " .. getPlayerName(thePlayer) .. " ))#00ff00 , Be Game Server TORONTO - Staff Khosh Omadi! **", thePlayer, 255, 255, 255, true)
			elseif helperRank >= 1 then
				outputChatBox("##0a7761** Helper #ffffff(( " .. getPlayerName(thePlayer) .. " ))#00ff00 , Be Game Server TORONTO - Staff Khosh Omadi! **", thePlayer, 255, 255, 255, true)
			elseif tonumber(GetPlayerData(thePlayer, "pInfo")) >= 1 then
				outputChatBox("#ff0000** Playere Aziz #ffffff(( " .. getPlayerName(thePlayer) .. " ))#00ff00 , Be Game Server TORONTO - Staff Khosh Omadi! **", thePlayer, 255, 255, 255, true)
			end

			if tonumber(GetPlayerData(thePlayer, "pInfo")) >= 1 then
				local Hour = getRealTime().hour
				if Hour >= 6 and Hour <= 18 then
					outputChatBox("#00ff00** Roze Khobi Dashte Bashid! **", thePlayer, 255, 255, 255, true)
				else
					outputChatBox("#00ff00** Shabe Khobi Dashte Bashid! **", thePlayer, 255, 255, 255, true)
				end
				if tonumber(GetPlayerData(thePlayer, "pColorDays")) <= 0 then
					SetPlayerData(thePlayer, "pColor", "#FFFFFF")
				end
			else
				fadeCamera(thePlayer, false, 1.00)
				exports["[TOM]Register"]:OpenRegisterMenu(thePlayer)
				exports["[TOM]Notification"]:addNotification(thePlayer, "Lotfan Etela'ate Khod ra Vared Konid!", "info")
			end

			CheckInventory(thePlayer)
			triggerEvent("onPlayerLoggedIn", thePlayer, thePlayer)

			-- Keep the camera black during the short hand-off so clients never see
			-- the default sky camera while the character is waiting to spawn.
			fadeCamera(thePlayer, false, 0)
			setElementFrozen(thePlayer, true)

			-- Prepare the login transition after all login listeners have run.
			setElementInterior(thePlayer, 0)
			setElementDimension(thePlayer, 0)

			tempElement[thePlayer] = createColSphere(Vector3(getElementPosition(thePlayer)), 20)
			if isElement(tempElement[thePlayer]) then
				attachElements(tempElement[thePlayer], thePlayer)
				setElementData(thePlayer, "chatCol", tempElement[thePlayer])
			end
			triggerClientEvent("showWelcomeScreen", thePlayer)

			-- Finalize the actual spawn slightly later than the login event.
			-- This prevents other resources' login handlers from leaving the
			-- player attached to the sky camera after a successful authentication.
			setTimer(function(player, accountID, accountName)
				if not isElement(player) or loggedIn[player] ~= true then return end

				local coreResource = getResourceFromName("[TOM]Core")
				local spawnOK = false
				if coreResource and getResourceState(coreResource) == "running" then
					local callOK, result = pcall(function()
						return exports["[TOM]Core"]:SpawnThatPlayer(player)
					end)
					spawnOK = callOK and result == true
					if not callOK then
						outputDebugString("[Accounts] Core spawn export error for " .. tostring(accountName) .. ": " .. tostring(result), 1)
					end
				else
					outputDebugString("[Accounts] [TOM]Core is not running; using emergency spawn for " .. tostring(accountName), 1)
				end

				if not spawnOK then
					local account = AccountsTable[tonumber(accountID)]
					local skin = tonumber(account and account["pSkin"]) or 0
					if skin < 0 or skin > 312 then skin = 0 end
					spawnOK = spawnPlayer(player, 1284.7275, -1329.3115, 13.5458, 90, skin, 0, 0) == true
					if spawnOK then
						setElementRotation(player, 0, 0, 90, "default", true)
						setElementDimension(player, 0)
						setElementInterior(player, 0)
						outputDebugString("[Accounts] Emergency ground spawn used for " .. tostring(accountName), 2)
					end
				end

				if spawnOK and isElement(player) then
					setElementAlpha(player, 255)
					setElementFrozen(player, false)
					fadeCamera(player, true, 0.5)
					setCameraTarget(player, player)
					outputDebugString("[Accounts] Login spawn finalized for " .. tostring(accountName)
						.. " at " .. table.concat({getElementPosition(player)}, ",")
						.. " / interior " .. tostring(getElementInterior(player))
						.. " / dimension " .. tostring(getElementDimension(player)), 3)
				else
					outputDebugString("[Accounts] CRITICAL: spawn failed for " .. tostring(accountName), 1)
				end
			end, 250, 1, thePlayer, ID, dbName)
		end
	else
		if not spamkick[thePlayer] then
			wrongpass[thePlayer] = wrongpass[thePlayer] + 1
			
			
			notfSys:addNotification(thePlayer,"Passworde Eshtebah, Ekhtar: "..wrongpass[thePlayer].."/5","error")
			
			if wrongpass[thePlayer] >= 5 then
				kickPlayer(thePlayer,"Tanya","Vared Kardane Passworde Eshtebah Bish Az Hade Mojaz (5/5)")
			end
			
			spamkick[thePlayer] = setTimer(function(thePlayer)
				spamkick[thePlayer] = nil
			end,1000,1,thePlayer)
		end
	end
end


function SetPlayerDataOffline(IDPlayer,data,value)
	data = tostring(data or "")
	IDPlayer = tonumber(IDPlayer)
	if not IDPlayer or not data:match("^[%w_]+$") or not getMySQLC() then
		return false
	end
	return dbExec(getMySQLC(),
		"UPDATE `accounts` SET `" .. data .. "` = ? WHERE `pID` = ?",
		value, IDPlayer)
end

function GetPlayerDataOffline(pID,data)
	pID = tonumber(pID)
	data = tostring(data or "")
	if not pID or not data:match("^[%w_]+$") or not getMySQLC() then
		return false
	end
	local query = dbQuery(getMySQLC(),"SELECT * FROM `accounts` WHERE `pID` = ? LIMIT 1",pID)
	if not query then return false end
	local result = dbPoll(query,500)
	if result and result[1] and result[1][data] ~= nil then
		return result[1][data]
	end
	return false
end

-- Refresh a newly-added account column when a player was already logged in
-- while a database migration was applied. Existing cached fields remain DB-free.
local function refreshCachedAccountField(account, Data)
	if type(account) ~= "table" or type(Data) ~= "string"
		or not Data:match("^[%w_]+$") or not getMySQLC() then
		return false
	end
	local accountID = tonumber(account["pID"])
	if not accountID then return false end
	local query = dbQuery(getMySQLC(),
		"SELECT `" .. Data .. "` FROM `accounts` WHERE `pID` = ? LIMIT 1",
		accountID)
	if not query then return false end
	local rows = dbPoll(query, 500)
	dbFree(query)
	if rows and rows[1] and rows[1][Data] ~= nil then
		account[Data] = rows[1][Data]
		return true
	end
	return false
end

-- Resolve the logged-in account from the live cache. If a resource restart or
-- an early login callback left the cache empty, rebuild it from the account ID
-- published on the player instead of returning nil for every account field.
local function getPlayerAccountCache(Player)
	local accountID = tonumber(playerID[Player]) or tonumber(getElementData(Player, "ID"))
	if not accountID then return false end

	local account = AccountsTable[accountID]
	if not account and getMySQLC() then
		local query = dbQuery(getMySQLC(),
			"SELECT * FROM `accounts` WHERE `pID` = ? LIMIT 1", accountID)
		if query then
			local rows = dbPoll(query, 500)
			dbFree(query)
			if rows and rows[1] then
				account = rows[1]
				account["Player"] = Player
				AccountsTable[accountID] = account
				playerID[Player] = accountID
			end
		end
	end
	return account or false
end

function GetPlayerData(Player,Data)
	if not Player or not isElement(Player) or getElementType(Player) ~= "player"
		or getElementData(Player,"loggedIn") ~= true then
		return false
	end
	Data = tostring(Data or "")
	if not Data:match("^[%w_]+$") then return false end
	local account = getPlayerAccountCache(Player)
	if not account then return false end
	if account[Data] == nil and not refreshCachedAccountField(account, Data) then
		return false
	end
	return account[Data]
end

function SetPlayerData(Player,Data,Value)
	if not Player or not isElement(Player) or getElementType(Player) ~= "player"
		or getElementData(Player,"loggedIn") ~= true then
		return false
	end
	Data = tostring(Data or "")
	if not Data:match("^[%w_]+$") then return false end

	local account = getPlayerAccountCache(Player)
	if not account then return false end
	if account[Data] == nil and not refreshCachedAccountField(account, Data) then
		return false
	end

	local accountID = tonumber(account["pID"])
	local connection = getMySQLC()
	if not accountID or not connection then return false end
	if not dbExec(connection,
		"UPDATE `accounts` SET `" .. Data .. "` = ? WHERE `pID` = ?",
		Value, accountID) then
		return false
	end
	account[Data] = Value
	return true
end

-- Guest System

LastID = 5

function changeNickIsNotAllowed(o,nnn)
	if nnn then
		exports["[TOM]Log"]:newLog("Player "..getPlayerName(source).." Attempted To Change Nickname (Serial: "..getPlayerSerial(source)..") (Nick: "..nnn..")","change_nick")
	end
	cancelEvent()
end
addEventHandler("onPlayerChangeNick",getRootElement(),changeNickIsNotAllowed)

local ids = {}

local pendingJoinWelcome = {}

addEvent("accounts:loadingScreenReady", true)
addEventHandler("accounts:loadingScreenReady", root, function()
    if not client or not pendingJoinWelcome[client] then return end

    -- The CEF loading page has completed its Lua/JavaScript handshake, but
    -- Chromium needs a short paint interval before it is visibly on screen.
    -- Defer join notifications so they never appear ahead of the loading UI.
    local joiningPlayer = client
    pendingJoinWelcome[joiningPlayer] = nil
    setTimer(function(player)
        if not isElement(player) then return end
        exports["[TOM]Notification"]:addNotification(player, "Welcome To TORONTO MTA !", "info")
        outputChatBox("Welcome To TORONTO : Roleplay Server", player, 255, 255, 255)
        outputChatBox("#5c071aLoading Game, Please Wait ...", player, 255, 255, 255, true)
    end, 1000, 1, joiningPlayer)
end)

addEventHandler("onPlayerJoin", root, function()
    allocateSessionID(source)
    SyncGuestForPlayer(source)
    pendingJoinWelcome[source] = true
    wrongpass[source] = 0
end)

addEventHandler("onPlayerQuit", root, function()
    pendingJoinWelcome[source] = nil
end)

function SyncGuestForPlayer(player)
	for i=1,10000 do 
        if not ids[i] then 
			ids[i] = player
            setPlayerName(player,"TORONTOPlayer-"..i.."")
			setElementData(player, "levelPlayer", "N/A")
            break 
        end
    end 
end

-- Migrate guests who were already connected before the TORONTOPlayer rename.
-- Restarting this resource must update their visible TAB nickname as well.
addEventHandler("onResourceStart", resourceRoot, function()
    for _, player in ipairs(getElementsByType("player")) do
        if getElementData(player, "loggedIn") ~= true then
            local currentName = getPlayerName(player)
            local oldSuffix = type(currentName) == "string" and currentName:match("^4LMPlayer%-(.+)$")
            if oldSuffix then
                setPlayerName(player, "TORONTOPlayer-" .. oldSuffix)
            end
        end
    end
end)
-- Functions


quittimer = {}

addEventHandler("onPlayerQuit",getRootElement(),function(quitType)
	if getElementData(source,"loggedIn") == true then
		if tonumber(GetPlayerData(source,"pJail")) >= 1 then
			local jailtime = getElementData(source,"jtime")
			if jailtime and tonumber(jailtime) then
				SetPlayerData(source,"pJailTime",tonumber(jailtime))
			end
		end
	end
	
	if getElementData(source,"loggedIn") == true then
		for index,allveh in ipairs(getElementsByType("vehicle")) do
			if getElementData(allveh,"owner") and tonumber(getElementData(allveh,"owner")) == tonumber(GetPlayerData(source,"pID")) then
				destroyElement(allveh)
			end
		end
		
		local referralID = tonumber(GetPlayerData(source,"pID"))
		if referralID then
			-- Only inspect sessions that already existed when this player quit.
			-- A fast reconnect must not be mistaken for a stale duplicate and kicked.
			local duplicateCandidates = {}
			for _, onlinePlayer in ipairs(getElementsByType("player")) do
				if playerID[onlinePlayer] and tonumber(playerID[onlinePlayer]) == referralID then
					duplicateCandidates[#duplicateCandidates + 1] = onlinePlayer
				end
			end
			if isTimer(quittimer[referralID]) then killTimer(quittimer[referralID]) end
			quittimer[referralID] = setTimer(function(accountID, candidates)
				for _, candidate in ipairs(candidates) do
					if isElement(candidate) and playerID[candidate]
						and tonumber(playerID[candidate]) == tonumber(accountID) then
						kickPlayer(candidate, "Account-Defender", "Lotfan Dobare Vared Shavid!")
					end
				end
				if AccountsTable[tonumber(accountID)] then
					AccountsTable[tonumber(accountID)] = nil
				end
				quittimer[tonumber(accountID)] = nil
			end, 3000, 1, referralID, duplicateCandidates)
		end
	end
end)


function CheckInventory(thePlayer)
	local InventoryQuery = dbQuery(getMySQLC(), "SELECT * FROM inventory;")
	local result, numrows = dbPoll(InventoryQuery, 500)
	if (result and numrows > 0) then
		for index, row in pairs(result) do
			if tonumber(row["InvOwner"]) == tonumber(GetPlayerData(thePlayer,"pID")) then
				dbFree(InventoryQuery)
				return true
			end
		end
	end
	dbFree(InventoryQuery)
	local InventoryCreation = dbQuery(getMySQLC(), "INSERT INTO `inventory` SET `InvOwner` = ?", GetPlayerData(thePlayer,"pID"))
	dbFree(InventoryCreation)
end

capsultimer = {}
bandagetimer = {}
approvaltimer = {}
repairtimer = {}
refilltimer = {}
--[[
addCommandHandler("capsul",function(thePlayer,cmd,target)
	if tonumber(GetPlayerData(thePlayer,"pFaction")) == 5 and tonumber(GetPlayerData(thePlayer,"pFactionRank")) >= 2 then
		if target then
			local taraf = miscSys:findPlayer(thePlayer,target)
			if taraf then
				local FreeSlot = exports["[TOM]Inventory"]:GetPlayerFreeSlot(taraf,29)
				if FreeSlot >= 1 then
					if not capsultimer[tonumber(GetPlayerData(thePlayer,"pID"))] then
						exports["[TOM]Inventory"]:GivePlayerItem(taraf,29,1,FreeSlot)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Capsul Be "..getPlayerName(taraf).." Dadid!",thePlayer)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Capsul Az "..getPlayerName(taraf).." Daryaft Kardid!",taraf)
						
					
						capsultimer[tonumber(GetPlayerData(thePlayer,"pID"))] = setTimer(function(Ref)
							capsultimer[Ref] = nil
						end,7500000,1,tonumber(GetPlayerData(thePlayer,"pID")))
					else
						outputChatBox("#FF0000[Error]:#FFFFFF Shoma Be Tazegi Capsul Dadid, Saboor Bashid!",thePlayer)
					end
				else
					outputChatBox("#FF0000In Player Fazaye Kafi Dar Inventory(F2) Nadare!",thePlayer)
				end
			end
		else
			outputChatBox("#cdcdcdSyntax: /capsul <PartOfName/ID>",thePlayer)
		end
	else
		outputChatBox("#FF0000Shoma Nemitooni Az In Cmd Estefade Koni!",thePlayer)
	end
end,false,false)

addCommandHandler("bandage",function(thePlayer,cmd,target)
	if tonumber(GetPlayerData(thePlayer,"pFaction")) == 4 and tonumber(GetPlayerData(thePlayer,"pFactionRank")) >= 1 then
		if target then
			local taraf = miscSys:findPlayer(thePlayer,target)
			if taraf then
				local FreeSlot = exports["[TOM]Inventory"]:GetPlayerFreeSlot(taraf,1)
				if FreeSlot >= 1 then
					if not bandagetimer[tonumber(GetPlayerData(thePlayer,"pID"))] then
						exports["[TOM]Inventory"]:GivePlayerItem(taraf,1,1,FreeSlot)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Bandage Be "..getPlayerName(taraf).." Dadid!",thePlayer,255,255,255,true)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Bandage Az "..getPlayerName(taraf).." Daryaft Kardid!",taraf,255,255,255,true)
						
					
						bandagetimer[tonumber(GetPlayerData(thePlayer,"pID"))] = setTimer(function(Ref)
							bandagetimer[Ref] = nil
						end,3600000,1,tonumber(GetPlayerData(thePlayer,"pID")))
					else
						outputChatBox("#FF0000[Error]:#FFFFFF Shoma Be Tazegi Bandage Dadid, Saboor Bashid!",thePlayer,255,255,255,true)
					end
				else
					outputChatBox("#FF0000In Player Fazaye Kafi Dar Inventory(F2) Nadare!",thePlayer,255,255,255,true)
				end
			end
		else
			outputChatBox("#cdcdcdSyntax: /Bandage <PartOfName/ID>",thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#FF0000Shoma Nemitooni Az In Cmd Estefade Koni!",thePlayer,255,255,255,true)
	end
end,false,false)

addCommandHandler("approval",function(thePlayer,cmd,target)
	if tonumber(GetPlayerData(thePlayer,"pFaction")) == 3 and tonumber(GetPlayerData(thePlayer,"pFactionRank")) >= 3 then
		if target then
			local taraf = miscSys:findPlayer(thePlayer,target)
			if taraf then
				local FreeSlot = exports["[TOM]Inventory"]:GetPlayerFreeSlot(taraf,8)
				if FreeSlot >= 1 then
					if not approvaltimer[tonumber(GetPlayerData(thePlayer,"pID"))] then
						exports["[TOM]Inventory"]:GivePlayerItem(taraf,8,1,FreeSlot)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Approval Be "..getPlayerName(taraf).." Dadid!",thePlayer,255,255,255,true)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Approval Az "..getPlayerName(taraf).." Daryaft Kardid!",taraf,255,255,255,true)
						
					
						approvaltimer[tonumber(GetPlayerData(thePlayer,"pID"))] = setTimer(function(Ref)
							approvaltimer[Ref] = nil
						end,18300000,1,tonumber(GetPlayerData(thePlayer,"pID")))
					else
						outputChatBox("#FF0000[Error]:#FFFFFF Shoma Be Tazegi approval Dadid, Saboor Bashid!",thePlayer,255,255,255,true)
					end
				else
					outputChatBox("#FF0000In Player Fazaye Kafi Dar Inventory(F2) Nadare!",thePlayer,255,255,255,true)
				end
			end
		else
			outputChatBox("#cdcdcdSyntax: /approval <PartOfName/ID>",thePlayer,thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#FF0000Shoma Nemitooni Az In Cmd Estefade Koni!",thePlayer,thePlayer,255,255,255,true)
	end
end,false,false)

addCommandHandler("refill",function(thePlayer,cmd,target)
	if tonumber(GetPlayerData(thePlayer,"pFaction")) == 11 and tonumber(GetPlayerData(thePlayer,"pFactionRank")) >= 1 then
		if target then
			local taraf = miscSys:findPlayer(thePlayer,target)
			if taraf then
				local FreeSlot = exports["[TOM]Inventory"]:GetPlayerFreeSlot(taraf,6)
				if FreeSlot >= 1 then
					if not refilltimer[tonumber(GetPlayerData(thePlayer,"pID"))] then
						exports["[TOM]Inventory"]:GivePlayerItem(taraf,6,1,FreeSlot)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Refill Kit Be "..getPlayerName(taraf).." Dadid!",thePlayer)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Refill Kit Az "..getPlayerName(taraf).." Daryaft Kardid!",taraf)
						
					
						refilltimer[tonumber(GetPlayerData(thePlayer,"pID"))] = setTimer(function(Ref)
							refilltimer[Ref] = nil
						end,18300000,1,tonumber(GetPlayerData(thePlayer,"pID")))
					else
						outputChatBox("#FF0000[Error]:#FFFFFF Shoma Be Tazegi Refill Kit Dadid, Saboor Bashid!",thePlayer,255,255,255,true)
					end
				else
					outputChatBox("#FF0000In Player Fazaye Kafi Dar Inventory(F2) Nadare!",thePlayer,255,255,255,true)
				end
			end
		else
			outputChatBox("#cdcdcdSyntax: /refill <PartOfName/ID>",thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#FF0000Shoma Nemitooni Az In Cmd Estefade Koni!",thePlayer,255,255,255,true)
	end
end,false,false)

addCommandHandler("repair",function(thePlayer,cmd,target)
	if tonumber(GetPlayerData(thePlayer,"pFaction")) == 11 and tonumber(GetPlayerData(thePlayer,"pFactionRank")) >= 2 then
		if target then
			local taraf = miscSys:findPlayer(thePlayer,target)
			if taraf then
				local FreeSlot = exports["[TOM]Inventory"]:GetPlayerFreeSlot(taraf,16)
				if FreeSlot >= 1 then
					if not repairtimer[tonumber(GetPlayerData(thePlayer,"pID"))] then
						exports["[TOM]Inventory"]:GivePlayerItem(taraf,16,1,FreeSlot)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Repair Kit Be "..getPlayerName(taraf).." Dadid!",thePlayer,255,255,255,true)
						outputChatBox("#00FF00Shoma 1 Adad Iteme Repair Kit Az "..getPlayerName(taraf).." Daryaft Kardid!",taraf,255,255,255,true)
						
					
						repairtimer[tonumber(GetPlayerData(thePlayer,"pID"))] = setTimer(function(Ref)
							repairtimer[Ref] = nil
						end,3600000,1,tonumber(GetPlayerData(thePlayer,"pID")))
					else
						outputChatBox("#FF0000[Error]:#FFFFFF Shoma Be Tazegi Repair Kit Dadid, Saboor Bashid!",thePlayer,255,255,255,true)
					end
				else
					outputChatBox("#FF0000In Player Fazaye Kafi Dar Inventory(F2) Nadare!",thePlayer,255,255,255,true)
				end
			end
		else
			outputChatBox("#cdcdcdSyntax: /repair <PartOfName/ID>",thePlayer,255,255,255,true)
		end
	else
		outputChatBox("#FF0000Shoma Nemitooni Az In Cmd Estefade Koni!",thePlayer,255,255,255,true)
	end
end,false,false)
--]]

-- Keep every player connected when Accounts stops. The next start rebuilds
-- the in-memory session tables and the client can authenticate again normally.
addEventHandler("onResourceStop", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedIn") == true then
			setElementData(player, "loggedIn", false, true)
			setElementData(player, "toronto:accountsRestartKick", false, true)
			setElementFrozen(player, false)
		end
		loggedIn[player] = nil
	end
	Connection = nil
	joinAllowed = false
end)
