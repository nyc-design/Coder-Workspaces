# Sync every package in the current uv workspace
[group('python'), no-cd]
uv-sync:
    uv sync --all-packages

# Scaffold a backend service, or complete its folder: `scaffold-service saves_api "Owns the save files"`
[group('python'), no-cd, positional-arguments]
scaffold-service service description="":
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
