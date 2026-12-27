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
    -- PS5 only: before firing, the game also asks whether the adaptive trigger of the active pad
    -- (player 1's) reached its firing point. For HUNK his own trigger is enough. Also keep his weapon
    -- from changing the trigger resistance on player 1's controller.
    { "-- Keep the second pad from becoming P1's \"active user\" device.", [[
;(function()
    local td = sdk.find_type_definition("hikako.AdaptiveTriggerManager")
    local m = td and td:get_method("IsRightAnalogAttacked")
    if m then
        sdk.hook(m, function()
            if st.hunk ~= nil and is_hunk_owner((current_owner())) then
                st.HS().fire = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(r)
            local hs = st.HS()
            if hs.fire then hs.fire = nil; return sdk.to_ptr(1) end
            return r
        end)
    end
    td = sdk.find_type_definition("hikako.PlayerAdaptiveTriggerController")
    m = td and td:get_method("update")
    if m then
        sdk.hook(m, function(args)
            if st.hunk ~= nil and is_hunk_owner(st.owners[sdk.to_int64(args[2])]) then return sdk.PreHookResult.SKIP_ORIGINAL end
        end, nil)
    end
    log.info("[ps5] triggers: ready")
end)()
-- (PS5)]] },
}
