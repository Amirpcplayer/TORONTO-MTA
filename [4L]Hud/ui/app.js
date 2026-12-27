const $=id=>document.getElementById(id);
const root=$("hud");
const weaponNames={0:"Unarmed",1:"Brass Knuckles",2:"Golf Club",3:"Nightstick",4:"Knife",5:"Baseball Bat",6:"Shovel",7:"Pool Cue",8:"Katana",9:"Chainsaw",22:"Pistol",23:"Silenced Pistol",24:"Desert Eagle",25:"Shotgun",26:"Sawed-off Shotgun",27:"Combat Shotgun",28:"Uzi",29:"MP5",30:"AK-47",31:"M4",32:"Tec-9",33:"Rifle",34:"Sniper Rifle",35:"Rocket Launcher",36:"Heat-Seeking RPG",37:"Flamethrower",38:"Minigun",39:"Satchel Charge",40:"Detonator",41:"Spray Can",42:"Fire Extinguisher",43:"Camera",44:"Night Vision",45:"Thermal Goggles",46:"Parachute"};
let lastData=null,lastWeapon=-1;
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
 $("ping").style.color=ping>=175?"#ff7d8c":ping>=70?"#ffc16f":"#7df2b5";
 const hp=Math.round(Number(data.health)||0),armor=Math.round(Number(data.armor)||0);
 setText("healthValue",hp);setText("armorValue",armor);
 setBar("healthBar",hp);setBar("armorBar",armor);
 const weapon=Number(data.weapon)||0,weaponBox=$("weaponBox");
 weaponBox.classList.remove("weapon-hidden");
 const img=$("weaponImage"),fallback=$("weaponFallback"),weaponImageBox=img.parentElement;
 if(weapon===0){
  weaponImageBox.classList.add("weapon-hidden");
  fallback.classList.remove("weapon-hidden");
  setText("weaponName","Fist");
  setText("ammoClip","");setText("ammoTotal","");
  lastWeapon=0;
 }else{
  fallback.classList.add("weapon-hidden");
  weaponImageBox.classList.remove("weapon-hidden");
  if(lastWeapon!==weapon){
   img.onerror=()=>{img.onerror=null;img.style.opacity="0";fallback.classList.remove("weapon-hidden");fallback.innerHTML="<svg viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><path d=\"M7 11V7a1.5 1.5 0 0 1 3 0v3-5a1.5 1.5 0 0 1 3 0v5-4a1.5 1.5 0 0 1 3 0v5-2a1.5 1.5 0 0 1 3 0v6c0 4-2.5 7-6.5 7h-1c-2.2 0-3.7-1-5-2.7L3 15a2 2 0 0 1 3-2.6L7 14\"/></svg>";};
   img.onload=()=>{img.style.opacity="1";fallback.classList.add("weapon-hidden");};
   img.style.opacity="1";
   img.src="http://mta/local/Weapons/"+weapon+".png";
   setText("weaponName",weaponNames[weapon]||("Weapon "+weapon));
   lastWeapon=weapon;
  }
  setText("ammoClip",data.ammoClip||0);setText("ammoTotal",data.ammoTotal||0);
 }
 const wanted=Math.max(0,Math.min(6,Number(data.wanted)||0));
 $("wantedBox").classList.toggle("wanted-hidden",wanted===0);
 const stars=$("wantedStars");
 if(stars.childElementCount!==6){
  stars.innerHTML=Array.from({length:6},(_,i)=>'<span class="star" data-star="'+i+'">★</span>').join("");
 }
 Array.from(stars.children).forEach((node,i)=>node.classList.toggle("active",i<wanted));
 setText("clockTime",data.time||"00:00");
};
