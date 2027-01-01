-- TORONTO premium staff roster UI.
local opened=false
local category,titleText,roster="admins","ADMINISTRATION TEAM",{}
local scroll=0
local textures={}
local cards={}
local sw,sh,px,py,pw,ph=0,0,0,0,0,0
local closeRect,refreshRect=nil,nil
local colors={
    bg=tocolor(9,13,23,245),card=tocolor(22,29,45,245),cardHover=tocolor(34,43,64,250),
    line=tocolor(255,255,255,22),white=tocolor(244,247,252,255),
    muted=tocolor(153,166,187,255),gold=tocolor(242,190,89,255),
    purple=tocolor(172,145,240,255),green=tocolor(103,214,155,255)
}
local function inside(x,y,w,h,mx,my) return mx>=x and mx<=x+w and my>=y and my<=y+h end
local function cursor()
    if not isCursorShowing() then return false end
    local x,y=getCursorPosition()
    if not x then return false end
    return x*sw,y*sh
end
local function avatarTexture(id)
    id=math.max(0,math.floor(tonumber(id) or 0))
    if textures[id]~=nil then return textures[id] end
    local path=":ID/Files/Avatars/"..id..".png"
    local texture=false
    if fileExists(path) then texture=dxCreateTexture(path,"argb",true,"clamp") end
    if not isElement(texture) then
        local fallback=":ID/Files/Avatars/None.png"
        if fileExists(fallback) then texture=dxCreateTexture(fallback,"argb",true,"clamp") end
    end
    textures[id]=isElement(texture) and texture or false
    return textures[id]
end
local function layout()
    sw,sh=guiGetScreenSize()
    pw,ph=math.min(920,sw-36),math.min(680,sh-36)
    px,py=(sw-pw)/2,(sh-ph)/2
end
local function closeRoster()
    opened=false
    showCursor(false)
    for _,texture in pairs(textures) do if isElement(texture) then destroyElement(texture) end end
    textures={}
end
local function renderRoster()
    if not opened then return end
    layout()
    local mx,my=cursor()
    dxDrawRectangle(0,0,sw,sh,tocolor(0,0,0,118))
    dxDrawRectangle(px+5,py+7,pw,ph,tocolor(0,0,0,135))
    dxDrawRectangle(px,py,pw,ph,colors.bg)
    dxDrawRectangle(px,py,pw,3,colors.gold)
    dxDrawText("TORONTO",px+26,py+20,px+180,py+42,colors.gold,1,"default-bold","left","center")
    dxDrawText(titleText,px+26,py+45,px+pw-100,py+78,colors.white,1.25,"default-bold","left","center")
    dxDrawText("ONLINE STAFF  /  "..#roster.." MEMBERS",px+28,py+80,px+pw-120,py+100,colors.muted,.82,"default","left","center")
    closeRect={x=px+pw-62,y=py+24,w=36,h=34}
    local hover=mx and inside(closeRect.x,closeRect.y,closeRect.w,closeRect.h,mx,my)
    dxDrawRectangle(closeRect.x,closeRect.y,closeRect.w,closeRect.h,hover and tocolor(190,66,80,255) or tocolor(40,48,64,255))
    dxDrawText("×",closeRect.x,closeRect.y,closeRect.x+closeRect.w,closeRect.y+closeRect.h,colors.white,1.2,"default-bold","center","center")
    refreshRect={x=px+pw-150,y=py+80,w=120,h=28}
    dxDrawRectangle(refreshRect.x,refreshRect.y,refreshRect.w,refreshRect.h,tocolor(126,94,196,210))
    dxDrawText("REFRESH",refreshRect.x,refreshRect.y,refreshRect.x+refreshRect.w,refreshRect.y+refreshRect.h,colors.white,.8,"default-bold","center","center")

    cards={}
    local left,top=px+24,py+122
    local gap=12
    local cardW=(pw-48-gap)/2
    local cardH=94
    local rowGap=10
    local visibleRows=math.max(1,math.floor((ph-158)/(cardH+rowGap)))
    local totalRows=math.ceil(#roster/2)
    scroll=math.max(0,math.min(scroll,math.max(0,totalRows-visibleRows)))
    for i=1,#roster do
        local row=math.floor((i-1)/2)-scroll
        local col=(i-1)%2
        if row>=0 and row<visibleRows then
            local x=left+col*(cardW+gap)
            local y=top+row*(cardH+rowGap)
            local rect={x=x,y=y,w=cardW,h=cardH,index=i}
            cards[#cards+1]=rect
            local isHover=mx and inside(x,y,cardW,cardH,mx,my)
            dxDrawRectangle(x,y,cardW,cardH,isHover and colors.cardHover or colors.card)
            dxDrawRectangle(x,y,3,cardH,colors.line)
            local avatar=avatarTexture(roster[i].avatar)
            if isElement(avatar) then
                dxDrawImage(x+12,y+12,68,68,avatar,0,0,0,tocolor(255,255,255,255),true)
            else
                dxDrawRectangle(x+12,y+12,68,68,tocolor(60,53,83,255))
                dxDrawText("T",x+12,y+12,x+80,y+80,colors.purple,1.5,"default-bold","center","center")
            end
            dxDrawText(roster[i].name,x+92,y+13,x+cardW-15,y+37,colors.white,1,"default-bold","left","center",true,false,false,false)
            dxDrawText(roster[i].role,x+92,y+40,x+cardW-15,y+58,colors.gold,.82,"default-bold","left","center",true,false,false,false)
            local detail=roster[i].faction~="" and roster[i].faction or (roster[i].duty and "ON DUTY" or "ONLINE")
            dxDrawText(detail,x+92,y+62,x+cardW-15,y+81,roster[i].duty and colors.green or colors.muted,.78,"default","left","center",true,false,false,false)
            if roster[i].duty then
                dxDrawRectangle(x+cardW-13,y+12,4,4,colors.green)
            end
        end
    end
    if #roster==0 then
        dxDrawText("No staff members are currently online.",px+25,py+220,px+pw-25,py+270,colors.muted,1,"default","center","center")
    end
    dxDrawText("Use mouse wheel to scroll  •  ESC to close",px+24,py+ph-30,px+pw-24,py+ph-12,colors.muted,.75,"default","left","center")
end
addEvent("toronto:staffRoster:open",true)
addEventHandler("toronto:staffRoster:open",resourceRoot,function(kind,title,rows)
    closeRoster()
    category=kind or "admins"
    titleText=title or "STAFF"
    roster=type(rows)=="table" and rows or {}
    scroll=0
    opened=true
    showCursor(true)
end)
addEventHandler("onClientRender",root,renderRoster)
addEventHandler("onClientClick",root,function(button,state)
    if not opened or button~="left" or state~="down" then return end
    local mx,my=cursor()
    if not mx then return end
    if closeRect and inside(closeRect.x,closeRect.y,closeRect.w,closeRect.h,mx,my) then closeRoster();return end
    if refreshRect and inside(refreshRect.x,refreshRect.y,refreshRect.w,refreshRect.h,mx,my) then
        triggerServerEvent("toronto:staffRoster:refresh",resourceRoot,category)
    end
end)
addEventHandler("onClientKey",root,function(key,press)
    if not opened or not press then return end
    if key=="escape" then closeRoster()
    elseif key=="mouse_wheel_down" then scroll=scroll+1
    elseif key=="mouse_wheel_up" then scroll=math.max(0,scroll-1) end
end)
addEventHandler("onClientResourceStop",resourceRoot,closeRoster)
