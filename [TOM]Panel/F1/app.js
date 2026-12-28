const $=id=>document.getElementById(id);
const root=$("f1"),modal=$("nameModal"),nameInput=$("nameInput"),nameError=$("nameError");
const colorModal=$("colorModal"),colorInput=$("colorValue"),colorHex=$("colorHex"),colorPreview=$("colorPreview");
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
 // MTA's toJSON() may wrap the serialized root table in a one-item array.
 // Unwrap only that exact transport shape; preserve real arrays/invalid payloads.
 if(Array.isArray(data)&&data.length===1&&data[0]&&typeof data[0]==="object"&&!Array.isArray(data[0])){
  data=data[0];
  callLua("f1:browserDebug","normalized MTA toJSON single-item root wrapper");
 }
 if(!data||typeof data!=="object"||Array.isArray(data)){
  callLua("f1:browserDebug","setF1Data rejected payload; expected named object; received "+(Array.isArray(data)?"array":typeof data));
  return;
 }
 const fields={
  name:"playerName",id:"playerId",money:"statMoney",bank:"statBank",
  gold:"statGold",level:"statLevel",faction:"statFaction",fp:"statFP",
  membership:"statMember",spawn:"statSpawn",respect:"statRespect",
  phone:"statPhone",cars:"statCars",warns:"statWarns",
  gender:"statGender",registered:"statRegistered"
 };
 let rendered=0;
 Object.entries(fields).forEach(([key,id])=>{
  const node=$(id);
  if(!node)return;
  const value=data[key];
  node.textContent=value===undefined||value===null||value===""?"—":String(value);
  rendered++;
 });
 setAvatar(data.skin);
 rendered++;
 callLua("f1:browserDebug","setF1Data rendered named profile payload; fields="+rendered+", skin="+String(data.skin));
 callLua("f1:cefRendered",rendered,String(data.skin));
};
window.setF1Profile=data=>{
 $("playerName").textContent=data?.name||"—";
 $("playerId").textContent=data?.id??"—";
 if(data?.skin!==undefined&&data?.skin!==null)setAvatar(data.skin);
};
window.openF1Animation=()=>{setPage("profile");root.classList.remove("hidden","closing","opening");root.classList.add("opening");};
window.closeF1Animation=()=>{root.classList.remove("opening");root.classList.add("closing");setTimeout(()=>root.classList.add("hidden"),140);};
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

function normalizeHex(value){let v=String(value||"").trim();if(!v.startsWith("#"))v="#"+v;return /^#[0-9a-fA-F]{6}$/.test(v)?v.toLowerCase():null;}
let pickerHue=210,pickerSat=1,pickerVal=1;
function hsvToHex(h,s,v){const c=v*s,x=c*(1-Math.abs((h/60)%2-1)),m=v-c;let r=0,g=0,b=0;if(h<60){r=c;g=x;}else if(h<120){r=x;g=c;}else if(h<180){g=c;b=x;}else if(h<240){g=x;b=c;}else if(h<300){r=x;b=c;}else{r=c;b=x;}return "#"+[r,g,b].map(n=>Math.round((n+m)*255).toString(16).padStart(2,"0")).join("");}
function hexToHsv(hex){const n=parseInt(hex.slice(1),16),r=((n>>16)&255)/255,g=((n>>8)&255)/255,b=(n&255)/255,max=Math.max(r,g,b),min=Math.min(r,g,b),d=max-min;let h=0;if(d){if(max===r)h=60*(((g-b)/d)%6);else if(max===g)h=60*((b-r)/d+2);else h=60*((r-g)/d+4);}return [((h+360)%360),max?d/max:0,max];}
function renderColorPicker(){const hex=hsvToHex(pickerHue,pickerSat,pickerVal);colorPreview.style.background=hex;colorHex.value=hex.toUpperCase();$("svPicker").style.backgroundColor="hsl("+pickerHue+",100%,50%)";$("svThumb").style.left=(pickerSat*100)+"%";$("svThumb").style.top=((1-pickerVal)*100)+"%";$("hueThumb").style.left=(pickerHue/360*100)+"%";}
function updateColorPreview(value){const hex=normalizeHex(value);if(!hex)return;[pickerHue,pickerSat,pickerVal]=hexToHsv(hex);renderColorPicker();}
window.openColorNameDialog=()=>{[pickerHue,pickerSat,pickerVal]=[210,1,1];renderColorPicker();colorHex.classList.remove("invalid");colorModal.classList.remove("hidden");};
function closeColorDialog(){colorModal.classList.add("hidden");}
function updateSVFromPointer(e){const r=$("svPicker").getBoundingClientRect();pickerSat=Math.max(0,Math.min(1,(e.clientX-r.left)/r.width));pickerVal=1-Math.max(0,Math.min(1,(e.clientY-r.top)/r.height));renderColorPicker();}
function updateHueFromPointer(e){const r=$("huePicker").getBoundingClientRect();pickerHue=Math.max(0,Math.min(359.99,(e.clientY-r.top)/r.height*360));renderColorPicker();}
let draggingPicker=null;
$("svPicker").addEventListener("pointerdown",e=>{draggingPicker="sv";$("svPicker").setPointerCapture(e.pointerId);updateSVFromPointer(e);});
$("huePicker").addEventListener("pointerdown",e=>{draggingPicker="hue";$("huePicker").setPointerCapture(e.pointerId);updateHueFromPointer(e);});
window.addEventListener("pointermove",e=>{if(draggingPicker==="sv")updateSVFromPointer(e);else if(draggingPicker==="hue")updateHueFromPointer(e);});
window.addEventListener("pointerup",()=>draggingPicker=null);
$("colorClose").addEventListener("click",closeColorDialog);
$("colorCancel").addEventListener("click",closeColorDialog);
colorHex.addEventListener("input",()=>{const hex=normalizeHex(colorHex.value);if(hex){colorHex.classList.remove("invalid");[pickerHue,pickerSat,pickerVal]=hexToHsv(hex);renderColorPicker();}else colorHex.classList.add("invalid");});
document.querySelectorAll("[data-color]").forEach(swatch=>swatch.addEventListener("click",()=>updateColorPreview(swatch.dataset.color)));
$("colorApply").addEventListener("click",()=>{const hex=normalizeHex(colorHex.value);if(!hex){colorHex.classList.add("invalid");return;}colorHex.classList.remove("invalid");closeColorDialog();callLua("f1:setColorName",hex);});

$("nameClose").addEventListener("click",()=>modal.classList.add("hidden"));
function validateName(){
 const value=nameInput.value.trim(),valid=/^[A-Za-z0-9#@._-]{3,22}$/.test(value);
 nameError.textContent=valid?"":"Use 3–22 characters: A-Z, 0-9, # @ . - _";
 return valid?value:null;
}
$("nameCheck").addEventListener("click",()=>{const value=validateName();if(value)callLua("f1:checkName",value);});
$("nameApply").addEventListener("click",()=>{const value=validateName();if(value)callLua("f1:changeName",value);});
nameInput.addEventListener("input",()=>nameError.textContent="");
document.addEventListener("keydown",e=>{if(e.key==="Escape"){if(!colorModal.classList.contains("hidden"))closeColorDialog();else if(!modal.classList.contains("hidden"))modal.classList.add("hidden");else callLua("f1:close");}});
callLua("f1:browserDebug","F1 app.js loaded; CEF bridge="+(!!(window.mta&&window.mta.triggerEvent)));
callLua("f1:cefReady");
