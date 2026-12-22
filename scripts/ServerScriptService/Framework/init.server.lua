-- The only entry point. Builds the world, voxelises the map and unpacks the client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Voxel = require(script.Server.Voxel)

require(script.Server.Graphics).apply()
local map = require(script.Server.World).build()

local remote = Instance.new("RemoteEvent")
remote.Name = "SledgeHit"
remote.Parent = ReplicatedStorage

local lastHit = setmetatable({}, { __mode = "k" })
remote.OnServerEvent:Connect(function(player, position, seed)
	-- never trust the client: check type, rate and reach, then re-cast on the server
	if typeof(position) ~= "Vector3" or type(seed) ~= "number" or seed % 1 ~= 0 or math.abs(seed) > 1e6 or os.clock() - (lastHit[player] or 0) < 0.45 then
		return
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local offset = position - head.Position
	if not (offset.Magnitude > 0.1 and offset.Magnitude < 10) then
		return
	end
	lastHit[player] = os.clock()

	local function apply(point)
		-- others get the event before the chunks change, so they can throw their own debris
		for _, other in game:GetService("Players"):GetPlayers() do
			if other ~= player then
				remote:FireClient(other, point, offset.Unit, seed)
			end
		end
		Voxel.hit(point, offset.Unit, seed)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = Voxel.targets()
	local result = workspace:Raycast(head.Position, offset + offset.Unit * 1.5, params)
	if result then
		-- use the client's exact point when it agrees, so its predicted hole matches
		apply((result.Position - position).Magnitude < 1 and position or result.Position)
		return
	end
	-- a ray starting inside something misses it, so point-blank hits use an overlap test
	if offset.Magnitude < 4 then
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Include
		overlap.FilterDescendantsInstances = Voxel.targets()
		if #workspace:GetPartBoundsInRadius(position, 2, overlap) > 0 then
			apply(position)
		end
	end
end)

Voxel.convert(map)

local client = script.Client:Clone()
client.Name = "FrameworkClient"
client.Parent = ReplicatedStorage
