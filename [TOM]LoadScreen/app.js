(function(){
  const $=id=>document.getElementById(id);
  const fill=$('fill'),percent=$('percent'),transferred=$('transferred'),total=$('total'),speed=$('speed'),status=$('status');
  const mb=value=>(Number(value)||0).toFixed(2)+' MB';
  window.TorontoUI={
    update:function(p,s,d,t){
      p=Math.max(0,Math.min(100,Number(p)||0));
      fill.style.width=p.toFixed(2)+'%';
      percent.textContent=Math.floor(p)+'%';
      transferred.textContent=mb(d);
      total.textContent=mb(t);
      speed.textContent=(Number(s)||0).toFixed(2)+' MB/s';
      if(p>=100)status.textContent='Update complete — welcome to TORONTO.';
      else if(p>0)status.textContent='Downloading server files. Please wait...';
    },
    setMode:function(mode){
      const el=$('mode');if(el)el.textContent=mode||'LIVE SERVER UPDATE';
      if(mode==='CONNECTION TEST')status.textContent='Testing your connection with a real data transfer...';
    },
    setComplete:function(done){
      if(done){fill.style.width='100%';percent.textContent='100%';status.textContent='Update complete — welcome to TORONTO.';}
    },
    reset:function(){this.update(0,0,0,0);status.textContent='Preparing your TORONTO experience';}
  };
})();