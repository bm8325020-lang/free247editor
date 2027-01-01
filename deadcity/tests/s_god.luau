-- keeps the tester alive, reports siege pressure
local Players=game:GetService("Players")
local pl repeat task.wait(.2) pl=Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid task.wait(.5) local lost=0
hum.HealthChanged:Connect(function(h) if h<100 then lost+=100-h hum.Health=100 end end)
while true do task.wait(10) local near,t=0,0 for _,m in workspace.Zombies:GetChildren() do t+=1 if (m:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude<30 then near+=1 end end print("S zombies",t,"near",near,"damage taken",math.floor(lost)) end
