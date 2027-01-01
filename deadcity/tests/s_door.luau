-- player holds up inside a closed house and shoots: zombies must come through doors, never walls
local Players=game:GetService("Players") local CS=game:GetService("CollectionService")
local pl repeat task.wait(.2) pl=Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid task.wait(.5) hum.MaxHealth=5000 hum.Health=5000
local function doors() local s="" for _,d in CS:GetTagged("Door") do if d:IsDescendantOf(workspace.Map.House1) then s..=(d:GetAttribute("Open") and "O" or "C")..tostring(d:GetAttribute("Health") or "") .." " end end return s end
local last,cross={},0
local rp=RaycastParams.new() rp.FilterType=Enum.RaycastFilterType.Include rp.FilterDescendantsInstances={workspace.Map}
game:GetService("RunService").Heartbeat:Connect(function() for _,m in workspace.Zombies:GetChildren() do local r=m:FindFirstChild("HumanoidRootPart") if r and m:GetAttribute("State")~="Dead" then local p=r.Position if last[m] and (p-last[m]).Magnitude>0.05 and (p-last[m]).Magnitude<8 then local h=workspace:Raycast(last[m],p-last[m],rp) if h and h.Instance.CanCollide and h.Instance.Name~="Panel" then cross+=1 if cross<6 then print("CROSS",m:GetAttribute("Kind"),h.Instance:GetFullName(),p) end end end last[m]=p end end end)
repeat task.wait(.5) until pl:GetAttribute("InHouse") or (pl.Character:GetPivot().Position-Vector3.new(-396,4.5,-147)).Magnitude<6
print("in house",doors())
local n=0 for _,m in workspace.Zombies:GetChildren() do if m:GetAttribute("State")=="Wander" and n<4 then n+=1 m:PivotTo(CFrame.new(-420+n*12,4.5,-112)) end end print("moved near",n)
local t0=os.clock() local seen={}
while os.clock()-t0<34 do task.wait(2) local s={} for _,m in workspace.Zombies:GetChildren() do local d=(m:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude if d<70 then table.insert(s,(m:GetAttribute("State") or "?"):sub(1,5)..math.floor(d)) end end print(string.format("%.0fs",os.clock()-t0),"hp",math.floor(hum.Health),doors(),"|",table.concat(s," ")) end
print("wall crossings",cross)
