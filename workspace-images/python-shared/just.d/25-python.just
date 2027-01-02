# Sync every package in the current uv workspace
[group('python'), no-cd]
uv-sync:
    uv sync --all-packages

# Scaffold a backend service, or complete its folder: `scaffold-service saves_api "Owns the save files"`
[group('python'), no-cd, positional-arguments]
scaffold-service service description="": && testing-pane
    #!/usr/bin/env bash
    set -euo pipefail
    service="${1%/}" description="$2"
    cd "$(git rev-parse --show-toplevel)"
    # A name goes into services/backend/. A path from the repository root, such as services/saves_api, is used as given.
    [[ "$service" == */* ]] || service="services/backend/$service"
    if ! [[ "$service" =~ ^([a-z0-9_-]+/)+[a-z][a-z0-9_-]*$ ]]; then
        echo "Use a lower-case name such as saves_api, or a path from the repository root." >&2
        exit 1
    fi
    name="$(basename "$service")"

    # Writes standard input to a file, unless the file exists.
    write_new() {
        if [[ -e "$1" ]]; then echo "kept    $1"; return; fi
        mkdir -p "$(dirname "$1")"
        cat > "$1"
        echo "created $1"
    }
    printf '# %s\n\n%s\n\nRun it from this folder with `uv run uvicorn app.main:app --reload`.\n' \
        "$name" "${description:-What this service owns, and who calls it.}" | write_new "$service/README.md"
    for package in api core models services; do
        write_new "$service/app/$package/__init__.py" < /dev/null
    done
    write_new "$service/app/main.py" <<PYTHON
    from fastapi import FastAPI

    app = FastAPI(title="$name")


    @app.get("/healthz", include_in_schema=False)
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}
    PYTHON
    write_new "$service/tests/test_main.py" <<'PYTHON'
    from fastapi.testclient import TestClient

    from app.main import app


    def test_healthz() -> None:
        response = TestClient(app).get("/healthz")
        assert (response.status_code, response.json()) == (200, {"status": "ok"})
    PYTHON

    # uv adds the service to the workspace of the root pyproject.toml.
    [[ -f pyproject.toml ]] || uv init --quiet --bare
    [[ -f "$service/pyproject.toml" ]] || uv init --quiet --bare --name "$name" "$service"
    uv add --quiet --project "$service" fastapi uvicorn
    uv add --quiet --project "$service" --dev pytest httpx2
    for shared in "$(dirname "$service")"/*_shared; do
        [[ ! -f "$shared/pyproject.toml" ]] || uv add --quiet --project "$service" "./$shared"
    done
    # pytest needs the service folder on its path to import `app`, and Ruff needs it to sort those imports.
    # The description is set here because `uv init --description` does not escape quotation marks.
    uv run --quiet --no-project --with tomlkit python - "$service" "$description" <<'PYTHON'
    import sys
    from pathlib import Path

    import tomlkit

    service, description = sys.argv[1:]
    path = Path(service, "pyproject.toml")
    project = tomlkit.parse(path.read_text())
    if description:
        project["project"]["description"] = description
    pytest_options = project.setdefault("tool", {}).setdefault("pytest", {}).setdefault("ini_options", {})
    pytest_options.setdefault("testpaths", ["tests"])
    pytest_options.setdefault("pythonpath", ["."])
    path.write_text(tomlkit.dumps(project))

    if Path("ruff.toml").exists() or Path(".ruff.toml").exists():
        print(f"Add {service} to `src` in the Ruff configuration file.")
    else:
        path = Path("pyproject.toml")
        project = tomlkit.parse(path.read_text())
        sources = project.setdefault("tool", {}).setdefault("ruff", {}).setdefault("src", [".", "src"])
        if service not in sources:
            sources.append(service)
        path.write_text(tomlkit.dumps(project))
    PYTHON

    uv run --quiet --directory "$service" pytest -q
    vnoc show "$service" > /dev/null
    echo "$service is ready, and V-NOC can attach notes to it."

# Show the tests of every package of the uv workspace in the editor's Testing pane
[group('python'), no-cd]
testing-pane:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "$(git rev-parse --show-toplevel)"
    # Every service imports itself as `app`, so the editor has to run each package's tests from the package's own folder.
    uv run --quiet --no-project python - <<'PYTHON'
    import json
    import sys
    import tomllib
    from pathlib import Path

    workspace = tomllib.loads(Path("pyproject.toml").read_text()).get("tool", {}).get("uv", {}).get("workspace", {})
    excluded = {path for pattern in workspace.get("exclude", []) for path in Path().glob(pattern)}
    packages = {path for pattern in workspace.get("members", []) for path in Path().glob(pattern)} - excluded
    projects = [
        {"path": path.as_posix(), "envManager": "ms-python.python:venv", "packageManager": "ms-python.python:pip"}
        for path in sorted(packages)
        if (path / "pyproject.toml").exists()
    ]
    if not projects:
        sys.exit("The root pyproject.toml has no uv workspace, so the Testing pane needs no list of packages.")

    settings_path = Path(".vscode/settings.json")
    try:
        settings = json.loads(settings_path.read_text()) if settings_path.exists() else {}
    except json.JSONDecodeError:
        # Rewriting a file with comments would delete the comments.
        sys.exit(f"{settings_path} has comments. Set this in it by hand:\n\"python-envs.pythonProjects\": {json.dumps(projects, indent=2)}")
    if settings.get("python-envs.pythonProjects") != projects:
        settings["python-envs.pythonProjects"] = projects
        settings_path.parent.mkdir(exist_ok=True)
        settings_path.write_text(json.dumps(settings, indent=2) + "\n")
    print(f"The Testing pane lists {len(projects)} packages. Commit {settings_path}.")
    PYTHON

# Start MongoDB for tests on localhost:27017. Docker starts it again with the workspace
[group('python')]
mongodb:
    @docker start mongodb > /dev/null 2>&1 || docker run --detach --name mongodb --restart unless-stopped --publish 127.0.0.1:27017:27017 mongo:8 > /dev/null
    @echo "MongoDB is running on mongodb://localhost:27017"
