local mod = minetest.get_current_modname()
local S = minetest.get_translator(mod)
local tirs, vide, zooms, reculs, acc = {}, {}, {}, {}, 0
local COOLDOWN, VITESSE = 0.02, 120
local PALIERS = {{fov=30, txt="[ + ] x2", col=0x00FFFF}, {fov=20, txt="[ + ] x4", col=0x00FF66}, {fov=10, txt="[ + ] x8", col=0xFF3333}}

-- 1. Pièces, Cristal & 4 Balles
local items = {
    viseur = {S("Scope"), {{"","mcl_core:iron_ingot",""},{"mcl_core:glass","mcl_core:diamond","mcl_core:glass"},{"","mcl_core:iron_ingot",""}}, 1},
    corps = {S("Rifle Receiver"), {{"mcl_core:iron_ingot","mcl_core:iron_ingot","mcl_core:iron_ingot"},{"mcl_core:ironblock","mcl_core:diamond","mcl_core:ironblock"}}, 1},
    bout = {S("Reinforced Barrel"), {{"mcl_core:iron_ingot","mcl_core:iron_ingot","mcl_core:iron_ingot"},{"","",""},{"mcl_core:iron_ingot","mcl_core:iron_ingot","mcl_core:iron_ingot"}}, 1},
    poignee = {S("Ergonomic Grip"), {{"","mcl_core:iron_ingot",""},{"","mcl_core:stick",""},{"mcl_core:stick","",""}}, 1},
    gachette = {S("Trigger Mechanism"), {{"","mcl_core:iron_ingot",""},{"mcl_core:flint","mcl_core:gold_ingot",""}}, 1},
    cristal = {S("Explosive Crystal"), {{"mcl_bows:arrow","mcl_core:glass","mcl_bows:arrow"},{"mcl_core:diamondblock","mcl_nether:netheriteblock","mcl_core:diamondblock"},{"mcl_core:obsidian","mcl_core:glass","mcl_core:obsidian"}}, 4},
    balle_item = {S("Explosive Bullet"), {{"","mcl_core:iron_ingot",""},{"mcl_core:iron_ingot",mod..":cristal","mcl_core:iron_ingot"},{"mcl_core:gold_ingot","mcl_core:iron_ingot","mcl_core:gold_ingot"}}, 4},
    balle_feu = {S("Incendiary Bullet"), {{"","mcl_core:iron_ingot",""},{"mcl_core:iron_ingot","mcl_fire:flint_and_steel","mcl_core:iron_ingot"},{"mcl_core:gold_ingot","mcl_core:iron_ingot","mcl_core:gold_ingot"}}, 4},
    balle_tp = {S("Teleportation Bullet"), {{"","mcl_core:iron_ingot",""},{"mcl_core:iron_ingot","mcl_throwing:ender_pearl","mcl_core:iron_ingot"},{"mcl_core:gold_ingot","mcl_core:iron_ingot","mcl_core:gold_ingot"}}, 4},
    balle_eclair = {S("Lightning Bullet"), {{"","mcl_core:iron_ingot",""},{"mcl_core:iron_ingot","mcl_core:diamond","mcl_core:iron_ingot"},{"mcl_core:gold_ingot","mcl_core:diamond","mcl_core:gold_ingot"}}, 4},
}
for k, v in pairs(items) do
    minetest.register_craftitem(mod..":"..k, {description=v[1], inventory_image="sniper_explosif_"..k..".png", stack_max=64})
    minetest.register_craft({output=mod..":"..k..(v[3]>1 and " "..v[3] or ""), recipe=v[2]})
end

local BALLES = {
    {item=mod..":balle_item", mode="explosif", col="#FFCC00"},
    {item=mod..":balle_feu", mode="feu", col="#FF5500"},
    {item=mod..":balle_tp", mode="tp", col="#CC33FF"},
    {item=mod..":balle_eclair", mode="eclair", col="#00FFFF"},
}

-- 2. Impact & Projectile
local function impact(modes, pos, tireur) for mode in modes:gmatch("%S+") do
    if mode == "feu" then
        for dx=-2,2 do for dz=-2,2 do for dy=-1,2 do
            local p = {x=math.floor(pos.x+dx+0.5), y=math.floor(pos.y+dy+0.5), z=math.floor(pos.z+dz+0.5)}
            if minetest.get_node(p).name=="air" and minetest.get_node({x=p.x,y=p.y-1,z=p.z}).name~="air" then minetest.set_node(p, {name="mcl_fire:fire"}) end
        end end end
    elseif mode == "tp" and tireur and tireur:is_player() then
        tireur:set_pos({x=pos.x, y=pos.y+0.5, z=pos.z})
    elseif mode == "eclair" then
        if lightning and lightning.strike then lightning.strike(pos)
        elseif mcl_explosions then mcl_explosions.explode(pos, 2, {drop_chance=0.5, fire=true, griefing=false}, tireur) end
    else
        if mcl_explosions then mcl_explosions.explode(pos, 4, {drop_chance=0.25, griefing=true}, tireur)
        elseif tnt then tnt.boom(pos, {radius=4, damage_radius=8}) end
    end end
end

minetest.register_entity(mod..":balle", {
    initial_properties = {physical=false, collide_with_objects=false, visual="sprite", visual_size={x=0.35,y=0.35}, textures={"sniper_explosif_cristal.png"}, glow=14, pointable=false},
    vie=0, mode="explosif", col="#FFCC00",
    on_step = function(self, dt)
        self.vie = self.vie + dt
        local pos = self.object:get_pos()
        if not pos or self.vie > 2.5 then self.object:remove() return end
        minetest.add_particle({pos=pos, expirationtime=0.15, size=1.5, glow=12, texture="sniper_explosif_cristal.png^[colorize:"..self.col..":180"})
        if self.old_pos then
            for pt in minetest.raycast(self.old_pos, pos, true, false) do
                local ent = pt.type=="object" and pt.ref:get_luaentity()
                if not (pt.type=="object" and (pt.ref==self.tireur or (ent and ent.name==mod..":balle"))) then
                    if pt.type=="object" and pt.ref then pt.ref:punch(self.tireur or self.object, 1.0, {full_punch_interval=1.0, damage_groups={fleshy=2000}}, vector.normalize(self.object:get_velocity())) end
                    impact(self.mode, pt.intersection_point, self.tireur)
                    self.object:remove() return
                end
            end
        end
        self.old_pos = pos
    end,
})

-- 3. Zoom, Télémètre & Tir
local function stop_zoom(p)
    local z = zooms[p:get_player_name()]
    if z then p:set_fov(0, false, 0.05) p:hud_remove(z.hud) p:hud_remove(z.tele) zooms[p:get_player_name()] = nil end
end

local function cycler_zoom(stack, user)
    if not user or not user:is_player() then return stack end
    local n = user:get_player_name()
    local niv = (zooms[n] and zooms[n].niv or 0) + 1
    if niv > #PALIERS then stop_zoom(user) return stack end
    local p = PALIERS[niv]
    user:set_fov(p.fov, false, 0)
    if zooms[n] then
        user:hud_change(zooms[n].hud, "text", p.txt) user:hud_change(zooms[n].hud, "number", p.col)
        zooms[n].niv, zooms[n].fov = niv, p.fov
    else
        zooms[n] = {niv=niv, fov=p.fov,
            hud=user:hud_add({hud_elem_type="text", position={x=0.5,y=0.5}, text=p.txt, number=p.col, alignment={x=0,y=0}, scale={x=100,y=100}}),
            tele=user:hud_add({hud_elem_type="text", position={x=0.5,y=0.54}, text=S("Distance : --- m"), number=0xFFFFFF, alignment={x=0,y=0}, scale={x=100,y=100}})}
    end
    return stack
end

local function tirer(user)
    if not user or not user:is_player() then return end
    local n, now = user:get_player_name(), minetest.get_us_time() / 1e6
    if tirs[n] and (now - tirs[n]) < COOLDOWN then return end
    local tb = {mode=BALLES[1].mode, col=BALLES[1].col}
    if minetest.is_creative_enabled(n) then
        local inv, l = user:get_inventory(), {}
        for _, b in ipairs(BALLES) do if inv:contains_item("main", b.item) then l[#l+1]=b.mode; tb.col=b.col end end
        if #l > 0 then tb.mode = table.concat(l, " ") end
    else
        local inv, ok = user:get_inventory(), nil
        for _, b in ipairs(BALLES) do
            if inv:contains_item("main", b.item) then inv:remove_item("main", b.item.." 1") ok = b break end
        end
        if not ok then
            if not vide[n] or (now - vide[n]) > 0.25 then minetest.sound_play("sniper_vide", {to_player=n, gain=0.8}, true) vide[n] = now end
            return
        end
        tb = ok
    end
    tirs[n] = now
    minetest.sound_play("sniper_tir", {pos=user:get_pos(), gain=0.9, max_hear_distance=64}, true)
    local r=reculs[n] or 0; local pas=zooms[n] and 0.008 or 0.015; if 0.08>r then local a=math.min(pas,0.08-r); user:set_look_vertical(user:get_look_vertical()-a); reculs[n]=r+a end
    local pos, dir = user:get_pos(), user:get_look_dir()
    pos.y = pos.y + (user:get_properties().eye_height or 1.625)
    local start = vector.add(pos, vector.multiply(dir, 1.0))
    local b = minetest.add_entity(start, mod..":balle")
    if b then
        local e = b:get_luaentity()
        e.tireur, e.old_pos, e.mode, e.col = user, start, tb.mode, tb.col
        b:set_properties({textures={"sniper_explosif_cristal.png^[colorize:"..tb.col..":160"}})
        b:set_velocity(vector.multiply(dir, VITESSE))
    end
end

minetest.register_globalstep(function(dt)
    acc = acc + dt
    if acc < COOLDOWN then return end
    acc = 0
    for _, p in ipairs(minetest.get_connected_players()) do
        local n = p:get_player_name(); if not p:get_player_control().dig and reculs[n] and reculs[n]>0 then local ret=math.min(reculs[n],0.012); p:set_look_vertical(p:get_look_vertical()+ret); reculs[n]=reculs[n]-ret; if 0.0001>=reculs[n] then reculs[n]=nil end end
        if p:get_wielded_item():get_name() == mod..":fusil_sniper" then
            if zooms[n] then
                p:set_fov(zooms[n].fov, false, 0)
                local pos, dir = p:get_pos(), p:get_look_dir()
                pos.y = pos.y + (p:get_properties().eye_height or 1.625)
                local s = vector.add(pos, vector.multiply(dir, 1.0))
                local txt = S("Distance : > 200 m")
                for pt in minetest.raycast(s, vector.add(s, vector.multiply(dir, 200)), true, false) do
                    if not (pt.type=="object" and pt.ref==p) then
                        local d = math.floor(vector.distance(pos, pt.intersection_point))
                        txt = (pt.type=="object" and pt.ref) and S("@1m | @2 (@3 HP)", d, pt.ref:is_player() and pt.ref:get_player_name() or (pt.ref:get_luaentity() and pt.ref:get_luaentity().name:gsub("^.*:","") or S("Target")), pt.ref:get_hp() or 0) or S("Distance : @1 m", d)
                        break
                    end
                end
                p:hud_change(zooms[n].tele, "text", txt)
            end
            if p:get_player_control().dig then tirer(p) end
        elseif zooms[n] then stop_zoom(p) end
    end
end)

minetest.register_on_leaveplayer(function(p) local n=p:get_player_name() tirs[n],vide[n],zooms[n]=nil,nil,nil end)

-- 4. Arme & Assemblage
minetest.register_tool(mod..":fusil_sniper", {
    description = S("Explosive Sniper Machine Gun (-2000 HP)").."\n"..S("(Left-Click: Rapid Fire | Right-Click: Zoom + Rangefinder)"),
    inventory_image = "sniper_explosif_fusil.png", wield_image = "sniper_explosif_fusil.png^[transformFX",
    wield_scale = {x=1.8, y=1.8, z=1.2}, range = 0,
    on_use = function(s, u) tirer(u) return s end, on_secondary_use = cycler_zoom, on_place = cycler_zoom,
})
minetest.register_craft({output=mod..":fusil_sniper", recipe={{"",mod..":viseur",""},{"",mod..":corps",mod..":bout"},{mod..":poignee",mod..":gachette",""}}})
