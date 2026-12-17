# Archeology Museum (Roblox)

An archeology/museum game for Roblox: digging excavation mounds, collecting artifacts, exhibiting them on pedestals with NPC visitors.

## Status

The project is abandoned and published as-is for portfolio viewing. It is not maintained.

The code contains known bugs:

- DigTool GUI may not open when interacting with a mound, due to a mismatch between `StarterPlayerScripts/DigTool.client.luau` (expects mounds in `workspace.MoundParts`) and the older embedded copy in the installers (expects `workspace.DigSites`).
- NPCVisitor (`ServerScriptService/Museum/NPCVisitor.luau`) may visit only one pedestal, fall through the map when starting an inspection, and spam `Обратный путь не посчитан` in the console.
- The console warns about `rbxassetid://203785492` (asset type mismatch).

Startup, zones, economy and the day/night cycle worked fine, but there are no guarantees.

## Installation

Sources go into `ServerScriptService/`, `ReplicatedStorage/`, `StarterPlayerScripts/` and so on. The installers (`ScriptInstaller_Stage2_Part*.luau`), `BuildCode.luau` and `ScriptCheck.luau` are not included in this repo; they can be regenerated with `tools/build_installer.ps1`.

## License

Proprietary. See [LICENSE](LICENSE). Any use of this code, including in games and experiences, requires explicit permission from the copyright holder.
