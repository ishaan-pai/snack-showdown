--!strict
--[[
	RoundManager
	Server-authoritative round loop: Lobby -> Naming -> Match -> Results -> repeat.

	The server owns all state. It publishes a read-only view of the current
	phase, the time left and the participant list into ReplicatedStorage so
	clients can display it; clients never drive the loop.

	Gameplay is intentionally absent -- this is the timing skeleton only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local TruckNames = require(Shared:WaitForChild("TruckNames"))

-- A participant is either a real player (userId set) or a placeholder bot.
export type Participant = {
	name: string,
	userId: number?,
	isBot: boolean,
	truckName: string?,
}

local RoundManager = {}

local participants: { Participant } = {}
local started = false

-- The ReplicatedStorage objects the client reads. Created once in start().
local stateFolder: Folder
local participantsFolder: Folder

--==============================================================
-- State replication
--==============================================================

local function buildStateObjects()
	stateFolder = Instance.new("Folder")
	stateFolder.Name = RoundConfig.State.FolderName
	stateFolder:SetAttribute(RoundConfig.State.PhaseAttribute, RoundConfig.Phases.Lobby)
	stateFolder:SetAttribute(RoundConfig.State.TimeLeftAttribute, 0)
	stateFolder:SetAttribute(RoundConfig.State.WinnerAttribute, "")

	participantsFolder = Instance.new("Folder")
	participantsFolder.Name = RoundConfig.State.ParticipantsFolderName
	participantsFolder.Parent = stateFolder

	stateFolder.Parent = ReplicatedStorage
end

local function setPhase(phase: string, timeLeft: number)
	stateFolder:SetAttribute(RoundConfig.State.PhaseAttribute, phase)
	stateFolder:SetAttribute(RoundConfig.State.TimeLeftAttribute, timeLeft)
end

local function setTimeLeft(timeLeft: number)
	stateFolder:SetAttribute(RoundConfig.State.TimeLeftAttribute, timeLeft)
end

local function setWinner(winnerName: string)
	stateFolder:SetAttribute(RoundConfig.State.WinnerAttribute, winnerName)
end

-- Mirrors `participants` into ReplicatedStorage: one StringValue per
-- participant, named after the participant, holding its truck name.
local function publishParticipants()
	participantsFolder:ClearAllChildren()
	for _, participant in participants do
		local value = Instance.new("StringValue")
		value.Name = participant.name
		value.Value = participant.truckName or ""
		value:SetAttribute("IsBot", participant.isBot)
		value.Parent = participantsFolder
	end
end

--==============================================================
-- Participant helpers
--==============================================================

-- Participants who are real players AND are still connected to the server.
local function countHumanParticipants(): number
	local count = 0
	for _, participant in participants do
		local userId = participant.userId
		if not participant.isBot and userId ~= nil and Players:GetPlayerByUserId(userId) then
			count += 1
		end
	end
	return count
end

-- Drops a player from the active match. Safe to call for someone who was
-- never a participant (e.g. they joined mid-match).
local function removeParticipantByUserId(userId: number)
	for index = #participants, 1, -1 do
		local participant = participants[index]
		if participant.userId == userId then
			table.remove(participants, index)
			print(`[RoundManager] {participant.name} left -- removed from the match`)
		end
	end
	publishParticipants()
end

-- Snapshots everyone in the server, then pads up to MaxParticipants with bots.
local function buildParticipantList()
	table.clear(participants)

	for _, player in Players:GetPlayers() do
		if #participants >= RoundConfig.MaxParticipants then
			break
		end
		table.insert(participants, {
			name = player.Name,
			userId = player.UserId,
			isBot = false,
		})
	end

	local botIndex = 0
	while #participants < RoundConfig.MaxParticipants do
		botIndex += 1
		table.insert(participants, {
			name = `Bot {botIndex}`,
			userId = nil,
			isBot = true,
		})
	end

	publishParticipants()
end

--==============================================================
-- Phase runner
--==============================================================

--[[
	Counts a phase down one second at a time.

	`onTick` is called after each second; returning false aborts the phase
	early. Returns true if the phase ran all the way to zero.
]]
local function runPhase(phase: string, duration: number, onTick: (() -> boolean)?): boolean
	setPhase(phase, duration)
	print(`[RoundManager] Phase -> {phase} ({duration}s)`)

	local timeLeft = duration
	while timeLeft > 0 do
		task.wait(1)
		timeLeft -= 1
		setTimeLeft(timeLeft)

		if timeLeft > 0 and timeLeft % RoundConfig.LogInterval == 0 then
			print(`[RoundManager] {phase}: {timeLeft}s left`)
		end

		if onTick and not onTick() then
			print(`[RoundManager] {phase} aborted early`)
			return false
		end
	end

	return true
end

-- Abort rule for the in-match phases: with every human gone there is nothing
-- left to play for, so drop back to the lobby.
local function humansRemain(): boolean
	return countHumanParticipants() > 0
end

--==============================================================
-- Phases
--==============================================================

local function lobbyPhase(): boolean
	table.clear(participants)
	publishParticipants()
	setWinner("")
	setPhase(RoundConfig.Phases.Lobby, 0)

	-- Hold here until enough players have joined.
	local announced = false
	while #Players:GetPlayers() < RoundConfig.MinPlayersToStart do
		if not announced then
			print(`[RoundManager] Waiting for {RoundConfig.MinPlayersToStart} player(s)...`)
			announced = true
		end
		task.wait(1)
	end

	return runPhase(RoundConfig.Phases.Lobby, RoundConfig.Durations.Lobby, function(): boolean
		-- Everyone left during the countdown: go back to waiting.
		return #Players:GetPlayers() >= RoundConfig.MinPlayersToStart
	end)
end

local function namingPhase(): boolean
	buildParticipantList()

	local names = TruckNames.pickUnique(#participants)
	for index, participant in participants do
		participant.truckName = names[index]
		print(`[RoundManager] {participant.name} is driving "{participant.truckName}"`)
	end
	publishParticipants()

	return runPhase(RoundConfig.Phases.Naming, RoundConfig.Durations.Naming, humansRemain)
end

local function matchPhase(): boolean
	return runPhase(RoundConfig.Phases.Match, RoundConfig.Durations.Match, humansRemain)
end

local function resultsPhase()
	-- Placeholder scoring: the winner is drawn at random from whoever is left.
	if #participants > 0 then
		local winner = participants[math.random(#participants)]
		local truckName = winner.truckName or "Unnamed"
		setWinner(`{winner.name} ({truckName})`)
		print(`[RoundManager] Winner: {winner.name} -- "{truckName}"`)
	else
		setWinner("Nobody")
		print("[RoundManager] No participants left -- no winner")
	end

	-- Results always play out in full so players can read them.
	runPhase(RoundConfig.Phases.Results, RoundConfig.Durations.Results)
end

--==============================================================
-- Entry point
--==============================================================

function RoundManager.start()
	assert(not started, "RoundManager.start() called twice")
	started = true

	buildStateObjects()

	Players.PlayerRemoving:Connect(function(player: Player)
		removeParticipantByUserId(player.UserId)
	end)

	task.spawn(function()
		-- Each iteration is one full round. A phase returning false means it
		-- aborted, so we restart the cycle from the lobby.
		while true do
			if not lobbyPhase() then
				continue
			end
			if not namingPhase() then
				continue
			end
			if not matchPhase() then
				continue
			end
			resultsPhase()
		end
	end)

	print("[RoundManager] Started")
end

return RoundManager
