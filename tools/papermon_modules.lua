-- One import cache per test. Preload host substitutes
-- in the same table so nested imports see the same modules as their caller.
local modules,root=...
root=root or "mods/papermon"
local function import(name)
    if not modules[name] then
        local chunk=assert(loadfile(root.."/"..name..".lua"))
        modules[name]=chunk({},import)
    end
    return modules[name]
end
return import
