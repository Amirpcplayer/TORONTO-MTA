local resoureName = getResourceName(getThisResource())
local sx, sy = guiGetScreenSize()
local notification = false
local pendingAccountFeedback = nil
local link = "http://mta/local/html/login.html"
guiSetInputMode("no_binds_when_editing")
-- Hide the GTA radar while the account CEF is open.
setPlayerHudComponentVisible("radar", false)

-- Hide GTA HUD components while the login panel is open. The custom minimap
-- also stays hidden because loggedIn is false until authentication succeeds.
local loginHudComponents = {
	"ammo", "armour", "breath", "clock", "health", "money",
	"radar", "vehicle_name", "weapon", "radio", "area_name",
	"wanted", "crosshair"
}
local function hideLoginHudComponents()
	for _, component in ipairs(loginHudComponents) do
		setPlayerHudComponentVisible(component, false)
	end
end

-- Apply the login HUD state once at startup and when the CEF login page is
-- ready. Avoid rewriting the same component visibility values every frame.
hideLoginHudComponents()
welcomeBG = guiCreateStaticImage(0.25, 0.22, 0.49, 0.55, "assets/welcome.png", true)    
guiSetVisible(welcomeBG,false)
mainMusic = nil
inLogin = true
-- Local client-side gate shared with the custom HUD and minimap resources.
setElementData(localPlayer, "loginPanelActive", true, false)
setElementData(localPlayer, "toronto:loadingScreenFallback", false, false)
soundstatus = "stopped"

initBrowser = guiCreateBrowser(0, 0, sx, sy, true, false, false)
browser = guiGetBrowser(initBrowser)
if isElement(initBrowser) then
	-- Keep the uninitialized CEF surface hidden; it otherwise flashes white
	-- while Chromium is still loading the login document.
	guiSetVisible(initBrowser, false)
	guiSetAlpha(initBrowser, 1)
end

function isEventHandlerAdded( sEventName, pElementAttachedTo, func )
    if type( sEventName ) == 'string' and isElement( pElementAttachedTo ) and type( func ) == 'function' then
        local aAttachedFunctions = getEventHandlers( sEventName, pElementAttachedTo )
        if type( aAttachedFunctions ) == 'table' and #aAttachedFunctions > 0 then
            for i, v in ipairs( aAttachedFunctions ) do
                if v == func then
                    return true
                end
            end
        end
    end
    return false
end



local downloadFinished = false
local serverStartupReady = false
local accountPageRequested = false
local transferWaitTimer = nil
local readinessRequestTimer = nil
local loadScreenWaitTimer = nil
local loadScreenWaitStarted = nil
local loadScreenFallback = false
local loginDocumentHandled = false
local browserLoadAttempts = 0

local function requestServerReadiness()
    if serverStartupReady then
        if isTimer(readinessRequestTimer) then killTimer(readinessRequestTimer) end
        readinessRequestTimer = nil
        return
    end
    if downloadFinished then
        triggerServerEvent("accounts:requestServerReady", resourceRoot)
        if not isTimer(readinessRequestTimer) then
            readinessRequestTimer = setTimer(function()
                readinessRequestTimer = nil
                requestServerReadiness()
            end, 1500, 1)
        end
    end
end

local function tryStartAccountPage()
    if accountPageRequested or not downloadFinished or not serverStartupReady then return end

    -- Prefer the custom loading CEF, but never let a failed overlay permanently block Login.
    local loadScreenResource = getResourceFromName("[TOM]LoadScreen")
    local loadScreenReady = loadScreenResource
        and getResourceState(loadScreenResource) == "running"
        and getElementData(localPlayer, "toronto:loadingScreenReady") == true
    if not loadScreenReady and not loadScreenFallback then
        if not loadScreenWaitStarted then loadScreenWaitStarted = getTickCount() end
        local waited = getTickCount() - loadScreenWaitStarted
        if loadScreenResource and waited < 12000 then
            if not isTimer(loadScreenWaitTimer) then
                loadScreenWaitTimer = setTimer(function()
                    loadScreenWaitTimer = nil
                    tryStartAccountPage()
                end, 250, 1)
            end
            return
        end
        loadScreenFallback = true
        setElementData(localPlayer, "toronto:loadingScreenFallback", true, false)
        triggerEvent("toronto:forceHideLoadingScreen", root, loadScreenResource and "cef-ready-timeout" or "resource-missing")
        outputDebugString("[Accounts] WARNING: LoadScreen handshake unavailable; continuing with Login fallback.", 2)
    end
    if isTimer(loadScreenWaitTimer) then killTimer(loadScreenWaitTimer); loadScreenWaitTimer = nil end

    if isTransferBoxActive() then
        downloadFinished = false
        if isTimer(transferWaitTimer) then killTimer(transferWaitTimer) end
        transferWaitTimer = setTimer(function()
            transferWaitTimer = nil
            checkTransfer()
        end, 1200, 1)
        return
    end

    if isTimer(transferWaitTimer) then killTimer(transferWaitTimer); transferWaitTimer = nil end
    browserLoadAttempts = browserLoadAttempts + 1
    local loaded = loadBrowserURL(browser, link)
    outputDebugString("[Accounts] Server ready; requested login page (attempt "..browserLoadAttempts.."): "..tostring(link).." | accepted="..tostring(loaded), loaded and 3 or 1)
    if not loaded then
        accountPageRequested = false
        if isTimer(transferWaitTimer) then killTimer(transferWaitTimer) end
        if browserLoadAttempts < 5 then
            transferWaitTimer = setTimer(function()
                transferWaitTimer = nil
                tryStartAccountPage()
            end, 1000, 1)
        else
            outputDebugString("[Accounts] Login CEF could not accept the page after 5 attempts.", 1)
            triggerEvent("toronto:forceHideLoadingScreen", root, "login-cef-load-failed")
            fadeCamera(true, 0.35)
        end
        return
    end
    accountPageRequested = true
    setTimer(function()
        if isElement(initBrowser) and not isBrowserLoading(browser) then
            fadeCamera(true, 0.35)
            outputDebugString("[Accounts] Login page did not reach document-ready state; camera restored as fallback.", 2)
        end
    end, 10000, 1)
    if exports["[TOM]Notification"] then
        exports["[TOM]Notification"]:addNotification("Baraye Mute Kardan Music Az Dokme ((Space)) Estefade Konid","warning")
    end
    mainMusic = playSound("sounds/login.mp3",true)
    if isElement(mainMusic) then setSoundVolume(mainMusic,1.00) end
    inLogin = true
    soundstatus = "played"
end

function checkTransfer()
    if isTransferBoxActive() then
        if isTimer(transferWaitTimer) then killTimer(transferWaitTimer) end
        transferWaitTimer = setTimer(checkTransfer, 1200, 1)
        return
    end
    if not downloadFinished then
        downloadFinished = true
        setElementData(localPlayer, "toronto:serverLoading", true, false)
        triggerEvent("toronto:serverLoading", root)
        outputDebugString("[Accounts] Client file transfer complete; waiting for server resource readiness.", 3)
        requestServerReadiness()
    end
    tryStartAccountPage()
end

addEvent("toronto:loadingScreenReady", true)
addEventHandler("toronto:loadingScreenReady", root, function()
    tryStartAccountPage()
end)

addEvent("accounts:serverReady", true)
addEventHandler("accounts:serverReady", root, function()
    serverStartupReady = true
    if isTimer(readinessRequestTimer) then killTimer(readinessRequestTimer) end
    readinessRequestTimer = nil
    outputDebugString("[Accounts] Server readiness handshake received.", 3)
    tryStartAccountPage()
end)

addEventHandler("onClientBrowserCreated", browser, checkTransfer)
	
local accountRevealFallbackTimer = nil
local function revealAccountPanel()
    if not loginDocumentHandled or not isElement(initBrowser) then return end
    if isTimer(accountRevealFallbackTimer) then killTimer(accountRevealFallbackTimer); accountRevealFallbackTimer = nil end
    -- Animate only when the loading layer is ready to hand over the screen.
    executeBrowserJavascript(browser, "document.body.classList.add('login-enter');")
    guiSetVisible(initBrowser, true)
    guiSetAlpha(initBrowser, 1)
    fadeCamera(true, 0.35)
    showCursor(true)
    outputDebugString("[Accounts] Login panel revealed after loading handoff.", 3)
end

addEvent("toronto:revealAccount", true)
addEventHandler("toronto:revealAccount", root, revealAccountPanel)

addEventHandler("onClientBrowserDocumentReady", browser,function ()
    -- Chromium can emit document-ready again after an internal navigation.
    if loginDocumentHandled then return end
    loginDocumentHandled = true
    browserLoadAttempts = 0
    hideLoginHudComponents()
    outputDebugString("[Accounts] Login CEF page loaded; waiting for loading-screen handoff.", 3)
    local username, password = loginFile("get")
    if not (username == "" or password == "") then
        local safeUser = toJSON(username, true)
        local safePass = toJSON(password, true)
        executeBrowserJavascript(source, "document.getElementById('loginUser').value = "..safeUser..";")
        executeBrowserJavascript(source, "document.getElementById('loginPass').value = "..safePass..";")
        executeBrowserJavascript(source, "document.getElementById('loginSave').checked = true;")
    else
        executeBrowserJavascript(source, "document.getElementById('loginSave').checked = false;")
    end

    local loadScreenResource = getResourceFromName("[TOM]LoadScreen")
    if loadScreenResource and getResourceState(loadScreenResource) == "running"
        and getElementData(localPlayer, "toronto:loadingScreenReady") == true then
        setElementData(localPlayer, "toronto:accountReady", true, false)
        triggerEvent("toronto:accountReady", root)
    elseif loadScreenFallback then
        -- The login document is ready; reveal it directly when the loading overlay failed.
        triggerEvent("toronto:forceHideLoadingScreen", root, "login-document-ready")
        outputDebugString("[Accounts] Revealing Login directly because the loading overlay did not initialize.", 2)
        revealAccountPanel()
    else
        -- Handle a LoadScreen stop/restart that happens after the Login page was requested.
        loadScreenFallback = true
        setElementData(localPlayer, "toronto:loadingScreenFallback", true, false)
        triggerEvent("toronto:forceHideLoadingScreen", root, "loadscreen-stopped-during-login")
        outputDebugString("[Accounts] LoadScreen became unavailable during Login startup; revealing Login directly.", 2)
        revealAccountPanel()
    end
end)

addEventHandler("onClientBrowserLoadingFailed", browser, function(failedBrowser, url, errorCode, errorDescription)
    outputDebugString("[Accounts] CEF failed to load "..tostring(url).." ("..tostring(errorCode).."): "..tostring(errorDescription), 1)
    accountPageRequested = false
    loginDocumentHandled = false
    if isTimer(transferWaitTimer) then killTimer(transferWaitTimer); transferWaitTimer = nil end
    if browserLoadAttempts < 5 then
        transferWaitTimer = setTimer(function()
            transferWaitTimer = nil
            tryStartAccountPage()
        end, 1000, 1)
    else
        outputDebugString("[Accounts] Login CEF retry limit reached; loading overlay is being released.", 1)
        triggerEvent("toronto:forceHideLoadingScreen", root, "login-cef-retry-limit")
        fadeCamera(true, 0.35)
        showCursor(false)
    end
end)

bindKey("space","down",function()
	if inLogin then
		if mainMusic then
			if soundstatus == "played" then
				setSoundVolume(mainMusic,0.00)
				soundstatus = "stopped"
			elseif soundstatus == "stopped" then
				setSoundVolume(mainMusic,1.00)
				soundstatus = "played"
			end
		end
	end
end)

addEvent("onClientPlayerLoginX", true)
addEventHandler("onClientPlayerLoginX", resourceRoot,
	function()
		if isTimer ( notification ) then killTimer ( notification ) end
		if isElement(initBrowser) then
			destroyElement(initBrowser)
		end
		showCursor(false)
		-- Do not re-enable GTA's native HUD here. [TOM]Hud owns the
		-- replacement HUD and hides the native components after its CEF is ready.
		-- MiniMap separately keeps the native radar disabled.
		inLogin = nil
		setElementData(localPlayer, "loginPanelActive", false, false)
		if isElement(mainMusic) then
			stopSound(mainMusic)
			soundstatus = "end"
		end
	end
)

addEvent("submitLogin", true)
addEventHandler("submitLogin", resourceRoot,
	function(username, password, checksave)
		triggerServerEvent("onRequestLogin", resourceRoot, username, password, checksave)
	end
)

addEvent("submitRegister", true)
addEventHandler("submitRegister", resourceRoot,
	function(username, password, repassword)
		triggerServerEvent("onRequestRegister", resourceRoot, username, password, repassword)
	end
)

function loginFile(action, username, password)
	local xml = xmlLoadFile ("@login.xml")
	if not xml then xml = xmlCreateFile("@login.xml", "login") end
	
	local usernameNode = xmlFindChild (xml, "username", 0)
	local passwordNode = xmlFindChild (xml, "password", 0)
	
	if not usernameNode then usernameNode = xmlCreateChild(xml, "username") end
	if not passwordNode then passwordNode = xmlCreateChild(xml, "password") end	
	
	if (action == "get") then
		local savedUser = usernameNode and xmlNodeGetValue(usernameNode) or ""
		local savedPass = passwordNode and xmlNodeGetValue(passwordNode) or ""
		xmlUnloadFile(xml)
		return savedUser, savedPass
	elseif (action == "set") then
		xmlNodeSetValue (usernameNode, tostring(username))
		xmlNodeSetValue (passwordNode, tostring(password))
		xmlSaveFile(xml)
	elseif (action == "remove") then
		xmlNodeSetValue (usernameNode, "")
		xmlNodeSetValue (passwordNode, "")
		xmlSaveFile(xml)
	end
	xmlUnloadFile (xml)
end
addEvent("useLoginFile", true)
addEventHandler("useLoginFile", resourceRoot, loginFile)

-- Send account errors through the shared Notification resource, not inside the CEF panel.
local function sendAccountNotification(message, notificationType)
	message = tostring(message or "")
	if message == "" then return false end
	pendingAccountFeedback = {message = message, kind = tostring(notificationType or "error")}
	if isElement(browser) and not isBrowserLoading(browser) then
		local payload = toJSON(pendingAccountFeedback, true)
		if payload then
			executeBrowserJavascript(browser, "(function(d){if(window.accountFeedback)window.accountFeedback(d.message,d.kind);})("..payload..");")
			pendingAccountFeedback = nil
		end
	end
	local notificationResource = getResourceFromName("[TOM]Notification")
	if notificationResource and getResourceState(notificationResource) == "running" then
		return exports["[TOM]Notification"]:addNotification(message, notificationType or "error")
	end
	outputDebugString("[Accounts] Notification resource is unavailable: "..message, 2)
	return false
end

addEvent("accounts:showNotification", true)
addEventHandler("accounts:showNotification", resourceRoot, function(message, notificationType)
	sendAccountNotification(message, notificationType or "error")
end)

addEvent("setNotification", true)
addEventHandler("setNotification", getLocalPlayer(), function(message)
	sendAccountNotification(message, "error")
end)

function PlayClickSound()
	local sound = playSound("sounds/click.wav",false)
	setSoundVolume(sound,1.00)
end

addEvent("accounts:requestLogin",true)
addEvent("accounts:requestRegister",true)
addEvent("accounts:forgotPassword",true)

addEventHandler("accounts:requestLogin",resourceRoot,function(user,pass,check)
	PlayClickSound()
	triggerServerEvent("accounts:onLogin", getLocalPlayer(),getLocalPlayer(), user, pass, check)
end)


addEventHandler("accounts:requestRegister",resourceRoot,function(user,pass,email,rules)
	PlayClickSound()
	
	-- To user Alamat Nabashe
	if ( string.find ( user, '~' ) ) or ( string.find ( user, '"' ) ) or ( string.find ( user, 'no-one' ) ) or ( string.find ( user, '`' ) ) or ( string.find ( user, "'" ) ) or ( string.find ( user, '!' ) )  or ( string.find ( user, '@' ) ) or ( string.find ( user, '#' ) ) or ( string.find ( user, '&' ) ) or ( string.find ( user, '*' ) ) or ( string.find ( user, '-' ) ) or ( string.find ( user, '=' ) ) or ( string.find ( user, '+' ) ) or ( string.find ( user, '\\' ) ) or ( string.find ( user, '|' ) ) or ( string.find ( user, '{' ) ) or ( string.find ( user, '}' ) ) or ( string.find ( user, ';' ) ) or ( string.find ( user, ':' ) ) or ( string.find ( user, '"' ) ) or ( string.find ( user, '<' ) ) or ( string.find ( user, '>' ) ) or ( string.find ( user, '/' ) ) or ( string.find ( user, '?' ) ) or ( string.find ( user, "'" ) ) then	
		exports["[TOM]Notification"]:addNotification("user Sahih Nist!", "error")
		return false	
	end
	-- user Farsi Nabashe
	if ( string.find ( user, 'ض' ) ) or ( string.find ( user, 'ص' ) )  or ( string.find ( user, 'ث' ) ) or ( string.find ( user, 'ق' ) ) or ( string.find ( user, 'ف' ) ) or ( string.find ( user, 'غ' ) ) or ( string.find ( user, 'ع' ) ) or ( string.find ( user, 'ه' ) ) or ( string.find ( user, 'خ' ) ) or ( string.find ( user, 'ح' ) ) or ( string.find ( user, 'ج' ) ) or ( string.find ( user, 'چ' ) ) or ( string.find ( user, 'ش' ) ) or ( string.find ( user, 'س' ) ) or ( string.find ( user, 'ی' ) ) or ( string.find ( user, 'ب' ) ) or ( string.find ( user, 'ل' ) ) or ( string.find ( user, 'ا' ) ) or ( string.find ( user, 'ت' ) ) or ( string.find ( user, 'ن' ) )  or ( string.find ( user, 'م' ) )  or ( string.find ( user, 'ک' ) )  or ( string.find ( user, 'گ' ) )  or ( string.find ( user, 'ظ' ) )  or ( string.find ( user, 'ط' ) )  or ( string.find ( user, 'ز' ) )  or ( string.find ( user, 'ر' ) )  or ( string.find ( user, 'ذ' ) )  or ( string.find ( user, 'د' ) )  or ( string.find ( user, 'ئ' ) )  or ( string.find ( user, 'و' ) ) or ( string.find ( user, 'ً' ) )  or ( string.find ( user, 'ٌ' ) )  or ( string.find ( user, 'ٍ' ) )  or ( string.find ( user, 'ريال' ) )  or ( string.find ( user, '،' ) )  or ( string.find ( user, '؛' ) )  or ( string.find ( user, 'َ' ) )  or ( string.find ( user, 'ُ' ) )  or ( string.find ( user, 'ِ' ) )  or ( string.find ( user, 'ّ' ) )  or ( string.find ( user, 'ۀ' ) )  or ( string.find ( user, 'آ' ) )  or ( string.find ( user, 'ـ' ) )  or ( string.find ( user, '«' ) )  or ( string.find ( user, '»' ) )  or ( string.find ( user, 'ة' ) )  or ( string.find ( user, 'ي' ) )  or ( string.find ( user, 'ژ' ) )  or ( string.find ( user, 'ؤ' ) )  or ( string.find ( user, 'إ' ) )  or ( string.find ( user, 'أ' ) )  or ( string.find ( user, 'ء' ) )  or ( string.find ( user, 'پ' ) )  or ( string.find ( user, '؟' ) ) then
			exports["[TOM]Notification"]:addNotification("user Bayad Shamel Horof English Bashad!", "error")
		return false
	end
	-- To user Fasele Nabashe
	if ( string.find ( user, '%s' ) ) then
		exports["[TOM]Notification"]:addNotification("Estefade Az Fasele (Space) Baraye user Sahih Nist!", "error")
		return false
	end
	
	-- To user Loading Nabashe
	if ( string.find ( user, 'Loading' ) ) or ( string.find ( user, 'loading' ) ) or ( string.find ( user, 'LOADING' ) )   then
		exports["[TOM]Notification"]:addNotification("Estefade Az (Loading) Dar user Mojaz Nist!", "error")
		return false
	end
	---------------------
	
	-- pass Farsi Nabashe
	if ( string.find ( pass, 'ض' ) ) or ( string.find ( pass, 'ص' ) )  or ( string.find ( pass, 'ث' ) ) or ( string.find ( pass, 'ق' ) ) or ( string.find ( pass, 'ف' ) ) or ( string.find ( pass, 'غ' ) ) or ( string.find ( pass, 'ع' ) ) or ( string.find ( pass, 'ه' ) ) or ( string.find ( pass, 'خ' ) ) or ( string.find ( pass, 'ح' ) ) or ( string.find ( pass, 'ج' ) ) or ( string.find ( pass, 'چ' ) ) or ( string.find ( pass, 'ش' ) ) or ( string.find ( pass, 'س' ) ) or ( string.find ( pass, 'ی' ) ) or ( string.find ( pass, 'ب' ) ) or ( string.find ( pass, 'ل' ) ) or ( string.find ( pass, 'ا' ) ) or ( string.find ( pass, 'ت' ) ) or ( string.find ( pass, 'ن' ) )  or ( string.find ( pass, 'م' ) )  or ( string.find ( pass, 'ک' ) )  or ( string.find ( pass, 'گ' ) )  or ( string.find ( pass, 'ظ' ) )  or ( string.find ( pass, 'ط' ) )  or ( string.find ( pass, 'ز' ) )  or ( string.find ( pass, 'ر' ) )  or ( string.find ( pass, 'ذ' ) )  or ( string.find ( pass, 'د' ) )  or ( string.find ( pass, 'ئ' ) )  or ( string.find ( pass, 'و' ) ) or ( string.find ( pass, 'ً' ) )  or ( string.find ( pass, 'ٌ' ) )  or ( string.find ( pass, 'ٍ' ) )  or ( string.find ( pass, 'ريال' ) )  or ( string.find ( pass, '،' ) )  or ( string.find ( pass, '؛' ) )  or ( string.find ( pass, 'َ' ) )  or ( string.find ( pass, 'ُ' ) )  or ( string.find ( pass, 'ِ' ) )  or ( string.find ( pass, 'ّ' ) )  or ( string.find ( pass, 'ۀ' ) )  or ( string.find ( pass, 'آ' ) )  or ( string.find ( pass, 'ـ' ) )  or ( string.find ( pass, '«' ) )  or ( string.find ( pass, '»' ) )  or ( string.find ( pass, 'ة' ) )  or ( string.find ( pass, 'ي' ) )  or ( string.find ( pass, 'ژ' ) )  or ( string.find ( pass, 'ؤ' ) )  or ( string.find ( pass, 'إ' ) )  or ( string.find ( pass, 'أ' ) )  or ( string.find ( pass, 'ء' ) )  or ( string.find ( pass, 'پ' ) )  or ( string.find ( pass, '؟' ) ) then
			exports["[TOM]Notification"]:addNotification("pass Bayad Shamel Horof English Bashad!", "error")
		return false
	end
	-- To pass Fasele Nabashe	
	if ( string.find ( pass, '%s' ) ) then
		exports["[TOM]Notification"]:addNotification("Estefade Az Fasele (Space) Baraye pass Sahih Nist!", "error")
		return false
	end
	--------------------------
	
	-- To Email Alamate Ezafi Nabashe
	if ( string.find ( email, '~' ) ) or ( string.find ( email, '!' ) )  or ( string.find ( email, '#' ) ) or ( string.find ( email, '&' ) ) or ( string.find ( email, '*' ) ) or ( string.find ( email, '-' ) ) or ( string.find ( email, '=' ) ) or ( string.find ( email, '+' ) ) or ( string.find ( email, '\\' ) ) or ( string.find ( email, '|' ) ) or ( string.find ( email, '{' ) ) or ( string.find ( email, '}' ) ) or ( string.find ( email, ';' ) ) or ( string.find ( email, ':' ) ) or ( string.find ( email, '"' ) ) or ( string.find ( email, '<' ) ) or ( string.find ( email, '>' ) ) or ( string.find ( email, '/' ) ) or ( string.find ( email, '?' ) ) then	
		exports["[TOM]Notification"]:addNotification("Email Vared Shode Sahih Nist!!", "error")
		return false	
	end
	-- Email Farsi Nabashe
	if ( string.find ( email, 'ض' ) ) or ( string.find ( email, 'ص' ) )  or ( string.find ( email, 'ث' ) ) or ( string.find ( email, 'ق' ) ) or ( string.find ( email, 'ف' ) ) or ( string.find ( email, 'غ' ) ) or ( string.find ( email, 'ع' ) ) or ( string.find ( email, 'ه' ) ) or ( string.find ( email, 'خ' ) ) or ( string.find ( email, 'ح' ) ) or ( string.find ( email, 'ج' ) ) or ( string.find ( email, 'چ' ) ) or ( string.find ( email, 'ش' ) ) or ( string.find ( email, 'س' ) ) or ( string.find ( email, 'ی' ) ) or ( string.find ( email, 'ب' ) ) or ( string.find ( email, 'ل' ) ) or ( string.find ( email, 'ا' ) ) or ( string.find ( email, 'ت' ) ) or ( string.find ( email, 'ن' ) )  or ( string.find ( email, 'م' ) )  or ( string.find ( email, 'ک' ) )  or ( string.find ( email, 'گ' ) )  or ( string.find ( email, 'ظ' ) )  or ( string.find ( email, 'ط' ) )  or ( string.find ( email, 'ز' ) )  or ( string.find ( email, 'ر' ) )  or ( string.find ( email, 'ذ' ) )  or ( string.find ( email, 'د' ) )  or ( string.find ( email, 'ئ' ) )  or ( string.find ( email, 'و' ) ) or ( string.find ( email, 'ً' ) )  or ( string.find ( email, 'ٌ' ) )  or ( string.find ( email, 'ٍ' ) )  or ( string.find ( email, 'ريال' ) )  or ( string.find ( email, '،' ) )  or ( string.find ( email, '؛' ) )  or ( string.find ( email, 'َ' ) )  or ( string.find ( email, 'ُ' ) )  or ( string.find ( email, 'ِ' ) )  or ( string.find ( email, 'ّ' ) )  or ( string.find ( email, 'ۀ' ) )  or ( string.find ( email, 'آ' ) )  or ( string.find ( email, 'ـ' ) )  or ( string.find ( email, '«' ) )  or ( string.find ( email, '»' ) )  or ( string.find ( email, 'ة' ) )  or ( string.find ( email, 'ي' ) )  or ( string.find ( email, 'ژ' ) )  or ( string.find ( email, 'ؤ' ) )  or ( string.find ( email, 'إ' ) )  or ( string.find ( email, 'أ' ) )  or ( string.find ( email, 'ء' ) )  or ( string.find ( email, 'پ' ) )  or ( string.find ( email, '؟' ) ) then
			exports["[TOM]Notification"]:addNotification("Email Bayad Shamel Horof English Bashad!", "error")
		return false
	end
	-- To Email Fasele Nabashe
	if ( string.find ( email, '%s' ) ) then
		exports["[TOM]Notification"]:addNotification("Estefade Az Fasele (Space) Baraye Email Sahih Nist!", "error")
		return false
	end
	-- To Email [@] Va [.com] Bashe
	
		
	
	if rules == true or rules == 1 or rules == "1" then
		triggerServerEvent("accounts:onRegister", getLocalPlayer(),getLocalPlayer(), user, pass, email,true)
	else
		exports["[TOM]Notification"]:addNotification("Lotfan Tick'e 'I Have Read The Rules' Ra Bezanid!","error")
	end
end)

addEventHandler("accounts:forgotPassword",resourceRoot,function(user,pass)
	PlayClickSound()
	exports["[TOM]Notification"]:addNotification("In Dokme Hanooz Faal Nashode","error")
end)

-- Login



--[[addEvent("showWelcomeScreen",true)
addEventHandler("showWelcomeScreen",getLocalPlayer(),function()
	if not isEventHandlerAdded("onClientRender",root,showwlc) then
		if not isElement(welcomeBG) then return end
		guiSetAlpha(welcomeBG,0.00)
		guiSetVisible(welcomeBG,true)
		addEventHandler("onClientRender",root,showwlc)
	end
end)

function showwlc()
	if not isElement(welcomeBG) then
		removeEventHandler("onClientRender", root, showwlc)
		return
	end
	local nowAlpha = guiGetAlpha(welcomeBG)
	local nextAlpha = tonumber(nowAlpha) + 0.01
	guiSetAlpha(welcomeBG,nextAlpha)
	
	if nextAlpha >= 1.00 then
		if isEventHandlerAdded("onClientRender",root,showwlc) then
			removeEventHandler("onClientRender",root,showwlc)
		end
		guiSetAlpha(welcomeBG,1.00)
		
		setTimer(function()
			addEventHandler("onClientRender",root,hidewlc)
		end,1000,1)
	end
end


function hidewlc()
	if not isElement(welcomeBG) then
		removeEventHandler("onClientRender", root, hidewlc)
		return
	end
	local nowAlpha = guiGetAlpha(welcomeBG)
	local nextAlpha = tonumber(nowAlpha) - 0.01
	guiSetAlpha(welcomeBG,nextAlpha)
	
	if nextAlpha <= 0.00 then
		if isEventHandlerAdded("onClientRender",root,hidewlc) then
			removeEventHandler("onClientRender",root,hidewlc)
		end
		guiSetAlpha(welcomeBG,0.00)
		guiSetVisible(welcomeBG,false)
	end
end]]
-- Linux VPS paths are case-sensitive; the packaged file is welcome.png.
if not isElement(welcomeBG) then
	welcomeBG = guiCreateStaticImage(0.25, 0.22, 0.49, 0.55, "assets/welcome.png", true)
end
if isElement(welcomeBG) then guiSetVisible(welcomeBG, false) end
function showwlc()
	local nowAlpha = guiGetAlpha(welcomeBG)
	local nextAlpha = tonumber(nowAlpha) + 0.01
	guiSetAlpha(welcomeBG,nextAlpha)
	
	if nextAlpha >= 1.00 then
		-- if isEventHandlerAdded("onClientRender",root,showwlc) then
			removeEventHandler("onClientRender",root,showwlc)
		-- end
		guiSetAlpha(welcomeBG,1.00)
		
		setTimer(function()
			addEventHandler("onClientRender",root,hidewlc)
		end,1000,1)
	end
end


function hidewlc()
	local nowAlpha = guiGetAlpha(welcomeBG)
	local nextAlpha = tonumber(nowAlpha) - 0.01
	guiSetAlpha(welcomeBG,nextAlpha)
	
	if nextAlpha <= 0.00 then
		-- if isEventHandlerAdded("onClientRender",root,hidewlc) then
			removeEventHandler("onClientRender",root,hidewlc)
		-- end
		guiSetAlpha(welcomeBG,0.00)
		guiSetVisible(welcomeBG,false)
	end
end

addEvent("showWelcomeScreen",true)
addEventHandler("showWelcomeScreen",getLocalPlayer(),function()
	-- if not isEventHandlerAdded("onClientRender",root,showwlc) then
		guiSetAlpha(welcomeBG,0.00)
		guiSetVisible(welcomeBG,true)
		addEventHandler("onClientRender",root,showwlc)
	-- end
end)


addEventHandler("onClientResourceStop", resourceRoot, function()
	setPlayerHudComponentVisible("radar", true)
	if isElement(mainMusic) then stopSound(mainMusic) end
end)
