local _, addon = ...
local manaSegments = 16

local function makeText(parent, template, point, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    text:SetPoint(point, parent, point, x or 0, y or 0)
    return text
end

local function roundedIcon(parent, icon, size)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetSize(size, size)
    texture:SetPoint("CENTER")
    texture:SetTexture(icon)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture("Interface\\AddOns\\Arcanum\\Media\\CircleMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)
    local ring = parent:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints(texture)
    ring:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Ring")
    return texture
end

function addon:RestorePosition()
    self.frame:ClearAllPoints()
    self.frame:SetPoint(self.db.point, UIParent, self.db.relativePoint, self.db.x, self.db.y)
end

-- A segmented ring outside the orb, filling clockwise from the top. The block
-- at the current level fades in, so mana still moves smoothly between blocks.
function addon:CreateManaRing(sphere)
    self.manaRing = {}
    if not (UnitPowerPercent and C_CurveUtil and C_CurveUtil.CreateCurve) then return end
    local function layer(texture, drawLayer, sublevel)
        local region = sphere:CreateTexture(nil, drawLayer, nil, sublevel)
        region:SetSize(124, 124)
        region:SetPoint("CENTER")
        region:SetTexture("Interface\\AddOns\\Arcanum\\Media\\" .. texture)
        return region
    end
    layer("ManaRing", "BACKGROUND", -1)
    for index = 1, manaSegments do
        local block = layer("ManaSegment", "BORDER")
        block:SetRotation(-(index - 0.5) * 2 * math.pi / manaSegments)
        local curve = C_CurveUtil.CreateCurve()
        curve:SetType(Enum.LuaCurveType.Linear)
        local from, to = (index - 1) / manaSegments, index / manaSegments
        if from > 0 then curve:AddPoint(0, 0) end
        curve:AddPoint(from, 0)
        curve:AddPoint(to, 1)
        if to < 1 then curve:AddPoint(1, 1) end
        block.curve = curve
        self.manaRing[index] = block
    end
end

-- Vertex color shares alpha with the blocks: call UpdateMana afterwards.
function addon:ApplyManaColor()
    local r, g, b = unpack(self.themes[self.db.colorTheme] or self.themes.arcane)
    self.manaText:SetTextColor(r, g, b)
    for _, block in ipairs(self.manaRing) do block:SetVertexColor(r, g, b) end
end

function addon:UpdateMana()
    -- Mana can be secret. Each block's curve turns it into an alpha that goes
    -- straight to the native setter, without reading or comparing it here.
    for _, block in ipairs(self.manaRing) do
        block:SetAlpha(UnitPowerPercent("player", 0, false, block.curve))
    end
    self:UpdateCenterDisplay()
end

function addon:UpdateCenterDisplay()
    local selected = self.sphere.displayMode or self.db.centerAction
    if selected == "evocation" then
        self.centerLabel:SetText("Evocation")
        -- Do not inspect or calculate with protected mana values.
        self.manaText:SetFormattedText("%d", UnitPower("player", 0))
        return
    end
    if selected == "eatdrink" then
        self.centerLabel:SetText("Eat + Drink")
        local stock = self:SupplyStatus()
        self.manaText:SetFormattedText("Food %d\nWater %d", stock.food, stock.water)
        return
    end
    self.centerLabel:SetText("Mana Gem")
    local count = 0
    for _, definition in ipairs(self.spells) do
        if definition.category == "mana" and definition.item then
            count = count + self:ItemCount(definition.item)
        end
    end
    self.manaText:SetFormattedText("%d", count)
end

function addon:CreateActionButton(menu, index)
    local button = CreateFrame("Button", nil, menu, "SecureActionButtonTemplate")
    button:SetSize(40, 40)
    local columns = self.db.iconsPerRow
    local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
    button:SetPoint("TOPLEFT", menu, "TOPLEFT", 6 + column * 44, -6 - row * 44)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("useOnKeyDown", false)
    button.icon = roundedIcon(button, "Interface\\Icons\\INV_Misc_QuestionMark", 40)
    button.count = makeText(button, "GameFontHighlightSmall", "BOTTOMRIGHT", -2, 1)
    button.badge = makeText(button, "GameFontHighlightSmall", "TOPLEFT", 1, -1)
    button.badge:SetTextColor(0.5, 0.9, 1)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button.cooldown:EnableMouse(false)
    if button.cooldown.SetHideCountdownNumbers then button.cooldown:SetHideCountdownNumbers(true) end
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Ring")
    highlight:SetBlendMode("ADD")
    button:SetScript("OnEnter", function()
        if not self.db.showTooltips then return end
        local action = button.action
        if not action then return end
        self:ActionTooltip(button, action)
    end)
    button:SetScript("OnLeave", function() self:HideTooltip() end)
    button:HookScript("PostClick", function(_, _, down)
        if not down then self:RememberSelection(button.categoryID, button.action) end
    end)
    return button
end

function addon:BindAction(button, action)
    button.action = action
    button:SetAttribute("type", action.kind)
    button:SetAttribute("spell", action.kind == "spell" and action.id or nil)
    button:SetAttribute("item", action.kind == "item" and ("item:" .. action.id) or nil)
    button:SetAttribute("unit", action.self and "player" or nil)
    button:SetAttribute("unit2", action.friendly and "player" or nil)
    self:ConfigureRecipientBuff(button, action)
    button.icon:SetTexture(action.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    button.badge:SetText(self.db.showBadges and (action.kind == "item" and "Use" or (action.conjure and "+" or "")) or "")
    button:Show()
end

function addon:CheckManaGemCenterSetup(actions)
    if not self.centerSpellbookReady or self.character.manaGemCenterSetup == "done" then return end
    local learnedGem = false
    for _, action in ipairs(actions) do
        if action.kind == "spell" and action.conjure then
            learnedGem = true
            break
        end
    end
    if not self.character.manaGemCenterSetup then
        -- Earlier builds saved Mana Gem as the default even before it was usable.
        if not learnedGem and self.db.centerAction == "gem" then self.db.centerAction = "eatdrink" end
        self.character.manaGemCenterSetup = "waiting"
    end
    if not learnedGem then return end
    if self.db.centerAction ~= "eatdrink" then
        self.character.manaGemCenterSetup = "done"
        return
    end
    if not (StaticPopupDialogs and StaticPopup_Show) then return end
    local dialog = "ARCANUM_SWITCH_TO_MANA_GEM"
    StaticPopupDialogs[dialog] = StaticPopupDialogs[dialog] or {
        text = "You can now conjure a Mana Gem. Switch your Arcanum circle from Eat + Drink to Mana Gem?",
        button1 = "Switch to Mana Gem",
        button2 = "Keep Eat + Drink",
        timeout = 0,
        hideOnEscape = true,
        OnAccept = function()
            if self.db.centerAction ~= "eatdrink" then return end
            local settings = self.settings
            local choice = settings and settings.choices["Orb action and center display"]
            if choice then
                choice.choose("gem")
            else
                self.db.centerAction = "gem"
                self:SettingsChanged()
            end
        end,
    }
    if StaticPopup_Show(dialog) then self.character.manaGemCenterSetup = "done" end
end

function addon:RefreshCenterAction(actions)
    local gem, evocation
    for _, action in ipairs(actions.mana) do
        if action.kind == "item" then gem = action end
        if action.kind == "spell" and action.id == 12051 then evocation = action end
    end
    local selected = self.db.centerAction
    local action
    if selected == "evocation" then action = evocation
    elseif selected == "eatdrink" then action = self:EatDrinkAction(actions)
    else action = gem end
    self.sphere.displayMode = selected
    self.sphere.action, self.sphere.shiftAction = action, evocation
    self.sphere:SetAttribute("*type3", "")
    self.sphere:SetAttribute("*item3", nil)
    -- Explicit no-op prevents a missing Shift action from falling back to drink
    -- or a gem. Only Blizzard's secure template performs spell/item actions.
    for prefix, binding in pairs({[""]={action}, ["shift-"]={evocation}}) do
        local bound = binding[1]
        self.sphere:SetAttribute(prefix .. "type1", bound and bound.kind or "")
        self.sphere:SetAttribute(prefix .. "spell1", bound and bound.kind == "spell" and bound.id or nil)
        self.sphere:SetAttribute(prefix .. "item1", bound and bound.kind == "item" and ("item:" .. bound.id) or nil)
        self.sphere:SetAttribute(prefix .. "macrotext1", bound and bound.kind == "macro" and bound.macro or nil)
        self.sphere:SetAttribute(prefix .. "unit1", "player")
    end
    self.sphere.unavailable = selected == "evocation" and "Evocation is not learned yet."
        or selected == "eatdrink" and "No usable conjured food or water carried."
        or "No mana gem carried. Conjure one using the mana menu."
end

function addon:CreateCircle()
    local frame = CreateFrame("Frame", "ArcanumFrame", UIParent)
    frame:SetSize(236, 236)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    self.frame = frame
    self:RestorePosition()
    self.menus, self.toggles = {}, {}

    local sphere = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
    self.sphere = sphere
    sphere:SetSize(96, 96)
    sphere:SetPoint("CENTER")
    sphere:RegisterForDrag("LeftButton")
    sphere:RegisterForClicks("AnyDown", "AnyUp")
    sphere:SetAttribute("useOnKeyDown", false)
    sphere:SetAttribute("*type2", "")
    sphere:HookScript("OnClick", function(_, button, down)
        if button == "RightButton" and not down then self:OpenSettings() end
    end)
    sphere:SetScript("OnDragStart", function()
        if not self.db.locked and not InCombatLockdown() then frame:StartMoving() end
    end)
    sphere:SetScript("OnDragStop", function()
        if InCombatLockdown() then return end
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        self.db.point, self.db.relativePoint = point, relativePoint
        self.db.x, self.db.y = x, y
    end)
    sphere:SetScript("OnEnter", function()
        if not self.db.showTooltips then return end
        self:BeginTooltip(sphere, "Arcanum Forever")
        local action = sphere.action
        self:TooltipControl("Left-click", action and action.name or sphere.unavailable or "Unavailable")
        self:TooltipControl("Shift + left-click", sphere.shiftAction and "Evocation" or "Evocation (not learned yet)")
        self:TooltipControl("Right-click", "Options")
        if not self.db.locked and not InCombatLockdown() then self:TooltipControl("Drag", "Move circle") end
        self:TooltipSupplies()
        self:FinishTooltip()
    end)
    sphere:SetScript("OnLeave", function() self:HideTooltip() end)
    local orb = sphere:CreateTexture(nil, "BACKGROUND")
    orb:SetAllPoints()
    orb:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Orb")
    local centerCooldown = CreateFrame("Cooldown", nil, sphere, "CooldownFrameTemplate")
    centerCooldown:SetAllPoints(orb)
    centerCooldown:EnableMouse(false)
    if centerCooldown.SetSwipeTexture then centerCooldown:SetSwipeTexture("Interface\\AddOns\\Arcanum\\Media\\Ring") end
    if centerCooldown.SetDrawEdge then centerCooldown:SetDrawEdge(false) end
    if centerCooldown.SetHideCountdownNumbers then centerCooldown:SetHideCountdownNumbers(true) end
    self.centerCooldown = centerCooldown
    self.reminderGlow = sphere:CreateTexture(nil, "OVERLAY")
    self.reminderGlow:SetAllPoints(orb)
    self.reminderGlow:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Ring")
    self.reminderGlow:SetVertexColor(1, 0.65, 0.2)
    self.reminderGlow:SetBlendMode("ADD")
    self.reminderGlow:Hide()
    self.reminderGlows = {}
    local alert = CreateFrame("Frame", "ArcanumBuffReminder", UIParent, "BackdropTemplate")
    alert:SetSize(280, 86)
    alert:SetFrameStrata("DIALOG")
    alert:SetClampedToScreen(true)
    alert:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border", tile=true,tileSize=16,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
    local title = alert:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Missing Buffs")
    title:SetTextColor(1, 0.4, 0.2)
    self.buffReminderFrame = alert
    self.buffReminderText = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.buffReminderText:SetPoint("TOP", 0, -30)
    self.buffReminderText:SetWidth(254)
    self.buffReminderText:SetJustifyH("CENTER")
    self.buffReminderText:SetTextColor(1, 0.82, 0)
    alert:Hide()
    self.manaText = makeText(sphere, "GameFontNormalLarge", "CENTER")
    self.centerLabel = makeText(sphere, "GameFontHighlightSmall", "TOP", 0, -18)
    self:CreateManaRing(sphere)
    self:ApplyManaColor()

    for _, category in ipairs(self.categories) do
        local menu = CreateFrame("Frame", nil, frame, "SecureHandlerBaseTemplate")
        menu:SetSize(240, 100)
        menu:SetFrameStrata("DIALOG")
        menu:EnableMouse(true)
        menu:SetClampedToScreen(true)
        menu.rows = {}
        -- Keep the hover region invisible; only round action icons are drawn.
        menu:Hide()
        self.menus[category.id] = menu

        local toggle = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate,SecureHandlerEnterLeaveTemplate")
        toggle.categoryID = category.id
        toggle:SetSize(40, 40)
        toggle.icon = roundedIcon(toggle, category.icon, 40)
        if category.direct then
            toggle.directCooldown = CreateFrame("Cooldown", nil, toggle, "CooldownFrameTemplate")
            toggle.directCooldown:SetAllPoints(toggle.icon); toggle.directCooldown:EnableMouse(false)
        end
        local glow = toggle:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints()
        glow:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Ring")
        glow:SetBlendMode("ADD")
        toggle:RegisterForClicks("AnyDown", "AnyUp")
        toggle:SetAttribute("useOnKeyDown", false)
        toggle:SetAttribute("type", "")
        toggle:SetAttribute("direct", category.direct)
        toggle:SetAttribute("menu-count", #self.categories)
        toggle.timer = makeText(toggle, "GameFontHighlightSmall", "BOTTOM", 0, -12)
        toggle:SetFrameRef("menu", menu)
        -- Preserve the template's secure hover scripts. Category icons open
        -- actual action buttons; only the individual actions show tooltips.
        toggle:HookScript("OnEnter", function()
            self:HideTooltip()
            if category.direct and self.db.showTooltips and toggle.directAction then
                local tip = self:BeginTooltip(toggle, "Hearthstone")
                tip:SetItemByID(toggle.directAction.id)
                tip:AddLine(" ")
                self:TooltipControl("Left-click", "Return home")
                local home = GetBindLocation and self:Readable(GetBindLocation())
                if type(home) == "string" then self:TooltipControl("Home", home) end
                self:FinishTooltip()
            end
        end)
        if category.direct then toggle:HookScript("OnLeave", function() self:HideTooltip() end) end
        self.toggles[category.id] = toggle
        local reminder = toggle:CreateTexture(nil, "OVERLAY")
        reminder:SetAllPoints()
        reminder:SetTexture("Interface\\AddOns\\Arcanum\\Media\\Ring")
        reminder:SetVertexColor(1, 0.65, 0.2); reminder:SetBlendMode("ADD"); reminder:Hide()
        self.reminderGlows[category.id] = reminder
    end
    for _, toggle in pairs(self.toggles) do
        for index, category in ipairs(self.categories) do
            toggle:SetFrameRef("menu" .. index, self.menus[category.id])
        end
        toggle:SetAttribute("_onclick", [[
            local button, down = ...
            if self:GetAttribute("direct") then return end
            if down or IsShiftKeyDown() then return end
            local menu = self:GetFrameRef("menu")
            if menu:GetAttribute("pinned") then
                menu:SetAttribute("pinned", nil)
                menu:Hide()
            else
                for index = 1, self:GetAttribute("menu-count") do
                    local other = self:GetFrameRef("menu" .. index)
                    other:SetAttribute("pinned", nil)
                    other:Hide()
                end
                menu:Show()
                menu:SetAttribute("pinned", true)
                menu:UnregisterAutoHide()
            end
        ]])
        SecureHandlerWrapScript(toggle, "OnClick", toggle, [[self:RunAttribute("_onclick", button, down)]])
        toggle:SetAttribute("_onenter", [[
            if self:GetAttribute("direct") then return end
            if not self:GetAttribute("hover-enabled") then return end
            local menu = self:GetFrameRef("menu")
            for index = 1, self:GetAttribute("menu-count") do
                local other = self:GetFrameRef("menu" .. index)
                if other ~= menu then
                    other:SetAttribute("pinned", nil)
                    other:Hide()
                end
            end
            menu:Show()
            if not menu:GetAttribute("pinned") then
                menu:RegisterAutoHide(self:GetAttribute("close-delay") or 0.35)
                menu:AddToAutoHide(self)
            end
        ]])
    end
    frame:SetShown(self.db.visible)
    self:CreatePreparationButtons()
    self:UpdateMana()
    self:RefreshActions()
    frame:SetScale(self.db.scale / 100)
end
