// One full left/right cycle in projected bridge pixels. During stance
// the contact point moves exactly as far as its paving stone.
const cycleLength=60
const stance=.34
const legLength=40
const foreshorten=.8
function runStride(travel:number){
  const phase=(travel*ISO.scale/cycleLength)%1
  const wave=phase*Math.PI*2
  // Lowest hip shortly after landing. Full extension on toe-off.
  const lift=2.1*(1-Math.cos(2*wave-1.48))
  const hip=41.7+lift
  function step(offset:number){
    const t=(phase+offset)%1
    const u=Math.max(0,(t-stance)/(1-stance))
    const swing=Math.sin(Math.PI*u)
    const along=t<=stance?(stance/2-t)*cycleLength:
      (u-.5)*stance*cycleLength-9.55*Math.sin(Math.PI*2*u)
    const height=swing*(14+9*Math.cos(Math.PI*u))
    // Solve in the sagittal plane. Only then project both segments onto
    // the bridge axes, so a forward step does not shorten the femur.
    const dx=along/foreshorten,dy=hip-5-height
    const reach=Math.hypot(dx,dy)
    const bend=Math.sqrt(Math.max(0,legLength**2-reach**2))/2
    const knee=(dx/2+bend*dy/reach)*foreshorten
    const down=dy/2-bend*dx/reach
    return {along,height,knee,down}
  }
  const left=step(0),right=step(.5)
  const drive=Math.sin(wave+Math.PI*.65)
  function arm(side:number){
    // The right hand leads when the left foot extends. The elbow
    // trails the wrist on the forward swing and opens on the backswing.
    const swing=drive*side
    const upper=-.38+.92*swing
    const lower=upper+1.59+.18*swing
    const elbow=15*foreshorten*Math.sin(upper)
    const drop=15*Math.cos(upper)
    return {elbow,drop,hand:elbow+14*foreshorten*Math.sin(lower),wrist:drop+14*Math.cos(lower)}
  }
  return {left,right,lift,hip,drive,wave,far:arm(-1),near:arm(1)}
}

function drawRunner(c:CanvasRenderingContext2D,img:HTMLImageElement,
                    foot:{x:number,y:number},pose:ReturnType<typeof runStride>){
  c.save()
  c.translate(foot.x,foot.y)
  const hipY=-pose.hip
  const ink='#311c1c'
  function segment(x:number,y:number,x2:number,y2:number,width:number,color:string){
    c.lineWidth=width;c.strokeStyle=color
    c.beginPath();c.moveTo(x,y);c.lineTo(x2,y2);c.stroke()
  }
  c.lineCap='round'
  function leg(side:number,step:typeof pose.left){
    const hx=side*5,hy=hipY+hx*ISO.slope
    const ax=hx+step.along,ay=(hx-step.along)*ISO.slope-step.height-5
    const kx=hx+step.knee,ky=hy+step.down-step.knee*ISO.slope
    const near=side>0
    segment(kx,ky,ax,ay,8,ink)
    segment(kx,ky,ax,ay,6,near?'#cc885c':'#996043')
    // Map the original trouser fabric onto the hip-to-knee segment.
    const thigh=Math.hypot(kx-hx,ky-hy)
    c.save();c.translate(hx,hy)
    c.rotate(Math.atan2(ky-hy,kx-hx)-Math.PI/2)
    segment(0,0,0,thigh,12,ink)
    c.beginPath();c.moveTo(-6,-2);c.lineTo(6,-2);c.lineTo(5,thigh+3)
    c.lineTo(-5,thigh+3);c.closePath();c.clip()
    c.transform(1,0,.34,1,0,0)
    c.drawImage(img,120,176,57,40,-15,-2,20,thigh+6)
    c.restore()
    segment(kx,ky,kx+(ax-kx)*.22,ky+(ay-ky)*.22,9,near?'#513329':'#38231f')
    segment(ax,ay,ax+(kx-ax)*.42,ay+(ky-ay)*.42,8,ink)
    segment(ax,ay,ax+(kx-ax)*.38,ay+(ky-ay)*.38,6,'#79482a')
    c.save();c.translate(ax,ay)
    c.rotate(Math.min(1,step.height/14)*(.72-.5*Math.tanh(step.along/6)))
    c.beginPath();c.moveTo(-4,-4);c.lineTo(2,-3);c.lineTo(6,-9)
    c.lineTo(12,-10);c.lineTo(12,1);c.lineTo(-4,7);c.closePath();c.clip()
    c.drawImage(img,202,170,46,45,-4,-10,16,16)
    c.restore()
  }
  function arm(side:number,joint:typeof pose.near){
    const near=side>0
    const shoulder=3+side*9.5+side*pose.drive*2
    const sy=hipY-23+side*4-side*pose.drive
    const ex=shoulder+joint.elbow,ey=sy+joint.drop-joint.elbow*ISO.slope
    const wx=shoulder+joint.hand,wy=sy+joint.wrist-joint.hand*ISO.slope
    segment(shoulder,sy,ex,ey,10,ink)
    segment(shoulder,sy,ex,ey,8.5,near?'#dbc09a':'#b59171')
    segment(shoulder-1,sy-1,ex-1,ey-1,3,near?'#ffebcb':'#e0be96')
    // Use the sleeve folds from the painted character between shoulder and elbow.
    c.save();c.translate(shoulder,sy)
    c.rotate(Math.atan2(ey-sy,ex-shoulder)-Math.PI/2)
    const length=Math.hypot(ex-shoulder,ey-sy)
    c.beginPath();c.rect(-4.5,-2,9,length+3);c.clip()
    c.drawImage(img,120,85,26,21,-5,-2,10,length+3)
    c.restore()
    segment(ex,ey,wx,wy,6,ink)
    segment(ex,ey,wx,wy,4.6,near?'#edb27f':'#bd8054')
    segment(ex,ey,ex+(wx-ex)*.21,ey+(wy-ey)*.21,8,ink)
    segment(ex,ey,ex+(wx-ex)*.21,ey+(wy-ey)*.21,7,'#d5ad82')
    segment(ex-.7,ey-.7,ex+(wx-ex)*.18,ey+(wy-ey)*.18,4,'#f1d9ae')
    segment(wx,wy,wx+(ex-wx)*.38,wy+(ey-wy)*.38,7,'#502b1d')
    c.save();c.translate(wx,wy)
    c.rotate(Math.atan2(wy-ey,wx-ex)+Math.PI/2)
    c.drawImage(img,231,68,24,29,-5,-6,10,12)
    c.restore()
  }
  arm(-1,pose.far)
  leg(-1,pose.left)
  leg(1,pose.right)
  c.save()
  c.translate(0,hipY)
  c.rotate(-.14+.035*pose.drive)
  c.scale(.355,.355);c.translate(-165,-164)
  function part(poly:number[],px:number,py:number,rotation:number){
    c.save();c.translate(px,py);c.rotate(rotation);c.translate(-px,-py)
    c.beginPath();c.moveTo(poly[0],poly[1])
    for(let i=2;i<poly.length;i+=2)c.lineTo(poly[i],poly[i+1])
    c.closePath();c.clip()
    c.drawImage(img,0,0,img.width/3,img.height,0,0,300,300)
    c.restore()
  }
  part([134,0,270,0,232,63,218,71,204,104,195,140,184,176,166,184,129,179,120,164,146,114,151,82],165,164,0)
  c.restore()
  arm(1,pose.near)
  c.save();c.translate(0,hipY);c.rotate(-.14+.035*pose.drive)
  c.scale(.355,.355);c.translate(-165,-164)
  part([0,143,94,139,142,102,175,86,205,88,138,140,112,204,0,238],166,100,.09*Math.sin(pose.wave*2))
  c.restore()
  c.restore()
}
