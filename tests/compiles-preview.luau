--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local count = 0
local function walk(path)
	for _, item in fs.readDir(path) do
		local child = path .. "/" .. item
		if fs.isDir(child) then
			walk(child)
		elseif item:match("%.luau$") then
			local ok, err = pcall(luau.compile, fs.readFile(child))
			assert(ok, child .. ": " .. tostring(err))
			count += 1
		end
	end
end
walk("src")
print(`Luau compiler: {count} source files accepted`)
