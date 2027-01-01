local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer
local R=RS.Remotes local CS=game:GetService("CollectionService")
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
R.Notify.OnClientEvent:Connect(function(t,k) print("  notify",t,k) end)
local ph R.Objective.OnClientEvent:Connect(function(s) if s.phase~=ph then ph=s.phase print("PHASE",ph,s.timeLeft) end end)
R.Victory.OnClientEvent:Connect(function(...) print("VICTORY",...) end)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.6) end
for _,name in {"Battery","Antenna","Fuse"} do for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) print(name,"at",m:GetPivot().Position) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.4) break end end end
local r=CS:GetTagged("Radio")[1] go(r.Position+Vector3.new(0,1,4)) local q=r:FindFirstChildWhichIsA("ProximityPrompt",true) q:InputHoldBegin() task.wait(1.4) q:InputHoldEnd()
repeat task.wait(1) until ph=="extraction" task.wait(3)
local e=CS:GetTagged("Extraction")[1] go(e.Position+Vector3.new(6,3,6)) 
for i=1,5 do task.wait(2) print("extracting",p:GetAttribute("Extracting")) end
for _,b in p.PlayerGui.Screens:GetDescendants() do if b:IsA("TextLabel") and b.Visible and b.Text~="" then print("label",b.Text) end end
print("END")
