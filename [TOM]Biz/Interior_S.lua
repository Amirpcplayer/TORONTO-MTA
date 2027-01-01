local accSys = exports["[TOM]Accounts"]
local adminSys = exports["[TOM]Staff"]

local pendingElevators = {}
local markerLabels = {}
local elevatorLabels = {}
function Interior(hitElement,matchingDimension)
 if not matchingDimension or not isElement(hitElement) or getElementType(hitElement)~="player" or isPedInVehicle(hitElement) then return end
 if getElementDimension(source)~=getElementDimension(hitElement) or getElementInterior(source)~=getElementInterior(hitElement) then return end
 local fac=tonumber(getElementData(source,"Faction")) or 0
 local pf=tonumber(accSys:GetPlayerData(hitElement,"pFaction")) or 0
 if fac~=0 and not (pf>0 and pf<4) and fac~=pf then
  OutPutFactionError(hitElement,fac)
  triggerClientEvent(hitElement,"bizElevator:denied",resourceRoot)
  return
 end
 local d={x=tonumber(getElementData(source,"X")),y=tonumber(getElementData(source,"Y")),z=tonumber(getElementData(source,"Z")),rx=tonumber(getElementData(source,"RotX")) or 0,ry=tonumber(getElementData(source,"RotY")) or 0,rz=tonumber(getElementData(source,"RotZ")) or 0,int=tonumber(getElementData(source,"Int")) or 0,dim=tonumber(getElementData(source,"Dim")) or 0,marker=source}
 if not d.x or not d.y or not d.z then return end
 pendingElevators[hitElement]=d
 local elevatorIndex=tonumber(getElementData(source,"Elevator:Index")) or -1
 local label=getElementData(source,"ElevatorLabel") or markerLabels[elevatorIndex] or elevatorLabels[fac] or getElementData(source,"Biz:Name") or getElementData(source,"bName") or getElementData(source,"BusinessName") or "ELEVATOR"
 local actionLabel="VOROOD"
 local markerX,markerY = getElementPosition(source)
 if math.abs(markerX-914.1616)<2.0 and math.abs(markerY+1037.6444)<2.0 then
  -- FBI ground-floor entrance marker.
  actionLabel="VOROOD"
 elseif elevatorIndex==1 or elevatorIndex==2 or elevatorIndex==10 then
  actionLabel="PARKING"
 elseif elevatorIndex==8 then
  actionLabel="POSHTE-BAM"
 elseif tonumber(d.int)==0 and tonumber(d.dim)==0 then
  actionLabel="KHOROOJ"
 end
 triggerClientEvent(hitElement,"bizElevator:open",resourceRoot,tostring(label),actionLabel,elevatorIndex,source)
end
addEvent("bizElevator:enter",true)
addEventHandler("bizElevator:enter",resourceRoot,function()
 local p=client
 local d=pendingElevators[p]
 if not d or not isElement(p) or not isElement(d.marker) then return end
 local px,py,pz=getElementPosition(p)
 local mx,my,mz=getElementPosition(d.marker)
 if getElementInterior(p)~=getElementInterior(d.marker) or getElementDimension(p)~=getElementDimension(d.marker) or getDistanceBetweenPoints3D(px,py,pz,mx,my,mz)>4.5 then
  pendingElevators[p]=nil
  return
 end
 pendingElevators[p]=nil
 -- Apply the destination directly; do not depend on a helper from another resource.
 setElementInterior(p,d.int,d.x,d.y,d.z)
 setElementDimension(p,d.dim)
 setElementPosition(p,d.x,d.y,d.z)
 setElementRotation(p,d.rx,d.ry,d.rz)
 if isPedInVehicle(p) then removePedFromVehicle(p) end
end)
addEvent("bizElevator:cancel",true)
addEventHandler("bizElevator:cancel",resourceRoot,function() if client then pendingElevators[client]=nil end end)
addEventHandler("onPlayerQuit",root,function() pendingElevators[source]=nil end)

local factions = {
 {"Edare Police","#507dde",80,125,222,281},-- 1
 {"Police Federal","#2f64e1",47,100,225,265},-- 2
 {"Gard Meli","#1953e6",25,83,230,282},-- 3
 {"Pezeshk","#ff7700",255,119,0,70},-- 4
 {"ICA","#7a0707",122,7,7,117},-- 5
 {"Edare Amoozesh","#2fa1d6",47,161,214,172},-- 6
 {"KhabarNegar","#cd5c5c",205,92,92,295},-- 7
 {"Disabled Faction","#777777",255,255,255,0},-- 8 (reserved; not an active faction)
 {"Mechanic","#649c9e",100,156,158,50},-- 9
}
function OutPutFactionError(ThePlayer,FacID)
 if factions[FacID] then
  outputChatBox("#fc3600Shoma Nemitavanid Vared HQ In Faction Shavid!",ThePlayer,255,255,255,true)
 end
 triggerClientEvent("LockedSound",ThePlayer,ThePlayer)
end

local InteriorsTable = {
  --{ X, Y, Z, X2, Y2, Z2, RotX, RotY, RotZ, Int, Dim, Int2, Dim2, Faction, Clan},
    
	--1719.12805, -1657.61157, 20.06250
	--1718.12805, -1657.61157, 20.06250
	--1752.9365234375,-1894.1630859375,13.599926948547
  
  -------------------------------------------------------------------------------------------------------------------------------------
  
  { -1955.1848144531,-902.5771484375,-95.5625, -1963.220703125,-860.619140625,32.0234375, 0, 0, 0, 0, 0, 0, 0, 0},--Parking Sina
  { 254.78828430176,-1386.0933837891,-95.5625,  239.353515625,-1368.1015625,53.109375, 0, 0, 0, 0, 0, 0, 0, 0},--Parking Mamad IVAR
  
  { 1262.01171875,-772.798828125,1091.90625,  2164.41796875,1679.69921875,20.390625, 0, 0, 0, 5, 1219, 0, 0, 0},--Asansor Baby
  
  
 -- { 2421.546875,-1219.3935546875,25.487295150757,  1204.8251953125,-12.6474609375,1000.921875, 0, 0, 0, 0, 0, 2, 0, 0},--Sex In
  
  --{ 1204.8251953125,-13.6474609375,1000.921875,   2421.546875,-1221.3935546875,25.487295150757, 0, 0, 0, 2, 0, 0, 0, 0},--Sex Out
  
  --{ 2622.083984375,2345.6298828125,10.8203125,  2616.8154296875,2339.1728515625,17.8203125, 0, 0, 0, 0, 0, 0, 0, 0},--Asansor Hossein
  
  -------------------------------------------------------------------------------------------------------------------------------------
	{ 1733.513671875,-1912.0966796875,13.562038421631, -2030.1652832031,-116.91152191162,1059.21875, 0, 0, 0, 0, 0, 3, 0, 0},--Exam In
	{ -2030.2053222656,-118.99452972412,1059.21875, 1732.513671875,-1912.0966796875,13.562038421631, 0, 0, 88.762634277344, 3, 0, 0, 0, 0},--Exam Out
	{ 1555.31640625, -1675.6318359375, 16.1953125, 246.7626953125, 63.2734375, 1003.640625, 0, 0, 0, 0, 0, 6, 0, 0, 0},--PD LS In
	{ 246.8330078125, 62.400390625, 1003.640625, 1554.26171875, -1675.66796875, 16.1953125, 0, 0, 88.762634277344, 6, 0, 0, 0, 0},--PD LS Out
	{ 246.4384765625, 87.96875, 1003.640625, 1565.1953125, -1685.1162109375, 28.395587921143, 0, 0, 180, 6, 0, 0, 0, 1},--PD LS Up
	{ 1564.853515625, -1684.1484375, 28.395587921143, 246.3974609375, 86.6708984375, 1003.640625, 0, 0, 180, 0, 0, 6, 0, },--PD LS Down
	{ 242.2490234375,66.3427734375,1003.640625, 1568.6298828125,-1692.09375,5.890625, 0, 0, 180, 6, 0, 0, 0, 1},--PD LS Up
	{ 1568.6083984375,-1689.9736328125,6.21875, 243.5732421875,66.3701171875,1003.640625, 0, 0, 270, 0, 0, 6, 0, 1},--PD LS Down
	
	{ 914.162109375,-1004.2705078125,37.986621856689, 246.4642578125 ,113.0000000000 ,1003.21875, 0, 0, 0, 0, 0, 10, 0, 2},--Fbi LS In (spawn safely away from interior elevator marker)
	{ 246.4642578125 ,107.2998046875 ,1003.21875, 914.2916,-1002.4742,38.0226, 0, 0, 180, 10, 0, 0, 0, 0},--Fbi LS Out (functional exit)
	
	{ 1719.12805, -1657.61157, 20.06250, 1753.9365234375,-1894.1630859375,13.599926948547, 0, 0, 0, 1, 0, 0, 0, 9},--Mechanic LS In
	{ 1752.9365234375,-1894.1630859375,13.599926948547, 1718.12805, -1657.61157, 20.06250, 0, 0, 0, 0, 0, 1, 0, 9},--Mechanic LS Out

    { 648.6721, -1357.3390, 13.5694, 2324.4050, -1146.7272, 1050.7101, 0, 0, 0, 0, 0, 12, 84, 7, 0 }, -- KhabarNegar LS In
    { 2324.4556, -1148.8612, 1050.7101, 645.3589, -1352.8590, 13.5469, 0, 0, 0, 12, 84, 0, 0, 7, 0 }, -- KhabarNegar LS Out

	--{ X, Y, Z, X2, Y2, Z2, RotX, RotY, RotZ, Int, Dim, Int2, Dim2, Faction, Clan},

    { 734.0950, -1362.7874, 25.6922, 2316.2644, -1144.2177, 1054.3047, 0, 0, 0, 0, 0, 12, 84, 7, 0 }, -- KhabarNegar LS In
    { 2316.2644, -1144.2177, 1054.3047, 734.0950, -1362.7874, 25.6922, 0, 0, 0, 12, 84, 0, 0, 7, 0 }, -- KhabarNegar LS Out

     --{ X, Y, Z, X2, Y2, Z2, RotX, RotY, RotZ, Int, Dim, Int2, Dim2, Faction, Clan},

    { -2624.7014, 1412.7219, 7.0938, 386.7635, 173.7197, 1008.3828, 0, 0, 0, 0, 0, 3, 0, 5, 0 }, -- ICA HQ In
    { 390.7407, 173.8107, 1008.3828, -2623.1819, 1409.2825, 7.1016, 0, 0, 0, 3, 0, 0, 0, 5, 0 }, -- ICA HQ Out

    { 1546.4043, -1097.6320, 25.0625, 2324.4731, -1147.1914, 1050.7101, 0, 0, 0, 0, 0, 12, 45, 6, 0 }, -- Faction 6 In Amozesh
    { 2324.3899, -1149.5475, 1050.7101, 1549.0239, -1097.4785, 25.0625, 0, 0, 0, 12, 45, 0, 0, 6, 0 }, -- Faction 6 Out Amozrsh
	
	{ 909.0478515625,-1028.41015625,107.578125, 914.2265625,-1038.9716796875,31.8984375, 0, 0, 90, 0, 0, 0, 0, 2},--Fbi LS UP
	{ 914.2265625,-1037.9716796875,31.8984375, 908.0478515625,-1028.41015625,107.578125, 0, 0, 180, 0, 0, 0, 0, 2},--Fbi LS DOWN
	
	{ 569.220703125,-2598.966796875,6.317177772522, 115.91250610352,221.63917541504,985.26593017578, 0, 0, 180, 0, 0, 3, 0, 0},--CentralJail In
	{ 115.92324829102,223.87648010254,985.26593017578, 569.220703125,-2598.966796875,6.317177772522, 0, 0, 280, 3, 0, 0, 0, 0},--CentralJail Out
	
	{ 2041.3505859375,-1408.9580078125,17.1640625, 238.4551,142.3751,1003.0234, 0, 0, 180, 0, 0, 3, 0, 0, 0},--Medic LS In
	{ 238.7431640625,139.01953125,1003.0234375, 2036.9347,-1412.7458,16.9922, 0, 0, 0, 3, 0, 0, 0, 0},--Medic LS Out
	
	{ 3408.7763671875,67.536140441895,20.643749237061, 246.322265625, 108.970703125, 1003.21875, 0, 0, 0, 0, 0, 10, 2, 3},--NG In
	{ 246.322265625,108.970703125,1003.21875, 3405.9944,67.5410,20.6437, 0, 0, 180, 10, 2, 0, 0, 3},--NG Out (functional exit; offset from removed dead marker)
	
	{ -2770.7646484375,381.7919921875,27.325939178467,  -2770.7646484375,382.7919921875,27.325939178467, 0, 0, 0, 0, 2, 0, 0, 0},--Parking In
	{ -2770.7646484375,381.7919921875,27.325939178467,  -2770.7646484375,382.7919921875,27.325939178467, 0, 0, 0, 0, 0, 0, 2, 0},--Parking Out
	
	{ 1282.12109375,-808.2685546875,1086.6953125,  -1624.9853515625,860.3505859375,7.6875, 0, 0, 0, 5, 1219, 0, 2, 0},--Boni In
	{ -1624.9853515625,862.3505859375,7.6875,  1281.7333984375,-810.4326171875,1086.7016601562, 0, 0, 0, 0, 2, 5, 1219, 0},--Boni Out
	
	
	--{ 2233.9912109375,1714.3525390625,1012.3828125, 2020.3173828125,1007.8173828125,10.8203125, 0, 0, 0, 1, 0, 0, 0, 0},--Casino In
	--{ 2019.3173828125,1007.8173828125,10.8203125,  2233.9912109375,1713.3525390625,1012.3828125, 0, 0, 0, 0, 0, 1, 0, 0},--Casino Out
	
	

	{ 513.130859375,-2604.6689453125,2.6024899482727, 149.3193359375,223.16015625,985.26727294922, 0, 0, 90, 0, 0, 3, 0, 0},--Jail Back In
	{ 150.3193359375,223.16015625,985.26727294922, 513.130859375,-2604.6689453125,2.6024899482727, 0, 0, 220, 3, 0, 0, 0, 0},--Jail Back Out

	--[[{1211.166015625,-1095.66015625,25.534349441528, 2324.2841796875 ,-1148.2685546875 ,1050.7100830078, 0, 0, 0, 0, 0, 12, 45, 6},--School Ls In
	{ 2324.412109375 ,-1149.5380859375 ,1050.7100830078,  1211.166015625,-1093.66015625,25.534349441528, 0, 0, 0, 12, 45, 0, 0, 0},--School Ls Out

	{ 649.2705078125,-1357.3662109375,13.567534446716, 2324.2841796875 ,-1148.2685546875 ,1050.7100830078, 0, 0, 0, 0, 0, 12, 84, 7},--News Reporter In
	{ 2324.412109375 ,-1149.5380859375 ,1050.7100830078,  647.7529296875,-1357.2666015625,13.572189331055, 0, 0, 90, 12, 84, 0, 0, 0},--News Reporter Out
	
	{ 1122.7080078125 ,-2037.0146484375 ,69.894248962402, 141.71817016602 ,-106.53926086426 ,1218.5999755859, 0, 0, 180, 0, 0, 3, 0, 12},--Virus In
	{ 141.71817016602 ,-106.53926086426 ,1218.5999755859, 1122.7080078125 ,-2037.0146484375 ,69.894248962402, 0, 0, 180, 3, 0, 0, 0, 12},--Virus out
	
	{ 2745.544921875 ,-2089.4404296875 ,12.445066452026, 83.246101379395 ,-65.1376953125 ,1047.3000488281, 0, 0, 180, 0, 0, 6, 0, 14},--Silver In
	{ 83.246101379395 ,-65.1376953125 ,1047.3000488281,  2745.544921875 ,-2089.4404296875 ,12.445066452026, 0, 0, 180, 6, 0, 0, 0, 14},--Silver Out
	
	{ 738.56640625 ,-1261.5205078125 ,13.557945251465, 2519.1396484375 ,-1674.8560791016 ,1019.9879760742, 0, 0, 180, 0, 0, 3, 0, 15},--Grove In
	{ 2519.1396484375 ,-1674.8560791016 ,1019.9879760742,  738.56640625 ,-1261.5205078125 ,13.557945251465, 0, 0, 180, 3, 0, 0, 0, 15},--Grove Out
	
	{ 2336.572265625 ,-1789.6875 ,13.546875, 1002.264831543 ,2.4154295921326 ,1270.0554199219, 0, 0, 180, 0, 0, 3, 0, 10},--Tokyo In
	
	{ 1002.264831543 ,2.4154295921326 ,1270.0554199219,  2336.572265625 ,-1789.6875 ,13.546875, 0, 0, 180, 3, 0, 0, 0, 10},--Tokyo Out
	
	
	{ 987.498046875 ,-1624.5205078125 ,14.9296875, 965.33203125 ,-53.208984375 ,1001.1245727539, 0, 0, 180, 0, 0, 3, 0, 11},--Piky In
	{ 965.33203125 ,-53.208984375 ,1001.1245727539,  987.498046875 ,-1624.5205078125 ,14.9296875, 0, 0, 180, 3, 0, 0, 0, 11},--Piky Out]]
	
	
	{ 2085.1189, 2074.0269, 11.0547, 206.4627, -137.7076, 1003.0938, 0, 0, 180, 0, 0, 3, 0, 0, 0 }, -- Maket Shop In
	{ 207.0496, -139.9443, 1003.5078, 2085.1189, 2074.0269, 11.0547, 0, 0, 180, 3, 0, 0, 0, 0, 0 }, -- Maket Shop Out

	{ 326.99237060547 ,161.625 ,1101.4094238281,1426.9375 ,-968.240234375 ,37.426254272461, 0, 0, 180, 3, 0, 0, 0, 0},--Rob-Bank

    -- Current faction elevators (paired entry/exit markers; coordinates supplied by server owner).
    { 246.7698, 63.0245, 1003.6406, 1552.3253, -1675.7705, 16.1953, 0, 0, 0, 6, 0, 0, 0, 1, 0, "PD - MAIN EXIT" },
    { 1554.8486, -1675.6084, 16.1953, 246.375, 64.6899, 1003.6406, 0, 0, 0, 0, 0, 6, 0, 1, 0, "PD - MAIN ENTRANCE" },
    { 242.7689, 66.3472, 1003.6406, 1568.5577, -1692.3596, 5.8906, 0, 0, 180, 6, 0, 0, 0, 1, 0, "PD - PARKING EXIT" },
    { 1568.6545, -1689.9706, 6.2188, 244.2154, 66.3123, 1003.6406, 0, 0, 270, 0, 0, 6, 0, 1, 0, "PD - PARKING ENTRANCE" },
    { 246.3746, 87.7116, 1003.6406, 1565.1079, -1664.0405, 28.3956, 0, 0, 180, 6, 0, 0, 0, 1, 0, "PD - ROOFTOP EXIT" },
    { 1565.0377, -1666.1099, 28.3956, 246.3958, 85.1863, 1003.6406, 0, 0, 180, 0, 0, 6, 0, 1, 0, "PD - ROOFTOP ENTRANCE" },
    { 246.3996, 108.0936, 1003.2188, 914.4216, -1001.6027, 38.04, 0, 0, 0, 10, 0, 0, 0, 2, 0, "FBI - MAIN EXIT" },
    { 914.2639, -1004.0601, 37.9908, 246.3486, 110.6976, 1003.2188, 0, 0, 0, 0, 0, 10, 0, 2, 0, "FBI - MAIN ENTRANCE" },
    { 914.2534, -1038.1598, 31.8984, 906.1705, -1028.116, 107.5781, 0, 0, 0, 0, 0, 0, 0, 2, 0, "FBI - ROOFTOP ENTRANCE" },
    { 908.5901, -1028.2253, 107.5781, 914.2589, -1040.7743, 31.6085, 0, 0, 0, 0, 0, 0, 0, 2, 0, "FBI - ROOFTOP EXIT" },
    { 3405.7493, 67.7104, 20.6437, 246.3087, 107.7485, 1003.2188, 0, 0, 0, 0, 0, 10, 2, 3, 0, "NG - EXIT" },
    { 3408.4287, 67.5767, 20.6437, 246.4579, 109.6814, 1003.2188, 0, 0, 0, 0, 0, 10, 2, 3, 0, "NG - ENTRANCE" },
    { 246.4579, 109.6814, 1003.2188, 2033.9548, -1406.7842, 17.1997, 0, 0, 0, 10, 2, 0, 0, 4, 0, "MEDIC - EXIT" },
    { 2034.1173, -1402.822, 17.2943, 238.7414, 141.8591, 1003.0234, 0, 0, 0, 0, 0, 3, 0, 4, 0, "MEDIC - ENTRANCE" },
    { 389.8191, 173.7526, 1008.3828, -2623.918, 1410.0544, 7.0938, 0, 0, 0, 3, 0, 0, 0, 5, 0, "ICA - EXIT" },
    { -2624.5488, 1412.2736, 7.0938, 387.0663, 173.8584, 1008.3828, 0, 0, 0, 0, 0, 3, 0, 5, 0, "ICA - ENTRANCE" },
    { 2324.4055, -1148.9745, 1050.7101, 1210.8291, -1093.7181, 25.6414, 0, 0, 0, 12, 45, 0, 0, 6, 0, "TRAINING - EXIT" },
    { 1211.1654, -1096.1948, 25.5201, 2324.2637, -1146.7462, 1050.7101, 0, 0, 0, 0, 0, 12, 45, 6, 0, "TRAINING - ENTRANCE" },
    { 2324.4114, -1149.167, 1050.7101, 646.7644, -1357.5573, 13.5716, 0, 0, 0, 12, 84, 0, 0, 7, 0, "KHABARNEGAR - EXIT" },
    { 648.9555, -1357.3401, 13.5685, 2324.3579, -1146.6499, 1050.7101, 0, 0, 0, 0, 0, 12, 84, 7, 0, "KHABARNEGAR - ENTRANCE" },
    { 1718.8871, -1656.9021, 20.0625, 1755.9121, -1894.2075, 13.5999, 0, 0, 0, 1, 0, 0, 0, 9, 0, "MECHANIC - EXIT" },
    { 1753.0209, -1894.1273, 13.5999, 1717.8882, -1660.756, 20.2293, 0, 0, 0, 0, 0, 1, 0, 9, 0, "MECHANIC - ENTRANCE" },
}

local InteriorMarkers = {}
local InteriorPickups = {}

local FACTION_ELEVATOR_INDEXES = {
    [6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true, -- PD
    [12]=true,[13]=true,[24]=true,[25]=true, -- FBI
    [14]=true,[15]=true, -- Mechanic
    [16]=true,[17]=true,[18]=true,[19]=true, -- News / KhabarNegar
    [20]=true,[21]=true, -- ICA
    [22]=true,[23]=true, -- Training
    [28]=true,[29]=true, -- Medic
    [30]=true,[31]=true, -- NG
}

local function isFactionElevatorIndex(index)
    return FACTION_ELEVATOR_INDEXES[tonumber(index)] == true
end

-- Exact locations of the two obsolete FBI/NG duplicate exits reported in-game.
-- These are separate from the valid faction elevator rows and must be removed completely.
local REMOVED_ELEVATOR_AREAS = {
    {x=246.1023, y=108.9527, z=1003.2188, interior=10, dimension=0},
    {x=246.2704, y=107.2999, z=1003.2188, interior=10, dimension=2}
}

local function isRemovedElevatorPosition(x, y, z, interior, dimension)
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    interior, dimension = tonumber(interior), tonumber(dimension)
    if not x or not y or not z then return false end
    for _, area in ipairs(REMOVED_ELEVATOR_AREAS) do
        if interior == area.interior and dimension == area.dimension
            and getDistanceBetweenPoints2D(x, y, area.x, area.y) <= 0.55
            and math.abs(z - area.z) <= 1.0 then
            return true
        end
    end
    return false
end

local function isRemovedElevatorRow(row)
    -- Filter only a row placed directly on the obsolete marker coordinate.
    -- The valid FBI exit is nearby, so a broad cleanup radius must not hide it.
    local x, y, z = tonumber(row[1]), tonumber(row[2]), tonumber(row[3])
    if not x or not y or not z then return false end
    for _, area in ipairs(REMOVED_ELEVATOR_AREAS) do
        if tonumber(row[10]) == area.interior and tonumber(row[11]) == area.dimension
            and getDistanceBetweenPoints2D(x, y, area.x, area.y) <= 0.05
            and math.abs(z - area.z) <= 0.15 then
            return true
        end
    end
    return false
end

function CreateInteriors ()
    for i=1 , #InteriorsTable do
        local row = InteriorsTable[i]
        -- Build all valid faction elevators; the obsolete duplicate positions are not table rows.
        if not isRemovedElevatorRow(row) and not isFactionElevatorIndex(i) then
            InteriorMarkers[i] = createMarker(row[1], row[2], row[3] +.8, "cylinder", 1.0, 0, 0, 0, 0)
            setElementInterior(InteriorMarkers[i], row[10] or 0)
            setElementDimension(InteriorMarkers[i], row[11] or 0)
            setElementData(InteriorMarkers[i], "X", row[4])
            setElementData(InteriorMarkers[i], "Y", row[5])
            setElementData(InteriorMarkers[i], "Z", row[6])
            setElementData(InteriorMarkers[i], "RotX", row[7])
            setElementData(InteriorMarkers[i], "RotY", row[8])
            setElementData(InteriorMarkers[i], "RotZ", row[9])
            setElementData(InteriorMarkers[i], "Int", row[12])
            setElementData(InteriorMarkers[i], "Dim", row[13])
            setElementData(InteriorMarkers[i], "Faction", row[14])
            setElementData(InteriorMarkers[i], "Elevator:Index", i)
            if row[16] then
                setElementData(InteriorMarkers[i], "ElevatorLabel", row[16])
                setElementData(InteriorMarkers[i], "Biz:FactionElevatorV2", true)
            elseif markerLabels[i] then
                setElementData(InteriorMarkers[i], "ElevatorLabel", markerLabels[i])
            end
            addEventHandler("onMarkerHit", InteriorMarkers[i], Interior)
        end
    end
end

CreateInteriors()

-- Remove every obsolete marker/pickup at the two exact dead exits, including
-- legacy elements that were created before Biz:Entrance data was assigned.
-- Keep valid table-driven faction elevators (they carry Elevator:Index).
local function cleanupRemovedElevatorDuplicates()
    for _, elementType in ipairs({"marker", "pickup"}) do
        for _, element in ipairs(getElementsByType(elementType, root)) do
            if isElement(element) then
                local elevatorIndex = tonumber(getElementData(element, "Elevator:Index"))
                local x, y, z = getElementPosition(element)
                local isFactionElevator = isFactionElevatorIndex(elevatorIndex)
                if not isFactionElevator then
                    for index, row in ipairs(InteriorsTable) do
                        if isFactionElevatorIndex(index)
                            and getElementInterior(element) == (tonumber(row[10]) or 0)
                            and getElementDimension(element) == (tonumber(row[11]) or 0)
                            and getDistanceBetweenPoints2D(x, y, tonumber(row[1]), tonumber(row[2])) <= 0.85
                            and math.abs(z - (tonumber(row[3]) + 0.3)) <= 1.2 then
                            isFactionElevator = true
                            break
                        end
                    end
                end
                if getElementData(element, "Biz:FactionElevatorV2") ~= true
                    and (isFactionElevator or isRemovedElevatorPosition(x, y, z, getElementInterior(element), getElementDimension(element))) then
                    destroyElement(element)
                end
            end
        end
    end
end

cleanupRemovedElevatorDuplicates()
setTimer(cleanupRemovedElevatorDuplicates, 1000, 60)
addEventHandler("onResourceStart", root, function()
    setTimer(cleanupRemovedElevatorDuplicates, 1500, 1)
end)

-- Send every elevator icon position to each client. Local visual pickups are
-- pinned client-side, so an icon does not disappear with distance/interiors.
addEvent("bizElevator:requestVisuals", true)
addEventHandler("bizElevator:requestVisuals", resourceRoot, function()
    local p = client
    if not isElement(p) then return end
    local visuals = {}
    local elevatorRegistry = {}
    for i = 1, #InteriorsTable do
        local row = InteriorsTable[i]
        if not isRemovedElevatorRow(row) then
            -- Preload static labels once per client; marker entry only needs to send its index.
            if type(row[16]) == "string" and row[16] ~= "" then
                elevatorRegistry[i] = row[16]
            end
            if not isFactionElevatorIndex(i) then
                visuals[#visuals + 1] = {
                    x = row[1], y = row[2], z = row[3] + 0.3,
                    interior = row[10] or 0, dimension = row[11] or 0,
                    index = i
                }
            end
        end
    end
    triggerClientEvent(p, "bizElevator:visuals", resourceRoot, visuals)
    triggerClientEvent(p, "bizElevator:registry", resourceRoot, elevatorRegistry)
end)