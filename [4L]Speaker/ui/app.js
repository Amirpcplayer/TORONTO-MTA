const $=id=>document.getElementById(id);
let favorites=[],toastTimer,previewedUrl="";
function lua(name,...args){if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent(name,...args)}
function toast(msg){const el=$("toast");el.textContent=msg;el.classList.add("show");clearTimeout(toastTimer);toastTimer=setTimeout(()=>el.classList.remove("show"),2300)}
function invalidatePreview(){previewedUrl=""}
function previewUrl(){const url=$("audioUrl").value.trim();if(!url){toast("Aval link-e music ro vared kon.");return}invalidatePreview();lua("speaker:preview",url)}
function setPreviewResult(ok,url,message){if(ok){previewedUrl=url;toast("Preview baraye khodet play shod. Age hamin music-e, Sakht ro bezan.")}else{invalidatePreview();toast(message||"Play-e link momken nist. Link-e mostaghim music ro bezan.")}}
function setFavorites(list){favorites=Array.isArray(list)?list:[];renderFavorites()}
function renderFavorites(){const host=$("favorites");host.replaceChildren();if(!favorites.length){const e=document.createElement("div");e.className="empty";e.textContent="Hich linki save nashode.";host.append(e);return}favorites.forEach((url,i)=>{const row=document.createElement("div");row.className="favorite";const play=document.createElement("button");play.className="play-fav";play.textContent="▶";play.title="Play";play.onclick=()=>{$("audioUrl").value=url;previewUrl()};const text=document.createElement("span");text.className="fav-url";text.textContent=url;text.title=url;text.onclick=()=>{$("audioUrl").value=url;previewUrl()};const del=document.createElement("button");del.className="delete-fav";del.textContent="×";del.title="Hazf az saved links";del.onclick=()=>lua("speaker:favoriteDelete",i+1);row.append(play,text,del);host.append(row)})}
$("preview").onclick=previewUrl;
$("create").onclick=()=>{const url=$("audioUrl").value.trim();if(!url){toast("Aval link ro vared kon.");return}if(previewedUrl!==url){toast("Aval Play ro bezan va music ro check kon.");return}lua("speaker:create",url);invalidatePreview()};
$("stop").onclick=()=>lua("speaker:stop");
$("close").onclick=()=>lua("speaker:close");
$("audioUrl").addEventListener("input",invalidatePreview);
$("saveFavorite").onclick=()=>{const url=$("audioUrl").value.trim();if(!url){toast("Aval link ro vared kon.");return}lua("speaker:favoriteAdd",url)};
window.openSpeaker=(state,list)=>{$("speaker").classList.remove("hidden");setFavorites(list||[]);invalidatePreview()};
window.closeSpeaker=()=>{$("speaker").classList.add("hidden");invalidatePreview()};
window.setSpeakerState=()=>{};
window.setSpeakerFavorites=setFavorites;
window.speakerToast=toast;
window.setSpeakerPreviewResult=setPreviewResult;
window.setSpeakerCreateResult=(ok,message)=>{toast(message);if(ok)invalidatePreview()};
document.addEventListener("keydown",e=>{if(e.key==="Escape")lua("speaker:close")});
lua("speaker:cefReady");