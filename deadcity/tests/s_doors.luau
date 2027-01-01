task.wait(2) local CS=game:GetService("CollectionService") local bad=0
for _,d in CS:GetTagged("Door") do local p=d.Panel local cf=(d.Panel.CFrame) local hinge=cf if d:GetAttribute("StartOpen") then local o=nil end
 local base=hinge or p.CFrame*CFrame.new(-p.Size.X/2,0,0) 
 if hinge then for _,s in {-1,1} do for _,h in workspace:GetPartBoundsInBox(cf*CFrame.new(0,0,s*2.2),Vector3.new(3,4,2.4)) do if h.CanCollide and not h:IsDescendantOf(d) and h.Name~="Floor" then bad+=1 print("BLOCK",d.Parent.Name,string.format("%.0f,%.0f,%.0f",p.Position.X,p.Position.Y,p.Position.Z),"side",s,h:GetFullName():sub(15),h.Size) break end end end end end
print("doors",#CS:GetTagged("Door"),"blocked sides",bad)
