const test=require('node:test')
const assert=require('node:assert/strict')
const vm=require('node:vm')
const code=require('node:fs').readFileSync('minigame/game.js','utf8')
const Run=vm.runInNewContext(code.replace(/launch\(\);\s*$/,'Run'))
function until(g,p){
  for(let n=0;n<300&&!p();n++)g.tick()
  assert.ok(p(),JSON.stringify([g.passed,g.time,g.mode,g.chances]))
}
test('逐关验证门和摆锤的可达性与奖励上限',()=>{
 const g=new Run();g.start()
 for(let n=0;n<160;n++){
   if(g.needsTap){
     until(g,()=>g.canTap&&g.distance<85)
     const before=g.phase,d=g.distance,count=g.chances
     g.tap();g.tap()
     assert.equal(g.chances,count-1)
     until(g,()=>g.mode==='run')
     assert.equal(g.distance,d);assert.ok(Math.abs(before-g.phase-60)<1e-6)
   }
   until(g,()=>g.passed===n+1)
   assert.equal(g.chances,Math.min(5,3+g.close))
 }
 assert.ok(g.close>0)
})
test('零机会重试可通过，零机会再次撞击结束',()=>{
 const g=new Run();g.start();g.chances=1
 until(g,()=>g.mode==='retry');assert.equal(g.chances,0)
 until(g,()=>g.passed===1);assert.equal(g.chances,0)
 until(g,()=>g.passed===2);until(g,()=>g.mode==='over')
})
test('误点后撞击不重复扣费，暂停不会推进',()=>{
 const g=new Run();g.start();g.passed=1;g.prepare()
 until(g,()=>g.canTap);g.tap();const remaining=g.delay;g.paused=true
 for(let i=0;i<60;i++)g.tick()
 assert.equal(g.delay,remaining);g.tap()
 until(g,()=>g.mode==='retry');assert.equal(g.chances,2)
})
test('前方机关即使残影挡路，也能回到点击前60帧的实际位置',()=>{
 for(const passed of [0,2]){
   const g=new Run();g.start();g.passed=passed;g.prepare()
   const seen=[]
   for(let i=0;i<80;i++){seen.push(g.motion(g.visiblePhase));g.tick()}
   assert.ok(g.distance>21)
   if(!passed)assert.ok(g.gap(g.ghost)<0)
   const travel=g.travel
   g.tap()
   assert.equal(g.mode,'reverse')
   let index=80
   while(g.mode==='reverse'){
     g.tick();index-=3
     assert.equal(g.travel,travel)
     assert.ok(Math.abs(g.motion(g.visiblePhase)-seen[index])<1e-7)
   }
   assert.equal(index,20)
   g.tick()
   assert.ok(Math.abs(g.motion(g.visiblePhase)-seen[21])<1e-7)
 }
})
test('左右脚在各自支撑期相对桥面保持静止',()=>{
 const {runStride,ISO}=vm.runInNewContext(code.replace(/launch\(\);\s*$/,'({runStride,ISO})'))
 let contacts={left:0,right:0}
 for(const side of Object.keys(contacts)){
   let anchor
   for(let i=0;i<160;i++){
     const step=runStride(i)[side]
     if(step.height>0){anchor=undefined;continue}
     const stone=i*ISO.scale+step.along
     if(anchor===undefined){anchor=stone;contacts[side]++}
     assert.ok(Math.abs(anchor-stone)<1e-7)
   }
   assert.ok(contacts[side]>=2)
 }
})
test('微信触摸入口能从画面上部触发回退，暂停键不消耗机会',()=>{
 let touch,frame,game
 const ctx=new Proxy({},{get:()=>()=>ctx})
 const wx={
   createCanvas:()=>({getContext:()=>ctx}),
   getWindowInfo:()=>({windowWidth:390,windowHeight:844,pixelRatio:2}),
   createImage:()=>({width:900,height:300,set src(path){this.onload()}}),
   onHide(){},onShow(){},onTouchStart(handler){touch=handler}
 }
 vm.runInNewContext(code.replace('new Run()', 'capture(new Run())'),{
   wx,requestAnimationFrame:f=>frame=f,capture:g=>game=g
 })
 const hit=(clientX,clientY)=>touch({touches:[{clientX,clientY}]})
 hit(195,684)
 for(let i=0;i<80;i++)frame(1000+i*1000/60)
 hit(350,90);assert.equal(game.paused,true);assert.equal(game.chances,3)
 hit(195,684)
 const target=game.ghost
 hit(120,95);assert.equal(game.mode,'reverse')
 for(let i=80;i<100;i++)frame(1000+i*1000/60)
 assert.equal(game.chances,2)
 assert.ok(Math.abs(game.visiblePhase-target)<=3)
})
test('完整步态中两侧支撑腿都能伸展，前摆手臂配合对侧脚',()=>{
 const {runStride,cycleLength,ISO}=vm.runInNewContext(code.replace(/launch\(\);\s*$/,'({runStride,cycleLength,ISO})'))
 const frames=Array.from({length:120},(_,i)=>runStride(i*cycleLength/(120*ISO.scale)))
 for(const side of ['left','right']){
   const contact=frames.filter(f=>f[side].height===0)
   const angles=contact.map(f=>{
     const leg=f[side]
     const x=-leg.knee/.8,y=-leg.down
     const u=(leg.along-leg.knee)/.8,v=f.hip-5-leg.down
     return Math.acos(Math.max(-1,Math.min(1,(x*u+y*v)/(Math.hypot(x,y)*Math.hypot(u,v)))))*180/Math.PI
   })
   assert.ok(Math.max(...angles)>165)
   assert.ok(Math.min(...angles)>120)
   const reach=frames.reduce((a,b)=>a[side].along>b[side].along?a:b)
   assert.ok(side==='left'?reach.near.hand>reach.far.hand:reach.far.hand>reach.near.hand)
 }
})
