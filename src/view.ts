type Ctx=CanvasRenderingContext2D
function label(c:Ctx,s:string,x:number,y:number,size:number,color='#fff0cb'){
  c.save();c.textAlign='center';c.textBaseline='middle';c.font='bold '+size+'px serif'
  c.fillStyle=color;c.shadowColor='#190a18';c.shadowBlur=5;c.shadowOffsetY=2
  c.fillText(s,x,y);c.restore()
}
function plate(c:Ctx,x:number,y:number,w:number,h:number,primary=false){
  const r=h/2
  c.save();c.beginPath();c.arc(x+w/2-r,y,r,-Math.PI/2,Math.PI/2)
  c.arc(x-w/2+r,y,r,Math.PI/2,Math.PI*1.5);c.closePath()
  const g=c.createLinearGradient(0,y-r,0,y+r)
  g.addColorStop(0,primary?'#be5739':'#553546');g.addColorStop(.45,primary?'#872d28':'#301b29');g.addColorStop(1,'#230f1c')
  c.fillStyle=g;c.fill();c.strokeStyle='#542716';c.lineWidth=5;c.stroke()
  c.strokeStyle='#f2c679';c.lineWidth=2;c.stroke();c.restore()
}
function draw(c:Ctx,g:Run,h:number,hud:number,town:HTMLImageElement,sheet:HTMLImageElement,bridge:HTMLImageElement,runner:HTMLImageElement){
  const ready=g.mode==='ready',over=g.mode==='over',base=h*.69
  const sprite=(sx:number,sy:number,w:number,b:number,x:number,y:number,dw:number,dh:number)=>
    c.drawImage(sheet,sx*.625,sy*.625,w*.625,b*.625,x,y,dw,dh)
  const skyWidth=h*town.width/town.height
  c.drawImage(town,-Math.min(skyWidth-390,skyWidth*.06+g.travel*.035),0,skyWidth,h)
  const tint=c.createLinearGradient(0,0,0,h)
  tint.addColorStop(0,'rgba(29,12,39,.38)');tint.addColorStop(.4,'rgba(46,25,59,.32)')
  tint.addColorStop(1,'rgba(19,7,30,.78)');c.fillStyle=tint;c.fillRect(0,0,390,h)
  drawStone(c,base,g.travel,bridge)
  const {x,y}=project(base,g.distance)
  const foot=project(base,0)
  const s=ISO.slope
  function shadow(x:number,y:number,rx:number,ry:number){
    c.save();c.transform(1,-s,1,s,x,y)
    c.fillStyle='rgba(35,12,27,.44)'
    c.beginPath();c.ellipse(0,0,rx,ry,0,0,Math.PI*2);c.fill();c.restore()
  }
  for(const side of [-63,63]){
    const p=project(base,g.distance,side)
    shadow(p.x,p.y,15,17)
  }
  const stride=runStride(g.travel)
  shadow(foot.x,foot.y,23-stride.lift*.45,9)
  function hero(){drawRunner(c,runner,foot,stride)}
  if(g.distance<0)hero()
  c.save()
  c.transform(1,s,0,1,x,y)
  const cyan='#76fff2'
  function mechanism(t:number,ghost:boolean){
    c.save()
    const a=g.motion(t)
    if(ghost){c.shadowColor=cyan;c.shadowBlur=9}
    if(g.pendulum){
      const lateral=86*a
      c.translate(0,-178)
      c.strokeStyle=ghost?cyan:'#dfa74f';c.lineWidth=ghost?2:6
      c.beginPath();c.moveTo(0,0);const drop=Math.sqrt(135*135-lateral*lateral)
      c.lineTo(lateral,drop);c.stroke()
      c.translate(lateral,drop);c.transform(1,-s,0,1,0,0)
      c.beginPath();c.arc(0,0,23,0,Math.PI*2)
      c.fillStyle=ghost?'rgba(58,242,240,.26)':'#71281f';c.fill();c.stroke()
      label(c,'✦',0,0,26,ghost?cyan:'#ffda7f')
    }else{
      const bottom=-131*a
      if(ghost){
        c.fillStyle='rgba(39,255,242,.25)';c.strokeStyle=cyan;c.lineWidth=2
        c.beginPath()
        c.moveTo(-51,bottom-42);c.quadraticCurveTo(0,bottom-83,51,bottom-42)
        for(let k=51;k>-51;k-=17){
          c.lineTo(k,bottom-10);c.lineTo(k-8.5,bottom);c.lineTo(k-17,bottom-10)
        }
        c.closePath();c.fill();c.stroke()
        for(let i=-40;i<=40;i+=20)c.fillRect(i,bottom-47,2,39)
      }else{
        c.beginPath();c.rect(-56,-178,112,182);c.clip()
        sprite(566,459,402,484,-55,bottom-148,110,150)
      }
    }
    c.restore()
  }
  const arch=()=>sprite(58,405,400,592,-80,-230,160,232)
  // The back edge of the jamb is one short step farther down the road.
  c.save();c.translate(9,-9);arch();c.restore()
  if(g.mode==='reverse'){
    for(let tail=1;tail<=3;tail++){
      const sample=g.delay*3+tail*5
      if(sample>60)break
      c.globalAlpha=.32/tail
      mechanism(g.history[sample],true)
    }
    c.globalAlpha=1
  }
  mechanism(ready?0:g.visiblePhase,false)
  arch()
  if((!g.spent && g.chances && !over)||g.mode==='reverse')mechanism(ready?60:g.ghost,true)
  c.restore()
  if(g.distance>=0){
    hero()
    // The near jamb remains in front while crossing the threshold.
    if(g.distance<85){
      c.save();c.transform(1,s,0,1,x,y);c.beginPath()
      c.rect(48,-136,36,145);c.clip();arch();c.restore()
    }
  }
  const previous=project(base,g.lastGate-g.travel)
  if(previous.x>-85){
    c.save();c.transform(1,s,0,1,previous.x,previous.y)
    arch();c.restore()
  }
  if(g.mode==='reverse'||g.mode==='retry'){
    c.fillStyle=g.mode==='reverse'?'rgba(80,255,239,.17)':'rgba(150,21,16,.23)';c.fillRect(0,0,390,h)
  }
  for(let i=0;i<Math.max(1,g.chances);i++){
    c.globalAlpha=g.chances?1:.38
    sprite(1152,478,255,457,14+i*33,hud-25,29,52)
    c.globalAlpha=1
  }
  if(!g.chances)label(c,'0',29,hud,20)
  if(!ready){
    plate(c,276,hud,91,34);label(c,String(g.score).padStart(4,'0'),276,hud,20)
    plate(c,356,hud,38,38);label(c,'Ⅱ',356,hud,18)
  }
  if(ready||over||g.paused){
    if(!ready){c.fillStyle='rgba(24,9,31,.55)';c.fillRect(0,0,390,h)}
    const titleY=ready?Math.max(hud+62,h*.225):h*.39
    label(c,ready?'偷 一 秒':over?'时间耗尽':'时间暂停',195,titleY,ready?49:36)
    label(c,ready?'钟 表 小 镇   ·   最 佳  '+g.best:over?'得分 '+g.score+'   ·   最佳 '+g.best+'   ·   擦身 '+g.close+' 次':'已通过 '+g.passed+' 道机关',195,titleY+43,16)
    plate(c,195,h*.81,202,53,true)
    label(c,ready?'开始冒险':over?'再来一局':'继续冒险',195,h*.81,22)
    label(c,'✦',116,h*.81,17);label(c,'✦',274,h*.81,17)
    if(ready)label(c,'轻触屏幕，让机关倒退一秒',195,h*.88,15)
  }else{
    const hint=g.ttl?g.message:g.spent?'本次已回退':!g.chances?'沙漏已空':g.passed===1?'门会升起，直接通过':g.canTap&&g.gap(g.ghost)>0?'轻触回退一秒':'观察青色残影'
    plate(c,195,h*.84,222,38);label(c,hint,195,h*.84,16,g.canTap?cyan:'#fff0cb')
  }
}
