-- Client-only hurricane gust-front visuals (bounded, no spawned entities).
-- Wind is directional, unlike the spinning tornado funnel.
local H={gen=0,fx={},count=0}
local function clear()
    H.gen=H.gen+1
    for _,row in ipairs(H.fx) do
        if row.handle and row.handle~=0 then pcall(StopParticleFxLooped,row.handle,false) end
    end
    H.fx={};H.count=0
end
RSAdmin.RegisterServerEvent('rs-admin:client:disaster',function(d)
    if source~=65535 then return end
    clear()
    if type(d)~='table' or d.name~='hurricane' then return end
    local token=H.gen
    CreateThread(function()
        RequestNamedPtfxAsset('core')
        local limit=GetGameTimer()+4000
        while token==H.gen and not HasNamedPtfxAssetLoaded('core') and GetGameTimer()<limit do Wait(0) end
        if token~=H.gen or not HasNamedPtfxAssetLoaded('core') then return end
        local began=GetGameTimer()
        local duration=math.max(4000,(tonumber(d.seconds) or 30)*1000)
        local lastPuff=0
        local nextAttempt=0
        while token==H.gen and GetGameTimer()-began<duration do
            local now=GetGameTimer()
            local age=(tonumber(d.elapsed) or 0)+(now-began)/1000
            local gust=RSAdmin.StormGust(d,age)
            local viewer=GetEntityCoords(PlayerPedId())
            local points={}
            for i=1,3 do
                local along=8+i*7
                local side=(i-2)*9
                points[i]={x=viewer.x+gust.x*along-gust.y*side,
                           y=viewer.y+gust.y*along+gust.x*side,
                           z=viewer.z+.25+i*.12}
            end
            if #H.fx==0 and now>=nextAttempt then
                nextAttempt=now+2400
                for i,pt in ipairs(points) do
                    UseParticleFxAssetNextCall('core')
                    local h=StartParticleFxLoopedAtCoord('env_wind_debris',pt.x,pt.y,pt.z,
                         0.0,0.0,gust.heading,1.45,false,false,false,false)
                    if h and h~=0 then H.fx[#H.fx+1]={handle=h,x=pt.x,y=pt.y,z=pt.z,index=i} end
                end
                H.count=#H.fx
            end
            for _,row in ipairs(H.fx) do
                local pt=points[row.index]
                if pt then
                    SetParticleFxLoopedOffsets(row.handle,
                        pt.x-row.x,pt.y-row.y,pt.z-row.z,0.0,0.0,gust.heading)
                end
            end
            -- Fallback gust dust puff remains visible even where looped debris is subtle.
            if now-lastPuff>1700 then
                lastPuff=now
                UseParticleFxAssetNextCall('core')
                local pt=points[2]
                StartParticleFxNonLoopedAtCoord('env_dust_devil_urban_lrg',
                    pt.x,pt.y,pt.z,0.0,0.0,gust.heading,.6,false,false,false)
            end
            Wait(220)
        end
        if token==H.gen then clear() end
    end)
end)
RSAdmin.RegisterServerEvent('rs-admin:client:disasterStop',function() if source==65535 then clear() end end)
AddEventHandler('onResourceStop',function(r) if r==GetCurrentResourceName() then clear() end end)
RSAdmin.HurricaneFxStats=function() return {particles=H.count} end
