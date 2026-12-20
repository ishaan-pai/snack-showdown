--!strict
--[[
	RoundConfig
	Every tunable number for the round loop lives here so phases can be
	retimed without touching RoundManager.

	Durations are in seconds. They are currently set SHORT for testing --
	the commented value after each is the intended production duration.
]]

local RoundConfig = {
	-- How many trucks compete in a match (humans first, then bots fill in).
	MaxParticipants = 4,

	-- Players needed before the lobby countdown starts.
	MinPlayersToStart = 1,

	Durations = {
		Lobby = 5, -- production: 10
		Naming = 5, -- production: 30
		Match = 20, -- production: 300 (5 minutes)
		Results = 5, -- production: 10
	},

	-- Countdown lines are printed to Output every N seconds.
	LogInterval = 5,

	-- Names of the ReplicatedStorage objects the client reads.
	State = {
		FolderName = "RoundState",
		ParticipantsFolderName = "Participants",
		PhaseAttribute = "Phase",
		TimeLeftAttribute = "TimeLeft",
		WinnerAttribute = "Winner",
	},

	-- Phase identifiers. Also the strings published in the Phase attribute.
	Phases = {
		Lobby = "Lobby",
		Naming = "Naming",
		Match = "Match",
		Results = "Results",
	},
}

return RoundConfig
