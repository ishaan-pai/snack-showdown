--!strict
-- Entry point for all server code. Rojo turns src/server into a Script named
-- "Server" in ServerScriptService, with the modules beside this file as its
-- children -- so RoundManager is reached through `script.RoundManager`.

local RoundManager = require(script:WaitForChild("RoundManager"))

RoundManager.start()
