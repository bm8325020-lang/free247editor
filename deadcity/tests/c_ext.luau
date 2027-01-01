local p=game.Players.LocalPlayer local R=game.ReplicatedStorage.Remotes local CS=game:GetService("CollectionService") repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local ph R.Objective.OnClientEvent:Connect(function(s) if s.phase~=ph then ph=s.phase print("PHASE",ph,s.timeLeft) end end)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.6) end
for _,name in {"Battery","Antenna","Fuse"} do for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) for _=1,6 do if not m.Parent then break end go(m:GetPivot().Position+Vector3.new(0,3,2)) task.wait(.5) q:InputHoldBegin() task.wait(1) q:InputHoldEnd() task.wait(.5) end break end end end
local r=CS:GetTagged("Radio")[1] go(r.Position+Vector3.new(0,1,4)) local q=r:FindFirstChildWhichIsA("ProximityPrompt",true) for _=1,6 do if ph=="siege" then break end task.wait(.6) q:InputHoldBegin() task.wait(2.5) q:InputHoldEnd() task.wait(.5) end print("installed",ph)
repeat task.wait(.5) until ph=="extraction" local e=CS:GetTagged("Extraction")[1] go(e.Position+Vector3.new(0,3,34)) print("waiting") task.wait(11) go(e.Position+Vector3.new(6,3,10))
