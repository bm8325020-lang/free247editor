local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer
local R=RS.Remotes local CS=game:GetService("CollectionService")
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
R.Notify.OnClientEvent:Connect(function(t,k) print("  notify",t,k) end)
local PPS=game:GetService("ProximityPromptService") PPS.PromptShown:Connect(function(q) print("  shown",q.ActionText,q.ObjectText) end)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.6) end
local n=0
for _,lab in {"Geladeira","Porta-malas","Cômoda","Armário de armas","Prateleira"} do
 for _,c in CS:GetTagged("Container") do if c:GetAttribute("Label")==lab then
  local at=c:GetAttribute("PromptAt") local base=c:GetPivot().Position local dir=Vector3.new(at.X-base.X,0,at.Z-base.Z) dir=dir.Magnitude>0.1 and dir.Unit or Vector3.zAxis
  go(Vector3.new(at.X,math.max(at.Y,3.5),at.Z)+dir*2.2) local q=c:FindFirstChildWhichIsA("ProximityPrompt",true)
  print(lab,"dist",(q.Parent.WorldPosition-p.Character:GetPivot().Position).Magnitude) q:InputHoldBegin() task.wait(1.8) q:InputHoldEnd() task.wait(.4) print("  enabled",q.Enabled) break end end end
print("END")
