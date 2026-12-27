local sw,sh=guiGetScreenSize()
local browser,ready,visible=nil,false,false
local bw,bh=500,268
local function toggle(state)
 visible=state
 showCursor(state)
 if isElement(browser) then focusBrowser(state and browser or nil) end
end
addEventHandler("onClientResourceStart",resourceRoot,function()
 browser=createBrowser(560,300,true,true)
 addEventHandler("onClientBrowserCreated",browser,function() loadBrowserURL(source,"http://mta/local/elevator.html") end)
 addEventHandler("onClientBrowserDocumentReady",browser,function() ready=true end)
end)
addEvent("bizElevator:open",true)
addEventHandler("bizElevator:open",resourceRoot,function(name)
 if not ready then
  outputChatBox("Elevator is loading. Try again.",255,190,90)
  triggerServerEvent("bizElevator:cancel",resourceRoot)
  return
 end
 toggle(true)
 executeBrowserJavascript(browser,"showElevator("..toJSON(tostring(name or "ELEVATOR"))..")")
end)
addEvent("bizElevator:enter",true)
addEventHandler("bizElevator:enter",root,function()
 if visible then toggle(false); triggerServerEvent("bizElevator:enter",resourceRoot) end
end)
addEvent("bizElevator:cancel",true)
addEventHandler("bizElevator:cancel",root,function()
 if visible then toggle(false); triggerServerEvent("bizElevator:cancel",resourceRoot) end
end)
addEventHandler("onClientRender",root,function()
 if visible and ready and isElement(browser) then
  dxDrawImage((sw-bw)/2,(sh-bh)/2,bw,bh,browser,0,0,0,tocolor(255,255,255,255),true)
 end
end)
addEventHandler("onClientCursorMove",root,function(_,_,ax,ay)
 if not visible or not isElement(browser) then return end
 local x,y=(sw-bw)/2,(sh-bh)/2
 if ax>=x and ax<=x+bw and ay>=y and ay<=y+bh then
  injectBrowserMouseMove(browser,(ax-x)*560/bw,(ay-y)*300/bh)
 else
  injectBrowserMouseMove(browser,-1,-1)
 end
end)
addEventHandler("onClientClick",root,function(btn,state,ax,ay)
 if not visible or not isElement(browser) or btn~="left" then return end
 local x,y=(sw-bw)/2,(sh-bh)/2
 if ax>=x and ax<=x+bw and ay>=y and ay<=y+bh then
  if state=="down" then injectBrowserMouseDown(browser,"left") else injectBrowserMouseUp(browser,"left") end
 end
end)
addEventHandler("onClientKey",root,function(key,press)
 if visible and press and key=="escape" then
  cancelEvent()
  if isElement(browser) then executeBrowserJavascript(browser,"closeElevator()") end
 end
end)
addEventHandler("onClientResourceStop",resourceRoot,function()
 if isElement(browser) then destroyElement(browser) end
 showCursor(false)
end)
function EnterSound(p) if p==localPlayer then playSound("Enter.mp3",false) end end
addEvent("EnterSound",true); addEventHandler("EnterSound",root,EnterSound)
function LockedSound(p) if p==localPlayer then playSound("Locked.mp3",false) end end
addEvent("LockedSound",true); addEventHandler("LockedSound",root,LockedSound)
