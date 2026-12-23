-- Verwaltet alle laufenden Runs (mehrere Gruppen gleichzeitig möglich).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Run = require(script.Parent.Run)
local PlayerService = require(script.Parent.PlayerService)

local RunManager = {}

local slots = {} -- slot -> run
local runOf = {} -- player -> run

function RunManager.runOf(player)
	return runOf[player]
end

function RunManager.startRun(players)
	local slot = 0
	while slots[slot] do
		slot += 1
	end
	local run = Run.new(RunManager, slot, players)
	slots[slot] = run
	for _, p in ipairs(players) do
		runOf[p] = run
	end
	run:start()
	return run
end

function RunManager:release(run)
	if slots[run.slot] == run then
		slots[run.slot] = nil
	end
	for p, r in pairs(runOf) do
		if r == run then
			runOf[p] = nil
		end
	end
end

function RunManager.start()
	PlayerService.onDied = function(player)
		local run = runOf[player]
		if run then
			run:onDied(player)
		else
			-- in der Lobby: einfach neu erscheinen
			task.delay(3, function()
				if player.Parent and not runOf[player] then
					PlayerService.spawnAt(player, PlayerService.lobbySpawn)
				end
			end)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		local run = runOf[player]
		if run then
			runOf[player] = nil
			run:removePlayer(player)
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local action = prompt:GetAttribute("Action")
		local run = runOf[player]
		if action and run then
			run:onInteract(player, action, prompt)
		end
	end)

	-- Blickrichtung für Die Puppe
	Remotes.Look.OnServerEvent:Connect(function(player, origin, dir)
		local run = runOf[player]
		if run then
			run:setLook(player, origin, dir)
		end
	end)
end

return RunManager
