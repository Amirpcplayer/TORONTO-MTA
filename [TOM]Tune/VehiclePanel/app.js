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
function updateLegacyCost(){
 let total=0;
 for(const group of (state.options?.left||[])){
  for(const id of legacySelection.left){
   const item=(group.items||[]).find(entry=>Number(entry.id)===Number(id));
   if(item)total+=(Number(item.price)||0)+(Number(item.fee)||0);
  }
 }
 for(const selected of legacySelection.right){
  const combo=(state.options?.combos||[]).find(entry=>entry.key===selected.key);
  if(combo){
   const option=(combo.options||[]).find(entry=>String(entry.value)===String(selected.value));
   if(option)total+=(Number(option.price)||0)+(Number(option.fee)||0);
  }else{
   const edit=(state.options?.edits||[]).find(entry=>entry.key===selected.key);
   if(edit)total+=(Number(edit.price)||0)+(Number(edit.fee)||0);
  }
 }
 const engine=(state.options?.engines||[]).find(entry=>Number(entry.id)===Number(legacySelection.engine));
 if(engine)total+=(Number(engine.price)||0)+(Number(engine.fee)||0);
 const node=document.getElementById("legacy-cost-value");
 if(node)node.textContent="$"+total.toLocaleString();
}
let legacyPreviewTimer=0;
function scheduleLegacyPreview(){
 updateLegacyCost();
 if(legacyPreviewTimer)window.clearTimeout(legacyPreviewTimer);
 legacyPreviewTimer=window.setTimeout(()=>{
  legacyPreviewTimer=0;
  if(state?.mode!=="legacy")return;
  triggerMTAEvent("Tune:LegacyPreview",JSON.stringify({
   vehicleID:Number(state.id),left:legacySelection.left.slice(),
   right:legacySelection.right.map(x=>({key:x.key,value:x.value})),engine:Number(legacySelection.engine)||0
  }));
 },90);
}
function setVehicleTunePanel(data){
 data=normalizeTunePayload(data,"setVehicleTunePanel");if(!data)return;state=data;
 document.getElementById("panel").classList.remove("quick-kit-hidden");
 const quickPanel=document.getElementById("quick-kit-panel");if(quickPanel)quickPanel.remove();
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
 const priceLabel=opt=>(opt.price||opt.fee)?" · $"+Number(opt.price||0).toLocaleString()+(opt.fee?" + $"+Number(opt.fee).toLocaleString()+" labor":""):"";
  const labelFor=value=>{const found=options.find(o=>String(o.value)===String(value));return found?found.label+priceLabel(found):(placeholder||"Keep current");};
 const setValue=value=>{current=String(value);valueNode.textContent=labelFor(current);root.classList.remove("is-open");menu.hidden=true;root.dispatchEvent(new Event("change"));};
 const first=document.createElement("button");first.type="button";first.className="tune-select-option is-placeholder";first.textContent=placeholder||"Keep current";first.addEventListener("click",()=>setValue(""));menu.append(first);
 for(const opt of options){const item=document.createElement("button");item.type="button";item.className="tune-select-option";item.textContent=opt.label+priceLabel(opt);item.addEventListener("click",()=>setValue(opt.value));menu.append(item);}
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
 const upgradeGroups=data.options?.left||[];
 if(!upgradeGroups.length){
  const empty=document.createElement("div");empty.className="empty-state";
  empty.textContent="No compatible visual upgrades are available for this vehicle model.";
  upgrades.append(empty);
 }
 for(const group of upgradeGroups){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");
  const installed=(group.current||[]).map(id=>"#"+id).join(", ");label.textContent=group.slot+(installed?" · "+installed:"");
  const availableItems=(group.items||[]).filter(i=>!i.installed);
  const select=makeSelect(availableItems.map(i=>({label:i.label,value:i.id,price:i.price,fee:i.fee})),"No compatible option");
  if(availableItems.length===0){select.querySelector(".tune-select-value").textContent=(group.items||[]).length?"All installed":"Not supported";select.querySelector(".tune-select-trigger").disabled=true;}
  select.addEventListener("change",()=>{legacySelection.left=legacySelection.left.filter(id=>!(group.items||[]).some(i=>Number(i.id)===Number(id)));if(select.value)legacySelection.left.push(Number(select.value));scheduleLegacyPreview();});
  row.append(label,select);upgrades.append(row);
 }
 const handling=document.getElementById("legacy-handling");handling.replaceChildren();
 const comboHeading=document.createElement("div");comboHeading.className="subsection-title";comboHeading.textContent="PRESETS";handling.append(comboHeading);
 for(const combo of (data.options?.combos||[])){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");const labelTitle=document.createElement("span");labelTitle.textContent=combo.label+" · "+String(combo.current??"—");const help=document.createElement("small");help.className="field-help";help.textContent=combo.description||"";label.append(labelTitle,help);
  const select=makeSelect(combo.options.map(o=>({label:o.label,value:o.value,price:o.price,fee:o.fee})),"Keep current");
  select.addEventListener("change",()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==combo.key);if(select.value!=="")legacySelection.right.push({key:combo.key,value:select.value});scheduleLegacyPreview();});
  row.append(label,select);handling.append(row);
 }
 const editHeading=document.createElement("div");editHeading.className="subsection-title";editHeading.textContent="FINE TUNING";handling.append(editHeading);
 for(const edit of (data.options?.edits||[])){
  const row=document.createElement("div");row.className="legacy-row";const label=document.createElement("label");const labelTitle=document.createElement("span");labelTitle.textContent=edit.label+" · "+String(edit.current??"—");const help=document.createElement("small");help.className="field-help";help.textContent=edit.description||"";label.append(labelTitle,help);
  const input=document.createElement("input");input.type="number";input.step="any";input.min=String(edit.min);input.max=String(edit.max);input.placeholder=edit.min+" – "+edit.max;
  const syncEdit=()=>{legacySelection.right=legacySelection.right.filter(x=>x.key!==edit.key);if(input.value!=="")legacySelection.right.push({key:edit.key,value:input.value});scheduleLegacyPreview();};input.addEventListener("input",syncEdit);input.addEventListener("change",syncEdit);
  row.append(label,input);handling.append(row);
 }
 const engines=document.getElementById("legacy-engines");engines.replaceChildren();
 const engineOptions=data.options?.engines||[];
 const currentEngine=Number(data.engineLevel)||0;
 const currentEngineName=engineOptions.find(e=>Number(e.id)===currentEngine)?.label||"Stock";
 const noEngine=document.createElement("label");noEngine.className="engine-option";
 const noRadio=document.createElement("input");noRadio.type="radio";noRadio.name="engine";noRadio.value="0";noRadio.checked=true;
 noRadio.addEventListener("change",()=>{legacySelection.engine=0;scheduleLegacyPreview();});
 noEngine.append(noRadio,document.createTextNode("Keep current · "+currentEngineName));engines.append(noEngine);
 if(currentEngine>0){
  const note=document.createElement("div");note.className="empty-state";
  note.textContent="An engine package is already installed. This vehicle's current tuning system supports one engine package per vehicle.";
  engines.append(note);
 }
 for(const engine of engineOptions){
  const label=document.createElement("label");label.className="engine-option";
  const radio=document.createElement("input");radio.type="radio";radio.name="engine";radio.value=String(engine.id);radio.disabled=currentEngine>0;
  radio.addEventListener("change",()=>{legacySelection.engine=Number(engine.id);scheduleLegacyPreview();});
  const suffix=currentEngine>0?" · UNAVAILABLE":(" · $"+Number(engine.price).toLocaleString()+(engine.fee?" + $"+Number(engine.fee).toLocaleString()+" labor":""));
  label.append(radio,document.createTextNode(engine.label+suffix));engines.append(label);
 }
 setupLegacyTabs();
  scheduleLegacyPreview();
}
function renderLegacyKits(kits){
  const root=document.getElementById("legacy-kits");if(!root)return;root.replaceChildren();
  const labels={drift:["Drift Kit","Improves controlled sliding"],shoty:["Shoty Kit","Boosts speed, acceleration and braking"],sport:["Sport Kit","Balanced speed and grip upgrade"]};
  for(const key of ["drift","shoty","sport"]){
   const item=kits[key]||{},card=document.createElement("article");card.className="legacy-kit-card"+(item.installed?" installed":"");
   const icon=document.createElement("div");icon.className="kit-icon";icon.textContent=key==="drift"?"DR":key==="shoty"?"SH":"SP";
   const title=document.createElement("b");title.textContent=labels[key][0];
   const status=document.createElement("span");status.textContent=item.installed?(kits.active===key?"ACTIVE":"INSTALLED"):"AVAILABLE";
   const detail=document.createElement("small");detail.textContent=item.installed?(kits.active===key?"Currently active on this vehicle":"Already installed"):labels[key][1];
   card.append(icon,title,status,detail);
   if(!item.installed){
    const price=document.createElement("input");price.type="number";price.min="1";price.max="10000000";price.step="1";price.placeholder="Offer price ($)";price.className="kit-price";
    const btn=document.createElement("button");btn.type="button";btn.className="kit-offer";btn.textContent="SEND OFFER";
    btn.addEventListener("click",()=>{
     const amount=Number(price.value);
     if(!Number.isInteger(amount)||amount<1||amount>10000000){price.setCustomValidity("Enter a price from $1 to $10,000,000");price.reportValidity();return;}
     price.setCustomValidity("");
     action("mechanicKitOffer",JSON.stringify({kit:key,price:amount}));
     btn.disabled=true;btn.textContent="OFFER SENT";window.setTimeout(()=>{if(btn.isConnected&&btn.disabled){btn.disabled=false;btn.textContent="SEND OFFER";}},30500);
    });
    card.append(price,btn);
   }else{
    const toggle=document.createElement("button");toggle.type="button";toggle.className="kit-offer";
    toggle.textContent=kits.active===key?"DEACTIVATE":"ACTIVATE";
    toggle.addEventListener("click",()=>{
     toggle.disabled=true;toggle.textContent="UPDATING…";
     action("mechanicKitToggle",key);
     window.setTimeout(()=>{if(toggle.isConnected&&toggle.disabled){toggle.disabled=false;toggle.textContent=kits.active===key?"DEACTIVATE":"ACTIVATE";}},1500);
    });
    card.append(toggle);
   }
   root.append(card);
  }
 }
function setupLegacyTabs(){
 const tabs=[...document.querySelectorAll("[data-tune-tab]")],panels=[...document.querySelectorAll("[data-tune-section]")];
 const activate=name=>{tabs.forEach(t=>t.classList.toggle("active",t.dataset.tuneTab===name));panels.forEach(p=>p.classList.toggle("active",p.dataset.tuneSection===name));};
 tabs.forEach(tab=>tab.onclick=()=>activate(tab.dataset.tuneTab));activate("upgrades");
}
function submitLegacy(resetPreview){
 if(resetPreview){
  legacySelection={left:[],right:[],engine:0};
  renderLegacy(state);
  scheduleLegacyPreview();
  return;
 }
 const payload=JSON.stringify(legacySelection);
 triggerMTAEvent("Tune:LegacyApply",payload);
}
let activeKitOffer=null;
function setKitOffer(offer){
 if(Array.isArray(offer)&&offer.length===1)offer=offer[0];
 if(!offer||typeof offer!=="object")return;
 activeKitOffer=offer;
 const names={drift:"Drift Kit",shoty:"Shoty Kit",sport:"Sport Kit"};
 document.getElementById("kit-offer-title").textContent=names[offer.kit]||"Performance Kit";
 document.getElementById("kit-offer-description").textContent="Review this offer before the kit is installed on your vehicle.";
 document.getElementById("kit-offer-price").textContent="$"+Number(offer.price||0).toLocaleString();
 document.getElementById("kit-offer-seller").textContent=offer.sellerName||"Mechanic";
 document.getElementById("kit-offer-overlay").classList.remove("hidden");
}
function decideKitOffer(accepted){
 if(!activeKitOffer)return;
 triggerMTAEvent("Tune:KitOfferDecision",accepted===true);
 activeKitOffer=null;
 document.getElementById("kit-offer-overlay").classList.add("hidden");
}
window.setKitOffer=setKitOffer;
window.decideKitOffer=decideKitOffer;
window.updateLegacyKitState=function(kits){
 if(Array.isArray(kits)&&kits.length===1)kits=kits[0];
 if(!kits||typeof kits!=="object")return;
 state.kits=kits;legacyKitState=kits;renderLegacyKits(kits);
};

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


// Draggable panel: drag from the header; keep the panel inside the viewport.
(function setupPanelDragging(){
 const panel=document.getElementById("panel");
 const handle=panel&&panel.querySelector("header");
 if(!panel||!handle||handle.dataset.dragReady==="1")return;
 handle.dataset.dragReady="1";
 let dragging=false,pointerId=null,offsetX=0,offsetY=0;
 const clamp=(value,min,max)=>Math.min(Math.max(value,min),Math.max(min,max));
 const keepInView=()=>{
  if(!panel)return;
  const rect=panel.getBoundingClientRect();
  const left=clamp(rect.left,8,window.innerWidth-rect.width-8);
  const top=clamp(rect.top,8,window.innerHeight-rect.height-8);
  panel.style.left=left+"px";
  panel.style.top=top+"px";
  panel.style.transform="none";
 };
 handle.addEventListener("pointerdown",event=>{
  if(event.button!==0||event.target.closest("button"))return;
  const rect=panel.getBoundingClientRect();
  dragging=true;pointerId=event.pointerId;
  offsetX=event.clientX-rect.left;offsetY=event.clientY-rect.top;
  panel.style.left=rect.left+"px";
  panel.style.top=rect.top+"px";
  panel.style.transform="none";
  handle.classList.add("is-dragging");
  try{handle.setPointerCapture(pointerId);}catch(_){}
  event.preventDefault();
 });
 handle.addEventListener("pointermove",event=>{
  if(!dragging||event.pointerId!==pointerId)return;
  const rect=panel.getBoundingClientRect();
  const left=clamp(event.clientX-offsetX,8,window.innerWidth-rect.width-8);
  const top=clamp(event.clientY-offsetY,8,window.innerHeight-rect.height-8);
  panel.style.left=left+"px";panel.style.top=top+"px";
 });
 const stop=event=>{
  if(!dragging||(event&&event.pointerId!==pointerId))return;
  dragging=false;pointerId=null;handle.classList.remove("is-dragging");
 };
 handle.addEventListener("pointerup",stop);
 handle.addEventListener("pointercancel",stop);
 window.addEventListener("resize",keepInView);
})();


// Compact vehicle kit selector opened by X + vehicle click.
window.setQuickKitPanel=function(data){
 const main=document.getElementById("panel");
 if(main)main.classList.add("quick-kit-hidden");
 let root=document.getElementById("quick-kit-panel");
 if(!root){
  root=document.createElement("section");root.id="quick-kit-panel";
  root.innerHTML='<header><div><small>TORONTO PERFORMANCE</small><h2>VEHICLE KITS</h2></div><button type="button" id="quick-kit-close" aria-label="Close">×</button></header><div id="quick-kit-list"></div><footer>SELECT A KIT TO ACTIVATE</footer>';
  document.body.appendChild(root);
  root.querySelector("#quick-kit-close").addEventListener("click",()=>closePanel());
 }
 const list=root.querySelector("#quick-kit-list");list.replaceChildren();
 const labels={drift:["DRIFT KIT","Progressive rear-wheel setup","D"],shoty:["SHOTY KIT","Quick response performance","S"],sport:["SPORT KIT","Balanced street performance","R"]};
 const kits=data&&data.kits||{},keys=["drift","shoty","sport"];
 let count=0;
 for(const key of keys){
  const item=kits[key]||{};if(item.installed!==true)continue;count++;
  const row=document.createElement("article");row.className="quick-kit-row";
  const mark=document.createElement("span");mark.className="quick-kit-mark";mark.textContent=labels[key][2];
  const info=document.createElement("div");info.className="quick-kit-info";
  const name=document.createElement("b");name.textContent=labels[key][0];
  const desc=document.createElement("small");desc.textContent=labels[key][1];
  info.append(name,desc);
  const active=kits.active===key;
  const button=document.createElement("button");button.type="button";button.textContent=active?"ACTIVE":"USE";button.disabled=active;
  button.addEventListener("click",()=>{button.disabled=true;button.textContent="...";triggerMTAEvent("Tune:QuickKitAction",key);});
  row.append(mark,info,button);list.append(row);
 }
 if(!count){const empty=document.createElement("div");empty.className="quick-kit-empty";empty.textContent="NO INSTALLED KITS ON THIS VEHICLE";list.append(empty);}
};
