type Console = {vm: ViewModel?, state: number, selected: number, layer: string, page: string, boot: number, auto: boolean, clock: number, scan: number}
local cases={"A","B","C","D"}
local rows: any=--!STATES
local alertModes: any=--!ALERT_MODES
local names: {string}=--!NAMES
local parts: {string}=--!PARTS
local maps: any=--!MAPS
local plate: {number}=--!BODY
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local function num(self: Console,name: string,value: number)
    local vm=self.vm
    if vm then local p=vm:getNumber(name); if p then p.value=value end end
end
local function txt(self: Console,name: string,value: string)
    local vm=self.vm
    if vm then local p=vm:getString(name); if p then p.value=value end end
end
local function flag(self: Console,name: string,active: boolean)
    num(self,name,if active then 1 else 0)
end
local function sync(self: Console)
    local st=cases[self.state]
    local row=rows[st]
    local selected=parts[self.selected]
    local part=row.parts[selected]
    local alerts={}
    local failure=false
    txt(self,"partName",names[self.selected])
    txt(self,"value",tostring(part.value).."%")
    txt(self,"effect",part.effect)
    txt(self,"pageName",if self.page=="status" then "AIRFRAME INSPECTION" else "TACTICAL NETWORK")
    txt(self,"autoText",if self.auto then "AUTO  /  ON" else "AUTO  /  OFF")
    txt(self,"plateName",({front="ANTERIOR",frame="STRUCTURE STUDY",side="LATERAL",back="POSTERIOR"})[self.layer])
    for _,key in {"energy","temp","propellant"} do
        txt(self,key,tostring(row[key])..(if key=="temp" then "°C" else "%"))
        num(self,key.."Bar",math.clamp(row[key],0,100)*1.81)
    end
    for index,id in parts do
        local p=row.parts[id]
        flag(self,"sel_"..id,index==self.selected)
        if index>=9 then txt(self,"st_"..id,if p.status=="ok" then "OK" elseif p.status=="limited" then "LIM" else "FAIL") end
        if index>=12 then
            txt(self,"lv_"..id,tostring(p.value).."%")
            flag(self,"fault_"..id,p.status=="failed")
        end
        if p.status~="ok" then table.insert(alerts,string.upper(names[index])) end
        if p.status=="failed" then failure=true end
        for _,view in {"front","frame"} do
            flag(self,view.."_"..id.."_pick",self.layer==view and self.selected==index and p.status=="ok")
            for _,mode in alertModes[id] do
                flag(self,view.."_"..id.."_"..mode,self.layer==view and p.status==mode)
                flag(self,"condition_"..id.."_"..mode,p.status==mode)
            end
        end
    end
    txt(self,"banner",if #alerts==0 then "ALL SYSTEMS ONLINE" else (if failure then "FAULT  /  " else "CAUTION  /  ")..table.concat(alerts,"  +  "))
    flag(self,"normalLamp",#alerts==0)
    flag(self,"warn",#alerts>0 and not failure)
    flag(self,"fail",failure)
    flag(self,"partWarn",part.status=="limited")
    flag(self,"partFail",part.status=="failed")
    num(self,"returnBar",part.value*4)
    for _,v in {"front","frame","side","back"} do flag(self,v.."On",self.layer==v) end
    for _,v in {"status","tactical"} do
        flag(self,v.."On",self.page==v)
        flag(self,v.."Tab",self.page==v)
    end
    for _,v in cases do flag(self,"case"..v,st==v) end
    flag(self,"bootOn",self.boot<2.4)
end
local function init(self: Console,context: Context): boolean
    self.vm=context:viewModel()
    sync(self)
    return true
end
local function identify(self: Console,x: number,y: number): number
    if self.layer~="front" and self.layer~="frame" then return 0 end
    local u=math.floor((x-plate[1])*720/plate[3])
    local v=math.floor((y-plate[2])*840/plate[4])
    if u<0 or u>=720 or v<0 or v>=840 then return 0 end
    local row=maps[self.layer][v+1]
    for k=1,#row,3 do
        local hi=string.find(alphabet,string.sub(row,k,k),1,true)
        local lo=string.find(alphabet,string.sub(row,k+1,k+1),1,true)
        if hi and lo and u<(hi-1)*64+lo-1 then return string.byte(row,k+2)-97 end
    end
    return 0
end
local function pointerDown(self: Console,e: PointerEvent)
    local x,y=e.position.x,e.position.y
    if self.boot<2.4 then self.boot=2.4;sync(self);return end
    if y>=28 and y<=85 and x>=880 and x<=1225 then
        self.page=if x<1050 then "status" else "tactical"
    elseif y>=934 and y<998 then
        if x>=145 and x<414 then
            self.state=math.clamp(1+math.floor((x-145)/68),1,4)
            self.auto=false;self.clock=0
        elseif x>=435 and x<608 then self.auto=not self.auto;self.clock=0
        elseif x>=1089 and x<=1249 then self.boot=0;self.auto=false;self.state=1;self.page="status" end
    elseif y>=819 and y<=902 then
        if x>=32 and x<631 then self.selected=9+math.floor((x-32)/201)
        elseif x>=655 and x<1250 then self.selected=12+math.floor((x-655)/100) end
    elseif self.page=="status" then
        if x>=32 and x<195 and y>=217 and y<666 then
            self.selected=math.clamp(1+math.floor((y-217)/56),1,8)
        elseif x>=213 and x<768 and y>=718 and y<=765 then
            self.layer=({"front","frame","side","back"})[math.clamp(1+math.floor((x-213)/140),1,4)]
        else
            local id=identify(self,x,y)
            if id>0 then self.selected=id end
        end
    elseif x>=795 and x<=1248 and y>=254 and y<705 then
        self.selected=math.clamp(12+math.floor((y-254)/75),12,17)
    else
        for i=0,5 do
            local a=i*math.pi/3-.8
            local xx=400+math.cos(a)*(130+i%3*22)
            local yy=463+math.sin(a)*(130+i%3*22)
            if (x-xx)^2+(y-yy)^2<26^2 then self.selected=12+i end
        end
    end
    sync(self)
end
local function advance(self: Console,dt: number): boolean
    if self.boot<2.4 then
        self.boot=math.min(2.4,self.boot+dt)
        local f=self.boot/2.4
        num(self,"bootBar",474*f)
        txt(self,"bootPercent",string.format("%02d%%",math.floor(f*100)))
        txt(self,"bootName",({"DISPLAY BUS","OPTICAL PLATES","INPUT MATRIX","TELEMETRY READY"})[math.clamp(math.floor(f*4)+1,1,4)])
        if self.boot>=2.4 then sync(self) end
        return true
    end
    if self.auto then
        self.clock+=dt
        if self.clock>=4 then self.clock-=4;self.state=self.state%4+1;sync(self) end
    end
    if self.page=="tactical" then
        self.scan=(self.scan+dt*.7)%(2*math.pi)
        num(self,"sweep",self.scan)
    end
    return self.auto or self.page=="tactical"
end
return function(context: Context): Layout<Console>
    return {vm=nil,state=1,selected=4,layer="front",page="status",boot=0,auto=false,clock=0,scan=0,init=init,pointerDown=pointerDown,advance=advance}
end
