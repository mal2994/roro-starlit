---@diagnostic disable: lowercase-global

function db(s)
    printh(s, "debug.txt")
end

db "-- START --"

config = {}
config.coyote_time = 1   -- todo? tokens
config.wall_jump = false -- this might become unlockable. tokens.
poke(0x5f5c, 4)          -- set the initial delay before repeating. 255 means never repeat.
poke(0x5f5d, 4)          -- set the repeating delay.
poke(0x5f36, 0x8)        -- draw sprite 0 in map call
palt(0, false)
pal(2, 129, 1)
health = 100
fluxfx = flux.group()     -- flux for _draw
fluxarrows = flux.group() -- flux for _draw (looping purposes)
coins = 0
guy = {
    x = 32,
    y = 00 * 8,
    flipx = false,
    jump = nil,
    coyotet = 0,
    downt = 0,
    health = 100,
    chargeweapont = 0,
    drawt = 0,
}
cam = { x = -28, y = guy.y }
function guy_draw()
    guy.drawt = guy.drawt + 1

    -- adjust x to fit our 7x7 layout
    local x, y = 0, guy.y
    x = guy.flipx and -1 or 0

    -- animate sprite if no changes to position
    local s = 10
    if hit.onsolidground(guy, flags.ground)
    then
        if btn() == 0 then
            -- idle
            s = s + round((guy.drawt % 60) / 60)
        elseif not btn(3) then
            -- walk
            y = y - cos(t() * 10) + .1
            if btn(firebtn) then
                -- shoot
                x = x - rnd(2) + 1
            end
        end
    else
        guy.drawt = 0
    end

    -- if btn(5) then s = 10 end

    spr(s, x + guy.x, y, 1, 1, guy.flipx)

    if guy.is_weaponcharged() then
        circ(guy.x + 3, y + 4, 7, 7)
        -- circ(guy.x + 3, guy.y + rnd(2) + 3, 7, 7)
        circ(guy.x + rnd(2) + 2, guy.y + rnd(2) + 3, 7, 7)
    end
end

function pingpong(x)
    if type(x) == "boolean" then
        return not x
    else
        return abs(1 - x % 2)
    end
end

function pingpongfactory(o, k)
    return function()
        o[k] = pingpong(o[k])
    end
end

function round(x)
    return flr(x + 0.5)
end

function _draw()
    local camx = cam.x
    local camy = cam.y
    cls()
    camera(camx, camy)
    -- white dots background to play area
    -- fillp(64)
    -- rectfill(camx + 33, camy, camx + 98, camy + 127, 7 * 16)
    -- map
    map(0, 0, 0, 0, 9, 32)
    map(8, 0, 0, 256, 9, 32)
    -- dark blue dots sides
    fillp(-257) -- …
    rectfill(camx, camy, camx + 27, camy + 127, 2)
    rectfill(131, camy + 127, 100 - 8 * 3 - 5, camy + 0)
    fillp()
    -- objects
    tickfx:update(1)
    guy_draw()
    fluxfx:update(1)
    fluxarrows:update(1)
    -- letterbox
    -- rectfill(camx, camy, camx + 127, camy + 12, 1)
    -- rectfill(camx, camy + 127, camx + 127, camy + 115, 2)
    -- db_window()
end

jumpbtn, firebtn = 4, 5
left, right, up, down = 0, 1, 2, 3
function _update60()
    flux.update(1)
    guy_update()
    collectibles_update()
    scanner_update()
    camera_update()
    btnold = btn()
    tick.update(1)
end

btnold = 0

function camera_update()
    if guy.y > cam.y + 80 then
        cam.y = cam.y + 1
    elseif guy.y < cam.y + 40 then
        cam.y = cam.y - 1
    end
    cam.y = mid(0, cam.y, 1000)
end

function noop() end

function zero(a) if not a then return 0 end end

-- TODO since we implemented shash, we don't see any use for below to hash again the objects. pls analyze & delete.
-- and btw if you could reimplement map_anims as shash that would be too cool.
-- enemies = {}    -- todo similar to map_anims
-- enemies.top = 1 -- sparse array, use this as the head pointer for insertion
-- function enemies.add(o)
--     o.enemy_index = enemies.top
--     enemies[enemies.top] = o
--     enemies.top = enemies.top + 1
-- end

function shash_add(o)
    shash:add(o, o.x, o.y, 7, 7)
end

function shash_update(o)
    shash:update(o, o.x, o.y)
end

function shash_remove(o)
    shash:remove(o)
end

scanner = { y = 0 }
-- add game objects based on camera
function scanner_update()
    while scanner.y < cam.y + 128 do
        for x = 1, 7 do
            local sx, sy = x * 8, scanner.y
            local tile = cmget(sx, sy)
            local animated_tiles = {
                tiles.coffee, tiles.cat, tiles.red_knight, 60
            }
            if count(animated_tiles, tile) > 0 then
                local anim = add_anim(tile, sx, sy)
            end
            if tile == tiles.red_knight_1 then
                local d = distance_on_platform(sx, sy)
                local total_time = (d[2] - d[1]) * 2
                local wait_time = 32
                local enemy = { x = d[2], y = sy, spr = tiles.red_knight_1, flipx = true }
                -- enemies.add(enemy)
                shash_add(enemy)
                local function drawfn()
                    spr_tbl(enemy)
                end
                local function drawfn_run()
                    shash_update(enemy)
                    local y = enemy.y - cos(t() * 10) + .1
                    spr(enemy.spr, enemy.x, y, 1, 1, enemy.flipx)
                end
                local function routine()
                    flux.set_ease("linear")
                    local a = fluxfx
                        :to(enemy, total_time, { x = d[1] })
                        :onupdate(drawfn_run)
                        :after(enemy, wait_time, {})
                        :oncomplete(pingpongfactory(enemy, "flipx"))
                        :onupdate(drawfn)
                        :after(enemy, total_time, { x = d[2] })
                        :onupdate(drawfn_run)
                        :after(enemy, wait_time, {})
                        :oncomplete(pingpongfactory(enemy, "flipx"))
                        :onupdate(drawfn)
                    flux.set_ease()
                end
                enemy.tick_fn = tick.recur(routine, total_time * 2 + wait_time * 2)
                routine()
                cmset(sx, sy, 0)
            elseif tile == tiles.disappear then
                local recur_time_span = 128
                local offset_time = sx
                tick.delay(noop, offset_time)
                    :after(function()
                        tick.recur(function()
                            cmset(sx, sy, tiles.disappear_off)
                        end, recur_time_span)
                    end, 0)
                tick.delay(noop, offset_time + recur_time_span / 2)
                    :after(function()
                        tick.recur(function()
                            cmset(sx, sy, tiles.disappear)
                        end, recur_time_span)
                    end, 0)
                -- TODO: damage guy, checkpoints
            end
        end
        scanner.y = scanner.y + 8
    end
end

tiles = {
    coffee = 62, coin = 30, yellow_coin = 31, red_knight = 34, disappear = 153, invisible_wall = 143, disappear_off = 182, cat = 26, red_knight_1 = 40
}
tickfx = tick.group()
map_anims = {}

-- add 2 frame animation:
function add_anim(sprn, x, y)
    local s = sprn
    local tbl = {}
    local tx, ty = tocell(x), tocell(y)
    map_anims[tx] = map_anims[tx] or {}
    tbl.chg =
        tickfx:recur(function()
            s = pingpong(s - sprn) + sprn
        end, 32)
    tbl.draw =
        tickfx:recur(function()
            spr(s, x, y)
        end, 1)
    map_anims[tx][ty] = tbl
end

---@alias hud_t "health"|"coin"
---@param t hud_t
---@param n 0|1
---@param str number -- baked in so that you can show coins growing or health lowering rapidly
function new_hud(t, n, str)
    local xx = cam.x + (n * 100)
    local yy = cam.y + (n * 140) - 10
    local function draw(self)
        print(self.s, self.x, self.y, self.c)
    end
    local base = {
        s = "\#e♥ " .. str .. " ",
        x = xx,
        y = yy,
        c = 0,
        draw = draw
    }
    if t == "health" then
        return base
    elseif t == "coin" then
        base.s = "\#f◆ " .. str .. " "
        return base
    end
end

---@param _type hud_t
---@param str number
function add_hud_notif(_type, str)
    for v in all({ 0, 1 }) do
        local hud = new_hud(_type, v, str)
        fluxfx:to(hud, 64, { y = cam.y + (pingpong(v) * 140) - 10 }):onupdate(function()
            hud:draw()
        end)
    end
end

-- increase stats and kick off hud notification
function collectibles_update()
    local loopobj = { guy }
    for v in all(fluxarrows) do
        add(loopobj, v.obj)
    end
    for obj in all(loopobj) do
        for offset in all({ 3, 4 }) do
            local x = obj.x + offset
            local y = obj.y + 5
            local tx, ty = tocell(x), tocell(y)
            local tile = mget(tx, ty)
            if tile == tiles.coin or tile == tiles.yellow_coin then
                mset(tx, ty, 0)
                local tbl = { y = obj.y }
                local coin_anim = fluxfx:to(tbl, 12, { y = obj.y - 12 })
                coin_anim
                    :onupdate(function()
                        spr(tile, tx * 8, tbl.y)
                    end)
                coin_anim._ease = "linear"
                local end_i = tile == tiles.yellow_coin and 10 or 1
                for i = 1, end_i do
                    coins = coins + 2
                    local coin_count = coins --upvalue required
                    -- not using a queue here means that sometimes there can be misordered events but it doesn't matter for notification
                    tickfx:delay(function()
                        add_hud_notif("coin", coin_count)
                    end, 8 * i)
                end
            elseif tile == tiles.coffee then
                guy.health = min(100, guy.health + 20)
                mset(tx, ty, 0)
                remove_map_anim(tx, ty)
                add_hud_notif("health", health)
            end
        end
    end
end

---@param x tile
---@param y tile
function remove_map_anim(x, y)
    local a = map_anims[x][y]
    tickfx:remove(a.chg)
    tickfx:remove(a.draw)
end

function guy_update()
    -- guy.x = flr(guy.x)  -- fractions from coyote time?

    --[[ find deltax ]] --
    local deltax = 0
    -- find deltax based on user input
    if not (btn(0) and btn(1)) then
        if btn(0) then
            deltax = -1
            guy.flipx = true
        elseif btn(1) then
            guy.flipx = false
            deltax = 1
        end
    end
    if btn(firebtn) then
        deltax = 0
        guy.chargeweapont = guy.chargeweapont + 1
    end
    -- find deltax based on user input released
    if deltax == 0 then
        -- at the time button 0 or 1 is held, offsetx is 4 in both cases. hence lte and gt logics used to miss 4.
        local offsetx = guy.x % 8
        if offsetx > 0 then
            if offsetx <= softlow then
                deltax = -1
            elseif offsetx > softhigh then
                deltax = 1
            elseif hit.left(guy, flags.ground)
                or guy.x <= 4
            then
                deltax = 1
            elseif hit.right(guy, flags.ground)
                or guy.x >= 60
            then
                deltax = -1
            else
                -- this is in case you lift your button as soon as you land to offset 4
                -- and there is no wall blocking you.
                -- we could prevent this edge case if our top if statement was checking more than just deltax equals 0.
                deltax = 1
            end
        end
    end
    -- find deltax based on outside walls
    if guy.x <= 5 and btn(0) then
        deltax = 0
    elseif guy.x >= 59 and btn(1) then
        deltax = 0
    end
    -- find deltax based on tiles walls
    if hit.left(guy, flags.ground) and btn(0) then
        deltax = 0
    end
    if hit.right(guy, flags.ground) and btn(1) then
        deltax = 0
    end

    local function onground()
        -- since .left() and .onground() have overlap, we can utilize that overlap to implement wall jump as the system thinks the player is on the ground when really he is stuck to a wall.
        if config.wall_jump then
            return hit.onground(guy, flags.ground)
        elseif guy.flipx then
            return hit.ongroundright(guy, flags.ground)
        else
            return hit.ongroundleft(guy, flags.ground)
        end
    end
    --[[ find delta y ]] --
    local deltay = 1
    if guy.jump then deltay = 0 end
    if btn(3) and onground() and not (btn(0) or btn(1)) then
        if guy.downt < 4 then
            deltay = 1
            guy.downt = guy.downt + 1
        else
            deltay = 0
        end
    elseif not btn(3) and guy.downt > 0 then
        deltay = -1
        guy.downt = guy.downt - 1
    elseif onground() then
        guy.coyotet = 0
        deltay = 0
        guy.y = flr(guy.y)
        if btnp(jumpbtn) and not guy.jump
        -- and not hit.adjup(guy, flags.ground)
        then
            local topy = guy.y - 8
            local doubletopy = guy.y - 12
            local isdoublejump = false
            local check_double_jump = function()
                if btnp(jumpbtn) then isdoublejump = true end
            end
            local clean_up_guyjump = function()
                if guy.jump then
                    guy.jump:stop()
                    guy.jump = nil
                end
            end
            local kill_jump_on_ceiling = function()
                if hit.adjup(guy, flags.ground) then
                    clean_up_guyjump()
                    guy.jump = flux.to(guy, 24, { y = guy.y + 0 })
                    guy.jump:oncomplete(clean_up_guyjump)
                end
            end
            local function spawn_doublejump()
                guy.jump = flux.to(guy, 8, { y = doubletopy })
                guy.jump
                    :onupdate(kill_jump_on_ceiling)
                    :after(guy, 4, { y = doubletopy })
                    :oncomplete(clean_up_guyjump)
                guy.jump._ease = "linear"
            end
            local function spawn_fall()
                guy.jump = flux.to(guy, 3, { y = guy.y + 3 })
                guy.jump
                    :onupdate(check_double_jump)
                    :onupdate(function()
                        if hit.onground(guy, flags.ground) then
                            clean_up_guyjump()
                            -- kind of coyote time sort of. the guy gets stuck going up steps.
                            -- guy.y = guy.y - 1
                        end
                    end)
                    :onupdate(function()
                        if isdoublejump then
                            spawn_doublejump()
                        end
                    end)
                    :oncomplete(function()
                        if not isdoublejump then clean_up_guyjump() end
                    end)
            end
            guy.jump = flux.to(guy, 8, { y = topy })
            guy.jump
                :onupdate(check_double_jump)
                :onupdate(kill_jump_on_ceiling)
            -- :after(guy, 4, { y = topy })
            -- :onupdate(check_double_jump)
                :oncomplete(function()
                    if isdoublejump then
                        spawn_doublejump()
                    else
                        spawn_fall()
                    end
                end)
            guy.jump._ease = "linear"
        else
        end
    else
        -- coyote time is kind of broken I have noticed...if it is still needed you will need to check adjacent tiles based on flipx and change the config coyote_time based on that
        -- so that downward stairs still allows a player to collect all coins on the stairs but a gap allows player to glide over it.
        guy.coyotet = mid(0, guy.coyotet + (1 / config.coyote_time), 1)
        if guy.coyotet < 1 then deltay = 0 end
    end

    ---parameterized routine for breakable tiles
    local function break_tile(xx, yy)
        local s = 137 - 0
        local x, y = guy.x + xx, guy.y + yy
        local tbl = { spr = s }
        if yy >= 4 then
            deltay = -1 -- floor clipping fix
        end
        local anim = fluxfx:to(tbl, 16, { spr = s + 3 })
        anim
            :onupdate(function()
                spr(tbl.spr, normalize(x), normalize(y))
            end)
            :oncomplete(function()
                -- We need to check that the tile is breakable because there are a lot of bugs in the code for picking the tile we are trying to break. (potentially retrigger/lock-out kind of bugs.)
                if fmget(x, y, flags.breakable) then
                    local replace = rnd(10) < 6 and tiles.coin or 0
                    mset(tocell(x), tocell(y), replace)
                end
                if yy >= 4 then
                    guy.downt = 0
                end
            end)
        anim._ease = "linear"
    end
    local function push_tile(xx, yy)
        local x, y = guy.x + xx, guy.y
        local obj = { x = x, y = y }
        local tiles_pushwall = 155
        -- check wall
        local newx, newy = normalize
            (x + (2 * xx)), y
        -- check pushable tile is blocked horizontally by wall
        if not fmget(newx, newy, flags.ground) then
            disable_inputs(24)
            cmset(x, y, tiles.invisible_wall)
            -- push tile horizontally
            fluxfx:to(obj, 16, { x = newx })
                :onupdate(function()
                    spr(tiles_pushwall, obj.x, y)
                end)
                :oncomplete(function()
                    cmset(obj.x, y, tiles_pushwall)
                    -- hover / fall gravity as needed
                    tick.delay(function()
                        cmset(obj.x, y, 0)
                        -- check floor
                        local down_px = distance_from_floor(obj.x, obj.y)
                        fluxfx:to(obj, down_px, { y = y + down_px })
                            :onupdate(function()
                                spr(tiles_pushwall, obj.x, obj.y)
                                if fmget(obj.x, obj.y, flags.enemy) then
                                    remove_map_anim(tocell(obj.x), tocell(obj.y))
                                    deathfx(obj.x, obj.y)
                                end
                            end)
                            :oncomplete(function()
                                cmset(obj.x, obj.y, tiles_pushwall)
                                -- remove invisible wall
                                cmset(x, y, 0)
                                -- todo: check enemies
                            end)
                    end, 16)
                end)
        end
    end
    -- remove breakable tiles
    -- the timing here is highly dependent on btn delay (4 and 12 ideally...)
    if btnp(3) and btn() == 8 and hit.innerdown(guy, flags.breakable) then
        if hit.innerdown(guy, flags.pushable) then
            -- push_tile(3, 4)
        else
            break_tile(3, 4)
        end
    elseif btnp(0) and btn() == 1 and hit.innerleft(guy, flags.breakable) then
        if hit.innerleft(guy, flags.pushable) then
            push_tile(-4, 3)
        else
            break_tile(-4, 3)
        end
    elseif btnp(1) and btn() == 2 and hit.innerright(guy, flags.breakable) then
        if hit.innerright(guy, flags.pushable) then
            push_tile(4, 3)
        else
            break_tile(4, 3)
        end
    end

    -- update properties
    guy.x = guy.x + deltax
    -- check condition so that we can allow flux to override freefall
    if not guy.jump then
        guy.y = guy.y + deltay
    end

    -- fire weapon
    if btnr(firebtn) then
        local spr = guy.is_weaponcharged() and 54 or 53
        guy.chargeweapont = 0
        -- doing y+1 bc linear jump has a bug where every other jump his y stops at -1
        local t = { spr = spr, x = guy.x, y = guy.y + 1, flipx = guy.flipx, name = "arrow" }
        local f = fluxarrows:to(t, 75, { x = guy.x + 150 * -tosign(guy.flipx) })
        shash_add(t)
        f:onupdate(function()
            spr_tbl(t)
            shash_update(t)
            local tile = cmget(t.x + 3, t.y)
            -- shoot a tile
            if tile ~= 0 and t.y >= 48 then
                if fget(tile, flags.enemy) then
                    -- kill tile enemy
                    deathfx(t.x, t.y)
                    cmset(t.x + 3, t.y, 0)
                    remove_map_anim(tocell(t.x + 3), tocell(t.y))
                elseif not find(tiles, tile) then
                    f:stop()
                end
            end
            -- kill a shash enemy
            shash:each(t, function(hitobj)
                if hitobj.tick_fn then
                    -- stop enermy recurring movement logic etc
                    hitobj.tick_fn:stop()
                    deathfx(t.x, t.y) -- careful to call this only on enemies
                end
                fluxfx:remove(hitobj)
                fluxarrows:remove(f)
                shash_remove(hitobj)
                f:stop()
                shash_remove(t)
            end)
        end)
        f._ease = "linear"
    end
end

---@alias pixel number
---@alias tile number
---@param x0 pixel
---@param y0 pixel
function distance_from_floor(x0, y0)
    for y1 = y0, y0 + 128, 8 do
        if fmget(x0, y1, flags.ground) then
            return y1 - y0 - 8
        end
    end
end

---@param x pixel
---@param y pixel
function distance_on_platform(x, y)
    local minx, maxx = x, x
    local gotminx, gotmaxx = false, false
    local function check_walkable(xx)
        return
            not fmget(xx, y, flags.ground)
            and fmget(xx, y + 8, flags.ground)
    end
    for i = 0, 6 do
        local x0 = x + i * -8
        local x1 = x + i * 8
        if not gotminx and check_walkable(x0) then
            minx = x0
        else
            gotminx = true
        end
        if not gotmaxx and check_walkable(x1) then
            maxx = x1
        else
            gotmaxx = true
        end
    end
    return { minx, maxx }
end

-- distance_on_platform(16,424)
-- distance_on_platform(08,456)
-- distance_on_platform(24,440)

function deathfx(x, y)
    local duration = 25
    for i = 1, 9 do
        local obj = { x = x + 3, y = y + 3 }
        local size = rnd(5)
        local drawfn = function()
            -- circfill(obj.x+1, obj.y + 1, size, 8)

            -- could be construed as blood:
            circfill(
                obj.x, obj.y, size
                , rnd(2) < 1 and 8 or 8) -- flash condition if you want to use it...

            -- non-violent:
            -- circfill(
            -- obj.x, obj.y, size
            -- , rnd(2) < 1 and 7 or rnd(5)) -- flash condition if you want to use it...
        end
        local randomangle = function()
            return random_choice({ -1, -0.5, -.1, .1, 0.5, 1 }) * 60
        end
        local a = fluxfx:to(obj, duration, {
                x = x + randomangle(),
                y = y + randomangle()
            })
            :onupdate(drawfn)
            :after(obj, 60, { y = obj.y + 200 })
            :onupdate(drawfn)
    end
end

function guy.is_weaponcharged()
    return guy.chargeweapont >= 60
end

function tosign(n)
    return n and 1 or -1
end

function spr_tbl(t)
    spr(t.spr, t.x, t.y, 1, 1, t.flipx)
end

function normalize(x)
    return round(x / 8) * 8
end

--- normalize floor
function cardinal(x)
    return flr(x / 8) * 8
end

flags = {
    ground = 0,
    breakable = 1,
    pushable = 2, -- you should mark pushable as breakable, it is just convenient for me to code like that
    enemy = 3,
    dummy = 7     -- basically for when you don't want fget to return 0. for example arrow shooting.
}

function cmset(x, y, v)
    -- if v ~= 182 and v ~= 153 then printh("cmset " .. x .. " " .. y .. " " .. v) end
    x = tocell(x)
    y = tocell(y)
    return mset(x, y, v)
end

function cmget(x, y)
    x = tocell(x)
    y = tocell(y)
    return mget(x, y)
end

---@return boolean|number
function fmget(x, y, f)
    x = tocell(x)
    y = tocell(y)
    if f then
        return fget(mget(x, y), f)
    else
        return fget(mget(x, y))
    end
end

function tocell(x)
    return flr(x / 8)
    -- return round(x / 8)
end

-- tokens?
adjacentlow, hardlow, softlow, softhigh, hardhigh, adjacenthigh = -1, 0, 3, 4, 7, 8
hit                                                             = {
    --- soft x, adjacent y, empty y+1
    -- upidk = function(self, f)
    --     local x, y = self.x, self.y + adjacentlow
    --     local x0, x1 = x + softlow, x + softhigh
    --     cx0, cx1, cy = (x0), (x1), (y)
    --     return (
    --         (fmget(cx0, cy, f) and not fmget(cx0, cy + 1, f))
    --         or
    --         (fmget(cx1, cy, f) and not fmget(cx1, cy + 1, f))
    --     )
    -- end,
    --- hard x, adjacent y
    onground = function(self, f)
        local x, y = self.x, self.y + adjacenthigh
        local x0, x1 = x + hardlow, x + hardhigh
        return fmget((x0), (y), f)
            or fmget((x1), (y), f)
    end,
    ongroundleft = function(self, f)
        local x, y = self.x, self.y + adjacenthigh
        local x0, x1 = x + hardlow, x + hardhigh
        return fmget((x0), (y), f)
    end,
    ongroundright = function(self, f)
        local x, y = self.x, self.y + adjacenthigh
        local x0, x1 = x + hardlow, x + hardhigh
        return fmget((x1), (y), f)
    end,
    onsolidground = function(self, f)
        local x, y = self.x, self.y + adjacenthigh
        local x0, x1 = x + hardlow, x + hardhigh
        return fmget((x0), (y), f)
            and fmget((x1), (y), f)
    end,
    ---comment soft x, hard y
    left = function(self, f)
        local x, y = self.x + softlow, self.y
        local y0, y1 = y + softhigh, y + hardhigh
        return fmget((x), (y0), f)
            or fmget((x), (y1), f)
    end,
    ---comment soft x, hard y
    right = function(self, f)
        local x, y = self.x + softhigh, self.y
        local y0, y1 = y + softlow, y + hardhigh
        return fmget((x), (y0), f)
            or fmget((x), (y1), f)
    end,
    ---comment hard x, soft y
    -- down = function(self, f)
    --     local x, y = self.x, self.y + softhigh
    --     local x0, x1 = x, x + hardhigh
    --     return fmget((x0), (y), f)
    --         or fmget((x1), (y), f)
    -- end,
    ---comment hard x, soft y
    -- up = function(self, f)
    --     local x, y = self.x, self.y + softlow
    --     local x0, x1 = x, x + hardhigh
    --     return fmget((x0), (y), f)
    --         or fmget((x1), (y), f)
    -- end,
    ---comment soft x, adjacent y
    adjup = function(self, f)
        local x, y = self.x, self.y + adjacentlow
        local x0, x1 = x + softlow, x + softhigh
        return fmget((x0), (y), f)
            and fmget((x1), (y), f)
    end,
    innerleft = function(self, f)
        local x, y = self.x + softlow, self.y
        local y0, y1 = y + softlow, y + softhigh
        return fmget((x), (y0), f)
            or fmget((x), (y1), f)
    end,
    innerright = function(self, f)
        local x, y = self.x + softhigh, self.y
        local y0, y1 = y + softlow, y + softhigh
        return fmget((x), (y0), f)
            or fmget((x), (y1), f)
    end,
    -- innerup = function(self, f)
    --     local x, y = self.x, self.y + softlow
    --     local x0, x1 = x + softlow, x + softhigh
    --     return fmget((x0), (y), f)
    --         and fmget((x1), (y), f)
    -- end,
    innerdown = function(self, f)
        local x, y = self.x, self.y + softhigh
        local x0, x1 = x + softlow, x + softhigh
        return fmget((x0), (y), f)
            and fmget((x1), (y), f)
    end,
}

function init_longmap()
    local oldmget, oldmset = mget, mset
    local function transform(x, y, v)
        if y >= 32 then
            return x + 8, y - 32, v
        else
            return x, y, v
        end
    end
    function mget(x, y)
        return oldmget(transform(x, y))
    end

    function mset(x, y, v)
        return oldmset(transform(x, y, v))
    end
end

init_longmap()

function btnr(n)
    ---@diagnostic disable-next-line: unbalanced-assignments
    local v, r = 2 ^ n
    if (btnold & v > btn() & v) then r = 1 end
    return r
end

-- temp cart data generators
-- function trees()
-- local tops = split "128,129,130,131,160,161,162,163,178,179"
-- local bottoms = split "144,145,146,147,176,177"
-- local tops = split "71,72,99,100,102,103,104,105,117"
--    local tops = split "183"
--    for x = 0, 128, 8 do
--        -- printh(x)
--        for y = 0, 31 do
--            local tops_or_bottoms =
--                y % 2 == 0 and tops or bottoms
--            mset(x, y, random_choice(tops))
--        end
--    end
--    cstore(0, 0, 0x4300) -- overwrite current cart
-- end

function random_choice(t)
    return t[flr(rnd(#t)) + 1]
end

function find(tbl, x)
    for _, v in pairs(tbl) do
        if x == v then
            return x
        end
    end
end

-- trees()

function disable_inputs(delayt)
    local oldbtn, oldbtnp, oldbtnr = btn, btnp, btnr
    btn, btnp, btnr = zero, noop, noop
    tick.delay(function()
        btn, btnp, btnr = oldbtn, oldbtnp, oldbtnr
    end, delayt)
end

-- oldspr = spr
-- function spr(n, x, y, w, h, flip_x, flip_y)
--     local function sample()
--         for x = 0, 7 do
--             for y = 0, 7 do
--                 local c = pget(cam.x + x, cam.y + y)
--                 if c > 0 then return c end
--             end
--         end
--         return 0
--     end
--     oldspr(n, x, y, w, h, flip_x, flip_y)
--     -- loop the underlying tiles on an 8x8 sprite. for example if you are perfectly on pixel 64,64 then this will only loop once.
--     local cx0, cx1 = cardinal(x), cardinal(x + 7)
--     local cy0, cy1 = cardinal(y), cardinal(y + 7)
--     for tx = cx0, cx1, 8 do
--         for ty = cy0, cy1, 8 do
--             local maptile = cmget(tx, ty)
--             if maptile > 0 then
--                 -- draw temp sprite which will be covered up by at the last step of the _draw function [[WARNING THIS DOES NOT WORK WITH MULTIPLE SPRITE CALLS. YOU NEED TO TAKE A DIFFERENT APPROACH.]]
--                 oldspr(maptile, cam.x, cam.y)
--                 -- flip()

--                 -- local colour = pget(cam.x, cam.y + 7)
--                 local colour = sample()
--                 -- redraw the sprite doing color clash
--                 for px = 0, 7 do
--                     for py = 0, 7 do
--                         if pget(tx + px, ty + py) > 0 then
--                             pset(tx + px, ty + py, colour)
--                         end
--                     end
--                 end
--             end
--         end
--     end
-- end

--[[
TOKENS REMAINING: 2540
- main menu
- enemies
    - walker: may or may not turn around upon reaching the edge of a platform
    - patroller: walks around until you're within its line of sight, at which point it chases you until it falls off a ledge, is close enough to you to attack, can no longer see you, or dies
    - flyer a: continously flies about, not actively persuing you
    - flyer b: perched and doesn't fly at you until either approached or attacked
    - shooter a: always shoots at whatever angle its rotated
    - shooter b: will aim shots and readjust aim if its target moves
    - final boss
- juice
    - pulse walls
    - bitplane top and bottom
    - walk thru walls (use disable_inputs and sprites will already be masked by fillp) manually edit few wall tiles formerly trees ones.
    - orange arrows should drop within 4 tiles (same for enemies)
    - arrows should bounce upon hit
- checkpoints
]]
