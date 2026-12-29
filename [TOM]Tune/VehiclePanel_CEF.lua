local sw,sh=guiGetScreenSize()
local browserGUI=guiCreateBrowser(0,0,sw,sh,true,true,false)
local browser=guiGetBrowser(browserGUI)
local browserReady,panelOpen,currentVehicleID=false,false,false
local pendingPanelPayload=false
local pendingAdvancedPanel=false
local mechanicMode=false
local currentTargetName=false
local selectingVehicle=false
local legacyMode=false
local legacyTargetName=false
local legacyVehicleID=false
local legacySupported={}
local legacySubmitting=false
local closeTuneCEF
guiSetVisible(browserGUI,false)
local function sendPanel(id,kits,neon,mode,targetName)
 pendingAdvancedPanel=false
 pendingPanelPayload=toJSON({id=id,kits=kits,neon=neon,mechanicMode=mode==true,targetName=targetName}) or "{}"
 if not browserReady or not isElement(browser) then return end
 executeBrowserJavascript(browser,"window.setAdvancedTunePanel && window.setAdvancedTunePanel("..pendingPanelPayload..");")
end
addEventHandler("onClientBrowserCreated",browser,function()
 outputDebugString("[Tune CEF DEBUG] Browser created.",3)
 setBrowserProperty(source,"transparency",true)
 loadBrowserURL(source,"http://mta/local/VehiclePanel/index.html")
end)
addEventHandler("onClientBrowserDocumentReady",browser,function()
 browserReady=true
 outputDebugString("[Tune CEF DEBUG] Browser document ready.",3)
 if panelOpen and pendingPanelPayload then
  local renderer=pendingAdvancedPanel and "setAdvancedTunePanel" or "setVehicleTunePanel"
  executeBrowserJavascript(browser,"window."..renderer.." && window."..renderer.."("..pendingPanelPayload..");")
 end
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
 if closeTuneCEF then closeTuneCEF() return end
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


-- Legacy /tune is now routed into this CEF interface. Tune_C.lua (PNG GUI)
-- is intentionally no longer loaded by meta.xml.
closeTuneCEF=function()
 if not panelOpen then return end
 panelOpen,currentVehicleID=false,false
 mechanicMode=false; currentTargetName=false
 legacyMode=false; pendingAdvancedPanel=false; legacyTargetName=false; legacyVehicleID=false
 legacySubmitting=false
 guiSetVisible(browserGUI,false)
 showCursor(false); showChat(true)
end

local function buildLegacyOptions(supported,leftPrices,rightPrices,engineData,handling)
 local grouped={}
 for _,id in ipairs(supported or {}) do
  id=tonumber(id)
  if id then
   local slot=getVehicleUpgradeSlotName(id) or "Misc"
   grouped[slot]=grouped[slot] or {}
   local price=leftPrices and leftPrices[slot]
   if slot=="Nitro" and leftPrices and leftPrices.Nitro then price=leftPrices.Nitro[id] end
   table.insert(grouped[slot],{id=id,label="Upgrade #"..id,price=type(price)=="table" and tonumber(price[1]) or 0})
  end
 end
 local left={}
 for slot,items in pairs(grouped) do table.insert(left,{slot=slot,items=items}) end
 table.sort(left,function(a,b) return a.slot<b.slot end)

 local combos={}
 if RightSide and RightSide.ComboBox then
  for _,cfg in ipairs(RightSide.ComboBox) do
   local item={label=cfg[1],key=cfg[8],current=handling and handling[cfg[8]],options={}}
   for _,opt in ipairs(cfg[7] or {}) do
    table.insert(item.options,{label=opt[1],value=opt[4],price=tonumber(opt[2]) or 0})
   end
   table.insert(combos,item)
  end
 end
 local edits={}
 if RightSide and RightSide.EditBox then
  for _,cfg in ipairs(RightSide.EditBox) do
   table.insert(edits,{label=cfg[1],key=cfg[9],min=tonumber(cfg[10]),max=tonumber(cfg[11]),price=tonumber(cfg[7]) or 0,current=handling and handling[cfg[9]]})
  end
 end
 local engines={}
 local sourceEngines=engineData and engineData.Engines or {}
 for i,e in ipairs(sourceEngines) do
  table.insert(engines,{id=i,label=e[1],price=tonumber(e[2]) or 0})
 end
 return {left=left,combos=combos,edits=edits,engines=engines}
end

addEvent("Tune:OpenAdvancedCEF",true)
addEventHandler("Tune:OpenAdvancedCEF",root,function(player,targetName,vehicleID,handling,supported,leftPrices,rightPrices,engineData)
 if player~=localPlayer then return end
 if type(supported)~="table" or type(handling)~="table" then
  outputDebugString("[Tune CEF] Invalid legacy tune payload.",1)
  return
 end
 legacyMode=true
 pendingAdvancedPanel=true
 legacySubmitting=false
 legacyTargetName=tostring(targetName or "")
 legacyVehicleID=tonumber(vehicleID)
 currentVehicleID=legacyVehicleID
 legacySupported={}
 for _,id in ipairs(supported) do legacySupported[tonumber(id)]=true end
 local options=buildLegacyOptions(supported,leftPrices,rightPrices,engineData,handling)
 local payload={mode="legacy",id=legacyVehicleID,targetName=legacyTargetName,handling=handling,options=options}
 pendingPanelPayload=toJSON(payload) or "{}"
 panelOpen=true
 mechanicMode=false
 guiSetVisible(browserGUI,true)
 guiBringToFront(browserGUI)
 focusBrowser(browser)
 showCursor(true)
 showChat(false)
 if browserReady and isElement(browser) then
  executeBrowserJavascript(browser,"window.setVehicleTunePanel && window.setVehicleTunePanel("..pendingPanelPayload..");")
 end
 outputDebugString("[Tune CEF] Legacy /tune panel opened for vehicle "..tostring(legacyVehicleID)..".",3)
end)

local function handleLegacySubmit(raw,doTest)
 if not panelOpen or not legacyMode or legacySubmitting then return end
 local data=type(raw)=="string" and fromJSON(raw) or nil
 if type(data)~="table" then
  outputDebugString("[Tune CEF] Invalid selection JSON from CEF.",1)
  return
 end
 local left,right={},{}
 for _,id in ipairs(type(data.left)=="table" and data.left or {}) do
  id=tonumber(id)
  if id and legacySupported[id] then table.insert(left,{id}) end
 end
 local allowed={}
 for _,cfg in ipairs((RightSide and RightSide.ComboBox) or {}) do allowed[cfg[8]]={} for _,o in ipairs(cfg[7] or {}) do allowed[cfg[8]][tostring(o[4])]=o[4] end end
 for _,cfg in ipairs((RightSide and RightSide.EditBox) or {}) do allowed[cfg[9]]={numeric=true,min=tonumber(cfg[10]),max=tonumber(cfg[11])} end
 for _,entry in ipairs(type(data.right)=="table" and data.right or {}) do
  local key=tostring(entry.key or "")
  local rule=allowed[key]
  if rule then
   if rule.numeric then
    local n=tonumber(entry.value)
    if n and n>rule.min and n<rule.max then table.insert(right,{key,tostring(n)}) end
   else
    local v=rule[tostring(entry.value)]
    if v~=nil then table.insert(right,{key,v}) end
   end
  end
 end
 local engine=tonumber(data.engine) or 0
 if engine<0 or engine>3 or engine%1~=0 then engine=0 end
 -- The legacy test backend does not apply engine packages; only purchase can.
 if doTest then engine=0 end
 if #left==0 and #right==0 and engine==0 then
  outputChatBox("[Tune] No valid upgrades selected.",localPlayer,255,90,90)
  return
 end
 legacySubmitting=true
 local targetName,vehicleID=legacyTargetName,legacyVehicleID
 closeTuneCEF()
 if doTest then
  triggerServerEvent("TuneSystem:Test",localPlayer,localPlayer,targetName,left,right)
 else
  triggerServerEvent("TuneSystem:TuneVehicle",localPlayer,localPlayer,targetName,vehicleID,left,right,engine)
 end
 outputDebugString("[Tune CEF] Submitted legacy tune request; test="..tostring(doTest)..".",3)
end

addEvent("Tune:LegacyApply",true)
addEventHandler("Tune:LegacyApply",browser,function(raw) outputDebugString("[Tune CEF DEBUG] Apply event received from CEF.",3); handleLegacySubmit(raw,false) end)
addEventHandler("Tune:LegacyTest",browser,function(raw) outputDebugString("[Tune CEF DEBUG] Test event received from CEF.",3); handleLegacySubmit(raw,true) end)

-- Close button fallback: the CEF header close hitbox is handled in Lua as well.
addEventHandler("onClientClick",root,function(button,state,x,y)
 if not panelOpen or button~="left" or state~="down" then return end
 local pw=math.min(980,sw*0.94)
 local px=(sw-pw)/2
 local py=sh*0.07
 if x>=px+pw-68 and x<=px+pw-18 and y>=py+8 and y<=py+58 then
  closeTuneCEF()
 end
end)



-- Fallback listeners also accept CEF events whose source is the resource root.
addEventHandler("Tune:VehiclePanelClose",root,function()
 outputDebugString("[Tune CEF DEBUG] close event reached Lua; source="..tostring(source)..", open="..tostring(panelOpen),3)
 if panelOpen then closeTuneCEF() end
end)
addEventHandler("Tune:LegacyApply",root,function(raw)
 if source==root then handleLegacySubmit(raw,false) end
end)
addEventHandler("Tune:LegacyTest",root,function(raw)
 if source==root then handleLegacySubmit(raw,true) end
end)
addEventHandler("Tune:VehiclePanelAction",root,function(action,value)
 if source~=root or not panelOpen or not currentVehicleID then return end
 outputDebugString("[Tune CEF DEBUG] equipment action reached Lua: "..tostring(action),3)
 if action=="mechanicNeon" and mechanicMode then
  triggerServerEvent("Tune:MechanicSetNeon",localPlayer,currentVehicleID,currentTargetName,value)
 else
  triggerServerEvent("Tune:VehiclePanelAction",localPlayer,currentVehicleID,action,value)
 end
end)


addEventHandler("onClientBrowserConsole",browser,function(message,sourceFile,line,priority) outputDebugString("[Tune CEF JS] "..tostring(message).." ("..tostring(sourceFile)..":"..tostring(line)..")",priority or 3) end)
