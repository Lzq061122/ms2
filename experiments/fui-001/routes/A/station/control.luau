type Line = {value: number, status: string, effect: string, bus: string, other: string}
type Bench = {vm: ViewModel?, active: number, plate: number, elapsed: number, auto: boolean}
local rows: {Line} = {
-- FIXTURE_ROWS
}
local keys = {"A","B","C","D"}
local function sync(self: Bench)
    local vm=self.vm
    if vm == nil then return end
    local row=rows[self.active]
    local labels: {[string]: string} = {level=tostring(row.value).."%",health=string.upper(row.status),effect=row.effect,bus=row.bus,other=row.other,caseLabel=(if self.auto then "Cycle " else "Fixture ")..keys[self.active]}
    for key,value in labels do
        local prop=vm:getString(key)
        if prop then prop.value=value end
    end
    local vars: {[string]: number} = {bar=row.value*4.72,cursor=537+(self.active-1)*157,tab=({47,264,455})[self.plate],limitedArmor=if self.plate==2 and row.status=="limited" then 1 else 0,failedArmor=if self.plate==2 and row.status=="failed" then 1 else 0,limited=if self.plate==3 and row.status=="limited" then 1 else 0,failed=if self.plate==3 and row.status=="failed" then 1 else 0}
    for key,value in vars do
        local prop=vm:getNumber(key)
        if prop then prop.value=value end
    end
    for i,name in {"arm","armor","structure"} do
        local prop=vm:getNumber(name)
        if prop then prop.value=if self.plate==i then 1 else 0 end
    end
end
local function init(self: Bench, context: Context): boolean
    self.vm=context:viewModel()
    sync(self)
    return true
end
local function pointerDown(self: Bench,e: PointerEvent)
    local x,y=e.position.x,e.position.y
    if y>=875 and y<=1000 then
        if x>=532 then
            self.active=math.clamp(1+math.floor((x-532)/157),1,4)
            self.auto=false
        elseif x<388 then
            self.auto=not self.auto
            self.elapsed=0
        end
    elseif y>=755 and y<=845 and x>=33 and x<699 then
        self.plate=if x<257 then 1 elseif x<454 then 2 else 3
    elseif x<699 and y>245 and y<747 then
        self.plate=self.plate%3+1
    end
    sync(self)
end
local function advance(self: Bench,dt: number): boolean
    if self.auto then
        self.elapsed+=dt
        if self.elapsed>=3.8 then
            self.elapsed-=3.8
            self.active=self.active%4+1
            sync(self)
        end
    end
    return self.auto
end
return function(context: Context): Layout<Bench>
    return {vm=nil,active=1,plate=1,elapsed=0,auto=false,init=init,pointerDown=pointerDown,advance=advance}
end


