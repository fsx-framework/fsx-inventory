-- SPDX-License-Identifier: Apache-2.0
-- Where a player is, from the server only. The core does not know where
-- players stand: this package measures reach from server-side entity
-- positions and routing buckets, never from anything a client sends. That needs OneSync, which gives the server
-- each player's ped and its coordinates.
--
-- Reach.where(src) reads the natives; everything else here is pure.

Reach = {}

local LIMIT = 20000 -- metres, the core's limit for a position

local function finite(v)
    return type(v) == 'number' and v == v and v ~= math.huge and v ~= -math.huge
end

--- A number from a number or a plain decimal string ("-0.05", "12"), as
--- the core may send metres on the wire; nil for anything else.
function Reach.num(v)
    if type(v) == 'string' and #v <= 24 and v:match('^%-?%d+%.?%d*$') then v = tonumber(v) end
    return finite(v) and v or nil
end

--- A position `{ x, y, z }` from `{ x, y, z }`, a list of three numbers or
--- a vector3 (each a number or a decimal string), or nil when it is not
--- three finite numbers within ±20 km.
function Reach.vec(p)
    if p == nil then return nil end
    local ok, x, y, z = pcall(function()
        if type(p) == 'table' and p.x == nil then return p[1], p[2], p[3] end
        return p.x, p.y, p.z
    end)
    if not ok then return nil end
    x, y, z = Reach.num(x), Reach.num(y), Reach.num(z)
    if not x or not y or not z then return nil end
    if math.abs(x) > LIMIT or math.abs(y) > LIMIT or math.abs(z) > LIMIT then return nil end
    return { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

function Reach.dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

--- Whether `here` (`{ pos, bucket }`) is within `radius` of `pos` in
--- `bucket`. A nil bucket matches any bucket.
function Reach.near(here, pos, radius, bucket)
    if not here or not pos then return false end
    if bucket ~= nil and here.bucket ~= bucket then return false end
    return Reach.dist(here.pos, pos) <= radius
end

--- The nearest of `list` (each with `position` and `bucket`) within
--- `radius` of `here` in the same bucket, and its distance; or nil.
function Reach.nearest(here, list, radius)
    local best, bestDist
    for _, item in pairs(list) do
        if item.bucket == here.bucket then
            local d = Reach.dist(here.pos, item.position)
            if d <= radius and (not bestDist or d < bestDist or (d == bestDist and item.id < best.id)) then
                best, bestDist = item, d
            end
        end
    end
    return best, bestDist
end

--- A drop's position from the player's: at their feet, `drop` metres
--- below the ped's origin, rounded to centimetres.
function Reach.feet(pos, drop)
    local function cm(v) return math.floor(v * 100 + 0.5) / 100 end
    return { x = cm(pos.x), y = cm(pos.y), z = cm(pos.z - (drop or 0)) }
end

--- Where player `src` is: `{ pos, bucket }` from their ped, or nil when
--- the server cannot tell (no ped, or a ped at the origin, which is what
--- the server reports without OneSync). Nil never passes a reach check.
function Reach.where(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local pos = Reach.vec(GetEntityCoords(ped))
    if not pos or (pos.x == 0 and pos.y == 0 and pos.z == 0) then return nil end
    local bucket = math.tointeger(GetPlayerRoutingBucket(src)) or 0
    return { pos = pos, bucket = bucket }
end

--- Whether player `src` is alive as the server sees their ped: health
--- above `dead` (a player ped dies at 100 of 200).
function Reach.alive(src, dead)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local health = GetEntityHealth(ped)
    return type(health) == 'number' and health > (dead or 0)
end
