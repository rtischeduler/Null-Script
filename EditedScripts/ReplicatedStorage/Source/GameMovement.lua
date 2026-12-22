local GameMovement = {}
GameMovement.__index = GameMovement

local STAND_HEIGHT, DUCK_HEIGHT = 72, 36
local TIME_TO_DUCK = 0.4
local NON_JUMP_VELOCITY = 140
local AIR_SPEED_CAP = 30
local UP = Vector3.new(0, 1, 0)

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function withY(v, y)
	return Vector3.new(v.X, y, v.Z)
end

function GameMovement.ClipVelocity(velocity, normal, overbounce)
	local out = velocity - normal * (velocity:Dot(normal) * overbounce)
	local adjust = out:Dot(normal)
	if adjust < 0 then
		out -= normal * adjust
	end
	return out
end

function GameMovement.new(cvars, trace)
	return setmetatable({
		cvars = cvars,
		trace = trace,
		origin = Vector3.zero,
		velocity = Vector3.zero,
		onGround = false,
		ducked = false,
		duckTime = 0,
		surfaceFriction = 1,
		maxSpeed = cvars.hl2_normspeed,
		oldJump = false,
	}, GameMovement)
end

function GameMovement:Height()
	return self.ducked and DUCK_HEIGHT or STAND_HEIGHT
end

function GameMovement:TraceHull(from, to)
	return self.trace(from, to, self:Height())
end

function GameMovement:CheckVelocity()
	local m = self.cvars.sv_maxvelocity
	local v = self.velocity
	self.velocity = Vector3.new(math.clamp(v.X, -m, m), math.clamp(v.Y, -m, m), math.clamp(v.Z, -m, m))
end

function GameMovement:HalfGravity(dt)
	self.velocity -= UP * (self.cvars.sv_gravity * 0.5 * dt)
	self:CheckVelocity()
end

function GameMovement:Friction(dt)
	local speed = self.velocity.Magnitude
	if speed < 0.1 then
		return
	end
	local drop = 0
	if self.onGround then
		local control = math.max(speed, self.cvars.sv_stopspeed)
		drop = control * self.cvars.sv_friction * self.surfaceFriction * dt
	end
	self.velocity *= math.max(speed - drop, 0) / speed
end

function GameMovement:Accelerate(wishdir, wishspeed, accel, dt)
	local addspeed = wishspeed - self.velocity:Dot(wishdir)
	if addspeed <= 0 then
		return
	end
	self.velocity += wishdir * math.min(accel * dt * wishspeed * self.surfaceFriction, addspeed)
end

function GameMovement:AirAccelerate(wishdir, wishspeed, accel, dt)
	local addspeed = math.min(wishspeed, AIR_SPEED_CAP) - self.velocity:Dot(wishdir)
	if addspeed <= 0 then
		return
	end
	self.velocity += wishdir * math.min(accel * wishspeed * dt * self.surfaceFriction, addspeed)
end

function GameMovement:WishMove(cmd)
	local forward = flat(cmd.forward)
	local right = flat(cmd.right)
	forward = forward.Magnitude > 0 and forward.Unit or Vector3.zero
	right = right.Magnitude > 0 and right.Unit or Vector3.zero
	local wish = forward * cmd.forwardmove + right * cmd.sidemove
	local speed = wish.Magnitude
	if speed == 0 then
		return Vector3.zero, 0
	end
	return wish.Unit, math.min(speed, self.maxSpeed)
end

function GameMovement:TryPlayerMove(dt)
	local planes = {}
	local original, primal = self.velocity, self.velocity
	local timeLeft, allFraction = dt, 0
	for _ = 1, 4 do
		if self.velocity.Magnitude == 0 then
			break
		end
		local pm = self:TraceHull(self.origin, self.origin + self.velocity * timeLeft)
		allFraction += pm.fraction
		if pm.allsolid then
			self.velocity = Vector3.zero
			return
		end
		if pm.fraction > 0 then
			self.origin = pm.endpos
			original = self.velocity
			table.clear(planes)
		end
		if pm.fraction == 1 then
			break
		end
		timeLeft -= timeLeft * pm.fraction
		if #planes >= 5 then
			self.velocity = Vector3.zero
			break
		end
		table.insert(planes, pm.normal)
		if #planes == 1 and not self.onGround then
			local bounce = 1
			if pm.normal.Y <= 0.7 then
				bounce = 1 + self.cvars.sv_bounce * (1 - self.surfaceFriction)
			end
			self.velocity = GameMovement.ClipVelocity(original, planes[1], bounce)
			original = self.velocity
		else
			local found = false
			for i, plane in planes do
				local clipped = GameMovement.ClipVelocity(original, plane, 1)
				local ok = true
				for j, other in planes do
					if j ~= i and clipped:Dot(other) < 0 then
						ok = false
						break
					end
				end
				self.velocity = clipped
				if ok then
					found = true
					break
				end
			end
			if not found then
				if #planes ~= 2 then
					self.velocity = Vector3.zero
					break
				end
				local dir = planes[1]:Cross(planes[2]).Unit
				self.velocity = dir * dir:Dot(self.velocity)
			end
			if self.velocity:Dot(primal) <= 0 then
				self.velocity = Vector3.zero
				break
			end
		end
	end
	if allFraction == 0 then
		self.velocity = Vector3.zero
	end
end

function GameMovement:StepMove(dt)
	local startPos, startVel = self.origin, self.velocity
	local step = UP * (self.cvars.sv_stepsize + 0.03125)

	self:TryPlayerMove(dt)
	local downPos, downVel = self.origin, self.velocity

	self.origin, self.velocity = startPos, startVel
	self.origin = self:TraceHull(self.origin, self.origin + step).endpos
	self:TryPlayerMove(dt)
	local pm = self:TraceHull(self.origin, self.origin - step)
	if pm.fraction < 1 and pm.normal.Y < 0.7 then
		self.origin, self.velocity = downPos, downVel
		return
	end
	self.origin = pm.endpos

	if flat(downPos - startPos).Magnitude > flat(self.origin - startPos).Magnitude then
		self.origin, self.velocity = downPos, downVel
	else
		self.velocity = withY(self.velocity, downVel.Y)
	end
end

function GameMovement:StayOnGround()
	local start = self:TraceHull(self.origin, self.origin + UP * 2).endpos
	local pm = self:TraceHull(start, self.origin - UP * self.cvars.sv_stepsize)
	if pm.fraction > 0 and pm.fraction < 1 and pm.normal.Y >= 0.7 then
		self.origin = pm.endpos
	end
end

function GameMovement:WalkMove(cmd, dt)
	local wishdir, wishspeed = self:WishMove(cmd)
	self.velocity = flat(self.velocity)
	self:Accelerate(wishdir, wishspeed, self.cvars.sv_accelerate, dt)
	self.velocity = flat(self.velocity)
	if self.velocity.Magnitude < 1 then
		self.velocity = Vector3.zero
		return
	end
	local pm = self:TraceHull(self.origin, self.origin + self.velocity * dt)
	if pm.fraction == 1 then
		self.origin = pm.endpos
	else
		self:StepMove(dt)
	end
	self:StayOnGround()
end

function GameMovement:AirMove(cmd, dt)
	local wishdir, wishspeed = self:WishMove(cmd)
	self:AirAccelerate(wishdir, wishspeed, self.cvars.sv_airaccelerate, dt)
	self:TryPlayerMove(dt)
end

function GameMovement:CategorizePosition()
	self.surfaceFriction = 1
	if self.velocity.Y > NON_JUMP_VELOCITY then
		self.onGround = false
		return
	end
	local pm = self:TraceHull(self.origin, self.origin - UP * 2)
	self.onGround = pm.fraction < 1 and pm.normal.Y >= 0.7
	if self.onGround then
		self.surface = pm.surface
		if pm.surface then
			self.surfaceFriction = math.min(pm.surface.friction * 1.25, 1)
		end
	end
	if not self.onGround and self.velocity.Y > 0 then
		self.surfaceFriction = 0.25
	end
end

function GameMovement:CheckJumpButton(cmd, dt)
	if not self.onGround or self.oldJump then
		return
	end
	self.onGround = false
	local impulse = self.cvars.sv_jump_impulse * (self.surface and self.surface.jump or 1)
	if self.ducked then
		self.velocity = withY(self.velocity, impulse)
	else
		self.velocity += UP * impulse
	end
	if self.cvars.sv_jump_boost then
		local forward = flat(cmd.forward).Unit
		local perc = (not cmd.sprint and not self.ducked) and 0.5 or 0.1
		local addition = math.abs(cmd.forwardmove * perc)
		local maxSpeed = self.maxSpeed * (1 + perc)
		local newSpeed = addition + flat(self.velocity).Magnitude
		if newSpeed > maxSpeed then
			addition -= newSpeed - maxSpeed
		end
		if cmd.forwardmove < 0 then
			addition = -addition
		end
		self.velocity += forward * addition
	end
	self:HalfGravity(dt)
end

function GameMovement:Duck(cmd, dt)
	local lift = UP * (STAND_HEIGHT - DUCK_HEIGHT)
	if cmd.duck then
		if not self.ducked then
			self.duckTime += dt
			if not self.onGround then
				self.ducked = true
				self.origin += lift
			elseif self.duckTime >= TIME_TO_DUCK then
				self.ducked = true
			end
		end
		return
	end
	self.duckTime = 0
	if self.ducked then
		local target = self.onGround and self.origin or self.origin - lift
		if not self.trace(target, target, STAND_HEIGHT).startsolid then
			self.ducked = false
			self.origin = target
		end
	end
end

function GameMovement:PlayerMove(cmd, dt)
	self.maxSpeed = cmd.sprint and self.cvars.hl2_sprintspeed
		or cmd.walk and self.cvars.hl2_walkspeed
		or self.cvars.hl2_normspeed
	self:CategorizePosition()
	self:Duck(cmd, dt)
	if self.ducked and self.onGround then
		cmd.forwardmove *= 0.33333
		cmd.sidemove *= 0.33333
		self.maxSpeed *= 0.33333
	end

	self:HalfGravity(dt)
	if cmd.jump then
		self:CheckJumpButton(cmd, dt)
	end
	self.oldJump = cmd.jump

	if self.onGround then
		self.velocity = flat(self.velocity)
		self:Friction(dt)
	end
	self:CheckVelocity()
	if self.onGround then
		self:WalkMove(cmd, dt)
	else
		self:AirMove(cmd, dt)
	end
	self:CategorizePosition()
	self:CheckVelocity()
	self:HalfGravity(dt)
	if self.onGround then
		self.velocity = flat(self.velocity)
	end
end

return GameMovement
