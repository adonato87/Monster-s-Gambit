extends TestCase

func test_runner_works() -> void:
	assert_eq(1 + 1, 2)

func test_project_name() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Monster's Gambit")
