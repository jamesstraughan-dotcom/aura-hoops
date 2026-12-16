# Aura Hoops scripts

Exported read-only from the Roblox Studio place "aura hoops" (placeId 105945404276950) on 2026-12-11. File names follow the Rojo convention: `.server.lua` = Script, `.client.lua` = LocalScript, `.lua` = ModuleScript.

| File | Explorer path | Class | Lines |
|---|---|---|---|
| `StarterPlayer/StarterPlayerScripts/HoopsControls.client.lua` | `game.StarterPlayer.StarterPlayerScripts.HoopsControls` | LocalScript | 314 |
| `StarterPlayer/StarterPlayerScripts/ProgressionUI.client.lua` | `game.StarterPlayer.StarterPlayerScripts.ProgressionUI` | LocalScript | 268 |
| `StarterPlayer/StarterPlayerScripts/ShopUI.client.lua` | `game.StarterPlayer.StarterPlayerScripts.ShopUI` | LocalScript | 450 |
| `StarterPlayer/StarterPlayerScripts/MenuUI.client.lua` | `game.StarterPlayer.StarterPlayerScripts.MenuUI` | LocalScript | 429 |
| `StarterPlayer/StarterPlayerScripts/TutorialUI.client.lua` | `game.StarterPlayer.StarterPlayerScripts.TutorialUI` | LocalScript | new |
| `StarterPlayer/StarterPlayerScripts/FxUI.client.lua` | `game.StarterPlayer.StarterPlayerScripts.FxUI` | LocalScript | 635 |
| `ReplicatedStorage/HoopsConfig.lua` | `game.ReplicatedStorage.HoopsConfig` | ModuleScript | 246 |
| `ServerScriptService/BallServer.server.lua` | `game.ServerScriptService.BallServer` | Script | 1161 |
| `ServerScriptService/ProgressionServer.server.lua` | `game.ServerScriptService.ProgressionServer` | Script | 581 |
| `ServerScriptService/MatchServer.server.lua` | `game.ServerScriptService.MatchServer` | Script | 296 |
| `ServerScriptService/CosmeticsServer.server.lua` | `game.ServerScriptService.CosmeticsServer` | Script | 224 |
| `ServerScriptService/LeaderboardServer.server.lua` | `game.ServerScriptService.LeaderboardServer` | Script | 118 |
| `ServerScriptService/LobbyServer.server.lua` | `game.ServerScriptService.LobbyServer` | Script | 464 |
| `ServerScriptService/BotServer.server.lua` | `game.ServerScriptService.BotServer` | Script | 253 |
| `ServerScriptService/AbilityServer.server.lua` | `game.ServerScriptService.AbilityServer` | Script | new |

Total: 15 scripts. New RemoteEvents (Block, Move, Taunt, TutorialDone, ClaimGroup, UseAbility, UseBooster) are created by the server scripts at start-up, so nothing has to be added by hand.

The source of truth is the Studio place. This repo is a copy for backup and for code-graph tools (Graphify).
