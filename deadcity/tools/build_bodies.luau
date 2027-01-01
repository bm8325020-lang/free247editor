-- ReplicatedStorage.Bodies: meshes and pictures of the characters as text (see tools/characters/embed.py), plus the joint
-- positions every rig is fitted to. Clients turn them into parts; nothing is uploaded anywhere.
local B = game:GetService("HttpService"):JSONDecode([==[@BODIES@]==])
local RS = game:GetService("ReplicatedStorage")
local old = RS:FindFirstChild("Bodies")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Bodies", RS
for name, m in B.meshes do
	local v = Instance.new("StringValue")
	v.Name, v.Value = "Mesh_" .. name, m.data
	for joint, p in m.joints do v:SetAttribute(joint, Vector3.new(p[1], p[2], p[3])) end
	v.Parent = folder
end
for name, l in B.looks do
	local v = Instance.new("StringValue")
	v.Name, v.Value = "Look_" .. name, l.data
	v:SetAttribute("Mesh", l.mesh)
	v.Parent = folder
end
print("bodies", #folder:GetChildren())
-- photographed surfaces of the city (tools/characters/pictures.py)
local PICS = game:GetService("HttpService"):JSONDecode([==[@PICTURES@]==])
local oldPics = RS:FindFirstChild("Pictures")
if oldPics then oldPics:Destroy() end
local pics = Instance.new("Folder")
pics.Name, pics.Parent = "Pictures", RS
for name, p in PICS do
	local f = Instance.new("Folder")
	f.Name = name
	f:SetAttribute("Width", p.w) f:SetAttribute("Height", p.h)
	local pal = Instance.new("StringValue")
	pal.Name, pal.Value, pal.Parent = "Palette", p.pal, f
	for i, strip in p.strips do
		local v = Instance.new("StringValue")
		v.Name, v.Value, v.Parent = "Strip" .. i, strip, f
	end
	f.Parent = pics
end
