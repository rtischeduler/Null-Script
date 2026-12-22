local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath, outPath, reportPath, root, manifestPath = table.unpack(process.args)
local game = roblox.deserializePlace(fs.readFile(placePath))

local specialClasses = { StarterPlayerScripts = true, StarterCharacterScripts = true }
local changed, lines = 0, { "# Edited scripts" }

for file in string.gmatch(fs.readFile(manifestPath), "[^\r\n]+") do
	local parts = string.split(file, "/")
	local leaf = table.remove(parts)
	local className, name = "ModuleScript", string.match(leaf, "^(.*)%.lua$")
	if string.match(leaf, "%.client%.lua$") then
		className, name = "LocalScript", string.match(leaf, "^(.*)%.client%.lua$")
	elseif string.match(leaf, "%.server%.lua$") then
		className, name = "Script", string.match(leaf, "^(.*)%.server%.lua$")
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

	local script = parent:FindFirstChild(name)
	local action = "updated"
	if not script then
		script = roblox.Instance.new(className)
		script.Name = name
		script.Parent = parent
		action = "created"
	end
	assert(script.ClassName == className, `{file}: place has a {script.ClassName}, expected {className}`)

	local source = fs.readFile(`{root}/{file}`)
	if action == "created" or script.Source ~= source then
		script.Source = source
		changed += 1
		table.insert(lines, `- {action} {file}`)
	end
end

fs.writeFile(outPath, roblox.serializePlace(game))
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
fs.writeFile(reportPath .. ".result", `changed={changed}\n`)
