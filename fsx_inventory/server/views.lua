-- SPDX-License-Identifier: Apache-2.0
-- What a saved move leaves behind, worked out from the views the server
-- already has, so a move needs no second read. Pure: every function
-- returns new views and leaves the old ones alone. A container's version
-- goes up by one with each saved change.

Views = {}

--- The version after one more saved change.
function Views.after(version)
    local n = math.tointeger(tonumber(version))
    return n and tostring(n + 1) or version
end

local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

--- `view` with `changes` (`{ [slot] = stack, or false for none }`), at
--- `version`. `massOf(itemId)` gives a unit mass in grams, or nil: the
--- total then stays as it was.
function Views.with(view, changes, version, massOf)
    local out, items, mass = copy(view), {}, view.mass
    local function weigh(stack, sign)
        local unit = massOf and massOf(stack.itemId)
        if mass and unit then mass = mass + sign * unit * stack.quantity end
    end
    for _, s in ipairs(view.items) do
        if changes[s.slot] == nil then
            items[#items + 1] = s
        else
            weigh(s, -1)
        end
    end
    for slot, stack in pairs(changes) do
        if stack then
            local placed = copy(stack)
            placed.slot = slot
            items[#items + 1] = placed
            weigh(placed, 1)
        end
    end
    table.sort(items, function(a, b) return a.slot < b.slot end)
    out.items, out.slotsUsed, out.mass, out.version = items, #items, mass, version
    return out
end

local function amount(stack, quantity)
    if quantity <= 0 then return false end
    local out = copy(stack)
    out.quantity = quantity
    return out
end

--- `views` (`{ bag, panel }`) after `quantity` units went from one slot to
--- another: `step` is `{ from, fromSlot, to, toSlot, quantity }`.
--- `versions` (`{ from, to }`) are the core's own, when it gave them.
function Views.step(views, step, massOf, versions)
    versions = versions or {}
    local from, to = views[step.from], views[step.to]
    local source, dest = Bag.stack(from, step.fromSlot), Bag.stack(to, step.toSlot)
    local left = amount(source, source.quantity - step.quantity)
    local landed = amount(dest or source, (dest and dest.quantity or 0) + step.quantity)
    local out = { bag = views.bag, panel = views.panel }
    if step.from == step.to then
        out[step.from] = Views.with(from, { [step.fromSlot] = left, [step.toSlot] = landed },
            versions.from or Views.after(from.version), massOf)
        return out
    end
    out[step.from] = Views.with(from, { [step.fromSlot] = left }, versions.from or Views.after(from.version), massOf)
    out[step.to] = Views.with(to, { [step.toSlot] = landed }, versions.to or Views.after(to.version), massOf)
    return out
end
