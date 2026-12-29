-- Studio tool only: turns an imported Blender model into bench parts.
-- anchor = a part whose bench position we know, center = that position (1 = 10 cm)
return function(import, anchor, center)
	local K,O=8,Vector3.new(0,20,0)
	local bench=workspace.Bench
	import:ScaleTo(import:GetScale()*K)
	local parts={} for _,d in import:GetDescendants() do if d:IsA("MeshPart") then table.insert(parts,d) end end
	local a for _,p in parts do if p.Name==anchor then a=p end end
	local fix=CFrame.new(O+center*K)*CFrame.Angles(0,math.pi,0)*a.CFrame:Inverse()
	local names={}
	for _,p in parts do names[p.Name]=true end
	for _,c in bench:GetChildren() do if names[c.Name] or (names.Headers and c.Name=="HeadersR") then c:Destroy() end end
	for _,p in parts do
		p.CFrame=fix*p.CFrame p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false
		p.RenderFidelity=Enum.RenderFidelity.Precise p.Color=Color3.new(1,1,1) p.Material=Enum.Material.SmoothPlastic
		p.Parent=bench
	end
	import:Destroy()
	return #parts
end
