const $=id=>document.getElementById(id);
const root=$("f1"),modal=$("nameModal"),nameInput=$("nameInput");
let currentPage="store";
function mta(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args)}
window.setF1Data=data=>{
 const map={Money:"statMoney","Bank-Money":"statBank",Gold:"statGold",Lvl:"statLevel","Fac/Fam":"statFaction",FP:"statFP","Member-ShipDays":"statMember",Spawn:"statSpawn",Respect:"statRespect","Phone-Number":"statPhone","Car-Slot":"statCars",Warns:"statWarns"};
 Object.entries(map).forEach(([key,id])=>$(id).textContent=data?.[key]??"—");
};
window.setF1Profile=(name,id,model,logged)=>{
 $("playerName").textContent=name||"Player";
 $("playerId").textContent="ID "+(id??"—");
 $("accountStatus").textContent=logged?"ACCOUNT ONLINE":"NOT LOGGED IN";
 const avatar=$("avatar");
 avatar.onerror=()=>{avatar.onerror=null;avatar.src="http://mta/ID/Files/Avatars/0.png"};
 avatar.src="http://mta/ID/Files/Avatars/"+(Number(model)||0)+".png";
};
window.openF1Animation=()=>{root.classList.remove("hidden","closing","opening");void root.offsetWidth;root.classList.add("opening")};
window.closeF1Animation=()=>{root.classList.remove("opening");root.classList.add("closing");setTimeout(()=>root.classList.add("hidden"),190)};
window.closeF1NameDialog=()=>modal.classList.add("hidden");
function setPage(page){
 currentPage=page;
 document.querySelectorAll(".tab").forEach(b=>b.classList.toggle("active",b.dataset.page===page));
 $("storePage").classList.toggle("hidden",page!=="store");
 $("spawnPage").classList.toggle("hidden",page!=="spawn");
 $("overview").classList.toggle("hidden",page!=="store");
 $("eyebrow").textContent=page==="store"?"YOUR ACCOUNT":"PREFERRED LOCATION";
 $("pageTitle").textContent=page==="store"?"Overview":"Spawn location";
}
document.querySelectorAll(".tab").forEach(b=>b.addEventListener("click",()=>setPage(b.dataset.page)));
$("close").addEventListener("click",()=>mta("f1:close"));
document.querySelectorAll("[data-action]").forEach(b=>b.addEventListener("click",()=>{
 const action=b.dataset.action;
 if(action==="ChangeName"){modal.classList.remove("hidden");nameInput.value="";nameInput.focus();return}
 mta("f1:action",action);
}));
$("nameClose").addEventListener("click",()=>modal.classList.add("hidden"));
$("nameCheck").addEventListener("click",()=>mta("f1:checkName",nameInput.value.trim()));
$("nameApply").addEventListener("click",()=>mta("f1:changeName",nameInput.value.trim()));
document.addEventListener("keydown",e=>{if(e.key==="Escape"){if(!modal.classList.contains("hidden"))modal.classList.add("hidden");else mta("f1:close")}});
mta("f1:cefReady");