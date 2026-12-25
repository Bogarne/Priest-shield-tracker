-- SavedVariables
SavedVariables = SavedVariables or {}

-- ��������� ���� ����� ��� � ������ ������ (� fallback)
local fontName, fontHeight, fontFlags = "Fonts\\FRIZQT__.TTF", 12, ""
if PlayerFrameHealthBar and PlayerFrameHealthBar.TextString and PlayerFrameHealthBar.TextString.GetFont then
  local n, h, f = PlayerFrameHealthBar.TextString:GetFont()
  if n then fontName = n end
  if h then fontHeight = h end
  if f then fontFlags = f end
end

-- ��������� ����
local POWER_WORD_SHIELD_IDS = {
  [17] = true, [592] = true, [600] = true, [3747] = true, [6065] = true, [6066] = true,
  [10898] = true, [10899] = true, [10900] = true, [10901] = true, [25217] = true, [25218] = true, [48065] = true, [48066] = true,
}

local CombatLogGetCurrentEventInfo = CombatLogGetCurrentEventInfo
local GetSpellDescription = GetSpellDescription
local GetTime = GetTime
local UnitAffectingCombat = UnitAffectingCombat
local UnitBuff = UnitBuff
local UnitGUID = UnitGUID
local UnitName = UnitName
local math_max = math.max
local select = select
local tonumber = tonumber
local type = type

local maxShield = 0
local currentShield = 0
local shieldExpirationTime = 0
local playerGUID = nil
local playerName = nil
local lastShown = false
local lastDisplayedShield = nil

-- === ����� ===
local frame = CreateFrame("Frame", "PowerWordShieldCenterFrame")
frame:SetSize(100, 100)
frame:SetPoint("CENTER", PlayerFrame, "CENTER", 670, -360)
frame:Hide()

local texture = frame:CreateTexture(nil, "BACKGROUND")
texture:SetAllPoints()
texture:SetVertexColor(1, 1, 0)
texture:Hide()

local fontString = frame:CreateFontString(nil, "OVERLAY")
fontString:SetFont(fontName, fontHeight * 2, fontFlags)
fontString:SetPoint("CENTER", frame, "CENTER", 0, -80)
fontString:SetTextColor(1, 1, 1)
fontString:Hide()

-- === ������� �������� ===
local function EnsureDefaults()
  if SavedVariables.visibility == nil then SavedVariables.visibility = 0 end
  if SavedVariables.style == nil then SavedVariables.style = 0 end
  if SavedVariables.texturePath == nil then SavedVariables.texturePath = "Interface\\AddOns\\PriestShieldTracker\\Aura14.tga" end
  if SavedVariables.offsetX == nil then SavedVariables.offsetX = 0 end
  if SavedVariables.offsetY == nil then SavedVariables.offsetY = 0 end
end

-- === ��������� ������� ��� ===
local function RefreshPlayerInfo()
  if UnitGUID then
    playerGUID = UnitGUID("player")
  end
  playerName = UnitName("player")
end

local function ClearShield()
  maxShield = 0
  currentShield = 0
  shieldExpirationTime = 0
end

local function GetLastAbsorbAmount(...)
  local n = select("#", ...)
  while n > 11 do
    local v = select(n, ...)
    if type(v) == "number" then
      return v
    end
    if v ~= nil and type(v) ~= "boolean" then
      return nil
    end
    n = n - 1
  end
  return nil
end

local function UpdateDisplay(inCombat)
  local shield = currentShield or 0
  local visibility = SavedVariables.visibility or 0
  local style = SavedVariables.style or 0
  local shouldShow = false
  if shield > 0 and visibility ~= 2 and style ~= 3 then
    if visibility == 0 then
      shouldShow = true
    elseif visibility == 1 then
      if inCombat ~= nil then
        shouldShow = inCombat
      else
        shouldShow = UnitAffectingCombat("player") and true or false
      end
    end
  end

  if shouldShow ~= lastShown then
    lastShown = shouldShow
    if shouldShow then
      frame:Show()
    else
      frame:Hide()
    end
  end

  if shouldShow and shield ~= lastDisplayedShield then
    lastDisplayedShield = shield
    fontString:SetText(shield)
  end
end

local function ApplyVisual()
  EnsureDefaults()
  local path = SavedVariables.texturePath or "Interface\\AddOns\\PriestShieldTracker\\Aura14.tga"
  texture:SetTexture(path)

  -- ��������
  local offsetX = SavedVariables.offsetX or 0
  local offsetY = SavedVariables.offsetY or 0
  local anchor = PlayerFrame or UIParent
  if path == "Interface\\AddOns\\PriestShieldTracker\\Aura62.tga" then
    frame:SetSize(300, 300)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", anchor, "CENTER", 570 + offsetX, -360 + offsetY)
    fontString:ClearAllPoints()
    fontString:SetPoint("CENTER", frame, "CENTER", 100, -80)
  else
    frame:SetSize(100, 100)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", anchor, "CENTER", 670 + offsetX, -360 + offsetY)
    fontString:ClearAllPoints()
    fontString:SetPoint("CENTER", frame, "CENTER", 0, -80)
    texture:SetAllPoints()
  end

  -- �����
  if SavedVariables.style == 0 then fontString:Show(); texture:Show()
  elseif SavedVariables.style == 1 then fontString:Hide(); texture:Show()
  elseif SavedVariables.style == 2 then fontString:Show(); texture:Hide()
  else fontString:Hide(); texture:Hide() end

  -- ���������
  UpdateDisplay()
end

-- === ������� ��������� ===
local function RecalcShieldFromBuff(resetCurrent)
  local found = false
  for i = 1, 40 do
    local name, _, _, _, _, expirationTime, _, _, _, buffSpellId = UnitBuff("player", i)
    if not name then break end
    if POWER_WORD_SHIELD_IDS[buffSpellId] then
      found = true
      local description = GetSpellDescription(buffSpellId)
      local v = description and description:match("(%d+)")
      maxShield = v and tonumber(v) or 0
      if resetCurrent then
        currentShield = maxShield
      end
      shieldExpirationTime = type(expirationTime) == "number" and expirationTime or 0
      break
    end
  end
  if not found then
    ClearShield()
  end
end

-- === ������ ===
local function HandleEvent(_, event, unit)
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    local _, subevent, _, _, _, _, _, destGUID, destName, _, _, spellId = CombatLogGetCurrentEventInfo()

    if not playerGUID and UnitGUID then
      playerGUID = UnitGUID("player")
    end
    if destGUID and playerGUID then
      if destGUID ~= playerGUID then return end
    else
      if not playerName then
        playerName = UnitName("player")
      end
      if not playerName or destName ~= playerName then return end
    end

    if subevent == "SPELL_ABSORBED" then
      if currentShield > 0 then
        local absorbed = GetLastAbsorbAmount(CombatLogGetCurrentEventInfo())
        if type(absorbed) == "number" and absorbed > 0 then
          currentShield = math_max(0, currentShield - absorbed)
          UpdateDisplay()
        end
      end
      return
    end

    if subevent == "SPELL_AURA_APPLIED" or subevent == "SPELL_AURA_REFRESH" then
      if POWER_WORD_SHIELD_IDS[spellId] then
        RecalcShieldFromBuff(true)
        UpdateDisplay()
      end
      return
    end

    if subevent == "SPELL_AURA_REMOVED" then
      if POWER_WORD_SHIELD_IDS[spellId] then
        ClearShield()
        UpdateDisplay()
      end
      return
    end

    return
  end

  if event == "UNIT_AURA" then
    if unit ~= "player" then return end
    if shieldExpirationTime > 0 and GetTime() >= shieldExpirationTime then
      ClearShield()
    end
    UpdateDisplay()
    return
  end

  if event == "PLAYER_REGEN_DISABLED" then
    UpdateDisplay(true)
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    UpdateDisplay(false)
    return
  end

  if event == "PLAYER_LOGIN" then
    RefreshPlayerInfo()
    return
  end

  if event == "PLAYER_ENTERING_WORLD" then
    RefreshPlayerInfo()
    EnsureDefaults()
    RecalcShieldFromBuff(true)
    ApplyVisual()
    return
  end
end

-- === ������� ===
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
if frame.RegisterUnitEvent then
  frame:RegisterUnitEvent("UNIT_AURA", "player")
else
  frame:RegisterEvent("UNIT_AURA")
end
frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", HandleEvent)

-- === ��������� ===
SLASH_POWERWORDSHIELD1, SLASH_POWERWORDSHIELD2 = '/pws', '/powerwordshield'
local category = Settings.RegisterVerticalLayoutCategory("PowerWordShield")
Settings.RegisterAddOnCategory(category)
function SlashCmdList.POWERWORDSHIELD() Settings.OpenToCategory(category:GetID()) end

-- Visibility
do
  local proxySetting = Settings.RegisterProxySetting(
    category, "PST_visibility", Settings.VarType.Number, "Visibility", 0,
    function() return SavedVariables.visibility or 0 end,
    function(v) SavedVariables.visibility = v; ApplyVisual() end
  )
  Settings.CreateDropdown(category, proxySetting, function()
    local c = Settings.CreateControlTextContainer()
    c:Add(0, "Always")
    c:Add(1, "Combat Only")
    c:Add(2, "Never")
    return c:GetData()
  end, "Visibility")
end

-- Style
do
  local proxySetting = Settings.RegisterProxySetting(
    category, "PST_style", Settings.VarType.Number, "Style", 0,
    function() return SavedVariables.style or 0 end,
    function(v) SavedVariables.style = v; ApplyVisual() end
  )
  Settings.CreateDropdown(category, proxySetting, function()
    local c = Settings.CreateControlTextContainer()
    c:Add(0, "Icon and Numeric Value")
    c:Add(1, "Icon")
    c:Add(2, "Numeric Value")
    c:Add(3, "Hidden")
    return c:GetData()
  end, "Style")
end

-- Texture
do
  local proxySetting = Settings.RegisterProxySetting(
    category, "PST_texturePath", Settings.VarType.String, "Texture", "Interface\\AddOns\\PriestShieldTracker\\Aura14.tga",
    function() return SavedVariables.texturePath or "Interface\\AddOns\\PriestShieldTracker\\Aura14.tga" end,
    function(v) SavedVariables.texturePath = v; ApplyVisual() end
  )
  Settings.CreateDropdown(category, proxySetting, function()
    local c = Settings.CreateControlTextContainer()
    c:Add("Interface\\AddOns\\PriestShieldTracker\\Aura14.tga", "Aura14")
    c:Add("Interface\\AddOns\\PriestShieldTracker\\Aura62.tga", "Aura62")
    return c:GetData()
  end, "Texture")
end

-- Offset X
do
  local proxySetting = Settings.RegisterProxySetting(
    category, "PST_offsetX", Settings.VarType.Number, "Offset X", 0,
    function() return SavedVariables.offsetX or 0 end,
    function(v) SavedVariables.offsetX = v; ApplyVisual() end
  )
  local options = Settings.CreateSliderOptions(-500, 500, 1)
  Settings.CreateSlider(category, proxySetting, options, "Offset X")
end

-- Offset Y
do
  local proxySetting = Settings.RegisterProxySetting(
    category, "PST_offsetY", Settings.VarType.Number, "Offset Y", 0,
    function() return SavedVariables.offsetY or 0 end,
    function(v) SavedVariables.offsetY = v; ApplyVisual() end
  )
  local options = Settings.CreateSliderOptions(-500, 500, 1)
  Settings.CreateSlider(category, proxySetting, options, "Offset Y")
end

-- ��������� ����������
ApplyVisual()
