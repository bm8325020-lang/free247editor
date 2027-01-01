-- opening scene: door is beaten down by a zombie that never crosses a wall, then reinforcements arrive
local Players=game:GetService("Players") local CS=game:GetService("CollectionService")
local pl repeat task.wait(.1) pl=Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") and pl:GetAttribute("Scene")=="door"
local t0=os.clock() local function T() return ("%.1f"):format(os.clock()-t0) end
local rp=RaycastParams.new() rp.FilterType=Enum.RaycastFilterType.Include rp.FilterDescendantsInstances={workspace.Map}
local last,cross={},0
game:GetService("RunService").Heartbeat:Connect(function() for _,m in workspace.Zombies:GetChildren() do local r=m:FindFirstChild("HumanoidRootPart") if r and m:GetAttribute("State")~="Dead" then local p=r.Position if last[m] and (p-last[m]).Magnitude>.05 and (p-last[m]).Magnitude<8 then local h=workspace:Raycast(last[m],p-last[m],rp) if h and h.Instance.CanCollide then cross+=1 if cross<6 then print("CROSS",h.Instance:GetFullName(),p) end end end last[m]=p end end end)
local hum=pl.Character.Humanoid print("spawn",pl.Character:GetPivot().Position,"equip",pl:GetAttribute("Equipped"),"clock",game.Lighting.ClockTime)
local d=CS:GetTagged("OpeningDoor") print("doors",#d,d[1] and d[1]:GetAttribute("Health"))
pl:GetAttributeChangedSignal("Scene"):Connect(function() print(T(),"SCENE",pl:GetAttribute("Scene")) end)
hum.Died:Connect(function() print(T(),"PLAYER DIED, kills",pl:GetAttribute("Kills")) end)
for i=1,11 do task.wait(3) local s={} for _,m in workspace.Zombies:GetChildren() do local z=(m:GetPivot().Position-Vector3.new(-320,4,75)).Magnitude if z<160 then table.insert(s,(m:GetAttribute("State") or "?"):sub(1,5)..math.floor(z).."/"..math.floor(m.Humanoid.Health)) end end
 local b=0 for _,x in CS:GetTagged("OpeningDoor") do for _,c in x:GetChildren() do if c.Name=="Board" then b+=1 end end end
 print(T(),"hp",math.floor(hum.Health),"boards",b,"kills",pl:GetAttribute("Kills"),"eq",pl:GetAttribute("Equipped"),table.concat(s," ")) end
print("wall crossings",cross)
