--!strict
-- Container models from the Creator Store (safe body and door). Loaded like the item models
-- (AssetService:LoadAssetAsync, needs "Allow Loading Third Party Assets"); until a model has loaded, or if it
-- fails, the container is built from our own parts.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
type Build = Common.Build

local ATTEMPTS = 3

-- Free store models by different creators: cardboard box (Error_Code), crate (Criticallc), safe (Ken1602),
-- cargo container pack (Spacielle), pirate chest (Ramonzinhu).
local IDS: { [string]: number } = {
	box = 106949355294663,
	crate = 15225053029,
	safe = 5120639836,
	cargo = 13502495829,
	secret = 138159578578190,
}

export type PlaceOptions = {
	Center: Vector3,
	Rotation: CFrame?,
	Scale: number,
	-- Frame the model is measured from; the bounding box centre by default.
	Reference: ((Model) -> CFrame)?,
	-- Parts for which this returns false are left out.
	Keep: ((BasePart) -> boolean)?,
}

local Assets = {}
local templates: { [string]: Model } = {}

local function load(name: string, assetId: number): ()
	for attempt = 1, ATTEMPTS do
		local ok, loaded = pcall(AssetService.LoadAssetAsync, AssetService, assetId)
		if ok and loaded then
			for _, object in loaded:GetDescendants() do
				if
					object:IsA("LuaSourceContainer")
					or object:IsA("Sound")
					or object:IsA("ClickDetector")
					or object:IsA("ProximityPrompt")
					or object:IsA("JointInstance")
					or object:IsA("Constraint")
				then
					object:Destroy()
				end
			end
			templates[name] = loaded
			return
		end
		task.wait(2 ^ attempt)
	end
	warn(`[ContainerAssets] Failed to load the {name} model ({assetId}), using the built-in one`)
end

function Assets.preload(): ()
	if Workspace:GetAttribute("UseStoreModels") == false then
		return
	end
	for name, assetId in IDS do
		task.spawn(load, name, assetId)
	end
end

-- Returns a fresh copy of the model, or nil while it is not loaded.
function Assets.clone(name: string): Model?
	local template = templates[name]
	return if template then template:Clone() else nil
end

-- Moves the parts of a loaded model into the container: scaled around the reference frame, turned by Rotation and
-- centred at Center. Every part becomes anchored and gets its rest frame in the layout. Returns the parts, or nil
-- while the model is not loaded (the caller then builds the container from its own parts).
function Assets.place(b: Build, name: string, options: PlaceOptions): { BasePart }?
	local loaded = Assets.clone(name)
	if not loaded then
		return nil
	end
	local reference = if options.Reference then options.Reference(loaded) else (loaded:GetBoundingBox())
	local rotation = options.Rotation or CFrame.identity
	local scale = options.Scale
	local candidates: { BasePart } = {}
	for _, object in loaded:GetDescendants() do
		if object:IsA("BasePart") then
			table.insert(candidates, object)
		end
	end
	local placed: { BasePart } = {}
	for _, piece in candidates do
		if options.Keep and not options.Keep(piece) then
			continue
		end
		local relative = reference:ToObjectSpace(piece.CFrame)
		local frame = CFrame.new(options.Center) * rotation * (relative.Rotation + relative.Position * scale)
		if not piece:IsA("PartOperation") then
			piece.Size = piece.Size * scale
		end
		piece.CFrame = frame
		piece.Anchored = true
		piece.CanQuery = true
		piece.Parent = b.Model
		b.Layout.Rest[piece :: any] = frame
		table.insert(placed, piece)
	end
	loaded:Destroy()
	-- Store models keep their own look: the generic texture pass is skipped for this container.
	b.Model:SetAttribute("Store", true)
	return placed
end

return Assets
