const $=id=>document.getElementById(id);
const root=$("hud");
let lastData=null,lastWeapon=-1;
function setText(id,value){const node=$(id);const next=String(value??"");if(node&&node.textContent!==next)node.textContent=next;}
function setBar(id,value){const node=$(id);const next=Math.max(0,Math.min(100,Number(value)||0))+"%";if(node&&node.style.width!==next)node.style.width=next;}
window.setHudData=data=>{
 if(!data||typeof data!=="object")return;
 lastData=data;
 root.classList.toggle("hud-hidden",!data.logged||!!data.disabled);
 setText("playerName",data.name||"Player");
 $("idWrap").classList.toggle("weapon-hidden",!!data.hidden);
 setText("playerId",data.id!==undefined&&data.id!==null&&String(data.id)!==""?data.id:"-");
 setText("money","$"+Number(data.money||0).toLocaleString("en-US"));
 const ping=Number(data.ping)||0;
 setText("ping",ping+" ms");
 $("ping").style.color=ping>=175?"#ff7d8c":ping>=70?"#ffc16f":"#7df2b5";
 const hp=Math.round(Number(data.health)||0),armor=Math.round(Number(data.armor)||0);
 setText("healthValue",hp);setText("armorValue",armor);
 setBar("healthBar",hp);setBar("armorBar",armor);
 const weapon=Number(data.weapon)||0,weaponBox=$("weaponBox"),img=$("weaponImage");
 if(weapon===0){
  weaponBox.classList.add("weapon-hidden");
  lastWeapon=0;
 }else{
  weaponBox.classList.remove("weapon-hidden");
  if(lastWeapon!==weapon){
   img.onerror=()=>{img.onerror=null;img.style.opacity="0";};
   img.onload=()=>{img.style.opacity="1";};
   img.style.opacity="1";
   img.src="http://mta/local/Weapons/"+weapon+".png";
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
