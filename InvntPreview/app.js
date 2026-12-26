const h = React.createElement;
const inventory = [
  {id:1,name:"First Aid Kit",emoji:"🩹",qty:4,type:"Medical",rarity:"Common",desc:"A compact medical kit used to restore health in the field."},
  {id:2,name:"Energy Powder",emoji:"💊",qty:2,type:"Medical",rarity:"Rare",desc:"A powerful consumable with temporary effects."},
  {id:3,name:"Explosive Ammo",emoji:"💥",qty:120,type:"Weapons",rarity:"Epic",desc:"Special ammunition for high-impact situations."},
  {id:4,name:"Fishing Bait",emoji:"🪱",qty:18,type:"Materials",rarity:"Common",desc:"Bait used while fishing around the island."},
  {id:5,name:"Freeze Ammo",emoji:"❄️",qty:45,type:"Weapons",rarity:"Rare",desc:"Special rounds that can temporarily freeze a target."},
  {id:6,name:"Fuel Can",emoji:"⛽",qty:3,type:"Tools",rarity:"Common",desc:"Portable fuel for your vehicle."},
  {id:7,name:"Cloaking Device",emoji:"👻",qty:1,type:"Tools",rarity:"Epic",desc:"Temporarily hides your character from view."},
  {id:8,name:"Release Papers",emoji:"📄",qty:1,type:"Other",rarity:"Rare",desc:"Official paperwork for a department jail release."},
  {id:9,name:"Escape Tool",emoji:"🗝️",qty:2,type:"Tools",rarity:"Rare",desc:"A tool that may help you escape confinement."},
  {id:10,name:"Medical Pack",emoji:"🧰",qty:1,type:"Medical",rarity:"Epic",desc:"A full medical pack for emergency recovery."},
  {id:11,name:"Jewels",emoji:"💎",qty:6,type:"Valuables",rarity:"Legendary",desc:"Precious jewels that can be sold for cash."},
  {id:12,name:"Nitro Kit",emoji:"🏎️",qty:2,type:"Tools",rarity:"Rare",desc:"A temporary boost upgrade for your vehicle."}
];
const categories=["All Items","Medical","Weapons","Tools","Materials","Valuables","Other"];
function App(){
 const [category,setCategory]=React.useState("All Items");
 const [selected,setSelected]=React.useState(inventory[10]);
 const [query,setQuery]=React.useState("");
 const shown=inventory.filter(x=>(category==="All Items"||x.type===category)&&x.name.toLowerCase().includes(query.toLowerCase()));
 const close=()=>{if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent("invnt:close");};
 return h("div",{className:"backdrop"},h("div",{className:"shell"},
  h("header",{className:"topbar"},
   h("div",{className:"brand"},h("div",{className:"brandmark"},"✦"),h("div",null,h("h1",null,"INVENTORY"),h("small",null,"PERSONAL STORAGE  /  LOS SANTOS"))),
   h("div",{className:"topright"},h("div",{className:"weight"},"CARRY WEIGHT",h("b",null,"24.5 / 50 KG")),h("button",{className:"close",onClick:close},"×"))),
  h("main",{className:"main"},
   h("aside",{className:"sidebar"},h("div",{className:"section-label"},"YOUR INVENTORY"),...categories.map(c=>h("button",{key:c,className:"navbtn "+(category===c?"active":""),onClick:()=>setCategory(c)},h("span",null,({"All Items":"▦","Medical":"✚","Weapons":"⌁","Tools":"⚒","Materials":"◈","Valuables":"◇","Other":"▤"})[c]),c)),h("div",{className:"sidecard"},h("small",null,"AVAILABLE SLOTS"),h("strong",null,"12 / 30"),h("p",null,"Your backpack has room for more."))),
   h("section",{className:"content"},h("div",{className:"heading"},h("div",null,h("h2",null,category),h("p",null,"Manage your equipment and personal items.")),h("input",{className:"search",placeholder:"⌕  Search items...",value:query,onChange:e=>setQuery(e.target.value)})),h("div",{className:"grid"},...shown.map(item=>h("button",{key:item.id,className:"item "+(selected.id===item.id?"selected":""),onClick:()=>setSelected(item)},h("span",{className:"qty"},"×"+item.qty),h("span",{className:"rarity"}),h("span",{className:"emoji"},item.emoji),h("span",{className:"name"},item.name))))),
   h("aside",{className:"detail"},h("div",{className:"detailtop"},h("span",null,"ITEM DETAILS"),h("span",null,"#"+String(selected.id).padStart(3,"0")),),h("div",{className:"preview"},h("span",null,selected.emoji)),h("h3",null,selected.name),h("span",{className:"tag"},selected.rarity.toUpperCase()),h("p",{className:"description"},selected.desc),h("div",{className:"stats"},h("span",null,"QUANTITY"),h("b",null,String(selected.qty))),h("div",{className:"stats"},h("span",null,"CATEGORY"),h("b",null,selected.type)),h("div",{className:"actions"},h("button",{className:"action primary"},"USE ITEM"),h("button",{className:"action"},"DROP")))),
  h("footer",{className:"footer"},h("span",null,"4L ROLEPLAY  •  INVENTORY SYSTEM"),h("span",null,"PRESS ",h("b",{className:"key"},"ESC")," TO CLOSE"))));
}
ReactDOM.createRoot(document.getElementById("root")).render(h(App));
