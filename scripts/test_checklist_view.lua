-- ns.RenderChecklist: the checklist drawn as pooled, themed rows, against the smoke test's fixture
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
local fire = env.fire
fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
env.runTimers()
fire("BAG_UPDATE_DELAYED"); fire("QUEST_ACCEPTED", 2, 100); fire("QUEST_TURNED_IN", 300); fire("BANKFRAME_OPENED"); fire("BANKFRAME_CLOSED")
fire("GET_ITEM_INFO_RECEIVED", 501, true)
env.runTimers()

local parent = CreateFrame("Frame")
local refreshes = 0
ns.RefreshList = function() -- the main window's (Task 6); here it only redraws
	refreshes = refreshes + 1
	ns.RenderChecklist(parent, 410)
end

local function Render()
	if not ns.RenderChecklist then return false, "ns.RenderChecklist is nil" end
	return pcall(ns.RenderChecklist, parent, 410)
end

-- every font string a shown frame holds in its fields, if the string is shown too
local function ShownStrings()
	local list = {}
	for _, frame in ipairs(env.frames) do
		if frame._shown then
			for _, v in pairs(frame) do
				if type(v) == "table" and v._kind == "CreateFontString" and v._shown and v._text then
					list[#list + 1] = env.strip(v._text)
				end
			end
		end
	end
	return list
end

local function Shows(text)
	for _, s in ipairs(ShownStrings()) do
		if s == text then return true end
	end
	return false
end

local function HeaderNamed(name)
	for _, frame in ipairs(env.frames) do
		if frame._shown and type(rawget(frame, "title")) == "table" and frame.title._text == name
			and frame._scripts.OnClick then
			return frame
		end
	end
end

local function Errors()
	local n = 0
	for _, line in ipairs(env.printed) do
		if line:find("error") or line:find("wrong") then n = n + 1; env.realprint("  " .. line) end
	end
	return n
end

-- renders
local ok, height = Render()
if not ok then env.realprint("  " .. tostring(height)) end
env.ok("renders", ok and type(height) == "number" and height > 0 and Errors() == 0)

-- summary
local header = HeaderNamed("Mount Hyjal")
local summary = header and env.strip(header.summary._text)
env.ok("summary", summary == "2 quests \194\183 1 needs items \194\183 1 in bank")
if summary and summary ~= "2 quests \194\183 1 needs items \194\183 1 in bank" then env.realprint("  got " .. summary) end

-- rows reused
local before = #env.frames
Render()
Render()
env.ok("rows reused", #env.frames == before)

-- rows show what the quests need
env.ok("quest row", Shows("#1") and Shows("Bear Necessities") and Shows("#2"))
env.ok("item rows", Shows("Bear Paw") and Shows("Wolf Fang") and Shows("1/3") and Shows("2 in bank"))
env.ok("source line", Shows("Angry Bear +1 more, Mount Hyjal"))
env.ok("loose section", Shows("Quest items with no active quest"))

-- collapse
header = HeaderNamed("Mount Hyjal")
if header then header._scripts.OnClick(header, "LeftButton") end
local folded = ns.db.collapsed["Mount Hyjal"] == true
local hidden = not Shows("Bear Paw")
header = HeaderNamed("Mount Hyjal")
if header then header._scripts.OnClick(header, "LeftButton") end
env.ok("collapse", folded and hidden and ns.db.collapsed["Mount Hyjal"] == nil and refreshes == 2 and Shows("Bear Paw"))

-- an item row: tooltip on hover, link on shift-click
local tipped, linked
GameTooltip.SetItemByID = function(_, id) tipped = id end
IsShiftKeyDown = function() return true end
ChatEdit_InsertLink = function(link) linked = link end
for _, frame in ipairs(env.frames) do
	if frame._shown and type(rawget(frame, "name")) == "table" and frame.name._text == "Bear Paw" then
		frame._scripts.OnEnter(frame)
		frame._scripts.OnClick(frame, "LeftButton")
		if frame._scripts.OnLeave then frame._scripts.OnLeave(frame) end
	end
end
env.ok("tooltip and link", tipped == 501 and linked == "[Bear Paw]")

-- every theme repaints the rows without an error
for _, theme in ipairs(ns.Themes.LIST) do ns.Themes.Set(theme.id) end
env.ok("themes repaint", Errors() == 0)

-- loading: an item whose data has not arrived yet
local real = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id) if id == 501 then return nil end return real(id) end
ok = Render()
C_Item.GetItemInfo = real
env.ok("loading", ok and Shows("Loading\226\128\166") and Errors() == 0)

-- empty: no quests and no loose items
local data = ns.ChecklistData
ns.ChecklistData = function() return { zones = {}, loose = {} } end
ok, height = Render()
ns.ChecklistData = data
env.ok("empty", ok and Shows("No quests yet. Pick some up and their items show up here.")
	and not Shows("Mount Hyjal") and not Shows("Bear Paw") and height > 0)

env.Finish()
