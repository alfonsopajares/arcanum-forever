local level, visible, inspect, ready, locked = 10, true, false, true
local ids, names, buttons, ranks, caps = {}, {}, {}, {}, {}
local function tree(maxima, list)
    local i = 0
    for name in list:gmatch("[^|]+") do
        i = i + 1
        local id = #ids + 1
        ids[id], names[id] = id, name
        caps[name] = tonumber(maxima:sub(i,i))
        buttons[id] = {IsVisible=function() return true end, GetNodeID=function() return id end,
            GetFrameLevel=function() return 101 end, GetWidth=function() return 38 end,
            GetHeight=function() return 38 end}
    end
    assert(i == #maxima)
end
tree("253225223122311531", "Wand Specialization|Improved Channeling|Arcane Resilience|Arcane Subtlety|Magic Absorption|Arcane Concentration|Missile Barrage|Arcane Geometry|Arcane Impact|Arcane Blast|Arcane Shielding|Improved Counterspell|Arcane Meditation|Arcane Wrath|Presence of Mind|Arcane Mind|Arcane Instability|Arcane Power")
tree("55523331232133131", "Incineration|Accelerant|Ignite|Flame Throwing|Impact|Burning Soul|Improved Flamestrike|Pyroblast|Improved Fire Blast|Improved Scorch|Improved Fire Ward|Heating Up|Master of Elements|Critical Mass|Blast Wave|Fire Power|Combustion")
tree("253532333121331251", "Frost Warding|Improved Frostbolt|Precision|Ice Shards|Frostbite|Improved Frost Nova|Permafrost|Frost Channeling|Improved Blizzard|Ice Lance|Arctic Reach|Ice Block|Shatter|Improved Cone of Cold|Cold Snap|Fingers of Frost|Winter's Chill|Ice Barrier")
function UnitLevel() return level end
C_ClassTalents = {GetActiveConfigID=function() return 1 end}
C_Traits = {
    GetConfigInfo=function(id) assert(id == 1 or (visible and id == 2)); return {treeIDs={9}} end,
    GetTreeNodes=function() return ids end,
    GetNodeInfo=function(_, id)
        local rank = ranks[names[id]] or 0
        return {entryIDs={id}, currentRank=rank, ranksPurchased=rank, maxRanks=caps[names[id]]}
    end,
    GetEntryInfo=function(_, id) return {definitionID=id} end,
    GetDefinitionInfo=function(id) return {spellID=900000+id} end,
    CanPurchaseRank=function(_, id, entry) return ready and id == entry and names[id] ~= locked end,
}
local spellInfo = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function(id)
    if id > 900000 and names[id-900000] then return {name=names[id-900000]} end
    return spellInfo(id)
end
PlayerSpellsFrame = {TalentsFrame={
    IsVisible=function() return visible end, IsInspecting=function() return inspect end,
    GetConfigID=function() return 2 end, GetTalentButtonByNodeID=function(_, id) return buttons[id] end,
}}
local callbacks = {}
EventRegistry = {RegisterCallback=function(_, event, fn, owner)
    callbacks[event] = function() fn(); owner.scripts.OnUpdate() end
end}
fire("ADDON_LOADED", "Arcanum")
fire("PLAYER_ENTERING_WORLD")
addon:HandleCommand("talents")
local page = addon.settings.pages.Talents
local selectGuide = addon.settings.choices["Talent guide"].choose
assert(page:IsShown() and addon.db.talentBuild == "off" and not addon.talentMarker)
-- Final rank counters in calculator display order, independent of purchase order.
local expected = {
    frost="20320000000000000000000000000000000153530233121331251",
    fire="25000520010030000055500001230113131002000000000000000",
    arcane="25020520010031153155300001200100000003000000000000000",
    deep="20320000000000000000000000000000000153502333121331251",
    aoe="20320500300030000000000000000000000203502333101331201",
    mana="20322501000030000000000000000000000053500001121331251",
    burst="20320300000000000050000000000000000053500031121331251",
    ffb="00000000000000000055500001230113030203511030101300200",
    fa="05020520010010000055500001230133031003000000000000000",
    af="05020520310031153152500001200100000003000000000000000",
}
local steps = 0
for key, plan in pairs(addon.talentBuilds) do
    ranks = {}
    selectGuide(key)
    assert(#plan.points == 51)
    for i, point in ipairs(plan.points) do
        level = i + 9
        callbacks["TalentFrameBase.ButtonsUpdated"]()
        assert(page.nextRank.text:find(point.name,1,true), key .. " " .. i .. " " .. page.nextRank.text)
        assert(addon.talentMarker:IsShown() and addon.talentMarker.point[2] == buttons[addon.talentMarker.point[2]:GetNodeID()])
        assert(names[addon.talentMarker.point[2]:GetNodeID()] == point.name)
        ranks[point.name] = (ranks[point.name] or 0) + 1
        steps = steps + 1
    end
    addon:RefreshTalentAdvisor()
    assert(page.nextRank.text == "Build complete" and not addon.talentMarker:IsShown())
    local allocation = {}
    for id, name in ipairs(names) do allocation[id] = ranks[name] or 0 end
    assert(table.concat(allocation) == expected[key], key)
end
assert(steps == 510)
level, ranks = 12, {Precision=1, Ignite=1}
selectGuide("frost")
assert(page.nextRank.text:find("Precision   2/3") and page.status.text:find("1 outside"))
assert(page.source.text:find("Teloril") and page.source.text:find("Revision 1"))
local count = #messages
addon.talentBuilds.frost.revision = 2
combat = true
addon:RefreshTalentAdvisor()
assert(#messages == count and addon.character.talentRevisions.frost == 1)
combat = false
addon:RefreshTalentAdvisor()
addon:RefreshTalentAdvisor()
assert(#messages == count+1 and messages[#messages]:find("revision 2"))
assert(page.source.text:find("Revision 2"))
ranks = {Precision=2}
addon.talentBuilds.frost.revision = 3
addon:RefreshTalentAdvisor()
assert(#messages == count+1 and addon.character.talentRevisions.frost == 3)
ranks = {Precision=1, Ignite=1}
local marker = addon.talentMarker
assert(marker.width == 64 and marker.height == 64 and marker.shine.texture:find("TalentShine"))
local coords
marker.shine.SetTexCoord = function(_, ...) coords = {...} end
marker.scripts.OnUpdate(marker, .45)
assert(coords[1] == .125 and coords[2] == .25 and coords[3] == .125 and coords[4] == .25)
marker.scripts.OnUpdate(marker, 2.75)
assert(marker.cell == 0 and coords[1] == 0 and coords[3] == 0)
locked = "Precision"
callbacks["TalentFrameBase.ButtonsUpdated"]()
assert(page.nextRank.text:find("Improved Frostbolt"))
locked = nil
selectGuide("fire")
assert(page.nextRank.text:find("Wand Specialization"))
assert(page.source.text:find("Farmerfarms"))
ready = false
addon:RefreshTalentAdvisor()
assert(not addon.talentMarker:IsShown() and page.nextRank.text:find("Planned"))
ready, inspect = true, true
addon:RefreshTalentAdvisor()
assert(not addon.talentMarker:IsShown() and page.nextRank.text:find("inspection"))
inspect, combat = false, true
addon:RefreshTalentAdvisor()
assert(not addon.talentMarker:IsShown() and page.nextRank.text:find("combat"))
combat, visible = false, false
callbacks["PlayerSpellsFrame.TalentTab.Hide"]()
assert(not addon.talentMarker:IsShown() and page.nextRank.text:find("Wand"))
visible = true
callbacks["PlayerSpellsFrame.TalentTab.Show"]()
assert(addon.talentMarker:IsShown())
addon.db.talentHighlight = false
addon:RefreshTalentAdvisor()
assert(not addon.talentMarker:IsShown())
level = 9
addon:RefreshTalentAdvisor()
assert(page.nextRank.text:find("level 10"))
level, C_Traits = 20, nil
addon:RefreshTalentAdvisor()
assert(page.nextRank.text:find("Cannot match"))
selectGuide("off")
assert(page.left.text == "" and page.nextRank.text == "")
io.write("Passed 510 talent steps, final allocations and marker visibility checks.\n")
