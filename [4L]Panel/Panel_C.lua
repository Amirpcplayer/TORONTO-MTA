-- F1 redesign: image-based UI. Layout values are relative to the main panel.
local sx, sy = guiGetScreenSize()
local panel = { x=sx*0.10, y=sy*0.05, w=sx*0.80, h=sy*0.90 }

-- Change these values to reposition/resize UI elements.
local UI = {
    bg={x=0,y=0,w=1,h=1},
    profile={x=0.035,y=0.035,w=0.17,h=0.20},
    avatar={x=0.055,y=0.055,w=0.13,h=0.15},
    statsBg={x=0.035,y=0.255,w=0.30,h=0.68},
    shopBg={x=0.36,y=0.255,w=0.60,h=0.68},
    settingBg={x=0.36,y=0.255,w=0.60,h=0.68},
    settingButton={x=0.50,y=0.00,w=0.50,h=0.50},
    profileBack={x=0.50,y=0.50,w=0.50,h=0.50},
    stats={
        {label="Money",key="Money",x=0.055,y=0.285,w=0.25,h=0.043},
        {label="Bank-Money",key="Bank-Money",x=0.055,y=0.342,w=0.25,h=0.043},
        {label="Gold",key="Gold",x=0.055,y=0.399,w=0.25,h=0.043},
        {label="Member-ShipDays",key="Member-ShipDays",x=0.055,y=0.456,w=0.25,h=0.043},
        {label="Fac/Fam",key="Fac/Fam",x=0.055,y=0.513,w=0.25,h=0.043},
        {label="Spawn",key="Spawn",x=0.055,y=0.570,w=0.25,h=0.043},
        {label="Respect",key="Respect",x=0.055,y=0.627,w=0.25,h=0.043},
        {label="Lvl",key="Lvl",x=0.055,y=0.684,w=0.25,h=0.043},
        {label="Phone-Number",key="Phone-Number",x=0.055,y=0.741,w=0.25,h=0.043},
        {label="Car-Slot",key="Car-Slot",x=0.055,y=0.798,w=0.25,h=0.043},
        {label="Warns",key="Warns",x=0.055,y=0.855,w=0.25,h=0.043}
    },
    shop={
        {id="CarSlot",label="Car-Slot",x=0.405,y=0.315,w=0.23,h=0.075},
        {id="ChangeName",label="Change_Name",x=0.655,y=0.315,w=0.25,h=0.075},
        {id="VIP30",label="VIP - 30Day",x=0.405,y=0.415,w=0.23,h=0.075},
        {id="ColorName",label="Color-Name",x=0.655,y=0.415,w=0.25,h=0.075},
        {id="ClearFP",label="ClearFP-30",x=0.405,y=0.515,w=0.23,h=0.075},
        {id="SpeakerMonth",label="Speaker-30Day",x=0.655,y=0.515,w=0.25,h=0.075},
        {id="SpeakerYear",label="Speaker-Life",x=0.53,y=0.615,w=0.23,h=0.075}
    },
    spawn={
        {id="Civilian",label="Civilian",x=0.405,y=0.39,w=0.23,h=0.09},
        {id="Faction",label="Fac/Fam",x=0.655,y=0.39,w=0.23,h=0.09},
        {id="House",label="House",x=0.53,y=0.53,w=0.23,h=0.09}
    }
}
local assets={
    bg="Imgs/BG.png", profile="Imgs/profile.png", stats="Imgs/Info_Stats.png",
    shop="Imgs/F1_Shop.png", setting="Imgs/Setting.png",
    settingBg="Imgs/Setting_Panel.png", back="Imgs/Profile_Back.png"
}
local opened=false
local page="shop"
local statsData={}
local colorPickerPending=false
local nameWindow,nameEdit

-- Custom font used by all DX-drawn text in the F1 profile panel.
local profileFont = dxCreateFont("Fonts/Bold.otf", 14, false, "antialiased") or "default-bold"

local function bounds(r)
    return panel.x+r.x*panel.w,panel.y+r.y*panel.h,r.w*panel.w,r.h*panel.h
end
local function hit(r,mx,my)
    local x,y,w,h=bounds(r)
    return mx>=x and mx<=x+w and my>=y and my<=y+h
end
local function drawImage(path,r)
    local x,y,w,h=bounds(r)
    if fileExists(path) then dxDrawImage(x,y,w,h,path) end
end
-- Load the character portrait as a DX texture from the ID resource.
-- dxDrawImage receives a material, not a repeatedly resolved file path.
local avatarTextures = {}
local currentAvatarModel

local function getAvatarTexture()
    local model = tonumber(getElementModel(localPlayer)) or 0
    currentAvatarModel = model

    if isElement(avatarTextures[model]) then
        return avatarTextures[model]
    end

    local path = ":ID/Files/Avatars/" .. model .. ".png"
    if not fileExists(path) then
        path = ":ID/Files/Avatars/None.png"
    end

    if fileExists(path) then
        local texture = dxCreateTexture(path, "argb", true, "clamp")
        if texture then
            avatarTextures[model] = texture
            return texture
        end
        outputDebugString("[F1] Failed to create avatar texture: " .. path, 2)
    else
        outputDebugString("[F1] Avatar file not found in ID resource: " .. path, 2)
    end
    return false
end
local function drawLabel(label,value,r,hover)
    local x,y,w,h=bounds(r)
    dxDrawText(label..": "..tostring(value or "-"),x+5,y,w-10,h,
        hover and tocolor(90,205,255,255) or tocolor(255,255,255,245),
        1.05,profileFont,"left","center",true,false,false,true)
end
local function renderPanel()
    if not opened then return end
    drawImage(assets.bg,UI.bg)
    drawImage(assets.profile,UI.profile)
    local avatarTexture = getAvatarTexture()
    if avatarTexture then
        local ax,ay,aw,ah = bounds(UI.avatar)
        dxDrawImage(ax,ay,aw,ah,avatarTexture,0,0,0,tocolor(255,255,255,255),true)
    end
    drawImage(assets.stats,UI.statsBg)
    for _,item in ipairs(UI.stats) do
        drawLabel(item.label,statsData[item.key],item,isCursorShowing() and (function()
            local cx,cy=getCursorPosition()
            return cx and hit(item,cx*sx,cy*sy)
        end)())
    end
    if page=="shop" then
        drawImage(assets.shop,UI.shopBg)
        for _,item in ipairs(UI.shop) do
            local x,y,w,h=bounds(item)
            local cx,cy=getCursorPosition()
            local hovered=isCursorShowing() and cx and hit(item,cx*sx,cy*sy)
            dxDrawText(item.label,x,y,w,h,hovered and tocolor(90,205,255,255) or tocolor(255,255,255,245),
                1.15,profileFont,"center","center",true,false,false,true)
        end
    else
        drawImage(assets.settingBg,UI.settingBg)
        for _,item in ipairs(UI.spawn) do
            local x,y,w,h=bounds(item)
            local cx,cy=getCursorPosition()
            local hovered=isCursorShowing() and cx and hit(item,cx*sx,cy*sy)
            dxDrawText(item.label,x,y,w,h,hovered and tocolor(90,205,255,255) or tocolor(255,255,255,245),
                1.15,profileFont,"center","center",true,false,false,true)
        end
    end

end
addEventHandler("onClientRender",root,renderPanel)

-- Draw navigation buttons in a separate render handler so page content
-- can never hide either button when switching between Shop and Settings.
local function renderNavigationButtons()
    if not opened then return end
    drawImage(assets.setting,UI.settingButton)
    drawImage(assets.back,UI.profileBack)
end
addEventHandler("onClientRender",root,renderNavigationButtons)

addEvent("SendDataToClientForStats",true)
addEventHandler("SendDataToClientForStats",root,function(data)
    if type(data)=="table" then statsData=data end
end)

local allowedChars={}
for c in ("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#@.-_"):gmatch(".") do allowedChars[c]=true end
local function validName(name)
    if type(name)~="string" or #name<3 or #name>22 then return false end
    for c in name:gmatch(".") do if not allowedChars[c] then return false end end
    return true
end
local function openNameDialog()
    if isElement(nameWindow) then destroyElement(nameWindow) end
    nameWindow=guiCreateWindow((sx-430)/2,(sy-190)/2,430,190,"Change Name",false)
    guiWindowSetSizable(nameWindow,false)
    nameEdit=guiCreateEdit(18,42,394,34,"",false,nameWindow)
    local check=guiCreateButton(18,105,190,42,"Check Name",false,nameWindow)
    local change=guiCreateButton(222,105,190,42,"Change Name",false,nameWindow)
    addEventHandler("onClientGUIClick",check,function()
        local value=guiGetText(nameEdit)
        if validName(value) then triggerServerEvent("RequestCheckName",localPlayer,value)
        else exports["[4L]Notification"]:addNotification("* Name is invalid! *","error") end
    end,false)
    addEventHandler("onClientGUIClick",change,function()
        local value=guiGetText(nameEdit)
        if validName(value) then triggerServerEvent("RequestChangeName",localPlayer,value)
        else exports["[4L]Notification"]:addNotification("* Name is invalid! *","error") end
    end,false)
end

local function chooseShop(id)
    if id=="CarSlot" then triggerServerEvent("CarSlot",localPlayer)
    elseif id=="ChangeName" then openNameDialog()
    elseif id=="VIP30" then triggerServerEvent("VIP30",localPlayer)
    elseif id=="ColorName" then
        triggerServerEvent("ColorName",localPlayer)
        if exports["[4L]Cpicker2"] then exports["[4L]Cpicker2"]:openPicker(localPlayer,"#ffffff","Change Color Name") end
    elseif id=="ClearFP" then triggerServerEvent("ClearFP",localPlayer)
    elseif id=="SpeakerMonth" then triggerServerEvent("SpeakerMonth",localPlayer)
    elseif id=="SpeakerYear" then triggerServerEvent("SpeakerYear",localPlayer) end
end
addEventHandler("onClientClick",root,function(button,state,mx,my)
    if not opened or button~="left" or state~="down" then return end
    if page=="shop" then
        if hit(UI.settingButton,mx,my) then page="settings"; playSound("Sounds/Click.mp3"); return end
        for _,item in ipairs(UI.shop) do
            if hit(item,mx,my) then chooseShop(item.id); playSound("Sounds/Click.mp3"); return end
        end
    else
        if hit(UI.profileBack,mx,my) then page="shop"; playSound("Sounds/Click.mp3"); return end
        for _,item in ipairs(UI.spawn) do
            if hit(item,mx,my) then
                triggerServerEvent(item.id,localPlayer)
                opened=false; showCursor(false)
                setElementData(localPlayer,"disAll",false); showChat(true); setPlayerHudComponentVisible("radar",true)
                playSound("Sounds/Click.mp3")
                return
            end
        end
    end
end)

addEvent("onColorPickerOK2",true)
addEventHandler("onColorPickerOK2",root,function(element,hex)
    triggerServerEvent("setColorName",localPlayer,hex)
end)

local function toggleF1()
    opened=not opened
    showCursor(opened)
    if opened then
        page="shop"
        triggerServerEvent("requestDataFromServer",localPlayer)
        setElementData(localPlayer,"disAll",true); showChat(false); setPlayerHudComponentVisible("radar",false)
    else
        if isElement(nameWindow) then destroyElement(nameWindow); nameWindow=nil end
        setElementData(localPlayer,"disAll",false); showChat(true); setPlayerHudComponentVisible("radar",true)
    end
end
bindKey("F1","down",toggleF1)
addEventHandler("onClientKey",root,function(key,press)
    if opened and press and key=="escape" then
        if isElement(nameWindow) then destroyElement(nameWindow); nameWindow=nil
        else toggleF1() end
        cancelEvent()
    end
end)
addEventHandler("onClientResourceStop",resourceRoot,function()
    if opened then showCursor(false); showChat(true); setPlayerHudComponentVisible("radar",true) end
    for _, texture in pairs(avatarTextures) do
        if isElement(texture) then destroyElement(texture) end
    end
    avatarTextures = {}
end)
