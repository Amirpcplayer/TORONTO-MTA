const catalog=document.getElementById("catalog");
const toast=document.createElement("div");toast.id="toast";document.getElementById("shop").appendChild(toast);
const products=[
 {id:65,name:"SIM Card · IR-MCI",price:"200,000",currency:"CASH",image:"1.png",tag:"SIM"},
 {id:66,name:"SIM Card · MTN Irancell",price:"200,000",currency:"CASH",image:"2.png",tag:"SIM"},
 {id:20,name:"Fandak",price:"50,000",currency:"CASH",image:"4.png",tag:"ESSENTIAL"},
 {id:21,name:"Cigar",price:"100,000",currency:"CASH",image:"5.png",tag:"ESSENTIAL"},
 {id:18,name:"Ab Madani",price:"25,000",currency:"CASH",image:"6.png",tag:"HEALTH"},
 {id:67,name:"Cake",price:"15,000",currency:"CASH",image:"7.png",tag:"HEALTH"},
 {id:68,name:"Kerm",price:"100,000",currency:"CASH",image:"8.png",tag:"FISHING"},
 {id:69,name:"Choob Mahigiri - Golden",price:"25,000",currency:"GOLD",image:"9.png",tag:"FISHING"},
 {id:70,name:"Choob Mahigiri - Ahani",price:"1,000,000",currency:"CASH",image:"10.png",tag:"FISHING"},
 {id:71,name:"Token",price:"300,000",currency:"CASH",image:"12.png",tag:"HOURLY DRAW"},
 {id:72,name:"Benzin · 10L",price:"100,000",currency:"CASH",image:"14.png",tag:"FUEL"},
 {id:73,name:"Benzin · 30L",price:"300,000",currency:"CASH",image:"14.png",tag:"FUEL"},
 {id:74,name:"Benzin · 60L",price:"600,000",currency:"CASH",image:"14.png",tag:"FUEL"},
 {id:75,name:"Benzin · 90L",price:"900,000",currency:"CASH",image:"14.png",tag:"FUEL"},
 {id:76,name:"Camera · 10 shots",price:"100,000",currency:"CASH",image:"Camera.png",tag:"EQUIPMENT"}
];
window.openShop=()=>requestAnimationFrame(()=>document.getElementById("shop").classList.add("open"));
window.closeShop=()=>requestAnimationFrame(()=>document.getElementById("shop").classList.remove("open"));
function notifyMTA(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
function showToast(message){toast.textContent=message;toast.classList.add("show");setTimeout(()=>toast.classList.remove("show"),1700);}
function render(){
 catalog.replaceChildren();
 products.forEach((p,index)=>{
  const card=document.createElement("article");card.className="product";
  const head=document.createElement("div");head.className="product-head";
  const number=document.createElement("span");number.className="product-index";number.textContent=String(index+1).padStart(2,"0");
  const tag=document.createElement("span");tag.className="product-tag";tag.textContent=p.tag;head.append(number,tag);
  const art=document.createElement("div");art.className="product-art";
  const fallback=document.createElement("div");fallback.className="fallback";fallback.textContent=p.name.split(/[ ·-]/).filter(Boolean).slice(0,2).map(x=>x[0]).join("").toUpperCase();art.appendChild(fallback);
  const img=document.createElement("img");img.src="items/"+p.image;img.alt=p.name;img.onerror=()=>img.remove();img.onload=()=>fallback.remove();art.appendChild(img);
  const name=document.createElement("h3");name.textContent=p.name;
  const bottom=document.createElement("div");bottom.className="product-bottom";
  const price=document.createElement("div");price.className="price";price.textContent=p.price;const currency=document.createElement("small");currency.textContent=p.currency;price.appendChild(currency);
  const buy=document.createElement("button");buy.className="buy";buy.type="button";buy.textContent="BUY";buy.addEventListener("click",()=>{notifyMTA("shop:buy",p.id);showToast("Purchase request sent");});
  bottom.append(price,buy);card.append(head,art,name,bottom);catalog.appendChild(card);
 });
}
document.getElementById("close").addEventListener("click",()=>notifyMTA("shop:close"));
document.addEventListener("keydown",e=>{if(e.key==="Escape")notifyMTA("shop:close");});
render();
notifyMTA("shop:ready");