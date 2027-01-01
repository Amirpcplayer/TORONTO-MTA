(function(){
  const $=id=>document.getElementById(id);
  const fill=$('fill'),percent=$('percent'),transferred=$('transferred'),total=$('total'),speed=$('speed'),status=$('status');
  const metrics=$('metrics'),resourcePanel=$('resource-panel'),resourceList=$('resource-list');
  // Explicit UI phases prevent late transfer callbacks from replacing the
  // server-startup or account-handoff state with a stale 100% download label.
  let uiPhase='download';
  // Lua sends raw byte counts for transferred and total download size.
  const mb=value=>{
    const megabytes=Math.max(0,Number(value)||0)/1048576;
    const rounded=Math.round(megabytes);
    if(rounded<1024)return rounded+' MB';
    const gigs=Math.floor(rounded/1024);
    const remainder=rounded-(gigs*1024);
    return remainder>0?gigs+'G - '+remainder+'MB':gigs+'G';
  };
  const speedText=value=>{
    const amount=Math.max(0,Number(value)||0);
    return (amount>=100?Math.round(amount):amount.toFixed(1))+' MB/s';
  };
  window.TorontoUI={
    update:function(p,s,d,t){
      p=Math.max(0,Math.min(100,Number(p)||0));
      fill.style.width=p.toFixed(2)+'%';
      percent.textContent=Math.floor(p)+'%';
      transferred.textContent=mb(d);
      total.textContent=mb(t);
      speed.textContent=speedText(s);
      if(uiPhase==='download'){
        const transferring=Number(t)>0;
        if(metrics)metrics.hidden=!transferring;
        if(resourcePanel)resourcePanel.hidden=transferring;
        if(p>=100)status.textContent='Download complete — welcome to TORONTO.';
        else if(p>0)status.textContent='Downloading server files. Please wait...';
      }
    },
    setResources:function(names){
      if(!resourceList)return;
      resourceList.replaceChildren();
      const list=Array.isArray(names)?names.slice(0,6):[];
      if(!list.length){const item=document.createElement('li');item.className='resource-empty';item.textContent='Waiting for resource initialization...';resourceList.appendChild(item);}
      list.forEach((name,index)=>{const item=document.createElement('li');item.textContent=String(name);if(index===0)item.classList.add('resource-current');resourceList.appendChild(item);});
      if(resourcePanel)resourcePanel.hidden=false;
      if(metrics)metrics.hidden=true;
      if(status && !document.body.classList.contains('load-done'))status.textContent=list.length?'Loading server resources...':'Preparing server resources...';
    },
    setMode:function(mode){
      const el=$('mode');if(el)el.textContent=mode||'LIVE SERVER UPDATE';
      if(mode==='CONNECTION TEST')status.textContent='Testing your connection with a real data transfer...';
    },
    beginDownload:function(){
      uiPhase='download';
      document.body.classList.remove('server-loading','load-done');
      if(resourcePanel)resourcePanel.hidden=true;
    },
    setComplete:function(done){
      if(done && uiPhase==='download'){
        fill.style.width='100%';percent.textContent='100%';status.textContent='Download complete.';
      }
    },
    setServerLoading:function(active){
      if(active){
        uiPhase='server-loading';
        fill.style.width='100%';percent.textContent='100%';speed.textContent='—';
        status.textContent='Loading Server';
        if(metrics)metrics.hidden=true;
        if(resourcePanel)resourcePanel.hidden=false;
        document.body.classList.add('server-loading');
        document.body.classList.remove('load-done');
      }
    },
    setAccountReady:function(ready){
      if(ready){
        uiPhase='account-ready';
        fill.style.width='100%';percent.textContent='100%';speed.textContent='—';
        status.textContent='Load Done...';
        if(resourcePanel)resourcePanel.hidden=true;
        if(metrics)metrics.hidden=true;
        document.body.classList.remove('server-loading');
        document.body.classList.add('load-done');
      }
    },
    reset:function(){
      uiPhase='download';
      this.update(0,0,0,0);
      this.setResources([]);
      status.textContent='Preparing your connection';
      document.body.classList.remove('server-loading','load-done');
    }
  };
  // Match F1/F2's real CEF-to-Lua bridge. Retry briefly in case MTA injects
  // the bridge after the local page script starts executing.
  let bridgeAttempts=0;
  const announceLuaReady=()=>{
    if(window.mta&&typeof window.mta.triggerEvent==="function"){
      try{
        window.mta.triggerEvent("toronto:cefReady");
        console.info("[TORONTO] CEF-to-Lua handshake sent.");
        return;
      }catch(error){
        console.error("[TORONTO] CEF-to-Lua handshake failed:",error);
      }
    }
    bridgeAttempts++;
    if(bridgeAttempts<40)setTimeout(announceLuaReady,250);
    else console.error("[TORONTO] MTA CEF bridge is unavailable; live Lua updates cannot start.");
  };
  announceLuaReady();
})();