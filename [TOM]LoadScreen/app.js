(function(){
  const $=id=>document.getElementById(id);
  const fill=$('fill'),percent=$('percent'),transferred=$('transferred'),total=$('total'),speed=$('speed'),status=$('status'),label=$('progress-label');
  window.TorontoUI={
    update:function(p,s,d,t){
      p=Math.max(0,Math.min(100,Number(p)||0));
      fill.style.width=p.toFixed(2)+'%';
      percent.textContent=Math.floor(p)+'%';
      transferred.innerHTML=(Number(d)||0).toFixed(2)+' <i>MB</i>';
      total.innerHTML=(Number(t)||0).toFixed(2)+' <i>MB</i>';
      speed.innerHTML=(Number(s)||0).toFixed(2)+' <i>MB/s</i>';
      if(p>=100){status.textContent='All files are ready. Welcome to TORONTO.';label.textContent='UPDATE COMPLETE';}
      else if(p>0){status.textContent='Downloading and verifying your server files';label.textContent='DOWNLOADING SERVER FILES';}
    },
    setMode:function(mode){
      const el=$('mode');if(el)el.textContent=mode||'LIVE SERVER UPDATE';
      if(mode==='CONNECTION TEST'){status.textContent='Checking your connection with a real data transfer';label.textContent='TESTING CONNECTION';}
    },
    setComplete:function(done){
      if(done){fill.style.width='100%';percent.textContent='100%';status.textContent='All files are ready. Welcome to TORONTO.';label.textContent='UPDATE COMPLETE';}
    },
    reset:function(){this.update(0,0,0,0);status.textContent='Preparing your TORONTO experience';label.textContent='DOWNLOADING SERVER FILES';}
  };
})();