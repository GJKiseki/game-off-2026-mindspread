@tool
class_name InvestigationDeckEntryData
extends Resource

@export var card_data: InvestigationCardData
@export_range(0, 999, 1) var quantity: int = 0
