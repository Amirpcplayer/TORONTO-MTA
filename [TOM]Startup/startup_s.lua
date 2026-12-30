running = true
-- Accounts waits for this authoritative flag before allowing login.
setElementData(root, "toronto:startupComplete", false, false)

requirementStart = {
"[TOM]Scoreboard","[TOM]Notification","[TOM]Accounts",
"[TOM]Core","[TOM]Staff",
}

requirementRestart = {
"[TOM]Accounts","[TOM]Core"
}

defaultStart = {
"[TOM]Address","[TOM]Admin","[TOM]Attach",
"[TOM]AirPlane","[TOM]Bank","[TOM]Biz",
"[TOM]Blip","[TOM]Capture","[TOM]CarSpeed",
"[TOM]CPicker","[TOM]Cpicker2","[TOM]CS",
"[TOM]Cuff","[TOM]DeathMatchTime","[TOM]Drug",
"[TOM]DS","[TOM]Event","[TOM]Faction",
"[TOM]Faction-Manager","[TOM]Gold-System","[TOM]GPS",
"[TOM]Hd","[TOM]Head","[TOM]House",
"[TOM]Hud","[TOM]Info","ID","[TOM]Inventory",
"[TOM]Job","[TOM]KamionMaterial","[TOM]License",
"[TOM]Link","[TOM]Log",
"[TOM]Mafia","[TOM]Map","[TOM]Material",
"[TOM]MyPrize","[TOM]Neon","[TOM]Nock",
"[TOM]Paintball","[TOM]Panel","[TOM]Prison",
"[TOM]Private","[TOM]Register","[TOM]Rent",
"[TOM]Rob","[TOM]Robs","[TOM]Robtest",
"[TOM]SafeZone","[TOM]Shader","[TOM]Shooti",
"[TOM]SkinShop","[TOM]Speaker","[TOM]Speedo",
"[TOM]Spoiler","[TOM]Staff","[TOM]Tune",
"[TOM]Voice",
"[4LM]Boni","[4LM]Fs","[4LP]MAP",
"[MR]Notification","[web]","",
"AmooThunderking","AntiFlood","AntiLag",
"ATM","bloom_shader","Bug",
"bugghavasi","conguard","Dozdi",
"Drive-By",

"GarageM","GozareshBug","ipb",
"mashrob","Mechanic","MiniMap",
"parachute","Poop","Report",
"Siren","Tazer",
}


defaultRestart = {
"[TOM]Address","[TOM]Admin","[TOM]Attach",
"[TOM]AirPlane","[TOM]Bank","[TOM]Biz",
"[TOM]Blip","[TOM]Capture","[TOM]CarSpeed",
"[TOM]CPicker","[TOM]Cpicker2","[TOM]CS",
"[TOM]Cuff","[TOM]DeathMatchTime","[TOM]Drug",
"[TOM]DS","[TOM]Event","[TOM]Faction",
"[TOM]Faction-Manager","[TOM]Gold-System","[TOM]GPS",
"[TOM]Hd","[TOM]Head","[TOM]House",
"[TOM]Hud","[TOM]Info","ID","[TOM]Inventory",
"[TOM]Job","[TOM]KamionMaterial","[TOM]License",
"[TOM]Link","[TOM]Log",
"[TOM]Mafia","[TOM]Map","[TOM]Material",
"[TOM]MyPrize","[TOM]Neon","[TOM]Nock",
"[TOM]Paintball","[TOM]Panel","[TOM]Prison",
"[TOM]Private","[TOM]Register","[TOM]Rent",
"[TOM]Rob","[TOM]Robs","[TOM]Robtest",
"[TOM]SafeZone","[TOM]Shader","[TOM]Shooti",
"[TOM]SkinShop","[TOM]Speaker","[TOM]Speedo",
"[TOM]Spoiler","[TOM]Staff","[TOM]Tune",
"[TOM]Voice",
"[4LM]Boni","[4LM]Fs","[4LP]MAP",
"[MR]Notification","[web]","",
"AmooThunderking","AntiFlood","AntiLag",
"ATM","bloom_shader","Bug",
"bugghavasi","conguard","Dozdi",
"Drive-By",

"GarageM","GozareshBug","ipb",
"mashrob","Mechanic","MiniMap",
"parachute","Poop","Report",
"Siren","Tazer",
}

models = {
"[TOM]Vehicles","[TOM]Skin","[TOM]Wheels",
"[TOM]Weapon","[TOM]Pickups",
"[TOM]Dance-Floor","DS",
"FactionSkins",
}

local function ensureTorontoLoadScreen()
    local loadScreenResource = getResourceFromName("[TOM]LoadScreen")
    if not loadScreenResource then
        outputDebugString("[Startup] ERROR: [TOM]LoadScreen resource was not found; loading overlay cannot start.", 1)
        return false
    end

    local state = getResourceState(loadScreenResource)
    if state == "running" or state == "starting" then
        outputDebugString("[Startup] [TOM]LoadScreen already " .. state .. ".", 3)
        return true
    end

    local started = startResource(loadScreenResource)
    outputDebugString("[Startup] Starting [TOM]LoadScreen immediately: " .. tostring(started)
        .. " | previousState=" .. tostring(state), started and 3 or 1)
    return started
end

addEventHandler("onResourceStart",resourceRoot,function(resource)
    if resource == getThisResource() then
        -- Start the overlay immediately, before the delayed resource batches and
        -- independently of the Accounts database connection.
        ensureTorontoLoadScreen()
        setTimer(function()
            local loadScreenResource = getResourceFromName("[TOM]LoadScreen")
            if loadScreenResource and getResourceState(loadScreenResource) ~= "running"
                and getResourceState(loadScreenResource) ~= "starting" then
                ensureTorontoLoadScreen()
            end
        end, 3000, 1)

		setTimer(function()
			for i,v in ipairs(requirementStart) do
				local theResource = getResourceFromName(v)
				if theResource then
					startResource(theResource)
				end
			end
			
			setTimer(function()
				for i,v in ipairs(requirementRestart) do
					local theResource = getResourceFromName(v)
					if theResource then
						restartResource(theResource)
					end
				end
				
				setTimer(function()
					for i,v in ipairs(defaultStart) do
						local theResource = getResourceFromName(v)
						if theResource then
							startResource(theResource)
						end
					end
					
					setTimer(function()
						for i,v in ipairs(defaultRestart) do
							local theResource = getResourceFromName(v)
							if theResource then
								restartResource(theResource)
							end
						end
						
						setTimer(function()
							for i,v in ipairs(models) do
								local theResource = getResourceFromName(v)
								if theResource then
									startResource(theResource)
								end
							end
							setTimer(function() --  Final Timer
								print("TORONTO MTA Was Loaded Successfully!")
								running = false
								setElementData(root, "toronto:startupComplete", true, false)
								outputDebugString("[Startup] All startup batches completed; Accounts can release Login.", 3)
							end,10000,1)
						end,10000,1)
					end,10000,1)
				end,10000,1)
			end,10000,1)
		end,5000,1)
	end
end)


addEventHandler("onPlayerConnect",getRootElement(),function()
	if running == true then
		cancelEvent(true,"Server Darhale Load Shodan Ast!")
	end
end)
