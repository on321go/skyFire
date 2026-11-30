class_name SpaceCellDef extends Resource
## One cell of space's grid (tech spec M6 section 4): where it is, its look, and the
## planet it holds if it holds one. A planet in the field is a disc at the cell's middle,
## drawn and not tiles, with a ring of air round it that is the way in (section 7).

@export var at: Vector2i                  # column, row: (0, 0) is the north-west corner
@export var look: SpaceLookDef
@export var planet: StringName = &""      # the world this cell's disc leads to (data/planets/<id>.tres), or none
@export var disc_tiles: int = 0           # the disc's radius: about a fifth of the planet's own
@export var air_tiles: int = 0            # how far its air reaches beyond the disc
