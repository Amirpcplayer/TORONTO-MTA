const slotsRoot=document.getElementById("slots");
const actions=document.getElementById("actions");
const primary=document.getElementById("primary");
const dropAction=document.getElementById("drop");
const deleteAction=document.getElementById("delete");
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
const shopImageByItem={
 18:"6.png",20:"4.png",21:"5.png",
 65:"1.png",66:"2.png",67:"7.png",68:"8.png",
 69:"9.png",70:"10.png",71:"12.png",
 72:"14.png",73:"14.png",74:"14.png",75:"14.png",
 76:"Camera.png"
};
function imagePath(id){
 const file=shopImageByItem[Number(id)];
 return file?"http://mta/[TOM]Biz/ShopUI/items/"+file:"";
}
function readItem(raw){
 if(Array.isArray(raw))return{id:Number(raw[0]??raw[1]??0)||0,amount:Number(raw[1]??raw[2]??0)||0};
 if(!raw||typeof raw!=="object")return{id:0,amount:0};
 return{id:Number(raw.Item??raw.item??raw.ItemID??raw.itemID??raw.id??raw[1]??0)||0,amount:Number(raw.Amount??raw.amount??raw.count??raw.quantity??raw[2]??0)||0};
}
function itemAt(slot){return readItem(inventory[slot-1]??inventory[slot]??{});}
function isSellable(id){return false;}
const itemNames={18:"Ab Madani",20:"Fandak",21:"Cigar",65:"SIM Card · IR-MCI",66:"SIM Card · MTN Irancell",67:"Cake",68:"Kerm",69:"Choob Mahigiri - Golden",70:"Choob Mahigiri - Ahani",71:"Token",72:"Benzin · 10L",73:"Benzin · 30L",74:"Benzin · 60L",75:"Benzin · 90L",76:"Camera"};
const usableItems=new Set([18,20,21,65,66,67,72,73,74,75,76]);
function hasItem(itemID){return inventory.some(raw=>{const item=readItem(raw);return item.id===itemID&&item.amount>0;});}
function canUseItem(itemID){if(itemID===20||itemID===21)return hasItem(20)&&hasItem(21);return usableItems.has(itemID);}
function setSelectedDetails(slot){
 const data=slot?itemAt(slot):{id:0,amount:0};
 const preview=document.getElementById("itemPreview");
 const name=document.getElementById("itemName");
 const idLabel=document.getElementById("itemId");
 const amountLabel=document.getElementById("itemAmount");
 const status=document.getElementById("statusText");
 if(data.id>0&&data.amount>0){
  if(preview){
   preview.replaceChildren();
   const previewImage=document.createElement("img");
   previewImage.src=imagePath(data.id);
   previewImage.alt=name?name.textContent:"Item";
   previewImage.onload=()=>notifyMTA("inventory:cefImageDebug","preview-loaded",String(data.id),String(previewImage.currentSrc||previewImage.src));
   previewImage.onerror=()=>{notifyMTA("inventory:cefImageDebug","preview-failed",String(data.id),String(previewImage.src));previewImage.remove();preview.textContent=String(data.id);};
   preview.appendChild(previewImage);
  }
  if(name)name.textContent=itemNames[data.id]||("Item "+data.id);
  if(idLabel)idLabel.textContent=String(data.id);
  if(amountLabel)amountLabel.textContent=String(data.amount);
  if(status)status.textContent="Item "+data.id+" selected.";
  primary.textContent=isSellable(data.id)?"SELL":"USE";
  primary.hidden=!canUseItem(data.id)&&!isSellable(data.id);
  dropAction.hidden=data.id===71;
  deleteAction.hidden=data.id===71;
  actions.classList.remove("hidden");
 }else{
  if(preview)preview.textContent="—";
  if(name)name.textContent="No item selected";
  if(idLabel)idLabel.textContent="—";
  if(amountLabel)amountLabel.textContent="—";
  if(status)status.textContent="Select an item to view its actions.";
  actions.classList.add("hidden");
  primary.hidden=false;
  dropAction.hidden=false;
  deleteAction.hidden=false;
 }
}
function selectSlot(slot){
 const data=itemAt(slot);if(!(data.id>0&&data.amount>0))return;
 if(selected&&slotElements[selected])slotElements[selected].classList.remove("selected");
 selected=slot;
 slotElements[slot].classList.add("selected");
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
const slotElements=[];
const slotState=[];
function createInventorySlots(){
 if(slotElements.length)return;
 const fragment=document.createDocumentFragment();
 for(let i=1;i<=160;i++){
  const cell=document.createElement("button");
  cell.type="button";cell.className="slot empty";cell.dataset.slot=String(i);
  slotElements[i]=cell;slotState[i]={id:-1,amount:-1};
  fragment.appendChild(cell);
 }
 slotsRoot.appendChild(fragment);
}
function updateInventorySlotView(i,item){
 const cell=slotElements[i],state=slotState[i];
 const id=item.id>0&&item.amount>0?item.id:0;
 const amount=id?item.amount:0;
 if(state.id===id&&state.amount===amount)return;
 const itemChanged=state.id!==id;
 state.id=id;state.amount=amount;
 cell.className="slot"+(id?"":" empty");
 if(!id){cell.replaceChildren();return;}
 if(itemChanged)cell.replaceChildren();
 let img=cell.querySelector("img.item-icon");
 if(!img){
  img=document.createElement("img");
  img.className="item-icon";
  img.alt=itemNames[id]||("Item "+id);
  img.onload=()=>notifyMTA("inventory:cefImageDebug","loaded",String(id),String(img.currentSrc||img.src));
  img.onerror=()=>{
   notifyMTA("inventory:cefImageDebug","failed",String(id),String(img.src));
   if(!img.isConnected)return;
   const failedId=Number(img.dataset.itemId)||0;
   img.remove();
   const fallback=document.createElement("span");
   fallback.className="item-fallback";
   fallback.textContent=String(failedId);
   cell.insertBefore(fallback,cell.firstChild);
  };
  cell.insertBefore(img,cell.firstChild);
 }
 const path=imagePath(id);
 img.dataset.itemId=String(id);
 if(path&&img.getAttribute("src")!==path)img.src=path;
 let fallback=cell.querySelector(".item-fallback");
 if(fallback)fallback.remove();
 let count=cell.querySelector(".amount");
 if(!count){count=document.createElement("span");count.className="amount";cell.appendChild(count);}
 const nextAmount=String(amount);
 if(count.textContent!==nextAmount)count.textContent=nextAmount;
}
createInventorySlots();
window.setInventory=function(data){
 let source=data;
 if(source&&!Array.isArray(source)&&typeof source==="object")source=source.inventory??source.slots??source.items??source;
 if(Array.isArray(source))inventory=source;
 else if(source&&typeof source==="object")inventory=Object.keys(source).filter(k=>/^\\d+$/.test(k)).sort((a,b)=>Number(a)-Number(b)).map(k=>source[k]);
 else inventory=[];
 selected=0;actions.classList.add("hidden");
 let occupied=0;
 for(let i=1;i<=160;i++){
  const raw=inventory[i-1]??inventory[i]??{};
  const item=readItem(raw);
  if(item.id>0&&item.amount>0)occupied++;
  updateInventorySlotView(i,item);
 }
 const occupiedCount=document.getElementById("occupiedCount");
 if(occupiedCount)occupiedCount.textContent=String(occupied);
 setSelectedDetails(0);
 notifyMTA("inventory:cefRendered",occupied);
};
slotsRoot.addEventListener("click",e=>{
 const cell=e.target.closest(".slot");
 if(!cell)return;
 if(suppressClick){suppressClick=false;return;}
 selectSlot(Number(cell.dataset.slot));
});
slotsRoot.addEventListener("mousedown",e=>{
 const cell=e.target.closest(".slot");
 if(!cell||e.button!==0||cell.classList.contains("empty"))return;
 draggedSlot=Number(cell.dataset.slot);dragStarted=false;
 dragStartX=e.clientX;dragStartY=e.clientY;e.preventDefault();
});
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
  if(to>=1&&to<=160&&from!==to){notifyMTA("inventory:move",from,to);if(selected&&slotElements[selected])slotElements[selected].classList.remove("selected");selected=0;actions.classList.add("hidden");setSelectedDetails(0);}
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
