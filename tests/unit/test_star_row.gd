extends TestCase
## The drawn star row: which goals are lit, the size it asks for, and the shape of a star.


func test_goals_are_lit_by_their_bit() -> void:
	var row := StarRow.new()
	row.configure(3, 0b101)
	assert_eq(row.lit_count(), 2)
	row.configure(3, 0b010)
	assert_eq(row.lit_count(), 1)
	row.configure(3, 0)
	assert_eq(row.lit_count(), 0)
	row.free()


func test_a_row_can_start_at_a_later_goal() -> void:
	var row := StarRow.new()
	row.configure(1, 0b100, 2)
	assert_eq(row.lit_count(), 1, "goal 2 is set")
	row.configure(1, 0b100, 1)
	assert_eq(row.lit_count(), 0, "goal 1 is not")
	row.free()


func test_the_row_asks_for_room_for_every_star() -> void:
	var row := StarRow.new()
	row.star_size = 20.0
	row.configure(3, 0)
	assert_almost(row.custom_minimum_size.y, 20.0)
	assert_gt(row.custom_minimum_size.x, 3.0 * 20.0, "three stars and the gaps between them")
	assert_lt(row.custom_minimum_size.x, 3.0 * 20.0 * 1.3)
	row.free()


func test_a_star_has_five_outer_points_around_its_centre() -> void:
	var points := StarRow.star_points(Vector2(10.0, 20.0), 8.0)
	assert_eq(points.size(), 10)
	for i in 10:
		var r := points[i].distance_to(Vector2(10.0, 20.0))
		assert_almost(r, 8.0 if i % 2 == 0 else 8.0 * StarRow.INNER_RATIO, 1e-4)
	assert_almost(points[0].x, 10.0, 1e-4, "one point straight up")
	assert_lt(points[0].y, 20.0)
