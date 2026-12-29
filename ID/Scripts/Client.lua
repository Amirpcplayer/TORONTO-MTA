local cardVisible=false
local cardData={}
local cardTimer
local fontTitle,fontInfo,fontSmall
local CARD_W,CARD_H=540,310

local function safeText(v,f)
 if v==nil or v==false then return f or "Unknown" end
 return tostring(v)
end
local function cleanName(v)
 return tostring(v or "Unknown"):gsub("#%x%x%x%x%x%x","")
end
local function roundedRect(x,y,w,h,r,color,postGUI)
 -- Rounded rectangle built from native DX primitives (no external assets).
 dxDrawRectangle(x+r,y,w-r*2,h,color,postGUI)
 dxDrawRectangle(x,y+r,w,h-r*2,color,postGUI)
 dxDrawCircle(x+r,y+r,r,color,180,270, nil, 1, postGUI)
 dxDrawCircle(x+w-r,y+r,r,color,270,360, nil, 1, postGUI)
 dxDrawCircle(x+r,y+h-r,r,color,90,180, nil, 1, postGUI)
 dxDrawCircle(x+w-r,y+h-r,r,color,0,90, nil, 1, postGUI)
end

local function hidePlayerCard()
 cardVisible=false
 cardData={}
 if isTimer(cardTimer) then killTimer(cardTimer) end
 cardTimer=nil
end

function showPlayerInfo(playerName,pLevel,pReg,pSex,pID,playerFaction,skinID)
 if isTimer(cardTimer) then killTimer(cardTimer) end
 local avatarID=tonumber(skinID) or 0
 local avatarPath="Files/Avatars/"..tostring(avatarID)..".png"
 if not fileExists(avatarPath) then avatarPath="Files/Avatars/0.png" end
 cardData={
  name=cleanName(playerName),level=safeText(pLevel,"?"),registered=safeText(pReg,"?"),
  gender=safeText(pSex,"Namaloom"),id=safeText(pID,"?"),
  faction=safeText(playerFaction,"Civilian"),avatar=avatarPath
 }
 cardVisible=true
 cardTimer=setTimer(hidePlayerCard,8000,1)
 return true
end
addEvent("showPlayerInfo",true)
addEventHandler("showPlayerInfo",root,showPlayerInfo)

addEventHandler("onClientResourceStart",resourceRoot,function()
 fontTitle=dxCreateFont("Files/Fonts/Font_2.ttf",18,false,"antialiased")
 fontInfo=dxCreateFont("Files/Fonts/Font_1.ttf",12,false,"antialiased")
 fontSmall=dxCreateFont("Files/Fonts/Font_1.ttf",9,false,"antialiased")
end)

addEventHandler("onClientRender",root,function()
 if not cardVisible then return end
 local sx,sy=guiGetScreenSize()
 local scale=math.min(sx/700,sy/420,1)
 local w,h=CARD_W*scale,CARD_H*scale
 local x,y=(sx-w)/2,(sy-h)/2
 local function p(v) return v*scale end
 local post=true

 -- Compact floating identity card with rounded layered surfaces.
 roundedRect(x+p(3),y+p(6),w-p(6),h-p(6),p(19),tocolor(0,0,0,115),post)
 roundedRect(x,y,w,h,p(18),tocolor(5,13,25,250),post)
 roundedRect(x+p(2),y+p(2),w-p(4),h-p(4),p(16),tocolor(12,27,45,255),post)
 roundedRect(x+p(7),y+p(7),w-p(14),h-p(14),p(13),tocolor(8,19,34,255),post)

 -- Fine cyan rim, restrained glow and small identity mark.
 dxDrawRectangle(x+p(25),y+p(7),w-p(50),p(2),tocolor(65,205,245,230),post)
 dxDrawRectangle(x+p(20),y+p(27),p(3),h-p(54),tocolor(55,186,225,170),post)
 roundedRect(x+p(25),y+p(22),p(31),p(31),p(8),tocolor(21,67,91,255),post)
 dxDrawText("T",x+p(25),y+p(22),x+p(56),y+p(53),tocolor(132,232,255,255),p(17),fontTitle or "default-bold","center","center",false,false,post)

 local white=tocolor(239,246,255,255)
 local muted=tocolor(128,159,188,255)
 local cyan=tocolor(112,222,250,255)
 local title=fontTitle or "default-bold"
 local info=fontInfo or "default"
 local small=fontSmall or "default"

 -- Header.
 dxDrawText("TORONTO  /  IDENTITY",x+p(68),y+p(20),x+w-p(20),y+p(43),white,p(15),title,"left","center",true,false,post)
 dxDrawText("PLAYER PROFILE",x+p(69),y+p(43),x+w-p(22),y+p(59),muted,p(8),small,"left","center",true,false,post)
 dxDrawRectangle(x+p(25),y+p(65),w-p(50),p(1),tocolor(76,132,169,100),post)

 -- Character portrait: compact framed panel on the left.
 roundedRect(x+p(24),y+p(82),p(164),p(197),p(13),tocolor(48,179,220,220),post)
 roundedRect(x+p(27),y+p(85),p(158),p(191),p(11),tocolor(3,10,20,255),post)
 if fileExists(cardData.avatar) then
  dxDrawImage(x+p(31),y+p(89),p(150),p(183),cardData.avatar,0,0,0,tocolor(255,255,255,255),post)
 end
 roundedRect(x+p(36),y+p(251),p(140),p(21),p(7),tocolor(5,17,29,220),post)
 dxDrawText("CHARACTER",x+p(36),y+p(251),x+p(176),y+p(272),cyan,p(8),small,"center","center",true,false,post)

 -- Name and compact data rows, keeping every field readable.
 dxDrawText(cardData.name,x+p(207),y+p(79),x+w-p(25),y+p(111),white,p(19),title,"left","center",true,false,post)
 dxDrawText("VERIFIED PLAYER",x+p(209),y+p(109),x+w-p(25),y+p(126),cyan,p(8),small,"left","center",true,false,post)
 dxDrawRectangle(x+p(207),y+p(133),w-p(232),p(1),tocolor(73,137,176,90),post)

 local function field(label,value,fx,fy,fw,color)
  dxDrawText(label,x+p(fx),y+p(fy),x+p(fx+fw),y+p(fy+12),muted,p(8),small,"left","center",true,false,post)
  dxDrawText(tostring(value),x+p(fx),y+p(fy+11),x+p(fx+fw),y+p(fy+34),color or white,p(12),info,"left","center",true,false,post)
 end
 field("LEVEL","Level: "..cardData.level,207,141,137,white)
 field("IDENTITY NO.","ID: "..cardData.id,356,141,145,white)
 field("FACTION",cardData.faction,207,190,294,cyan)
 field("GENDER",cardData.gender,207,239,137,white)
 field("REGISTERED",cardData.registered,356,239,145,white)

 dxDrawText("TORONTO ROLEPLAY",x+p(207),y+h-p(30),x+w-p(23),y+h-p(15),muted,p(8),small,"right","center",true,false,post)
end)

bindKey("escape","down",function()
 if cardVisible then hidePlayerCard() end
end)

addEventHandler("onClientResourceStop",resourceRoot,function()
 hidePlayerCard()
 if isElement(fontTitle) then destroyElement(fontTitle) end
 if isElement(fontInfo) then destroyElement(fontInfo) end
 if isElement(fontSmall) then destroyElement(fontSmall) end
end)
