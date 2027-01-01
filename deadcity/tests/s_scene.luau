local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid task.wait(.5) hum.HealthChanged:Connect(function(h) if h<60 then hum.Health=60 end end)
local function put(id,at) local m=game.ReplicatedStorage.ItemModels end
repeat task.wait(.3) until (pl.Character:GetPivot().Position-Vector3.new(6,4,95)).Magnitude<8
task.wait(3.2) local n=0
for _,m in workspace.Zombies:GetChildren() do if n<5 and m:GetAttribute("State")~="Dead" then n+=1 m:PivotTo(CFrame.new(-10+n*5,4.5,95-14-n*3)*CFrame.Angles(0,math.pi,0)) end end print("placed",n)
