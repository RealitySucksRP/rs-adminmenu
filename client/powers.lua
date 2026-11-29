RSAdmin.LocalActions = RSAdmin.LocalActions or {}
RSAdmin.Power = RSAdmin.Power or {}
local P=RSAdmin.Power
P.state={
    god=false,invisible=false,superjump=false,fastrun=false,fastswim=false,stamina=false,
    infiniteammo=false,noreload=false,explosiveammo=false,fireammo=false,explosivemelee=false,
    thermal=false,nightvision=false,noragdoll=false,neverwanted=false,ignored=false,policeignore=false,
    meleeboost=false,weaponboost=false,vehiclegod=false
}

local POLICE_DISPATCH_SERVICES = { 1, 2, 4, 6, 7, 8, 9, 10, 13, 14, 15 }
local dispatchOverrideActive = false
local lastDispatchPulseAt = 0
local lastExplosiveAmmoAt = 0

local function setPoliceDispatchEnabled(pid, enabled)
    for _, serviceId in ipairs(POLICE_DISPATCH_SERVICES) do
        EnableDispatchService(serviceId, enabled)
    end
    SetCreateRandomCops(enabled)
    SetCreateRandomCopsNotOnScenarios(enabled)
    SetCreateRandomCopsOnScenarios(enabled)
    SetDispatchCopsForPlayer(pid, enabled)
    SetPoliceRadarBlips(enabled)
end

local function disableDispatchOverride(pid)
    if not dispatchOverrideActive then return end
    dispatchOverrideActive = false
    setPoliceDispatchEnabled(pid, false)
end

local function requirePower() return RSAdmin.Can('developer') or RSAdmin.Can('owner') end
RSAdmin.LocalActions.operatorCoords=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local p=PlayerPedId(); local c=GetEntityCoords(p); local h=GetEntityHeading(p)
    return {ok=true,data={x=c.x,y=c.y,z=c.z,heading=h,text=('vector4(%.2f, %.2f, %.2f, %.2f)'):format(c.x,c.y,c.z,h)}}
end
-- Track actual weapons touched by this power, including addon/catalog weapons
-- and weapons used before the player changed ped models.
local infiniteAmmoWeapons = {}
local function resetWeaponAmmoFlags(ped)
    for affectedPed,weapons in pairs(infiniteAmmoWeapons) do
        if affectedPed==ped or DoesEntityExist(affectedPed) then
            for hash in pairs(weapons) do SetPedInfiniteAmmo(affectedPed,false,hash) end
        end
    end
    infiniteAmmoWeapons = {}
    for _,w in ipairs(Config.Weapons or {}) do local h=joaat(w.name); if HasPedGotWeapon(ped,h,false) then SetPedInfiniteAmmo(ped,false,h) end end
end

RSAdmin.LocalActions.togglePower=function(d)
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local key=tostring(d.key or '')
    if P.state[key]==nil then return {ok=false,error='Unknown power'} end
    P.state[key]=not P.state[key]
    local ped=PlayerPedId(); local pid=PlayerId(); local on=P.state[key]
    if key=='god' then SetPlayerInvincible(pid,on); SetEntityInvincible(ped,on); SetEntityCanBeDamaged(ped,not on); SetEntityProofs(ped,on,on,on,on,on,on,on,on) end
    if key=='invisible' then SetEntityVisible(ped,not on,false); if on then SetEntityAlpha(ped,0,false) else ResetEntityAlpha(ped) end end
    if key=='noreload' then SetPedInfiniteAmmoClip(ped,on) end
    if key=='infiniteammo' and not on then resetWeaponAmmoFlags(ped) end
    if key=='explosiveammo' and on then GetPedLastWeaponImpactCoord(ped); lastExplosiveAmmoAt=GetGameTimer() end
    if key=='thermal' then SetSeethrough(on) end
    if key=='nightvision' then SetNightvision(on) end
    if key=='noragdoll' then SetPedCanRagdoll(ped,not on) end
    if key=='neverwanted' then
        if on then disableDispatchOverride(pid)
        else SetMaxWantedLevel(5) end
    end
    if key=='ignored' then SetEveryoneIgnorePlayer(pid,on) end
    if key=='policeignore' then SetPoliceIgnorePlayer(pid,on) end
    if key=='meleeboost' then SetPlayerMeleeWeaponDamageModifier(pid,on and 8.0 or 1.0) end
    if key=='weaponboost' then SetPlayerWeaponDamageModifier(pid,on and 4.0 or 1.0) end
    if key=='vehiclegod' and not on then local v=GetVehiclePedIsIn(ped,false); if v~=0 then SetEntityInvincible(v,false); SetVehicleTyresCanBurst(v,true); SetVehicleCanBeVisiblyDamaged(v,true) end end
    return {ok=true,state=P.state}
end

RSAdmin.LocalActions.healSelf=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local p=PlayerPedId(); SetEntityHealth(p,GetEntityMaxHealth(p)); SetPedArmour(p,100); ClearPedBloodDamage(p); ResetPedVisibleDamage(p); return {ok=true}
end

RSAdmin.LocalActions.reviveSelf=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local p=PlayerPedId(); local c=GetEntityCoords(p)
    NetworkResurrectLocalPlayer(c.x,c.y,c.z,GetEntityHeading(p),true,false); ClearPedBloodDamage(p); ResetPedVisibleDamage(p); SetEntityHealth(p,GetEntityMaxHealth(p)); SetPedArmour(p,100)
    return {ok=true}
end

RSAdmin.LocalActions.setWanted=function(d)
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local level=math.max(0,math.min(5,math.floor(tonumber(d.level) or 0))); local pid=PlayerId()
    if P.state.neverwanted then P.state.neverwanted=false end
    if level==0 then
        ClearPlayerWantedLevel(pid)
        SetPlayerWantedLevel(pid,0,false)
        SetPlayerWantedLevelNow(pid,false)
        disableDispatchOverride(pid)
    else
        if P.state.policeignore then P.state.policeignore=false end
        if P.state.ignored then P.state.ignored=false end
        SetPoliceIgnorePlayer(pid,false)
        SetEveryoneIgnorePlayer(pid,false)
        dispatchOverrideActive=true
        lastDispatchPulseAt=GetGameTimer()
        setPoliceDispatchEnabled(pid,true)
        SetMaxWantedLevel(5)
        SetPlayerWantedLevel(pid,level,false)
        SetPlayerWantedLevelNow(pid,false)
        SetPlayerWantedLevelNoDrop(pid,level,false)
    end
    return {ok=true,level=level,state=P.state}
end

local function resetPowerEffects()
    local ped=PlayerPedId(); local pid=PlayerId()
    SetPlayerInvincible(pid,false); SetEntityInvincible(ped,false); SetEntityCanBeDamaged(ped,true); SetEntityProofs(ped,false,false,false,false,false,false,false,false); SetEntityVisible(ped,true,false); ResetEntityAlpha(ped)
    SetRunSprintMultiplierForPlayer(pid,1.0); SetSwimMultiplierForPlayer(pid,1.0); SetPedMoveRateOverride(ped,1.0)
    SetPedInfiniteAmmoClip(ped,false); resetWeaponAmmoFlags(ped); SetSeethrough(false); SetNightvision(false); SetPedCanRagdoll(ped,true)
    SetMaxWantedLevel(5); ClearPlayerWantedLevel(pid); SetEveryoneIgnorePlayer(pid,false); SetPoliceIgnorePlayer(pid,false)
    disableDispatchOverride(pid)
    SetPlayerMeleeWeaponDamageModifier(pid,1.0); SetPlayerWeaponDamageModifier(pid,1.0)
    local v=GetVehiclePedIsIn(ped,false)
    if v~=0 then SetEntityInvincible(v,false); SetVehicleTyresCanBurst(v,true); SetVehicleCanBeVisiblyDamaged(v,true) end
end

RSAdmin.LocalActions.fullGod=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    for key in pairs(P.state) do P.state[key]=false end
    for _,key in ipairs({'god','invisible','superjump','fastrun','fastswim','stamina','infiniteammo','noreload','noragdoll','neverwanted','ignored','policeignore','meleeboost','weaponboost','vehiclegod'}) do
        P.state[key]=true
    end
    local ped=PlayerPedId(); local pid=PlayerId()
    disableDispatchOverride(pid)
    SetEntityHealth(ped,GetEntityMaxHealth(ped)); SetPedArmour(ped,100); ClearPedBloodDamage(ped); ResetPedVisibleDamage(ped)
    SetPlayerInvincible(pid,true); SetEntityInvincible(ped,true); SetEntityCanBeDamaged(ped,false); SetEntityProofs(ped,true,true,true,true,true,true,true,true); SetEntityVisible(ped,false,false); SetEntityAlpha(ped,0,false)
    SetPedInfiniteAmmoClip(ped,true); SetPedCanRagdoll(ped,false); SetMaxWantedLevel(0); ClearPlayerWantedLevel(pid)
    SetEveryoneIgnorePlayer(pid,true); SetPoliceIgnorePlayer(pid,true); SetPlayerMeleeWeaponDamageModifier(pid,8.0); SetPlayerWeaponDamageModifier(pid,4.0)
    local v=GetVehiclePedIsIn(ped,false)
    if v~=0 then SetEntityInvincible(v,true); SetVehicleTyresCanBurst(v,false); SetVehicleCanBeVisiblyDamaged(v,false) end
    return {ok=true,state=P.state}
end

RSAdmin.LocalActions.resetAdminState=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    for key in pairs(P.state) do P.state[key]=false end
    resetPowerEffects()
    if RSAdmin.Noclip and RSAdmin.Noclip.Set then RSAdmin.Noclip.Set(false) end
    if RSAdmin.EntityLaser and RSAdmin.EntityLaser.Set then RSAdmin.EntityLaser.Set(false) end
    if RSAdmin.VehicleLab and RSAdmin.VehicleLab.StopRotations then RSAdmin.VehicleLab.StopRotations() end
    if RSAdmin.Pranks and RSAdmin.Pranks.Reset then RSAdmin.Pranks.Reset() end
    if RSAdmin.Spectate and RSAdmin.Spectate.Stop then RSAdmin.Spectate.Stop() end
    RSAdmin.frozen=false
    FreezeEntityPosition(PlayerPedId(),false)
    return {ok=true,state=P.state}
end

RSAdmin.LocalActions.setArmor=function(d)
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local amount=math.max(0,math.min(100,math.floor(tonumber(d.amount) or 100)))
    SetPedArmour(PlayerPedId(),amount)
    return {ok=true,armor=amount}
end

RSAdmin.LocalActions.teleportWaypoint=function()
    if not requirePower() then return {ok=false,error='Permission denied'} end
    local b=GetFirstBlipInfoId(8); if not DoesBlipExist(b) then return {ok=false,error='Set a waypoint first'} end
    local c=GetBlipInfoIdCoord(b); local ped=PlayerPedId()
    for h=1000.0,0.0,-25.0 do SetEntityCoordsNoOffset(ped,c.x,c.y,h,false,false,false); RequestCollisionAtCoord(c.x,c.y,h); Wait(0); local ok,z=GetGroundZFor_3dCoord(c.x,c.y,h,false); if ok then SetEntityCoordsNoOffset(ped,c.x,c.y,z+1.0,false,false,false); return {ok=true} end end
    return {ok=false,error='Could not find ground'}
end

CreateThread(function()
    while true do
        local active=false; local ped=PlayerPedId(); local pid=PlayerId()
        if P.state.god then SetPlayerInvincible(pid,true); SetEntityInvincible(ped,true); SetEntityCanBeDamaged(ped,false); SetEntityProofs(ped,true,true,true,true,true,true,true,true); active=true end
        if P.state.invisible then SetEntityVisible(ped,false,false); SetEntityAlpha(ped,0,false); active=true end
        if P.state.superjump then SetSuperJumpThisFrame(pid); active=true end
        if P.state.fastrun then SetRunSprintMultiplierForPlayer(pid,1.49); SetPedMoveRateOverride(ped,1.49); active=true end
        if P.state.fastswim then SetSwimMultiplierForPlayer(pid,1.49); active=true end
        if P.state.stamina then RestorePlayerStamina(pid,1.0); active=true end
        if P.state.infiniteammo then
            local w=GetSelectedPedWeapon(ped)
            if w and w~=joaat('WEAPON_UNARMED') then
                infiniteAmmoWeapons[ped]=infiniteAmmoWeapons[ped] or {}
                infiniteAmmoWeapons[ped][w]=true
                SetPedInfiniteAmmo(ped,true,w)
            end
            active=true
        end
        if P.state.noreload then SetPedInfiniteAmmoClip(ped,true); active=true end
        if P.state.explosiveammo then
            local weapon=GetSelectedPedWeapon(ped)
            local group=weapon and GetWeapontypeGroup(weapon) or 0
            if weapon and weapon~=joaat('WEAPON_UNARMED')
                and group~=joaat('GROUP_MELEE')
                and group~=joaat('GROUP_UNARMED')
                and group~=joaat('GROUP_THROWN')
                and group~=joaat('GROUP_HEAVY') then
                local hit,hitCoords=GetPedLastWeaponImpactCoord(ped)
                if hit and hitCoords then
                    local now=GetGameTimer()
                    if now-lastExplosiveAmmoAt>=65 then
                        lastExplosiveAmmoAt=now
                        AddOwnedExplosion(ped,hitCoords.x,hitCoords.y,hitCoords.z,2,1.0,true,false,0.45)
                    end
                end
            end
            active=true
        end
        if P.state.fireammo then SetFireAmmoThisFrame(pid); active=true end
        if P.state.explosivemelee then SetExplosiveMeleeThisFrame(pid); active=true end
        if P.state.noragdoll then SetPedCanRagdoll(ped,false); active=true end
        if P.state.neverwanted then ClearPlayerWantedLevel(pid); SetMaxWantedLevel(0); active=true end
        if P.state.ignored then SetEveryoneIgnorePlayer(pid,true); active=true end
        if P.state.policeignore then SetPoliceIgnorePlayer(pid,true); active=true end
        if dispatchOverrideActive then
            if GetPlayerWantedLevel(pid)==0 then
                disableDispatchOverride(pid)
            else
                local now=GetGameTimer()
                if now-lastDispatchPulseAt>=1000 then
                    lastDispatchPulseAt=now
                    SetMaxWantedLevel(5)
                    SetDispatchCopsForPlayer(pid,true)
                end
            end
        end
        if P.state.vehiclegod then local v=GetVehiclePedIsIn(ped,false); if v~=0 then SetEntityInvincible(v,true); SetVehicleTyresCanBurst(v,false); SetVehicleCanBeVisiblyDamaged(v,false) end; active=true end
        Wait(active and 0 or 350)
    end
end)

AddEventHandler('onResourceStop',function(res)
    if res~=GetCurrentResourceName() then return end
    resetPowerEffects()
end)
