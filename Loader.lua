--[[
    DA HOOD // LOADER
    paste this into your executor instead of the whole script.
    change MODE to "main" for the combat suite, "farm" for the farmer.
]]

local MODE = "farm" -- "farm" | "main"
local BASE = "https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/"

local file = (MODE == "main") and "DaHoodOperator.lua" or "AutoFarm.lua"
local src, err = game:HttpGet(BASE .. file)
if not src or src == "" then
    warn("[DH] download failed: " .. tostring(err))
    return
end

local fn, loadErr = loadstring(src)
if not fn then
    warn("[DH] syntax error: " .. tostring(loadErr))
    return
end

fn()
