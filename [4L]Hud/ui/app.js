const $=id=>document.getElementById(id);
const root=$("hud");
const weaponNames={0:"Unarmed",1:"Brass Knuckles",2:"Golf Club",3:"Nightstick",4:"Knife",5:"Baseball Bat",6:"Shovel",7:"Pool Cue",8:"Katana",9:"Chainsaw",22:"Pistol",23:"Silenced Pistol",24:"Desert Eagle",25:"Shotgun",26:"Sawed-off Shotgun",27:"Combat Shotgun",28:"Uzi",29:"MP5",30:"AK-47",31:"M4",32:"Tec-9",33:"Rifle",34:"Sniper Rifle",35:"Rocket Launcher",36:"Heat-Seeking RPG",37:"Flamethrower",38:"Minigun",39:"Satchel Charge",40:"Detonator",41:"Spray Can",42:"Fire Extinguisher",43:"Camera",44:"Night Vision",45:"Thermal Goggles",46:"Parachute"};
let lastData=null;
function setText(id,value){const node=$(id);if(node)node.textContent=String(value??"");}
function setBar(id,value){const node=$(id);if(node)node.style.width=Math.max(0,Math.min(100,Number(value)||0))+"%";}
window.setHudData=data=>{
 if(!data||typeof data!=="object")return;
 lastData=data;
 root.classList.toggle("hud-hidden",!data.logged||!!data.disabled);
 setText("playerName",data.name||"Player");
 $("idWrap").classList.toggle("weapon-hidden",!!data.hidden);
 setText("playerId",data.id||"-");
 setText("money","$"+Number(data.money||0).toLocaleString("en-US"));
 const ping=Number(data.ping)||0;
 setText("ping",ping+" ms");
 $("ping").style.color=ping>=175?"#f07878":ping>=70?"#efb36c":"#79d6a5";
 const hp=Math.round(Number(data.health)||0),armor=Math.round(Number(data.armor)||0);
 setText("healthValue",hp);setText("armorValue",armor);
 setBar("healthBar",hp);setBar("armorBar",armor);
 const weapon=Number(data.weapon)||0,weaponBox=$("weaponBox");
 weaponBox.classList.toggle("weapon-hidden",weapon<1);
 if(weapon>=1){
  const img=$("weaponImage");
  img.onerror=()=>{img.onerror=null;img.style.opacity="0";};
  img.onload=()=>{img.style.opacity="1";};
  img.style.opacity="1";
  img.src="http://mta/local/Weapons/"+weapon+".png";
  setText("weaponName",weaponNames[weapon]||("Weapon "+weapon));
  setText("ammoClip",data.ammoClip||0);setText("ammoTotal",data.ammoTotal||0);
 }
 const wanted=Math.max(0,Math.min(6,Number(data.wanted)||0));
 $("wantedBox").classList.toggle("wanted-hidden",wanted===0);
 $("wantedStars").innerHTML=Array.from({length:6},(_,i)=>'<span class="star '+(i<wanted?"active":"")+'">★</span>').join("");
 setText("clockTime",data.time||"00:00");
};
function callLua(name,...args){if(window.mta&&typeof window.mta.triggerEvent==="function")window.mta.triggerEvent(name,...args);}
$("healthClick").addEventListener("click",()=>callLua("hud:statClick","health"));
$("armorClick").addEventListener("click",()=>callLua("hud:statClick","armor"));
