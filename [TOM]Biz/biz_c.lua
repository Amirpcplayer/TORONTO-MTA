notfSys = exports["[TOM]Notification"]

player = getLocalPlayer()


streamedDisplays = {}

local function bizClientDebug(message)
	message = tostring(message)
	outputDebugString("[BIZ-DEBUG][CLIENT] "..message, 3)
	if isElement(localPlayer) then
		triggerServerEvent("biz:clientDebug", localPlayer, message)
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	bizClientDebug("biz_c.lua started; localPlayer="..tostring(localPlayer))
end)

-- ورودی‌های بیز را از سیستم distance streaming خارج می‌کنیم تا از فاصله دور هم لود بمانند.
-- فقط Marker و Pickup هایی که خود ریسورس بیز ساخته است پین می‌شوند.
local function keepBusinessEntranceVisible(element)
	if not isElement(element) then return end
	if getElementData(element, "Biz:Entrance") ~= true then return end
	if getElementType(element) ~= "marker" and getElementType(element) ~= "pickup" then return end
	if type(setElementStreamable) == "function" then
		setElementStreamable(element, false)
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	for _, elementType in ipairs({"marker", "pickup"}) do
		for _, element in ipairs(getElementsByType(elementType)) do
			keepBusinessEntranceVisible(element)
		end
	end
end)

addEventHandler("onClientElementDataChange", root, function(dataName)
	if dataName == "Biz:Entrance" then
		keepBusinessEntranceVisible(source)
	end
end)

addEventHandler("onClientElementStreamIn", root, function()
	keepBusinessEntranceVisible(source)
end)

local Guivar = 0 -- createhouse Menue
local Guivar2 = 0 -- MENUE
local Guivar3 = 0

local Fenster = {}
local Knopf = {}
local Label = {}
local Edit = {}
local Grid = {}
local Bild = {}

local Fenster2 = {}
local Knopf2 = {}
local Label2 = {}
local Edit2 = {}
local Radio2 = {}
local Checkbox2 = {}
local Grid2 = {}

local Fenster3 = {}
local Knopf3 = {}
local Label3 = {}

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


function removeHex(text, digits)
    assert(type(text) == "string", "Bad argument 1 @ removeHex [String expected, got " .. tostring(text) .. "]")
    assert(digits == nil or (type(digits) == "number" and digits > 0), "Bad argument 2 @ removeHex [Number greater than zero expected, got " .. tostring(digits) .. "]")
    return string.gsub(text, "#" .. (digits and string.rep("%x", digits) or "%x+"), "")
end

local houseInteriors = { -- I don't really use tables
	[1] = "286.148986,-40.644397,1001.515625, 1, Ammunation",
}

addEvent("showCreateBizPage",true)
addEventHandler("showCreateBizPage", player, function()
	if(Guivar == 1) then return end
	Guivar = 1
	guiSetInputMode("no_binds_when_editing")
	
	showCursor(true)
	
	local X, Y, Width, Height = getMiddleGuiPosition(787,269) -- I'm too lazy :D
	Fenster[1] = guiCreateWindow(X, Y, Width, Height, "Business Creation",false)
	Label[1] = guiCreateLabel(495,24,107,17,"Interior preview:",false,Fenster[1])
	guiSetFont(Label[1],"default-bold-small")
	Label[2] = guiCreateLabel(490,27,124,15,"___________________",false,Fenster[1])
	guiLabelSetColor(Label[2],0, 255, 0)
	Edit[1] = guiCreateEdit(159,84,33,27,"",false,Fenster[1]) -- X INT
	Label[3] = guiCreateLabel(161,52,135,30,"X, Y, Z and INT\nof the House(Inside):",false,Fenster[1])
	guiSetFont(Label[3],"default-bold-small")
	Edit[2] = guiCreateEdit(196,84,33,27,"",false,Fenster[1]) -- Y INT
	Edit[3] = guiCreateEdit(234,84,33,27,"",false,Fenster[1]) -- Z INT
	Knopf[1] = guiCreateButton(156,116,112,32,"Set ----->",false,Fenster[1])
	Edit[4] = guiCreateEdit(17,177,80,27,"",false,Fenster[1]) -- PRICE 
	Label[4] = guiCreateLabel(103,183,19,22,"$",false,Fenster[1])
	guiSetFont(Label[4],"default-bold-small")
	Knopf[2] = guiCreateButton(13,221,112,32,"Cancel",false,Fenster[1])
	Knopf[3] = guiCreateButton(132,221,107,31,"Create House",false,Fenster[1])
	Label[5] = guiCreateLabel(15,22,107,17,"Creation settings:",false,Fenster[1])
	guiSetFont(Label[5],"default-bold-small")
	Label[6] = guiCreateLabel(10,25,124,15,"___________________",false,Fenster[1])
	guiLabelSetColor(Label[6],0,255,0)
	Knopf[4] = guiCreateButton(15,114,112,32,"My Position",false,Fenster[1])
	Label[7] = guiCreateLabel(20,50,135,30,"X, Y, Z Position\nof the House(Outside):",false,Fenster[1])
	guiSetFont(Label[7],"default-bold-small")
	Label[8] = guiCreateLabel(18,157,46,19,"Price:",false,Fenster[1])
	guiSetFont(Label[8],"default-bold-small")
	Edit[5] = guiCreateEdit(18,82,33,27,"",false,Fenster[1]) -- X House
	Edit[6] = guiCreateEdit(55,82,33,27,"",false,Fenster[1]) -- Y ""
	Edit[7] = guiCreateEdit(93,82,33,27,"",false,Fenster[1]) -- Z ""
	Grid[1] = guiCreateGridList(314,23,162,237,false,Fenster[1])
	guiGridListSetSelectionMode(Grid[1],1)

	guiGridListAddColumn(Grid[1],"ID",0.2)

	guiGridListAddColumn(Grid[1],"Description",1)
	
	Edit[8] = guiCreateEdit(272,84,33,27,"",false,Fenster[1]) -- INT INT
	Bild[1] = guiCreateStaticImage(486,51,290,204,"assets/choose.png",false,Fenster[1])
	Label[9] = guiCreateLabel(164,22,107,17,"Interior:",false,Fenster[1])
	guiSetFont(Label[9],"default-bold-small")
	Label[10] = guiCreateLabel(159,25,124,15,"___________________",false,Fenster[1])
	guiLabelSetColor(Label[10],0,255,0)
	
	-- FILL THE LIST --
	for i = 1, #houseInteriors, 1 do
		local row = guiGridListAddRow(Grid[1])
		guiGridListSetItemText(Grid[1], row, 1, i, false, false)
		guiGridListSetItemText(Grid[1], row, 2, gettok(houseInteriors[i], 5, string.byte(",")), false, false)
	end
	-- GRIDLIST EVENT --
	addEventHandler("onClientGUIClick", Grid[1], function()
		local text = guiGridListGetItemText(Grid[1], guiGridListGetSelectedItem(Grid[1]), 1)
		if(text == "") or (text == " ") then
			guiStaticImageLoadImage(Bild[1], "assets/choose.png")
		else
			if(fileExists("assets/"..text..".jpg")) then
				guiStaticImageLoadImage(Bild[1], "assets/"..text..".jpg")
			else
				guiStaticImageLoadImage(Bild[1], "assets/choose.png")
			end
		end
	end, false)
	---------------------------
	-- BUTTON EVENT HANDLERS --
	---------------------------
	
	-- CREATE HOUSE BUTTON --
	addEventHandler("onClientGUIClick", Knopf[3], function()
		local x, y, z, intx, inty, intz, int, price = guiGetText(Edit[5]), guiGetText(Edit[6]), guiGetText(Edit[7]), guiGetText(Edit[1]), guiGetText(Edit[2]), guiGetText(Edit[3]), guiGetText(Edit[8]), guiGetText(Edit[4])
		if(x == "") or (y == "") or (z == "") or (intx == "") or (inty == "") or (intz == "") then outputChatBox("You must insert a value in all text fields!", 255, 0, 0) return end
		price = tonumber(price)
		if(price < 0) or (price > 10000000) then outputChatBox("Bad Price!", 255, 0, 0) return end
		triggerServerEvent("createNewBusiness", player, x, y, z, int, intx, inty, intz, price)
	end, false)
	
	-- INTERIOR BUTTON --
	addEventHandler("onClientGUIClick", Knopf[1], function()
		local id = tonumber(guiGridListGetItemText(Grid[1], guiGridListGetSelectedItem(Grid[1]), 1))
		if(id == nil) then outputChatBox("You must select a house interior!", 255, 0, 0) return end
		local text = houseInteriors[id]
		local x, y, z, int = gettok(text, 1, string.byte(",")), gettok(text, 2, string.byte(",")), gettok(text, 3, string.byte(",")), gettok(text, 4, string.byte(","))
		guiSetText(Edit[1], x)
		guiSetText(Edit[2], y)
		guiSetText(Edit[3], z)
		guiSetText(Edit[8], int)
	end, false)
	
	-- MY POSITION BUTTON --
	addEventHandler("onClientGUIClick", Knopf[4], function()
		local x, y, z = getElementPosition(player)
		guiSetText(Edit[5], x)
		guiSetText(Edit[6], y)
		guiSetText(Edit[7], z)
	end, false)
	
	-- CANCEL BUTTON --
	addEventHandler("onClientGUIClick", Knopf[2], function()
		Guivar = 0
		showCursor(false)
		destroyElement(Fenster[1])
	end, false)
end)

addEvent("streamBusinessDisplay",true)
addEventHandler("streamBusinessDisplay", getRootElement(), function(ID,Table)
	streamedDisplays[ID] = Table
	bizClientDebug("streamBusinessDisplay id="..tostring(ID).." table="..tostring(type(Table)).." name="..tostring(Table and Table.bName).." price="..tostring(Table and Table.bPrice).." forsell="..tostring(Table and Table.bForSell))
end)
--[[
addEventHandler("onClientRender", getRootElement(), function()
	for index, house in pairs(streamedDisplays) do
		local x, y, z = house["bX"],house["bY"],house["bZ"]
		local x2, y2, z2 = getElementPosition(player)
		if(isLineOfSightClear(x, y, z, x2, y2, z2, true, true, false, true)) then
			z = z+0.5
			local sx, sy = getScreenFromWorldPosition(x, y, z)
			if(sx) and (sy) then
				local distance = getDistanceBetweenPoints3D(x, y, z, x2, y2, z2)
				if(distance < 15) then
					local fontbig = 2-(distance/10)
					if tonumber(house["bLock"]) == 1 then
						lockstate = "Ghofl"
					else
						lockstate = "Baz"
					end
					
					if house["bOwner"] == 0 then
						dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nPrice: $"..convertNumber(tonumber(house["bPrice"])).."\nIn Business "..lockstate.." Ast!", sx+1.5, sy+1.5, sx, sy, tocolor(0, 0, 0, 200), fontbig, "default-bold", "center")
						dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nPrice: $"..convertNumber(tonumber(house["bPrice"])).."\nIn Business "..lockstate.." Ast!", sx, sy, sx, sy, tocolor(105 , 186 , 150,250), fontbig, "default-bold", "center")
					else
						if tonumber(house["bForSell"]) >= 1 then
							dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nVoroodi: $"..convertNumber(tonumber(house["bEnter"])).."\nGheymat Business: $"..convertNumber(tonumber(house["bForSell"])).."\nIn Business "..lockstate.." Ast!", sx+1.5, sy+1.5, sx, sy, tocolor(0, 0, 0, 200), fontbig, "default-bold", "center")
							dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nVoroodi: $"..convertNumber(tonumber(house["bEnter"])).."\nGheymat Business: $"..convertNumber(tonumber(house["bForSell"])).."\nIn Business "..lockstate.." Ast!", sx, sy, sx, sy, tocolor(105 , 186 , 150,250), fontbig, "default-bold", "center")
						else
							dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nVoroodi: $"..convertNumber(tonumber(house["bEnter"])).."\nIn Business "..lockstate.." Ast!", sx+1.5, sy+1.5, sx, sy, tocolor(0, 0, 0, 200), fontbig, "default-bold", "center")
							dxDrawText(""..house["bName"].." ( ID: "..house["bID"].." )\nOwner: "..house["bOwnerName"].."\nVoroodi: $"..convertNumber(tonumber(house["bEnter"])).."\nIn Business "..lockstate.." Ast!", sx, sy, sx, sy, tocolor(105 , 186 , 150,250), fontbig, "default-bold", "center")
						end
					end
				end
			end
		end
	end
end)
--]]

function getMiddleGuiPosition(lol, lol2)

	local sWidth, sHeight = guiGetScreenSize()
 
    local Width,Height = lol, lol2
    local X = (sWidth/2) - (Width/2)
    local Y = (sHeight/2) - (Height/2)
	
	return X, Y, Width, Height
end

function getDistanceBetweenElements(element1, element2)
	local x, y, z = getElementPosition(element1)
	local x1, y1, z1 = getElementPosition(element2)
	return getDistanceBetweenPoints3D(x, y, z, x1, y1, z1)
end


HouseBG1 = guiCreateStaticImage(0.3275, 0.25, 0.325, 0.52, "assets/Dayere.png", true)


HouseIDLabel = guiCreateLabel(0.34, 0.10, 0.32, 0.08, "Pelak: 0", true, HouseBG1)
guiLabelSetColor(HouseIDLabel,200,0,0)
local font0_Rage = guiCreateFont("assets/Rage.ttf", 24)
guiSetFont(HouseIDLabel, font0_Rage)
guiLabelSetHorizontalAlign(HouseIDLabel, "center", false)
guiLabelSetVerticalAlign(HouseIDLabel, "center")
--FrameBox = guiCreateStaticImage(-0.08, 0.12, 0.99, 0.45, "assets/Frame.png", true, HouseBG1)

OwnerLabel = guiCreateLabel(0.22, 0.27, 0.82, 0.17, "Owner:", true, HouseBG1)
local font1_Rage = guiCreateFont("assets/Rage.ttf", 17)
guiSetFont(OwnerLabel, font1_Rage)
guiLabelSetColor(OwnerLabel,180,255,212)
PriceLabel = guiCreateLabel(0.22, 0.34, 0.82, 0.17, "Price:", true, HouseBG1)
guiSetFont(PriceLabel, font1_Rage)
guiLabelSetColor(PriceLabel,180,255,212)
Forsellprice = guiCreateLabel(0.22, 0.48, 0.82, 0.17, "ForSellPrice:", true, HouseBG1)
guiSetFont(Forsellprice, font1_Rage)
guiLabelSetColor(Forsellprice,180,255,212)
ZoneLabel = guiCreateLabel(0.22, 0.41, 0.82, 0.17, "Location:", true, HouseBG1)
guiSetFont(ZoneLabel, font1_Rage)
guiLabelSetColor(ZoneLabel,180,255,212)

local fonRage = guiCreateFont("IRANSans.ttf", 12)

EnterButton = guiCreateButton(0.22,0.61,0.55,0.08,"Vorood",true,HouseBG1)
guiSetFont(EnterButton, fonRage)
guiSetProperty(EnterButton, "NormalTextColour", "FF00FF00")
CloseButton = guiCreateButton(0.22, 0.70, 0.55, 0.08, "Close", true, HouseBG1)
guiSetProperty(CloseButton, "NormalTextColour", "FFFF0000")
PurchaseButton = guiCreateButton(0.6, 0.27, 0.17, 0.06, "Buy", true, HouseBG1)
guiSetProperty(PurchaseButton, "NormalTextColour", "FF00FF00")
guiSetEnabled( PurchaseButton, true )
SellServerButton = guiCreateButton(0.6, 0.34, 0.17, 0.06, "Sell", true, HouseBG1)
guiSetProperty(SellServerButton, "NormalTextColour", "FFFF0000")

guiSetFont(CloseButton, fonRage)
guiSetFont(PurchaseButton, fonRage)
guiSetFont(SellServerButton, fonRage)


guiSetProperty(HouseBG1,"Visible","False")

closeTimer = {}

nowBizID = 0

local businessBrowser,businessBrowserReady,businessPanelVisible=nil,false,false
local businessPanelSizeW,businessPanelSizeH=640,390
local pendingBusinessData=nil

local function hideBusinessPanel()
	businessPanelVisible=false
	if isElement(businessBrowser) then focusBrowser(nil) end
	guiSetProperty(HouseBG1,"Visible","False")
	showCursor(false)
end

local function showBusinessPanel(data)
	if type(data) ~= "table" then
		bizClientDebug("Invalid business panel data: "..tostring(data))
		return
	end
	if not businessBrowserReady or not isElement(businessBrowser) then
		bizClientDebug("CEF not ready; queue panel data="..tostring(toJSON(data)))
		pendingBusinessData=data
		return
	end
	pendingBusinessData=nil
	businessPanelVisible=true
	guiSetProperty(HouseBG1,"Visible","False")
	showCursor(true)
	focusBrowser(businessBrowser)
	local encoded = toJSON(data)
	local js = "if(typeof window.showBusiness === 'function'){window.showBusiness("..tostring(encoded)..");}else{console.log('TORONTO BIZ: showBusiness is not ready');}"
	bizClientDebug("Sending data to CEF: "..tostring(encoded))
	local executed = executeBrowserJavascript(businessBrowser,js)
	bizClientDebug("CEF execute result="..tostring(executed).." url="..tostring(getBrowserURL(businessBrowser)))
end

addEventHandler("onClientResourceStart",resourceRoot,function()
	addEvent("biz:cefDebug",true)
	businessBrowser=createBrowser(businessPanelSizeW,businessPanelSizeH,true,true)
	addEventHandler("biz:cefDebug",root,function(kind,message,sourceFile,lineNumber)
		bizClientDebug("CEF "..tostring(kind)..": "..tostring(message).." file="..tostring(sourceFile).." line="..tostring(lineNumber).." source="..tostring(source))
	end)
	addEventHandler("onClientBrowserCreated",businessBrowser,function()
		bizClientDebug("CEF browser created")
		local loaded = loadBrowserURL(source,"http://mta/local/business.html")
		bizClientDebug("loadBrowserURL result="..tostring(loaded))
	end)
	addEventHandler("onClientBrowserDocumentReady",businessBrowser,function()
		businessBrowserReady=true
		bizClientDebug("CEF document ready")
		if pendingBusinessData then showBusinessPanel(pendingBusinessData) end
	end)
end)

local function handleBusinessAction(action)
	if not businessPanelVisible then return end
	if action=="enter" then
		if canEnter then
			GUIClicked()
			hideBusinessPanel()
			triggerServerEvent("requestTeleportToBiz",localPlayer,localPlayer,nowBizID)
		else
			HouseLocked()
			notfSys:addNotification(enterReason or "Biz Gofle!","warning")
		end
	elseif action=="buy" then
		if canPurchase then
			GUIClicked()
			triggerServerEvent("requestBuyBiz",localPlayer,localPlayer,nowBizID)
		else
			ErrorSound()
			notfSys:addNotification("In Business Saheb Dare!","warning")
		end
	elseif action=="sell" then
		if canSell then
			GUIClicked()
			triggerServerEvent("requestSellSvBiz",localPlayer,localPlayer,nowBizID)
		else
			ErrorSound()
			notfSys:addNotification("Shoma Sahebe In Business Nisti!","warning")
		end
	elseif action=="cancel" then
		hideBusinessPanel()
	end
end

addEventHandler("onClientResourceStop",resourceRoot,function()
	if isElement(businessBrowser) then destroyElement(businessBrowser) end
	businessPanelVisible=false
end)

addEvent("closeBizPage",true)
addEventHandler("closeBizPage",getLocalPlayer(),function(p)
	hideBusinessPanel()
end)

addEvent("showHousePage",true)
addEventHandler("showHousePage",root,function(thePlayer,State,ID,Owner,Zone,Price,LockState,Forsells,BizName,BizX,BizY,BizZ,EntryFee)
	bizClientDebug("showHousePage received source="..tostring(source).." playerArg="..tostring(thePlayer).." localPlayer="..tostring(localPlayer).." state="..tostring(State).." ID="..tostring(ID).." owner="..tostring(Owner).." zone="..tostring(Zone).." price="..tostring(Price).." lock="..tostring(LockState).." forsell="..tostring(Forsells).." name="..tostring(BizName).." xyz="..tostring(BizX)..","..tostring(BizY)..","..tostring(BizZ).." entry="..tostring(EntryFee))
	if thePlayer == localPlayer then
		if closeTimer[localPlayer] then
			killTimer(closeTimer[localPlayer])
			closeTimer[localPlayer]=nil
		end
		nowBizID=tonumber(ID)
		canClose=true
		canEnter=tonumber(LockState)~=1
		enterReason="Biz Gofle!"
		canPurchase=true
		canSell=Owner==getPlayerName(localPlayer)
		local businessData=streamedDisplays[nowBizID] or {}
		bizClientDebug("Matched streamed data for ID="..tostring(nowBizID).." exists="..tostring(streamedDisplays[nowBizID]~=nil).." streamedName="..tostring(businessData.bName).." streamedPrice="..tostring(businessData.bPrice).." streamedOwner="..tostring(businessData.bOwner).." streamedEntry="..tostring(businessData.bEnter))
		local function cleanNumber(value)
			return convertNumber(tostring(tonumber(value) or 0))
		end
		local function cleanCoordinate(value)
			return string.format("%.4f", tonumber(value) or 0)
		end
		local displayForSale = tonumber(Forsells)
		if displayForSale == nil then displayForSale = tonumber(businessData.bForSell) or 0 end
		local displayPrice = tonumber(Price)
		if displayPrice == nil then displayPrice = tonumber(businessData.bPrice) or 0 end
		-- اگر قیمت پایه خالی باشد ولی بیز برای فروش ثبت شده باشد، همان مبلغ خرید نمایش داده شود.
		if displayPrice <= 0 and displayForSale > 0 then displayPrice = displayForSale end

		local data={
			id=tostring(nowBizID or 0),
			name=tostring(BizName or businessData.bName or ("BUSINESS "..tostring(nowBizID or ""))),
			owner=tostring(Owner or businessData.bOwnerName or "Malek"),
			forSale=(tonumber(businessData.bOwner) or 0)<=0 or displayForSale>0,
			zone=tostring(Zone or "Unknown"),
			x=cleanCoordinate(BizX or businessData.bX),
			y=cleanCoordinate(BizY or businessData.bY),
			z=cleanCoordinate(BizZ or businessData.bZ),
			price=cleanNumber(displayPrice),
			entry=cleanNumber(1000),
			forsell=cleanNumber(displayForSale),
			canEnter=canEnter,
			canBuy=canPurchase,
			canSell=canSell
		}
		bizClientDebug("Final panel payload="..tostring(toJSON(data)))
		showBusinessPanel(data)
		closeTimer[localPlayer]=nil
		canClose=true
	end
end)

function GUIClicked()
	local SoundClick = playSound("assets/Click.mp3",false)
	setSoundVolume(SoundClick,1.00)
end

function HouseLocked()
	local SoundClick = playSound("assets/Locked.mp3",false)
	setSoundVolume(SoundClick,1.00)
end

function HouseEntered()
	local SoundClick = playSound("assets/Enter.mp3",false)
	setSoundVolume(SoundClick,1.00)
end

function ErrorSound()
	local SoundClick = playSound("assets/Error.mp3",false)
	setSoundVolume(SoundClick,1.00)
end

addEvent("playErrorSoundEffect",true)
addEventHandler("playErrorSoundEffect",getLocalPlayer(),function()
	ErrorSound()
end)

addEventHandler("onClientRender",root,function()
	if businessPanelVisible and businessBrowserReady and isElement(businessBrowser) then
		local sx,sy=guiGetScreenSize()
		dxDrawImage((sx-businessPanelSizeW)/2,(sy-businessPanelSizeH)/2,businessPanelSizeW,businessPanelSizeH,businessBrowser,0,0,0,tocolor(255,255,255,255),true)
	end
end)

addEventHandler("onClientCursorMove",root,function(_,_,ax,ay)
	if not businessPanelVisible or not isElement(businessBrowser) then return end
	local sx,sy=guiGetScreenSize()
	local x,y=(sx-businessPanelSizeW)/2,(sy-businessPanelSizeH)/2
	if ax>=x and ax<=x+businessPanelSizeW and ay>=y and ay<=y+businessPanelSizeH then
		injectBrowserMouseMove(businessBrowser,ax-x,ay-y)
	else
		injectBrowserMouseMove(businessBrowser,-1,-1)
	end
end)

addEventHandler("onClientClick",root,function(button,state,ax,ay)
	if not businessPanelVisible or button~="left" or state~="down" then return end
	local sx,sy=guiGetScreenSize()
	local x,y=(sx-businessPanelSizeW)/2,(sy-businessPanelSizeH)/2
	if ax<x or ax>x+businessPanelSizeW or ay<y or ay>y+businessPanelSizeH then return end
	local bx,by=ax-x,ay-y
	-- Buttons in the right-hand business actions column.
	if bx>=340 and bx<=605 then
		if by>=140 and by<=188 then handleBusinessAction("enter")
		elseif by>=191 and by<=239 then handleBusinessAction("buy")
		elseif by>=242 and by<=290 then handleBusinessAction("sell")
		elseif by>=293 and by<=341 then handleBusinessAction("cancel")
		else
			injectBrowserMouseMove(businessBrowser,bx,by)
			injectBrowserMouseDown(businessBrowser,"left")
		end
		cancelEvent()
		return
	end
	injectBrowserMouseMove(businessBrowser,bx,by)
	injectBrowserMouseDown(businessBrowser,"left")
end)

addEventHandler("onClientClick",root,function(button,state,ax,ay)
	if businessPanelVisible and button=="left" and state=="up" and isElement(businessBrowser) then
		local sx,sy=guiGetScreenSize()
		local x,y=(sx-businessPanelSizeW)/2,(sy-businessPanelSizeH)/2
		if ax>=x and ax<=x+businessPanelSizeW and ay>=y and ay<=y+businessPanelSizeH then
			injectBrowserMouseUp(businessBrowser,"left")
		end
	end
end)

addEventHandler("onClientKey",root,function(key,press)
	if not businessPanelVisible or not press then return end
	if key=="escape" then
		cancelEvent()
		handleBusinessAction("cancel")
	elseif key=="enter" then
		cancelEvent()
		handleBusinessAction("enter")
	end
end)

addEvent("hideHousePage",true)
addEventHandler("hideHousePage",getLocalPlayer(),function(thePlayer,SoundState)
	if thePlayer == localPlayer then
		hideBusinessPanel()
		if SoundState and SoundState==1 then HouseEntered() end
	end
end)

-- Modern CEF market shop.
-- Keep CEF responsible for static UI only; MTA drives the panel animation every game frame.
local shopBrowser, shopBrowserReady = nil, false
local shopVisible, shopRenderVisible = false, false
local shopLoadAttempts = 0
local shopHudComponents = {"ammo","armour","breath","clock","health","money","radar","vehicle_name","weapon","radio","wanted","area_name","crosshair"}
local shopPreviousHud = nil
local shopPreviousChatVisible = nil

local function setShopGameHudHidden(hidden)
 if hidden then
  if not shopPreviousHud then
   shopPreviousHud = {}
   for _,component in ipairs(shopHudComponents) do
    shopPreviousHud[component] = isPlayerHudComponentVisible(component)
   end
   shopPreviousChatVisible = isChatVisible()
  end
  showChat(false)
  for _,component in ipairs(shopHudComponents) do setPlayerHudComponentVisible(component,false) end
 else
  if shopPreviousHud then
   for component,wasVisible in pairs(shopPreviousHud) do setPlayerHudComponentVisible(component,wasVisible) end
   shopPreviousHud = nil
  end
  if shopPreviousChatVisible ~= nil then
   showChat(shopPreviousChatVisible)
   shopPreviousChatVisible = nil
  end
 end
end
local shopWidth, shopHeight = 1100, 720
local shopAnimProgress, shopAnimFrom, shopAnimTarget = 0, 0, 0
local shopAnimStarted, shopAnimDuration = 0, 220

local function setShopAnimation(target)
	target = target == 1 and 1 or 0
	shopAnimFrom = shopAnimProgress
	shopAnimTarget = target
	shopAnimStarted = getTickCount()
	shopAnimDuration = math.max(1, 220 * math.abs(shopAnimTarget - shopAnimFrom))
	shopRenderVisible = true
end

local function closeMarketShop()
	shopVisible = false
	setShopGameHudHidden(false)
	if isElement(shopBrowser) then
		executeBrowserJavascript(shopBrowser, "if(window.closeShop)window.closeShop();")
	end
	setShopAnimation(0)
end

local function openMarketShop()
	shopVisible = true
	shopRenderVisible = true
	setShopGameHudHidden(true)
	showCursor(true)
	if isElement(shopBrowser) then
		focusBrowser(shopBrowser)
		if shopBrowserReady then executeBrowserJavascript(shopBrowser, "if(window.openShop)window.openShop();") end
	end
	setShopAnimation(1)
end

addEvent("shop:ready", true)
addEventHandler("shop:ready", root, function()
	shopBrowserReady = true
	bizClientDebug("Shop CEF handshake received.")
	if shopVisible and isElement(shopBrowser) then
		focusBrowser(shopBrowser)
		executeBrowserJavascript(shopBrowser, "if(window.openShop)window.openShop();")
	end
end)

addEvent("shop:close", true)
addEventHandler("shop:close", root, closeMarketShop)

addEvent("shop:buy", true)
addEventHandler("shop:buy", root, function(itemID)
	if not shopVisible then return end
	itemID = tonumber(itemID)
	if not itemID then return end
	triggerServerEvent("requestBuyFromMarket", localPlayer, localPlayer, itemID)
end)

addEvent("iwantmarket", true)
addEventHandler("iwantmarket", localPlayer, function(thePlayer, action)
	if thePlayer ~= localPlayer then return end
	if action == "show" then
		openMarketShop()
	elseif action == "hide" then
		closeMarketShop()
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	shopBrowser = createBrowser(shopWidth, shopHeight, true, true)
	if not isElement(shopBrowser) then
		bizClientDebug("Shop CEF browser creation failed.")
		return
	end
	addEventHandler("onClientBrowserCreated", shopBrowser, function()
		bizClientDebug("Shop CEF browser created.")
		shopLoadAttempts = shopLoadAttempts + 1
		loadBrowserURL(source, "http://mta/local/ShopUI/index.html")
	end)
	addEventHandler("onClientBrowserDocumentReady", shopBrowser, function()
		shopBrowserReady = true
		shopLoadAttempts = 0
		bizClientDebug("Shop CEF document ready.")
		if shopVisible then
			focusBrowser(shopBrowser)
			executeBrowserJavascript(shopBrowser, "if(window.openShop)window.openShop();")
		end
	end)
	addEventHandler("onClientBrowserFailed", shopBrowser, function(url)
		bizClientDebug("Shop CEF failed to load: "..tostring(url))
		if shopLoadAttempts < 3 then
			setTimer(function()
				if isElement(shopBrowser) and not shopBrowserReady then
					shopLoadAttempts = shopLoadAttempts + 1
					bizClientDebug("Retrying Shop CEF load, attempt "..tostring(shopLoadAttempts))
					loadBrowserURL(shopBrowser, "http://mta/local/ShopUI/index.html")
				end
			end, 1200, 1)
		end
	end)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	setShopGameHudHidden(false)
end)

local function getShopBrowserRect()
	local sx, sy = guiGetScreenSize()
	local scale = math.min(1, (sx - 40) / shopWidth, (sy - 40) / shopHeight)
	scale = math.max(0.45, scale)
	local w, h = shopWidth * scale, shopHeight * scale
	return (sx - w) / 2, (sy - h) / 2, w, h, scale
end

addEventHandler("onClientRender", root, function()
	if not shopRenderVisible or not shopBrowserReady or not isElement(shopBrowser) then return end

	-- Same approach as the smooth /id card: tick-based easing in MTA, CEF stays static.
	local elapsed = getTickCount() - shopAnimStarted
	local linear = math.min(1, math.max(0, elapsed / shopAnimDuration))
	local eased = linear * linear * (3 - 2 * linear)
	shopAnimProgress = shopAnimFrom + (shopAnimTarget - shopAnimFrom) * eased

	local x, y, w, h, scale = getShopBrowserRect()
	local alpha = math.floor(255 * shopAnimProgress)
	local yOffset = (1 - shopAnimProgress) * 18 * scale
	dxDrawImage(x, y + yOffset, w, h, shopBrowser, 0, 0, 0,
		tocolor(255, 255, 255, alpha), true)

	if linear >= 1 then
		shopAnimProgress = shopAnimTarget
		if shopAnimTarget == 0 then
			shopRenderVisible = false
			focusBrowser(nil)
			showCursor(false)
		end
	end
end)

addEventHandler("onClientCursorMove", root, function(_, _, absoluteX, absoluteY)
	if not shopVisible or not isElement(shopBrowser) then return end
	local x, y, w, h, scale = getShopBrowserRect()
	if absoluteX >= x and absoluteX <= x + w and absoluteY >= y and absoluteY <= y + h then
		injectBrowserMouseMove(shopBrowser, (absoluteX - x) / scale, (absoluteY - y) / scale)
	else
		injectBrowserMouseMove(shopBrowser, -1, -1)
	end
end)

addEventHandler("onClientClick", root, function(button, state, absoluteX, absoluteY)
	if not shopVisible or not isElement(shopBrowser) then return end
	if button ~= "left" then return end
	local x, y, w, h, scale = getShopBrowserRect()
	if absoluteX < x or absoluteX > x + w or absoluteY < y or absoluteY > y + h then return end
	injectBrowserMouseMove(shopBrowser, (absoluteX - x) / scale, (absoluteY - y) / scale)
	if state == "down" then
		injectBrowserMouseDown(shopBrowser, "left")
	elseif state == "up" then
		injectBrowserMouseUp(shopBrowser, "left")
	end
	cancelEvent()
end)

addEventHandler("onClientKey", root, function(key, press)
	if not shopVisible or not press then return end
	if key == "escape" then
		cancelEvent()
		closeMarketShop()
	end
end)

WeaponBG = guiCreateStaticImage(0.34, 0.22, 0.31, 0.55, "assets/Weapon/BG.png", true)

WeaponButton = {}

WeaponButton[30] = guiCreateStaticImage(0.07, 0.30, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[31] = guiCreateStaticImage(0.56, 0.30, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[27] = guiCreateStaticImage(0.56, 0.46, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[28] = guiCreateStaticImage(0.56, 0.62, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[26] = guiCreateStaticImage(0.56, 0.78, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[33] = guiCreateStaticImage(0.07, 0.78, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[29] = guiCreateStaticImage(0.07, 0.62, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WeaponButton[24] = guiCreateStaticImage(0.07, 0.46, 0.37, 0.08, "assets/Click.png", true, WeaponBG)
WepClose = guiCreateStaticImage(0.04, 0.05, 0.12, 0.12, "assets/Click.png", true, WeaponBG)

WeaponID = {}

for i=1,50 do
	if WeaponButton[i] then
		WeaponID[WeaponButton[i]] = i
	end
end

WeaponPrice = {}
WeaponPrice[30] = 1400
WeaponPrice[31] = 1800
WeaponPrice[27] = 800
WeaponPrice[28] = 1300
WeaponPrice[29] = 700
WeaponPrice[26] = 1100
WeaponPrice[33] = 1000
WeaponPrice[24] = 1500


guiSetProperty(WeaponBG,"Visible","False")

addEvent("showWeapons",true)
addEventHandler("showWeapons",getLocalPlayer(),function(thePlayer)
	if ( thePlayer == getLocalPlayer() ) then
		guiSetProperty(WeaponBG,"Visible","True")
		showCursor(true)
	end
end)

addEvent("hideWeapons",true)
addEventHandler("hideWeapons",getLocalPlayer(),function(thePlayer)
	if ( thePlayer == getLocalPlayer() ) then
		guiSetProperty(WeaponBG,"Visible","False")
		showCursor(false)
	end
end)

addEventHandler("onClientGUIClick",getRootElement(),function(thePlayer)
	if source == WepClose then
		guiSetProperty(WeaponBG,"Visible","False")
		showCursor(false)
		GUIClicked()
	else
		if WeaponID[source] then
			triggerServerEvent("clientWantBuyGun",getLocalPlayer(),getLocalPlayer(),WeaponID[source],WeaponPrice[WeaponID[source]])
			GUIClicked()
		end
	end
end)


skingui = {}
local screenW ,screenH = guiGetScreenSize()
skingui["bg"] = guiCreateStaticImage(0.34, 0.7, 0.40, 0.25, "BackGround.png", true)

skingui["next"] = guiCreateStaticImage(0.72, 0.4, 0.14, 0.21, "right.png", true, skingui["bg"])
local Font111 = guiCreateFont("font1.ttf", 18)


skingui["previous"] = guiCreateStaticImage(0.15, 0.4, 0.14, 0.21, "left.png", true, skingui["bg"])

skingui["cancel"] = guiCreateStaticImage(0.37, 0.38, 0.28, 0.28, "close.png", true, skingui["bg"])

skingui["text"] = guiCreateLabel(0.2, 0.16, 0.65, 0.2,"Press ((Enter)) For Select Skin",true,skingui["bg"])
guiSetFont(skingui["text"], Font111)

guiSetVisible(skingui["bg"],false)
--guiSetProperty(skingui["text"], "NormalTextColour", "FF3CF237")    


vippoint = 0
genderp = nil
addEvent("toggleskinshop",true)
addEventHandler("toggleskinshop",getLocalPlayer(),function(thePlayer,booling,vip,gender)
	guiSetVisible(skingui["bg"],booling)
	showCursor(booling)
	myindex = 1
	if booling == true then
		skinshop()
	end
	if tonumber(gender) == 1 then 
		genderp = 0
	elseif tonumber(gender) == 2 then 
		genderp = 1
	end
	vippoint = tonumber(vip)
	
	
end)

function skinshop()
	if not myskin then
		myskin = createPed(skintable[myindex][1],224.7765625,-4.537109375,1002.2109375)
		setElementRotation(myskin,0,0,180)
		setElementInterior(myskin,5)
		setElementData(myskin,"PedGM",true)
		setElementFrozen(myskin,true)
		setCameraMatrix(224.7568359375,-9.3720703125,1002.2109375,224.7568359375,-9.3720703125,1002.2109375)
	end
end
myskin = nil
myindex = 1
--Argument 3 Table Male Or Female = 0 Man , 1 Female
skintable = {
{10,1,1},{11,1,1},{13,1,1},{15,0,0},{16,0,0},{17,1,0},{18,0,1},{19,0,0},{20,1,0},{22,1,0},{25,1,0},{28,1,0},{32,1,0},{33,1,0},{35,0,0},
{37,0,0},{39,1,1},{44,1,0},{45,0,0},{46,0,0},{49,1,0},{51,1,0},{52,1,0},{54,1,1},{58,1,0},{60,1,0},
{62,0,0},{76,1,1},{78,0,0},{79,0,0},{80,0,0},{81,1,0},{83,0,0},{84,0,0},{90,1,1},{91,0,1},{95,0,0},{100,1,1},{105,1,1},{111,0,0},{118,0,0},{121,0,0},
{126,0,0},{131,1,1},{132,0,0},{134,1,0},{135,0,0},{136,1,0},{137,0,0},{142,0,0},{145,1,1},{148,0,1},
{150,1,1},{151,1,1},{159,0,1},{160,0,0},{168,0,0},{169,1,1},{183,0,1},{190,1,1},{199,0,1},{203,1,0},{213,1,0},{215,0,1},{216,0,1},
{219,1,0},{220,1,0},{221,0,0},{222,1,0},{228,1,0},{229,0,0},{231,1,1},{234,1,0},{236,1,0},{237,1,1},{239,0,0},{247,0,0},{252,1,0},{254,0,0},{264,1,0},{263,1,1},
}

addEventHandler("onClientGUIClick",getRootElement(),function()
	if source == skingui["cancel"] then
		GUIClicked()
		triggerServerEvent("cancelskin",player,player)
		guiSetVisible(skingui["bg"],false)
		showCursor(false)
		myindex = 1
		destroyElement(myskin)
		myskin = nil
	elseif source == skingui["next"] then
		GUIClicked()
		if myindex < #skintable then
			myindex = myindex + 1
			setElementModel(myskin,skintable[myindex][1])
		end
	elseif source == skingui["previous"] then
		GUIClicked()
		if myindex >= 2 then
			myindex = myindex - 1
			setElementModel(myskin,skintable[myindex][1])
		end
	end
end)

bindKey("enter","down",function()
	if myskin then
		local skinid = tonumber(skintable[myindex][1])
		

				if vippoint >= tonumber(skintable[myindex][2]) then
					if tonumber(skintable[myindex][3]) == genderp then 
						
						local skinid = tonumber(skintable[myindex][1])
						triggerServerEvent("buyskin",player,player,skinid)
						guiSetVisible(skingui["bg"],false)
						showCursor(false)
						myindex = 1
						destroyElement(myskin)
						myskin = nil
					
					else 
						notfSys:addNotification("In Skin Be Gensiat Shoma Nemikhorad","error")
					end
					

				else
					notfSys:addNotification("Baraye Kharide In Skin Bayad VIP Bashid!","error")
				end
				
	end
end)

addEvent("checkskinshop",true)
addEventHandler("checkskinshop",getLocalPlayer(),function()
	if myskin then
	triggerServerEvent("cancelskin",player,player)
	guiSetVisible(skingui["bg"],false)
	showCursor(false)
	myindex = 1
	destroyElement(myskin)
	myskin = nil
	end
end)

triggerServerEvent("loadbizzesfromsv",getLocalPlayer(),getLocalPlayer())

function leftsync()
	triggerServerEvent("syncRahnama",player,player,"left")
end

function rightsync()
	triggerServerEvent("syncRahnama",player,player,"right")
end

bindKey("[","down",leftsync)
bindKey("]","down",rightsync)



