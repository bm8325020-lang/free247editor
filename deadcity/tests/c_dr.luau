-- opens every door that has furniture on one side, standing on the free side, and checks where the leaf ends
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1) local CS=game:GetService("CollectionService") local n,bad=0,0 local list={}
for _,d in CS:GetTagged("Door") do if d:FindFirstChild("Panel") then list[#list+1]=d end end
local function over(d,cf,size) for _,h in workspace:GetPartBoundsInBox(cf,size) do if h.CanCollide and not h:IsDescendantOf(d) and not h:IsDescendantOf(p.Character) and not h:IsDescendantOf(workspace.Zombies) then return h end end end
for _,d in list do local pan=d.Panel local cf=pan.CFrame p.Character:PivotTo(cf*CFrame.new(0,0,3)) task.wait(.12)
 for _,s in {-1,1} do if over(d,cf*CFrame.new(0,0,s*2.2),Vector3.new(3,4,2.4)) then local q=d:FindFirstChildWhichIsA("ProximityPrompt",true) if not q or not q.Enabled then print("DR no prompt",d.Parent.Name,q,d:GetAttribute("StartOpen")) continue end n+=1 p.Character:PivotTo(cf*CFrame.new(0,0,-s*3.5)) task.wait(.5) if d:GetAttribute("Open") then q:InputHoldBegin() task.wait(q.HoldDuration+.2) q:InputHoldEnd() task.wait(.9) end q:InputHoldBegin() task.wait(q.HoldDuration+.2) q:InputHoldEnd() task.wait(.9)
  local o=over(d,pan.CFrame,pan.Size*Vector3.new(.6,.5,.8)) if o then bad+=1 end print("DR",d.Parent.Name,"furniture side",s,"open",d:GetAttribute("Open"),"leaf on side",math.sign(cf:PointToObjectSpace(pan.Position).Z),"inside",o and o:GetFullName():sub(11,70) or "nothing") break end end end
print("DR tested",n,"still inside something",bad)
