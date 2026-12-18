--!strict
local LocalAdminPolicy = {}

function LocalAdminPolicy.available(
	sceneOptIn: boolean,
	adminOptIn: boolean,
	inStudio: boolean,
	placeId: number,
	cloudSetting: unknown
): boolean
	return sceneOptIn == true
		and adminOptIn == true
		and inStudio == true
		and placeId == 0
		and (cloudSetting == nil or cloudSetting == false)
end

function LocalAdminPolicy.approvedCommand(command: string): boolean
	return command == "hello" or command == "coins" or command == "level" or command == "order" or command == "perks"
end

return LocalAdminPolicy
