-- Runs before the mod: on first use it writes the default settings (/data/re2core/datos) and declares
-- small compatibility fixes that are applied to the script in memory only, while the game is running.
if json.load_file("re2coop_hunk_config.json") == nil then json.dump_file("re2coop_hunk_config.json", {
    p2_model = "hunk",
    split = true, split_layout = 1, play_mode = "split", ai = false,
    -- "HUNK'y Friend": own inventory, and enemies can see him
    p2_difficulty = "friend", infinite_ammo = false, p2_abilities = false, invulnerable = false, no_grab = false, p2_invisible = false,
    p2_cc = false, p2_free_aim = false, p2_laser = false, offscreen_ind = false, hud_weapons = false,
    install_check = false, reset_rev = 1, defaults_rev = 1, rtm_rev = 1, aggro_rev = 1, mod_version = "1.6.1",
}) end
__patches = {
    -- save without player 2 data: starting loadout the first time in a session, afterwards
    -- whatever he was carrying (on PC the mod asks through a menu)
    { 'if P.want_kit then ok, why = false, "difficulty chosen" end',
      'if P.want_kit or (P.ask_missing and (not st.ps5_kit or #((rec or {}).slots or {}) == 0)) then P.want_kit = true; ok, why = false, "difficulty chosen" end; P.ask_missing = nil; st.ps5_kit = true' },
    -- On PS5 the compiler inlined ShellGeneratorBase.generate into Gun.executeFire, so the mod's hook on it
    -- never runs: player 2's grenade launcher, rocket launcher and flamethrower fired where player 1 was
    -- looking. Hook the method that is really called instead, as the mod already does for bullets.
    { 'for _, gn in ipairs({ "BulletDefaultGenerator", "BulletDefaultExGenerator", "BulletShotGunGenerator", "BulletSparkGenerator", "ThrowGrenadeGenerator" }) do', [[
for _, gn in ipairs({ "BulletGrenadeGenerator", "BulletRocketGenerator", "RadiateDefaultGenerator" }) do
        local gt = sdk.find_type_definition("app.ropeway.weapon.generator." .. gn)
        local last = -1000
        for _, m in ipairs(gt and gt:get_methods() or {}) do
            local pt = m:get_name() == "generateShellProcess" and m:get_num_params() == 1 and m:get_param_types()[1]
            if pt and pt:get_full_name() == "via.mat4" then
                sdk.hook(m, function(args)
                    redirect_shot_matrix(args, 3)
                    if st.hunk == nil or st.frame - last < 60 then return end
                    last = st.frame
                    local s = st.last_shot
                    if s and s.frame == st.frame then
                        log.info(string.format("[ps5] %s: from %.2f %.2f %.2f, direction %.2f %.2f %.2f, target %.2f %.2f %.2f", gn,
                            s.from[1], s.from[2], s.from[3], s.dir[1], s.dir[2], s.dir[3], s.target[1], s.target[2], s.target[3]))
                    else
                        log.info("[ps5] " .. gn .. ": shot not redirected, owner " .. tostring(st.last_gen and st.last_gen.owner) .. "/" .. tostring(st.last_gen and st.last_gen.cur))
                    end
                end, nil)
            end
        end
    end
    for _, gn in ipairs({ "BulletDefaultGenerator", "BulletDefaultExGenerator", "BulletShotGunGenerator", "BulletSparkGenerator", "ThrowGrenadeGenerator" }) do]] },
    -- The mod picks the item closest to player 2 by distance alone, so he could take things from behind a
    -- closed door or a wall. Skip those items; the button then goes to the door.
    { 'st.find_door = find_door', [[
st.find_door = find_door
;(function()
    local seen, noted, SIDE = {}, {}, Vector3f.new(0, 0, 1)
    local function door_between(hp, ip)
        if st.frame - door_cache_frame >= 60 or st.frame < door_cache_frame then find_door() end
        for _, d in ipairs(door_cache) do
            local hit = safe(function()
                local c = d:call("get_Center")
                if math.abs(c.y - hp.y) > 1.8 or (c.x - hp.x) ^ 2 + (c.z - hp.z) ^ 2 > 9 then return false end
                local n = d:call("get_GameObject"):call("get_Transform"):call("get_Rotation") * SIDE
                local l = math.sqrt(n.x * n.x + n.z * n.z)
                if l < 0.5 then return false end
                local nx, nz = n.x / l, n.z / l
                local a = (hp.x - c.x) * nx + (hp.z - c.z) * nz   -- which side of the door each one is on
                local b = (ip.x - c.x) * nx + (ip.z - c.z) * nz
                if a * b >= 0 then return false end
                local t = a / (a - b)
                local x, z = hp.x + (ip.x - hp.x) * t - c.x, hp.z + (ip.z - hp.z) * t - c.z
                if math.abs(x * nz - z * nx) > 1.1 then return false end   -- the line does not go through the frame
                if d:call("get_IsLocked") then return true end
                if d:call("get_IsOpened") then return false end
                local v = safe(function() return d:get_field("_PeekedWork"):call("GetValue", 0):get_field("Value") end)
                return not (type(v) == "number" and v > 0.25)
            end)
            if hit then return true end
        end
        return false
    end
    -- does the ray reach the item (or stop within 45 cm of it: the furniture it sits on)
    local function clear(hp, ip, ha, hb)
        local a, b = Vector3f.new(hp.x, ha, hp.z), Vector3f.new(ip.x, hb, ip.z)
        local ok, h = pcall(cast_ray, a, b)
        if not ok or h == nil then return true end
        return (h.x - ip.x) ^ 2 + (h.z - ip.z) ^ 2 < 0.45 ^ 2
    end
    function st.ps5_reach(si, hp)
        local ok, r = pcall(function()
            local k = si:get_address()
            local s = seen[k]
            if s and st.frame >= s.f and st.frame - s.f < 12 then return s.r end
            local ip = si:call("get_Position")
            local why = door_between(hp, ip) and "closed door"
            if not why and not (clear(hp, ip, hp.y + 1.4, ip.y + 0.15) or clear(hp, ip, hp.y + 0.9, ip.y + 0.15) or clear(hp, ip, hp.y + 1.6, hp.y + 1.6)) then why = "wall" end
            if s == nil then
                local n = 0
                for _ in pairs(seen) do n = n + 1 end
                if n > 200 then seen, noted = {}, {} end
            end
            seen[k] = { f = st.frame, r = not why }
            if why and noted[k] ~= why then
                noted[k] = why
                log.info(string.format("[ps5] item out of reach (%s): player 2 at %.2f %.2f %.2f, item at %.2f %.2f %.2f", why, hp.x, hp.y, hp.z, ip.x, ip.y, ip.z))
            end
            return not why
        end)
        return not ok or r
    end
end)()]] },
    { 'if ok and d and d < bd then best, bd = si, d end', 'if ok and d and d < bd and st.ps5_reach(si, hp) then best, bd = si, d end' },
    -- same rule for the on-screen marker of the item the button will use
    { 'if o then o.item = true; o.dy = math.abs(p.y - hp.y) end', 'if o then o.item = o.d > 1.7 or st.ps5_reach(si, hp); o.dy = math.abs(p.y - hp.y) end' },
    -- Player 2's camera went through walls: a single ray was cast from a point already moved 40 to 49 cm
    -- towards the shoulder, which next to a wall is on the other side of it. Start from the body instead:
    -- first how far the shoulder can move, then how far back, with a fan of rays and the wall filter player 1's
    -- camera uses.
    { 'p2c.P2CAM = P2CAM', [[
p2c.P2CAM = P2CAM
;(function()
    local W = { k = 1, n = 0, told = -1000 }   -- k: share of the shoulder offset that is free
    local SIG = "castRay(via.vec3, via.vec3, via.physics.FilterInfo)"
    local GAP, R, UP = 0.2, 0.18, 0.13         -- distance to the wall, half width and half height of the camera (m)
    local function setup()
        if W.filter or st.frame < (W.try or 0) then return end
        W.try = st.frame + 60
        W.filter = safe(function() return sdk.find_type_definition("app.Collision.CollisionSystem.Filter"):get_field("TerrainCameraHit"):get_data(nil):add_ref() end)
        W.skip = safe(function() return sdk.find_type_definition("app.Collision.CollisionSystem.Attribute"):get_field("TaIgnoreCamera"):get_data(nil) end)
        if type(W.skip) ~= "number" then W.skip = 0 end
        if W.filter then log.info(string.format("[ps5] camera 2: wall filter, layer %s, mask %s, ignored attribute %s", tostring(safe(function() return W.filter:call("get_Layer") end)), tostring(safe(function() return W.filter:call("get_MaskBits") end)), tostring(W.skip)))
        elseif not W.nofilter then W.nofilter = true log.info("[ps5] camera 2: no wall filter, using the default ray") end
    end
    -- distance to the first wall between two points, or nil
    local function ray(ax, ay, az, bx, by, bz)
        local a, b, h = Vector3f.new(ax, ay, az), Vector3f.new(bx, by, bz), nil
        if W.filter and W.checker then
            local r = W.checker:call(SIG, a, b, W.filter)
            if r == nil or (r:get_field("MaterialAttribute") or 0) & W.skip ~= 0 then return nil end
            h = r:get_field("Position")
        else
            h = cast_ray(a, b)
        end
        return h and math.sqrt((h.x - ax) ^ 2 + (h.y - ay) ^ 2 + (h.z - az) ^ 2)
    end
    -- how far one can go from a along d (unit vector), up to len; u and v are the sides
    local function free(a, d, len, u, v)
        local best, l = len, len + GAP
        for i = 0, 4 do
            local p, q = 0, 0
            if i == 1 then p = R elseif i == 2 then p = -R elseif i == 3 then q = UP elseif i == 4 then q = -UP end
            local t = ray(a.x, a.y, a.z, a.x + d[1] * l + u[1] * p + v[1] * q, a.y + d[2] * l + u[2] * p + v[2] * q, a.z + d[3] * l + u[3] * p + v[3] * q)
            if t then best = math.min(best, t * l / math.sqrt(l * l + p * p + q * q) - GAP) end
        end
        return math.max(0, best)
    end
    -- returns the corrected shoulder point and the maximum distance back (nil: nothing to correct)
    function st.ps5_cam(pivot, dist, fx, fy, fz)
        if W.off then return pivot, nil end
        local ok, p, lim = pcall(function()
            local ax, az = p2c.piv[1], p2c.piv[3]
            local ox, oz = pivot.x - ax, pivot.z - az
            local side = math.sqrt(ox * ox + oz * oz)
            local first = W.f ~= st.frame
            if first then
                W.f = st.frame
                setup()
                local c = comp(st.hunk, "app.ropeway.survivor.player.PlayerCondition")
                W.checker = c and safe(function() return c:call("get_WallHitChecker") end)
                local k = 1
                if side > 0.02 then
                    k = free({ x = ax, y = pivot.y, z = az }, { ox / side, 0, oz / side }, side, { -oz / side, 0, ox / side }, { 0, 1, 0 }) / side
                end
                W.k = k < W.k and k or W.k + (k - W.k) * 0.08   -- moves in at once, comes back slowly
            end
            local q = Vector3f.new(ax + ox * W.k, pivot.y, az + oz * W.k)
            if first then
                local h = math.max(0.01, math.sqrt(fx * fx + fz * fz))
                local u = { -fz / h, 0, fx / h }
                local v = { -fy * fx / h, h, -fy * fz / h }
                local t = free(q, { -fx, -fy, -fz }, dist, u, v)
                W.before, W.now = W.now, t < dist and math.max(0.05, t) or nil
                if (W.now or W.k < 0.95) and W.n < 12 and st.frame - W.told > 240 then
                    W.n, W.told = W.n + 1, st.frame
                    log.info(string.format("[ps5] camera 2: shoulder %.2f of %.2f, back %.2f of %.2f, player 2 at %.2f %.2f %.2f", side * W.k, side, W.now or dist, dist, ax, p2c.piv[2], az))
                end
            end
            return q, W.now
        end)
        if ok then return p, lim end
        W.off = true
        log.info("[ps5] camera 2: wall check off: " .. tostring(p))
        return pivot, nil
    end
    -- the camera moves in over a few frames so a door frame does not make it jump; if the wall is still
    -- there on the second frame, do not let it through
    function st.ps5_cam_hold(cd)
        if not W.off and W.now and W.before and cd > W.now then return W.now end
        return cd
    end
end)()]] },
    { 'local want_pos = Vector3f.new(pivot.x - fx * dist, pivot.y - fy * dist, pivot.z - fz * dist)', [[
local ps5_lim
    pivot, ps5_lim = st.ps5_cam(pivot, dist, fx, fy, fz)
    local want_pos = Vector3f.new(pivot.x - fx * dist, pivot.y - fy * dist, pivot.z - fz * dist)]] },
    { 'local cd = p2c.cam_d or target', [[
if ps5_lim and ps5_lim < target then target = ps5_lim end
    local cd = p2c.cam_d or target]] },
    { 'if cd > dist then cd = dist end', 'if cd > dist then cd = dist end\n    cd = st.ps5_cam_hold(cd)' },
    -- Doors and player 2. On PS5 the opening speed is added every frame, so a speed of 1.0 opens the whole
    -- door from one frame to the next. When running, use the game's own burst (requestForceOpen, what player 1
    -- does); when walking, the starting speed the game gives player 1.
    { 'st.door_peek = DP   -- (dev bridge)', [[
st.door_peek = DP   -- (dev bridge)
st.ps5_door_n = 0
function st.ps5_door_log(d, how, extra)
    if st.ps5_door_n >= 25 then return end
    st.ps5_door_n = st.ps5_door_n + 1
    log.info(string.format("[ps5] door: %s, %s%s", how, tostring(safe(function() return d:call("get_GameObject"):call("get_Name") end)), extra or ""))
end
function st.ps5_door_push(d, hp, jog)
    local side = d:call("calcSide", hp)
    local how, first = "walking", (st.door_peek.tries or 0) == 0
    if jog and (side == 0 or side == 1) and safe(function() return d:call("requestForceOpen", side) end) == true then
        how = "running, burst open"
    else
        d:call("setPeeked", true, side, 1, false)
        d:call("setOpenSpeed", 0.01)
        -- once per push: it also starts what the door sets off. A lever door does not give way like this, and the
        -- mod insists for 40 frames before using the lever
        if first then pcall(d.call, d, "onOpened") end
    end
    st.ps5_door_follow(d, jog and 0.012 or 0.008)
    if first then st.ps5_door_log(d, how, ", side " .. tostring(side)) end
end
-- The push alone opens two thirds of the way; player 1's body does the rest while walking through. Player 2
-- could get stuck against a half-open door, so keep a minimum speed until it is fully open.
local KD = nil
local function work(d) return d:get_field("_PeekedWork"):call("GetValue", 0) end
function st.ps5_door_follow(d, min) KD = { d = d:add_ref(), min = min, from = st.frame } end
function st.ps5_door_keep()
    local k = KD
    if k == nil then return end
    local ok, go_on = pcall(function()
        local age = st.frame - k.from
        if age < 0 or age > 240 then return false end
        local rno = k.d:get_field("_PeekedRno")
        if rno ~= 2 then return age < 5 end
        local w = work(k.d)
        local v, sp = w:get_field("Value"), w:get_field("Speed")
        if v >= 0.98 then return false end
        if sp < k.min then k.d:call("setOpenSpeed", k.min) end
        return true
    end)
    if not ok or not go_on then KD = nil end
end
-- pushed while not closed: reopen it if it was closing, finish opening it if it stopped half way
function st.ps5_door_half(d, hp, jog, rno)
    if KD ~= nil then return end
    local v = work(d):get_field("Value")
    if v >= 0.95 then return end
    if rno == 3 then
        local side = d:call("calcSide", hp)
        d:call("setPeeked", true, side, 1, true)
    elseif rno ~= 2 then return end
    st.ps5_door_follow(d, jog and 0.012 or 0.008)
    st.ps5_door_log(d, rno == 3 and "was closing, reopened" or "half open, opened", string.format(", open %.2f", v))
end]] },
    { 'function st.door_push_tick()\n', 'function st.door_push_tick()\n    st.ps5_door_keep()\n' },
    { 'if pushing and (rno == 0 or rno == 1) then', [[
if pushing and (rno == 2 or rno == 3) then pcall(st.ps5_door_half, d, hp, jog, rno) end
    if pushing and (rno == 0 or rno == 1) then]] },
    { 'pcall(d.call, d, "setPeeked", true, d:call("calcSide", hp), 1, false)', [[
local okp, errp = pcall(st.ps5_door_push, d, hp, jog)
        if not okp then st.ps5_door_log(d, "error", ": " .. tostring(errp)) end]] },
    -- with the button: requestOpenByLever checks whether player 1 is running and moves player 1's arm
    { 'if safe(function() return door:call("requestOpenByLever", side) end) ~= true then return false end\n    pcall(door.call, door, "setOpenSpeed", 1.0)', [[
local peek = safe(function() return door:get_field("_PeekedWork") end)
    if safe(function() return door:call(peek and "requestForceOpen" or "requestOpenByLever", side) end) ~= true then return false end
    if peek and st.ps5_door_follow then st.ps5_door_follow(door, 0.012) end
    if st.ps5_door_log then st.ps5_door_log(door, peek and "with the button" or "with the button, lever", ", side " .. tostring(side)) end]] },
    { 'pcall(door.call, door, "setOpenSpeed", speed > 2.5 and 1.0 or 0.8)', 'pcall(door.call, door, "setOpenSpeed", speed > 2.5 and 0.0275 or 0.016)' },
    -- Player 2's icons. Scaling the whole view of each icon pushed them 1.5 times away from the centre of the
    -- screen on PS5. Do it as for player 1's: leave the view alone, set the position directly and scale only the
    -- icon itself, by the amount that keeps the circle round.
    { 'local FI_RANGE, FI_BUTTON = 4.5, "<icon R_DF>"', [[
-- the marker shows from about 2.4 m, the button at arm's reach, as for player 1
    local FI_RANGE, FI_BUTTON = 2.7, "<icon R_DF>"
    D.ps5_near, D.ps5_hand, D.ps5_ipos, D.ps5_p1 = 2.4, 1.45, {}, {}
    -- has this panel finished its animation? (the state name stays set at the end)
    function D.ps5_anim_end(e, name, since)
        local age = st.frame - since
        if age > 45 or age < 0 then return true end
        if age < 3 then return false end
        if safe(function() return e:call("get_PlayState") end) ~= name then return true end
        local f, last = safe(function() return e:call("get_PlayFrame") end), safe(function() return e:call("get_StateFinishFrame") end)
        return type(f) == "number" and type(last) == "number" and last > 0 and f >= last - 0.01
    end
    -- where the game puts a door's icon (the handle, on the viewer's side)
    function D.ps5_door_pos(d, hp)
        local c = d:call("get_Center")
        local side = d:call("calcSide", hp)
        local p = (side == 0 or side == 1) and safe(function() return d:call("calcIconPos", side) end)
        if p and (p.x - c.x) ^ 2 + (p.z - c.z) ^ 2 < 4 and math.abs(p.y - c.y) < 2.5 then return p.x, p.y, p.z end
        return c.x, c.y + 1.1, c.z
    end
    -- where the game puts an item's icon: as seen on player 1's, otherwise the top of the item
    function D.ps5_item_pos(it, si, go, p)
        local l = D.ps5_ipos[go:get_address()]
        if l then return p.x + l[1], p.y + l[2], p.z + l[3] end
        if it.top == nil then
            local t = safe(function() return si:call("get_MeshTop") end)
            it.top = t and (t.x - p.x) ^ 2 + (t.z - p.z) ^ 2 < 1 and math.abs(t.y - p.y) < 1 and { t.x - p.x, t.y - p.y, t.z - p.z } or { 0, 0.2, 0 }
        end
        return p.x + it.top[1], p.y + it.top[2], p.z + it.top[3]
    end
    -- watches player 1's icons: learns their positions and logs their distances and animations
    function D.ps5_p1_show()
        for _, w in ipairs(D.ps5_p1) do
            if w.hide then
                w.hide = nil
                pcall(function() w.b:get_field("PanelNewCameraMode"):call("set_Visible", true) end)
            end
        end
    end
    function D.ps5_p1_watch(hp)
        if #D.ps5_p1 == 0 then return end
        local pp
        for _, w in ipairs(D.ps5_p1) do
            pcall(function()
                local b = w.b
                if not valid(b) then return end
                -- the game also shows player 1 the icons of what player 2 is next to: hide those
                local hide = w.hide == true   -- (unchanged while it fades out)
                if b:call("get_IsDraw") == true then
                    pp = pp or p1_go():call("get_Transform"):call("get_Position")
                    local q = b:call("get_GameObject"):call("get_Transform"):call("get_Position")
                    hide = (q.x - pp.x) ^ 2 + (q.z - pp.z) ^ 2 > 9 and (q.x - hp.x) ^ 2 + (q.z - hp.z) ^ 2 < 9
                end
                if hide ~= (w.hide == true) then
                    w.hide = hide
                    local m = b:get_field("PanelNewCameraMode")
                    if m then m:call("set_Visible", not hide) end
                end
                local k = b:call("get_IsDraw") == true and b:call("get_ButtonTypeValue") or 0
                if k == w.k then return end
                w.k = k
                local par = b:call("get_ParentObject")
                if par == nil then return end
                local q = b:call("get_GameObject"):call("get_Transform"):call("get_Position")
                local o = par:call("get_Transform"):call("get_Position")
                if k ~= 0 and (q.x - o.x) ^ 2 + (q.y - o.y) ^ 2 + (q.z - o.z) ^ 2 < 1 then D.ps5_ipos[par:get_address()] = { q.x - o.x, q.y - o.y, q.z - o.z } end
                if (D.ps5_p1_n or 0) >= 40 then return end
                D.ps5_p1_n = (D.ps5_p1_n or 0) + 1
                pp = pp or p1_go():call("get_Transform"):call("get_Position")
                local m, i = b:get_field("PanelNewCameraMode"), b:get_field("PanelNewCameraIconMain")
                log.info(string.format("[ps5] icon 1: type %s at %.2f m, height %.2f, %s, %s / %s", tostring(k), math.sqrt((q.x - pp.x) ^ 2 + (q.z - pp.z) ^ 2), q.y - o.y,
                    tostring(par:call("get_Name")), tostring(m and m:call("get_PlayState")), tostring(i and i:call("get_PlayState"))))
            end)
        end
    end
    -- Player 2's icons with the game's own animations (FloatIconBehavior.lateUpdate): FADE_IN to appear, OtoB
    -- from marker to button, BtoO back, FADE_OUT before turning off. Each target keeps its own copy.
    function D.ps5_icons(vp, kx, ky, hp, aiming, H)
        local by, live = {}, {}
        for i = 1, FI.N do
            local s = FI.pool[i]
            if s and not valid(s.go) then FI.pool[i] = nil; s = nil end
            if s and s.key and not s.shown then s.key = nil end   -- (turned off by a menu or a scene)
            if s and s.key then by[s.key] = s end
        end
        for _, c in ipairs(aiming and {} or FI.cand) do
            local s = by[c.key]
            if s == nil and c.d <= D.ps5_near then
                for i = 1, FI.N do
                    if FI.pool[i] == nil or FI.pool[i].key == nil then s = H.build(i); break end
                end
            end
            local el = s and H.elements(s)
            if el then
                local kind = c.key == FI.target and c.d <= D.ps5_hand and "BUTTON" or "OBJECT"
                if s.key == nil then
                    s.key, s.kind, s.anim, s.out, s.shown = c.key, kind, nil, nil, true
                    by[c.key] = s
                    H.state(el.main, "NEW_CAMERA")
                    H.vis(el.main, true); H.vis(el.new, true); H.vis(el.old, false); H.vis(el.sight, false)
                    H.state(el.rot, "DEFAULT")
                    if s.txt ~= FI_BUTTON and el.icon and pcall(el.icon.call, el.icon, "set_Message", sdk.create_managed_string(FI_BUTTON)) then s.txt = FI_BUTTON end
                    pcall(el.sub.call, el.sub, "set_PlayState", kind)
                    pcall(el.new.call, el.new, "set_PlayState", "FADE_IN")
                    pcall(el.new.call, el.new, "set_PlayFrame", 0.0)
                    pcall(D.ps5_icon_set, el, kx, ky)
                    pcall(s.gui.call, s.gui, "set_RenderOutputID", D.P2_OUT)
                    pcall(s.go.call, s.go, "set_DrawSelf", true)
                elseif s.out then
                    s.out = nil
                    pcall(el.new.call, el.new, "set_PlayState", "FADE_IN")
                end
                if s.kind ~= kind then
                    s.kind, s.anim = kind, { kind == "BUTTON" and "OtoB" or "BtoO", st.frame }
                    pcall(el.sub.call, el.sub, "set_PlayState", s.anim[1])
                end
                s.cand, s.miss, live[s] = c, 0, true
            end
        end
        for i = 1, FI.N do
            local s = FI.pool[i]
            local el = s and s.key and s.el
            if el then
                if not live[s] then
                    if FI.R and FI.R.at == st.frame then s.miss = (s.miss or 0) + 1 end
                    if not s.out and (aiming or s.miss >= 2) then
                        s.out = st.frame
                        pcall(el.new.call, el.new, "set_PlayState", "FADE_OUT")
                    end
                end
                if s.anim and s.anim[1] == "BtoO" and D.ps5_anim_end(el.sub, "BtoO", s.anim[2]) then
                    s.anim = nil
                    pcall(el.sub.call, el.sub, "set_PlayState", "OBJECT")
                end
                if s.out and D.ps5_anim_end(el.new, "FADE_OUT", s.out) then
                    pcall(s.go.call, s.go, "set_DrawSelf", false)
                    s.shown, s.key, s.out, s.anim = false, nil, nil, nil
                else
                    pcall(function()
                        local x, y, z = s.cand.pos.x, s.cand.pos.y, s.cand.pos.z
                        if s.cand.door then
                            local ok, a, b, c = pcall(D.ps5_door_pos, s.cand.door, hp)   -- (follows the handle while it opens)
                            if ok then x, y, z = a, b, c end
                        end
                        local a = vp * Vector4f.new(x, y, z, 1.0)
                        local X, Y = -4000, -4000
                        if a.w > 0.05 then X, Y = (a.x / a.w + 1) * 960, (1 - a.y / a.w) * 540 end
                        el.main:call("set_Position", Vector3f.new(X, Y, 0))
                        local k = el.new:call("get_Scale")
                        if math.abs(k.x - kx) > 0.001 or math.abs(k.y - ky) > 0.001 then el.new:call("set_Scale", Vector3f.new(kx, ky, 1)) end
                    end)
                    if st.frame % 30 == 0 then pcall(s.gui.call, s.gui, "set_RenderOutputID", D.P2_OUT) end
                end
            end
        end
    end
    function D.ps5_icon_k()
        local r = (SPLIT_REGIONS[st.split_layout] or SPLIT_REGIONS[1]).p1
        local q = (r[4] - r[2]) / (r[3] - r[1])
        if q > 1 then return q ^ 0.75, q ^ -0.25 end
        return q ^ -0.25, q ^ 0.75
    end
    function D.ps5_icon_set(el, kx, ky)
        el.view:call("set_Scale", Vector3f.new(1, 1, 1))
        el.view:call("set_Position", Vector3f.new(0, 0, 0))
        el.new:call("set_Scale", Vector3f.new(kx, ky, 1))
    end
    -- visible from player 2's head? tol: how far short of the point the ray may stop
    function D.ps5_sees(hp, x, y, z, tol)
        for _, h in ipairs({ 1.55, 1.1 }) do
            local ok, hit = pcall(cast_ray, Vector3f.new(hp.x, hp.y + h, hp.z), Vector3f.new(x, y, z))
            if not ok or hit == nil or (hit.x - x) ^ 2 + (hit.y - y) ^ 2 + (hit.z - z) ^ 2 < tol * tol then return true end
        end
        return false
    end]] },
    { 'if on then kx, ky = D.hud_k() end\n        for _, pnl in ipairs(P1.list) do', 'if on then kx, ky = D.ps5_icon_k() end\n        for _, pnl in ipairs(P1.list) do' },
    { 'local kx, ky = D.hud_k()\n            for _, f in ipairs(FI_P1_PANELS) do', 'local kx, ky = D.ps5_icon_k()\n            for _, f in ipairs(FI_P1_PANELS) do' },
    { 'el.view:call("set_Scale", Vector3f.new(kx, ky, 1))\n                                el.view:call("set_Position", Vector3f.new(0, 0, 0))', 'D.ps5_icon_set(el, kx, ky)' },
    { 'local mx, my = X / kx, Y / ky', 'local mx, my = X, Y' },
    { 'if M.half ~= "full" then kx, ky = D.hud_k("p2") end\n        pcall(function()\n            el.view:call("set_Scale", Vector3f.new(kx, ky, 1))\n            el.view:call("set_Position", Vector3f.new(0, 0, 0))\n            el.main:call("set_Position", Vector3f.new(X / kx, Y / ky, 0))', [[
if M.half ~= "full" then kx, ky = D.ps5_icon_k() end
        pcall(function()
            D.ps5_icon_set(el, kx, ky)
            el.main:call("set_Position", Vector3f.new(X, Y, 0))]] },
    -- Items and doors behind walls were shown, and doors already open.
    { 'add(dr, c.x, c.y, c.z, 1.1)', [[
if (c.x - hp.x) ^ 2 + (c.z - hp.z) ^ 2 > FI_RANGE * FI_RANGE or math.abs(c.y - hp.y) >= 2.0 then return end
                local v = safe(function() return dr:get_field("_PeekedWork"):call("GetValue", 0):get_field("Value") end)
                if type(v) == "number" and v > 0.3 then return end
                if not D.ps5_sees(hp, c.x, c.y + 1.1, c.z, 0.75) then return end
                local o = add(dr, c.x, c.y, c.z, 1.1)
                if o then o.door = dr end]] },
    { 'local o = add(si, p.x, p.y, p.z, 0.2)', [[
if dx * dx + dz * dz > 1.7 ^ 2 and not D.ps5_sees(hp, p.x, p.y + 0.15, p.z, 0.45) then return end
                    if dx * dx + dz * dz <= 1.7 ^ 2 and not st.ps5_reach(si, hp) then return end
                    local o = add(si, p.x, p.y, p.z, 0.2)
                    if o then o.pos = Vector3f.new(D.ps5_item_pos(it, si, go, p)) end]] },
    -- collect player 1's icons
    { 'local b = l:call("get_Item", i)\n                    for _, f in ipairs(FI_P1_PANELS) do', [[
local b = l:call("get_Item", i)
                    if i == 0 then
                        D.ps5_p1_old, D.ps5_p1 = {}, {}
                        for _, w in ipairs(D.ps5_p1_prev or {}) do D.ps5_p1_old[w.b:get_address()] = w end
                        D.ps5_p1_prev = D.ps5_p1
                    end
                    D.ps5_p1[#D.ps5_p1 + 1] = D.ps5_p1_old[b:get_address()] or { b = b:add_ref(), k = 0 }
                    for _, f in ipairs(FI_P1_PANELS) do]] },
    { 'function D.fi_off() for', 'function D.fi_off() D.ps5_p1_show() for' },
    -- when aiming, icons fade out instead of vanishing
    { 'and not (st.ig and st.ig.open) and not hunk_is_aiming()\n        if not want or D.cam == nil then D.fi_off(); return end', [[
and not (st.ig and st.ig.open)
        if not want or D.cam == nil then D.fi_off(); return end]] },
    { 'local kx, ky = D.hud_k("p2")\n        local used = 0', [[
local kx, ky = D.ps5_icon_k()
        if #FI.cand > 0 and (FI.ps5_n or 0) < 15 and st.frame >= (FI.ps5_at or 0) then
            FI.ps5_n, FI.ps5_at = (FI.ps5_n or 0) + 1, st.frame + 300
            local s, c = FI.pool[1], FI.cand[1]
            local a, err = nil, nil
            local okv, r = pcall(function() return vp * Vector4f.new(c.pos.x, c.pos.y, c.pos.z, 1.0) end)
            if okv then a = r else err = r end
            log.info(string.format("[ps5] icons 2: %d near, doors %d, %s, copy %s, ready %s, parts %s, visible %s", #FI.cand, #door_cache,
                a and string.format("at %.2f %.2f w %.2f", a.x / a.w, a.y / a.w, a.w) or ("no position: " .. tostring(err)),
                s and "yes" or "no", tostring(s and safe(function() return s.gui:call("get_Ready") end)), s and s.el and (s.el.icon and "yes" or "no button") or "no", tostring(s and s.shown)))
        end
        D.ps5_p1_watch(hp)
        D.ps5_icons(vp, kx, ky, hp, hunk_is_aiming(), { build = fi_build, elements = fi_elements, state = sc_state, vis = sc_vis })
        do return end
        local used = 0]] },
    -- Player 2's shots gave their own view no recoil: the mod only keeps them from moving player 1's camera.
    -- Do for camera 2 what the game does for player 1's (PlayerCameraController.updateRecoil and syncRecoil,
    -- MainCameraController.updateCameraShake), with the values of the weapon that fired.
    { "-- Player 2's shots shake / kick the shared camera", [[
;(function()
    local K, S = nil, {}                       -- the kick in progress, the shakes in progress
    local oy, op = 0, 0                        -- how much of it is in p2c.yaw and p2c.pitch right now
    local n = { p1 = 0, p2 = 0, shake = 0, bad = 0 }
    local OFF = {}
    local function bad(what, err)
        n.bad = n.bad + 1
        if n.bad <= 5 then log.info("[ps5] recoil 2, " .. what .. ": " .. tostring(err)) end
    end
    local function curve(c, t) return c and c:call("evaluate", t) or 0 end
    local function off(name)                   -- where a field of the shake is, from the start of the object
        if OFF[name] == nil then OFF[name] = sdk.find_type_definition("app.ropeway.camera.CameraShakeTimer"):get_field(name):get_offset_from_base() end
        return OFF[name]
    end
    local AXES = { "TranslationXRange", "TranslationYRange", "TranslationZRange", "RotationXRange", "RotationYRange", "RotationZRange" }
    local function period(s) return math.max(1, math.floor(s.from + math.random() * s.size)) end
    local function add_shake(o)
        if safe(function() return o:get_type_definition():get_full_name() end) ~= "app.ropeway.camera.CameraShakeTimer" then return end
        local opt = sdk.get_managed_singleton("app.ropeway.OptionManager")
        if opt and (safe(function() return opt:call("getOptionData", 12) end) or 0) ~= 0 then return end   -- "camera shake" option
        local life = o:get_field("LifeTime")
        if not life or life <= 0 or o:get_field("UseDistanceAttenuation") or o:get_field("UseAngleAttenuation") then return end
        local s = { t = 0, life = life, fade = o:get_field("UseLifeAttenuation"), from = o:read_dword(off("Period")), size = o:read_dword(off("Period") + 4), v = {} }
        local c = o:get_field("HasCurveData") and o:get_field("LifeCurve")
        if c then s.curve = c:add_ref(); s.last = c:call("get_MaxTime") or 1 end
        for i, a in ipairs(AXES) do
            local lo, size = o:read_float(off(a)), o:read_float(off(a) + 4)
            local to = lo + math.random() * size
            s.v[i] = { lo = lo, size = size, to = to, amp = to / 2, mid = to / 2, up = to > 0, t = 0, p = period(s), now = 0 }
        end
        if #S >= 8 then table.remove(S, 1) end
        S[#S + 1] = s
        if n.shake < 6 then
            n.shake = n.shake + 1
            log.info(string.format("[ps5] shake 2: %.0f frames, period %d+%d, up to %.4f %.4f %.4f m, %.4f %.4f %.4f rad", life, s.from, s.size, s.v[1].lo + s.v[1].size, s.v[2].lo + s.v[2].size,
                s.v[3].lo + s.v[3].size, s.v[4].lo + s.v[4].size, s.v[5].lo + s.v[5].size, s.v[6].lo + s.v[6].size))
        end
    end
    -- a shot reached the camera
    function st.ps5_kick(what, args)
        if what ~= "entryCameraRecoil" and what ~= "entryRecoil" and what ~= "entryCameraShake" then return end
        local ok, err = pcall(function()
            local two = st.hunk ~= nil and is_hunk_owner((current_owner()))
            if what == "entryCameraShake" then
                if two and p2c.active then add_shake(sdk.to_managed_object(args[3])) end
                return
            end
            if not two and n.p1 >= 12 then return end
            local o = sdk.to_managed_object(args[3])
            local k = { yaw = o:get_field("Yaw"), pitch = o:get_field("Pitch"), len = o:get_field("CurveTime"), input = o:get_field("InputTime"), t = 0 }
            local who = two and "p2" or "p1"
            if n[who] < 12 then
                n[who] = n[who] + 1
                local c = o:get_field("Curve")
                log.info(string.format("[ps5] recoil %s: yaw %.4f, pitch %.4f, %.2f s, stick after %.2f s, curve %.2f %.2f %.2f %.2f %.2f", two and "2" or "1", k.yaw, k.pitch, k.len, k.input,
                    curve(c, 0), curve(c, 0.25), curve(c, 0.5), curve(c, 0.75), curve(c, 1)))
            end
            if two and p2c.active and k.len > 0 then
                k.curve = o:get_field("Curve"):add_ref()
                K, oy, op = k, 0, 0            -- what is left of the previous kick stays in the view, as in the game
            end
        end)
        if not ok then bad(what, err) end
    end
    -- before the stick moves the view: take the kick out
    function st.ps5_kick_out()
        p2c.yaw, p2c.pitch = p2c.yaw - oy, p2c.pitch - op
        oy, op = 0, 0
    end
    -- after: advance it and put it back
    function st.ps5_kick_in(dt, push)
        local k = K
        if k then
            local ok, err = pcall(function()
                local turned = push > 0.3 and k.t >= k.input   -- the player took over: the view stays where it is
                if not turned then k.t = math.min(k.len, k.t + dt) end
                local v = curve(k.curve, k.t / k.len)
                oy = -v * k.yaw
                op = math.max(-1.0, math.min(0.9, p2c.pitch + v * k.pitch)) - p2c.pitch
                p2c.yaw, p2c.pitch = p2c.yaw + oy, p2c.pitch + op
                if turned or k.t >= k.len then K, oy, op = nil, 0, 0 end
            end)
            if not ok then K, oy, op = nil, 0, 0; bad("kick", err) end
        end
        if #S == 0 then p2c.ps5_shake = nil return end
        local ok, err = pcall(function()
            local sum, f = { 0, 0, 0, 0, 0, 0 }, dt * 60
            for i = #S, 1, -1 do
                local s = S[i]
                s.t = s.t + f
                if s.t >= s.life then table.remove(S, i) else
                    local rate = 1
                    if s.fade then rate = s.curve and curve(s.curve, s.t / s.life * s.last) or 1 - s.t / s.life end
                    for a, w in ipairs(s.v) do
                        w.t = w.t + f
                        while w.t >= w.p do
                            w.t, w.p = w.t - w.p, period(s)
                            local old = w.to
                            w.to = w.up and w.lo + math.random() * (old - w.lo) or old + math.random() * (w.lo + w.size - old)
                            w.amp, w.up = (old - w.to) / 2, not w.up
                            w.mid = old - w.amp
                        end
                        sum[a] = sum[a] + (w.mid + w.amp * math.cos(math.pi * w.t / w.p)) * rate
                    end
                end
            end
            p2c.ps5_shake = sum
        end)
        if not ok then S, p2c.ps5_shake = {}, nil; bad("shake", err) end
    end
    -- the shake only moves the picture, not where player 2 aims
    function st.ps5_shaken()
        local s = p2c.ps5_shake
        if s == nil then return p2c.pos, p2c.rot end
        local m = p2c.rot * Vector3f.new(s[1], s[2], s[3])
        local function turn(a, x, y, z) local h = math.sin(a / 2) return Quaternion.new(math.cos(a / 2), x * h, y * h, z * h) end
        return Vector3f.new(p2c.pos.x + m.x, p2c.pos.y + m.y, p2c.pos.z + m.z), p2c.rot * turn(s[5], 0, 1, 0) * turn(s[4], 1, 0, 0) * turn(s[6], 0, 0, 1)
    end
end)()
-- Player 2's shots shake / kick the shared camera]] },
    { 'if st.hunk ~= nil and is_hunk_owner((current_owner())) then\n                        skipped = true', [[
st.ps5_kick(spec[2], args)
                    if st.hunk ~= nil and is_hunk_owner((current_owner())) then
                        skipped = true]] },
    { 'local function update_p2cam(dt)', 'local function update_p2cam(dt)\n    st.ps5_kick_out()' },
    { 'p2c.yaw = st.ride_yaw(p2c.yaw, aiming, "p2c") end', 'p2c.yaw = st.ride_yaw(p2c.yaw, aiming, "p2c") end\n    st.ps5_kick_in(dt, push)\n    --' },
    { 'local lp = inv * Vector3f.new(p2c.pos.x - pp.x, p2c.pos.y - pp.y, p2c.pos.z - pp.z)', [[
local ps5_pos, ps5_rot = st.ps5_shaken()
        local lp = inv * Vector3f.new(ps5_pos.x - pp.x, ps5_pos.y - pp.y, ps5_pos.z - pp.z)]] },
    { 'inv * p2c.rot', 'inv * ps5_rot' },
    -- PS5 only: the DualSense of player 2. The game drives one controller: the resistance of the triggers,
    -- the motors and the light bar all follow player 1. st.ps5_pad does the same for the second one.
    { "-- Keep the second pad from becoming P1's \"active user\" device.", [[
;(function()
    local K = { depth = 0, list = {}, on = false, said = {}, own = {}, stat = { trig = 0, vib = 0, fine1 = 0, fine2 = 0, stuck = 0 } }
    st.ps5_pad = K
    K.SILENT = 3    -- the game plays its fine vibration on wave 0 of 4; the others carry nothing
    K.HOLD = 0.5    -- seconds the fine vibration stays with the player who caused it
    local function say_once(k, t) if not K.said[k] then K.said[k] = true; log.info("[ps5] " .. t) end end
    local function bad(what, err) say_once("bad" .. what, what .. " of player 2 failed: " .. tostring(err)) end
    local function single(n) return sdk.get_managed_singleton(n) end
    local function same(o, addr) return o ~= nil and sdk.to_int64(addr) & 0xFFFFFFFFFFFF == o:get_address() & 0xFFFFFFFFFFFF end
    -- player 2's controller, and whether it is a DualSense
    function K.dev()
        local s = st.p2_src
        if st.hunk == nil or s == nil or s.kind ~= "game" or type(s.dev) ~= "userdata" or st.ai_partner() then return nil, false end
        local a = s.dev:get_address()
        if K.addr ~= a then
            local td = s.dev:get_type_definition()
            K.addr, K.ds = a, td ~= nil and td:is_a("via.hid.DualSenseDevice")
            log.info("[ps5] controller 2: " .. (td and td:get_full_name() or "?"))
        end
        return s.dev, K.ds
    end

    -- Triggers. The game's own code for the weapon in hand runs for player 2 too, on player 2's controller:
    -- the device it writes to is changed while it runs, and put back.
    local TM = "hikako.AdaptiveTriggerManager"
    local function enter()
        local dev, ds = K.dev()
        if not ds then return false end
        if K.depth == 0 then
            local m = single(TM)
            if m == nil then return false end
            K.mgr, K.real = m, m:call("get_TargetDevice")
            m:call("set_TargetDevice", dev)
            K.thread, K.since = thread.get_id(), st.frame
        end
        K.depth = K.depth + 1
        return true
    end
    local function leave()
        if K.depth == 0 then return end
        K.depth = K.depth - 1
        if K.depth == 0 then K.mgr:call("set_TargetDevice", K.real); K.mgr, K.real, K.thread = nil, nil, nil end
    end
    local function busy() return K.depth > 0 and K.thread == thread.get_id() end
    local function his(addr)
        if st.hunk == nil then return false end
        local h = st.hunk:get_address()
        if K.own_of ~= h then K.own_of, K.own = h, {} end
        local r = K.own[addr]
        if r == nil then
            local go = safe(function() return sdk.to_managed_object(addr):call("get_GameObject") end)
            if go == nil then return is_hunk_owner(st.owners[addr]) end
            r = go:get_address() == h
            K.own[addr] = r
        end
        return r
    end
    local function hook(tn, mn, pre, post)
        local td = sdk.find_type_definition(tn)
        local m = td and td:get_method(mn)
        if m then sdk.hook(m, pre, post) else log.info("[ps5] missing: " .. tn .. "." .. mn) end
    end
    for _, n in ipairs({ "update", "requestReset" }) do
        hook("hikako.PlayerAdaptiveTriggerController", n, function(args)
            if not his(sdk.to_int64(args[2])) then return end
            local ok, on = pcall(enter)
            if not ok then bad("trigger", on) end
            if not (ok and on) then return sdk.PreHookResult.SKIP_ORIGINAL end
            st.HS().ps5_in = true
            if n == "update" then K.stat.trig = K.stat.trig + 1; say_once("trig", "triggers 2: in use") end
        end, function(r)
            local hs = st.HS()
            if hs.ps5_in then hs.ps5_in = nil; leave() end
            return r
        end)
    end
    -- before firing, the game asks whether the trigger got past its resistance: player 2's own, or pulled all the way
    hook(TM, "IsRightAnalogAttacked", function()
        if busy() or st.hunk == nil or not is_hunk_owner((current_owner())) then return end
        local hs = st.HS()
        local ok, on = pcall(enter)
        if ok and on then hs.ps5_in = true; return end
        hs.fire = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(r)
        local hs = st.HS()
        if hs.fire then hs.fire = nil; return sdk.to_ptr(1) end
        if hs.ps5_in then
            hs.ps5_in = nil
            leave()
            local dev = K.dev()
            if sdk.to_int64(r) & 1 == 0 and dev and (safe(function() return dev:call("get_AnalogR") end) or 1) > 0.9 then return sdk.to_ptr(1) end
        end
        return r
    end)
    -- the rounds the trigger looks at: the ones in player 2's weapon
    local function rounds()
        local P = st.p2inv
        local inv = P and P.hunk_inv()
        local i = inv and P.main_index(inv)
        local s = i and i >= 0 and P.slot_at(inv, i) or nil
        if s == nil then return 0, false end
        local n = s:call("get_Number") or 0
        if st.infinite_ammo then return math.max(n, 1), true end
        return n, s:call("get_Infinity") == true
    end
    for k, n in ipairs({ "getMainWeaponRemainingBullet", "isMainWeaponBulletInfinity" }) do
        hook("app.ropeway.gamemastering.InventoryManager", n, function()
            if not busy() then return end
            local ok, a, b = pcall(rounds)
            if not ok then bad("ammo", a); return end
            st.HS().ps5_n = k == 1 and a or (b and 1 or 0)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end, function(r)
            local hs = st.HS()
            local v = hs.ps5_n
            if v then hs.ps5_n = nil; return sdk.to_ptr(v) end
            return r
        end)
    end

    -- Vibration, the motors. K.add takes what the mod keeps away from player 1's controller, K.tick plays it
    -- the way VibrationManager.lateUpdate does: the request with the highest priority, until its time is up.
    function K.add(args)
        if st.p2_down or not K.dev() then return end
        local vm = single("app.ropeway.VibrationManager")
        if vm == nil or vm:call("get_isOptionSettingVibrationOff") == true then return end
        -- (made for the motors, and left out by the game while the fine vibration is on)
        if sdk.to_int64(args[6]) & 1 == 1 then
            local om = single("app.ropeway.OptionManager")
            if om and om:call("get_IsHDVibrationFeatureOn") == true then return end
        end
        local p = sdk.to_managed_object(args[3])
        if p == nil or #K.list > 30 then return end
        local e = { p = p:get_field("Priority") or 0, lo = p:get_field("LowMotorPower") or 0, hi = p:get_field("HighMotorPower") or 0, t = sdk.to_float(args[4]) or 0 }
        K.list[#K.list + 1] = e
        K.stat.vib = K.stat.vib + 1
        if K.stat.vib <= 3 then log.info(string.format("[ps5] vibration 2: %.2f / %.2f for %.2f s", e.lo, e.hi, e.t)) end
    end
    -- something else that shakes next to player 2 (an explosion), and not because of player 1
    function K.near(g)
        if g == nil or g == 0 or (st.vib_p1_last and st.frame - st.vib_p1_last <= 45) then return false end
        local p1 = p1_go()
        if p1 == nil or same(p1, g) then return false end
        return safe(function()
            local a = sdk.to_managed_object(g):call("get_Transform"):call("get_Position")
            return (a - st.hunk:call("get_Transform"):call("get_Position")):length() < 8
        end) == true
    end
    -- the next requestAdd of this thread is player 2's
    function K.expect() K.pass = thread.get_id() end
    function K.expected() if K.pass and K.pass == thread.get_id() then K.pass = nil; return true end return false end
    local function motors(dev, lo, hi)
        pcall(dev.call, dev, "setMotorPower", 0, lo + 0.0)
        pcall(dev.call, dev, "setMotorPower", 1, hi + 0.0)
    end
    local function play(dev, dt)
        local top = nil
        for _, e in ipairs(K.list) do if top == nil or e.p > top.p then top = e end end
        for i = #K.list, 1, -1 do
            local e = K.list[i]
            e.t = e.t - dt
            if e.t <= 0 then table.remove(K.list, i) end
        end
        if top then motors(dev, top.lo, top.hi); K.on = true
        elseif K.on then motors(dev, 0, 0); K.on = false end
    end

    -- The fine vibration of the DualSense is one sound wave that the game sends to every controller. While only one
    -- player is causing it, it goes only to that player.
    function K.waves()
        local now, a, b = os.clock(), K.t1, K.t2
        a, b = a ~= nil and now - a < K.HOLD, b ~= nil and now - b < K.HOLD
        return (b and not a) and K.SILENT or 0, (a and not b) and K.SILENT or 0
    end
    local function route()
        local w1, w2 = K.waves()
        local d1, d2, ds2 = st.p1_dev, K.dev()
        if type(d1) == "userdata" then
            local a = d1:get_address()
            if K.addr1 ~= a then local td = d1:get_type_definition(); K.addr1, K.ds1 = a, td ~= nil and td:is_a("via.hid.DualSenseDevice") end
            if K.ds1 then d1:call("set_VibrationWaveIndex", w1) end
        end
        if ds2 then d2:call("set_VibrationWaveIndex", w2) end
        if w1 ~= 0 and not K.was1 then K.stat.fine2 = K.stat.fine2 + 1; say_once("fine2", "fine vibration: player 2 only") end
        if w2 ~= 0 and not K.was2 then K.stat.fine1 = K.stat.fine1 + 1; say_once("fine1", "fine vibration: player 1 only") end
        K.was1, K.was2 = w1 ~= 0, w2 ~= 0
    end

    -- Light bar: the game puts the colour of player 1's health on every controller. Player 2's gets the colour of
    -- player 2's.
    function K.vital()
        local go, sm = st.hunk, single("app.ropeway.SurvivorManager")
        local hp = go and comp(go, "app.ropeway.HitPointController")
        if hp == nil or sm == nil then return nil end
        if st.p2_down then return 2 end
        if st.is_poisoned and st.is_poisoned(go) then return 3 end
        local cur, max, max1 = hp:call("get_CurrentHitPoint"), hp:call("get_DefaultHitPoint"), sm:call("get_HitPointMax")
        if cur == nil or max == nil or max <= 0 or max1 == nil then return nil end
        return sm:call("getHitPointVital", math.ceil(cur / max * max1))
    end
    local function colour()
        if K.col_at and st.frame - K.col_at < 15 and st.frame >= K.col_at then return K.col end
        K.col_at, K.col = st.frame, nil
        local v = K.vital()
        if v == nil then return nil end
        K.cols = K.cols or {}
        if K.cols[v] == nil then
            local is = single("app.ropeway.InputSystem")
            local t = is and is:get_field("LightBarColorTable")
            if t == nil or t:call("ContainsKey", v) ~= true then return nil end
            K.cols[v] = t:call("get_Item", v)
            log.info(string.format("[ps5] light 2: health %d, colour %08x", v, K.cols[v]:read_dword(0)))
        end
        K.col = K.cols[v]
        return K.col
    end
    hook("app.ropeway.InputUnit", "updateLightBarColor", function(args)
        if st.hunk == nil or not same(st.unit2, args[2]) then return end
        local dev, ds = K.dev()
        if not ds then return end
        local ok, c = pcall(colour)
        if not ok then bad("light", c); return end
        if c == nil then return end
        dev:call("set_LightBarColor", c)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(r)
        -- (it also puts every controller back on wave 0)
        if K.was1 or K.was2 then local ok, err = pcall(route); if not ok then bad("fine vibration", err) end end
        return r
    end)

    local last, dev_was = os.clock(), nil
    re.on_frame(function()
        local now = os.clock()
        local dt = math.min(math.max(now - last, 0), 0.1)
        last = now
        if K.depth > 0 and st.frame - (K.since or 0) > 30 then K.depth = 1; leave(); K.stat.stuck = K.stat.stuck + 1; log.info("[ps5] triggers 2: put back by force") end
        if st.vib_p1_last and st.vib_p1_last ~= K.f1 then K.f1, K.t1 = st.vib_p1_last, now end
        if st.vib_p2_last and st.vib_p2_last ~= K.f2 then K.f2, K.t2 = st.vib_p2_last, now end
        local ok, err = pcall(function()
            local dev, ds = K.dev()
            if dev_was and (dev == nil or dev:get_address() ~= dev_was.a) then
                -- player 2 left, or changed controller: leave the old one as it was found
                motors(dev_was.dev, 0, 0)
                if dev_was.ds then dev_was.dev:call("resetAdaptiveTriggerFeedback"); dev_was.dev:call("set_VibrationWaveIndex", 0) end
                K.list, K.on, dev_was = {}, false, nil
            end
            if dev then
                dev_was = dev_was or { dev = dev, a = dev:get_address(), ds = ds }
                if st.p2_down then K.list = {} end
                play(dev, dt)
            end
            if st.hunk ~= nil or K.was1 or K.was2 then
                if st.hunk == nil then K.t1, K.t2 = nil, nil end
                route()
            end
        end)
        if not ok then bad("vibration", err) end
        if st.hunk ~= nil and st.frame % 18000 == 0 then
            local s = K.stat
            log.info(string.format("[ps5] controller 2 so far: triggers %d, vibrations %d, fine only for 1: %d, only for 2: %d, put back: %d", s.trig, s.vib, s.fine1, s.fine2, s.stuck))
        end
    end)
    log.info("[ps5] triggers, vibration and light of controller 2: ready")
end)()
-- (PS5)]] },
    -- what the mod keeps away from player 1's controller goes to player 2's (the last answer: the game asks here
    -- before each vibration of an animation, and player 2's own is never too far from player 2)
    { 'if is_hunk_owner(st.owners[caddr]) or in_p2() then\n                    st.HS().nv = true', [[
if is_hunk_owner(st.owners[caddr]) or in_p2() then
                    st.HS().ps5_yes = true
                    st.ps5_pad.expect() ]] },
    { 'if st.HS().nv then st.HS().nv = nil; return sdk.to_ptr(0) end', [[
if st.HS().ps5_yes then st.HS().ps5_yes = nil; return sdk.to_ptr(1) end
            if st.HS().nv then st.HS().nv = nil; return sdk.to_ptr(0) end]] },
    { 'if from_p2_go(g2) or ((g2 == nil or g2 == 0) and in_p2()) then', [[
local ps5_add = n == "requestAdd"
                    local ps5_his = ps5_add and st.ps5_pad.expected()
                    if not ps5_add and n ~= "requestUpdate" then return end   -- (the others only call requestAdd)
                    if ps5_add and (ps5_his or from_p2_go(g2) or ((g2 == nil or g2 == 0) and in_p2()) or p2_struck(g2) or st.ps5_pad.near(g2)) then
                        local ok, err = pcall(st.ps5_pad.add, args)
                        if not ok then log.info("[ps5] vibration 2: " .. tostring(err)) end
                    end
                    if ps5_his or from_p2_go(g2) or ((g2 == nil or g2 == 0) and in_p2()) then]] },
    -- Player 2's weapon cross drew over the items of his inventory: its place in the HUD is the middle of his half,
    -- where the grid is. Do what the game does on player 1's: the cross stays on screen while the inventory is
    -- open, left of the items, and lights up while a direction is being chosen (states of the same layout).
    { 'sc_state(t.key, "DEFAULT")', 'SC.ps5_key(t)' },
    { 'sc_state(e.panel, sc == pressed and "DECIDE" or "DEFAULT")', 'SC.ps5_slot(e, sc, pressed)' },
    { "    -- Player 2's ammo count while he aims, the game's own look: a copy of GUI_RemainingBullet", [[
    ;(function()
        local hud = D.sc_update                -- the mod's own: the cross of the HUD
        local X, Y = 960, 540                  -- where the layout has the cross
        local LEFT, HIGH = 390, 386            -- next to the items: the gap and the height the game gives its own
        local I = { said = 0 }                 -- the cross next to the inventory
        -- some states play once and move on: set only when the wanted one changes
        local function put(o, e, s)
            if e and o.ps5_s ~= s then o.ps5_s = s; pcall(e.call, e, "set_PlayState", s) end
        end
        function SC.ps5_key(t)
            if I.on then put(t, t.key, I.pick and "REGISTER" or "DEFAULT") else sc_state(t.key, "DEFAULT") end
        end
        function SC.ps5_slot(e, sc, pressed)
            if not I.on then sc_state(e.panel, sc == pressed and "DECIDE" or "DEFAULT") return end
            if e.wt == nil then e.ps5_s = nil end   -- (was empty: "DEFAULT_BLANK")
            local s = sc == I.dec and "DECIDE" or (sc == I.at and "FOCUS" or nil)
            put(e, e.panel, s or ((e.ps5_s == nil or e.ps5_s == "DEFAULT") and "DEFAULT" or "UNFOCUS"))
        end
        local function forget()
            for _, k in ipairs({ "c_shortcut", "c_shortcut_sub" }) do
                local t = SC.el and SC.el[k]
                if t then t.ps5_s = nil; for _, e in pairs(t.slots) do e.ps5_s = nil end end
            end
        end
        local function say(t) if I.said < 12 then I.said = I.said + 1; log.info("[ps5] cross 2: " .. t) end end
        -- a new copy comes up with the layout's sample contents (a knife, grenades): nothing of it is drawn until
        -- it is asked for
        local function ready()
            if st.frame < (I.retry or 0) then return false end
            if not D.sc_build() then I.retry = st.frame + 30 return false end
            if SC.el == nil then SC.go:call("set_DrawSelf", false) end
            if safe(function() return SC.gui:call("get_Ready") end) ~= true then return false end
            if SC.el == nil then
                SC.el = sc_elements()
                if SC.el == nil then return false end
                sc_vis(SC.el.c_shortcut.root, false)
                sc_vis(SC.el.c_shortcut_sub.root, false)
            end
            return true
        end
        -- panels pinned to the screen's edges move twice when the view is scaled: off here, as the mod does with
        -- its copies of the inventory (back on for the HUD)
        local function unpin()
            I.adj = I.adj or {}
            local function walk(c, d)
                local guard = 0
                while c and guard < 200 do
                    guard = guard + 1
                    if safe(function() return c:call("get_ResolutionAdjust") end) == true then
                        pcall(c.call, c, "set_ResolutionAdjust", false)
                        I.adj[#I.adj + 1] = c
                    end
                    if d < 6 then walk(safe(function() return c:call("get_Child") end), d + 1) end
                    c = safe(function() return c:call("get_Next") end)
                end
            end
            walk(SC.el.view:call("get_Child"), 0)
        end
        local function place(split)
            local kx, ky = 1, 1
            if split then kx, ky = D.hud_k("p2") end
            if I.kx ~= kx or I.ky ~= ky or I.split ~= split then
                I.kx, I.ky, I.split = kx, ky, split
                I.dx, I.dy, I.tries, I.err, I.look = 0, 0, 0, nil, st.frame + 60
            end
            I.wx, I.wy = X - (split and LEFT * kx or 0), 540 + (HIGH - 540) * ky
            SC.el.view:call("set_Scale", Vector3f.new(kx, ky, 1))
            SC.el.view:call("set_Position", Vector3f.new(I.wx - X * kx + I.dx, I.wy - Y * ky + I.dy, 0))
        end
        -- once it has appeared: is it where it should be? (moved there if not)
        local function look()
            I.look = nil
            local g = SC.el.c_shortcut.root:call("get_GlobalPosition")
            local ex, ey = I.wx - g.x, I.wy - g.y
            local err = math.max(math.abs(ex), math.abs(ey))
            say(string.format("%s, scale %.3f %.3f, %d pinned, at %.0f %.0f, wanted %.0f %.0f", I.split and "split" or "shared", I.kx, I.ky, #I.adj, g.x, g.y, I.wx, I.wy))
            if err < 8 or I.tries > 4 then return end
            if I.err and err >= I.err then
                I.dx, I.dy, I.tries = 0, 0, 9      -- (no use: as calculated)
            else
                local pinned = safe(function() return SC.el.c_shortcut.root:call("get_ResolutionAdjust") end) == true
                I.dx, I.dy = I.dx + ex / (pinned and I.kx or 1), I.dy + ey / (pinned and I.ky or 1)
                I.tries, I.err, I.look = I.tries + 1, err, st.frame + 20
            end
            place(I.split)
        end
        local function states()
            local t = SC.el.c_shortcut
            local s = tostring(t.key and t.key:call("get_PlayState"))
            for sc = 0, 3 do s = s .. ", " .. tostring(t.slots[sc] and t.slots[sc].panel:call("get_PlayState")) end
            return s
        end
        -- true: the cross belongs to the inventory now (shown, or not wanted there)
        local function beside()
            local ig, c, P = st.ig, st.p2cross, st.p2inv
            if not (ig and ig.open and ig.shown and not ig.box and not ig.by_p1 and st.hunk ~= nil and P ~= nil)
                or st.p2_shortcut_gui == false or st.ai_partner() then return false end
            if c and not c.hold and (not c.inv or os.clock() - c.t >= SC_SHOW) then st.p2cross, c = nil, nil end
            local split = p2c.active == true
            local pick = ig.mode == "shortcut"
            local dec = c and c.inv and c.dir or nil
            -- (one screen: player 1 is playing on it, so only while it is needed)
            if not (split or pick or dec) then return false end
            local hinv = P.hunk_inv()
            if hinv == nil or not ready() then return true end
            local fresh = I.on ~= SC.go
            if fresh then
                if I.go ~= SC.go then I.go, I.adj = SC.go, nil end
                forget()
                unpin()
                I.on, I.moved, I.sig = SC.go, true, nil
                if I.look then I.look = st.frame + 60 end
            end
            if fresh or I.split ~= split or st.frame % 30 == 0 then
                local out = split and D.P2_OUT or SC.src_out
                if safe(function() return SC.gui:call("get_RenderOutputID") end) ~= out then SC.gui:call("set_RenderOutputID", out) end
                place(split)
            end
            if safe(function() return SC.go:call("get_DrawSelf") end) ~= true then SC.go:call("set_DrawSelf", true) end
            I.pick, I.dec, I.at = pick, dec, nil
            if pick then for sc = 0, 3 do if P.sc_idx(hinv, sc) == ig.from then I.at = sc end end end
            local sig = tostring(pick) .. tostring(I.at) .. tostring(dec)
            if I.sig ~= sig or st.frame % 10 == 0 then
                if I.sig ~= sig then I.sig, I.tell = sig, (pick or dec) and st.frame + 20 or nil end
                sc_state(SC.el.view, "DEFAULT")
                if SC.shown ~= "c_shortcut" then
                    sc_vis(SC.el.c_shortcut_sub.root, SC.shown ~= nil)   -- (only if it was up: it fades)
                    sc_vis(SC.el.c_shortcut.root, true)
                    sc_state(SC.el.c_shortcut.root, "FADE_IN")
                    sc_state(SC.el.c_shortcut_sub.root, "FADE_OUT")
                    SC.shown = "c_shortcut"
                end
                sc_fill(SC.el.c_shortcut, false, hinv, nil)
            end
            if I.look and st.frame >= I.look then look() end
            if I.tell and st.frame >= I.tell then I.tell = nil; say((pick and "choosing: " or "chosen: ") .. states()) end
            return true
        end
        local function leave()
            local c = st.p2cross
            if c and (c.hold or c.inv) then st.p2cross = nil end
            I.on, I.pick, I.dec, I.at, I.tell = nil, nil, nil, nil, nil
            if SC.el then
                forget()
                sc_state(SC.el.c_shortcut.root, "FADE_OUT")
                sc_state(SC.el.c_shortcut_sub.root, "FADE_OUT")
            end
            SC.shown, SC.dec = nil, nil        -- (it fades where it is, and moves when the HUD needs it)
        end
        function D.sc_update()
            if not I.off then
                local ok, r = pcall(beside)
                if not ok then I.off = true; say("off: " .. tostring(r)) end
                if ok and r then return end
                if I.on then leave() end
            end
            local c = st.p2cross
            if c and st.hunk ~= nil and st.p2_shortcut_gui ~= false then
                local ok, r = pcall(ready)
                if ok and not r then return end    -- (still loading)
                if ok then sc_vis(SC.el[c.sub and "c_shortcut_sub" or "c_shortcut"].root, true) end
            end
            if not I.moved or c == nil then return hud() end
            -- first use in the HUD since: back to its place there (the mod looks it up every 10 frames: now)
            for _, e in ipairs(I.adj or {}) do pcall(e.call, e, "set_ResolutionAdjust", true) end
            I.adj, SC.mode = nil, nil
            local f = st.frame
            st.frame = f - f % 30
            local ok, err = pcall(hud)
            st.frame = f
            if SC.mode ~= nil then I.moved = false end
            if not ok then error(err, 0) end
        end
    end)()
    -- Player 2's ammo count while he aims, the game's own look: a copy of GUI_RemainingBullet]] },
    { 'st.p2cross = { t = os.clock(), sub = false, dir = sc }', 'st.p2cross = { t = os.clock(), sub = false, dir = sc, inv = true }' },
    -- the gun in question stays marked in the grid meanwhile
    { '((IG.mode == "combine" or IG.mode == "move") and IG.from == i)', '((IG.mode == "combine" or IG.mode == "move" or IG.mode == "shortcut") and IG.from == i)' },
    -- The list of commands starts out drawn, with the sample contents of its layout: it covered the items for an
    -- instant the first time the inventory opened. Keep it hidden until it is needed.
    { 'if not IG.cmd_up then state(el.command, "FADE_IN"); IG.cmd_up = true end',
      'if not IG.cmd_up then vis(el.command, true); state(el.command, "FADE_IN"); IG.cmd_up, el.ps5_cmd = true, true end' },
    { 'state(el.command, "FADE_OUT")', 'if el.ps5_cmd then state(el.command, "FADE_OUT") else vis(el.command, false) end' },
    -- "Debug messages" (co-op menu, Screen): the console notifications that tell what the mod is doing. The payload
    -- reads the option from the settings file when it starts, and hears about later changes through the log.
    { 'local SAVED = { "p2_text_size", ', 'st.ps5_debug = true\nlocal SAVED = { "ps5_debug", "p2_text_size", ' },
    { 'pcall(json.dump_file, CONFIG_FILE, t)', [[
pcall(json.dump_file, CONFIG_FILE, t)
    if st.ps5_told ~= st.ps5_debug then st.ps5_told = st.ps5_debug; log.info("@MESSAGES " .. (st.ps5_debug and "on" or "off")) end]] },
    { 'return it, "Screen"', [[
it[#it + 1] = HEAD("PS5 version")
    it[#it + 1] = H(toggle_item("Debug messages", "ps5_debug", st.save_config), "The mod's notices at the top of the screen. Problems are always shown.")
    it[#it + 1] = UI.info("Version", __version)
    return it, "Screen"]] },
}
