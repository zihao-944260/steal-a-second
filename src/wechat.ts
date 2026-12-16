declare const wx:any
function launch(){
  const canvas=wx.createCanvas()
  const info=wx.getWindowInfo?wx.getWindowInfo():wx.getSystemInfoSync()
  const scale=390/info.windowWidth
  const height=info.windowHeight*scale
  const ratio=Math.min(2,info.pixelRatio)/scale
  canvas.width=Math.round(390*ratio)
  canvas.height=Math.round(height*ratio)
  const c=canvas.getContext('2d')
  c.scale(ratio,ratio)
  const hud=Math.max(38,(wx.getMenuButtonBoundingClientRect?.().bottom||60)*scale+30)
  const game=new Run()
  game.prepare()
  const key='steal.best.v1'
  try{const value=Number(wx.getStorageSync(key));if(Number.isSafeInteger(value)&&value>0)game.best=value}catch{}
  let saved=game.best
  const art:Record<string,HTMLImageElement>={}
  let loaded=0,failed=false
  for(const file of ['town.jpg','sheet.png','bridge.png','runner.png']){
    const img=wx.createImage()
    art[file]=img
    img.onload=()=>loaded++
    img.onerror=()=>failed=true
    img.src='art/'+file
  }
  let last=0,elapsed=0,hidden=false
  wx.onHide(()=>{hidden=true;if(game.mode!=='ready'&&game.mode!=='over')game.paused=true})
  wx.onShow(()=>{hidden=false;last=elapsed=0})
  wx.onTouchStart((e:any)=>{
    if(hidden||loaded!==4||e.touches.length!==1)return
    const {clientX,clientY}=e.touches[0]
    const x=clientX*scale,y=clientY*scale
    if(game.paused||game.mode==='over'||game.mode==='ready'){
      if(Math.abs(x-195)<106&&Math.abs(y-height*.81)<31)game.tap()
    }else if(x>332&&Math.abs(y-hud)<30)game.paused=true
    else game.tap()
  })
  function frame(now:number){
    requestAnimationFrame(frame)
    if(hidden)return
    if(loaded<4){
      c.fillStyle='#20162b';c.fillRect(0,0,390,height)
      label(c,failed?'素材加载失败，请重新启动':'钟表小镇 · 加载中',195,height/2,18)
      return
    }
    now=now||Date.now()
    elapsed+=last?Math.min(100,now-last):0;last=now
    while(elapsed>=1000/60){game.tick();elapsed-=1000/60}
    if(saved!==game.best){
      saved=game.best
      try{wx.setStorageSync(key,saved)}catch{}
    }
    draw(c,game,height,hud,art['town.jpg'],art['sheet.png'],art['bridge.png'],art['runner.png'])
  }
  requestAnimationFrame(frame)
}
launch()
