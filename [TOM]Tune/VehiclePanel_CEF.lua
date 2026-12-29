local sw,sh=guiGetScreenSize()
local browserGUI=guiCreateBrowser(0,0,sw,sh,true,true,false)
local browser=guiGetBrowser(browserGUI)
local browserReady,panelOpen,currentVehicleID=false,false,false
local pendingPanelPayload=false
local pendingAdvancedPanel=false
local pendingSendTimer=false
local pendingSendAttempts=0
local pendingSendPanel
local mechanicMode=false
local currentTargetName=false
local selectingVehicle=false
local legacyMode=false
local legacyTargetName=false
local legacyVehicleID=false
local legacySupported={}
local legacyConfig={}
local legacyKitState={}
local legacySubmitting=false
local closeTuneCEF
guiSetVisible(browserGUI,false)
local function reportTuneClientStage(stage,details)
 local sent=triggerServerEvent("Tune:ClientRenderReport",localPlayer,currentVehicleID or 0,tostring(stage),tostring(details or ""))
 outputDebugString("[Tune CEF REPORT TX] stage="..tostring(stage).." sent="..tostring(sent).." vehicle="..tostring(currentVehicleID),3)
end

local function stopPendingSend()
 if pendingSendTimer and isTimer(pendingSendTimer) then killTimer(pendingSendTimer) end
 pendingSendTimer=false
end

pendingSendPanel=function()
 if not panelOpen or not pendingPanelPayload or not browserReady or not isElement(browser) then return false end
 stopPendingSend()
 pendingSendAttempts=pendingSendAttempts+1
 local renderer=pendingAdvancedPanel and "setAdvancedTunePanel" or "setVehicleTunePanel"
 local script="(function(){var fn=window["..toJSON(renderer).."];if(typeof fn!=='function'){console.error('[Tune CEF] Renderer not ready: "..renderer.."');return false;}try{fn("..pendingPanelPayload..");return true;}catch(e){console.error('[Tune CEF] Render exception: '+String(e&&e.stack||e));return false;}})();"
 local ok=executeBrowserJavascript(browser,script)
 -- executeBrowserJavascript returning true only means the JS string was queued;
 -- it does NOT mean the renderer function existed or rendered successfully.
 -- Retry until the JS renderer sends Tune:PanelRendered (which stops this timer).
 if pendingSendAttempts<20 then
  pendingSendTimer=setTimer(pendingSendPanel,300,1)
 else
  outputDebugString("[Tune CEF] No render acknowledgement after 20 dispatch attempts; last execute result="..tostring(ok),1)
  reportTuneClientStage("DISPATCH_TIMEOUT","attempts="..tostring(pendingSendAttempts)..";execute="..tostring(ok))
 end
 return ok
end

local function queuePendingPanel()
 stopPendingSend()
 pendingSendAttempts=0
 if browserReady then pendingSendPanel() end
end

local function sendPanel(id,kits,neon,mode,targetName)
 pendingAdvancedPanel=false
 pendingPanelPayload=toJSON({id=id,kits=kits,neon=neon,mechanicMode=mode==true,targetName=targetName}) or "{}"
 queuePendingPanel()
end
addEventHandler("onClientBrowserCreated",browser,function()
 outputDebugString("[Tune CEF DEBUG] Browser created.",3)
 reportTuneClientStage("BROWSER_CREATED","browser element created")
 setBrowserProperty(source,"transparency",true)
 loadBrowserURL(source,"http://mta/local/VehiclePanel/index.html")
end)
addEventHandler("onClientBrowserDocumentReady",browser,function()
 outputDebugString("[Tune CEF DEBUG] Browser document ready; enabling dispatch and requesting JS handshake.",3)
 reportTuneClientStage("DOCUMENT_READY","MTA browser document ready")
 -- MTA's document-ready callback is authoritative that the page loaded.
 -- The JS handshake is still requested, but a missed one can no longer deadlock /tune.
 browserReady=true
 executeBrowserJavascript(browser,"if(window.__tuneNotifyReady){window.__tuneNotifyReady();}else{console.warn('[Tune CEF] JS ready hook not available yet; Lua dispatch retry will continue.');}")
 if panelOpen and pendingPanelPayload then queuePendingPanel() end
end)

addEvent("Tune:CEFReady",true)
addEventHandler("Tune:CEFReady",browser,function()
 browserReady=true
 outputDebugString("[Tune CEF] JavaScript bridge and renderers are ready.",3)
 reportTuneClientStage("JS_BRIDGE_READY","Tune:CEFReady received from browser")
 if panelOpen and pendingPanelPayload then queuePendingPanel() end
end)

addEvent("Tune:PanelRendered",true)
addEventHandler("Tune:PanelRendered",browser,function(mode,stats)
 stopPendingSend()
 local details=type(stats)=="table" and (" left="..tostring(stats.left or 0).." combos="..tostring(stats.combos or 0).." edits="..tostring(stats.edits or 0).." engines="..tostring(stats.engines or 0).." upgrades="..tostring(stats.upgrades or 0)) or ""
 outputDebugString("[Tune CEF] Panel render acknowledged; mode="..tostring(mode)..details,3)
 reportTuneClientStage("PANEL_RENDERED","mode="..tostring(mode)..details)
 if mode=="legacy" and type(stats)=="table" and (tonumber(stats.combos) or 0)==0 and (tonumber(stats.edits) or 0)==0 and (tonumber(stats.engines) or 0)==0 then
  outputDebugString("[Tune CEF] WARNING: legacy renderer received no handling/engine options.",2)
 end
end)

addEvent("Tune:PanelRenderFailed",true)
addEventHandler("Tune:PanelRenderFailed",browser,function(message)
 outputDebugString("[Tune CEF] JavaScript render failed: "..tostring(message),1)
 reportTuneClientStage("PANEL_RENDER_FAILED",tostring(message))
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

local function buildLegacyOptions(supported,leftPrices,rightPrices,engineData,handling,installedUpgrades)
 local grouped={}
 local installed={}
 for _,upgradeID in ipairs(type(installedUpgrades)=="table" and installedUpgrades or {}) do installed[tonumber(upgradeID)]=true end
 for _,rawID in ipairs(type(supported)=="table" and supported or {}) do
  local id=tonumber(rawID)
  if id then
   local ok,slot=pcall(getVehicleUpgradeSlotName,id)
   if not ok or type(slot)~="string" or slot=="" then slot="Misc" end
   grouped[slot]=grouped[slot] or {}
   local price=leftPrices and leftPrices[slot]
   if slot=="Nitro" and leftPrices and leftPrices.Nitro then price=leftPrices.Nitro[id] end
   table.insert(grouped[slot],{id=id,label="Upgrade #"..id,price=type(price)=="table" and tonumber(price[1]) or 0,installed=installed[id]==true})
  end
 end
 local left={}
 for slot,items in pairs(grouped) do
  table.sort(items,function(a,b) return a.id<b.id end)
  local current={}
  for _,item in ipairs(items) do if item.installed then table.insert(current,item.id) end end
  table.insert(left,{slot=slot,items=items,current=current})
 end
 table.sort(left,function(a,b) return a.slot<b.slot end)

 -- Use the server's RightSideG as the authoritative configuration.
 local config=(type(engineData)=="table" and engineData) or (type(RightSide)=="table" and RightSide) or {}
 local combos={}
 for _,cfg in pairs(type(config.ComboBox)=="table" and config.ComboBox or {}) do
  local key=cfg[8]
  local item={label=tostring(cfg[1] or key or "Handling"),key=key,current=key and handling and handling[key],options={}}
  for _,opt in ipairs(type(cfg[7])=="table" and cfg[7] or {}) do
   table.insert(item.options,{label=tostring(opt[1] or opt[4]),value=opt[4],price=tonumber(opt[2]) or 0})
  end
  table.insert(combos,item)
 end
 local edits={}
 for _,cfg in pairs(type(config.EditBox)=="table" and config.EditBox or {}) do
  local key=cfg[9]
  table.insert(edits,{label=tostring(cfg[1] or key or "Handling"),key=key,min=tonumber(cfg[10]),max=tonumber(cfg[11]),price=tonumber(cfg[7]) or 0,current=key and handling and handling[key]})
 end
 table.sort(edits,function(a,b) return tostring(a.label)<tostring(b.label) end)
 local engines={}
 for i,e in ipairs(type(config.Engines)=="table" and config.Engines or {}) do
  table.insert(engines,{id=i,label=tostring(e[1] or ("Engine "..i)),price=tonumber(e[2]) or 0})
 end
 return {left=left,combos=combos,edits=edits,engines=engines}
end

addEvent("Tune:OpenAdvancedCEF_V2",true)
addEventHandler("Tune:OpenAdvancedCEF_V2",root,function(player,targetName,vehicleID,handling,supported,leftPrices,rightPrices,engineData,installedUpgrades,engineLevel,kitState)
 outputDebugString("[Tune CEF] Dedicated ADVANCED /tune event received; source="..tostring(source).." player="..tostring(player).." localPlayer="..tostring(localPlayer).." vehicle="..tostring(vehicleID)..".",3)
  triggerServerEvent("Tune:AdvancedClientAck", localPlayer, vehicleID, "EVENT_RECEIVED", "source="..tostring(source)..";playerMatch="..tostring(player==localPlayer))

 if player~=localPlayer then
  outputDebugString("[Tune CEF] Advanced tune event ignored: player mismatch.",2)
  return
 end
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
 legacyConfig=type(engineData)=="table" and engineData or {}
 legacyKitState=type(kitState)=="table" and kitState or {}
 for _,id in ipairs(supported) do legacySupported[tonumber(id)]=true end
 local options=buildLegacyOptions(supported,leftPrices,rightPrices,engineData,handling,installedUpgrades)
 local payload={mode="legacy",id=legacyVehicleID,targetName=legacyTargetName,handling=handling,options=options,installedUpgrades=installedUpgrades or {},engineLevel=tonumber(engineLevel) or 0,kits=legacyKitState}
 local encoded=toJSON(payload)
 outputDebugString("[Tune CEF RX] args player="..tostring(player==localPlayer).." target="..tostring(targetName).." vehicle="..tostring(vehicleID).." handling="..tostring(type(handling)).." supported="..tostring(type(supported)=="table" and #supported or -1).." leftPrices="..tostring(type(leftPrices)).." rightPrices="..tostring(type(rightPrices)).." engineData="..tostring(type(engineData)).." comboCfg="..tostring(type(engineData)=="table" and type(engineData.ComboBox)=="table" and #engineData.ComboBox or -1).." editCfg="..tostring(type(engineData)=="table" and type(engineData.EditBox)=="table" and (function() local n=0 for _ in pairs(engineData.EditBox or {}) do n=n+1 end return n end)() or -1).." engineCfg="..tostring(type(engineData)=="table" and type(engineData.Engines)=="table" and #engineData.Engines or -1),3)
 outputDebugString("[Tune CEF DEBUG] Payload built: id="..tostring(payload.id).." target="..tostring(payload.targetName).." json="..tostring(type(encoded)=="string" and #encoded or -1).." supported="..tostring(#supported).." leftGroups="..tostring(#options.left).." combos="..tostring(#options.combos).." edits="..tostring(#options.edits).." engines="..tostring(#options.engines).." installed="..tostring(type(installedUpgrades)=="table" and #installedUpgrades or 0),3)
 pendingPanelPayload=encoded or "{}"
 panelOpen=true
 mechanicMode=false
 guiSetVisible(browserGUI,true)
 guiBringToFront(browserGUI)
 focusBrowser(browser)
 showCursor(true)
 showChat(false)
 queuePendingPanel()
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
 for _,cfg in pairs(type(legacyConfig.ComboBox)=="table" and legacyConfig.ComboBox or {}) do
  local key=cfg[8]
  if key then allowed[key]={} for _,o in ipairs(type(cfg[7])=="table" and cfg[7] or {}) do allowed[key][tostring(o[4])]=o[4] end end
 end
 for _,cfg in pairs(type(legacyConfig.EditBox)=="table" and legacyConfig.EditBox or {}) do
  if cfg[9] then allowed[cfg[9]]={numeric=true,min=tonumber(cfg[10]),max=tonumber(cfg[11])} end
 end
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
 if not doTest then closeTuneCEF() end
 local sent
 if doTest then
  sent=triggerServerEvent("TuneSystem:Test",localPlayer,localPlayer,targetName,left,right)
  legacySubmitting=false
 else
  sent=triggerServerEvent("TuneSystem:TuneVehicle",localPlayer,localPlayer,targetName,vehicleID,left,right,engine)
 end
 outputDebugString("[Tune CEF] Submitted legacy tune request; test="..tostring(doTest).."; sent="..tostring(sent).."; left="..#left.."; right="..#right.."; engine="..tostring(engine)..".",3)
 if not sent then
  legacySubmitting=false
  outputChatBox("[Tune] Could not send request to server. Check resource/event state.",255,80,80)
 end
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
