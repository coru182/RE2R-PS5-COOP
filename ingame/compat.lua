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
