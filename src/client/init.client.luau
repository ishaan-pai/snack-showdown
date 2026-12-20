--!strict
--[[
	Client HUD
	Reads the phase/time-left attributes the server publishes in
	ReplicatedStorage and draws them in a plain TextLabel. Display only --
	nothing here can change the round.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- The server creates this folder on startup, so the client may arrive first.
local stateFolder = ReplicatedStorage:WaitForChild(RoundConfig.State.FolderName)

--==============================================================
-- UI
--==============================================================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RoundHud"
screenGui.ResetOnSpawn = false -- survives respawns
screenGui.Parent = playerGui

local label = Instance.new("TextLabel")
label.Name = "PhaseLabel"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 16)
label.Size = UDim2.new(0, 360, 0, 64)
label.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
label.BackgroundTransparency = 0.3
label.TextColor3 = Color3.fromRGB(255, 255, 255)
label.Font = Enum.Font.GothamBold
label.TextSize = 22
label.Text = "..."
label.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = label

--==============================================================
-- Rendering
--==============================================================

local function formatTime(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return string.format("%d:%02d", minutes, seconds % 60)
end

local function render()
	local phase = stateFolder:GetAttribute(RoundConfig.State.PhaseAttribute)
	local timeLeft = stateFolder:GetAttribute(RoundConfig.State.TimeLeftAttribute)
	local winner = stateFolder:GetAttribute(RoundConfig.State.WinnerAttribute)

	local phaseText = if typeof(phase) == "string" then phase else "Loading"
	local secondsLeft = if typeof(timeLeft) == "number" then timeLeft else 0

	local text = `{phaseText}  -  {formatTime(secondsLeft)}`

	-- During the results phase, show who won underneath.
	if phaseText == RoundConfig.Phases.Results and typeof(winner) == "string" and winner ~= "" then
		text ..= `\nWinner: {winner}`
	end

	label.Text = text
end

stateFolder:GetAttributeChangedSignal(RoundConfig.State.PhaseAttribute):Connect(render)
stateFolder:GetAttributeChangedSignal(RoundConfig.State.TimeLeftAttribute):Connect(render)
stateFolder:GetAttributeChangedSignal(RoundConfig.State.WinnerAttribute):Connect(render)

render()
