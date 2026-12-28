accSys = exports["[TOM]Accounts"]
miscSys = exports["[TOM]Core"]
adminSys = exports["[TOM]Staff"]
mysql = exports["[TOM]Accounts"]
notfSys = exports["[TOM]Notification"]
rentsys = exports["[TOM]Rent"]
logSys = exports["[TOM]Log"]

function RegisterCommand(Command,Function)
	addCommandHandler(Command,Function,false,false)
end