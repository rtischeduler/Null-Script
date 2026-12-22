local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function load(path)
	return luau.load(fs.readFile(path), { injectGlobals = true, environment = { Vector3 = roblox.Vector3 } })()
end

local base = "EditedScripts/ReplicatedStorage/Source/"
local cvars, GameMovement = load(base .. "ConVars.lua"), load(base .. "GameMovement.lua")
local V = roblox.Vector3.new

local function floor(from, to)
	if to.Y >= 0 or from.Y == to.Y then
		return { fraction = 1, endpos = to, normal = V(0, 0, 0), startsolid = false }
	end
	local fraction = math.max(from.Y, 0) / (from.Y - to.Y)
	return { fraction = fraction, endpos = from:Lerp(to, fraction), normal = V(0, 1, 0), startsolid = false }
end

local movement = GameMovement.new(cvars, floor)
local function run(ticks, forwardmove, jump)
	for _ = 1, ticks do
		movement:PlayerMove({ forward = V(0, 0, -1), right = V(1, 0, 0), forwardmove = forwardmove, sidemove = 0, jump = jump }, 0.015)
	end
end

run(200, 450, false)
assert(math.abs(movement.velocity.Magnitude - 190) < 0.5, "run speed " .. movement.velocity.Magnitude)
run(200, 0, false)
assert(movement.velocity.Magnitude == 0, "friction stop")
local peak = 0
for _ = 1, 60 do
	run(1, 0, true)
	peak = math.max(peak, movement.origin.Y)
end
assert(peak > 19 and peak < 23, "jump height " .. peak)
assert(movement.onGround, "landed")
local clipped = GameMovement.ClipVelocity(V(10, -10, 0), V(0, 1, 0), 1)
assert(clipped.X == 10 and clipped.Y == 0, "clip")
local function ice(from, to)
	local result = floor(from, to)
	result.surface = { friction = 0.1, jump = 1 }
	return result
end
movement = GameMovement.new(cvars, ice)
run(20, 450, false)
assert(movement.surfaceFriction == 0.125, "ice friction")
assert(movement.velocity.Magnitude < 100, "ice accelerates slowly")
print("ok, jump peak", peak)
