-- Room walls and lights. Studio tool only: run require(game.ServerStorage.LightSetup:Clone())() after changing numbers.
return function()
	local G=game:GetService("Lighting")
	local K,O=8,Vector3.new(0,20,0)
	G.ClockTime=0 G.Brightness=0 G.ExposureCompensation=0.5
	G.Ambient=Color3.fromRGB(104,116,142) G.OutdoorAmbient=Color3.fromRGB(104,116,142)
	G.EnvironmentDiffuseScale=0.3 G.EnvironmentSpecularScale=0.5
	local old=workspace:FindFirstChild("BenchLights") if old then old:Destroy() end
	local lf=Instance.new("Model") lf.Name="BenchLights" lf.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
	local function light(name,cls,pos,to,props)
		local p=Instance.new("Part") p.Name=name p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Transparency=1 p.CastShadow=false p.Size=Vector3.one*.2
		p.CFrame=CFrame.lookAt(O+pos*K,O+to*K+Vector3.new(0,0,.001)) local l=Instance.new(cls) for k,v in props do l[k]=v end l.Parent=p p.Parent=lf end
	local F=Enum.NormalId.Front
	light("Lamp","SpotLight",Vector3.new(1.98,4.0,-.7),Vector3.new(.55,0,.2),{Face=F,Angle=120,Range=60,Brightness=2.3,Color=Color3.fromRGB(255,218,176),Shadows=true})
	light("Fill","SpotLight",Vector3.new(-4.2,5,4.8),Vector3.new(0,.4,-1),{Face=F,Angle=110,Range=60,Brightness=2.4,Color=Color3.fromRGB(150,185,255),Shadows=true})
	light("Front","SpotLight",Vector3.new(2.5,5.5,5.5),Vector3.new(.5,1.5,-3),{Face=F,Angle=110,Range=60,Brightness=1.3,Color=Color3.fromRGB(190,205,255),Shadows=false})
	light("ScreenGlow","PointLight",Vector3.new(0,2.6,-3.12),Vector3.zero,{Range=30,Brightness=1.5,Color=Color3.fromRGB(110,180,240),Shadows=false})
	light("WallWash","SpotLight",Vector3.new(0,6.5,0),Vector3.new(0,3,-3.5),{Face=F,Angle=140,Range=60,Brightness=4,Color=Color3.fromRGB(150,180,235),Shadows=false})
	lf.Parent=workspace
	-- film look: softer colours, gentle glow
	local cc=G:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect",G)
	cc.Saturation=-0.2 cc.Contrast=0.06 cc.Brightness=0.01
	G.Bloom.Intensity=0.35 G.Bloom.Size=18 G.Bloom.Threshold=2.4
	-- bare metal reads as metal, not white plastic, when it is tinted down
	for n,k in {Monitor=.62,Lamp=.85,Usb=.8,Standoffs=.8,Solder=.95,UsbCable=.95,Tools=.9,Extras=.88} do
		local s=workspace.Bench[n]:FindFirstChildWhichIsA("SurfaceAppearance") if s then s.Color=Color3.new(k,k,k*1.03) end
	end
	for n,c in {Mat=Color3.new(.5,.74,.86),PcbTop=Color3.new(.66,.84,1),PcbTop2=Color3.new(.66,.84,1)} do workspace.Bench[n]:FindFirstChildWhichIsA("SurfaceAppearance").Color=c end
	workspace.Bench.MonitorScreen.Color=Color3.fromRGB(20,28,40)
	local room=workspace:FindFirstChild("Room") if room then room:Destroy() end
	room=Instance.new("Model") room.Name="Room" room.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
	local function wall(n,c,s,col) local p=Instance.new("Part") p.Name=n p.Anchored=true p.CanCollide=false p.CanQuery=false p.CastShadow=false p.Material=Enum.Material.SmoothPlastic p.Color=col p.Size=s*K p.CFrame=CFrame.new(O+c*K) p.Parent=room end
	local blue=Color3.fromRGB(44,52,68)
	wall("Back",Vector3.new(0,3,-3.75),Vector3.new(60,24,.2),blue)
	wall("Left",Vector3.new(-14,3,4),Vector3.new(.2,24,18),blue) wall("Right",Vector3.new(14,3,4),Vector3.new(.2,24,18),blue)
	wall("Floor",Vector3.new(0,-6,4),Vector3.new(60,.2,18),Color3.fromRGB(40,34,32)) wall("Ceiling",Vector3.new(0,14,4),Vector3.new(60,.2,18),blue)
	room.Parent=workspace
end
