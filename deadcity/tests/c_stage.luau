repeat task.wait(.1) until workspace:GetAttribute("Stage")
local V=Vector3.new
local VIEWS={ {V(-351.8,4.6,19.6),V(-351.8,2.9,8)}, {V(-351.8,4.6,-9),V(-351.8,2.9,4)}, {V(-323,5,5),V(-323,2.4,-9)}, {V(-303,4.5,4),V(-303,2.4,-9)}, {V(-321,5,17),V(-321,2.2,7)} }
game.Players.LocalPlayer.PlayerGui.Hud.Enabled=false
game:GetService("RunService"):BindToRenderStep("stagecam",3000,function() local v=VIEWS[math.floor(os.clock()/2)%5+1] workspace.CurrentCamera.CFrame=CFrame.lookAt(v[1],v[2]) workspace.CurrentCamera.FieldOfView=62 game.Lighting.ExposureCompensation=.5 end)
