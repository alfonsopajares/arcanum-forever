local _, addon = ...

-- Read the displayed loadout, including staged edits. Never inspect another player.
local function readTree(frame)
    local configID
    if frame then configID = frame:GetConfigID() else configID = C_ClassTalents.GetActiveConfigID() end
    local config = configID and C_Traits.GetConfigInfo(configID)
    if not config then return end
    local nodes, spent = {}, 0
    for _, treeID in ipairs(config.treeIDs) do
        for _, id in ipairs(C_Traits.GetTreeNodes(treeID)) do
            local node = C_Traits.GetNodeInfo(configID, id)
            if node and node.isVisible ~= false then
                spent = spent + node.ranksPurchased
                local entryID = node.entryIDs[1]
                if entryID and #node.entryIDs == 1 then
                    local entry = C_Traits.GetEntryInfo(configID, entryID)
                    local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                    local spell = def and def.spellID and C_Spell.GetSpellInfo(def.spellID)
                    local name = def and def.overrideName
                    if not name or name == "" then name = spell and spell.name end
                    if name then
                        nodes[name] = {id=id, entry=entryID, rank=node.currentRank, max=node.maxRanks, spell=def.spellID}
                    end
                end
            end
        end
    end
    return nodes, spent, configID
end

local function recommend(plan, frame)
    local nodes, spent, config = readTree(frame)
    if not nodes then return end
    local matched, first, available = 0
    for i, point in ipairs(plan.points) do
        local node = nodes[point.name]
        if not node or node.max < point.rank then return end
        if node.rank >= point.rank then
            matched = matched + 1
        elseif point.rank == node.rank + 1 then
            first = first or i
            if not available and C_Traits.CanPurchaseRank(config, node.id, node.entry) then
                available = i
            end
        end
    end
    return {nodes=nodes, spent=spent, matched=matched, first=first, index=available or first, ready=available ~= nil}
end

-- One 8x8 sprite sheet. Hidden frames receive no OnUpdate calls.
local function animateMarker(marker, elapsed)
    marker.phase = (marker.phase + elapsed * 20) % 64
    local cell = math.floor(marker.phase)
    if cell == marker.cell then return end
    marker.cell = cell
    local x, y = cell % 8, math.floor(cell / 8)
    marker.shine:SetTexCoord(x / 8, (x + 1) / 8, y / 8, (y + 1) / 8)
end

local function showMarker(frame, node)
    local button = frame:GetTalentButtonByNodeID(node.id)
    if not button or not button:IsVisible() or button:GetNodeID() ~= node.id then return end
    if not addon.talentMarker then
        local marker = CreateFrame("Frame", nil, frame)
        marker:EnableMouse(false)
        marker.phase = 0
        marker.shine = marker:CreateTexture(nil, "OVERLAY")
        marker.shine:SetTexture("Interface\\AddOns\\Arcanum\\Media\\TalentShine")
        marker.shine:SetAllPoints(marker)
        animateMarker(marker, 0)
        marker:SetScript("OnUpdate", animateMarker)
        addon.talentMarker = marker
    end
    local marker = addon.talentMarker
    marker:ClearAllPoints()
    marker:SetFrameLevel(button:GetFrameLevel() + 8)
    -- The lit rim spans 44 of the 64 pixels. Leave a little space around the icon.
    marker:SetPoint("CENTER", button, "CENTER")
    marker:SetSize((button:GetWidth() + 6) * 64 / 44, (button:GetHeight() + 6) * 64 / 44)
    marker:Show()
end

local function render(panel, plan, state, message)
    panel.source:SetText(plan and ("Icy Veins  •  %s  •  Verified %s  •  Revision %d"):format(
        plan.author, plan.verified, plan.revision) or "Icy Veins  •  WoW Forever mage guides")
    panel.summary:SetText(plan and plan.summary or "Choose a guide for this mage to see all 51 points in order.")
    local point = state and plan.points[state.index]
    local title = message or ""
    local status, details = "", ""
    if state then
        local extra = state.spent - state.matched
        status = ("Level %d     •     %d / 51 guide points     •     %d outside this build"):format(
            UnitLevel("player"), state.matched, extra)
        if not point then
            title = "Build complete"
        elseif state.spent >= 51 then
            title = "All points spent"
            details = "Your allocation differs from this guide. Review the missing ranks below."
        else
            local node = state.nodes[point.name]
            title = ("%s   %s   %d/%d"):format(state.ready and "Next" or "Planned", point.name, point.rank, node.max)
            details = state.ready and "Available now. Spend the point in your talent tree." or
                "Preview only. No recommended rank is currently available."
            if extra == 0 and node.spell and C_Spell.GetSpellDescription then
                local description = C_Spell.GetSpellDescription(node.spell)
                if description and #description > 0 and #description <= 150 and not description:find("\n") then
                    details = description
                end
            end
            if extra > 0 then details = details .. "\nSome guide ranks will not fit unless you reallocate points." end
        end
    end
    panel.nextRank:SetText(title)
    panel.status:SetText(status)
    panel.details:SetText(details)
    local rows = {}
    if plan then
        local i = 1
        while i <= #plan.points do
            local start, name = i, plan.points[i].name
            while plan.points[i+1] and plan.points[i+1].name == name do i = i + 1 end
            local color = "|cffbbbbbb"
            if state and state.nodes[name].rank >= plan.points[i].rank then color = "|cff73d99a"
            elseif state and state.index and state.index >= start and state.index <= i then color = "|cffffd440" end
            local range = start == i and tostring(i) or start .. "-" .. i
            rows[#rows+1] = color .. range .. "   " .. name .. "|r"
            i = i + 1
        end
    end
    local split = math.ceil(#rows / 2)
    panel.left:SetText(table.concat(rows, "\n", 1, split))
    panel.right:SetText(table.concat(rows, "\n", split+1))
end

-- Keep this outside copied settings. A guide update never changes player talents.
function addon:CheckTalentRevision()
    local key = self.db.talentBuild
    local plan = self.talentBuilds[key]
    if not plan or not self.character then return end
    local seen = self.character.talentRevisions or {}
    self.character.talentRevisions = seen
    if seen[key] and seen[key] < plan.revision then
        if InCombatLockdown() or UnitLevel("player") < 10 then return end
        local ok, state = pcall(recommend, plan, nil)
        if not ok or not state then return end
        local extra = state.spent - state.matched
        if extra > 0 or state.first and state.first <= state.spent then
            print(("|cff66bbffArcanum:|r %s was updated to revision %d. Your points differ from the guide. Review /arc talents."):format(
                plan.label, plan.revision))
        end
    end
    seen[key] = plan.revision
end

function addon:RefreshTalentAdvisor()
    self:CheckTalentRevision()
    if self.talentMarker then self.talentMarker:Hide() end
    local panel = self.settings and self.settings:IsShown() and self.settings.selected == "Talents"
        and self.settings.pages.Talents
    local plan = self.talentBuilds[self.db.talentBuild]
    local frame = PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
    if frame and not frame:IsVisible() then frame = nil end
    if not panel and not (frame and plan and self.db.talentHighlight) then return end
    local state, message
    if plan then
        if InCombatLockdown() then message = "Advisor paused during combat"
        elseif UnitLevel("player") < 10 then message = "Talents unlock at level 10"
        elseif frame and frame:IsInspecting() then message = "Close inspection to view your build"
        else
            local ok, result = pcall(recommend, plan, frame)
            if ok then state = result end
            if not state then message = "Cannot match this tree. Open your English talent panel." end
        end
    end
    if panel then render(panel, plan, state, message) end
    if frame and state and state.ready and self.db.talentHighlight then
        showMarker(frame, state.nodes[plan.points[state.index].name])
    end
end

function addon:InitializeTalentAdvisor()
    if not C_Traits then return end
    local events = CreateFrame("Frame")
    local function update()
        -- Coalesce node events and wait for Blizzard to finish reusing buttons.
        events:SetScript("OnUpdate", function()
            events:SetScript("OnUpdate", nil)
            self:RefreshTalentAdvisor()
        end)
    end
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_NODE_CHANGED_PARTIAL",
        "TRAIT_TREE_CURRENCY_INFO_UPDATED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", update)
    if EventRegistry then
        for _, event in ipairs({"PlayerSpellsFrame.TalentTab.Show", "PlayerSpellsFrame.TalentTab.Hide",
            "TalentFrameBase.ButtonsUpdated"}) do
            EventRegistry:RegisterCallback(event, update, events)
        end
    end
end
