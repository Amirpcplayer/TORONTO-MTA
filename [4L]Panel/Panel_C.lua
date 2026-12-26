-- F1 redesign: image-based UI. Layout values are relative to the main panel.
local sx, sy = guiGetScreenSize()
local panel = { x=sx*0.10, y=sy*0.05, w=sx*0.80, h=sy*0.90 }

-- Change these values to reposition/resize UI elements.
local UI = {
    bg={x=0,y=0,w=1,h=1},
    profile={x=0.16,y=0.10,w=0.10,h=0.14},
    avatar={x=0.16,y=0.10,w=0.10,h=0.15},
    statsBg={x=0.05,y=0.120,w=0.75,h=0.80},
    shopBg={x=0.03,y=0.120,w=0.90,h=0.80},
    settingBg={x=0.03,y=0.120,w=0.90,h=0.80},
    settingButton={x=0.37,y=0.25,w=0.50,h=0.50},
    profileBack={x=0.37,y=0.26,w=0.50,h=0.50},
    stats={
        {label="Money",key="Money",x=0.15,y=0.729,w=0.25,h=0.043},
        {label="Bank-Money",key="Bank-Money",x=0.15,y=0.790,w=0.25,h=0.043},
        {label="Gold",key="Gold",x=0.15,y=0.851,w=0.25,h=0.043},
        {label="Member-Ship",key="Member-ShipDays",x=0.15,y=0.911,w=0.25,h=0.043},
        {label="Fac/Fam",key="Fac/Fam",x=0.15,y=0.972,w=0.25,h=0.043},
        {label="Spawn",key="Spawn",x=0.15,y=1.033,w=0.25,h=0.043},
        {label="Respect",key="Respect",x=0.15,y=1.094,w=0.25,h=0.043},
        {label="Lvl",key="Lvl",x=0.15,y=1.155,w=0.25,h=0.043},
        {label="Phone-Number",key="Phone-Number",x=0.15,y=1.216,w=0.25,h=0.043},
        {label="Car-Slot",key="Car-Slot",x=0.15,y=1.277,w=0.25,h=0.043},
        {label="Warns",key="Warns",x=0.15,y=1.338,w=0.25,h=0.043},
        {label="FP",key="FP",x=0.15,y=1.399,w=0.25,h=0.043}
    },
    shop={
        {id="CarSlot",label="Car-Slot",x=0.86,y=0.88,w=0.25,h=0.043},
        {id="ChangeName",label="C-Name",x=1.11,y=0.88,w=0.25,h=0.043},
        {id="VIP30",label="VIP30",x=1.33,y=0.88,w=0.25,h=0.043},
        {id="ColorName",label="Color-Name",x=0.87,y=1.17,w=0.25,h=0.043},
        {id="ClearFP",label="ClearFP-30",x=1.11,y=1.17,w=0.25,h=0.043},
        {id="SpeakerMonth",label="Speaker-30Day",x=1.34,y=1.17,w=0.25,h=0.043},
        {id="SpeakerYear",label="Speaker-Life",x=1.11,y=1.46,w=0.25,h=0.043}
    },
    spawn={
        {id="Civilian",label="Civilian",x=0.81,y=0.95,w=0.25,h=0.043},
        {id="Faction",label="Fac/Fam",x=1.10,y=0.95,w=0.25,h=0.043},
        {id="House",label="House",x=1.38,y=0.95,w=0.25,h=0.043}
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
local nameDialogOpen=false
local nameDialog={x=(sx-440)/2,y=(sy-185)/2,w=440,h=185}
local nameEdit

-- Custom font used by all DX-drawn text in the F1 profile panel.
local profileFont = dxCreateFont("Fonts/Bold.otf", 14, false, "antialiased") or "default-bold"

local function bounds(r)
    return panel.x+r.x*panel.w,panel.y+r.y*panel.h,r.w*panel.w,r.h*panel.h
end
local function hit(r,mx,my)
    local x,y,w,h=bounds(r)
    return mx>=x and mx<x+w and my>=y and my<y+h
end

-- Navigation artwork is intentionally large; use a smaller centered hitbox
-- so transparent parts of the images do not intercept Shop/Spawn clicks.
-- Click areas are normalized to the panel and aligned to the visible
-- icons/options in the supplied 1650x929 screenshots. These are separate
-- from the artwork layout so changing image sizes will not move the hit areas.
local function hitPanelRect(mx,my,r)
    local x=panel.x+r.x*panel.w
    local y=panel.y+r.y*panel.h
    local w=r.w*panel.w
    local h=r.h*panel.h
    return mx>=x and mx<x+w and my>=y and my<y+h
end

local CLICK = {
    settingButton={x=0.830,y=0.337,w=0.050,h=0.075},
    profileBack={x=0.830,y=0.444,w=0.050,h=0.078},
    shop={
        {id="CarSlot",x=0.455,y=0.375,w=0.080,h=0.110},
        {id="ChangeName",x=0.585,y=0.375,w=0.080,h=0.110},
        {id="VIP30",x=0.695,y=0.375,w=0.080,h=0.110},
        {id="ColorName",x=0.470,y=0.525,w=0.105,h=0.105},
        {id="ClearFP",x=0.585,y=0.525,w=0.080,h=0.105},
        {id="SpeakerMonth",x=0.685,y=0.525,w=0.110,h=0.105},
        {id="SpeakerYear",x=0.585,y=0.675,w=0.080,h=0.105}
    },
    spawn={
        {id="Civilian",x=0.425,y=0.365,w=0.085,h=0.125},
        {id="Faction",x=0.575,y=0.365,w=0.085,h=0.125},
        {id="House",x=0.725,y=0.365,w=0.085,h=0.125}
    }
}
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

local function renderNameDialog()
    if nameDialogOpen then dxDrawImage(nameDialog.x,nameDialog.y,nameDialog.w,nameDialog.h,"Imgs/CName.png") end
end
addEventHandler("onClientRender",root,renderNameDialog)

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
local function closeNameDialog()
    nameDialogOpen=false
    if isElement(nameEdit) then destroyElement(nameEdit) end
    nameEdit=nil
    showCursor(false)
end

addEvent("CloseNameDialog",true)
addEventHandler("CloseNameDialog",root,function()
    closeNameDialog()
    showCursor(false)
end)
local function closeF1ForExternalPanel()
    opened=false
    setElementData(localPlayer,"disAll",false)
    showChat(true)
    setPlayerHudComponentVisible("radar",true)
    showCursor(false)
end

local function openNameDialog()
    closeF1ForExternalPanel()
    closeNameDialog()
    nameDialogOpen=true
    showCursor(true)
    nameEdit=guiCreateEdit(nameDialog.x+18,nameDialog.y+87,404,34,"",false)
    guiEditSetMaxLength(nameEdit,22)
    guiBringToFront(nameEdit)
    guiSetInputMode("no_binds_when_editing")
end

local function chooseShop(id)
    if id=="CarSlot" then triggerServerEvent("CarSlot",localPlayer)
    elseif id=="ChangeName" then openNameDialog()
    elseif id=="VIP30" then triggerServerEvent("VIP30",localPlayer)
    elseif id=="ColorName" then
        closeF1ForExternalPanel()
        triggerServerEvent("ColorName",localPlayer)
        if exports["[4L]Cpicker2"] then exports["[4L]Cpicker2"]:openPicker(localPlayer,"#ffffff","Change Color Name") end
    elseif id=="ClearFP" then triggerServerEvent("ClearFP",localPlayer)
    elseif id=="SpeakerMonth" then triggerServerEvent("SpeakerMonth",localPlayer)
    elseif id=="SpeakerYear" then triggerServerEvent("SpeakerYear",localPlayer) end
end
addEventHandler("onClientClick",root,function(button,state,mx,my)
    if (not opened and not nameDialogOpen) or button~="left" or state~="down" then return end
    if nameDialogOpen then
        local x,y=nameDialog.x,nameDialog.y
        if mx>=x+16 and mx<=x+134 and my>=y+135 and my<=y+176 then
            local value=guiGetText(nameEdit)
            if validName(value) then triggerServerEvent("RequestChangeName",localPlayer,value)
            else exports["[4L]Notification"]:addNotification("* Name is invalid! *","error") end
        elseif mx>=x+140 and mx<=x+260 and my>=y+135 and my<=y+176 then
            local value=guiGetText(nameEdit)
            if validName(value) then triggerServerEvent("RequestCheckName",localPlayer,value)
            else exports["[4L]Notification"]:addNotification("* Name is invalid! *","error") end
        elseif mx>=x+401 and mx<=x+440 and my>=y+155 and my<=y+185 then
            closeNameDialog()
        end
        return
    end
    if page=="shop" then
        -- Give shop entries priority over navigation if their hit areas overlap.
        for _,item in ipairs(CLICK.shop) do
            if hitPanelRect(mx,my,item) then chooseShop(item.id); playSound("Sounds/Click.mp3"); return end
        end
        if hitPanelRect(mx,my,CLICK.settingButton) then page="settings"; playSound("Sounds/Click.mp3"); return end
    else
        -- Give spawn entries priority over the Back navigation area.
        for _,item in ipairs(CLICK.spawn) do
            if hitPanelRect(mx,my,item) then
                triggerServerEvent(item.id,localPlayer)
                opened=false; showCursor(false)
                setElementData(localPlayer,"disAll",false); showChat(true); setPlayerHudComponentVisible("radar",true)
                playSound("Sounds/Click.mp3")
                return
            end
        end
        if hitPanelRect(mx,my,CLICK.profileBack) then page="shop"; playSound("Sounds/Click.mp3"); return end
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
        closeNameDialog()
        setElementData(localPlayer,"disAll",false); showChat(true); setPlayerHudComponentVisible("radar",true)
    end
end
bindKey("F1","down",function()
    if nameDialogOpen then
        closeNameDialog()
    else
        toggleF1()
    end
end)
addEventHandler("onClientKey",root,function(key,press)
    if press and key=="escape" then
        if nameDialogOpen then
            closeNameDialog()
            showCursor(false)
            cancelEvent()
        elseif opened then
            toggleF1()
            cancelEvent()
        end
    end
end)
addEventHandler("onClientResourceStop",resourceRoot,function()
    if opened then showCursor(false); showChat(true); setPlayerHudComponentVisible("radar",true) end
    for _, texture in pairs(avatarTextures) do
        if isElement(texture) then destroyElement(texture) end
    end
    avatarTextures = {}
end)
