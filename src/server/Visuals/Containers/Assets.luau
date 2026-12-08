--!strict
-- Container models from the Creator Store (safe body and door). Loaded like the item models
-- (AssetService:LoadAssetAsync, needs "Allow Loading Third Party Assets"); until a model has loaded, or if it
-- fails, the container is built from our own parts.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local ATTEMPTS = 3

local IDS: { [string]: number } = {
	safe = 8999993265,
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

return Assets
