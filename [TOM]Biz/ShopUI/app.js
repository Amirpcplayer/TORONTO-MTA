const catalog=document.getElementById("catalog");
const toast=document.createElement("div");toast.id="toast";document.getElementById("shop").appendChild(toast);
const products=[
 {id:65,name:"SIM Card · IR-MCI",price:"200,000",currency:"CASH",image:"1.png",description:"Sim Card Hamrah Aval Ba Code 993"},
 {id:66,name:"SIM Card · MTN Irancell",price:"200,000",currency:"CASH",image:"2.png",description:"Sim Card Hamrah Aval Ba Code 933"},
 {id:20,name:"Fandak",price:"50,000",currency:"CASH",image:"4.png",description:"Fandak Baraye Roshan Kardan Cigar"},
 {id:21,name:"Cigar",price:"100,000",currency:"CASH",image:"5.png",description:"Pakat Cigar Baraye Chos Dod Kardan"},
 {id:18,name:"Ab Madani",price:"25,000",currency:"CASH",image:"6.png",description:"Ba Khordan Ab Madani 30HP Be Shoma Ezafe Mishavad"},
 {id:67,name:"Cake",price:"15,000",currency:"CASH",image:"7.png",description:"Ba Khordan Cake 15HP Be Shoma Ezafe Mishavad"},
 {id:68,name:"Kerm",price:"100,000",currency:"CASH",image:"8.png",description:"Ghazaye Mahi Baraye Mahigiri"},
 {id:69,name:"Choob Mahigiri - Golden",price:"25,000",currency:"GOLD",image:"9.png",description:"Choob Mahigiri Ba 60% Shans Bishtar"},
 {id:70,name:"Choob Mahigiri - Ahani",price:"1,000,000",currency:"CASH",image:"10.png",description:"Choob Mahigiri Ba 20% Shans Bishtar"},
 {id:71,name:"Token",price:"300,000",currency:"CASH",image:"12.png",description:"Token Kazino Barate Sherkat Dar Ghore Keshi"},
 {id:72,name:"Benzin · 10L",price:"100,000",currency:"CASH",image:"14.png",description:"Benzin 10 Litri Baraye Vasaile Naghlie"},
 {id:73,name:"Benzin · 30L",price:"300,000",currency:"CASH",image:"14.png",description:"Benzin 30 Litri Baraye Vasaile Naghlie"},
 {id:74,name:"Benzin · 60L",price:"600,000",currency:"CASH",image:"14.png",description:"Benzin 60 Litri Baraye Vasaile Naghlie"},
 {id:75,name:"Benzin · 90L",price:"900,000",currency:"CASH",image:"14.png",description:"Benzin 90 Litri Baraye Vasaile Naghlie"},
 {id:76,name:"Camera · 10 shots",price:"100,000",currency:"CASH",image:"Camera.png",description:"Dorbin Baraye Gereftan Aks"}
];
const pageSize=4;
let currentPage=0;
const pageCount=Math.ceil(products.length/pageSize);
const prevButton=document.getElementById("prevPage");
const nextButton=document.getElementById("nextPage");
const pageStatus=document.getElementById("pageStatus");
const shopShell=document.getElementById("shop");
let pageChanging=false;
window.openShop=()=>requestAnimationFrame(()=>shopShell.classList.add("open"));
window.closeShop=()=>shopShell.classList.remove("open");
function notifyMTA(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
function showToast(message){toast.textContent=message;toast.classList.add("show");setTimeout(()=>toast.classList.remove("show"),1700);}
function render(animate=true){
 catalog.replaceChildren();
 const start=currentPage*pageSize;
 products.slice(start,start+pageSize).forEach((p,index)=>{
  const row=document.createElement("article");row.className="product"+(animate?" product-enter":"");
  row.style.setProperty("--row-index",index);
  const art=document.createElement("div");art.className="product-art";
  const fallback=document.createElement("div");fallback.className="fallback";fallback.textContent=p.name.split(/[ ·-]/).filter(Boolean).slice(0,2).map(x=>x[0]).join("").toUpperCase();art.appendChild(fallback);
  const img=document.createElement("img");img.src="items/"+p.image;img.alt=p.name;img.onerror=()=>img.remove();img.onload=()=>fallback.remove();art.appendChild(img);
  const description=document.createElement("div");description.className="product-description";
  const name=document.createElement("h3");name.textContent=p.name;
  const tag=document.createElement("span");tag.className="product-tag";tag.textContent=p.description;
  description.append(name,tag);
  const price=document.createElement("div");price.className="price";price.textContent=p.price;const currency=document.createElement("small");currency.textContent=p.currency;price.appendChild(currency);
  const buy=document.createElement("button");buy.className="buy";buy.type="button";buy.textContent="BUY";buy.addEventListener("click",()=>{notifyMTA("shop:buy",p.id);showToast("Purchase request sent");});
  row.append(art,description,price,buy);catalog.appendChild(row);
 });
 prevButton.disabled=currentPage===0;
 nextButton.disabled=currentPage===pageCount-1;
 pageStatus.textContent="PAGE "+(currentPage+1)+" / "+pageCount;
}
function changePage(direction){
 const next=currentPage+direction;
 if(pageChanging||next<0||next>=pageCount)return;
 pageChanging=true;
 const rows=[...catalog.children];
 rows.forEach((row,index)=>{
  row.style.setProperty("--row-index",index);
  row.classList.add("product-exit");
 });
 const finish=()=>{
  currentPage=next;
  render(true);
  requestAnimationFrame(()=>requestAnimationFrame(()=>{
   pageChanging=false;
   catalog.classList.remove("page-busy");
  }));
 };
 catalog.classList.add("page-busy");
 window.setTimeout(finish,190);
}
prevButton.addEventListener("click",()=>changePage(-1));
nextButton.addEventListener("click",()=>changePage(1));
document.getElementById("close").addEventListener("click",()=>notifyMTA("shop:close"));
document.addEventListener("keydown",e=>{
 if(e.key==="Escape")notifyMTA("shop:close");
 if(e.key==="ArrowLeft")changePage(-1);
 if(e.key==="ArrowRight")changePage(1);
});
render(false);
notifyMTA("shop:ready");