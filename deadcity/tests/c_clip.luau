-- does any visible body part of a zombie poke through a closed door? (centre of head, hands, chest against the panel plane)
local CS=game:GetService("CollectionService") local stats={} local frames=0 local near=1e9
game:GetService("RunService").Heartbeat:Connect(function()
 for _,d in CS:GetTagged("Door") do local p=d:FindFirstChild("Panel") if p and p.CanCollide then
  for _,m in workspace.Zombies:GetChildren() do local r=m:FindFirstChild("HumanoidRootPart") if r and m:GetAttribute("State")~="Dead" then
   local l=p.CFrame:PointToObjectSpace(r.Position) if math.abs(l.Z)<6 and math.abs(l.X)<p.Size.X/2 and math.abs(l.Y)<5 then frames+=1 near=math.min(near,math.abs(l.Z)) local s=math.sign(l.Z)
    for _,n in {"Head","RightHand","LeftHand","UpperTorso"} do local b=m:FindFirstChild(n) if b then local q=p.CFrame:PointToObjectSpace(b.Position) if math.abs(q.X)<p.Size.X/2 and math.abs(q.Y)<p.Size.Y/2 then
     local t=stats[n] or {c=0,max=-99} stats[n]=t local depth=-s*q.Z if depth>0 then t.c+=1 end t.max=math.max(t.max,depth) end end end end end end end end end)
for i=1,6 do task.wait(5) local s="" for n,t in stats do s..=string.format("%s through=%d max=%.2f  ",n,t.c,t.max) end print("frames",frames,"closest root",string.format("%.2f",near),s) end
