const $=id=>document.getElementById(id);
const root=$("f1"),modal=$("nameModal"),nameInput=$("nameInput"),nameError=$("nameError");
function callLua(name,...args){
 if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);
}
window.setF1Data=data=>{
 const map={Money:"statMoney","Bank-Money":"statBank",Gold:"statGold",Lvl:"statLevel","Fac/Fam":"statFaction",FP:"statFP","Member-ShipDays":"statMember",Spawn:"statSpawn",Respect:"statRespect","Phone-Number":"statPhone","Car-Slot":"statCars",Warns:"statWarns"};
 Object.entries(map).forEach(([key,id])=>$(id).textContent=data?.[key]??"—");
};
window.setF1Profile=data=>{
 $("playerName").textContent=data?.name||"Player";
 $("playerId").textContent="ID "+(data?.id??"—");
 $("accountStatus").textContent=data?.logged?"ACCOUNT ONLINE":"NOT LOGGED IN";
 const avatar=$("avatar");
 avatar.onerror=()=>{avatar.onerror=null;avatar.src="http://mta/ID/Files/Avatars/0.png"};
 avatar.src="http://mta/ID/Files/Avatars/"+(Number(data?.model)||0)+".png";
};
window.openF1Animation=()=>{
 root.classList.remove("hidden","closing","opening");
 void root.offsetWidth;
 root.classList.add("opening");
};
window.closeF1Animation=()=>{
 root.classList.remove("opening");
 root.classList.add("closing");
 setTimeout(()=>root.classList.add("hidden"),190);
};
window.closeF1NameDialog=()=>modal.classList.add("hidden");
function setPage(page){
 document.querySelectorAll(".tab").forEach(b=>b.classList.toggle("active",b.dataset.page===page));
 $("overview").classList.toggle("hidden",page!=="overview");
 $("storePage").classList.toggle("hidden",page!=="store");
 $("spawnPage").classList.toggle("hidden",page!=="spawn");
}
function validateName(){
 const value=nameInput.value.trim();
 const valid=/^[A-Za-z0-9#@._-]{3,22}$/.test(value);
 nameError.textContent=valid?"":"Use 3–22 characters: A-Z, 0-9, # @ . - _";
 return valid?value:null;
}
document.querySelectorAll(".tab").forEach(b=>b.addEventListener("click",()=>setPage(b.dataset.page)));
$("close").addEventListener("click",()=>callLua("f1:close"));
$("buyLevel").addEventListener("click",()=>callLua("f1:action","BuyLevel"));
document.querySelectorAll("[data-action]").forEach(b=>b.addEventListener("click",()=>{
 const action=b.dataset.action;
 if(action==="ChangeName"){
  modal.classList.remove("hidden");
  nameInput.value="";
  nameError.textContent="";
  nameInput.focus();
  return;
 }
 callLua("f1:action",action);
}));
$("nameClose").addEventListener("click",()=>modal.classList.add("hidden"));
$("nameCheck").addEventListener("click",()=>{
 const value=validateName();
 if(value)callLua("f1:checkName",value);
});
$("nameApply").addEventListener("click",()=>{
 const value=validateName();
 if(value)callLua("f1:changeName",value);
});
nameInput.addEventListener("input",()=>{nameError.textContent="";});
document.addEventListener("keydown",e=>{
 if(e.key==="Escape"){
  if(!modal.classList.contains("hidden"))modal.classList.add("hidden");
  else callLua("f1:close");
 }
});
callLua("f1:cefReady");
