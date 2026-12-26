const h = React.createElement;

// Faghat item haye tarif-shode dar ItemsTable resource [4L]Inventory.
// Tedad ha sample hastand; in preview be inventory vagheii vasl nist.
const inventory = [
  {id:1,name:"Bandage",emoji:"🩹",qty:4,type:"Medical",rarity:"Common",desc:"Baraye ezafe kardan HP estefade mishavad."},
  {id:2,name:"Cocaine",emoji:"💊",qty:2,type:"Medical",rarity:"Rare",desc:"Item masrafi ba effect movaghat roye player."},
  {id:3,name:"Explosive Bullet",emoji:"💥",qty:12,type:"Weapons",rarity:"Epic",desc:"Tir vizhe ba asar explosion."},
  {id:4,name:"Mahie Sefid",emoji:"🐟",qty:8,type:"Fishing",rarity:"Common",desc:"Yeki az mahi haye ghabele foroosh."},
  {id:5,name:"Freezer Bullet",emoji:"❄️",qty:10,type:"Weapons",rarity:"Rare",desc:"Tir vizhe baraye freeze kardan target."},
  {id:6,name:"Jerrycan",emoji:"⛽",qty:2,type:"Vehicle",rarity:"Common",desc:"Baraye ezafe kardan fuel mashin."},
  {id:7,name:"Invisible",emoji:"👻",qty:1,type:"Tools",rarity:"Epic",desc:"Player ra baraye moddat mahdud نامرئی mikonad."},
  {id:8,name:"Approval",emoji:"📄",qty:1,type:"Tools",rarity:"Rare",desc:"Baraye azadi az department jail."},
  {id:9,name:"Mile",emoji:"🗝️",qty:1,type:"Tools",rarity:"Rare",desc:"Item marboot be jailbreak."},
  {id:10,name:"Med Kit",emoji:"🧰",qty:1,type:"Medical",rarity:"Epic",desc:"Baraye heal kardan ya revive khod player."},
  {id:11,name:"Jewels",emoji:"💎",qty:6,type:"Valuables",rarity:"Legendary",desc:"Javaher ghabele foroosh."},
  {id:12,name:"Vehicle Nitro",emoji:"🏎️",qty:2,type:"Vehicle",rarity:"Rare",desc:"Nitro movaghat baraye mashin."},
  {id:13,name:"Pizza",emoji:"🍕",qty:3,type:"Food",rarity:"Common",desc:"Ba estefade az in item HP ezafe mishavad."},
  {id:14,name:"Cuff",emoji:"⛓️",qty:1,type:"Tools",rarity:"Rare",desc:"Baraye dastband zadan be player digar."},
  {id:15,name:"Random Box",emoji:"🎁",qty:1,type:"Boxes",rarity:"Epic",desc:"Box ba reward tasadofi."},
  {id:16,name:"Repair Kit",emoji:"🔧",qty:2,type:"Vehicle",rarity:"Rare",desc:"Baraye tamir kamel va dorost kardan vaziate mashin."},
  {id:17,name:"Suicide",emoji:"☠️",qty:1,type:"Other",rarity:"Epic",desc:"Item tarif-shode dar inventory server."},
  {id:18,name:"Water",emoji:"💧",qty:5,type:"Food",rarity:"Common",desc:"Ba estefade az ab HP ezafe mishavad."},
  {id:19,name:"Marijuana",emoji:"🌿",qty:2,type:"Medical",rarity:"Rare",desc:"Item masrafi ba effect movaghat."},
  {id:20,name:"Lighter",emoji:"🔥",qty:1,type:"Tools",rarity:"Common",desc:"Baraye roshan kardan cigarette."},
  {id:21,name:"Cigarettes",emoji:"🚬",qty:4,type:"Other",rarity:"Common",desc:"Ba Lighter estefade mishavad."},
  {id:22,name:"SimCard",emoji:"📱",qty:1,type:"Tools",rarity:"Rare",desc:"Baraye taghir shomare telefon."},
  {id:23,name:"Special Box",emoji:"🎁",qty:1,type:"Boxes",rarity:"Legendary",desc:"Box vizhe ba reward."},
  {id:24,name:"Special Bullet",emoji:"🔫",qty:30,type:"Weapons",rarity:"Epic",desc:"Tir vizhe baraye ezafe kardan ammo."},
  {id:25,name:"Poison Bullet",emoji:"☣️",qty:10,type:"Weapons",rarity:"Epic",desc:"Tir zehr alood ba effect poison."},
  {id:26,name:"Fire Bullet",emoji:"🔥",qty:10,type:"Weapons",rarity:"Epic",desc:"Tir atash za."},
  {id:27,name:"Extra Jump",emoji:"🦘",qty:1,type:"Tools",rarity:"Rare",desc:"Ghabeliat jump bishtar baraye moddat mahdud."},
  {id:28,name:"Healer",emoji:"❤️",qty:1,type:"Medical",rarity:"Epic",desc:"Baraye heal kardan sar neshingan mashin."},
  {id:29,name:"Fire Extinguisher",emoji:"🧯",qty:1,type:"Tools",rarity:"Rare",desc:"Baraye khamoosh kardan atash player ya mashin."},
  {id:30,name:"Khaviar",emoji:"🐟",qty:3,type:"Fishing",rarity:"Rare",desc:"Mahie ghabele foroosh."},
  {id:31,name:"Mahie Ghermez",emoji:"🐠",qty:4,type:"Fishing",rarity:"Common",desc:"Mahie ghabele foroosh."},
  {id:32,name:"Mahie Kapoor",emoji:"🐟",qty:2,type:"Fishing",rarity:"Common",desc:"Mahie ghabele foroosh."},
  {id:33,name:"Ghezel Ala",emoji:"🐠",qty:2,type:"Fishing",rarity:"Rare",desc:"Mahie ghabele foroosh."},
  {id:34,name:"Mahie Oscar",emoji:"🐡",qty:1,type:"Fishing",rarity:"Rare",desc:"Mahie ghabele foroosh."},
  {id:35,name:"Meygoo",emoji:"🦐",qty:5,type:"Fishing",rarity:"Common",desc:"Meygoo ghabele foroosh."},
  {id:36,name:"Setare Daryaei",emoji:"⭐",qty:1,type:"Fishing",rarity:"Epic",desc:"Item daryaei ghabele foroosh."},
  {id:37,name:"Norooz Box",emoji:"🎊",qty:1,type:"Boxes",rarity:"Legendary",desc:"Box Noroozi ba reward."},
  {id:38,name:"Dildo",emoji:"🧸",qty:1,type:"Other",rarity:"Common",desc:"Item mojood dar ItemsTable server."},
  {id:39,name:"DVD",emoji:"📀",qty:2,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:40,name:"Gold",emoji:"🥇",qty:1,type:"Valuables",rarity:"Legendary",desc:"Gold ghabele foroosh."},
  {id:41,name:"Shamshir",emoji:"⚔️",qty:1,type:"Other",rarity:"Rare",desc:"Item mojood dar ItemsTable server."},
  {id:42,name:"Einak",emoji:"🕶️",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:43,name:"Spray",emoji:"🎨",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:44,name:"Khodkar",emoji:"🖊️",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:45,name:"Dampai",emoji:"🪙",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:46,name:"ShisheShir",emoji:"🍼",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:47,name:"Pich",emoji:"🔩",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:48,name:"Achar",emoji:"🥒",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:49,name:"Ahan",emoji:"🧲",qty:1,type:"Valuables",rarity:"Common",desc:"Item ghabele foroosh."},
  {id:50,name:"DropD 1000",emoji:"💵",qty:1,type:"Money",rarity:"Common",desc:"Cash drop item ba meghdar 1000."},
  {id:51,name:"DropD 2000",emoji:"💵",qty:1,type:"Money",rarity:"Common",desc:"Cash drop item ba meghdar 2000."},
  {id:52,name:"DropD 3000",emoji:"💵",qty:1,type:"Money",rarity:"Common",desc:"Cash drop item ba meghdar 3000."},
  {id:53,name:"DropM 15000",emoji:"💰",qty:1,type:"Money",rarity:"Rare",desc:"Cash drop item ba meghdar 15000."},
  {id:54,name:"DropM 20000",emoji:"💰",qty:1,type:"Money",rarity:"Rare",desc:"Cash drop item ba meghdar 20000."},
  {id:55,name:"DropM 25000",emoji:"💰",qty:1,type:"Money",rarity:"Rare",desc:"Cash drop item ba meghdar 25000."},
  {id:56,name:"Fire Works",emoji:"🎆",qty:1,type:"Other",rarity:"Common",desc:"Fireworks item."},
  {id:57,name:"Fire Works",emoji:"🎆",qty:1,type:"Other",rarity:"Common",desc:"Fireworks item."},
  {id:58,name:"Fire Works",emoji:"🎆",qty:1,type:"Other",rarity:"Common",desc:"Fireworks item."},
  {id:59,name:"Fire Works",emoji:"🎆",qty:1,type:"Other",rarity:"Common",desc:"Fireworks item."},
  {id:60,name:"FeshFeshe",emoji:"🎉",qty:1,type:"Other",rarity:"Common",desc:"Item mojood dar ItemsTable server."},
  {id:61,name:"Bomb",emoji:"💣",qty:1,type:"Weapons",rarity:"Epic",desc:"Bomb ghabele estefade dar game."},
  {id:62,name:"Gun Daem",emoji:"🔫",qty:1,type:"Weapons",rarity:"Rare",desc:"Gun item tarif-shode dar server."},
  {id:63,name:"Gun Daem",emoji:"🔫",qty:1,type:"Weapons",rarity:"Rare",desc:"Gun item tarif-shode dar server."},
  {id:64,name:"Gun Daem",emoji:"🔫",qty:1,type:"Weapons",rarity:"Rare",desc:"Gun item tarif-shode dar server."}
];

const categories = ["Hame Item Ha","Medical","Weapons","Vehicle","Tools","Food","Fishing","Valuables","Boxes","Money","Other"];
const categoryIcons = {"Hame Item Ha":"▦","Medical":"✚","Weapons":"⌁","Vehicle":"🏎","Tools":"⚒","Food":"🍕","Fishing":"🐟","Valuables":"◇","Boxes":"▣","Money":"$","Other":"▤"};

function App(){
 const [category,setCategory]=React.useState("Hame Item Ha");
 const [selected,setSelected]=React.useState(inventory[0]);
 const [query,setQuery]=React.useState("");
 const shown=inventory.filter(x=>(category==="Hame Item Ha"||x.type===category)&&x.name.toLowerCase().includes(query.toLowerCase()));
 const close=()=>{if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent("invnt:close");};
 return h("div",{className:"backdrop"},h("div",{className:"shell"},
  h("header",{className:"topbar"},
   h("div",{className:"brand"},h("div",{className:"brandmark"},"✦"),h("div",null,h("h1",null,"INVENTORY"),h("small",null,"4L ROLEPLAY  /  ITEM HAYE SERVER"))),
   h("div",{className:"topright"},h("div",{className:"weight"},"SLOT HAYE INVENTORY",h("b",null,"21 SLOT")),h("button",{className:"close",onClick:close},"×"))),
  h("main",{className:"main"},
   h("aside",{className:"sidebar"},h("div",{className:"section-label"},"DASte BANDI ITEM HA"),...categories.map(c=>h("button",{key:c,className:"navbtn "+(category===c?"active":""),onClick:()=>setCategory(c)},h("span",null,categoryIcons[c]),c)),h("div",{className:"sidecard"},h("small",null,"ITEM HAYE CUSTOM SERVER"),h("strong",null,String(inventory.length)),h("p",null,"Faghat item haye tarif-shode dar Inventory."))),
   h("section",{className:"content"},h("div",{className:"heading"},h("div",null,h("h2",null,category),h("p",null,"Item haye custom-e server ro barrasi kon.")),h("input",{className:"search",placeholder:"⌕  Search item...",value:query,onChange:e=>setQuery(e.target.value)})),h("div",{className:"grid"},...shown.map(item=>h("button",{key:item.id,className:"item "+(selected.id===item.id?"selected":""),onClick:()=>setSelected(item)},h("span",{className:"qty"},"×"+item.qty),h("span",{className:"rarity"}),h("span",{className:"emoji"},item.emoji),h("span",{className:"name"},item.name),h("span",{className:"itemid"},"ID: "+item.id))),shown.length===0?h("div",{className:"empty"},"Itemi peyda nashod.")):null),
   h("aside",{className:"detail"},h("div",{className:"detailtop"},h("span",null,"JOZIAT ITEM"),h("span",null,"#"+String(selected.id).padStart(3,"0"))),h("div",{className:"preview"},h("span",null,selected.emoji)),h("h3",null,selected.name),h("span",{className:"tag"},selected.rarity.toUpperCase()),h("p",{className:"description"},selected.desc),h("div",{className:"stats"},h("span",null,"TEDAD"),h("b",null,String(selected.qty))),h("div",{className:"stats"},h("span",null,"DASte BANDI"),h("b",null,selected.type)),h("div",{className:"stats"},h("span",null,"ITEM ID"),h("b",null,String(selected.id))),h("div",{className:"actions"},h("button",{className:"action primary",disabled:true},"USE ITEM"),h("button",{className:"action",disabled:true},"DROP")))),
  h("footer",{className:"footer"},h("span",null,"4L ROLEPLAY  •  ITEM PREVIEW"),h("span",null,"BARAYE BASTAN  ",h("b",{className:"key"},"ESC")))));
}
ReactDOM.createRoot(document.getElementById("root")).render(h(App));
