(()=>{
 const duration=5125,mascot=new Image();mascot.src='star-mascot.png';let active=null;
 const cheerAudio=new Audio('habit-celebration.wav');cheerAudio.preload='auto';cheerAudio.volume=.6;
 window.cancelHabitCheer=()=>{cheerAudio.pause();cheerAudio.currentTime=0;if(active){cancelAnimationFrame(active.frame);clearTimeout(active.timeout);active=null}document.querySelectorAll('.habit-celebration,.habit-cheer-message').forEach(el=>el.remove())};
 const css=document.createElement('style');css.textContent=`.habit-celebration{position:fixed;inset:0;z-index:80;pointer-events:none}.habit-cheer-message{position:fixed;z-index:81;pointer-events:none;max-width:min(245px,calc(100vw - 20px));padding:6px 10px;border:1px solid #ead69c80;border-radius:11px;background:#fff8d9;color:#876326;font:10px/1.4 'SF Mono',Menlo,monospace;box-shadow:0 2px 6px #785a1614;animation:habit-message 5.125s ease both;transform-origin:18px bottom}.habit-cheer-message:after{content:"";position:absolute;left:var(--tail,10px);bottom:-4px;width:7px;height:7px;border-radius:0 0 3px 0;background:#fff8d9;border-right:1px solid #ead69c80;border-bottom:1px solid #ead69c80;transform:rotate(45deg)}@keyframes habit-message{0%{opacity:0;transform:translateY(5px) scale(.94)}8%,88%{opacity:1;transform:translateY(0) scale(1)}100%{opacity:0;transform:translateY(-3px)}}#habitHistory .habit-streak{color:#876326;border-top-color:#cdb67540;padding-top:10px}#habitHistory .streak-heading{display:flex;align-items:center;justify-content:center;gap:5px;font-size:12px;font-weight:700;line-height:1.45}#habitHistory .streak-star{color:#e6b132;display:inline-flex;width:15px;height:15px;flex-shrink:0}#habitHistory .streak-star svg{width:100%;height:100%}#habitHistory .streak-caption{margin-top:5px;color:#77716a;font-size:9px;line-height:1.5}@media(prefers-reduced-motion:reduce){.habit-cheer-message{animation:none}}`;document.head.append(css);
 const star='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2.5c.5 0 .8.4 1.1 1l2.4 4.9 5.5.125c1 .1 1.3 1 .6 1.7l-3.9 3.8.9 5.4c.2 1-.7 1.6-1.5 1.1L12 18.6l-4.9 2.6c-.8.5-1.7-.1-1.5-1.1l.9-5.4-3.9-3.8c-.7-.7-.4-1.6.6-1.7l5.4-.8 2.4-4.9c.3-.6.6-1 1-1z"/></svg>';
 const ordinary=['Another little spark!','Small steps, brighter days.','You’re building something good.'];
 window.habitCelebrationCopy=n=>n===7?'Seven little sparks!':n===30?'30 wins. You’re glowing!':n===100?'100 wins. A sky full of stars!':n>=200&&n%100===0?`${n} wins. Still shining!`:ordinary[Math.max(0,n-1)%ordinary.length];
 window.habitStreakMessage=(h,n,today)=>[n===1?'First win!':`${n} in a row!`,window.habitCelebrationCopy(n)];
 window.renderHabitStreak=(summary,h,n,today)=>{summary.hidden=!(h.completedDates||[]).includes(today);if(summary.hidden)return;const [heading,caption]=window.habitStreakMessage(h,n,today);const top=document.createElement('div');top.className='streak-heading';const icon=document.createElement('span');icon.className='streak-star';icon.innerHTML=star;const text=document.createElement('span');text.textContent=heading;top.append(icon,text);const sub=document.createElement('div');sub.className='streak-caption';sub.textContent=caption;summary.append(top,sub)};
 function drawStar(ctx,x,y,size,t,scale){
  if(!mascot.complete||!mascot.naturalWidth)return;
  ctx.save();ctx.translate(x,y);ctx.scale(scale,scale);ctx.rotate(Math.sin(t*11)*.035);
  const w=mascot.naturalWidth,h=mascot.naturalHeight,cut=.58;
  ctx.drawImage(mascot,0,0,w,h*cut,-size/2,-size/2,size,size*cut);
  // Deform the original lower star points only; no additional feet or limbs.
  for(let i=0;i<32;i++){const u=(i+.5)/32,weight=Math.sin(Math.PI*u*2),lift=Math.sin(t*12)*weight*3.5;ctx.drawImage(mascot,i*w/32,h*cut,w/32,h*(1-cut),-size/2+i*size/32,-size/2+size*cut,size/32+.15,size*(1-cut)+lift)}
  // A small striped paper party blower, pulsing as the star walks.
  const length=14+5*(.5+.5*Math.sin(t*9));ctx.translate(size*.035,size*.045);ctx.lineCap='round';ctx.strokeStyle='#c69430';ctx.lineWidth=3.6;ctx.beginPath();ctx.moveTo(0,0);ctx.lineTo(length,0);ctx.stroke();ctx.strokeStyle='#4d9294';ctx.lineWidth=3.8;for(let k=4;k<length;k+=6){ctx.beginPath();ctx.moveTo(k,0);ctx.lineTo(k+2,0);ctx.stroke()}ctx.strokeStyle='#d6ae44';ctx.lineWidth=2;ctx.beginPath();ctx.arc(length+2,-2,3,Math.PI*.6,Math.PI*2.4);ctx.stroke();ctx.restore();
 }
 window.habitCheer=(id,day,check)=>{
  window.cancelHabitCheer();const state={frame:0,timeout:0};active=state;cheerAudio.play().catch(()=>{});
  const r=check.getBoundingClientRect(),panel=document.querySelector('#panel').getBoundingClientRect(),x=r.left+r.width/2,y=r.top+r.height/2;
  const h=(doc.habits||[]).find(h=>h.id===id),updated=h?{...h,completedDates:[...new Set([...(h.completedDates||[]),day])]}:null,n=updated?window.HabitStreak(updated,day):1;
  const message=document.createElement('div');message.className='habit-cheer-message';message.setAttribute('role','status');message.textContent=window.habitCelebrationCopy(n);document.body.append(message);const left=Math.max(10,Math.min(x-17,innerWidth-message.offsetWidth-10));message.style.left=left+'px';message.style.top=Math.max(panel.top+5,y-message.offsetHeight-17)+'px';message.style.setProperty('--tail',Math.max(7,x-left-3.5)+'px');
  if(matchMedia('(prefers-reduced-motion: reduce)').matches){state.timeout=setTimeout(window.cancelHabitCheer,duration);return}
  const canvas=document.createElement('canvas');canvas.className='habit-celebration';canvas.setAttribute('aria-hidden','true');const ratio=devicePixelRatio||1;canvas.width=innerWidth*ratio;canvas.height=innerHeight*ratio;canvas.style.width=innerWidth+'px';canvas.style.height=innerHeight+'px';document.body.append(canvas);const ctx=canvas.getContext('2d');ctx.scale(ratio,ratio);
  const colors=['#d1a33c','#bd6654','#548f94','#8a9c69','#af8199','#d28c58'];const particles=[];
  [[-11,-12],[18,-16],[15,16]].forEach(([cx,cy],burst)=>{for(let i=0;i<14;i++){const angle=i/14*Math.PI*2+burst*.6;particles.push({cx:Math.max(panel.left+8,x+cx),cy:y+cy,angle,speed:15+Math.random()*18,spin:(Math.random()-.5)*7,w:2+Math.random()*1.6,h:4+Math.random()*2,color:colors[i%colors.length],delay:burst*.08})}});
  // Precomputed emission times keep the footprint trail consistent at any frame rate.
  const trail=[];
  for(let step=0;step<48;step++){
   const birth=.48+step*.075,progress=(birth-.45)/3.95;
   for(let i=0;i<2;i++)trail.push({birth,cx:x+(panel.right+40-x)*progress-10,cy:y+13+(step%2?3:-2),dx:-4-Math.random()*8,dy:4+Math.random()*8,spin:(Math.random()-.5)*5,angle:Math.random()*Math.PI,w:2+Math.random()*1.5,h:3+Math.random()*3,color:colors[(step+i*2)%colors.length]});
  }
  const start=performance.now();function tick(now){if(active!==state)return;const t=(now-start)/1000;if(t>=duration/1000||document.body.classList.contains('collapsed')){window.cancelHabitCheer();return}ctx.clearRect(0,0,innerWidth,innerHeight);ctx.save();ctx.beginPath();ctx.roundRect(panel.left+2,panel.top+2,panel.width-4,panel.height-4,18);ctx.clip();
   for(const p of particles){const age=t-p.delay;if(age<0||age>2.2)continue;const travel=1-Math.exp(-age*3),px=p.cx+Math.cos(p.angle)*p.speed*travel,py=p.cy+Math.sin(p.angle)*p.speed*travel+age*age*7;ctx.save();ctx.globalAlpha=Math.min(1,age*10)*Math.min(1,(2.2-age)/.8);ctx.translate(px,py);ctx.rotate(age*p.spin+p.angle);ctx.scale(Math.max(.25,Math.abs(Math.cos(age*5))),1);ctx.fillStyle=p.color;ctx.fillRect(-p.w/2,-p.h/2,p.w,p.h);ctx.restore()}
   // Small paper pieces fall behind the two lower star points, then gently fade.
   for(const p of trail){const age=t-p.birth;if(age<0||age>1.6)continue;const drift=1-Math.exp(-age*4);ctx.save();ctx.globalAlpha=Math.min(1,age/.07)*Math.min(1,(1.6-age)/.8)*Math.min(1,(5.125-t)/.35)*.9;ctx.translate(p.cx+p.dx*drift,p.cy+p.dy*drift);ctx.rotate(p.angle+p.spin*drift);ctx.scale(Math.max(.35,Math.abs(Math.cos(age*4+p.angle))),1);ctx.fillStyle=p.color;ctx.fillRect(-p.w/2,-p.h/2,p.w,p.h);ctx.restore()}
   const progress=Math.max(0,Math.min(1,(t-.45)/3.95)),sx=x+(panel.right+40-x)*progress,pop=t<.45?Math.sin(t/.45*Math.PI/2):1,bounce=t<.45?-Math.sin(t/.45*Math.PI)*8:Math.sin(t*12)*1.4;
   ctx.globalAlpha=Math.min(1,t*8)*Math.min(1,(5.125-t)/.35);drawStar(ctx,sx,y+bounce,72,t,pop);ctx.restore();state.frame=requestAnimationFrame(tick)
  }state.frame=requestAnimationFrame(tick);
 };
 window.addEventListener('resize',window.cancelHabitCheer);document.addEventListener('scroll',window.cancelHabitCheer,true);
})();
