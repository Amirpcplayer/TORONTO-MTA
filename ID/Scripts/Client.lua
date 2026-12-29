local cardVisible=false
local cardData={}
local cardTimer
local fontTitle,fontInfo
local CARD_W,CARD_H=636,377

local function safeText(v,f) if v==nil or v==false then return f or "Unknown" end return tostring(v) end
local function cleanName(v) return tostring(v or "Unknown"):gsub("#%x%x%x%x%x%x","") end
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
 cardData={name=cleanName(playerName),level=safeText(pLevel,"?"),registered=safeText(pReg,"?"),
  gender=safeText(pSex,"Namaloom"),id=safeText(pID,"?"),faction=safeText(playerFaction,"Civilian"),avatar=avatarPath}
 cardVisible=true
 cardTimer=setTimer(hidePlayerCard,8000,1)
 return true
end
addEvent("showPlayerInfo",true)
addEventHandler("showPlayerInfo",root,showPlayerInfo)

addEventHandler("onClientResourceStart",resourceRoot,function()
 fontTitle=dxCreateFont("Files/Fonts/Font_2.ttf",20,false,"antialiased")
 fontInfo=dxCreateFont("Files/Fonts/Font_1.ttf",14,false,"antialiased")
end)

addEventHandler("onClientRender",root,function()
 if not cardVisible then return end
 local sx,sy=guiGetScreenSize()
 local scale=math.min(sx/900,sy/560,1)
 local w,h=CARD_W*scale,CARD_H*scale
 local x,y=(sx-w)/2,(sy-h)/2
 local function p(v) return v*scale end

 -- Premium background only: preserve the original 636x377 card and field positions.
 dxDrawRectangle(x,y,w,h,tocolor(7,16,30,250),true)
 dxDrawRectangle(x+p(2),y+p(2),w-p(4),h-p(4),tocolor(12,27,47,250),true)
 dxDrawRectangle(x+p(8),y+p(8),w-p(16),h-p(16),tocolor(9,21,38,255),true)
 dxDrawRectangle(x+p(8),y+p(8),w-p(16),p(3),tocolor(46,190,235,255),true)
 dxDrawRectangle(x+p(8),y+p(66),w-p(16),p(1),tocolor(68,139,184,110),true)
 dxDrawRectangle(x+p(282),y+p(88),p(1),p(250),tocolor(66,144,190,90),true)
 for i=0,5 do dxDrawRectangle(x+p(295+i*48),y+p(95),p(1),p(235),tocolor(75,135,175,18),true) end
 dxDrawRectangle(x+p(18),y+p(18),p(32),p(2),tocolor(89,222,255,255),true)
 dxDrawRectangle(x+p(18),y+p(18),p(2),p(32),tocolor(89,222,255,255),true)
 dxDrawRectangle(x+w-p(50),y+h-p(20),p(32),p(2),tocolor(89,222,255,255),true)
 dxDrawRectangle(x+w-p(20),y+h-p(50),p(2),p(32),tocolor(89,222,255,255),true)

 local title=fontTitle or "default-bold"
 local info=fontInfo or "default"
 local white=tocolor(235,244,255,255)
 local muted=tocolor(133,171,202,255)
 local cyan=tocolor(103,216,248,255)

 -- Same original header and portrait coordinates.
 dxDrawText(cardData.name.." Card ID",x+p(50),y+p(38),x+p(610),y+p(88),white,p(20),title,"left","center",true,false,true)
 dxDrawText("TORONTO  /  OFFICIAL IDENTITY",x+p(360),y+p(38),x+w-p(25),y+p(58),muted,p(9),"default","right","center",true,false,true)
 dxDrawRectangle(x+p(48),y+p(140),p(210),p(210),tocolor(48,177,219,180),true)
 dxDrawRectangle(x+p(50),y+p(142),p(206),p(206),tocolor(4,12,23,255),true)
 if fileExists(cardData.avatar) then dxDrawImage(x+p(53),y+p(145),p(200),p(200),cardData.avatar,0,0,0,tocolor(255,255,255,255),true) end

 -- Information text stays in the same right-hand column as before.
 dxDrawText("Level: "..cardData.level,x+p(316),y+p(130),x+p(596),y+p(170),white,p(15),info,"left","center",true,false,true)
 dxDrawText("Referral ID: "..cardData.id,x+p(316),y+p(170),x+p(596),y+p(210),white,p(15),info,"left","center",true,false,true)
 dxDrawText("Faction: "..cardData.faction,x+p(316),y+p(210),x+p(596),y+p(250),cyan,p(15),info,"left","center",true,false,true)
 dxDrawText("Gender: "..cardData.gender,x+p(316),y+p(250),x+p(596),y+p(290),white,p(15),info,"left","center",true,false,true)
 dxDrawText("Register Date: "..cardData.registered,x+p(316),y+p(290),x+p(610),y+p(330),white,p(15),info,"left","center",true,false,true)
 dxDrawText("TORONTO ROLEPLAY  //  VERIFIED PROFILE",x+p(50),y+p(350),x+w-p(25),y+p(368),muted,p(9),"default","left","center",true,false,true)
end)

bindKey("escape","down",function() if cardVisible then hidePlayerCard() end end)
addEventHandler("onClientResourceStop",resourceRoot,function()
 hidePlayerCard()
 if isElement(fontTitle) then destroyElement(fontTitle) end
 if isElement(fontInfo) then destroyElement(fontInfo) end
end)
