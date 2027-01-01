-- TORONTO Staff Roster
-- Read-only, server-authoritative roster data. Never trust client-supplied ranks.
local accounts = exports["[TOM]Accounts"]
local helperNames = {[1]="Beta Helper",[2]="Helper",[3]="Head Helper"}
local adminRanks = {
    [1]="Operator",[2]="Moderator",[3]="Bronze Admin",[4]="Silver Admin",
    [5]="Gold Admin",[6]="Diamond Admin",[7]="Design Admin",[8]="Head Admin",
    [9]="Supervisor",[10]="Director",[11]="Manager",[12]="Creator",
    [13]="Owner",[14]="Scripter",[15]="Founder"
}
local factionNames = {
    [1]="Police Department",[2]="Federal",[3]="Garde Meli",[4]="Medic",[5]="ICA"
}
local categoryTitles = {admins=true,helpers=true,leaders=true,subleaders=true}
local accountReadWarnings = {}
local function accountValue(player,key)
    local ok,value=pcall(function() return accounts:GetPlayerData(player,key) end)
    if not ok then
        local warningKey=tostring(key)..":"..tostring(getPlayerName(player))
        if not accountReadWarnings[warningKey] then
            accountReadWarnings[warningKey]=true
            outputDebugString("[TORONTO-STAFF-ROSTER] Accounts export error for "..tostring(getPlayerName(player)).." / "..tostring(key)..": "..tostring(value),1)
        end
        return nil
    end
    return value
end
local function cleanName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x","")
end
local function buildRoster()
    local groups={admins={},helpers={},leaders={},subleaders={}}
    local stats={online=0,loggedIn=0,adminRead=0,adminCount=0,helperCount=0,leaderCount=0,subleaderCount=0}
    for _,player in ipairs(getElementsByType("player")) do
        stats.online=stats.online+1
        if getElementData(player,"loggedIn")==true then
            stats.loggedIn=stats.loggedIn+1
            local rawAdmin=accountValue(player,"pAdmin")
            local admin=tonumber(rawAdmin)
            if admin==nil then
                outputDebugString("[TORONTO-STAFF-ROSTER] pAdmin unreadable for "..tostring(getPlayerName(player)).."; raw value="..tostring(rawAdmin),2)
                admin=0
            else
                stats.adminRead=stats.adminRead+1
            end
            local helper=tonumber(accountValue(player,"pHelper")) or 0
            local faction=tonumber(accountValue(player,"pFaction")) or 0
            local factionRank=tonumber(accountValue(player,"pFactionRank")) or 0
            local team=getPlayerTeam(player)
            local teamName=isElement(team) and getTeamName(team) or nil
            local factionName=""
            if faction>0 then
                factionName=factionNames[faction] or teamName or ("Faction "..faction)
                if factionNames[faction] and teamName and teamName:match("^Faction%s+%d+$") then
                    factionName=factionNames[faction]
                end
            end
            local adminRole = admin>=1 and (adminRanks[admin] or ("Admin Rank "..admin)) or nil
            local helperRole = helper>=1 and (helperNames[helper] or ("Helper Rank "..helper)) or nil
            local factionRole = factionName~="" and factionName or nil
            -- Accent priority is global per player: Admin > Helper > Faction.
            local displayRole, accent, accentSoft
            if adminRole then
                displayRole, accent, accentSoft = adminRole, "#ef4444", "rgba(239,68,68,.16)"
            elseif helperRole then
                displayRole, accent, accentSoft = helperRole, "#f59e0b", "rgba(245,158,11,.16)"
            elseif factionRole then
                local factionColors = {
                    [1]={"#38bdf8","rgba(56,189,248,.16)"},
                    [2]={"#a78bfa","rgba(167,139,250,.16)"},
                    [3]={"#34d399","rgba(52,211,153,.16)"},
                    [4]={"#fb7185","rgba(251,113,133,.16)"},
                    [5]={"#2dd4bf","rgba(45,212,191,.16)"}
                }
                local colors=factionColors[faction] or {"#2dd4bf","rgba(45,212,191,.16)"}
                displayRole, accent, accentSoft = factionRole, colors[1], colors[2]
            else
                displayRole, accent, accentSoft = "Player", "#2dd4bf", "rgba(45,212,191,.16)"
            end
            local base={
                name=cleanName(accountValue(player,"pName") or getPlayerName(player)),
                id=tostring(getElementData(player,"sessionID") or "?"),
                skin=tonumber(getElementModel(player)) or 0,
                savedSkin=tonumber(accountValue(player,"pSkin")) or 0,
                faction=factionName,
                displayRole=displayRole,
                accent=accent,
                accentSoft=accentSoft
            }
            if admin>=1 then
                local row={};for k,v in pairs(base) do row[k]=v end
                row.role=adminRole
                groups.admins[#groups.admins+1]=row
                stats.adminCount=stats.adminCount+1
            end
            if helper>=1 then
                local row={};for k,v in pairs(base) do row[k]=v end
                row.role=helperRole
                row.faction=row.role
                groups.helpers[#groups.helpers+1]=row
                stats.helperCount=stats.helperCount+1
            end
            if faction>0 and factionRank==7 then
                local row={};for k,v in pairs(base) do row[k]=v end
                row.role="Faction Leader"
                groups.leaders[#groups.leaders+1]=row
                stats.leaderCount=stats.leaderCount+1
            elseif faction>0 and factionRank==6 then
                local row={};for k,v in pairs(base) do row[k]=v end
                row.role="Faction Sub-Leader"
                groups.subleaders[#groups.subleaders+1]=row
                stats.subleaderCount=stats.subleaderCount+1
            end
        end
    end
    for _,rows in pairs(groups) do
        table.sort(rows,function(a,b) return string.lower(a.name)<string.lower(b.name) end)
    end
    return groups,stats
end
local function openRoster(player,category)
    if not isElement(player) or getElementType(player)~="player" or not categoryTitles[category] then return end
    local groups,stats=buildRoster()
    outputDebugString(("[TORONTO-STAFF-ROSTER] %s requested /%s | online=%d loggedIn=%d pAdminRead=%d admins=%d helpers=%d leaders=%d subleaders=%d")
        :format(getPlayerName(player),category,stats.online,stats.loggedIn,stats.adminRead,stats.adminCount,stats.helperCount,stats.leaderCount,stats.subleaderCount),3)
    local sent=triggerClientEvent(player,"toronto:staffRoster:open",resourceRoot,groups,category)
    outputDebugString("[TORONTO-STAFF-ROSTER] Server -> client event: "..tostring(sent),3)
    if not sent then
        outputChatBox("#ff5555[TORONTO] Staff roster: data could not be sent to your client. Check debugscript 3.",player,255,255,255,true)
    elseif stats.adminRead==0 and stats.loggedIn>0 then
        outputChatBox("#ffbb55[TORONTO] Staff roster: Accounts returned no readable pAdmin values. Check server debugscript 2/3.",player,255,255,255,true)
    end
end
addCommandHandler("admin",function(player) openRoster(player,"admins") end)
addCommandHandler("admins",function(player) openRoster(player,"admins") end)
addCommandHandler("helpers",function(player) openRoster(player,"helpers") end)
addCommandHandler("leaders",function(player) openRoster(player,"leaders") end)
addCommandHandler("subleaders",function(player) openRoster(player,"subleaders") end)
