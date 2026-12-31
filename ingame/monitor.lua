-- Runs next to the mod on the console: tracks connected controllers and tells the player when to
-- join or when the second pad is missing. The simulator builds one that presses Start + Back.
local n, ready, t0, fake, lanpads, seen, errs, npads = 0, 0, nil, nil, nil, {}, 0, 0
local function player()
    local pm = sdk.get_managed_singleton("app.ropeway.PlayerManager")
    local c = pm and pm:call("get_CurrentPlayerCondition")
    local h = c and c:call("get_HitPointController")
    return h and h:call("get_DefaultHitPoint") > 0
end
local function pads()
    local td, out, real = sdk.find_type_definition("via.hid.GamePad"), {}, 0
    local devs = sdk.call_native_func(nil, td, "get_ConnectingDevices")
    local c = devs and devs:call("get_Count") or 0
    for i = 0, c - 1 do
        local d = devs:call("get_Item", i)
        if d then
            local kind, det, mer = d:call("get_DeviceKind"), d:call("get_DeviceKindDetails"), d:call("get_Merged")
            if kind == 1 and mer ~= true and det ~= 1 then real = real + 1 end
            out[#out + 1] = string.format("%s/%s/%s id %s", tostring(kind), tostring(det), tostring(mer), tostring(d:call("get_UniqueId")))
            local b = d:call("get_Button") or 0
            if mer ~= true and b ~= 0 then      -- the code of each button, once each
                local k = tostring(det) .. ":" .. i .. ":" .. b
                if not seen[k] and errs < 60 then seen[k] = true; errs = errs + 1; log.info("button: pad " .. i .. " = " .. b) end
            end
        end
    end
    return real, table.concat(out, " | ")
end
-- via.hid.GamePad with a made-up pad: same format as the mod's Windows helper plugin
local function fake_tick()
    fake.beat = fake.beat + 1
    __test_pad(2, fake.beat)
    if fake.beat % 30 == 1 then
        fs.write("re2coop_pads.txt", string.format("addr %d\nalive %d\npad 0 054c 0ce6 0 12 6 Test pad\n", __test_pad(), fake.beat))
    end
    local t = os.clock() - fake.t
    local b = (t > 12 and t < 12.4) and (1 << 8 | 1 << 9) or (t > 14 and t < 15.2) and (1 << 10 | 1 << 11) or 0
    __test_pad(17, b)
    if t > 17 and not fake.dump and #__draw.last.t > 10 then fake.dump = true; json.dump_file("draw_test.json", __draw.last) end
    if t > 12 and not fake.said then fake.said = true; log.info("@No second controller: pressing Start + Back automatically.") end
end
-- how the screen is divided: output and region of the main camera
local waiting
local sm_t, clk, view = sdk.find_type_definition("via.SceneManager"), nil, nil
local function split_state()
    local v = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sm_t, "get_MainView")
    local cam = v and v:call("get_PrimaryCamera")
    local ro = cam and cam:call("get_GameObject"):call("getComponent(System.Type)", sdk.typeof("via.render.RenderOutput"))
    if not ro then return "no camera" end
    local r = ro:call("get_Region")
    return string.format("output %s, region %.2f %.2f %.2f %.2f", tostring(ro:call("get_RenderOutputID")), r:get_field("l"), r:get_field("t"), r:get_field("r"), r:get_field("b")), r:get_field("r") < 0.9 or r:get_field("b") < 0.9
end
re.on_frame(function()
    n = n + 1
    if n == 1 then log.info("@Mod ready. Load your save.") end
    if fake then fake_tick() end
    if n % 6 == 0 then
        local ok, c, s = pcall(pads)
        s = ok and s or "error: " .. tostring(c)
        if s ~= lanpads then lanpads = s; log.info("pads: " .. s) end
        if ok then npads = c end
        if waiting and npads >= 2 then waiting = nil; log.info("@Second controller ready. Hold the touchpad and press Options.") end
    end
    if n % 1800 == 0 then
        local h, m, k, a, x = __stats()
        local now = os.clock()
        log.info(string.format("pulse: frame %d, %.1f fps, mod %.2f ms (max %.1f), hooks %d, waits %d, memory %d KB", n, 1800 / (now - (clk or 0)), a, x, h, m, k))
        clk = now
    end
    if n % 30 == 0 then
        local ok, s, on = pcall(split_state)
        s = tostring(s)
        if s ~= view then view = s; log.info("screen: " .. s);  end
    end
    if n == 1800 then __report() end
    if n % 15 ~= 0 then return end
    local ok, p = pcall(player)
    ready = ok and p and ready + 1 or 0
    if not t0 and ready >= 8 then
        t0 = os.clock(); __in_game(); __draw.play = true
        if npads >= 2 then log.info("@Save loaded. Player 2: hold the touchpad and press Options.")
        elseif rawget(_G, "__simulated") then              -- simulator only: made-up controller
            fake = { t = os.clock(), beat = 0 }
            __test_pad(0, 0x44503252); __test_pad(3, 1); __test_pad(16, 1); __test_pad(18, 0xFFFF)
        else waiting = true; log.info("@!Save loaded. Second controller missing: turn it on and sign in with another user.")
        end
    end
end)
