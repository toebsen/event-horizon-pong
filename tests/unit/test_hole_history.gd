extends TestCase

const DT := 0.1


func test_newest_and_interpolation() -> void:
	var h := HoleHistory.new(DT, 1.0)
	h.push(0.0, 0.0, 40.0)
	h.push(1.0, 0.0, 40.0)
	h.push(2.0, 0.0, 50.0)
	assert_eq(h.newest(), Vector3(2.0, 0.0, 50.0))
	assert_almost(h.sample(0.0).x, 2.0)
	assert_almost(h.sample(DT).x, 1.0)
	assert_almost(h.sample(DT * 0.5).x, 1.5)
	assert_almost(h.sample(DT * 0.5).z, 45.0, 0.001, "mass interpolates too")


func test_sample_clamps_to_oldest() -> void:
	var h := HoleHistory.new(DT, 1.0)
	h.push(5.0, 0.0, 40.0)
	h.push(6.0, 0.0, 40.0)
	assert_almost(h.sample(99.0).x, 5.0)
	assert_almost(h.sample(-1.0).x, 6.0)


func test_ring_buffer_wraps() -> void:
	var h := HoleHistory.new(DT, 0.3)  # capacity = ceil(3) + 2 = 5
	for i in 12:
		h.push(float(i), 0.0, 40.0)
	assert_eq(h.count, h.capacity)
	assert_almost(h.sample(0.0).x, 11.0)
	assert_almost(h.sample(DT * float(h.capacity - 1)).x, float(12 - h.capacity))
