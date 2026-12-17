const FocusClock = {
 fresh: () => ({enabled:false,duration:1500,remaining:1500,mode:'idle',deadline:null}),
 remaining(t,now=Date.now()){return t.mode==='overtime'?Math.max(0,Math.floor((now-t.deadline)/1000)):t.mode==='running'?Math.max(0,Math.ceil((t.deadline-now)/1000)):t.remaining},
 change(t,action,value,now=Date.now()){
  t={...t};
  if(action==='enable'){t.enabled=value;if(!value){t.mode='idle';t.remaining=t.duration;t.deadline=null}}
  if(action==='duration'&&!['running','expired','overtime','overtimePaused'].includes(t.mode)){t.duration=Math.max(1,Math.min(86399,Math.round(value)));t.remaining=t.duration;t.mode='idle';t.deadline=null}
  if(action==='start'&&t.enabled&&t.mode!=='expired'){if(t.mode==='overtimePaused'){t.deadline=now-t.remaining*1000;t.mode='overtime'}else{t.deadline=now+(t.remaining||t.duration)*1000;t.mode='running'}}
  if(action==='continue'&&t.mode==='expired'){t.mode='overtime';t.remaining=0;t.deadline=now}
  if(action==='pause'&&t.mode==='overtime'){t.remaining=this.remaining(t,now);t.mode='overtimePaused';t.deadline=null}
  if(action==='pause'&&t.mode==='running'){t.remaining=this.remaining(t,now);t.mode=t.remaining?'paused':'expired';t.deadline=null}
  if(action==='reset'||action==='done'){t.remaining=t.duration;t.mode='idle';t.deadline=null}
  return t
 }
};
