-- TORONTO premium ban management panel (DX).
-- Server-side permission checks and unban events remain authoritative.
local opened, records, selectedIndex, scrollOffset = false, {}, nil, 0
local statusText, statusKind = "Loading ban records...", "info"
local sw, sh, px, py, pw, ph = 0, 0, 0, 0, 0, 0
local rowRects, refreshRect, unbanRect, closeRect, headerCloseRect = {}, nil, nil, nil, nil

local C = {
    shadow = tocolor(0,0,0,150),
    panel = tocolor(10,14,25,248),
    panel2 = tocolor(18,24,39,250),
    row = tocolor(24,31,49,235),
    rowHover = tocolor(35,44,67,245),
    selected = tocolor(52,43,76,250),
    line = tocolor(255,255,255,22),
    white = tocolor(242,245,250,255),
    muted = tocolor(151,164,184,255),
    gold = tocolor(245,190,85,255),
    green = tocolor(111,215,158,255),
    red = tocolor(235,103,116,255),
    purple = tocolor(169,139,239,255)
}

local function contains(x,y,w,h,mx,my)
    return mx >= x and mx <= x+w and my >= y and my <= y+h
end

local function cursorPosition()
    if not isCursorShowing() then return false end
    local x,y = getCursorPosition()
    if not x then return false end
    return x*sw,y*sh
end

local function formatDateTime(timestamp)
    timestamp=tonumber(timestamp) or 0
    if timestamp<=0 then return "-" end
    local t=getRealTime(timestamp)
    if not t then return "-" end
    return string.format("%04d-%02d-%02d %02d:%02d",t.year+1900,t.month+1,t.monthday,t.hour,t.minute)
end

local function formatUnbanTime(timestamp)
    timestamp=tonumber(timestamp) or 0
    if timestamp<=0 then return "PERMANENT" end
    return formatDateTime(timestamp)
end

local function layout()
    sw,sh=guiGetScreenSize()
    pw,ph=math.min(1040,sw-36),math.min(650,sh-36)
    px,py=(sw-pw)/2,(sh-ph)/2
end

local function closePanel()
    opened=false
    records={}
    selectedIndex=nil
    showCursor(false)
end

local function setStatus(text,kind)
    statusText=tostring(text or "")
    statusKind=kind or "info"
end

local function button(x,y,w,h,label,kind,hover)
    local color
    if kind=="danger" then color=hover and tocolor(255,105,116,255) or tocolor(190,65,78,255)
    elseif kind=="primary" then color=hover and tocolor(190,157,255,255) or tocolor(133,99,213,255)
    else color=hover and tocolor(57,67,88,255) or tocolor(35,43,60,255) end
    dxDrawRectangle(x,y,w,h,color)
    dxDrawRectangle(x,y,w,1,C.line)
    dxDrawText(label,x,y,x+w,y+h,C.white,1,"default-bold","center","center",true,false,false,false)
end

local function renderPanel()
    if not opened then return end
    layout()
    local mx,my=cursorPosition()
    dxDrawRectangle(0,0,sw,sh,tocolor(0,0,0,125))
    dxDrawRectangle(px+5,py+7,pw,ph,C.shadow)
    dxDrawRectangle(px,py,pw,ph,C.panel)
    dxDrawRectangle(px,py,pw,4,C.gold)
    dxDrawRectangle(px,py+4,pw,ph-4,C.line)

    dxDrawText("TORONTO",px+28,py+20,px+170,py+42,C.gold,1,"default-bold","left","center")
    dxDrawText("BAN MANAGEMENT",px+28,py+43,px+420,py+75,C.white,1.25,"default-bold","left","center")
    dxDrawText("SERVER MODERATION  /  ACTIVE RECORDS",px+30,py+78,px+520,py+98,C.muted,0.85,"default","left","center")
    dxDrawText("TOTAL  "..tostring(#records),px+pw-210,py+35,px+pw-90,py+62,C.purple,1,"default-bold","right","center")
    headerCloseRect={x=px+pw-62,y=py+22,w=36,h=34}
    local closeHover=mx and contains(headerCloseRect.x,headerCloseRect.y,headerCloseRect.w,headerCloseRect.h,mx,my)
    button(headerCloseRect.x,headerCloseRect.y,headerCloseRect.w,headerCloseRect.h,"×","normal",closeHover)

    local listX,listY,listW=px+26,py+116,pw-52
    dxDrawRectangle(listX,listY,listW,34,C.panel2)
    dxDrawText("PLAYER / ADMIN",listX+13,listY,listX+listW*.32,listY+34,C.muted,.82,"default-bold","left","center")
    dxDrawText("BAN DATE",listX+listW*.34,listY,listX+listW*.54,listY+34,C.muted,.82,"default-bold","left","center")
    dxDrawText("UNBAN DATE",listX+listW*.56,listY,listX+listW*.78,listY+34,C.muted,.82,"default-bold","left","center")
    dxDrawText("TYPE",listX+listW*.81,listY,listX+listW-10,listY+34,C.muted,.82,"default-bold","left","center")

    rowRects={}
    local rowY=listY+40
    local rowH=43
    local visibleRows=math.max(1,math.floor((ph-300)/rowH))
    local maxOffset=math.max(0,#records-visibleRows)
    scrollOffset=math.max(0,math.min(scrollOffset,maxOffset))
    for visibleIndex=1,visibleRows do
        local index=scrollOffset+visibleIndex
        local record=records[index]
        if not record then break end
        local y=rowY+(visibleIndex-1)*(rowH+5)
        local rect={x=listX,y=y,w=listW,h=rowH,index=index}
        rowRects[#rowRects+1]=rect
        local hover=mx and contains(rect.x,rect.y,rect.w,rect.h,mx,my)
        local bg=index==selectedIndex and C.selected or (hover and C.rowHover or C.row)
        dxDrawRectangle(rect.x,rect.y,rect.w,rect.h,bg)
        dxDrawRectangle(rect.x,rect.y,3,rect.h,index==selectedIndex and C.gold or C.line)
        dxDrawText(tostring(record.nickname or "Unknown"),rect.x+13,y+4,rect.x+listW*.32,y+23,C.white,.95,"default-bold","left","center",true,false,false,false)
        dxDrawText("by "..tostring(record.admin or "Unknown"),rect.x+13,y+23,rect.x+listW*.32,y+39,C.muted,.78,"default","left","center",true,false,false,false)
        dxDrawText(formatDateTime(record.bannedAt),rect.x+listW*.34,y,rect.x+listW*.54,y+rowH,C.muted,.82,"default","left","center",true,false,false,false)
        local unban=formatUnbanTime(record.unbanTime)
        dxDrawText(unban,rect.x+listW*.56,y,rect.x+listW*.80,y+rowH,unban=="PERMANENT" and C.gold or C.muted,.82,"default-bold","left","center",true,false,false,false)
        local kind=record.keyType=="serial" and "SERIAL" or record.keyType=="ip" and "IP" or "OTHER"
        dxDrawText(kind,rect.x+listW*.81,y,rect.x+listW-12,y+rowH,C.purple,.82,"default-bold","left","center")
    end

    local detailY=py+ph-145
    dxDrawRectangle(listX,detailY,listW,1,C.line)
    local selected=selectedIndex and records[selectedIndex]
    if selected then
        dxDrawText("SELECTED RECORD",listX,detailY+12,listX+180,detailY+30,C.gold,.78,"default-bold","left","center")
        dxDrawText("IP  "..tostring(selected.ip or "-"),listX,detailY+37,listX+listW*.32,detailY+57,C.white,.82,"default","left","center",true,false,false,false)
        dxDrawText("SERIAL  "..tostring(selected.serial or "-"),listX+listW*.34,detailY+37,listX+listW*.70,detailY+57,C.white,.82,"default","left","center",true,false,false,false)
        dxDrawText("REASON  "..tostring(selected.reason or "-"),listX,detailY+62,listX+listW*.76,detailY+82,C.muted,.82,"default","left","center",true,false,false,false)
    else
        dxDrawText("Select a ban record to view its IP, serial and reason.",listX,detailY+25,listX+listW*.72,detailY+60,C.muted,.9,"default","left","center")
    end

    local buttonY=py+ph-55
    refreshRect={x=px+26,y=buttonY,w=125,h=36}
    unbanRect={x=px+pw-310,y=buttonY,w=165,h=36}
    closeRect={x=px+pw-132,y=buttonY,w=106,h=36}
    button(refreshRect.x,refreshRect.y,refreshRect.w,refreshRect.h,"REFRESH","normal",mx and contains(refreshRect.x,refreshRect.y,refreshRect.w,refreshRect.h,mx,my))
    local canUnban=selected and (selected.keyType=="serial" or selected.keyType=="ip")
    button(unbanRect.x,unbanRect.y,unbanRect.w,unbanRect.h,"UNBAN SELECTED","primary",canUnban and mx and contains(unbanRect.x,unbanRect.y,unbanRect.w,unbanRect.h,mx,my))
    if not canUnban then dxDrawRectangle(unbanRect.x,unbanRect.y,unbanRect.w,unbanRect.h,tocolor(0,0,0,95)) end
    button(closeRect.x,closeRect.y,closeRect.w,closeRect.h,"CLOSE","normal",mx and contains(closeRect.x,closeRect.y,closeRect.w,closeRect.h,mx,my))

    local statusColor=statusKind=="error" and C.red or statusKind=="success" and C.green or C.muted
    dxDrawText(statusText,px+170,buttonY,px+pw-330,buttonY+36,statusColor,.78,"default","center","center",true,false,false,false)
end

local function openPanel()
    opened=true
    selectedIndex=nil
    scrollOffset=0
    setStatus("Loading ban records...","info")
    showCursor(true)
end

addEvent("toronto:bans:open",true)
addEventHandler("toronto:bans:open",resourceRoot,openPanel)

addEvent("toronto:bans:receive",true)
addEventHandler("toronto:bans:receive",resourceRoot,function(data)
    records=type(data)=="table" and data or {}
    if not opened then openPanel() end
    selectedIndex=nil
    scrollOffset=0
    setStatus("Loaded "..#records.." ban record(s).","success")
end)

addEvent("toronto:bans:result",true)
addEventHandler("toronto:bans:result",resourceRoot,function(message,success)
    setStatus(message,success and "success" or "error")
end)

addEventHandler("onClientRender",root,renderPanel)

addEventHandler("onClientClick",root,function(buttonName,state)
    if not opened or buttonName~="left" or state~="down" then return end
    local mx,my=cursorPosition()
    if not mx then return end
    for _,rect in ipairs(rowRects) do
        if contains(rect.x,rect.y,rect.w,rect.h,mx,my) then
            selectedIndex=rect.index
            return
        end
    end
    if (headerCloseRect and contains(headerCloseRect.x,headerCloseRect.y,headerCloseRect.w,headerCloseRect.h,mx,my)) or (closeRect and contains(closeRect.x,closeRect.y,closeRect.w,closeRect.h,mx,my)) then
        closePanel()
    elseif refreshRect and contains(refreshRect.x,refreshRect.y,refreshRect.w,refreshRect.h,mx,my) then
        selectedIndex=nil
        setStatus("Refreshing ban records...","info")
        triggerServerEvent("toronto:bans:request",resourceRoot)
    elseif unbanRect and contains(unbanRect.x,unbanRect.y,unbanRect.w,unbanRect.h,mx,my) then
        local selected=selectedIndex and records[selectedIndex]
        if selected and (selected.keyType=="serial" or selected.keyType=="ip") then
            setStatus("Sending unban request...","info")
            triggerServerEvent("toronto:bans:unban",resourceRoot,selected.keyType,selected.key)
        end
    elseif closeRect and contains(closeRect.x,closeRect.y,closeRect.w,closeRect.h,mx,my) then
        closePanel()
    end
end)

addEventHandler("onClientKey",root,function(key,press)
    if not opened or not press then return end
    if key=="mouse_wheel_down" then scrollOffset=math.min(math.max(0,#records-1),scrollOffset+1)
    elseif key=="mouse_wheel_up" then scrollOffset=math.max(0,scrollOffset-1)
    elseif key=="escape" then closePanel() end
end)

addEventHandler("onClientResourceStop",resourceRoot,function()
    if opened then showCursor(false) end
    opened=false
end)
