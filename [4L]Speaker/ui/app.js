const $=id=>document.getElementById(id);
let favorites=[],active=false,toastTimer,previewedUrl="";
function lua(name,...args){if(window.mta&&window.mta.triggerEvent)window.mta.triggerEvent(name,...args)}
function toast(msg){const el=$("toast");el.textContent=msg;el.classList.add("show");clearTimeout(toastTimer);toastTimer=setTimeout(()=>el.classList.remove("show"),2200)}
function setStatus(value){active=!!value;$("statusText").textContent=active?"PLAYING":"NOT ACTIVE";$("statusDot").classList.toggle("active",active);$("livePill").textContent=active?"LIVE":"READY";$("livePill").style.color=active?"#65d69a":"var(--accent)"}
function setFavorites(list){favorites=Array.isArray(list)?list:[];renderFavorites()}
function invalidatePreview(){previewedUrl="";$("create").disabled=true}
function previewUrl(){const url=$("audioUrl").value.trim();if(!url){toast("Enter an audio stream URL first.");return}invalidatePreview();lua("speaker:preview",url)}
function setPreviewResult(ok,url,message){if(ok){previewedUrl=url;$("create").disabled=false;toast("Preview is playing only for you. Create when ready.")}else{invalidatePreview();toast(message||"This audio URL could not be previewed.")}}
function renderFavorites(){const host=$("favorites");host.replaceChildren();if(!favorites.length){const e=document.createElement("div");e.className="empty";e.textContent="No saved streams yet. Add a URL to keep it here.";host.append(e);return}favorites.forEach((url,i)=>{const row=document.createElement("div");row.className="favorite";const play=document.createElement("button");play.className="play-fav";play.textContent="▶";play.title="Load and preview for yourself";play.onclick=()=>{$("audioUrl").value=url;previewUrl()};const text=document.createElement("span");text.className="fav-url";text.textContent=url;const del=document.createElement("button");del.className="delete-fav";del.textContent="×";del.title="Remove";del.onclick=()=>lua("speaker:favoriteDelete",i+1);row.append(play,text,del);host.append(row)})}
function createSpeaker(){const url=$("audioUrl").value.trim();if(!url){toast("Enter an audio stream URL first.");return}if(!previewedUrl||previewedUrl!==url){toast("Preview this exact URL before creating the speaker.");return}lua("speaker:create",url);previewedUrl="";$("create").disabled=true}
$("preview").onclick=previewUrl;
$("stopPreview").onclick=()=>{lua("speaker:previewStop");invalidatePreview()};
$("create").onclick=createSpeaker;
$("stop").onclick=()=>lua("speaker:stop");
$("close").onclick=()=>lua("speaker:close");
$("clearUrl").onclick=()=>{$("audioUrl").value="";invalidatePreview();$("audioUrl").focus()};
$("audioUrl").addEventListener("input",invalidatePreview);
$("saveFavorite").onclick=()=>{const url=$("audioUrl").value.trim();if(!url){toast("Enter a URL before saving.");return}lua("speaker:favoriteAdd",url)};
$("volume").oninput=e=>$("volumeValue").textContent=e.target.value+"%";
$("volume").onchange=e=>lua("speaker:volume",Number(e.target.value)/100);
window.openSpeaker=(state,list)=>{$("speaker").classList.remove("hidden");setStatus(state);setFavorites(list||[]);invalidatePreview()};
window.closeSpeaker=()=>{$("speaker").classList.add("hidden");invalidatePreview()};
window.setSpeakerState=setStatus;window.setSpeakerFavorites=setFavorites;window.speakerToast=toast;window.setSpeakerPreviewResult=setPreviewResult;
document.addEventListener("keydown",e=>{if(e.key==="Escape")lua("speaker:close")});
lua("speaker:cefReady");
