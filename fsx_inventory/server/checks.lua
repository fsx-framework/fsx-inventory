-- SPDX-License-Identifier: Apache-2.0
-- Pure checks of the page's requests against the server's own views. Each
-- reads only the fields it names; anything else in a payload (an actor,
-- a container ID, a position, a price) is ignored. Each returns the input
-- of one SDK call built from the server's views, or nil and a code:
--   INVALID_ARGUMENT  not a request the page can make
--   STALE_VIEW        the slot holds something else than the page showed
--   SLOT_TAKEN        another item is in the destination (swap.lua), or
--                     a unique instance would merge with a stack
--   NOT_A_CONTAINER   the second panel holds no container (a shop)
--   NOT_USABLE        the item has no use in the catalog
-- The page names containers only as 'bag' and 'panel': the server maps
-- 'panel' to the container it opened after checking reach.

Checks = {}

local int = Bag.int
local MAX_QTY = 100 -- units per move or purchase, the core's limit

local function slotIn(view, slot)
    return slot ~= nil and slot >= 1 and slot <= view.slotLimit
end

--- Common fields of a stack request: slot, item, instance and quantity.
local function stackRequest(payload, view, slotKey)
    if type(payload) ~= 'table' or type(view) ~= 'table' then return nil, 'INVALID_ARGUMENT' end
    local slot, quantity = int(payload[slotKey]), int(payload.quantity)
    if not slotIn(view, slot) or not quantity or quantity < 1 or quantity > MAX_QTY
        or not Bag.catalogKey(payload.itemId) then
        return nil, 'INVALID_ARGUMENT'
    end
    local stack = Bag.stack(view, slot)
    if not Bag.shows(stack, payload) or quantity > stack.quantity then return nil, 'STALE_VIEW' end
    return { slot = slot, itemId = stack.itemId, quantity = quantity, version = view.version, instanceId = stack.instanceId }
end

--- A transfer between the bag and the panel's container, or inside the
--- panel's container. `views = { bag = <bag view>, panel = <box view or
--- nil> }`. Returns `{ from = 'bag'|'panel', fromSlot, to, toSlot,
--- itemId, quantity, fromVersion, toVersion }` with the server's versions.
function Checks.transfer(payload, views)
    if type(payload) ~= 'table' or type(views) ~= 'table' then return nil, 'INVALID_ARGUMENT' end
    local from, to = payload.from, payload.to
    if (from ~= 'bag' and from ~= 'panel') or (to ~= 'bag' and to ~= 'panel') then return nil, 'INVALID_ARGUMENT' end
    if from == 'bag' and to == 'bag' then return nil, 'INVALID_ARGUMENT' end -- that is a move
    local fromView, toView = views[from], views[to]
    if not views.bag then return nil, 'NOT_READY' end
    if not views.panel then return nil, 'NOT_A_CONTAINER' end
    local fromSlot, toSlot, quantity = int(payload.fromSlot), int(payload.toSlot), int(payload.quantity)
    if not slotIn(fromView, fromSlot) or not slotIn(toView, toSlot) or (from == to and fromSlot == toSlot)
        or not quantity or quantity < 1 or quantity > MAX_QTY or not Bag.catalogKey(payload.itemId) then
        return nil, 'INVALID_ARGUMENT'
    end
    local source = Bag.stack(fromView, fromSlot)
    if not Bag.shows(source, payload) or quantity > source.quantity then return nil, 'STALE_VIEW' end
    if not Bag.mergeable(source, Bag.stack(toView, toSlot)) then return nil, 'SLOT_TAKEN' end
    return {
        from = from, fromSlot = fromSlot, to = to, toSlot = toSlot, itemId = source.itemId, quantity = quantity,
        fromVersion = fromView.version, toVersion = toView.version, instanceId = source.instanceId,
    }
end

--- Put part of a bag stack on the empty ground: `{ fromSlot, itemId,
--- quantity, expectedVersion }` (the server adds position and bucket).
function Checks.drop(payload, bag)
    local r, code = stackRequest(payload, bag, 'fromSlot')
    if not r then return nil, code end
    return { fromSlot = r.slot, itemId = r.itemId, quantity = r.quantity, expectedVersion = r.version, instanceId = r.instanceId }
end

--- Give part of a bag stack: `{ fromSlot, itemId, quantity,
--- expectedVersion }` (the server adds the recipient).
function Checks.give(payload, bag)
    local r, code = stackRequest(payload, bag, 'fromSlot')
    if not r then return nil, code end
    return { fromSlot = r.slot, itemId = r.itemId, quantity = r.quantity, expectedVersion = r.version, instanceId = r.instanceId }
end

--- Use the stack in a bag slot: `{ slot, itemId, expectedVersion,
--- instanceId? }`.
--- `usable(itemId)` says whether the catalog gives the item a use.
function Checks.use(payload, bag, usable)
    if type(payload) ~= 'table' or type(bag) ~= 'table' then return nil, 'INVALID_ARGUMENT' end
    local slot = int(payload.slot)
    if not slotIn(bag, slot) or not Bag.catalogKey(payload.itemId) then
        return nil, 'INVALID_ARGUMENT'
    end
    local stack = Bag.stack(bag, slot)
    if not Bag.shows(stack, payload) then return nil, 'STALE_VIEW' end
    if not usable(stack.itemId) then return nil, 'NOT_USABLE' end
    return { slot = slot, itemId = stack.itemId, expectedVersion = bag.version, instanceId = stack.instanceId }
end

--- Buy from the shop panel: the offer must be one the panel shows, at the
--- version it shows, for 1 to its max quantity. Returns `{ offerId,
--- offerVersion, quantity }`.
function Checks.purchase(payload, shop)
    if type(payload) ~= 'table' or type(shop) ~= 'table' or shop.kind ~= 'shop' then return nil, 'INVALID_ARGUMENT' end
    local version, quantity = int(payload.offerVersion), int(payload.quantity)
    if not Bag.catalogKey(payload.offerId) or not version or not quantity or quantity < 1 then
        return nil, 'INVALID_ARGUMENT'
    end
    local offer
    for _, o in ipairs(shop.offers or {}) do
        if o.offerId == payload.offerId then offer = o end
    end
    if not offer then return nil, 'INVALID_ARGUMENT' end
    if version ~= offer.version then return nil, 'STALE_VIEW' end
    if quantity > offer.maxQuantity then return nil, 'INVALID_ARGUMENT' end
    return { offerId = offer.offerId, offerVersion = offer.version, quantity = quantity }
end
