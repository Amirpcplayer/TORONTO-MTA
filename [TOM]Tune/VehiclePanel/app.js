let state={id:0,kits:{},neon:{installed:false,enabled:false,color:[255,255,255]}};
let legacySelection={left:[],right:[],engine:0};
function triggerMTAEvent(name,...args){
 if(window.mta&&typeof window.mta.triggerEvent==="function"){window.mta.triggerEvent(name,...args);return true;}
 console.error("[Tune CEF] MTA bridge unavailable for",name);return false;
}
function normalizeTunePayload(data,source){
 if(Array.isArray(data)&&data.length===1&&data[0]&&typeof data[0]==="object"&&!Array.isArray(data[0])){
  console.warn("[Tune CEF] Normalized MTA toJSON single-item root wrapper from "+source);
  triggerMTAEvent("Tune:CEFDiagnostic","PAYLOAD_NORMALIZED",source);
  data=data[0];
 }
 if(!data||typeof data!=="object"||Array.isArray(data)){
  console.error("[Tune CEF] Invalid payload from "+source+"; type="+(Array.isArray(data)?"array":typeof data));
  triggerMTAEvent("Tune:CEFDiagnostic","INVALID_PAYLOAD",source+":"+typeof data);
  return null;
 }
 console.log("[Tune CEF] Payload received from "+source,JSON.stringify({
  id:data.id,targetName:data.targetName,mode:data.mode,
  handling:!!data.handling,options:!!data.options,
  left:Array.isArray(data.options?.left)?data.options.left.length:-1,
  combos:Array.isArray(data.options?.combos)?data.options.combos.length:-1,
  edits:Array.isArray(data.options?.edits)?data.options.edits.length:-1,
  engines:Array.isArray(data.options?.engines)?data.options.engines.length:-1
 }));
 return data;
}
function closePanel(){triggerMTAEvent("Tune:VehiclePanelClose");}
function action(type,value){triggerMTAEvent("Tune:VehiclePanelAction",type,value);}
function setVehicleTunePanel(data){
 data=normalizeTunePayload(data,"setVehicleTunePanel");if(!data)return;state=data;
 const legacy=data.mode==="legacy";
 document.getElementById("legacy-panel").classList.toggle("hidden",!legacy);
 document.getElementById("equipment-panel").classList.toggle("hidden",legacy);
 document.getElementById("panel-kicker").textContent=legacy?"MECHANIC WORKSHOP":"PERSONAL VEHICLE";
 document.getElementById("panel-title").textContent=legacy?"ADVANCED TUNING":"VEHICLE EQUIPMENT";
 if(legacy){renderLegacySafely(data);return;}
 triggerMTAEvent("Tune:PanelRendered","equipment",{kits:3});
 renderEquipment(data);
 const tools=document.getElementById("mechanic-tools");
 tools.classList.toggle("visible",!!data.mechanicMode);
 document.querySelector("#neon-state").parentElement.parentElement.classList.toggle("hidden",!!data.mechanicMode);
 document.getElementById("target-name").textContent=data.targetName||"CUSTOMER VEHICLE";
 const color=Array.isArray(data.neon?.color)?data.neon.color:[255,255,255];
 document.getElementById("neon-color").value="#"+color.map(v=>Number(v).toString(16).padStart(2,"0")).join("");
}
function renderEquipment(data){
 const root=document.getElementById("kits");root.replaceChildren();
 root.parentElement.classList.toggle("hidden",!!data.mechanicMode);
 const labels={drift:["DRIFT","Controlled slide handling"],shoty:["SHOTY","Quick response setup"],sport:["SPORT","Balanced street performance"]};
 for(const key of ["drift","shoty","sport"]){
  const item=data.kits?.[key]||{},installed=!!item.installed,active=data.kits?.active===key;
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
 const n=data.neon||{},color=Array.isArray(n.color)?n.color:[255,255,255];
 document.getElementById("neon-state").textContent=n.installed?(n.enabled?"ACTIVE":"INSTALLED · OFF"):"NOT INSTALLED";
 document.getElementById("neon-name").textContent=n.installed?"CUSTOM NEON COLOR":"Neon unavailable";
 document.getElementById("neon-desc").textContent=n.installed?"RGB "+color.join(" / "):"Ask a mechanic to install neon or change its color.";
 document.getElementById("swatch").style.background="rgb("+color.join(",")+")";
 const toggle=document.getElementById("neon-toggle");toggle.disabled=!n.installed;toggle.hidden=!!data.mechanicMode;toggle.textContent=n.enabled?"TURN OFF":"TURN ON";
 toggle.onclick=()=>action("neon",!n.enabled);
}
function makeSelect(options,placeholder){
 const select=document.createElement("select");
 const first=document.createElement("option");first.value="";first.textContent=placeholder||"Keep current";select.append(first);
 for(const opt of options){const o=document.createElement("option");o.value=String(opt.value);o.textContent=opt.label+(opt.price?" · $"+Number(opt.price).toLocaleString():"");select.append(o);}
 return select;
}
function renderLegacy(data){
 legacySelection={left:[],right:[],engine:0};
 document.getElementById("legacy-vehicle-id").textContent=String(data.id??"—");
 document.getElementById("legacy-target").textContent=data.targetName||"—";
 const upgrades=document.getElementById("legacy-upgrades");upgrades.replaceChildren();
 for(const group of (data.options?.left||[])){
  const row=document.createElement("div");row.className="legacy-row";
  const label=document.createElement("label");
  const installed=(group.current||[]).map(id=>"#"+id).join(", ");
  label.textContent=group.slot+(installed?" · Installed: "+installed:"");
  const select=makeSelect(group.items.map(i=>({label:i.label+(i.installed?" · INSTALLED":""),value:i.id,price:i.price})),"No change");
  select.addEventListener("change",()=>{legacySelection.left=legacySelection.left.filter(id=>!group.items.some(i=>i.id===id));if(select.value)legacySelection.left.push(Number(select.value));});
  row.append(label,select);upgrades.append(row);
 }
 const handling=document.getElementById("legacy-handling");handling.replaceChildren();
 for(const combo of (data.options?.combos||[])){
  const row=document.createElement("div");row.className="legacy-row";
  const label=document.createElement("label");label.textContent=combo.label+" · Current: "+String(combo.current??"—");
  const select=makeSelect(combo.options.map(o=>({label:o.label,value:o.value,price:o.price})),"Keep current");
  select.addEventListener("change",()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==combo.key);if(select.value!=="")legacySelection.right.push({key:combo.key,value:select.value});});
  row.append(label,select);handling.append(row);
 }
 for(const edit of (data.options?.edits||[])){
  const row=document.createElement("div");row.className="legacy-row";
  const label=document.createElement("label");label.textContent=edit.label+" · Current: "+String(edit.current??"—")+" · $"+Number(edit.price||0).toLocaleString()+" ("+edit.min+" to "+edit.max+")";
  const input=document.createElement("input");input.type="number";input.step="any";input.min=String(edit.min);input.max=String(edit.max);input.placeholder="Enter value";
  input.addEventListener("change",()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==edit.key);if(input.value!=="")legacySelection.right.push({key:edit.key,value:input.value});});
  row.append(label,input);handling.append(row);
 }
 const engines=document.getElementById("legacy-engines");engines.replaceChildren();
 const noEngine=document.createElement("label");noEngine.className="engine-option";
 const noRadio=document.createElement("input");noRadio.type="radio";noRadio.name="engine";noRadio.value="0";noRadio.checked=true;noRadio.addEventListener("change",()=>legacySelection.engine=0);
 noEngine.append(noRadio,document.createTextNode("Original engine"));engines.append(noEngine);
 for(const engine of (data.options?.engines||[])){
  const label=document.createElement("label");label.className="engine-option";
  const radio=document.createElement("input");radio.type="radio";radio.name="engine";radio.value=String(engine.id);radio.addEventListener("change",()=>legacySelection.engine=Number(engine.id));
  label.append(radio,document.createTextNode(engine.label+" · $"+Number(engine.price).toLocaleString()));engines.append(label);
 }
}
function submitLegacy(test){
 const payload=JSON.stringify(legacySelection);
 triggerMTAEvent(test?"Tune:LegacyTest":"Tune:LegacyApply",payload);
}

function notifyTuneReady(){
 if(window.__tuneReadySent)return;
 if(!window.mta||typeof window.mta.triggerEvent!=="function"){
  console.error("[Tune CEF] MTA bridge not available during ready handshake.");
  return;
 }
 window.__tuneReadySent=true;
 triggerMTAEvent("Tune:CEFReady");
}
window.__tuneNotifyReady=notifyTuneReady;
window.addEventListener("load",notifyTuneReady);

function renderLegacySafely(data){
 try{
  renderLegacy(data);
  const stats={
   payloadId:data.id??null,targetName:data.targetName??null,hasHandling:!!data.handling,hasOptions:!!data.options,
   left:Array.isArray(data.options?.left)?data.options.left.length:0,
   upgrades:Array.isArray(data.options?.left)?data.options.left.reduce((n,g)=>n+(Array.isArray(g.items)?g.items.length:0),0):0,
   combos:Array.isArray(data.options?.combos)?data.options.combos.length:0,
   edits:Array.isArray(data.options?.edits)?data.options.edits.length:0,
   engines:Array.isArray(data.options?.engines)?data.options.engines.length:0
  };
  triggerMTAEvent("Tune:PanelRendered","legacy",stats);
  console.log("[Tune CEF] Legacy panel rendered",JSON.stringify(stats));
 }catch(error){
  console.error("[Tune CEF] Legacy render failed",error&&error.stack||error);
  triggerMTAEvent("Tune:PanelRenderFailed",String(error&&error.stack||error));
 }
}
document.getElementById("legacy-apply").addEventListener("click",()=>submitLegacy(false));
document.getElementById("legacy-test").addEventListener("click",()=>submitLegacy(true));
document.getElementById("apply-neon").addEventListener("click",()=>action("mechanicNeon",document.getElementById("neon-color").value));
document.addEventListener("keydown",e=>{if(e.key==="Escape"){e.preventDefault();closePanel();}});
window.setVehicleTunePanel=setVehicleTunePanel;
// Dedicated /tune renderer; never routes through the vehicle-click equipment view.
window.setAdvancedTunePanel=function(data){
 data=normalizeTunePayload(data,"setAdvancedTunePanel");if(!data)return;
 state=data;
 document.getElementById("legacy-panel").classList.remove("hidden");
 document.getElementById("equipment-panel").classList.add("hidden");
 document.getElementById("panel-kicker").textContent="MECHANIC WORKSHOP";
 document.getElementById("panel-title").textContent="ADVANCED TUNING";
 renderLegacySafely(data);
};
document.addEventListener("copy",e=>e.preventDefault(),true);
document.addEventListener("cut",e=>e.preventDefault(),true);
document.addEventListener("contextmenu",e=>e.preventDefault(),true);
document.addEventListener("selectstart",e=>e.preventDefault(),true);
document.addEventListener("keydown",e=>{if((e.ctrlKey||e.metaKey)&&["c","x","a"].includes(e.key.toLowerCase())){e.preventDefault();e.stopPropagation();}},true);
