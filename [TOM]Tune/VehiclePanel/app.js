let state={id:0,kits:{},neon:{installed:false,enabled:false,color:[255,255,255]}};
function mta(name,...args){if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent(name,...args);}
function closePanel(){mta("Tune:VehiclePanelClose");}
function action(type,value){mta("Tune:VehiclePanelAction",type,value);}
function setVehicleTunePanel(data){if(!data)return;state=data;render();
 const tools=document.getElementById("mechanic-tools");
 tools.classList.toggle("visible",!!data.mechanicMode);
 document.querySelector("#neon-state").parentElement.parentElement.classList.toggle("hidden",!!data.mechanicMode);
 document.getElementById("target-name").textContent=data.targetName||"CUSTOMER VEHICLE";
 const color=Array.isArray(data.neon?.color)?data.neon.color:[255,255,255];
 document.getElementById("neon-color").value="#"+color.map(v=>Number(v).toString(16).padStart(2,"0")).join("");
}
function render(){
 const root=document.getElementById("kits");root.replaceChildren();
 root.parentElement.classList.toggle("hidden",!!state.mechanicMode);
 const labels={drift:["DRIFT","Controlled slide handling"],shoty:["SHOTY","Quick response setup"],sport:["SPORT","Balanced street performance"]};
 for(const key of ["drift","shoty","sport"]){
  const item=state.kits?.[key]||{},installed=!!item.installed,active=state.kits?.active===key;
  const card=document.createElement("article");card.className="kit"+(active?" active":"")+(installed?"":" locked");
  const mark=document.createElement("div");mark.className="kit-mark";mark.textContent=key==="drift"?"D":key==="shoty"?"S":"R";
  const info=document.createElement("div");info.className="kit-info";
  const name=document.createElement("b");name.textContent=labels[key][0];
  const desc=document.createElement("small");desc.textContent=installed?labels[key][1]:"Not installed";
  info.append(name,desc);
  const btn=document.createElement("button");btn.textContent=!installed?"NOT OWNED":active?"ACTIVE · TURN OFF":"ACTIVATE";
  btn.disabled=!installed;btn.addEventListener("click",()=>action("kit",key));
  card.append(mark,info,btn);root.append(card);
 }
 const n=state.neon||{},color=Array.isArray(n.color)?n.color:[255,255,255];
 document.getElementById("neon-state").textContent=n.installed?(n.enabled?"ACTIVE":"INSTALLED · OFF"):"NOT INSTALLED";
 document.getElementById("neon-name").textContent=n.installed?"CUSTOM NEON COLOR":"Neon unavailable";
 document.getElementById("neon-desc").textContent=n.installed?"RGB "+color.join(" / "):"Ask a mechanic to install neon or change its color.";
 document.getElementById("swatch").style.background="rgb("+color.join(",")+")";
 const toggle=document.getElementById("neon-toggle");toggle.disabled=!n.installed;toggle.hidden=!!state.mechanicMode;toggle.textContent=n.enabled?"TURN OFF":"TURN ON";
 toggle.onclick=()=>action("neon",!n.enabled);
}
document.getElementById("apply-neon").addEventListener("click",()=>action("mechanicNeon",document.getElementById("neon-color").value));
document.addEventListener("keydown",e=>{if(e.key==="Escape")closePanel();});
window.setVehicleTunePanel=setVehicleTunePanel;

// Prevent copying or selecting any panel text. The color picker remains usable.
document.addEventListener("copy",e=>e.preventDefault(),true);
document.addEventListener("cut",e=>e.preventDefault(),true);
document.addEventListener("contextmenu",e=>e.preventDefault(),true);
document.addEventListener("selectstart",e=>e.preventDefault(),true);
document.addEventListener("keydown",e=>{
 if((e.ctrlKey||e.metaKey)&&["c","x","a"].includes(e.key.toLowerCase())){e.preventDefault();e.stopPropagation();}
 if(e.key==="Insert"&&e.shiftKey){e.preventDefault();e.stopPropagation();}
},true);
