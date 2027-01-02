## Python

- **Step through an endpoint with sample data:** run `just -g mongodb` once per workspace if the project uses MongoDB. Type `test_example_` in the Testing pane's filter, set a breakpoint in the endpoint, then right-click its test and choose **Debug Test**.
- **Tests missing from the Testing pane:** run `just -g uv-sync`, then `just -g testing-pane`.
- **Install every package in the project:** `just -g uv-sync`
- **Scaffold a backend service:** `just -g scaffold-service saves_api "Owns the save files"` creates `services/backend/saves_api`, or completes that folder if it exists.
