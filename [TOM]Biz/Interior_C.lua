local sw,sh=guiGetScreenSize()
local browser,ready,visible=nil,false,false
local activeMode,activeBusinessID=nil,nil
local activeActionLabel='VOROOD'
local actionPending=false
local pendingElevatorOpen=nil
local elevatorVisuals={}
local disabledFactionElevatorIndexes = {
 [6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,
 [12]=true,[13]=true,[24]=true,[25]=true,
 [14]=true,[15]=true,[16]=true,[17]=true,[18]=true,[19]=true,
 [20]=true,[21]=true,[22]=true,[23]=true,[28]=true,[29]=true,
 [30]=true,[31]=true,[38]=true,[39]=true,[40]=true
}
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
 visible=state
 if state then actionPending=false end
 showCursor(state)
 if isElement(browser) then focusBrowser(state and browser or nil) end
end
addEventHandler("onClientResourceStart",resourceRoot,function()
 triggerServerEvent("bizElevator:requestVisuals",resourceRoot)
 cleanupRemovedExitVisualDuplicates()
 setTimer(cleanupRemovedExitVisualDuplicates,1000,60)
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
-- Open the elevator panel locally on marker contact instead of waiting
-- for a server round-trip. The server still validates access and teleportation.
local clientMarkerLabels = {
 [6]="PD",[7]="PD",[8]="PD",[9]="PD",[10]="PD",[11]="PD",
 [12]="FBI",[13]="FBI",[34]="FBI",[35]="FBI"
}
local clientFactionLabels = {
 [1]="PD",[2]="FBI",[3]="NG",[4]="MEDIC",[5]="ICA",
 [6]="TRAINING",[7]="NEWS",[9]="MECHANIC"
}
addEventHandler("onClientMarkerHit",root,function(hitElement,matchingDimension)
 if hitElement~=localPlayer or not matchingDimension or isPedInVehicle(localPlayer) then return end
 local index=tonumber(getElementData(source,"Elevator:Index"))
 if not index or disabledFactionElevatorIndexes[index] then return end
 local faction=tonumber(getElementData(source,"Faction")) or 0
 local name=getElementData(source,"ElevatorLabel")
  or clientMarkerLabels[index]
  or clientFactionLabels[faction]
  or getElementData(source,"Biz:Name")
  or getElementData(source,"bName")
  or getElementData(source,"BusinessName")
  or "ELEVATOR"
 local dx=tonumber(getElementData(source,"Int")) or 0
 local dd=tonumber(getElementData(source,"Dim")) or 0
 local action="VOROOD"
 local mx,my=getElementPosition(source)
 if math.abs(mx-914.1616)<2.0 and math.abs(my+1037.6444)<2.0 then
  action="VOROOD"
 elseif index==1 or index==2 or index==10 then
  action="PARKING"
 elseif index==8 then
  action="POSHTE-BAM"
 elseif dx==0 and dd==0 then
  action="KHOROOJ"
 end
 activeMode="faction"
 activeBusinessID=nil
 activeActionLabel=action
 if ready and isElement(browser) then
  toggle(true)
  executeBrowserJavascript(browser,"showElevator("..toJSON(tostring(name))..",'faction','faction',"..toJSON(action)..")")
 else
  pendingElevatorOpen={name=tostring(name),kind="faction",mode="faction",actionLabel=action}
 end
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
   dxDrawImage(0,0,1,1,browser,0,0,0,tocolor(255,255,255,0),true)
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
