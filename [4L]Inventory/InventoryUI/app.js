const slotsRoot=document.getElementById("slots");
const actions=document.getElementById("actions");
const primary=document.getElementById("primary");
const panel=document.getElementById("inventory");
let inventory=[];
let selected=0;
let draggedSlot=0;
let dragStarted=false;
let suppressClick=false;
let dragStartX=0,dragStartY=0,dragGhost=null,dragSourceElement=null,lastDragTarget=null;

function notifyMTA(eventName,...args){
 if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(eventName,...args);
}
function imagePath(id){return "http://mta/local/Items/"+id+(id===39||id===42?".PNG":".png");}
function readItem(raw){
 if(Array.isArray(raw))return{id:Number(raw[0]??raw[1]??0)||0,amount:Number(raw[1]??raw[2]??0)||0};
 if(!raw||typeof raw!=="object")return{id:0,amount:0};
 return{id:Number(raw.Item??raw.item??raw.ItemID??raw.itemID??raw.id??raw[1]??0)||0,amount:Number(raw.Amount??raw.amount??raw.count??raw.quantity??raw[2]??0)||0};
}
function itemAt(slot){return readItem(inventory[slot-1]??inventory[slot]??{});}
function isSellable(id){return id===11||id===4||(id>=30&&id<=36)||(id>=39&&id<=49);}
function setSelectedDetails(slot){
 const data=slot?itemAt(slot):{id:0,amount:0};
 const preview=document.getElementById("itemPreview");
 const name=document.getElementById("itemName");
 const idLabel=document.getElementById("itemId");
 const amountLabel=document.getElementById("itemAmount");
 const status=document.getElementById("statusText");
 if(data.id>0&&data.amount>0){
  if(preview){
   preview.innerHTML="";
   const img=document.createElement("img");img.src=imagePath(data.id);img.alt="Item "+data.id;
   img.onerror=()=>{img.remove();preview.textContent=String(data.id);};
   preview.appendChild(img);
  }
  if(name)name.textContent="Item "+data.id;
  if(idLabel)idLabel.textContent=String(data.id);
  if(amountLabel)amountLabel.textContent=String(data.amount);
  if(status)status.textContent="Item "+data.id+" selected.";
  primary.textContent=isSellable(data.id)?"SELL":"USE";
  actions.classList.remove("hidden");
 }else{
  if(preview)preview.textContent="—";
  if(name)name.textContent="No item selected";
  if(idLabel)idLabel.textContent="—";
  if(amountLabel)amountLabel.textContent="—";
  if(status)status.textContent="Select an item to view its actions.";
  actions.classList.add("hidden");
 }
}
function selectSlot(slot){
 const data=itemAt(slot);if(!(data.id>0&&data.amount>0))return;
 selected=slot;
 document.querySelectorAll(".slot").forEach(el=>el.classList.toggle("selected",Number(el.dataset.slot)===slot));
 setSelectedDetails(slot);
}
function removeDragGhost(){
 if(!dragGhost)return;
 const old=dragGhost;dragGhost=null;old.remove();
}
function moveDragGhost(x,y){if(dragGhost){dragGhost.style.left=x+"px";dragGhost.style.top=y+"px";}}
function createDragGhost(slot,x,y){
 const source=document.querySelector(".slot[data-slot='"+slot+"']");if(!source)return;
 removeDragGhost();dragGhost=document.createElement("div");dragGhost.className="drag-ghost";
 const icon=source.querySelector("img,.item-fallback");
 if(icon){const clone=icon.cloneNode(true);clone.classList.add("drag-ghost-icon");dragGhost.appendChild(clone);}
 const amount=source.querySelector(".amount");
 if(amount){const badge=document.createElement("span");badge.className="drag-ghost-amount";badge.textContent=amount.textContent;dragGhost.appendChild(badge);}
 document.body.appendChild(dragGhost);moveDragGhost(x,y);
 requestAnimationFrame(()=>{if(dragGhost)dragGhost.classList.add("drag-ghost-visible");});
}
window.inventoryOpenAnimation=()=>{panel.classList.remove("hidden","closing","opening");void panel.offsetWidth;panel.classList.add("opening");};
window.inventoryCloseAnimation=()=>{panel.classList.remove("opening");panel.classList.add("closing");};
window.setInventory=function(data){
 let source=data;
 if(source&&!Array.isArray(source)&&typeof source==="object")source=source.inventory??source.slots??source.items??source;
 if(Array.isArray(source))inventory=source;
 else if(source&&typeof source==="object")inventory=Object.keys(source).filter(k=>/^\d+$/.test(k)).sort((a,b)=>Number(a)-Number(b)).map(k=>source[k]);
 else inventory=[];
 selected=0;actions.classList.add("hidden");slotsRoot.innerHTML="";
 let occupied=0;
 for(let i=1;i<=160;i++){
  const raw=inventory[i-1]??inventory[i]??{};
  const dataItem=readItem(raw),filled=dataItem.id>0&&dataItem.amount>0;
  if(filled)occupied++;
  const cell=document.createElement("button");cell.type="button";cell.className="slot"+(filled?"":" empty");cell.dataset.slot=String(i);cell.style.setProperty("--slot-index",i);
  if(filled){
   const img=document.createElement("img");img.src=imagePath(dataItem.id);img.alt="Item "+dataItem.id;
   img.onerror=()=>{img.remove();const fallback=document.createElement("span");fallback.className="item-fallback";fallback.textContent=String(dataItem.id);cell.appendChild(fallback);};
   cell.appendChild(img);
   const count=document.createElement("span");count.className="amount";count.textContent=String(dataItem.amount);cell.appendChild(count);
   cell.addEventListener("click",()=>{if(suppressClick){suppressClick=false;return;}selectSlot(i);});
   cell.addEventListener("mousedown",e=>{
    if(e.button!==0)return;draggedSlot=i;dragStarted=false;dragStartX=e.clientX;dragStartY=e.clientY;e.preventDefault();
   });
  }
  slotsRoot.appendChild(cell);
 }
 const occupiedCount=document.getElementById("occupiedCount");
 if(occupiedCount)occupiedCount.textContent=String(occupied);
 setSelectedDetails(0);
 notifyMTA("inventory:cefDebug",JSON.stringify(data),occupied,JSON.stringify(inventory.slice(0,6)));
 notifyMTA("inventory:cefRendered",occupied);
};
document.addEventListener("mousemove",e=>{
 if(!draggedSlot)return;
 const dx=e.clientX-dragStartX,dy=e.clientY-dragStartY;
 if(!dragStarted&&Math.hypot(dx,dy)<5)return;
 if(!dragStarted){dragStarted=true;dragSourceElement=document.querySelector(".slot[data-slot='"+draggedSlot+"']");if(dragSourceElement)dragSourceElement.classList.add("dragging");createDragGhost(draggedSlot,e.clientX,e.clientY);}
 moveDragGhost(e.clientX,e.clientY);
 const hit=document.elementFromPoint(e.clientX,e.clientY),target=hit?.closest?.(".slot");
 const nextTarget=target&&Number(target.dataset.slot)!==draggedSlot?target:null;
 if(lastDragTarget!==nextTarget){if(lastDragTarget)lastDragTarget.classList.remove("drag-target");lastDragTarget=nextTarget;if(lastDragTarget)lastDragTarget.classList.add("drag-target");}
});
document.addEventListener("mouseup",e=>{
 if(!draggedSlot)return;
 const from=draggedSlot,wasDragging=dragStarted,hit=document.elementFromPoint(e.clientX,e.clientY),target=hit?.closest?.(".slot"),to=target?Number(target.dataset.slot):0;
 draggedSlot=0;dragStarted=false;
 if(dragSourceElement)dragSourceElement.classList.remove("dragging");
 if(lastDragTarget)lastDragTarget.classList.remove("drag-target");
 dragSourceElement=null;lastDragTarget=null;
 removeDragGhost();
 if(wasDragging){
  suppressClick=true;setTimeout(()=>{suppressClick=false;},80);
  if(to>=1&&to<=160&&from!==to){notifyMTA("inventory:move",from,to);selected=0;actions.classList.add("hidden");setSelectedDetails(0);document.querySelectorAll(".slot").forEach(el=>el.classList.remove("selected"));}
 }
});
function sendAction(action){
 if(!selected)return;
 notifyMTA("inventory:action",action,selected);
 actions.classList.add("hidden");
 document.getElementById("statusText").textContent="Action sent.";
}
document.getElementById("close").addEventListener("click",()=>notifyMTA("inventory:close"));
primary.addEventListener("click",()=>sendAction("primary"));
document.getElementById("drop").addEventListener("click",()=>sendAction("drop"));
document.getElementById("delete").addEventListener("click",()=>sendAction("delete"));
document.addEventListener("keydown",e=>{if(e.key==="Escape")notifyMTA("inventory:close");});
notifyMTA("inventory:cefReady");
