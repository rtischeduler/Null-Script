local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath, outPath, reportPath, root, manifestPath = table.unpack(process.args)
local game = roblox.deserializePlace(fs.readFile(placePath))

local specialClasses = { StarterPlayerScripts = true, StarterCharacterScripts = true }
local changed, lines = 0, { "# Edited scripts" }

local function note(text)
	changed += 1
	table.insert(lines, "- " .. text)
end

local files = {}
for file in string.gmatch(fs.readFile(manifestPath), "[^\r\n]+") do
	table.insert(files, file)
end

-- init files define a script that has children, so they are applied first, shallowest first
local function order(file)
	local depth = #string.split(file, "/")
	return (string.match(file, "/init[%.%a]*%.lua$") and 0 or 100) + depth
end
table.sort(files, function(a, b)
	if order(a) ~= order(b) then
		return order(a) < order(b)
	end
	return a < b
end)

for _, file in files do
	local parts = string.split(file, "/")
	local leaf = table.remove(parts)
	local className, name, runsOnClient = "ModuleScript", string.match(leaf, "^(.*)%.lua$"), false
	if string.match(leaf, "%.client%.lua$") then
		name = string.match(leaf, "^(.*)%.client%.lua$")
		-- inside ServerScriptService a client script is a Script with RunContext = Client
		runsOnClient = parts[1] == "ServerScriptService"
		className = runsOnClient and "Script" or "LocalScript"
	elseif string.match(leaf, "%.server%.lua$") then
		className, name = "Script", string.match(leaf, "^(.*)%.server%.lua$")
	end
	if name == "init" then
		name = table.remove(parts)
	end

	local parent = game:GetService(table.remove(parts, 1))
	for _, part in parts do
		local child = parent:FindFirstChild(part)
		if not child then
			child = roblox.Instance.new(specialClasses[part] and part or "Folder")
			child.Name = part
			child.Parent = parent
		end
		parent = child
	end

	local target = parent:FindFirstChild(name)
	local action = "updated"
	if target and target.ClassName ~= className then
		target:Destroy()
		target = nil
	end
	if not target then
		target = roblox.Instance.new(className)
		target.Name = name
		target.Parent = parent
		action = "created"
	end
	if runsOnClient then
		target.RunContext = roblox.Enum.RunContext.Client
	end

	local source = fs.readFile(`{root}/{file}`)
	if action == "created" or target.Source ~= source then
		target.Source = source
		note(`{action} {file}`)
	end
end

-- Every script must live in ServerScriptService.Framework. Remove all others,
-- including the Source engine remake. Skipped if the framework is missing.
local serverScripts = game:GetService("ServerScriptService")
local framework = serverScripts:FindFirstChild("Framework")
if framework then
	local stray = {}
	for _, object in game:GetDescendants() do
		local isScript = object.ClassName == "Script" or object.ClassName == "LocalScript" or object.ClassName == "ModuleScript"
		if isScript and object ~= framework and not object:IsDescendantOf(framework) then
			table.insert(stray, { object = object, path = object:GetFullName() })
		end
	end
	for _, entry in stray do
		note(`removed {entry.path}`)
	end
	for _, entry in stray do
		entry.object:Destroy()
	end

	for _, path in { { "ReplicatedStorage", "Source" }, { "ServerStorage", ".build" } } do
		local leftover = game:GetService(path[1]):FindFirstChild(path[2])
		if leftover then
			note(`removed folder {path[1]}.{path[2]}`)
			leftover:Destroy()
		end
	end

	local lighting = game:GetService("Lighting")
	local ok, technology = pcall(function()
		return lighting.Technology
	end)
	if not ok or technology ~= roblox.Enum.Technology.Future then
		if pcall(function()
			lighting.Technology = roblox.Enum.Technology.Future
		end) then
			note("set Lighting.Technology to Future")
		end
	end
end

fs.writeFile(outPath, roblox.serializePlace(game))
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
fs.writeFile(reportPath .. ".result", `changed={changed}\n`)
