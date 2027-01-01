-- Optional FX. A sustained pull followed by deceleration approximates lift-off.
local previous, speed, pulling, pending, wait, count = nil, 0, 0, 0, 0, 0
local function reset(car,v)
    previous,speed,pulling,pending,wait,count=car,v,0,0,0,0
end
local function updateEffects()
    local call=vise.native.call
    local dt=call("MISC::GET_FRAME_TIME","->f32")
    local ped=call("PLAYER::PLAYER_PED_ID","->h")
    local car=call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",ped,false)
    if not car or car==0 or dt<=0 or dt>0.15 then reset(nil,0) return end
    local hash=call("ENTITY::GET_ENTITY_MODEL","h->u64",car)
    local fx=effects["0x"..string.upper(string.sub(hash,3))]
    if not fx then reset(nil,0) return end
    local v=call("ENTITY::GET_ENTITY_SPEED","h->f32",car)
    if car~=previous then
        reset(car,v)
        if fx.start and v<1 then vise.audio.play(fx.start) end
        return
    end
    local accel=(v-speed)/dt
    speed=v
    wait=math.max(0,wait-dt)
    if v<10 or wait>0 or math.abs(accel)>28 then pulling,pending=0,0 return end
    if accel>0.7 then
        pulling=math.min(1,pulling+dt)
        pending=0
    elseif pulling>0.37 and accel< -0.24 then
        pending=pending+dt
        if pending>0.23 then
            local choices={}
            for _,key in ipairs({"pop1","pop2","pop3"}) do
                if fx[key] then table.insert(choices,fx[key]) end
            end
            pulling,pending,wait=0,0,1.1
            if fx.turbo then vise.audio.play(fx.turbo) end
            if #choices>0 then
                vise.audio.play(choices[1+count%#choices])
                count=count+1
            end
        end
    else
        pending=0
        pulling=math.max(0,pulling-dt)
    end
end
if type(vise.audio.play)=="function" then
    local enabled=true
    vise.on_tick(function()
        if enabled then
            local ok=pcall(updateEffects)
            if not ok then
                enabled=false
                vise.log("Hazey: optional effects unavailable in this VISE build")
            end
        end
    end)
end

