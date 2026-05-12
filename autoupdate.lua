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
	local distinfo = loadDistInfo'distinfo'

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
			then
				found = true
				break
			end

			-- next try the projects/*/distinfo files
			if not found then
				local depPath = projectsDir/dep
				assert(depPath:exists(), "failed to find dependency base dir: "..depPath)
				local distinfopath = depPath/'distinfo'
				assert(distinfopath:exists(), "failed to find distinfo file: "..distinfopath)
				local subdistinfo
				assert(xpcall(function()
					subdistinfo = loadDistInfo(distinfopath.path)
				end, function(err)
					return 'for file: '..distinfopath..'\n'..err..'\n'..debug.traceback()
				end))
				assert(subdistinfo.files, "failed to find any files in distinfo of dep "..dep)

				-- "depPath" should be relative to the projectsDir
				-- so that the dist/platform/depPath is where the files end up
				copyByDescTable(depPath, destDir/dep, subdistinfo.files)
print('... '..dep..' adding '..table.concat(subdistinfo.deps or {}, ', '))
				leftDeps:append(subdistinfo.deps)
			end
		end
	end


--[[
	-- open cwd's 'distinfo'
	-- scan sub-distinfos
	-- for all, check the git url
	for f in projectsDir:rdir(function(fn, isdir)
		if not isdir
		and path(fn):getname() == 'distinfo'
		then
print('found', fn)
			distinfos:insert(fn)
		end
		return true
	end) do end
--]]
end
