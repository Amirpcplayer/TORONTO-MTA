const $=id=>document.getElementById(id);
let favorites=[],toastTimer,previewedUrl="",favoritePage=0;
const FAVORITES_PER_PAGE=4;
function lua(name,...args){if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent(name,...args)}
function toast(msg){const el=$("toast");el.textContent=msg;el.classList.add("show");clearTimeout(toastTimer);toastTimer=setTimeout(()=>el.classList.remove("show"),2600)}
function replaceInputWithFavorite(url){
 const input=$("audioUrl");
 input.value="";
 input.value=url;
 input.dispatchEvent(new Event("input",{bubbles:true}));
 input.focus();
 const end=input.value.length;
 try{input.setSelectionRange(end,end)}catch(e){}
 invalidatePreview();
}
function invalidatePreview(){previewedUrl=""}
function previewSpecificUrl(url){
 if(!url){toast("Link khali ast.");return}
 lua("speaker:preview",url);
}
function previewUrl(){
 const url=$("audioUrl").value.trim();
 if(!url){toast("Aval link-e music ro vared kon.");return}
 previewSpecificUrl(url);
}
function setPreviewResult(ok,url,message){if(ok){previewedUrl=url;toast("Preview baraye khodet play shod.")}else{invalidatePreview();toast(message||"Play-e link momken nist. Link-e mostaghim music ro bezan.")}}
function normalizeFavorite(item,index){
 if(typeof item==="string"){
  const legacy=item.match(/^(favorite_[^,]+),(https?:\/\/.+)$/i);
  if(legacy)return{id:legacy[1],text:legacy[2],name:""};
  return{id:"legacy_"+index,text:item,name:""};
 }
 if(Array.isArray(item))return{id:String(item[0]??("legacy_"+index)),text:String(item[1]??""),name:String(item[2]??"")};
 if(item&&typeof item==="object"){
  const id=item.id??item[1]??item["1"]??("legacy_"+index);
  const value=item.text??item.value??item[2]??item["2"]??"";
  return{id:String(id),text:String(value),name:String(item.name??item.label??"")};
 }
 return{id:"legacy_"+index,text:"",name:""};
}
function setFavorites(list,statusMessage,expectedText){
 const incoming=Array.isArray(list)?list:[];
 favorites=incoming.map(normalizeFavorite).filter(item=>item.text!=="");
 const maxPage=Math.max(0,Math.ceil(favorites.length/FAVORITES_PER_PAGE)-1);
 favoritePage=Math.min(favoritePage,maxPage);
 renderFavorites();
 const rendered=$("favorites").querySelectorAll(".favorite").length;
 const expectedFound=expectedText===undefined||expectedText===null||favorites.some(item=>item.text===expectedText);
 lua("speaker:favoritesRendered",incoming.length,favorites.length,rendered,expectedFound);
 if(statusMessage){if(expectedFound){toast(statusMessage);$("favoriteName").value="";}else toast("Item dar list namayesh dade nashod. Debug ra check kon.");}
}
function renderFavorites(){
 const host=$("favorites");host.replaceChildren();
 const totalPages=Math.max(1,Math.ceil(favorites.length/FAVORITES_PER_PAGE));
 if(!favorites.length){const e=document.createElement("div");e.className="empty";e.textContent="Hich linki save nashode.";host.append(e)}
 else{
  const start=favoritePage*FAVORITES_PER_PAGE;
  favorites.slice(start,start+FAVORITES_PER_PAGE).forEach(item=>{
   const row=document.createElement("div");row.className="favorite";
   const play=document.createElement("button");play.className="play-fav";play.textContent="▶";play.title="Play preview";play.type="button";play.onclick=e=>{e.preventDefault();e.stopPropagation();replaceInputWithFavorite(item.text);previewSpecificUrl(item.text)};
   const text=document.createElement("span");text.className="fav-url";text.textContent=item.name||item.text;text.title=item.name?item.name+"\\n"+item.text:item.text;text.onclick=()=>replaceInputWithFavorite(item.text);
   const del=document.createElement("button");del.className="delete-fav";del.textContent="×";del.title="Delete this saved card";del.type="button";del.onclick=e=>{e.preventDefault();e.stopPropagation();favorites=favorites.filter(saved=>saved.id!==item.id);const maxPage=Math.max(0,Math.ceil(favorites.length/FAVORITES_PER_PAGE)-1);favoritePage=Math.min(favoritePage,maxPage);renderFavorites();lua("4L:Speaker:favoriteDelete",item.id,item.text)};
   row.append(play,text,del);host.append(row);
  });
 }
 $("favoritePager").classList.toggle("hidden",favorites.length<=FAVORITES_PER_PAGE);
 $("favoritePageLabel").textContent=(favoritePage+1)+" / "+totalPages;
 $("prevFavorites").disabled=favoritePage<=0;
 $("nextFavorites").disabled=favoritePage>=totalPages-1;
}
$("prevFavorites").onclick=()=>{if(favoritePage>0){favoritePage--;renderFavorites()}};
$("nextFavorites").onclick=()=>{if((favoritePage+1)*FAVORITES_PER_PAGE<favorites.length){favoritePage++;renderFavorites()}};
$("preview").onclick=previewUrl;
$("create").onclick=()=>{const url=$("audioUrl").value.trim();if(!url){toast("Aval link ro vared kon.");return}toast("Darkhast-e sakht ersal shod...");lua("speaker:create",url);invalidatePreview()};
$("stop").onclick=()=>lua("speaker:stop");
$("close").onclick=()=>lua("speaker:close");
$("audioUrl").addEventListener("input",invalidatePreview);
$("saveFavorite").onclick=e=>{e.preventDefault();e.stopPropagation();const raw=$("audioUrl").value.trim();if(!raw){toast("Aval link ya matn ro vared kon.");return}const name=$("favoriteName").value.trim();if(name){const key=name.toLocaleLowerCase();const duplicate=favorites.find(item=>(item.name||"").trim().toLocaleLowerCase()===key&&item.text!==raw);if(duplicate){toast("In name ghablan baraye yek music-e digar estefade shode.");$("favoriteName").focus();return}}toast("Darkhast-e save ersal shod...");lua("4L:Speaker:favoriteAdd",raw,name)};
window.openSpeaker=(state,list)=>{$("speaker").classList.remove("hidden");favoritePage=0;setFavorites(list||[]);invalidatePreview()};
window.closeSpeaker=()=>{$("speaker").classList.add("hidden");invalidatePreview()};
window.setSpeakerState=()=>{};
window.setSpeakerFavorites=setFavorites;
window.speakerToast=toast;
window.setSpeakerPreviewResult=setPreviewResult;
window.setSpeakerCreateResult=(ok,message)=>{toast(message);if(ok)invalidatePreview()};
document.addEventListener("keydown",e=>{if(e.key==="Escape")lua("speaker:close")});
lua("speaker:cefReady");