--!strict
local ExternalContainerFacing = {}

function ExternalContainerFacing.ring(floor: Vector3, hall: Vector3): CFrame?
	local facing = Vector3.new(hall.X - floor.X, 0, hall.Z - floor.Z)
	if facing.Magnitude < 0.1 then
		return nil
	end
	return CFrame.lookAt(floor, floor + facing.Unit, Vector3.yAxis)
end

return ExternalContainerFacing
