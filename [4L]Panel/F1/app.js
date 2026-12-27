const $=id=>document.getElementById(id);
const root=$("f1"),modal=$("nameModal"),nameInput=$("nameInput"),nameError=$("nameError");
function callLua(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
function setAvatar(model){
 const id=Number(model),avatar=$("avatar");
 avatar.onerror=()=>{
  avatar.onerror=null;
  avatar.src="http://mta/ID/Files/Avatars/None.png";
  callLua("f1:browserDebug","avatar image failed for model "+id+"; fallback=ID/Files/Avatars/None.png");
 };
 avatar.onload=()=>callLua("f1:browserDebug","avatar image loaded: "+id+".png");
 if(!Number.isInteger(id)||id<0||id>312){
  avatar.src="http://mta/ID/Files/Avatars/None.png";
  callLua("f1:browserDebug","invalid avatar model received: "+String(model));
  return;
 }
 avatar.src="http://mta/ID/Files/Avatars/"+id+".png";
}
window.setF1Data=data=>{
 // MTA toJSON may expose numeric Lua table keys as an object in some payload shapes.
 // Accept both a normal JSON array (0-based in JS) and a 1-based numeric-key object.
 let values;
 if(Array.isArray(data)){
  values=data;
 }else if(data&&typeof data==="object"){
  const zeroBased=Object.prototype.hasOwnProperty.call(data,"0");
  values=Array.from({length:15},(_,i)=>data[zeroBased?String(i):String(i+1)]);
 }else{
  values=null;
 }
 if(!values||values.length<15){
  callLua("f1:browserDebug","setF1Data rejected payload; type="+typeof data+", array="+Array.isArray(data)+", length="+(values?.length??"nil"));
  return;
 }
 values=values.slice(0,15);
 const ids=["playerName","playerId",null,"statMoney","statBank","statGold","statLevel","statFaction","statFP","statMember","statSpawn","statRespect","statPhone","statCars","statWarns"];
 let rendered=0;
 values.forEach((value,index)=>{
  if(value===undefined||value===null)return;
  if(index===2){setAvatar(value);rendered++;return;}
  const node=$(ids[index]);
  if(node){node.textContent=String(value);rendered++;}
 });
 callLua("f1:browserDebug","setF1Data received profile payload; fields="+values.length+", rendered="+rendered+", skin="+String(values[2]));
 callLua("f1:cefRendered",rendered,String(values[2]));
};
window.setF1Profile=data=>{
 $("playerName").textContent=data?.name||"—";
 $("playerId").textContent=data?.id??"—";
};
window.openF1Animation=()=>{setPage("profile");root.classList.remove("hidden","closing","opening");void root.offsetWidth;root.classList.add("opening");};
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
