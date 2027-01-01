-- lose a siege at 4 s, start again at ~16 s: count wave notices, they must come 19 s apart and only once
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local R=game.ReplicatedStorage.Remotes local t0=os.clock() R.Notify.OnClientEvent:Connect(function(t) if tostring(t):find("Onda") then print(string.format("W %.1fs %s",os.clock()-t0,t)) end end)
local r=game:GetService("CollectionService"):GetTagged("Radio")[1] local function use(q) q:InputHoldBegin() task.wait(q.HoldDuration+.3) q:InputHoldEnd() task.wait(.8) end
p.Character:PivotTo(CFrame.new(-334,4,386)) task.wait(2) R.Craft:FireServer("TestParts") task.wait(1) p.Character:PivotTo(CFrame.new(r.Position+Vector3.new(0,1,4))) task.wait(1) use(r.ProximityPrompt) use(r.ProximityPrompt) print("W first siege",os.clock()-t0)
task.wait(3) R.Craft:FireServer("TestDie") task.wait(3) R.Spawn:FireServer() task.wait(4) p.Character:PivotTo(CFrame.new(r.Position+Vector3.new(0,1,4))) task.wait(1) use(r.ProximityPrompt) print("W second siege",os.clock()-t0)
