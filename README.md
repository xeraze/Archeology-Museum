# Archeology Museum

Code of the Roblox game "Archeology Museum" — digging excavation mounds, collecting artifacts, exhibiting them on pedestals with NPC visitors.

The code is published as-is and is not maintained. It may contain errors. Known issues:

- The DigTool GUI may not open when interacting with a mound (mismatch between the client script and the older embedded copy in the installers).
- NPCVisitor may visit only one pedestal, fall through the map, and spam errors in the console.
- The console warns about `rbxassetid://203785492` (asset type mismatch).

## Installation

Sources go into `ServerScriptService/`, `ReplicatedStorage/`, `StarterPlayerScripts/`. The installers, `BuildCode.luau` and `ScriptCheck.luau` are not included; they can be regenerated with `tools/build_installer.ps1`.

## License

See [LICENSE](LICENSE). Any use of this code requires explicit permission from the copyright holder.
