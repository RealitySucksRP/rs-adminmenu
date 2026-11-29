-- ============================================================================
-- RS AdminMenu v0.15.15 — Isolated Ops Add-On Module (Server)
-- Zero modifications to core RPC handlers; registers cleanly via RSAdminCore.
-- ============================================================================
local C = RSAdminCore
if not C or not C.Register then return end

local function cleanId(v)
    local n = tonumber(v)
    if not n or n <= 0 or n ~= math.floor(n) then return nil end
    return n
end

C.Register('addon:rescuePlayer', 'players', function(src, data)
    local target = cleanId(data and data.target) or src
    if not GetPlayerName(target) then
        return C.Err('Target player is not online.')
    end
    local resetBucket = data and data.resetBucket == true
    if resetBucket then
        SetPlayerRoutingBucket(target, 0)
    end
    TriggerClientEvent('rs-admin:addon:hardRescue', target, {
        by = GetPlayerName(src) or ('Staff #' .. tostring(src)),
        resetBucket = resetBucket,
    })
    if C.Audit then
        C.Audit(src, 'hard rescue', resetBucket and 'Unstick + Bucket 0' or 'Unstick player', GetPlayerName(target))
    end
    return C.Ok({ target = target, name = GetPlayerName(target), resetBucket = resetBucket })
end)

C.Register('addon:sweepOrphans', 'world', function(src, data)
    local radius = tonumber(data and data.radius) or 120.0
    if radius ~= radius or radius < 15.0 then radius = 15.0 end
    if radius > 250.0 then radius = 250.0 end
    TriggerClientEvent('rs-admin:addon:sweepOrphans', src, radius)
    if C.Audit then
        C.Audit(src, 'orphan sweep', ('radius %.0fm'):format(radius), 'world')
    end
    return C.Ok({ radius = radius })
end)
