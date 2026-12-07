--!strict
-- Landing effect of a dropped find: ground ring, a burst of sparks and (for the best finds) a light pillar,
-- all scaled by the quality tier and tinted in the tier colour.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Network.Audio)
local Common = require(script.Parent.DropEffects.Common)

local LootLanding = {}

local function pillar(at: CFrame, color: Color3): ()
	local beam = Instance.new("Part")
	beam.Name = "Луч находки"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(14, 1.2, 1.2)
	beam.CFrame = at * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.rad(90))
	beam.Color = color
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.35
	beam.Anchored = true
	Common.configure(beam)
	beam.Parent = Workspace
	TweenService:Create(
		beam,
		TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(14, 0.1, 0.1), Transparency = 1 }
	):Play()
	Debris:AddItem(beam, 1.2)
end

-- at: ground point under the find; tier: 1-5 from Items.glowTier.
function LootLanding.play(at: CFrame, tier: number, color: Color3): ()
	local anchor = Instance.new("Part")
	anchor.Name = "Посадка находки"
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = at * CFrame.new(0, 0.3, 0)
	anchor.Transparency = 1
	anchor.Anchored = true
	Common.configure(anchor)
	anchor.Parent = Workspace

	Common.ring(at * CFrame.new(0, 0.1, 0), color, 2.5 + tier * 1.4, 0.45)
	local burst = Common.emitter(anchor, ColorSequence.new(color), 0.35 + 0.08 * tier, NumberRange.new(0.4, 0.8))
	burst.Speed = NumberRange.new(5, 8 + 2 * tier)
	burst.Acceleration = Vector3.new(0, -18, 0)
	burst:Emit(6 + 5 * tier)
	if tier >= 3 then
		Common.flash(anchor, color, 1 + 0.5 * tier, 8 + 2 * tier, 0.5)
	end
	if tier >= 4 then
		pillar(at, color)
	end
	Audio.at(anchor, "pickup", 0.7 + 0.15 * tier)
	Debris:AddItem(anchor, 2)
end

return LootLanding
