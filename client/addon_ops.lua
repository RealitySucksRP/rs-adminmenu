-- ============================================================================
-- RS AdminMenu v0.15.15 — Isolated Ops Add-On Module (Client)
-- Adds Hard Rescue, Lag Hunter Profiler, Orphan Sweeper, and Return Stack
-- without touching core client/main.lua logic.
-- ============================================================================
local breadcrumbStack = {}
local MAX_BREADCRUMBS = 8

local function pushBreadcrumb(label)
    local ped = PlayerPedId()
    if not ped or ped == 0 or not DoesEntityExist(ped) then return end
    local c = GetEntityCoords(ped)
    local h = GetEntityHeading(ped)
    table.insert(breadcrumbStack, 1, { x = c.x, y = c.y, z = c.z, w = h, label = label or 'Saved spot' })
    while #breadcrumbStack > MAX_BREADCRUMBS do
        table.remove(breadcrumbStack)
    end
end

local function sampleLagHunter(radius)
    radius = math.min(250.0, math.max(25.0, tonumber(radius) or 150.0))
    local ped = PlayerPedId()
    local origin = GetEntityCoords(ped)
    local rSq = radius * radius

    local function countPool(poolName, checkOrphan)
        local total, near, orphans = 0, 0, 0
        local list = GetGamePool and GetGamePool(poolName) or {}
        total = #list
        for _, ent in ipairs(list) do
            if DoesEntityExist(ent) then
                local c = GetEntityCoords(ent)
                local dx, dy, dz = c.x - origin.x, c.y - origin.y, c.z - origin.z
                if (dx * dx + dy * dy + dz * dz) <= rSq then
                    near = near + 1
                    if checkOrphan and IsEntityAttached(ent) and not NetworkGetEntityIsNetworked(ent) then
                        orphans = orphans + 1
                    end
                end
            end
        end
        return total, near, orphans
    end

    local pTot, pNear = countPool('CPed', false)
    local vTot, vNear = countPool('CVehicle', false)
    local oTot, oNear, oOrphan = countPool('CObject', true)
    return {
        radius = radius,
        peds = { total = pTot, near = pNear },
        vehicles = { total = vTot, near = vNear },
        objects = { total = oTot, near = oNear, orphans = oOrphan },
        breadcrumbs = #breadcrumbStack,
    }
end

RegisterNetEvent('rs-admin:addon:hardRescue', function(info)
    local ped = PlayerPedId()
    if ped and ped ~= 0 and DoesEntityExist(ped) then
        if IsEntityAttached(ped) then DetachEntity(ped, true, true) end
        FreezeEntityPosition(ped, false)
        SetEntityCollision(ped, true, true)
        SetEntityVisible(ped, true, false)
        SetEntityInvincible(ped, false)
        SetPlayerInvincible(PlayerId(), false)
        SetPedCanRagdoll(ped, true)
        SetEntityVelocity(ped, 0.0, 0.0, 0.0)
        ClearPedTasksImmediately(ped)
        -- Detach & delete any local un-networked attached props stuck on ped
        local objs = GetGamePool and GetGamePool('CObject') or {}
        for _, obj in ipairs(objs) do
            if DoesEntityExist(obj) and IsEntityAttachedToEntity(obj, ped) and not NetworkGetEntityIsNetworked(obj) then
                DetachEntity(obj, true, false)
                DeleteEntity(obj)
            end
        end
    end
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    local by = type(info) == 'table' and info.by or 'Staff'
    local extra = (type(info) == 'table' and info.resetBucket) and ' (Routing Bucket reset to 0)' or ''
    TriggerEvent('chat:addMessage', { args = { 'RS Admin', ('Hard rescue applied by %s%s.'):format(by, extra) } })
end)

RegisterNetEvent('rs-admin:addon:sweepOrphans', function(radius)
    radius = math.min(250.0, math.max(15.0, tonumber(radius) or 120.0))
    local ped = PlayerPedId()
    local origin = GetEntityCoords(ped)
    local rSq = radius * radius
    local removed = 0
    local objs = GetGamePool and GetGamePool('CObject') or {}
    for _, obj in ipairs(objs) do
        if DoesEntityExist(obj) and not NetworkGetEntityIsNetworked(obj) then
            local c = GetEntityCoords(obj)
            local dx, dy, dz = c.x - origin.x, c.y - origin.y, c.z - origin.z
            if (dx * dx + dy * dy + dz * dz) <= rSq then
                if IsEntityAttached(obj) then DetachEntity(obj, true, false) end
                DeleteEntity(obj)
                if not DoesEntityExist(obj) then removed = removed + 1 end
            end
        end
    end
    TriggerEvent('chat:addMessage', { args = { 'RS Admin', ('Orphan prop sweep cleared %d local objects within %.0fm.'):format(removed, radius) } })
end)

-- NUI Callbacks for the Ctrl+K Quick Ops Palette
RegisterNUICallback('addonLagHunter', function(data, cb)
    cb({ ok = true, data = sampleLagHunter(data and data.radius) })
end)

RegisterNUICallback('addonSaveSpot', function(data, cb)
    pushBreadcrumb(type(data) == 'table' and tostring(data.label or 'Admin spot') or 'Admin spot')
    cb({ ok = true, count = #breadcrumbStack })
end)

RegisterNUICallback('addonReturnSpot', function(_, cb)
    local spot = table.remove(breadcrumbStack, 1)
    if not spot then
        cb({ ok = false, error = 'No saved return spot yet.' })
        return
    end
    local ped = PlayerPedId()
    if ped and ped ~= 0 and DoesEntityExist(ped) then
        SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z, false, false, false)
        SetEntityHeading(ped, spot.w or 0.0)
    end
    cb({ ok = true, remaining = #breadcrumbStack })
end)

RegisterCommand('rsback', function()
    local spot = table.remove(breadcrumbStack, 1)
    if not spot then
        TriggerEvent('chat:addMessage', { args = { 'RS Admin', 'No saved return position in stack.' } })
        return
    end
    local ped = PlayerPedId()
    if ped and ped ~= 0 and DoesEntityExist(ped) then
        SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z, false, false, false)
        SetEntityHeading(ped, spot.w or 0.0)
    end
end, false)
