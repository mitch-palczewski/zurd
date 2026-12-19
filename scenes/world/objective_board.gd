class_name ObjectiveBoard
extends Node

## The forecast board (Objectives Design Doc, plan claude/plans/2026-12-17-objective-cards-plan.md):
## three objective cards, one easy, one medium and one hard ([ObjectiveCard], dealt by an
## [ObjectiveDeck]). A sculpture becomes a cloud the moment it meets any card, never by size: the
## [MassManager] asks this board ([method wants_cloud]) whenever it would have checked the cloud size.
## The cloud pays the points of every card it met, and every card is reset: each tier gets a new card,
## never like its old one (plan claude/plans/2026-12-19-reset-cards-on-met-plan.md). A loose combined object counts as a sculpture too: one that meets a card is wrapped in a new
## sculpture, which becomes a cloud at once.
##
## The easy card asks for the [MassManager]'s cloud threshold (the round's cloud size); the others
## grow with it. Always on, in every world; tests that aren't about the cards hold it to the easy card
## ([member easy_only]), which asks for exactly the old threshold, so their sculptures behave as they
## did. The cockpit shows the cards ([ShipInterior]) and finds this board by [constant GROUP].

## The group the board is in, for the cockpit and the round keeper to find.
const GROUP := &"objective_board"
## Meta on a sculpture: the cards it met (an Array of [ObjectiveCard]), set just before it becomes a
## cloud.
const CARDS_META := &"objective_cards"
## Meta on a cloud: the points its cards paid.
const POINTS_META := &"objective_points"

## Fired when the cards change: one is dealt, replaced or regrown.
signal cards_changed

@export var enabled: bool = true
@export var mass_manager: MassManager
## Its shapes are the ones ring cards pick from.
@export var shaper: SculptureShaper
@export var catalog: ObjectCatalog = preload("res://data/object_catalog.tres")
## Seconds between updates of the cards' percentages. Each update also turns any sculpture found
## meeting a card into a cloud, in case no join or bite told the board.
@export var percent_interval: float = 0.25

## The three cards, by [enum ObjectiveCard.Tier]; null for a tier without one.
var cards: Array[ObjectiveCard] = [null, null, null]
## Points the cards paid so far.
var points: int = 0
## True to deal only easy cards: for tests that aren't about the cards, so random medium and hard
## cards never turn their sculptures into clouds.
var easy_only: bool = false
var deck: ObjectiveDeck

var _easy_count: int = -1
var _pictures: ObjectPictures
var _percents := PackedInt32Array([0, 0, 0])
var _percent_left: float = 0.0
var _recheck: bool = false
## Loose objects that combined, to check in the next physics frame. Untyped: they may be freed.
var _loose_to_check: Array = []


func _ready() -> void:
	add_to_group(GROUP)
	if not enabled:
		return
	var shapes: Array[SculptureShape] = shaper.shapes if shaper else ([] as Array[SculptureShape])
	deck = ObjectiveDeck.new(catalog, shapes)
	if mass_manager:
		mass_manager.cloud_rule = self
	_easy_count = get_easy_count()
	for tier in cards.size():
		cards[tier] = _deal(tier)
	cards_changed.emit()
	EventBus.cloud_formed.connect(_on_cloud_formed)
	EventBus.objects_combined.connect(_on_objects_combined)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	_sync_easy_count()
	if _recheck:
		_recheck = false
		_check_all()
	var loose := _loose_to_check
	_loose_to_check = []
	for body: Variant in loose:
		_check_loose(body)
	_percent_left -= delta
	if _percent_left <= 0.0:
		_percent_left = percent_interval
		_update_percents()


## Items the easy card asks for: the [MassManager]'s cloud threshold.
func get_easy_count() -> int:
	return mass_manager.cloud_threshold_count if mass_manager else 5


## The card of [param tier], or null.
func get_card(tier: ObjectiveCard.Tier) -> ObjectiveCard:
	return cards[tier]


## The hard card when it's a ring card, else null: the [SculptureShaper] shows rings while there is one.
func get_ring_card() -> ObjectiveCard:
	var card := cards[ObjectiveCard.Tier.HARD]
	return card if card and card.kind == ObjectiveCard.Kind.RINGS else null


## The flat pictures of models the cockpit's cards show, made on first use. A child of the board, so
## it's outside the cockpit.
func get_pictures() -> ObjectPictures:
	if _pictures == null:
		_pictures = ObjectPictures.new()
		_pictures.name = "ObjectPictures"
		add_child(_pictures)
	return _pictures


## How close the closest sculpture is to meeting [param tier]'s card, in whole percent (updated every
## [member percent_interval]).
func get_percent(tier: ObjectiveCard.Tier) -> int:
	return _percents[tier]


## Puts [param new_cards] (one per tier, null for none) on the board, and turns any sculpture that
## already meets one into a cloud. For tests.
func set_cards(new_cards: Array) -> void:
	for tier in cards.size():
		cards[tier] = new_cards[tier] if tier < new_cards.size() else null
	_recheck = true
	_update_percents()
	cards_changed.emit()


## Holds the board to the easy card ([member easy_only]), or deals the other two again.
func set_easy_only(on: bool) -> void:
	easy_only = on
	for tier in [ObjectiveCard.Tier.MEDIUM, ObjectiveCard.Tier.HARD]:
		cards[tier] = _deal(tier)
	_recheck = true
	cards_changed.emit()


## The cards [param contents] meet now. Nothing unless they make a sculpture.
func get_met_cards(contents: SculptureContents) -> Array[ObjectiveCard]:
	var met: Array[ObjectiveCard] = []
	if not contents.is_sculpture():
		return met
	for card in cards:
		if card and card.is_met_by(contents):
			met.append(card)
	return met


## The [MassManager]'s cloud rule: true when [param mass] meets a card, noting the cards on it
## ([constant CARDS_META]), so its cloud can pay them.
func wants_cloud(mass: SculptureMass) -> bool:
	_sync_easy_count()
	var met := get_met_cards(SculptureContents.of_mass(mass))
	if met.is_empty():
		return false
	mass.set_meta(CARDS_META, met)
	return true


## A new card of [param tier], unlike [param old] (the card it replaces).
func _deal(tier: int, old: ObjectiveCard = null) -> ObjectiveCard:
	if deck == null or (easy_only and tier != ObjectiveCard.Tier.EASY):
		return null
	return deck.deal_unlike(tier as ObjectiveCard.Tier, _easy_count, old)


## Regrows every card when the easy count changed (the round's next cloud size).
func _sync_easy_count() -> void:
	var easy := get_easy_count()
	if easy == _easy_count:
		return
	_easy_count = easy
	for card in cards:
		ObjectiveDeck.rescale(card, easy)
	_recheck = true
	cards_changed.emit()


func _on_cloud_formed(mass: SculptureMass) -> void:
	if not is_instance_valid(mass) or not mass.has_meta(CARDS_META):
		return
	var met: Array = mass.get_meta(CARDS_META)
	var earned := 0
	var still_up := false
	for card: ObjectiveCard in met:
		earned += card.points
		still_up = still_up or cards.has(card)
	# Every card is reset, unless another cloud already swept this one's cards away (two in a frame).
	if still_up:
		for tier in cards.size():
			cards[tier] = _deal(tier, cards[tier])
	points += earned
	mass.set_meta(POINTS_META, earned)
	EventBus.objective_met.emit(mass, met)
	_recheck = true
	cards_changed.emit()


func _on_objects_combined(keep: Node3D, _parts: int) -> void:
	if keep is RigidBody3D and not keep is SculptureMass:
		_loose_to_check.append(keep)


## Turns every sculpture and loose combined object that meets a card into a cloud.
func _check_all() -> void:
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		if _is_live(node) and not (node as SculptureMass).cloud_held:
			(node as SculptureMass).refresh()
	for obj in ObjectTracker.active_objects.duplicate():
		_check_loose(obj)


## Wraps [param body], a loose combined object meeting a card, in a sculpture that becomes a cloud.
func _check_loose(body: Variant) -> void:
	if not _is_loose_combined(body) or mass_manager == null:
		return
	if get_met_cards(SculptureContents.of_body(body)).is_empty():
		return
	mass_manager.wrap_in_sculpture(body)


## Works out each card's percentage, the best over every sculpture and loose combined object, and turns
## any sculpture found meeting a card into a cloud.
func _update_percents() -> void:
	var best := PackedInt32Array([0, 0, 0])
	var meeting: Array[SculptureMass] = []
	var loose_meeting: Array[RigidBody3D] = []
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		if not _is_live(node):
			continue
		var contents := SculptureContents.of_mass(node)
		if _note_best(contents, best) and not (node as SculptureMass).cloud_held:
			meeting.append(node)
	for obj in ObjectTracker.active_objects:
		if _is_loose_combined(obj) and _note_best(SculptureContents.of_body(obj), best):
			loose_meeting.append(obj)
	_percents = best
	for mass in meeting:
		if _is_live(mass):
			mass.refresh()
	for body in loose_meeting:
		_check_loose(body)


## Raises [param best] by [param contents]'s percentages. True when they meet a card.
func _note_best(contents: SculptureContents, best: PackedInt32Array) -> bool:
	if not contents.is_sculpture():
		return false
	var meets := false
	for tier in cards.size():
		var card := cards[tier]
		if card == null:
			continue
		var percent := card.get_percent(contents)
		best[tier] = maxi(best[tier], percent)
		meets = meets or percent >= 100
	return meets


func _is_live(mass: Variant) -> bool:
	return (is_instance_valid(mass) and mass is SculptureMass and mass.is_inside_tree()
			and not mass.is_queued_for_deletion() and not mass.is_cloud and not mass.pieces.is_empty())


func _is_loose_combined(body: Variant) -> bool:
	return (is_instance_valid(body) and body is RigidBody3D and not body is SculptureMass
			and body.is_inside_tree() and not body.is_queued_for_deletion()
			and body.has_meta(ObjectParts.META) and ObjectParts.of(body).count() >= 2)
