-- SPDX-License-Identifier: Apache-2.0
-- The shop panel: a shop
-- location from Config.shops lists its offers with FSX.shop.offer, and a
-- stack dragged from it into the bag buys with FSX.shop.purchase at the
-- terms the page showed. The core puts the items where they fit. When the
-- terms changed (OFFER_CHANGED) the player sees the new ones and confirms
-- them as a new order, with a new operation ID.

Shop = {}

local EVENT = GetCurrentResourceName() .. ':'
local int = Bag.int
local warned = {}

local function decimal(v)
    return type(v) == 'string' and #v <= 16 and v:match('^[1-9]%d*$') ~= nil
end

--- One offer as the panel shows it, or nil when it is malformed.
local function offerView(o, offerId)
    if type(o) ~= 'table' or o.id ~= offerId or not Bag.catalogKey(o.itemId) or not decimal(o.unitPrice)
        or type(o.currency) ~= 'string' or not o.currency:match('^[A-Z][A-Z][A-Z]$') then
        return nil
    end
    local version, max = int(o.version), int(o.maxQuantity)
    if not version or version < 1 or not max or max < 1 or max > 100 then return nil end
    local item = Catalog.item(o.itemId)
    return {
        offerId = offerId, itemId = o.itemId, label = item and item.label or o.itemId,
        unitPrice = o.unitPrice, currency = o.currency, maxQuantity = max, version = version,
    }
end

--- The shop panel `p` for `actor`: every offer the core lets this resource
--- show. An offer refused for good (FORBIDDEN, an unknown ID) is left out
--- and logged once; any other error fails the read.
function Shop.read(_, actor, p)
    local offers = {}
    for _, offerId in ipairs(p.offers) do
        local o, err = FSX.shop.offer(actor, offerId)
        local view = o and offerView(o, offerId)
        if view then
            offers[#offers + 1] = view
        else
            local code = err and err.code or 'MALFORMED'
            if code ~= 'FORBIDDEN' and code ~= 'INVALID_ARGUMENT' and code ~= 'MALFORMED' then return nil, err end
            if not warned[offerId] then
                warned[offerId] = true
                print(('[fsx_inventory] shop %s: offer %s is not shown (%s); check offers in [resources.fsx_inventory]'):format(p.id, offerId, code))
            end
        end
    end
    return { kind = 'shop', label = p.label, offers = offers }
end

local function token()
    return ('%08x%08x'):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
end

local BUY

local CONFIRM_MS = 30000

--- Buy `input` ({ offerId, offerVersion, quantity }) at shop `shop` now.
local function purchase(s, actor, input, shop)
    local ok, err = Ops.start(s, actor, 'purchase', input, FSX.shop.purchase,
        { done = BUY.done, refused = BUY.refused, extra = { shop = shop } })
    if not ok then Inv.result(s, { ok = false, code = err, kind = 'purchase' }) end
end

--- The terms changed: read the offer again, show it, and ask the player to
--- confirm the new terms.
local function reconfirm(s, op)
    local p, actor = s.panel, s.actor
    -- Only for the shop the order was made at, still open beside the bag.
    if not p or p.kind ~= 'shop' or not actor or p.id ~= op.extra.shop then return end
    CreateThread(function()
        local o = FSX.shop.offer(actor, op.input.offerId)
        if Inv.stopped or s.panel ~= p or not s.open then return end
        local view = o and offerView(o, op.input.offerId)
        if p.view then
            local list = {}
            for _, old in ipairs(p.view.offers) do
                if old.offerId == op.input.offerId then
                    if view then list[#list + 1] = view end
                else
                    list[#list + 1] = old
                end
            end
            p.view = { kind = 'shop', label = p.label, offers = list }
            Inv.send(s.source, 'panel', p.view)
        end
        if not view then return end
        local quantity = math.min(op.input.quantity, view.maxQuantity)
        s.confirm = {
            token = token(), shop = p.id, offerId = view.offerId, version = view.version, quantity = quantity,
            expires = GetGameTimer() + CONFIRM_MS,
        }
        Inv.send(s.source, 'confirm', { token = s.confirm.token, offer = view, quantity = quantity })
    end)
end

BUY = {
    done = function(s, op, receipt)
        if receipt.status == 'committed' then
            local r = type(receipt.result) == 'table' and receipt.result or {}
            Ops.report(s, op, {
                ok = true, code = 'BOUGHT', itemId = r.itemId, quantity = int(r.quantity),
                total = decimal(r.total) and r.total or nil, currency = r.currency,
            })
            return Inv.want(s, true)
        end
        local code = receipt.reason or receipt.status:upper()
        Ops.report(s, op, { ok = false, code = code })
        if code == 'OFFER_CHANGED' then return reconfirm(s, op) end
        Inv.want(s, 'full')
    end,
    refused = function(s, op, code)
        Ops.report(s, op, { ok = false, code = code })
    end,
}

--- The shop panel of an open page, in reach, or nil after telling why.
local function shopPanel(s)
    local p = s.panel
    if not p or p.kind ~= 'shop' or not p.view then
        Inv.result(s, { ok = false, code = 'NOT_A_SHOP', kind = 'purchase' })
        return nil
    end
    if not Inv.inReach(s, p) then
        Inv.result(s, { ok = false, code = 'TOO_FAR', kind = 'purchase' })
        s.panel = Inv.groundPanel(Reach.where(s.source))
        Inv.want(s, nil, true)
        return nil
    end
    return p
end

-- A stack dragged from the shop into the bag.
RegisterNetEvent(EVENT .. 'buy', function(payload)
    local s, actor = Inv.worldRequest(int(source), 'purchase')
    if not s then return end
    Queue.after(s, actor, function(actor)
        local p = shopPanel(s)
        if not p then return end
        local input, code = Checks.purchase(payload, p.view)
        if not input then
            Inv.result(s, { ok = false, code = code, kind = 'purchase' })
            if code == 'STALE_VIEW' then Inv.want(s, nil, true) end
            return
        end
        s.confirm = nil
        purchase(s, actor, input, p.id)
    end)
end)

-- The player accepted the new terms after OFFER_CHANGED: a new order.
RegisterNetEvent(EVENT .. 'buyConfirm', function(payload)
    local s, actor = Inv.worldRequest(int(source), 'purchase')
    if not s then return end
    Queue.after(s, actor, function(actor)
        local c = s.confirm
        if not c or type(payload) ~= 'table' or payload.token ~= c.token then return end
        s.confirm = nil
        if GetGameTimer() > c.expires then return Inv.result(s, { ok = false, code = 'EXPIRED', kind = 'purchase' }) end
        local p = shopPanel(s)
        if not p or p.id ~= c.shop then return end
        local input, code = Checks.purchase({ offerId = c.offerId, offerVersion = c.version, quantity = c.quantity }, p.view)
        if not input then
            Inv.result(s, { ok = false, code = code, kind = 'purchase' })
            return Inv.want(s, nil, true)
        end
        purchase(s, actor, input, c.shop)
    end)
end)
