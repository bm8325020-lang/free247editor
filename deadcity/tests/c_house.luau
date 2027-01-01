local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer local R=RS.Remotes
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.5) end
local function take(name) for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.3) return end end end
for _=1,6 do take("Pistol") task.wait(.3) R.Equip:FireServer("Pistol") task.wait(.4) if p:GetAttribute("Equipped")=="Pistol" then break end end print("EQ",p:GetAttribute("Equipped"),p:GetAttribute("Mag")) R.Equip:FireServer("Pistol") task.wait(.4) go(Vector3.new(0,4.3,20)) task.wait(7) go(Vector3.new(-396,4.5,-147)) task.wait(1.5)
for i=1,8 do R.Fire:FireServer(Vector3.yAxis,{{point=p.Character.Head.Position+Vector3.yAxis*6}}) print("shot, mag",p:GetAttribute("Mag")) task.wait(3) end
