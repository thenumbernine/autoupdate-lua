#!/usr/bin/env luajit
local table = require 'ext.table'
local path = require 'ext.path'

--[[
--requrie "dist"
-- just for load-distinfo, for autoupdate, and maybe that means autoupdate belongs in dist, but how much bigger will dist make our repo?
-- reminder: luajit -e "require 'autoupdate'()"
-- nah but this grows us by 9mb
-- I already feel bad enough packaging SDL2 and SDL3 when the so's are a few MB each (pushed me past the 10mb threshold)
--]]
-- [[ here and in dist/load-distinfo:
-- but I don't want 10MB just for this one single function ... hmm, where to put it ...
local loadDistInfo
do
	-- setup the new distinfo langfix-based loader
	local distinfoenv = setmetatable({}, {__index=_G})
	require 'langfix.env'(distinfoenv)
	require 'ext.env'(distinfoenv)
	distinfoenv.ffi = require 'ffi'
	--distinfoenv.require = require	-- needed?

	loadDistInfo = function(fn)
		local thisdistinfoenv = setmetatable({}, {__index=distinfoenv})
		assert(distinfoenv.loadfile(fn, 't', thisdistinfoenv))()
		-- keep the metatable __index so that subsequent calls like `generateBindings` will get proper env functions
		--setmetatable(thisdistinfoenv, nil)
		return thisdistinfoenv
	end
end
--]]

return function()
	local projectsDir = path((assert(os.getenv'LUA_PROJECT_PATH')))
	assert(projectsDir:exists())

	local distinfos = table()

	-- run on the cwd's distinfo?
	local distinfopath = path'distinfo'
	distinfopath = distinfopath:abs()	-- store abs, since projectsDir is gonna be abs anyways...
	local distinfo = loadDistInfo(distinfopath.path)
	distinfos:insert{path=distinfopath, env=distinfo}
print('... '..distinfopath)

	local allDeps = {}
	local leftDeps = table(distinfo.deps)
	while #leftDeps > 0 do
		local dep = leftDeps:remove(1)
		if not allDeps[dep] then
			allDeps[dep] = true

			local found
			-- but here ...
			-- ... if it is a builtin distinfo ...
			-- ... which hasn't been packaged ...
			-- ... then there's no way to find out here ...
			-- ... so for now I'll just hard-code all the builtin distinfo packages
			if dep == 'dkjson'
			or dep == 'socket'
			or dep == 'ssl'
			or dep == 'sha2'
			then
				found = true
				break
			end

			-- next try the projects/*/distinfo files
			if not found then
				local depPath = projectsDir/dep
				assert(depPath:exists(), "failed to find dependency base dir: "..depPath)
				local subdistinfopath = depPath/'distinfo'
				assert(subdistinfopath:exists(), "failed to find distinfo file: "..subdistinfopath)
				local subdistinfo
				assert(xpcall(function()
					subdistinfo = loadDistInfo(subdistinfopath.path)
				end, function(err)
					return 'for file: '..subdistinfopath..'\n'..err..'\n'..debug.traceback()
				end))
				assert(subdistinfo.files, "failed to find any files in distinfo of dep "..dep)

				-- "depPath" should be relative to the projectsDir
				-- so that the dist/platform/depPath is where the files end up
				--copyByDescTable(depPath, destDir/dep, subdistinfo.files)
				distinfos:insert{path=subdistinfopath, env=subdistinfo}
print('... '..subdistinfopath..' adding '..table.concat(subdistinfo.deps or {}, ', '))
				leftDeps:append(subdistinfo.deps)
			end
		end
	end

	local zipdir = projectsDir/'__tempzips'
	zipdir:mkdir(true)

	local https = require 'ssl.https'

	for _,info in ipairs(distinfos) do
		print(info.path, info.env.git)
		-- now for each one
		-- download the latest zip file ...
		-- ex:
		--https://github.com/thenumbernine/zip-lua/archive/refs/heads/master.zip
		--https://github.com/thenumbernine/zip-lua
		-- info.env.git
		if info.env.git then
			local zipurl = info.env.git..'/archive/refs/head/master.zip'
			info.zipfn = zipdir/(info.env.name..'.zip')
			if not info.zipfn:exists() then
				-- does ssl https have a callback on data that i can show a progress bar?

				--[[ no point in showing progress if we don't have the file size
				-- and can't get that without breaking up the request into individual conn calls and wrapping with ssl ... too much loc
				local file = info.zipfn:open'wb'
				local sizeSoFar = 0

				local sink = function(chunk, err)
					if chunk then
						sizeSoFar = sizeSoFar + #chunk
						print(string.format("Downloading: %d bytes", sizeSoFar))
						return file:write(chunk)
					else
						file:close()
						return 1
					end
				end

				assert(https.request{
					url = zipurl,
					--sink = ltn12.sink.file(info.zipfn.path),
					sink = ltn12.sink.chain(sink),
				})
				--]]
				-- [[ the easy way
				-- hmm I got an error: "closed"
				-- does github not like too many downloads at once?
				local data = assert(https.request(zipurl))
				assert(info.zipfn:write(data))
				--]]
			end
		end
	end

	local Zip = require 'zip'
	for _,info in ipairs(distinfos) do
		if info.zipfn then
			print(info.zipfn)
			local zip = Zip(info.zipfn.path)
			for f in zip:dir() do
				print('...', f)
			end
		end
	end
end
