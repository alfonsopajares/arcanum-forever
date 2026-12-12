local _, addon = ...

-- Icy Veins WoW Forever calculators. See DEVELOPMENT.md for the review workflow.
-- Each pair adds ranks in order. Repeated talents resume at the previous rank.
addon.talentBuilds = {}
addon.talentOptions = {{"off", "Off"}}

local sources = {
    frost={"frost-mage-leveling", "frost-mage-leveling-talent-build-for-wow-forever", "Teloril", 1},
    fire={"fire-mage-leveling", "leveling-talent-build", "Farmerfarms", 1},
    arcane={"arcane-mage-leveling", "leveling-talent-build", "Farmerfarms", 1},
    deep={"frost-mage-ranged-dps-pve-spec-builds-talents", "deep-frost-build", "Teloril", 1},
    aoe={"frost-mage-ranged-dps-pve-spec-builds-talents", "frost-mage-aoe-build", "Teloril", 1},
    mana={"frost-mage-ranged-dps-pve-spec-builds-talents", "cone-of-cold-raiding-build-arcane-meditation", "Teloril", 1},
    burst={"frost-mage-ranged-dps-pve-spec-builds-talents", "cone-of-cold-raiding-build-incineration", "Teloril", 1},
    ffb={"fire-mage-ranged-dps-pve-spec-builds-talents", "frostfire-bolt-talent-build", "Farmerfarms", 1},
    fa={"fire-mage-ranged-dps-pve-spec-builds-talents", "fire-arcane-talent-build", "Farmerfarms", 1},
    af={"arcane-mage-ranged-dps-pve-spec-builds-talents", "arcane-fire-talent-build", "Farmerfarms", 1},
}

local function build(key, label, summary, steps)
    local page, section, author, revision = unpack(sources[key])
    local plan = {summary=summary, points={}, targets={}, label=label, page=page, section=section,
        author=author, revision=revision, verified="2026-12-12"}
    for _, step in ipairs(steps) do
        local name, count = unpack(step)
        for i=1,count do
            plan.targets[name] = (plan.targets[name] or 0) + 1
            table.insert(plan.points, {name=name, rank=plan.targets[name]})
        end
    end
    addon.talentBuilds[key] = plan
    table.insert(addon.talentOptions, {key, label})
end

build("frost", "Frost leveling",
    "Control solo pulls with freezes, then build toward Ice Barrier.", {
        {"Precision", 2}, {"Improved Frostbolt", 3}, {"Frostbite", 3},
        {"Improved Frostbolt", 2}, {"Ice Lance", 1}, {"Ice Shards", 4},
        {"Shatter", 3}, {"Ice Shards", 1}, {"Ice Block", 1},
        {"Fingers of Frost", 2}, {"Cold Snap", 1}, {"Improved Cone of Cold", 3},
        {"Frost Channeling", 3}, {"Improved Blizzard", 1}, {"Ice Barrier", 1},
        {"Precision", 1}, {"Winter's Chill", 5}, {"Arctic Reach", 2},
        {"Permafrost", 2}, {"Improved Blizzard", 2}, {"Frost Warding", 1},
        {"Arcane Resilience", 3}, {"Wand Specialization", 2}, {"Arcane Subtlety", 2},
    })

build("fire", "Fire leveling",
    "Start with wands and Arcane mana tools before switching to Fire burst.", {
        {"Wand Specialization", 2}, {"Improved Channeling", 3}, {"Missile Barrage", 2},
        {"Arcane Concentration", 3}, {"Arcane Blast", 1}, {"Precision", 2},
        {"Improved Channeling", 2}, {"Arcane Concentration", 2}, {"Arcane Meditation", 3},
        {"Incineration", 5}, {"Accelerant", 5}, {"Improved Fire Blast", 2},
        {"Ignite", 2}, {"Pyroblast", 1}, {"Heating Up", 1},
        {"Ignite", 3}, {"Improved Scorch", 1}, {"Blast Wave", 1},
        {"Critical Mass", 3}, {"Improved Scorch", 1}, {"Fire Power", 3},
        {"Improved Scorch", 1}, {"Master of Elements", 1}, {"Combustion", 1},
    })

build("arcane", "Arcane leveling",
    "Build around Missile Barrage and Arcane Blast, then add Fire burst.", {
        {"Wand Specialization", 2}, {"Improved Channeling", 3}, {"Missile Barrage", 2},
        {"Arcane Concentration", 3}, {"Arcane Blast", 1}, {"Precision", 2},
        {"Improved Channeling", 2}, {"Arcane Concentration", 2}, {"Arcane Wrath", 1},
        {"Arcane Meditation", 3}, {"Arcane Subtlety", 1}, {"Presence of Mind", 1},
        {"Arcane Mind", 5}, {"Arcane Instability", 3}, {"Arcane Subtlety", 1},
        {"Arcane Power", 1}, {"Incineration", 5}, {"Accelerant", 5},
        {"Improved Fire Blast", 2}, {"Ignite", 2}, {"Pyroblast", 1},
        {"Heating Up", 1}, {"Ignite", 1}, {"Precision", 1},
    })

build("deep", "Deep Frost",
    "Flexible dungeon and solo build with slows, roots and a shield.", {
        {"Precision", 2}, {"Improved Frostbolt", 5}, {"Ice Lance", 1},
        {"Ice Shards", 4}, {"Shatter", 3}, {"Ice Shards", 1},
        {"Ice Block", 1}, {"Fingers of Frost", 2}, {"Cold Snap", 1},
        {"Improved Cone of Cold", 3}, {"Frost Channeling", 3}, {"Improved Blizzard", 1},
        {"Ice Barrier", 1}, {"Precision", 1}, {"Winter's Chill", 5},
        {"Arctic Reach", 2}, {"Permafrost", 2}, {"Improved Blizzard", 2},
        {"Frost Warding", 1}, {"Arcane Resilience", 3}, {"Wand Specialization", 2},
        {"Arcane Subtlety", 2}, {"Improved Frost Nova", 2}, {"Permafrost", 1},
    })

build("aoe", "Frost AoE",
    "Keep packs together with predictable slows for Blizzard farming.", {
        {"Frost Warding", 2}, {"Precision", 3}, {"Permafrost", 3},
        {"Improved Frost Nova", 2}, {"Ice Shards", 5}, {"Ice Lance", 1},
        {"Improved Blizzard", 3}, {"Frost Channeling", 3}, {"Shatter", 3},
        {"Fingers of Frost", 2}, {"Improved Cone of Cold", 3}, {"Cold Snap", 1},
        {"Ice Barrier", 1}, {"Arcane Resilience", 3}, {"Wand Specialization", 2},
        {"Arcane Concentration", 5}, {"Arcane Subtlety", 2}, {"Arcane Impact", 3},
        {"Arcane Meditation", 3}, {"Ice Block", 1},
    })

build("mana", "Frost raid - mana",
    "Sustain Cone of Cold damage on longer fights with Arcane Meditation.", {
        {"Wand Specialization", 2}, {"Arcane Resilience", 3}, {"Arcane Subtlety", 2},
        {"Arcane Concentration", 5}, {"Magic Absorption", 2}, {"Arcane Geometry", 1},
        {"Arcane Meditation", 2}, {"Improved Frostbolt", 5}, {"Precision", 3},
        {"Ice Shards", 5}, {"Ice Lance", 1}, {"Arctic Reach", 2},
        {"Shatter", 3}, {"Fingers of Frost", 2}, {"Cold Snap", 1},
        {"Improved Cone of Cold", 3}, {"Winter's Chill", 5}, {"Ice Block", 1},
        {"Ice Barrier", 1}, {"Improved Blizzard", 1}, {"Arcane Meditation", 1},
    })

build("burst", "Frost raid - crit",
    "Trade some mana recovery for Incineration and Frost Channeling.", {
        {"Wand Specialization", 2}, {"Arcane Resilience", 3}, {"Arcane Subtlety", 2},
        {"Arcane Concentration", 3}, {"Improved Frostbolt", 5}, {"Precision", 3},
        {"Ice Shards", 5}, {"Ice Lance", 1}, {"Arctic Reach", 2},
        {"Shatter", 3}, {"Fingers of Frost", 2}, {"Cold Snap", 1},
        {"Improved Cone of Cold", 3}, {"Winter's Chill", 5}, {"Ice Block", 1},
        {"Ice Barrier", 1}, {"Improved Blizzard", 1}, {"Incineration", 5},
        {"Frost Channeling", 3},
    })

build("ffb", "Frostfire Bolt",
    "Combine Fire and Frost bonuses for Frostfire Bolt.", {
        {"Precision", 3}, {"Frost Warding", 2}, {"Ice Shards", 5},
        {"Improved Frost Nova", 1}, {"Frost Channeling", 3}, {"Ice Lance", 1},
        {"Shatter", 3}, {"Ice Block", 1}, {"Frostbite", 1},
        {"Fingers of Frost", 2}, {"Accelerant", 5}, {"Incineration", 5},
        {"Ignite", 5}, {"Pyroblast", 1}, {"Improved Fire Blast", 2},
        {"Heating Up", 1}, {"Master of Elements", 1}, {"Improved Scorch", 3},
        {"Critical Mass", 3}, {"Fire Power", 3},
    })

build("fa", "Fire / Arcane",
    "Reach Combustion with Arcane support for mana and missiles.", {
        {"Improved Channeling", 5}, {"Arcane Subtlety", 2}, {"Arcane Concentration", 5},
        {"Missile Barrage", 2}, {"Arcane Blast", 1}, {"Arcane Meditation", 1},
        {"Incineration", 5}, {"Accelerant", 5}, {"Ignite", 5},
        {"Pyroblast", 1}, {"Improved Fire Blast", 2}, {"Master of Elements", 3},
        {"Heating Up", 1}, {"Improved Scorch", 3}, {"Critical Mass", 3},
        {"Fire Power", 3}, {"Combustion", 1}, {"Precision", 3},
    })

build("af", "Arcane / Fire",
    "Pair Arcane Power with Fire talents for burst damage.", {
        {"Improved Channeling", 5}, {"Arcane Subtlety", 2}, {"Arcane Concentration", 5},
        {"Missile Barrage", 2}, {"Arcane Impact", 3}, {"Arcane Blast", 1},
        {"Arcane Meditation", 3}, {"Arcane Wrath", 1}, {"Arcane Mind", 5},
        {"Presence of Mind", 1}, {"Arcane Instability", 3}, {"Arcane Power", 1},
        {"Accelerant", 2}, {"Incineration", 4}, {"Precision", 3},
        {"Ignite", 5}, {"Incineration", 1}, {"Pyroblast", 1},
        {"Improved Fire Blast", 2}, {"Heating Up", 1},
    })
