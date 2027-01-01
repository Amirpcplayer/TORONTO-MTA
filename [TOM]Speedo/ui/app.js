(() => {
  "use strict";
  const $ = id => document.getElementById(id);
  const root = $("speedo");
  const needle = $("needle");
  const motionBlur = $("needleMotionBlurAmount");
  const ticks = $("dialTicks");
  const state = { speed: 0, targetSpeed: 0, fuel: 0, targetFuel: 0, visible: false };
  let lastFrame = 0;
  const clamp = (v,min,max) => Math.max(min,Math.min(max,Number(v)||0));
  const setText = (id,value) => { const n=$(id); if(n && n.textContent!==String(value)) n.textContent=String(value); };
  const polar = (cx,cy,r,a) => {
    const rad=a*Math.PI/180;
    return {x:cx+Math.cos(rad)*r,y:cy+Math.sin(rad)*r};
  };
  const START_ANGLE=135;
  const SWEEP_ANGLE=225;
  const CX=220,CY=175;
  let previousAngle = START_ANGLE + 90;
  let blurLevel = 0;

  // The supplied reference uses a broad 225-degree analog tachometer arc.
  for(let i=0;i<=60;i++){
    const angle=START_ANGLE+(SWEEP_ANGLE*i/60);
    const major=i%5===0;
    const p1=polar(CX,CY,major?128:134,angle);
    const p2=polar(CX,CY,143,angle);
    const line=document.createElementNS("http://www.w3.org/2000/svg","line");
    line.setAttribute("x1",p1.x.toFixed(2));line.setAttribute("y1",p1.y.toFixed(2));
    line.setAttribute("x2",p2.x.toFixed(2));line.setAttribute("y2",p2.y.toFixed(2));
    line.setAttribute("class",major?"tick major":"tick");
    ticks.appendChild(line);
  }
  for(let i=0;i<=12;i++){
    const angle=START_ANGLE+(SWEEP_ANGLE*i/12);
    const p=polar(CX,CY,108,angle);
    const label=document.createElementNS("http://www.w3.org/2000/svg","text");
    label.setAttribute("x",p.x.toFixed(2));label.setAttribute("y",(p.y+4).toFixed(2));
    label.setAttribute("text-anchor","middle");label.setAttribute("class","tick-label");
    label.textContent=String(i);ticks.appendChild(label);
  }

  function renderFrame(timestamp){
    const dt=lastFrame?Math.min(.05,(timestamp-lastFrame)/1000):1/60;
    lastFrame=timestamp;
    const fuelBlend=1-Math.exp(-dt/.055);
    state.speed=state.targetSpeed;
    state.fuel+=(state.targetFuel-state.fuel)*fuelBlend;
    const speed=Math.round(state.speed);
    const progress=clamp(state.speed/240,0,1);
    const angle=START_ANGLE+90+progress*SWEEP_ANGLE;
    const angularVelocity=dt>0?Math.abs(angle-previousAngle)/dt:0;
    const blurTarget=clamp(angularVelocity*.035,0,5.5);
    blurLevel+=(blurTarget-blurLevel)*(1-Math.exp(-dt/(blurTarget>blurLevel?.12:.085)));
    if(motionBlur) motionBlur.setAttribute("stdDeviation",blurLevel.toFixed(2));
    needle.style.transform="rotate("+angle+"deg)";
    previousAngle=angle;
    setText("speedValue",String(speed).padStart(3,"0"));
    $("fuelBar").style.width=clamp(state.fuel,0,100)+"%";
    if(state.visible) requestAnimationFrame(renderFrame); else lastFrame=0;
  }
  function setStatus(id,on){$(id).classList.toggle("active",on===true);}
  window.setSpeedoData=data=>{
    if(!data||typeof data!=="object")return;
    state.visible=data.visible===true;
    root.classList.toggle("is-hidden",!state.visible);
    if(!state.visible)return;
    state.targetSpeed=clamp(data.speed,0,999);
    state.targetFuel=clamp(data.fuel,0,100);
    setText("gearValue",String(data.gear??"N").slice(0,2));
    setStatus("engineStatus",data.engine===true);
    setStatus("lockStatus",data.locked===true);
    setStatus("lightsStatus",data.lights===true);
    setStatus("brakeStatus",data.handbrake===true);
    if(!lastFrame)requestAnimationFrame(renderFrame);
  };
})();
