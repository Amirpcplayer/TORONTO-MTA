const $=id=>document.getElementById(id);
const root=$("f1"),modal=$("nameModal"),nameInput=$("nameInput"),nameError=$("nameError");
function callLua(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
function setAvatar(model){
 const id=Number(model),avatar=$("avatar");
 avatar.onerror=()=>{avatar.onerror=null;avatar.src="http://mta/ID/Files/Avatars/None.png";};
 if(!Number.isInteger(id)||id<1||id>312){avatar.src="http://mta/ID/Files/Avatars/None.png";return;}
 avatar.src="http://mta/ID/Files/Avatars/"+id+".png";
}
window.setF1Data=data=>{
 if(!data||typeof data!=="object")return;
 const map={Money:"statMoney","Bank-Money":"statBank",Gold:"statGold",Lvl:"statLevel","Fac/Fam":"statFaction",FP:"statFP","Member-ShipDays":"statMember",Spawn:"statSpawn",Respect:"statRespect","Phone-Number":"statPhone","Car-Slot":"statCars",Warns:"statWarns"};
 Object.entries(map).forEach(([key,id])=>{
  const node=$(id);
  if(node&&data[key]!==undefined&&data[key]!==null)node.textContent=String(data[key]);
 });
 if(data.Skin!==undefined&&data.Skin!==null)setAvatar(data.Skin);
 if(data.PlayerName)$("playerName").textContent=String(data.PlayerName);
 if(data.PlayerID!==undefined&&data.PlayerID!==null)$("playerId").textContent=String(data.PlayerID);
 callLua("f1:browserDebug","setF1Data received; keys="+Object.keys(data).join(","));
};
window.setF1Profile=data=>{
 $("playerName").textContent=data?.name||"—";
 $("playerId").textContent=data?.id??"—";
 if(Number(data?.model)>0)setAvatar(data.model);
};
window.openF1Animation=()=>{root.classList.remove("hidden","closing","opening");void root.offsetWidth;root.classList.add("opening");};
window.closeF1Animation=()=>{root.classList.remove("opening");root.classList.add("closing");setTimeout(()=>root.classList.add("hidden"),190);};
window.closeF1NameDialog=()=>modal.classList.add("hidden");
function setPage(page){
 $("profilePage").classList.toggle("hidden",page!=="profile");
 $("spawnPage").classList.toggle("hidden",page!=="spawn");
 $("shopPage").classList.toggle("hidden",page!=="shop");
 $("goShop").classList.toggle("active",page==="shop");
 $("goProfile").classList.toggle("active",page==="profile");
 $("goSpawn").classList.toggle("active",page==="spawn");
}
$("goShop").addEventListener("click",()=>setPage("shop"));
$("goSpawn").addEventListener("click",()=>setPage("spawn"));
$("goProfile").addEventListener("click",()=>setPage("profile"));
$("close").addEventListener("click",()=>callLua("f1:close"));
$("buyLevel").addEventListener("click",()=>callLua("f1:action","BuyLevel"));
document.querySelectorAll("[data-action]").forEach(b=>b.addEventListener("click",()=>{
 const action=b.dataset.action;
 if(action==="ChangeName"){modal.classList.remove("hidden");nameInput.value="";nameError.textContent="";nameInput.focus();return;}
 callLua("f1:action",action);
}));
$("nameClose").addEventListener("click",()=>modal.classList.add("hidden"));
function validateName(){
 const value=nameInput.value.trim(),valid=/^[A-Za-z0-9#@._-]{3,22}$/.test(value);
 nameError.textContent=valid?"":"Use 3–22 characters: A-Z, 0-9, # @ . - _";
 return valid?value:null;
}
$("nameCheck").addEventListener("click",()=>{const value=validateName();if(value)callLua("f1:checkName",value);});
$("nameApply").addEventListener("click",()=>{const value=validateName();if(value)callLua("f1:changeName",value);});
nameInput.addEventListener("input",()=>nameError.textContent="");
document.addEventListener("keydown",e=>{if(e.key==="Escape"){if(!modal.classList.contains("hidden"))modal.classList.add("hidden");else callLua("f1:close");}});
callLua("f1:browserDebug","F1 app.js loaded; CEF bridge="+(!!(window.mta&&window.mta.triggerEvent)));
callLua("f1:cefReady");
