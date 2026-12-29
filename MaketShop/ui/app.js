(function(){
 "use strict";
 const $=id=>document.getElementById(id);
 const itemsNode=$("items"), panel=$("panel");
 let state={mode:"shop",items:[],selected:"m4"};
 let locked=false;
 function emit(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
 function money(value){return Math.floor(Number(value)||0).toLocaleString("en-US");}
 function toast(message,type){const node=$("status");node.textContent=String(message||"");node.className="status"+(type?" "+type:"");}
 function selectItem(key,send){
  const item=state.items.find(entry=>entry.key===key);if(!item)return;
  state.selected=key;
  $("itemName").textContent=item.name;
  $("itemMark").textContent=item.short||item.name.slice(0,3).toUpperCase();
  $("itemDescription").textContent=state.mode==="shop"?"Preview this accessory on your character before purchasing.":"Enable or disable this accessory on your character.";
  $("priceLabel").textContent=state.mode==="shop"?"PRICE":"OWNERSHIP";
  $("itemPrice").textContent=state.mode==="shop"?money(item.price):item.enabled?"ACTIVE":"INACTIVE";
  $("action").textContent=state.mode==="shop"?(item.owned?"OWNED":"PURCHASE"):(item.enabled?"TURN OFF":"TURN ON");
  $("action").disabled=state.mode==="shop"?item.owned:!item.owned;
  $("action").classList.toggle("toggle-on",state.mode==="bag"&&item.enabled);
  [...itemsNode.children].forEach(node=>node.classList.toggle("selected",node.dataset.key===key));
  if(send)emit("maket:uiSelect",key);
 }
 function render(){
  itemsNode.replaceChildren();
  $("panelTitle").textContent=state.mode==="shop"?"ACCESSORIES":"MY COLLECTION";
  $("listLabel").textContent=state.mode==="shop"?"AVAILABLE ITEMS":"OWNED ITEMS";
  $("detailLabel").textContent=state.mode==="shop"?"SELECTED ITEM":"ACCESSORY STATUS";
  const list=state.items;
  $("itemCount").textContent=String(list.length);
  if(!list.length){const empty=document.createElement("div");empty.className="empty";empty.textContent="No accessories yet.";itemsNode.appendChild(empty);}
  list.forEach(item=>{
   const button=document.createElement("button");button.type="button";button.className="item";button.dataset.key=item.key;
   const mark=document.createElement("span");mark.className="item-mark";mark.textContent=item.short||item.name.slice(0,3).toUpperCase();
   const copy=document.createElement("span");copy.className="copy";
   const name=document.createElement("span");name.className="item-name";name.textContent=item.name;
   const sub=document.createElement("span");sub.className="item-sub";sub.textContent=state.mode==="shop"?(item.owned?"Already owned":"Accessory"):(item.enabled?"Currently active":"Currently inactive");
   copy.append(name,sub);
   const meta=document.createElement("span");meta.className=item.enabled?"item-state":"item-price";meta.textContent=state.mode==="shop"?(item.owned?"OWNED":money(item.price)):(item.enabled?"ON":"OFF");
   if(state.mode==="shop"&&!item.owned){const small=document.createElement("small");small.textContent="GOLD";meta.appendChild(small);}
   button.append(mark,copy,meta);button.addEventListener("click",()=>selectItem(item.key,true));itemsNode.appendChild(button);
  });
  const selected=list.find(item=>item.key===state.selected)||list[0];
  if(selected)selectItem(selected.key,false);
  else{$("itemName").textContent="No items";$("itemMark").textContent="—";$("itemDescription").textContent="";$("itemPrice").textContent="—";$("action").disabled=true;}
 }
 window.setMaketData=function(data){
  if(!data||typeof data!=="object")return;
  state.mode=data.mode==="bag"?"bag":"shop";
  state.items=Array.isArray(data.items)?data.items:[];
  state.selected=data.selected||state.selected;
  render();
 };
 window.openMaketShop=function(){document.body.classList.add("open");panel.setAttribute("aria-hidden","false");};
 window.closeMaketShop=function(){document.body.classList.remove("open");panel.setAttribute("aria-hidden","true");};
 $("close").addEventListener("click",()=>emit("maket:uiClose"));
 $("action").addEventListener("click",()=>{
  if(locked)return;
  const item=state.items.find(entry=>entry.key===state.selected);if(!item)return;
  if(state.mode==="shop"){
   if(item.owned)return;
   emit("maket:uiBuy",item.key);
  }else if(item.owned){emit("maket:uiToggle",item.key);}
 });
 document.addEventListener("keydown",event=>{if(event.key==="Escape"){event.preventDefault();}});
 document.addEventListener("DOMContentLoaded",()=>emit("maket:uiReady"));
 if(document.readyState!=="loading")emit("maket:uiReady");
 window.maketToast=toast;
})();