class_name TestMap
## Which map a suite runs on, and what differs. Pick with --map=ring or --map=canyon (default).
static func canyon() -> bool: return Terrain.canyon()
static func ground(x: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z), z)
## Meters from the hall at which the Colossus appears.
static func colossus_at() -> float: return absf(Terrain.DREAD - 12.0) if canyon() else BossManager.ROAR_AT
