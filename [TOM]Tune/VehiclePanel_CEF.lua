local sw,sh=guiGetScreenSize()
local browserGUI=guiCreateBrowser(0,0,sw,sh,true,true,false)
local browser=guiGetBrowser(browserGUI)
local browserReady,panelOpen,currentVehicleID=false,false,false
local pendingPanelPayload=false
local mechanicMode=false
local currentTargetName=false
local selectingVehicle=false
guiSetVisible(browserGUI,false)
local function sendPanel(id,kits,neon,mode,targetName)
 pendingPanelPayload=toJSON({id=id,kits=kits,neon=neon,mechanicMode=mode==true,targetName=targetName}) or "{}"
 if not browserReady or not isElement(browser) then return end
 executeBrowserJavascript(browser,"window.setVehicleTunePanel && window.setVehicleTunePanel("..pendingPanelPayload..");")
end
addEventHandler("onClientBrowserCreated",browser,function()
 setBrowserProperty(source,"transparency",true)
 loadBrowserURL(source,"http://mta/local/VehiclePanel/index.html")
end)
addEventHandler("onClientBrowserDocumentReady",browser,function()
 browserReady=true
 if panelOpen and pendingPanelPayload then executeBrowserJavascript(browser,"window.setVehicleTunePanel && window.setVehicleTunePanel("..pendingPanelPayload..");") end
end)
addEvent("Tune:OpenVehiclePanel",true)
addEventHandler("Tune:OpenVehiclePanel",resourceRoot,function(id,kits,neon)
 currentVehicleID,panelOpen=tonumber(id),true
 mechanicMode=false; currentTargetName=false
 guiSetVisible(browserGUI,true); guiBringToFront(browserGUI); focusBrowser(browser); showCursor(true); showChat(false)
 sendPanel(currentVehicleID,kits,neon,false,false)
end)
addEvent("Tune:OpenMechanicNeonPanel",true)
addEventHandler("Tune:OpenMechanicNeonPanel",resourceRoot,function(id,targetName,kits,neon)
 currentVehicleID,panelOpen=tonumber(id),true
 mechanicMode=true; currentTargetName=tostring(targetName or "")
 guiSetVisible(browserGUI,true); guiBringToFront(browserGUI); focusBrowser(browser); showCursor(true); showChat(false)
 sendPanel(currentVehicleID,kits,neon,true,currentTargetName)
end)
addEvent("Tune:VehiclePanelUpdated",true)
addEventHandler("Tune:VehiclePanelUpdated",resourceRoot,function(id,kits,neon)
 if panelOpen and tonumber(id)==currentVehicleID then sendPanel(id,kits,neon,mechanicMode,currentTargetName) end
end)
addEvent("Tune:VehiclePanelAction",true)
-- CEF mta.triggerEvent() raises the event on the browser element.
-- Listen on that exact element instead of root so the close/action bridge is reliable.
addEventHandler("Tune:VehiclePanelAction",browser,function(action,value)
 if not panelOpen or not currentVehicleID then return end
 if action=="mechanicNeon" and mechanicMode then
  triggerServerEvent("Tune:MechanicSetNeon",localPlayer,currentVehicleID,currentTargetName,value)
 else
  triggerServerEvent("Tune:VehiclePanelAction",localPlayer,currentVehicleID,action,value)
 end
end)
addEvent("Tune:VehiclePanelClose",true)
addEventHandler("Tune:VehiclePanelClose",browser,function()
 if not panelOpen then return end
 panelOpen,currentVehicleID=false,false
 mechanicMode=false; currentTargetName=false
 guiSetVisible(browserGUI,false)
 showCursor(false); showChat(true)
end)
bindKey("x","down",function()
 if panelOpen or getElementData(localPlayer,"disAll")==true then return end
 selectingVehicle=not selectingVehicle
 showCursor(selectingVehicle)
 if selectingVehicle then outputChatBox("Click your personal vehicle to open its equipment panel. Press X to cancel.",220,220,220) end
end)
addEventHandler("onClientClick",root,function(button,state,cx,cy)
 if not selectingVehicle or button~="left" or state~="down" then return end
 local camX,camY,camZ=getCameraMatrix()
 local worldX,worldY,worldZ=getWorldFromScreenPosition(cx,cy,1000)
 local hit,_,_,_,hitElement=processLineOfSight(camX,camY,camZ,worldX,worldY,worldZ,true,true,true,true,true,false,false,false,localPlayer)
 selectingVehicle=false
 if isElement(hitElement) and getElementType(hitElement)=="vehicle" then
  triggerServerEvent("Tune:RequestVehiclePanel",localPlayer,hitElement)
 else showCursor(false) end
end)
addEventHandler("onClientRender",root,function()
 for _,v in ipairs(getElementsByType("vehicle",root,true)) do
  local neon=getElementData(v,"Tune:Neon")
  if type(neon)=="table" and neon.installed and neon.enabled and type(neon.color)=="table" then
   local r,g,b=tonumber(neon.color[1]) or 255,tonumber(neon.color[2]) or 255,tonumber(neon.color[3]) or 255
   local x,y,z=getElementPosition(v); local _,_,rz=getElementRotation(v); local rad=math.rad(rz)
   local fx,fy=math.cos(rad),math.sin(rad); local rx,ry=-fy,fx; local l,w=2.1,0.9
   local pts={{x+fx*l+rx*w,y+fy*l+ry*w,z-0.65},{x+fx*l-rx*w,y+fy*l-ry*w,z-0.65},{x-fx*l-rx*w,y-fy*l-ry*w,z-0.65},{x-fx*l+rx*w,y-fy*l+ry*w,z-0.65}}
   for i=1,4 do local a,bp=pts[i],pts[i%4+1]; dxDrawLine3D(a[1],a[2],a[3],bp[1],bp[2],bp[3],tocolor(r,g,b,210),4); dxDrawLine3D(a[1],a[2],a[3]+0.035,bp[1],bp[2],bp[3]+0.035,tocolor(r,g,b,90),8) end
  end
 end
end)
addEventHandler("onClientResourceStop",resourceRoot,function()
 if isElement(browserGUI) then destroyElement(browserGUI) end
 if panelOpen or selectingVehicle then showCursor(false); showChat(true) end
end)
