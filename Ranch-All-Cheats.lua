-- Ranch Farm and Store Simulator Trainer (offline, Cheat Engine Lua)
-- 1. Attach Cheat Engine to the game
-- 2. Mono -> Activate mono features
-- 3. Mono -> Dissect Mono -> expand Assembly-CSharp
-- 4. Ctrl+Alt+L, paste this, Execute

local function readMonoString(s)
  if not s or s == 0 then return "" end
  local len = readInteger(s + 16)
  if not len or len < 0 or len > 300 then return "" end
  local chars = {}
  for i = 0, len - 1 do
    chars[#chars + 1] = string.char(readSmallInteger(s + 20 + i * 2) % 256)
  end
  return table.concat(chars)
end

local function getInstancesDict()
  local cls = mono_findClass("Aquaponics.Player", "HFSOfflinePlayerData")
  if not cls then return nil, "Mono not active / Assembly-CSharp not loaded" end
  local c = cls
  while c do
    for i, f in ipairs(mono_class_enumFields(c) or {}) do
      if f.name == "instances" and f.isStatic and f.staticAddress then
        return readPointer(f.staticAddress)
      end
    end
    c = mono_class_getParent(c)
  end
  return nil, "instances not found"
end

local function getTransient(fullName)
  local instances, err = getInstancesDict()
  if not instances then return nil, err end
  local entries = readPointer(instances + 24)
  local count = readInteger(instances + 64)
  for idx = 0, count - 1 do
    local base = entries + 32 + idx * 24
    local sub = readPointer(base + 16)
    local subcount = sub and readInteger(sub + 64) or 0
    if subcount > 0 then
      local sentries = readPointer(sub + 24)
      local obj = readPointer(sentries + 32 + 16)
      if obj and obj ~= 0 then
        local oc = mono_object_getClass(obj)
        local name = oc and mono_class_getFullName(oc)
        if name == fullName then return obj end
      end
    end
  end
  return nil, fullName .. " not found"
end

local function setExp()
  local cls = mono_findClass("Level", "LevelManager")
  if not cls then return "Mono not active" end
  local instance = nil
  for i, f in ipairs(mono_class_enumFields(cls) or {}) do
    if f.name == "_instance" and f.staticAddress then
      instance = readPointer(f.staticAddress)
    end
  end
  if not instance then return "LevelManager instance not found" end
  local transient = nil
  for i, f in ipairs(mono_class_enumFields(cls) or {}) do
    if f.name == "transient" then transient = readPointer(instance + f.offset) end
  end
  if not transient then return "transient not found" end
  local tcls = mono_object_getClass(transient)
  local inline = nil
  for i, f in ipairs(mono_class_enumFields(tcls) or {}) do
    if f.name == "levelData" then inline = transient + f.offset end
  end
  if not inline then return "levelData not found" end
  writeInteger(inline, 99999)
  writeInteger(inline + 4, 99999)
  return "EXP set to 99999. Sell 1 item to level up to 70."
end

local function setMoney()
  local player, err = getTransient("Aquaponics.Player.HFSOfflinePlayerData")
  if not player then return err end
  local attrs = readPointer(player + 16)
  local props = attrs and readPointer(attrs + 88)
  local dict = props and readPointer(props + 24)
  if not dict then return "money dict not found" end
  local dentries = readPointer(dict + 24)
  local dcount = readInteger(dict + 64)
  for i = 0, dcount - 1 do
    local key = readMonoString(readPointer(dentries + 32 + i * 24 + 8))
    if key == "money" then
      local prop = readPointer(dentries + 32 + i * 24 + 16)
      local content = readPointer(prop + 88)
      local val = content and readPointer(content + 16)
      local boxed = val and readPointer(val + 48)
      if not boxed then return "money value not found" end
      writeInteger(boxed + 16, 999999999)
      return "Money set to 999999999. Buy/sell 1 item to refresh."
    end
  end
  return "money key not found"
end

local function setDiamonds()
  local obj, err = getTransient("RanchFarmStore.Challenges.Scripts.Data.ChallengeTransient")
  if not obj then return err end
  local dict = readPointer(obj + 112)
  if not dict or dict == 0 then return "claimedRewards not found" end
  local dentries = readPointer(dict + 24)
  local dcount = readInteger(dict + 64)
  for i = 0, dcount - 1 do
    local base = dentries + 32 + i * 24
    local key = readMonoString(readPointer(base + 8))
    if key == "diamond" then
      writeInteger(base + 16, 99999)
      return "Diamonds set to 99999. Reopen Challenges to refresh."
    end
  end
  return "Claim 1 challenge first, then press Diamonds again."
end

local function getFurniture()
  local mgrCls = mono_findClass("MiniRacingCar.Furnitures", "FurnitureManager")
  if not mgrCls then return nil, "Mono not active" end
  local mgr = (mono_class_findInstancesOfClassListOnly(mgrCls) or {})[1]
  if not mgr then return nil, "FurnitureManager not found" end
  local transient = readPointer(mgr + 88)
  local dict = readPointer(transient + 96)
  return {transient = transient, dict = dict}
end

local function addAllPaintings()
  local f, err = getFurniture()
  if not f then return err end
  local catCls = mono_findClass("MiniRacingCar.Furnitures", "FurniturePersistent")
  if not catCls then return "Mono not active" end
  local transient, dict = f.transient, f.dict
  local oldBuckets = readPointer(dict + 16)
  local oldEntries = readPointer(dict + 24)
  local count = readInteger(dict + 64)
  local nextId = readInteger(transient + 104)
  local owned, template = {}, {}
  for i = 0, count - 1 do
    local e = oldEntries + 32 + i * 72
    owned[readInteger(e + 32)] = true
    if i == 0 then for off = 32, 64, 8 do template[off] = readPointer(e + off) end end
  end
  if count == 0 then return "Buy 1 painting from NPC first" end
  local catalog = {}
  for _, obj in ipairs(mono_class_findInstancesOfClassListOnly(catCls) or {}) do
    local keyPtr = readPointer(obj + 48)
    local pid = tonumber(readMonoString(keyPtr):match("(%d+)$"))
    if pid then catalog[#catalog + 1] = {pid = pid, keyPtr = keyPtr} end
  end
  table.sort(catalog, function(a, b) return a.pid < b.pid end)
  local missing = {}
  for _, c in ipairs(catalog) do if not owned[c.pid] then missing[#missing + 1] = c end end
  if #missing == 0 then return "Already have all " .. count .. " paintings" end
  local total = count + #missing
  local cap = 53
  while cap < total do cap = cap * 2 + 1 end
  local newBuckets = allocateMemory(32 + cap * 4)
  local newEntries = allocateMemory(32 + cap * 72)
  if not newBuckets or not newEntries then return "allocate failed" end
  for off = 0, 24, 8 do
    writePointer(newBuckets + off, readPointer(oldBuckets + off))
    writePointer(newEntries + off, readPointer(oldEntries + off))
  end
  writeInteger(newBuckets + 24, cap)
  writeInteger(newEntries + 24, cap)
  for i = 0, cap - 1 do writeInteger(newBuckets + 32 + i * 4, 0) end
  local function setEntry(idx, dictKey)
    local e = newEntries + 32 + idx * 72
    local b = dictKey % cap
    local prev = readInteger(newBuckets + 32 + b * 4) - 1
    writeInteger(e, dictKey)
    writeInteger(e + 4, prev)
    writeInteger(newBuckets + 32 + b * 4, idx + 1)
    writeInteger(e + 8, dictKey)
    return e
  end
  for i = 0, count - 1 do
    local old = oldEntries + 32 + i * 72
    local e = setEntry(i, readInteger(old + 8))
    for off = 16, 64, 8 do writePointer(e + off, readPointer(old + off)) end
  end
  local idx = count
  for _, c in ipairs(missing) do
    local id = nextId
    nextId = nextId + 1
    local e = setEntry(idx, id)
    writeInteger(e + 16, id)
    writeInteger(e + 20, 0)
    writePointer(e + 24, c.keyPtr)
    for off = 32, 64, 8 do writePointer(e + off, template[off]) end
    writeInteger(e + 32, c.pid)
    writeBytes(e + 64, 1)
    idx = idx + 1
  end
  writePointer(dict + 16, newBuckets)
  writePointer(dict + 24, newEntries)
  writeInteger(dict + 64, total)
  writeInteger(dict + 68, -1)
  writeInteger(dict + 72, 0)
  writeInteger(dict + 76, (readInteger(dict + 76) or 0) + 1)
  writeInteger(transient + 104, nextId)
  return "Added " .. #missing .. " paintings, total " .. total .. ". Save, restart game, then Paintings to Wall if needed."
end

local function paintingsToWall()
  local f, err = getFurniture()
  if not f then return err end
  local entries = readPointer(f.dict + 24)
  local count = readInteger(f.dict + 64)
  for i = 0, count - 1 do
    local e = entries + 32 + i * 72
    if readInteger(e) >= 0 then
      writeFloat(e + 36, 48 + (i % 10) * 1.2)
      writeFloat(e + 40, 1.8 + math.floor(i / 10) * 1.2)
      writeFloat(e + 44, -14.73)
    end
  end
  return count .. " paintings moved to wall grid. Save and restart game."
end

local function petsMaxLevel()
  local obj, err = getTransient("RanchFarmStore.Guardians.Scripts.GuardianAnimalTransient")
  if not obj then return err end
  local dict = readPointer(obj + 96)
  local dentries = readPointer(dict + 24)
  local dcount = readInteger(dict + 64)
  for i = 0, dcount - 1 do
    local e = dentries + 32 + i * 104
    writeInteger(e + 80, 20)
    writeInteger(e + 84, 999999)
    writeInteger(e + 88, 999999)
    writeFloat(e + 92, 100)
  end
  local objCls = mono_findClass("RanchFarmStore.Guardians.Scripts", "GuardianAnimalObject")
  if objCls then
    for _, o in ipairs(mono_class_findInstancesOfClassListOnly(objCls) or {}) do
      local pid = readInteger(o + 32)
      if pid == 1 or pid == 2 then
        writeInteger(o + 96, 20)
        writeInteger(o + 100, 999999)
        writeInteger(o + 104, 999999)
        writeFloat(o + 108, 100)
        local gl = readPointer(o + 184)
        if gl and gl ~= 0 then
          writeInteger(gl + 40, 20)
          writeInteger(gl + 44, 999999)
          writeInteger(gl + 48, 999999)
        end
      end
    end
  end
  return dcount .. " pets set to level 20. Save and restart game."
end

local function allCheats()
  return setExp() .. "\n" .. setMoney() .. "\n" .. setDiamonds() .. "\n" .. addAllPaintings() .. "\n" .. petsMaxLevel()
end

local form = createForm(true)
form.Caption = "Ranch All Cheats"
form.Width = 340
form.Height = 445

local label = createLabel(form)
label.Caption = "Offline only. Save in game after."
label.Left = 20
label.Top = 15

local status = createLabel(form)
status.Caption = "Ready"
status.Left = 20
status.Top = 360
status.Width = 300
status.WordWrap = true

local function addButton(text, top, fn)
  local btn = createButton(form)
  btn.Caption = text
  btn.Left = 20
  btn.Top = top
  btn.Width = 300
  btn.Height = 35
  btn.OnClick = function()
    local ok, result = pcall(fn)
    status.Caption = ok and tostring(result) or ("Error: " .. tostring(result))
    print(status.Caption)
  end
  return btn
end

addButton("ALL CHEATS", 45, allCheats)
addButton("Max Level / EXP 99999", 90, setExp)
addButton("Money 999999999", 135, setMoney)
addButton("Diamonds 99999", 180, setDiamonds)
addButton("All Paintings (38)", 225, addAllPaintings)
addButton("Paintings to Wall", 270, paintingsToWall)
addButton("Pets Max Level 20", 315, petsMaxLevel)

print("Ranch All Cheats opened")
