--!strict
-- Точка входа клиента. Логику сюда не добавлять — только в Controllers/.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)

local Profile = require(ReplicatedStorage.Shared.Config.LocalScenePreview)

if Profile.Enabled then
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 6)
	if remotes and remotes:GetAttribute("CorpaLocalPreview") == true then
		Loader.load(script.Parent.Controllers, {
			DataController = true,
			SimulatorController = true,
			AdminController = remotes:GetAttribute("CorpaLocalAdmin") == true,
		})
	end
else
	Loader.load(script.Parent.Controllers)
end
