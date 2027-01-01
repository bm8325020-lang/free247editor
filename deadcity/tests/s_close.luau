local pl repeat task.wait(.1) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
pl.Character.Humanoid.HealthChanged:Connect(function(h) if h<100 then pl.Character.Humanoid.Health=100 end end)
repeat task.wait(.2) until (pl.Character:GetPivot().Position-Vector3.new(-326,4,24)).Magnitude<4 task.wait(.3)
local Z={} for _,m in workspace.Zombies:GetChildren() do if m:GetAttribute("State")~="Dead" and (m:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude>30 then table.insert(Z,m) end end
local shots=0 pl:GetAttributeChangedSignal("Mag"):Connect(function() shots+=1 print("shot",shots,"mag",pl:GetAttribute("Mag")) end)
for i=1,5 do local m=Z[i] if not m then print("no more") break end
 m:PivotTo(CFrame.new(-327.5+i*.6,4.5,24-5)*CFrame.Angles(0,math.pi,0)) m.Humanoid.HealthChanged:Connect(function(h) print("  hit",i,m:GetAttribute("Kind"),"hp",math.floor(h)) end)
 local t=os.clock() repeat task.wait(.1) until m.Humanoid.Health<=0 or os.clock()-t>6 print("target",i,m.Parent and m.Humanoid.Health<=0 and "dead" or "alive") end
