@tool
class_name PlayerDeckEntryData
extends Resource

@export var card_data: PlayerCardData
@export_range(0, 999, 1) var quantity: int = 0
