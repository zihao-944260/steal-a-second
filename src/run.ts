type Mode = 'ready'|'run'|'reverse'|'retry'|'over'
const rewindSteps=20
class Run {
  mode: Mode='ready'
  paused=false
  chances=3
  passed=0
  close=0
  best=0
  time=0
  delay=0
  travel=0
  lastGate=-Infinity
  spent=false
  minGap=Infinity
  message=''
  ttl=0
  // Local phase history, including the starting sample and 60 previous ticks.
  history:number[]=[]
  get pendulum(){return this.passed%4>=2}
  get needsTap(){return this.passed%4===0||this.passed%4===2||this.passed%7===5}
  get approach(){return Math.max(76,132-Math.floor(this.passed/3)*4)}
  get speed(){return 268/this.approach}
  get distance(){return (this.approach-this.time)*this.speed}
  get phase(){return this.history[60]}
  get ghost(){return this.history[0]}
  get visiblePhase(){
    // Read every third recorded tick, in reverse order.
    return this.mode==='reverse'?this.history[this.delay*3]:this.phase
  }
  get score(){return this.passed*100+this.close*25}
  get period(){return this.passed%3===2?92:120}
  // Height of the shutter or lateral displacement of the pendulum.
  motion(t:number){
    return this.pendulum?Math.sin(t*Math.PI/this.period):.5-.5*Math.cos(t*2*Math.PI/this.period)
  }
  gap(t:number){
    return this.pendulum?Math.abs(this.motion(t))*86-37:this.motion(t)*131-85
  }
  get canTap(){
    return this.mode==='run'&&!this.paused&&!this.spent&&this.chances>0&&(Math.abs(this.distance)>21||this.gap(this.ghost)>0)
  }
  tell(message:string,n=48){this.message=message;this.ttl=n}
  prepare(retry=false){
    this.time=0;this.spent=false;this.minGap=Infinity
    const rescue=retry&&this.chances===0
    const edge=this.passed%5===3&&!rescue
    const offset=edge?(this.pendulum?.31:.18)*this.period-Math.floor(21/this.speed):0
    const target=(this.needsTap&&!rescue?60:0)+offset
    const phase=this.period/2+target-this.approach
    this.history=Array.from({length:61},(_,i)=>phase+i-60)
  }
  start(){
    this.passed=this.close=this.travel=this.ttl=0
    this.lastGate=-Infinity
    this.chances=3;this.paused=false;this.mode='run';this.prepare()
  }
  tap(){
    if(this.paused){this.paused=false;return}
    if(this.mode==='ready'||this.mode==='over'){this.start();return}
    if(this.mode!=='run'||this.spent)return
    if(!this.canTap){this.tell(this.chances?'回退会撞上机关':'沙漏已空',26);return}
    this.spent=true;this.chances--;this.delay=rewindSteps;this.mode='reverse';this.tell('倒退中  ·  −1 秒',rewindSteps)
  }
  tick(){
    if(this.paused||this.mode==='ready'||this.mode==='over')return
    if(this.ttl>0)this.ttl--
    if(this.mode==='reverse'){
      if(--this.delay===0){
        const dest=this.ghost
        this.history=this.history.map((_,i)=>dest-60+i)
        this.mode='run'
        this.tell('已回到一秒前',24)
      }
      return
    }
    if(this.mode==='retry'){
      if(--this.delay===0){this.prepare(true);this.mode='run'}
      return
    }
    this.travel+=this.speed;this.time++
    this.history.push(this.phase+1);this.history.shift()
    if(Math.abs(this.distance)<=21){
      this.minGap=Math.min(this.minGap,this.gap(this.phase))
      if(this.minGap<=0){
        if(!this.chances){this.mode='over';return}
        if(!this.spent)this.chances--
        this.mode='retry';this.delay=48;this.tell('时间碎裂 · 再试一次')
        return
      }
    }
    if(this.distance < -21){
      const near=this.minGap<=13
      const bonus=near&&this.chances+Number(this.spent)<5
      this.chances=Math.min(5,this.chances+Number(this.spent)+Number(near))
      this.lastGate=this.travel+this.distance
      this.close+=Number(near);this.passed++
      this.best=Math.max(this.best,this.score)
      this.tell(near?'擦身而过'+(bonus?'  +1':''):this.spent?'沙漏已返还':'安全通过')
      this.prepare()
    }
  }
}
