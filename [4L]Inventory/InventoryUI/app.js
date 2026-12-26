(function(){
"use strict";
var items=new Array(21).fill(null),selected=0;
var names={1:"Bandage",2:"Cocaine",3:"Explosive Bullet",4:"Fish",5:"Freeze",6:"Jerrycan",7:"Invisibility",8:"Release Approval",9:"Jailbreak Mile",10:"Med Kit",11:"Fish",12:"Nitro",13:"Pizza",14:"Handcuffs",15:"Supply Box",16:"Repair Kit",17:"Item",18:"Water",19:"Marijuana",20:"Lighter",21:"Cigarettes",22:"SIM Card",23:"Supply Box",24:"Special Bullet",25:"Poison Bullet",26:"Fire Bullet",27:"Extra Jump",28:"Healer",29:"Fire Extinguisher",30:"Fish",31:"Fish",32:"Fish",33:"Fish",34:"Fish",35:"Fish",36:"Fish",37:"Supply Box",39:"DVD",40:"Gold",41:"Shamshir",42:"Einak",43:"Spray",44:"Khodkar",45:"Dampai",46:"Shishe Shir",47:"Pich",48:"Achar",49:"Ahan"};
var $=function(id){return document.getElementById(id)};
var grid=$("grid"),used=$("used"),preview=$("preview"),name=$("item-name"),sub=$("item-sub"),amount=$("item-amount"),itemId=$("item-id"),index=$("detail-index"),toastTimer=null;
function imagePath(id){return "http://mta/local/Items/"+id+(id===39||id===42?".PNG":".png")}
function notify(text){var t=$("toast");t.textContent=text;t.classList.add("show");clearTimeout(toastTimer);toastTimer=setTimeout(function(){t.classList.remove("show")},1800)}
function emit(event){if(window.mta&&typeof window.mta.triggerEvent==="function"){var args=[].slice.call(arguments,1);window.mta.triggerEvent.apply(window.mta,[event].concat(args))}}
function render(){
 grid.innerHTML="";var count=0;
 for(var i=0;i<21;i++){
  var it=items[i],slot=document.createElement("button");slot.type="button";slot.className="slot"+(it&&it.id>0&&it.amount>0?"":" empty")+(selected===i+1?" selected":"");slot.setAttribute("aria-label","Slot "+(i+1));
  var tag=document.createElement("span");tag.className="slot-id";tag.textContent=String(i+1).padStart(2,"0");slot.appendChild(tag);
  if(it&&it.id>0&&it.amount>0){count++;var img=document.createElement("img");img.src=imagePath(it.id);img.alt="";img.setAttribute("data-item-id",it.id);img.onerror=function(){this.style.display="none";var fallback=document.createElement("span");fallback.className="slot-fallback";fallback.textContent="#"+this.getAttribute("data-item-id");slot.appendChild(fallback)};slot.appendChild(img);var qty=document.createElement("span");qty.className="slot-amount";qty.textContent=it.amount;slot.appendChild(qty)}
  slot.addEventListener("click",(function(n){return function(){if(items[n-1]&&items[n-1].id>0&&items[n-1].amount>0){selected=n;render()}else{selected=0;render()}}})(i+1));
  grid.appendChild(slot);
 }
 used.textContent=count;
 updateDetails();
}
function updateDetails(){
 var it=selected?items[selected-1]:null,valid=!!(it&&it.id>0&&it.amount>0);
 $("detail-index").textContent=selected?String(selected).padStart(2,"0")+" / 21":"— / 21";
 preview.innerHTML='<div class="preview-ring"></div>';
 if(valid){var img=document.createElement("img");img.src=imagePath(it.id);img.alt="";img.onerror=function(){this.style.display="none";var fallback=document.createElement("div");fallback.className="preview-placeholder";fallback.textContent="#"+it.id;preview.appendChild(fallback)};preview.appendChild(img)}
 else{var p=document.createElement("div");p.className="preview-placeholder";p.textContent="＋";preview.appendChild(p)}
 name.textContent=valid?(names[it.id]||("Item #"+it.id)):"Select an item";
 sub.textContent=valid?"Ready to manage · Personal inventory":"Choose any occupied slot to see its details.";
 amount.textContent=valid?it.amount:"—";itemId.textContent=valid?("#"+it.id):"—";
 ["use","drop","delete"].forEach(function(id){$(id).disabled=!valid});
}
function setItems(data){try{if(typeof data==="string")data=JSON.parse(data);if(!data)return;var rows=Array.isArray(data)?data:Object.keys(data).sort(function(a,b){return Number(a)-Number(b)}).map(function(k){return data[k]});items=new Array(21).fill(null);rows.forEach(function(v,i){if(!v)return;var n=Number(v.slot||v.Slot||i+1);var id=Number(v.id!==undefined?v.id:(v.Item!==undefined?v.Item:v.item))||0;var qty=Number(v.amount!==undefined?v.amount:(v.Amount!==undefined?v.Amount:v.count))||0;if(n>=1&&n<=21)items[n-1]={id:id,amount:qty}});if(selected&&(!items[selected-1]||items[selected-1].id<=0||items[selected-1].amount<=0))selected=0;render();}catch(e){if(window.mta&&mta.triggerEvent)mta.triggerEvent("InventoryUI:debug","setItems error: "+String(e));}}
function setVisible(v){document.body.classList.toggle("open",!!v);if(!v){selected=0;render()}}
function act(action){if(!selected)return;var it=items[selected-1];if(!it||!it.id||!it.amount)return;emit("InventoryUI:action",action,selected);notify(action==="use"?"Action sent to server":action==="drop"?"Dropping item…":"Deleting item…")}
$("close").addEventListener("click",function(){emit("InventoryUI:close")});
$("use").addEventListener("click",function(){act("use")});
$("drop").addEventListener("click",function(){act("drop")});
$("delete").addEventListener("click",function(){act("delete")});
window.InventoryUI={setItems:setItems,setVisible:setVisible};
document.addEventListener("keydown",function(e){if(e.key==="Escape"){e.preventDefault();emit("InventoryUI:close")}});
render();
})();