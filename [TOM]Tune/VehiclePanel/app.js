let state={id:0,kits:{},neon:{installed:false,enabled:false,color:[255,255,255]}};
let legacySelection={left:[],right:[],engine:0};
let legacyKitState={};
function triggerMTAEvent(name,...args){
 if(window.mta&&typeof window.mta.triggerEvent==="function"){window.mta.triggerEvent(name,...args);return true;}
 console.error("[Tune CEF] MTA bridge unavailable for",name);return false;
}
function normalizeTunePayload(data,source){
 if(Array.isArray(data)&&data.length===1&&data[0]&&typeof data[0]==="object"&&!Array.isArray(data[0])){
  console.warn("[Tune CEF] Normalized MTA toJSON single-item root wrapper from "+source);
  data=data[0];
 }
 if(!data||typeof data!=="object"||Array.isArray(data)){
  console.error("[Tune CEF] Invalid payload from "+source+"; type="+(Array.isArray(data)?"array":typeof data));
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
 const root=document.createElement("div");root.className="tune-select";
 const trigger=document.createElement("button");trigger.type="button";trigger.className="tune-select-trigger";
 const valueNode=document.createElement("span");valueNode.className="tune-select-value";
 const arrow=document.createElement("span");arrow.className="tune-select-arrow";arrow.textContent="⌄";trigger.append(valueNode,arrow);
 const menu=document.createElement("div");menu.className="tune-select-menu";menu.hidden=true;let current="";
 const labelFor=value=>{const found=options.find(o=>String(o.value)===String(value));return found?found.label+(found.price?" · $"+Number(found.price).toLocaleString():""):(placeholder||"Keep current");};
 const setValue=value=>{current=String(value);valueNode.textContent=labelFor(current);root.classList.remove("is-open");menu.hidden=true;root.dispatchEvent(new Event("change"));};
 const first=document.createElement("button");first.type="button";first.className="tune-select-option is-placeholder";first.textContent=placeholder||"Keep current";first.addEventListener("click",()=>setValue(""));menu.append(first);
 for(const opt of options){const item=document.createElement("button");item.type="button";item.className="tune-select-option";item.textContent=opt.label+(opt.price?" · $"+Number(opt.price).toLocaleString():"");item.addEventListener("click",()=>setValue(opt.value));menu.append(item);}
 trigger.addEventListener("click",e=>{e.preventDefault();e.stopPropagation();document.querySelectorAll(".tune-select.is-open").forEach(other=>{if(other!==root){other.classList.remove("is-open");other.querySelector(".tune-select-menu").hidden=true;}});const opening=menu.hidden;menu.hidden=!opening;root.classList.toggle("is-open",opening);});
 root.append(trigger,menu);valueNode.textContent=placeholder||"Keep current";Object.defineProperty(root,"value",{get:()=>current});return root;
}
function renderLegacy(data){
 legacySelection={left:[],right:[],engine:0};
 legacyKitState=data.kits||{};
 renderLegacyKits(legacyKitState);
 document.getElementById("legacy-vehicle-id").textContent=String(data.id??"—");
 document.getElementById("legacy-target").textContent=data.targetName||"—";
 const upgrades=document.getElementById("legacy-upgrades");upgrades.replaceChildren();
 for(const group of (data.options?.left||[])){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");
  const installed=(group.current||[]).map(id=>"#"+id).join(", ");label.textContent=group.slot+(installed?" · "+installed:"");
  const availableItems=group.items.filter(i=>!i.installed);\n  const select=makeSelect(availableItems.map(i=>({label:i.label,value:i.id,price:i.price})),"No change");\n  if(availableItems.length===0)select.querySelector(".tune-select-value").textContent="All installed";
  select.addEventListener("change",()=>{legacySelection.left=legacySelection.left.filter(id=>!group.items.some(i=>i.id===id));if(select.value)legacySelection.left.push(Number(select.value));});
  row.append(label,select);upgrades.append(row);
 }
 const handling=document.getElementById("legacy-handling");handling.replaceChildren();
 const comboHeading=document.createElement("div");comboHeading.className="subsection-title";comboHeading.textContent="PRESETS";handling.append(comboHeading);
 for(const combo of (data.options?.combos||[])){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");label.textContent=combo.label+" · "+String(combo.current??"—");
  const select=makeSelect(combo.options.map(o=>({label:o.label,value:o.value,price:o.price})),"Keep current");
  select.addEventListener("change",()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==combo.key);if(select.value!=="")legacySelection.right.push({key:combo.key,value:select.value});});
  row.append(label,select);handling.append(row);
 }
 const editHeading=document.createElement("div");editHeading.className="subsection-title";editHeading.textContent="FINE TUNING";handling.append(editHeading);
 for(const edit of (data.options?.edits||[])){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");label.textContent=edit.label+" · "+String(edit.current??"—");
  const input=document.createElement("input");input.type="number";input.step="any";input.min=String(edit.min);input.max=String(edit.max);input.placeholder=edit.min+" – "+edit.max;
  const syncEdit=()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==edit.key);if(input.value!=="")legacySelection.right.push({key:edit.key,value:input.value});};input.addEventListener("input",syncEdit);input.addEventListener("change",syncEdit);
  row.append(label,input);handling.append(row);
 }
 const engines=document.getElementById("legacy-engines");engines.replaceChildren();
 const noEngine=document.createElement("label");noEngine.className="engine-option";const noRadio=document.createElement("input");noRadio.type="radio";noRadio.name="engine";noRadio.value="0";noRadio.checked=true;noRadio.addEventListener("change",()=>legacySelection.engine=0);noEngine.append(noRadio,document.createTextNode("Original"));engines.append(noEngine);
 for(const engine of (data.options?.engines||[])){const label=document.createElement("label");label.className="engine-option";const radio=document.createElement("input");radio.type="radio";radio.name="engine";radio.value=String(engine.id);radio.addEventListener("change",()=>legacySelection.engine=Number(engine.id));label.append(radio,document.createTextNode(engine.label+" · $"+Number(engine.price).toLocaleString()));engines.append(label);}
 setupLegacyTabs();
}
function renderLegacyKits(kits){
 const root=document.getElementById("legacy-kits");if(!root)return;root.replaceChildren();
 const labels={drift:"Drift",shoty:"Shoty",sport:"Sport"};
 for(const key of ["drift","shoty","sport"]){
  const item=kits[key]||{},card=document.createElement("article");card.className="legacy-kit-card"+(item.installed?" installed":"");
  const title=document.createElement("b");title.textContent=labels[key];
  const status=document.createElement("span");status.textContent=item.installed?(kits.active===key?"ACTIVE":"INSTALLED"):"NOT INSTALLED";
  const detail=document.createElement("small");detail.textContent=item.installed?(kits.active===key?"Currently enabled":"Ready to activate from the vehicle equipment panel"):"Can be purchased from a mechanic";
  card.append(title,status,detail);root.append(card);
 }
}
function setupLegacyTabs(){
 const tabs=[...document.querySelectorAll("[data-tune-tab]")],panels=[...document.querySelectorAll("[data-tune-section]")];
 const activate=name=>{tabs.forEach(t=>t.classList.toggle("active",t.dataset.tuneTab===name));panels.forEach(p=>p.classList.toggle("active",p.dataset.tuneSection===name));};
 tabs.forEach(tab=>tab.onclick=()=>activate(tab.dataset.tuneTab));activate("upgrades");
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
