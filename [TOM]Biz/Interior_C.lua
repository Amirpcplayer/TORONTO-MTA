local sw,sh=guiGetScreenSize()
local browser,ready,visible=nil,false,false
local activeMode,activeBusinessID=nil,nil
local activeActionLabel='VOROOD'
local actionPending=false
local pendingElevatorOpen=nil
local elevatorOpenSequence=0
local elevatorVisuals={}
local elevatorRegistry={}
local pendingRevealToken=nil
local revealTimer=nil
local activeElevatorMarker=nil
local disabledFactionElevatorIndexes = {
 [6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,
 [12]=true,[13]=true,[24]=true,[25]=true,
 [14]=true,[15]=true,[16]=true,[17]=true,[18]=true,[19]=true,
 [20]=true,[21]=true,[22]=true,[23]=true,[28]=true,[29]=true,
 [30]=true,[31]=true
}
local bw,bh=560,300
local animFrom,animTo=0,0
local animStarted=0
local animDuration=210
local closeAction=nil
local function easeOutCubic(t)
 local inv=1-t
 return 1-inv*inv*inv
end
local function panelProgress()
 local t=math.max(0,math.min(1,(getTickCount()-animStarted)/animDuration))
 return animFrom+(animTo-animFrom)*easeOutCubic(t)
end
local function beginPanelAnimation(target)
 animFrom=panelProgress()
 animTo=target
 animStarted=getTickCount()
end

-- Static elevator labels are received once during resource startup and cached locally.
-- The marker-hit event then carries only a compact index plus a fallback label.
addEvent("bizElevator:registry",true)
addEventHandler("bizElevator:registry",resourceRoot,function(registry)
 if type(registry)=="table" then elevatorRegistry=registry end
end)

-- Build visual-only elevator icons locally and keep them streamed at all distances.
addEvent("bizElevator:visuals",true)
addEventHandler("bizElevator:visuals",resourceRoot,function(visuals)
 for _,pickup in ipairs(elevatorVisuals) do
  if isElement(pickup) then destroyElement(pickup) end
 end
 elevatorVisuals={}
 if type(visuals)~="table" then return end
 for _,v in ipairs(visuals) do
  if not disabledFactionElevatorIndexes[tonumber(v.index)] then
   local pickup=createPickup(tonumber(v.x),tonumber(v.y),tonumber(v.z),3,1318)
   if pickup then
    setElementInterior(pickup,tonumber(v.interior) or 0)
    setElementDimension(pickup,tonumber(v.dimension) or 0)
    setElementData(pickup,"Biz:ElevatorVisual",true,false)
    setElementData(pickup,"Elevator:Index",tonumber(v.index) or -1,false)
    if setElementStreamable then setElementStreamable(pickup,false) end
    elevatorVisuals[#elevatorVisuals+1]=pickup
   end
  end
 end
end)

-- Client-side safeguard for any old local visual or streamed duplicate.
-- Both disabled exit locations are cleared; neither has a valid elevator marker.
local function cleanupRemovedExitVisualDuplicates()
 local areas={
  {x=246.1023,y=108.9527,z=1003.2188,interior=10,dimension=0},
  {x=246.2704,y=107.2999,z=1003.2188,interior=10,dimension=2}
 }
 for _,elementType in ipairs({"marker","pickup"}) do
  for _,element in ipairs(getElementsByType(elementType,root)) do
   if isElement(element) then
    local x,y,z=getElementPosition(element)
    for _,area in ipairs(areas) do
     local elevatorIndex=tonumber(getElementData(element,"Elevator:Index"))
     local isValidFactionElevator=elevatorIndex~=nil and elevatorIndex>0
     if not isValidFactionElevator
      and getElementInterior(element)==area.interior and getElementDimension(element)==area.dimension
      and getDistanceBetweenPoints2D(x,y,area.x,area.y)<=0.55 and math.abs(z-area.z)<=1.0 then
      destroyElement(element)
      break
     end
    end
   end
  end
 end
end

addEventHandler("onClientPickupHit",root,function()
 if getElementData(source,"Biz:ElevatorVisual") then cancelEvent() end
end)
addEventHandler("onClientElementStreamIn",root,function()
 local elementType=getElementType(source)
 if elementType=="marker" or elementType=="pickup" then
  setTimer(cleanupRemovedExitVisualDuplicates,50,1)
 end
end)
local function toggle(state)
 if not state then
  pendingRevealToken=nil
  if isTimer(revealTimer) then killTimer(revealTimer) end
  revealTimer=nil
 end
 if state then
  visible=true
  actionPending=false
  closeAction=nil
  beginPanelAnimation(1)
  showCursor(true)
  if isElement(browser) then focusBrowser(browser) end
 else
  visible=false
  actionPending=false
  closeAction=nil
  beginPanelAnimation(0)
  showCursor(false)
  if isElement(browser) then focusBrowser(nil) end
 end
end

-- Apply the title in CEF before revealing the panel. A short fallback prevents
-- a broken/missing CEF callback from leaving the elevator inaccessible.
local function displayElevator(data)
 if type(data)~="table" or not ready or not isElement(browser) then return false end
 elevatorOpenSequence=elevatorOpenSequence+1
 activeMode=data.mode
 activeBusinessID=data.businessID
 activeActionLabel=data.actionLabel or "VOROOD"
 -- CEF is preloaded: set all content before revealing the panel in this frame.
 local js="showElevator("..toJSON(data.name)..","..toJSON(data.kind)..","..toJSON(data.mode)..","..toJSON(activeActionLabel)..",0)"
 executeBrowserJavascript(browser,js)
 pendingRevealToken=nil
 if isTimer(revealTimer) then killTimer(revealTimer) end
 revealTimer=nil
 toggle(true)
 return true
end

-- CEF content is set synchronously before the panel is revealed.

addEventHandler("onClientResourceStart",resourceRoot,function()
 triggerServerEvent("bizElevator:requestVisuals",resourceRoot)
 cleanupRemovedExitVisualDuplicates()
 setTimer(cleanupRemovedExitVisualDuplicates,1000,60)
 browser=createBrowser(1120,600,true,true)
 addEventHandler("onClientBrowserCreated",browser,function() loadBrowserURL(source,"http://mta/local/elevator.html") end)
 addEventHandler("onClientBrowserDocumentReady",browser,function()
  ready=true
  if pendingElevatorOpen then
   local p=pendingElevatorOpen
   pendingElevatorOpen=nil
   displayElevator(p)
  end
 end)
end)
-- The server opens the panel only after validating the marker and recording
-- pendingElevators. This prevents a fast click from arriving before server state exists.
addEvent("bizElevator:open",true)
addEventHandler("bizElevator:open",resourceRoot,function(name,actionLabel,elevatorIndex,marker)
 -- Server confirmation prepares the authoritative teleport target.
 if isElement(marker) and activeElevatorMarker==marker and visible then return end
 activeElevatorMarker=isElement(marker) and marker or nil
 local cachedName=elevatorRegistry[tonumber(elevatorIndex)]
 local data={name=tostring(cachedName or name or "ELEVATOR"),kind="faction",mode="faction",actionLabel=tostring(actionLabel or "VOROOD")}
 if not ready or not isElement(browser) then pendingElevatorOpen=data; return end
 pendingElevatorOpen=nil
 displayElevator(data)
end)

-- Immediate presentation from the local marker and preloaded index/label cache.
-- Faction access and teleport destination remain exclusively server-authoritative.
addEventHandler("onClientMarkerHit",root,function(hitElement,matchingDimension)
 if hitElement~=localPlayer or not matchingDimension or isPedInVehicle(localPlayer) then return end
 if getElementData(source,"Biz:ElevatorVisual") then return end
 local index=tonumber(getElementData(source,"Elevator:Index"))
 if not index then return end
 if getElementInterior(localPlayer)~=getElementInterior(source) or getElementDimension(localPlayer)~=getElementDimension(source) then return end
 local x,y=getElementPosition(source)
 local name=getElementData(source,"ElevatorLabel") or elevatorRegistry[index] or "ELEVATOR"
 local destInt=tonumber(getElementData(source,"Int")) or 0
 local destDim=tonumber(getElementData(source,"Dim")) or 0
 local action="VOROOD"
 if math.abs(x-914.1616)<2.0 and math.abs(y+1037.6444)<2.0 then
  action="VOROOD"
 elseif index==1 or index==2 or index==10 then
  action="PARKING"
 elseif index==8 then
  action="POSHTE-BAM"
 elseif destInt==0 and destDim==0 then
  action="KHOROOJ"
 end
 activeElevatorMarker=source
 local data={name=tostring(name),kind="faction",mode="faction",actionLabel=action}
 if ready and isElement(browser) then displayElevator(data) else pendingElevatorOpen=data end
end)

addEvent("bizElevator:denied",true)
addEventHandler("bizElevator:denied",resourceRoot,function()
 if activeMode=="faction" and visible then
  activeElevatorMarker=nil
  toggle(false)
  activeMode,activeBusinessID=nil,nil
 end
end)
addEvent("businessElevator:open",true)
addEventHandler("businessElevator:open",resourceRoot,function(name,mode,businessID)
 local resolvedMode=mode=="exit" and "business-exit" or "business-enter"
 local actionLabel=resolvedMode=="business-exit" and "KHOROOJ" or "VOROOD"
 local data={name=tostring(name or "BUSINESS"),kind="business",mode=resolvedMode,businessID=tonumber(businessID),actionLabel=actionLabel}
 if not ready or not isElement(browser) then pendingElevatorOpen=data; return end
 pendingElevatorOpen=nil
 displayElevator(data)
end)
addEvent("businessElevator:openLocal",false)
addEventHandler("businessElevator:openLocal",root,function(name,businessID)
 local data={name=tostring(name or "BUSINESS"),kind="business",mode="business-enter",businessID=tonumber(businessID),actionLabel="VOROOD"}
 if not ready or not isElement(browser) then pendingElevatorOpen=data; return end
 pendingElevatorOpen=nil
 displayElevator(data)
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
  activeElevatorMarker=nil
 end
end)
addEvent("bizElevator:cancel",true)
addEventHandler("bizElevator:cancel",root,function()
 if visible then
  toggle(false)
  if activeMode=="faction" then triggerServerEvent("bizElevator:cancel",resourceRoot) end
  activeMode,activeBusinessID=nil,nil
  activeElevatorMarker=nil
 end
end)
addEventHandler("onClientRender",root,function()
 if not ready or not isElement(browser) then return end
 local progress=panelProgress()
 if progress<=0 then
  if visible and animTo==0 then
   local action=closeAction
   closeAction=nil
   if action then
    triggerEvent(action,root)
   else
    visible=false
    showCursor(false)
    focusBrowser(nil)
   end
  end
  return
 end
 local scale=0.965+(0.035*progress)
 local drawW,drawH=bw*scale,bh*scale
 local x=(sw-drawW)/2
 local y=(sh-drawH)/2-sh*0.072+(1-progress)*10
 local alpha=math.floor(255*progress)
 -- CEF renders the complete HTML panel; Lua only applies a single smooth alpha/scale pass.
 dxDrawImage(x,y,drawW,drawH,browser,0,0,0,tocolor(255,255,255,alpha),true)
end)
addEventHandler("onClientCursorMove",root,function(_,_,ax,ay)
 if not visible or not isElement(browser) then return end
 local progress=panelProgress()
 local scale=0.965+(0.035*progress)
 local drawW,drawH=bw*scale,bh*scale
 local x,y=(sw-drawW)/2,(sh-drawH)/2-sh*0.072+(1-progress)*10
 if ax>=x and ax<=x+drawW and ay>=y and ay<=y+drawH then
  injectBrowserMouseMove(browser,(ax-x)/scale*2,(ay-y)/scale*2)
 else
  injectBrowserMouseMove(browser,-1,-1)
 end
end)
local function requestElevatorAction(action)
 if not visible or not isElement(browser) or actionPending then return end
 actionPending=true
 closeAction=action
 beginPanelAnimation(0)
end

addEventHandler("onClientClick",root,function(btn,state,ax,ay)
 if not visible or not isElement(browser) or btn~="left" then return end
 local progress=panelProgress()
 local scale=0.965+(0.035*progress)
 local drawW,drawH=bw*scale,bh*scale
 local x,y=(sw-drawW)/2,(sh-drawH)/2-sh*0.072+(1-progress)*10
 if ax<x or ax>x+drawW or ay<y or ay>y+drawH then return end
 local bx,by=(ax-x)/scale,(ay-y)/scale
 if state=="down" then
  if actionPending then cancelEvent(); return end
  if by>=190 and by<=228 then
   if bx>=125 and bx<277 then
    requestElevatorAction("bizElevator:cancel")
   elseif bx>=284 and bx<=435 then
    requestElevatorAction("bizElevator:enter")
   end
   cancelEvent()
   return
  elseif bx>=405 and bx<=440 and by>=70 and by<=108 then
   requestElevatorAction("bizElevator:cancel")
   cancelEvent()
   return
  end
  injectBrowserMouseMove(browser,bx*2,by*2)
  injectBrowserMouseDown(browser,"left")
  cancelEvent()
 elseif state=="up" then
  injectBrowserMouseMove(browser,bx*2,by*2)
  injectBrowserMouseUp(browser,"left")
  cancelEvent()
 end
end)
addEventHandler("onClientKey",root,function(key,press)
 if not visible or not press or actionPending then return end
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
