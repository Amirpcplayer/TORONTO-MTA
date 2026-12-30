(function(){
  const $=id=>document.getElementById(id);
  const fill=$('fill'),percent=$('percent'),transferred=$('transferred'),total=$('total'),speed=$('speed'),status=$('status');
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
      if(p>=100)status.textContent='Download complete — welcome to TORONTO.';
      else if(p>0)status.textContent='Downloading server files. Please wait...';
    },
    setMode:function(mode){
      const el=$('mode');if(el)el.textContent=mode||'LIVE SERVER UPDATE';
      if(mode==='CONNECTION TEST')status.textContent='Testing your connection with a real data transfer...';
    },
    setComplete:function(done){
      if(done){fill.style.width='100%';percent.textContent='100%';status.textContent='Download complete.';}
    },
    setServerLoading:function(active){
      if(active){
        fill.style.width='100%';percent.textContent='100%';speed.textContent='—';
        status.textContent='Loading Server';
        document.body.classList.add('server-loading');
        document.body.classList.remove('load-done');
      }
    },
    setAccountReady:function(ready){
      if(ready){
        fill.style.width='100%';percent.textContent='100%';speed.textContent='—';
        status.textContent='Load Done...';
        document.body.classList.remove('server-loading');
        document.body.classList.add('load-done');
      }
    },
    reset:function(){this.update(0,0,0,0);status.textContent='Preparing your connection';document.body.classList.remove('server-loading','load-done');}
  };
})();