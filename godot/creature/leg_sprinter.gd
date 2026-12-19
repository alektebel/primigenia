extends "res://creature/exemplars.gd"
## Ostrich two-toed stance. Keep the centre of load on the long medial toe.
func build(shin: Node3D, foot: Node3D, w: float, length: float, off: Vector3) -> void:
	var form := seed % 3
	var stride: float = [3.1, 2.8, 3.46][form]
	var spread: float = [.48, .64, .35][form]
	var n := 6 if low else 12
	var h := 4 if low else 8
	var heel := ell(Vector3(.79,.74,1.04)*w, Vector3(0,.77,.31)*w,n,h)
	piece(foot, "Hock", heel.skinify(off,.05), "skin")
	for i in 2:
		var toe: Node3D = maker._group(foot, "Propulsion" if i == 0 else "Balance")
		toe.rotation.y = -.1 if i == 0 else spread
		toe.position = Vector3(-.21 if i == 0 else .29,0,.62)*w
		var reach := stride if i == 0 else stride*.68
		var width := .54 if i == 0 else .38
		var digit := ell(Vector3(width,.43,reach*.57)*w,Vector3(0,.48,reach*.44)*w,n,h)
		piece(toe,"Digit",digit.skinify(off,.05),"skin")
		piece(toe,"Sole",ell(Vector3(width,.21,reach*.46)*w,Vector3(0,.21,reach*.5)*w,n,h), "dark")
		if i == 0:
			var wear := .78 + .04*(seed % 12)
			var nail := spiral(1.13*w, .86, .34*w, 7 if low else 13, 5 if low else 9, 3, wear)
			nail.scale(1.18,.74,1).rotate_x(-.07).translate(0,.52*w,reach*.84*w)
			piece(toe,"Cleat",nail,"bone")
	# The calf and tendon follow the shank material and its flex uniform.
	var calf := ell(Vector3(.74*w,.285*length,.65*w),Vector3(0,-.31*length,-.48*w),n,h)
	piece(shin,"Calf",calf.skinify(off,.1),"skin")
	var tendon := CreatureGeo.alloc_tube(5,n)
	var line := [Vector3(0,-.33*length,-.86*w),Vector3(0,-.49*length,-.91*w),
		Vector3(0,-.65*length,-.8*w),Vector3(0,-.85*length,-.66*w),Vector3(0,-.98*length,-.42*w)]
	tendon.fill_tube(line,[.24*w,.21*w,.15*w,.17*w,.21*w],n,Vector3.RIGHT,false)
	piece(shin,"Achilles",tendon.skinify(off,.05),"skin")
