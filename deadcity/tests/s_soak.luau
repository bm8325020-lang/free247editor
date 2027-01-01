-- 8 minutes of visiting every landmark; watches population, leaks and zombies out of bounds
local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid hum.MaxHealth=1e6 hum.Health=1e6
local marks=game:GetService("CollectionService"):GetTagged("Landmark") local t0=os.clock() local i,maxz,bad=0,0,0
while os.clock()-t0<465 do i+=1 local m=marks[(i-1)%#marks+1] pl.Character:PivotTo(CFrame.new(m.Position+Vector3.new(0,1,0))) for _=1,15 do task.wait(1) maxz=math.max(maxz,#workspace.Zombies:GetChildren()) for _,z in workspace.Zombies:GetChildren() do local p=z:GetPivot().Position if p.Y<-5 or math.abs(p.X)>470 or math.abs(p.Z)>470 then bad+=1 end end end
 if i%4==0 then print(string.format("%.0fs %s z=%d max=%d bad=%d dyn=%d inst=%d heap=%.1fMB",os.clock()-t0,m.Name,#workspace.Zombies:GetChildren(),maxz,bad,#workspace.Dynamic:GetChildren(),#workspace:GetDescendants(),gcinfo()/1024)) end end print("SOAK END")
