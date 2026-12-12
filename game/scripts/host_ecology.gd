extends RefCounted
var game
var awareness: Array[float] = [0.0,0.0,0.0]

func build(index: int) -> void:
	var host := AnimatableBody3D.new()
	host.name = "Host%d" % index
	host.sync_to_physics = false
	host.set_meta("host",index)
	game.add_child(host)
	host.position = game.host_positions[index]
	game.hosts.append(host)
	var kind: String = game.HOST_KINDS[index]
	if kind=="buffalo": buffalo(host)
	elif kind=="tourist" or kind=="guide": human(host,kind=="guide")
	elif kind=="frog": frog(host)
	elif kind=="lizard": lizard(host)
	else: pig(host)
	var meter := Label3D.new()
	meter.text = game.HOST_NAMES[index]
	meter.position = Vector3(0,0.3 if index<3 else 0.16,0)
	meter.font_size = 34
	meter.pixel_size = 0.002
	meter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	meter.visible = false
	host.add_child(meter)
	game.meters.append(meter)

func part(host: Node3D, position: Vector3, size: Vector3, color: Color, round_part: bool, feedable: bool = true, zone: String = "skin") -> MeshInstance3D:
	var visual: MeshInstance3D
	if round_part: visual = game.ball(host,position,size,color)
	else: visual = game.box(host,position,size,color)
	var contact := CollisionShape3D.new()
	contact.shape = visual.mesh.create_convex_shape()
	host.add_child(contact)
	contact.position = position
	contact.scale = visual.scale
	contact.set_meta("feedable",feedable)
	contact.set_meta("zone",zone)
	return visual

func buffalo(host: Node3D) -> void:
	part(host,Vector3(0,1.0,0),Vector3(1.5,0.9,0.9),Color("735d49"),true)
	part(host,Vector3(0,1.25,0.65),Vector3(0.75,0.75,0.65),Color("7d6450"),true)
	for x in [-0.5,0.5]:
		for z in [-0.27,0.27]:
			var leg := part(host,Vector3(x,0.38,z),Vector3(0.21,0.76,0.22),Color("544536"),false)
			leg.set_meta("leg_phase",x*z*12)
	for x in [-0.45,0.45]:
		part(host,Vector3(x,1.68,0.65),Vector3(0.12,0.55,0.12),Color("d4c79e"),false,false,"horn")
	eyes(host,1.3,0.93,0.17)

func human(host: Node3D, guide: bool) -> void:
	var skin := Color("d5a77f")
	for x in [-0.2,0.2]:
		part(host,Vector3(x,0.12,0.08),Vector3(0.28,0.24,0.47),Color("3a4034"),false,false,"boot")
		var leg := part(host,Vector3(x,0.63,0),Vector3(0.23,0.85,0.27),Color("b0a86c") if guide else skin,false,not guide,"leech sock" if guide else "skin")
		leg.set_meta("leg_phase",x*8)
		if guide:
			part(host,Vector3(x,1.025,0),Vector3(0.26,0.09,0.29),Color("544e29"),false,false,"leech sock cuff")
		part(host,Vector3(x,1.13,0),Vector3(0.23,0.16,0.27),skin,false)
	part(host,Vector3(0,1.3,0),Vector3(0.73,0.3,0.45),Color("37564b"),false,false,"shorts")
	part(host,Vector3(0,1.72,0),Vector3(0.8,0.65,0.48),Color("729661") if guide else Color("c47f3e"),false,false,"shirt")
	part(host,Vector3(0,2.18,0),Vector3(0.58,0.65,0.58),skin,true)
	for x in [-0.52,0.52]:
		var arm := part(host,Vector3(x,1.58,0),Vector3(0.2,0.7,0.22),skin,false)
		arm.set_meta("arm",true)
	if guide:
		part(host,Vector3(0,2.48,0),Vector3(0.95,0.1,0.8),Color("b8a369"),false,false,"hat")
		var socks := Label3D.new()
		socks.text = "LEECH SOCKS • CLIMB ABOVE THE CUFF"
		socks.position = Vector3(0,1.0,0)
		socks.pixel_size = 0.0015
		socks.font_size = 30
		socks.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		host.add_child(socks)
	eyes(host,2.23,0.28,0.14)

func frog(host: Node3D) -> void:
	part(host,Vector3(0,0.1,0),Vector3(0.3,0.18,0.34),Color("708a3d"),true)
	for x in [-0.13,0.13]:
		part(host,Vector3(x,0.055,0.09),Vector3(0.18,0.09,0.19),Color("577237"),true)
		part(host,Vector3(x,0.13,-0.1),Vector3(0.08,0.09,0.08),Color("9cb15b"),true)
	eyes(host,0.16,-0.12,0.09)

func lizard(host: Node3D) -> void:
	part(host,Vector3(0,0.07,0),Vector3(0.13,0.12,0.4),Color("7e8d51"),true)
	part(host,Vector3(0,0.07,0.32),Vector3(0.055,0.06,0.38),Color("647747"),true)
	for x in [-0.1,0.1]:
		for z in [-0.12,0.12]: part(host,Vector3(x,0.035,z),Vector3(0.2,0.045,0.065),Color("637648"),false)
	eyes(host,0.11,-0.16,0.04)

func pig(host: Node3D) -> void:
	part(host,Vector3(0,0.4,0),Vector3(0.8,0.6,1.0),Color("705445"),true)
	part(host,Vector3(0,0.45,-0.5),Vector3(0.45,0.4,0.45),Color("805e4d"),true)
	for x in [-0.25,0.25]:
		for z in [-0.3,0.3]: part(host,Vector3(x,0.15,z),Vector3(0.14,0.3,0.14),Color("4c3a31"),false)
	eyes(host,0.52,-0.69,0.13)

func eyes(host: Node3D, y: float, z: float, spacing: float) -> void:
	for x in [-spacing,spacing]:
		game.ball(host,Vector3(x,y,z),Vector3.ONE*0.04,Color("f1dda5"))
		game.ball(host,Vector3(x,y,z-0.017),Vector3.ONE*0.018,Color("172321"))

func update(dt: float) -> void:
	for i in [1,2]:
		var attached: bool = game.host_attachment.has(i)
		if attached:
			var rate: float = (0.055+game.growth*0.035+(0.08 if game.moving else 0.0))*game.progress.notice_multiplier()
			awareness[i] = minf(1.0,awareness[i]+dt*rate)
		else: awareness[i] = maxf(0,awareness[i]-dt*0.16)
		if awareness[i] >= 0.55 and attached:
			game.info.text = "%s NOTICE %d%% • THEY MAY FLICK YOU OFF" % [game.HOST_NAMES[i],awareness[i]*100]
		if awareness[i] >= 1.0 and attached:
			game.throw_off(i)
			awareness[i] = 0.25
	for host in game.hosts:
		var flash: float = maxf(0,float(host.get_meta("throw_flash",0))-dt)
		host.set_meta("throw_flash",flash)
		for child in host.get_children():
			if child.has_meta("arm"): child.rotation.z = sin(flash*22.0)*0.9 if flash>0 else 0.0

func feed_allowed(index: int, side: int) -> bool:
	if not game.feedable_attachment[side]: return false
	if index == 2 and game.hosts[index].to_local(game.bodies[game.endpoints[side]].global_position).y < 1.07: return false
	var required := 0.85 if game.HOST_KINDS[index]=="buffalo" else (0.7 if index<3 else (0.6 if game.HOST_KINDS[index]=="pig" else 0.0))
	return game.growth >= required
