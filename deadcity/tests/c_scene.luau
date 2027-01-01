local p=game.Players.LocalPlayer local R=game.ReplicatedStorage.Remotes repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.5) end
local function take(name) for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.3) return end end end
for _,n in {"Pistol","PistolAmmo","Shotgun","Shells","Pipe"} do take(n) end
R.Equip:FireServer("Shotgun") task.wait(.5) R.Reload:FireServer() go(Vector3.new(6,4,95)) print("ready")
