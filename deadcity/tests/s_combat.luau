-- combat bookkeeping seen from the server
local pl repeat task.wait(.1) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid hum.HealthChanged:Connect(function(h) if h<100 then hum.Health=100 end end)
local t0=os.clock() local function T() return ("%.2f"):format(os.clock()-t0) end
local function watch(m) local z=m:WaitForChild("Humanoid") local root=m:WaitForChild("HumanoidRootPart") local last=z.Health
 z.HealthChanged:Connect(function(h) print(T(),"DMG",math.floor(last-h+.5),"hp",math.floor(h),"heavy",pl.Character:GetAttribute("SwingHeavy"),"from",m:GetAttribute("HitFrom")) last=h end)
 m:GetAttributeChangedSignal("DownId"):Connect(function() local p=root.Position print(T(),"DOWN style",m:GetAttribute("DownStyle"),"for",("%.1f"):format(m:GetAttribute("DownFor"))) end)
 m:GetAttributeChangedSignal("State"):Connect(function() if m:GetAttribute("State")=="Dead" then print(T(),"DEAD style",m:GetAttribute("DeathStyle"),"push",m:GetAttribute("DeathPush")) end end) end
local Zs=workspace:WaitForChild("Zombies") Zs.ChildAdded:Connect(watch) for _,m in Zs:GetChildren() do task.spawn(watch,m) end
pl.Character:GetAttributeChangedSignal("ShoveId"):Connect(function() print(T(),"SHOVE") end)
pl:GetAttributeChangedSignal("Equipped"):Connect(function() print(T(),"EQUIP",pl:GetAttribute("Equipped")) end)
for i=1,12 do task.wait(4) local best,who=1e9,nil for _,m in Zs:GetChildren() do local d=(m:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude if m:GetAttribute("State")~="Dead" and d<best then best,who=d,m end end
 print(T(),"kills",pl:GetAttribute("Kills"),"eq",pl:GetAttribute("Equipped"),"scene",pl:GetAttribute("Scene"),"nearest",who and who:GetAttribute("State"),math.floor(best),"me",pl.Character:GetPivot().Position) end
