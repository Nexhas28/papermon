-- Exercise Gen1Recomp's release matcher with both possible GitHub asset orders.
package.path = assert(arg[1], "expected Gen1Recomp root") .. "/?.lua;" .. package.path
local Json = require("src.link.Json")
local Manifest = require("src.mods.Manifest")
local Update = require("src.mods.ModUpdate")

local function readMod(id)
    local file = assert(io.open("mods/" .. id .. "/manifest.json"))
    local mod = assert(Json.decode(file:read("*a")))
    file:close()
    assert(mod.id == id)
    mod.github = assert(Manifest.parseGithub(mod.github))
    assert(mod.github:lower() == "nexhas28/papermon")
    mod.asset = {name = id .. "-" .. mod.version .. ".zip"}
    return mod
end

local base = readMod("papermon")
local battles = readMod("papermon_battles")
assert(base.version == battles.version, "Both mods must match the release tag")
-- Gen1Recomp 0.4.20 caches one selected ZIP per case-sensitive repo string.
assert(base.github ~= battles.github, "Keep separate launcher cache keys")
local release = {tag_name = "v" .. base.version, assets = {base.asset, battles.asset}}
for order = 1, 2 do
    for _, mod in ipairs({base, battles}) do
        local parsed = assert(Update.parseRelease(release, mod.id))
        assert(parsed.zip.name == mod.asset.name, mod.id .. " matched the wrong ZIP")
        assert(Update.statusFor(mod.version, {parsed}) == "current")
        assert(Update.statusFor("1.1.0", {parsed}) == "available")
    end
    release.assets = {battles.asset, base.asset}
end
print("Shared release update checks passed")
