## Python

- **See or update the list of tests:** click the refresh button in the Testing pane. The editor never searches for tests on its own, because one search of a large project fills every CPU for several seconds.
- **Step through an endpoint with sample data:** set a breakpoint in the endpoint, type `test_example_` in the Testing pane's filter, then right-click the endpoint's test and choose **Debug Test**.
- **Browse a service's sample data:** run its `test_example_database` in the Testing pane, then open the database `example_<service>` in DBCode.
- **The Testing pane shows "Missing Module" or discovery errors:** run `uv sync --all-packages`, then **Developer: Reload Window**, and refresh the pane.
- **Install every package in the project:** `just -g uv-sync`
- **Scaffold a backend service:** `just -g scaffold-service saves_api "Owns the save files"` creates `services/backend/saves_api`, or completes that folder if it exists.
