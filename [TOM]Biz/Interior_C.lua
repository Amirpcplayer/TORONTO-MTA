local sw,sh=guiGetScreenSize()
local browser,ready,visible=nil,false,false
local activeMode,activeBusinessID=nil,nil
local activeActionLabel='VOROOD'
local actionPending=false
local pendingElevatorOpen=nil
local elevatorVisuals={}
local bw,bh=560,300

-- Build visual-only elevator icons locally and keep them streamed at all distances.
addEvent("bizElevator:visuals",true)
addEventHandler("bizElevator:visuals",resourceRoot,function(visuals)
 for _,pickup in ipairs(elevatorVisuals) do
  if isElement(pickup) then destroyElement(pickup) end
 end
 elevatorVisuals={}
 if type(visuals)~="table" then return end
 for _,v in ipairs(visuals) do
  local pickup=createPickup(tonumber(v.x),tonumber(v.y),tonumber(v.z),3,1318)
  if pickup then
   setElementInterior(pickup,tonumber(v.interior) or 0)
   setElementDimension(pickup,tonumber(v.dimension) or 0)
   setElementData(pickup,"Biz:ElevatorVisual",true,false)
   if setElementStreamable then setElementStreamable(pickup,false) end
   elevatorVisuals[#elevatorVisuals+1]=pickup
  end
 end
end)
addEventHandler("onClientPickupHit",root,function()
 if getElementData(source,"Biz:ElevatorVisual") then cancelEvent() end
end)
local function toggle(state)
 visible=state
 if state then actionPending=false end
 showCursor(state)
 if isElement(browser) then focusBrowser(state and browser or nil) end
end
addEventHandler("onClientResourceStart",resourceRoot,function()
 triggerServerEvent("bizElevator:requestVisuals",resourceRoot)
 browser=createBrowser(560,300,true,true)
 addEventHandler("onClientBrowserCreated",browser,function() loadBrowserURL(source,"http://mta/local/elevator.html") end)
 addEventHandler("onClientBrowserDocumentReady",browser,function()
  ready=true
  if pendingElevatorOpen then
   local p=pendingElevatorOpen
   pendingElevatorOpen=nil
   activeMode=p.mode
   activeBusinessID=p.businessID
   activeActionLabel=p.actionLabel or 'VOROOD'
   toggle(true)
   executeBrowserJavascript(browser,"showElevator("..toJSON(p.name)..","..toJSON(p.kind)..","..toJSON(p.mode)..","..toJSON(activeActionLabel)..")")
  end
 end)
end)
addEvent("bizElevator:open",true)
addEventHandler("bizElevator:open",resourceRoot,function(name,actionLabel)
 activeMode="faction"; activeBusinessID=nil; activeActionLabel=tostring(actionLabel or "VOROOD")
 if not ready or not isElement(browser) then
  pendingElevatorOpen={name=tostring(name or "ELEVATOR"),kind="faction",mode="faction",actionLabel=activeActionLabel}
  return
 end
 toggle(true)
 executeBrowserJavascript(browser,"showElevator("..toJSON(tostring(name or "ELEVATOR"))..",'faction','faction',"..toJSON(activeActionLabel)..")")
end)
addEvent("businessElevator:open",true)
addEventHandler("businessElevator:open",resourceRoot,function(name,mode,businessID)
 activeMode=mode=="exit" and "business-exit" or "business-enter"
 activeActionLabel=activeMode=="business-exit" and "KHOROOJ" or "VOROOD"
 activeBusinessID=tonumber(businessID)
 if not ready or not isElement(browser) then
  pendingElevatorOpen={name=tostring(name or "BUSINESS"),kind="business",mode=activeMode,businessID=activeBusinessID,actionLabel=activeActionLabel}
  return
 end
 toggle(true)
 executeBrowserJavascript(browser,"showElevator("..toJSON(tostring(name or "BUSINESS"))..",'business',"..toJSON(activeMode)..","..toJSON(activeActionLabel)..")")
end)
addEvent("businessElevator:openLocal",false)
addEventHandler("businessElevator:openLocal",root,function(name,businessID)
 activeMode="business-enter"
 activeActionLabel="VOROOD"
 activeBusinessID=tonumber(businessID)
 if not ready or not isElement(browser) then
  pendingElevatorOpen={name=tostring(name or "BUSINESS"),kind="business",mode=activeMode,businessID=activeBusinessID}
  return
 end
 toggle(true)
 executeBrowserJavascript(browser,"showElevator("..toJSON(tostring(name or "BUSINESS"))..",'business','business-enter',"..toJSON(activeActionLabel)..")")
end)

addEvent("bizElevator:enter",true)
addEventHandler("bizElevator:enter",root,function()
 if visible then
  toggle(false)
  if activeMode=="business-enter" then
   triggerServerEvent("requestTeleportToBiz",localPlayer,localPlayer,activeBusinessID)
  elseif activeMode=="business-exit" then
   triggerServerEvent("businessElevator:exit",resourceRoot,activeBusinessID)
  else
   triggerServerEvent("bizElevator:enter",resourceRoot)
  end
  activeMode,activeBusinessID=nil,nil
 end
end)
addEvent("bizElevator:cancel",true)
addEventHandler("bizElevator:cancel",root,function()
 if visible then
  toggle(false)
  if activeMode=="faction" then triggerServerEvent("bizElevator:cancel",resourceRoot) end
  activeMode,activeBusinessID=nil,nil
 end
end)
addEventHandler("onClientRender",root,function()
 if ready and isElement(browser) then
  if visible then
   dxDrawImage((sw-bw)/2,(sh-bh)/2,bw,bh,browser,0,0,0,tocolor(255,255,255,255),true)
  else
   -- Keep CEF's texture actively rendered while hidden, so opening the
   -- elevator panel does not wait for its first visible frame.
   dxDrawImage(-bw-2,-bh-2,bw,bh,browser,0,0,0,tocolor(255,255,255,255),true)
  end
 end
end)
addEventHandler("onClientCursorMove",root,function(_,_,ax,ay)
 if not visible or not isElement(browser) then return end
 local x,y=(sw-bw)/2,(sh-bh)/2
 if ax>=x and ax<=x+bw and ay>=y and ay<=y+bh then
  injectBrowserMouseMove(browser,ax-x,ay-y)
 else
  injectBrowserMouseMove(browser,-1,-1)
 end
end)
local function requestElevatorAction(action)
 if not visible or not isElement(browser) or actionPending then return end
 actionPending=true
 executeBrowserJavascript(browser,"startClosing()")
 setTimer(function()
  if visible then triggerEvent(action,root) end
 end,75,1)
end

addEventHandler("onClientClick",root,function(btn,state,ax,ay)
 if not visible or not isElement(browser) or btn~="left" or state~="down" then return end
 local x,y=(sw-bw)/2,(sh-bh)/2
 if ax<x or ax>x+bw or ay<y or ay>y+bh then return end
 local bx,by=ax-x,ay-y
 -- Handle the two visible buttons in Lua so CEF mouse injection cannot swallow clicks.
 if by>=210 and by<=276 then
  if bx>=90 and bx<=280 then
   requestElevatorAction("bizElevator:enter")
   cancelEvent()
   return
  elseif bx>=280 and bx<=470 then
   requestElevatorAction("bizElevator:cancel")
   cancelEvent()
   return
  end
 end
 injectBrowserMouseMove(browser,bx,by)
 injectBrowserMouseDown(browser,"left")
end)
addEventHandler("onClientClick",root,function(btn,state,ax,ay)
 if visible and isElement(browser) and btn=="left" and state=="up" then
  local x,y=(sw-bw)/2,(sh-bh)/2
  if ax>=x and ax<=x+bw and ay>=y and ay<=y+bh then
   local bx,by=ax-x,ay-y
   if not (by>=210 and by<=276 and ((bx>=90 and bx<=280) or (bx>=280 and bx<=470))) then
    injectBrowserMouseUp(browser,"left")
   end
  end
 end
end)
addEventHandler("onClientKey",root,function(key,press)
 if not visible or not press then return end
 if key=="escape" then
  cancelEvent()
  requestElevatorAction("bizElevator:cancel")
 elseif key=="enter" then
  cancelEvent()
  requestElevatorAction("bizElevator:enter")
 end
end)
addEventHandler("onClientResourceStop",resourceRoot,function()
 if isElement(browser) then destroyElement(browser) end
 for _,pickup in ipairs(elevatorVisuals) do
  if isElement(pickup) then destroyElement(pickup) end
 end
 elevatorVisuals={}
 pendingElevatorOpen=nil
 showCursor(false)
end)
function EnterSound(p) if p==localPlayer then playSound("Enter.mp3",false) end end
addEvent("EnterSound",true); addEventHandler("EnterSound",root,EnterSound)
function LockedSound(p) if p==localPlayer then playSound("Locked.mp3",false) end end
addEvent("LockedSound",true); addEventHandler("LockedSound",root,LockedSound)
