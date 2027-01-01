(function(){
 "use strict";
 const $=id=>document.getElementById(id), itemsNode=$("items"), panel=$("panel");
 let state={mode:"shop",items:[],selected:"m4",editor:null};
 function emit(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
 function money(v){return Math.floor(Number(v)||0).toLocaleString("en-US");}
 function toast(message,type){const n=$("status");n.textContent=String(message||"");n.className="status"+(type?" "+type:"");}
 function selectItem(key,send){
  const item=state.items.find(x=>x.key===key);if(!item)return;state.selected=key;
  $("itemName").textContent=item.name;$("itemMark").textContent=item.short||item.name.slice(0,3).toUpperCase();
  $("itemDescription").textContent=state.mode==="shop"?"Preview this accessory before purchasing.":"Manage this accessory independently from the rest of your collection.";
  $("priceLabel").textContent=state.mode==="shop"?"PRICE":"OWNERSHIP";
  $("itemPrice").textContent=state.mode==="shop"?money(item.price):item.enabled?"ACTIVE":"INACTIVE";
  $("action").textContent=state.mode==="shop"?"PURCHASE":item.enabled?"TURN OFF":"TURN ON";
  $("action").disabled=state.mode==="shop"?item.owned:!item.owned;
  $("action").classList.toggle("toggle-on",state.mode==="bag"&&item.enabled);
  [...itemsNode.children].forEach(n=>n.classList.toggle("selected",n.dataset.key===key));
  if(send)emit("maket:uiSelect",key);
 }
 function renderBagOrShop(){
  panel.classList.remove("editor-mode");itemsNode.replaceChildren();
  $("panelTitle").textContent=state.mode==="shop"?"ACCESSORIES":"MY COLLECTION";
  $("listLabel").textContent=state.mode==="shop"?"AVAILABLE ITEMS":"OWNED ITEMS";
  $("detailLabel").textContent=state.mode==="shop"?"SELECTED ITEM":"ACCESSORY STATUS";
  $("itemCount").textContent=String(state.items.length);
  if(!state.items.length){const n=document.createElement("div");n.className="empty";n.textContent="Your collection is empty.";itemsNode.append(n);}
  state.items.forEach(item=>{
   const row=document.createElement("div");row.className="item"+(item.key===state.selected?" selected":"");row.dataset.key=item.key;
   const mark=document.createElement("span");mark.className="item-mark";mark.textContent=item.short||item.name.slice(0,3).toUpperCase();
   const copy=document.createElement("button");copy.type="button";copy.className="item-copy";
   const name=document.createElement("span");name.className="item-name";name.textContent=item.name;
   const sub=document.createElement("span");sub.className="item-sub";sub.textContent=state.mode==="shop"?(item.owned?"Already owned":"Accessory"):(item.enabled?"Equipped · Active":"Owned · Inactive");
   copy.append(name,sub);copy.addEventListener("click",()=>selectItem(item.key,true));
   const actions=document.createElement("div");actions.className="item-actions";
   if(state.mode==="bag"&&item.owned){
    const toggle=document.createElement("button");toggle.type="button";toggle.className="switch"+(item.enabled?" on":"");toggle.setAttribute("aria-label",item.enabled?"Disable "+item.name:"Enable "+item.name);
    const dot=document.createElement("i");toggle.append(dot);toggle.addEventListener("click",()=>emit("maket:uiToggle",item.key));actions.append(toggle);
    const status=document.createElement("span");status.className="item-state";status.textContent=item.enabled?"ON":"OFF";actions.append(status);
   }else{
    const price=document.createElement("span");price.className="item-price";price.textContent=item.owned?"OWNED":money(item.price)+" GOLD";actions.append(price);
   }
   row.append(mark,copy,actions);row.addEventListener("click",e=>{if(!e.target.closest(".switch"))selectItem(item.key,true)});itemsNode.append(row);
  });
  const selected=state.items.find(x=>x.key===state.selected)||state.items[0];
  if(selected)selectItem(selected.key,false);else{$("itemName").textContent="No items";$("itemMark").textContent="—";$("itemDescription").textContent="";$("itemPrice").textContent="—";$("action").disabled=true;}
  $("action").style.display=state.mode==="bag"?"none":"";
 }
 function ensureEditor(){
  let e=$("bagEditor");if(e)return e;
  e=document.createElement("section");e.id="bagEditor";e.className="bag-editor";
  e.innerHTML='<div class="editor-top"><div><span class="eyebrow">LIVE ATTACHMENT WORKSPACE</span><h2>Position Editor</h2></div><button id="editorClose" class="close" type="button">×</button></div><div class="editor-layout"><aside class="editor-items" id="editorItems"></aside><section class="editor-controls"><div class="editor-summary"><strong id="editorItemName">—</strong><span id="editorPartLabel">PART 1 / 1</span></div><div class="part-nav"><button id="partPrev">← Previous Part</button><button id="partNext">Next Part →</button></div><div class="axis-grid" id="axisGrid"></div><div class="editor-hint">Changes preview live on your character. Position values are relative to the selected bone.</div><div class="editor-footer"><button id="editorSave" class="save-btn">Save All Positions</button><span>Stored in MaketShop/positions_v2.json</span></div></section></div>';
  panel.append(e);
  $("editorClose").addEventListener("click",()=>emit("maket:posbag:uiClose"));
  $("partPrev").addEventListener("click",()=>emit("maket:posbag:uiPart",-1));
  $("partNext").addEventListener("click",()=>emit("maket:posbag:uiPart",1));
  $("editorSave").addEventListener("click",()=>emit("maket:posbag:uiSave"));
  return e;
 }
 function renderEditor(){
  panel.classList.add("editor-mode");$("panelTitle").textContent="MAKET POSITION EDITOR";
  $("listLabel").textContent="";$("itemCount").textContent="";$("detailLabel").textContent="";
  $("action").style.display="none";const ed=state.editor||{items:[],selected:"m4",part:1};
  const list=$("editorItems");list.replaceChildren();
  (ed.order||[]).forEach(key=>{const d=(ed.items||{})[key];if(!d)return;const b=document.createElement("button");b.className="editor-item"+(key===ed.selected?" active":"");b.textContent=d.name||key;b.addEventListener("click",()=>emit("maket:posbag:uiSelect",key));list.append(b)});
  const data=(ed.items||{})[ed.selected],part=data&&data.parts&&data.parts[(ed.part||1)-1];
  $("editorItemName").textContent=data?data.name||ed.selected:"No accessory";
  $("editorPartLabel").textContent="PART "+(ed.part||1)+" / "+(data&&data.parts?data.parts.length:1);
  $("partPrev").disabled=(ed.part||1)<=1;$("partNext").disabled=!data||!data.parts||(ed.part||1)>=data.parts.length;
  const grid=$("axisGrid");grid.replaceChildren();
  if(!part)return;
  const fields=[
   ["bone","Bone ID",part.bone,1,1,20],["scale","Scale",part.scale,.01,.1,3],
   ["posX","Position X",part.pos[0],.01,-2,2],["posY","Position Y",part.pos[1],.01,-2,2],["posZ","Position Z",part.pos[2],.01,-2,2],
   ["rotX","Rotation X",part.rot[0],1,-360,360],["rotY","Rotation Y",part.rot[1],1,-360,360],["rotZ","Rotation Z",part.rot[2],1,-360,360]
  ];
  fields.forEach(([field,label,value,step,min,max])=>{const card=document.createElement("div");card.className="axis-card";
   const cap=document.createElement("span");cap.textContent=label;
   const input=document.createElement("input");input.className="axis-value";input.type="number";input.step=String(step);input.min=String(min);input.max=String(max);input.value=String(value);
   input.addEventListener("change",()=>{const n=Number(input.value);if(Number.isFinite(n)){emit("maket:posbag:uiSet",field,n)}});
   const controls=document.createElement("div");controls.className="axis-buttons";
   [-step,step].forEach(delta=>{const b=document.createElement("button");b.textContent=delta<0?"−":"+";b.addEventListener("click",()=>emit("maket:posbag:uiAdjust",field,delta));controls.append(b)});
   card.append(cap,input,controls);grid.append(card);
  });
 }
 window.setMaketData=function(data){if(!data||typeof data!=="object")return;state.mode=data.mode==="editor"?"editor":data.mode==="bag"?"bag":"shop";state.items=Array.isArray(data.items)?data.items:[];state.selected=data.selected||state.selected;state.editor=data.editor||null;if(state.mode==="editor"){ensureEditor();renderEditor()}else renderBagOrShop();};
 window.openMaketShop=function(){document.body.classList.add("open");panel.setAttribute("aria-hidden","false")};
 window.closeMaketShop=function(){document.body.classList.remove("open");panel.setAttribute("aria-hidden","true")};
 $("close").addEventListener("click",()=>emit("maket:uiClose"));
 $("action").addEventListener("click",()=>{const item=state.items.find(x=>x.key===state.selected);if(!item)return;if(state.mode==="shop"&&!item.owned)emit("maket:uiBuy",item.key);else if(state.mode==="bag"&&item.owned)emit("maket:uiToggle",item.key)});
 document.addEventListener("keydown",e=>{if(e.key==="Escape"&&state.mode==="editor"){e.preventDefault();emit("maket:posbag:uiClose")}});
 document.addEventListener("DOMContentLoaded",()=>emit("maket:uiReady"));if(document.readyState!=="loading")emit("maket:uiReady");
 window.maketToast=toast;
})();