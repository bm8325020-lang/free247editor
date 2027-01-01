-- arm the player through the real remotes, then hold the camera on the fight from the side
local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer local R=RS.Remotes
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(.5)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.6) end
for _,name in {"Shotgun","Shells"} do for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.5) q:InputHoldEnd() task.wait(.5) break end end end
R.Equip:FireServer("Shotgun") task.wait(.6) R.Reload:FireServer() task.wait(4)
p.Character:PivotTo(CFrame.lookAt(Vector3.new(-326,4,24),Vector3.new(-326,4,0))) print("ready",p:GetAttribute("Mag"))
