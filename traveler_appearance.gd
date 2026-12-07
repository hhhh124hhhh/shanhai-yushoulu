extends RefCounted

const SKIN := [Color("#d99a74"),Color("#eabb93"),Color("#a46c56"),Color("#f2c9ad"),Color("#bf805c"),Color("#754936")]
const HAIR := [Color("#172e42"),Color("#49322f"),Color("#4a5867"),Color("#79523a"),Color("#a8a4a2")]
const COAT := [Color("#397887"),Color("#955842"),Color("#486c55")]
const IRIS := [Color("#172e42"),Color("#425b49"),Color("#3b5168"),Color("#6d4b30")]
const FACE_SHAPES := [Vector3.ONE,Vector3(.89,1.10,1),Vector3(1.10,.95,1),Vector3(1.14,1.02,.94)]
const HAIR_SHAPES := [Vector3.ONE,Vector3(.94,1.30,1),Vector3(1,.76,1),Vector3(1.02,1.01,1.02)]

static func face_scale(index: int) -> Vector3:
	return Vector3(.172,.216,.158)*FACE_SHAPES[index]

static func hair_scale(index: int) -> Vector3:
	return Vector3(.184,.156,.169)*HAIR_SHAPES[index]
