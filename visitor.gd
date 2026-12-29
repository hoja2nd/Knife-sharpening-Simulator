extends Node3D

const BONES = ["Hips","Spine","Head","LeftArm","RightArm","LeftUpLeg","RightUpLeg"]
const LINKS = [0,0,1,1,1,0,0]
const RADII = [0.17,0.18,0.115,0.09,0.09,0.105,0.105]
var app
var rig: Skeleton3D
var idle_time := 0.0
var handover_time := 0.0
var balance := 0.0
var fall_time := 0.0
var blend := 0.0
var rest := {}
var pose := {}
var bones := []
var joints := []
var sensor: Area3D
var returning := false
var moving := true

func setup(owner_app):
	app = owner_app
	sensor = Area3D.new()
	app.customer.add_child(sensor)
	sensor.collision_layer = 0
	sensor.collision_mask = 2
	app.collider(sensor,Vector3(0,0.88,0),Vector3(0.58,1.74,0.48))
	sensor.body_entered.connect(on_contact)

func spawn():
	clear_puppet()
	app.customer.position = app.GATE
	app.customer.rotation.y = 0
	app.build_customer(app.game.state.visit)
	app.client_item.visible = app.game.job_index()<0
	rig = app.visitor_model.get_node("Armature/Skeleton3D")
	app.animation.speed_scale = 1.0
	app.arrival = 0
	app.departing = false
	moving = true
	blend = 0
	fall_time = 0
	balance = 0
	handover_time = 0
	rest.clear()

func on_contact(body: Node3D):
	if not body is RigidBody3D or body.freeze or fall_time>0:
		return
	var speed = body.linear_velocity.length()
	if speed>0.4:
		react(body.linear_velocity.normalized()*minf(speed*body.mass,9.0))

func react(impulse: Vector3):
	if fall_time>0:
		return
	balance = clampf(impulse.x*0.1+impulse.z*0.07,-0.42,0.42)
	if impulse.length()>2.1:
		fall_time = 0.01
		blend = 0
		app.animation.pause()
		build_puppet(impulse)

func build_puppet(impulse: Vector3):
	pose.clear()
	for i in BONES.size():
		var bone = rig.find_bone(BONES[i])
		var transform = rig.global_transform*rig.get_bone_global_pose(bone)
		pose[bone] = rig.get_bone_global_pose(bone)
		var body = RigidBody3D.new()
		add_child(body)
		body.global_transform = transform.orthonormalized()
		body.mass = 7 if i<2 else 3
		body.collision_layer = 8
		body.collision_mask = 1
		body.angular_damp = 2.0
		var shape = CollisionShape3D.new()
		var sphere = SphereShape3D.new()
		sphere.radius = RADII[i]
		shape.shape = sphere
		body.add_child(shape)
		body.linear_velocity = impulse*0.4
		body.angular_velocity = Vector3(impulse.z,0,-impulse.x)*0.45
		bones.append(body)
		if i>0:
			var joint = PinJoint3D.new()
			add_child(joint)
			joint.global_position = body.global_position
			joint.node_a = joint.get_path_to(bones[LINKS[i]])
			joint.node_b = joint.get_path_to(body)
			joints.append(joint)

func clear_puppet():
	for joint in joints:
		joint.queue_free()
	for bone in bones:
		bone.queue_free()
	joints.clear()
	bones.clear()

func fall(dt: float):
	fall_time += dt
	blend = minf(1.0,fall_time*5.0) if fall_time<1.25 else maxf(0,1-(fall_time-1.25)/1.05)
	for i in BONES.size():
		var bone = rig.find_bone(BONES[i])
		var base = pose[bone]
		var simulated = rig.global_transform.affine_inverse()*bones[i].global_transform
		simulated.basis = simulated.basis.orthonormalized()
		rig.set_bone_global_pose(bone,base.interpolate_with(simulated,blend))
	if fall_time>2.3:
		clear_puppet()
		fall_time = 0
		blend = 0
		if moving:
			app.animation.play("walk")
		else:
			stand()

func stand():
	app.animation.play("walk")
	app.animation.seek(0.06,true)
	app.animation.pause()
	moving = false
	rest.clear()
	for name in ["Hips","Spine","Head","RightArm","RightForeArm"]:
		var id = rig.find_bone(name)
		rest[name] = rig.get_bone_pose(id)

func idle(dt: float):
	idle_time += dt
	var t = idle_time
	var hips = rest.Hips
	hips.origin.x += sin(t*1.18)*1.75
	hips.origin.y += sin(t*2.1)*0.51
	rig.set_bone_pose(rig.find_bone("Hips"),hips)
	var sway = sin(t*1.18)*0.023+balance
	var head = 0.2*sin(t*0.84)+0.09*sin(t*0.36)
	var look = app.camera.global_position-app.customer.global_position
	if look.length()<3.5:
		head = clampf(atan2(look.x,look.z),-0.52,0.52)
	rig.set_bone_pose_rotation(rig.find_bone("Spine"),rest.Spine.basis.get_rotation_quaternion()*Quaternion(Vector3.FORWARD,sway))
	rig.set_bone_pose_rotation(rig.find_bone("Head"),rest.Head.basis.get_rotation_quaternion()*Quaternion(Vector3.UP,head))
	if handover_time>0:
		handover_time = maxf(0,handover_time-dt)
		var reach = sin(handover_time*PI/0.75)
		rig.set_bone_pose_rotation(rig.find_bone("RightArm"),rest.RightArm.basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-reach*0.6))
		rig.set_bone_pose_rotation(rig.find_bone("RightForeArm"),rest.RightForeArm.basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-reach*0.46))
		if handover_time<0.38:
			app.client_item.visible = returning

func handover(giving_back: bool):
	handover_time = 0.75
	returning = giving_back

func tick(dt: float):
	if fall_time>0:
		fall(dt)
		return
	balance = move_toward(balance,0,dt*0.65)
	var destination = app.GATE if app.departing else app.LOCATIONS[3]*Vector3(1,0,1)
	var current = app.customer.position
	if current.distance_to(destination)>0.02:
		if handover_time>0 and not moving:
			idle(dt)
			return
		if not moving:
			moving = true
			app.animation.play("walk")
		var direction = (destination-current).normalized()
		app.customer.rotation.y = lerp_angle(app.customer.rotation.y,atan2(direction.x,direction.z),minf(1,dt*6))
		var query = PhysicsRayQueryParameters3D.create(current+Vector3.UP*0.25,current+direction*0.6+Vector3.UP*0.25,2)
		var obstacle = get_world_3d().direct_space_state.intersect_ray(query)
		if obstacle and obstacle.collider is RigidBody3D:
			var body = obstacle.collider
			if not body.freeze:
				body.apply_central_force(Vector3(1,0,0.24)*body.mass*4.5)
				balance = 0.13
		app.customer.position = current.move_toward(destination,dt*1.65)
		app.arrival = 0
	elif app.departing:
		spawn()
	else:
		if moving:
			stand()
		app.arrival += dt
		idle(dt)
