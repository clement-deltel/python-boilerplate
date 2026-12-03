# https://github.com/casey/just
# Useful commands
# just --dry-run         # Show commands without executing them
# just --evaluate        # Evaluate and print all variables
# just --list            # List all available recipes in alphabetical order
# just --list --unsorted # List all available recipes in order of appearance

# Choose a recipe to run in interactive mode
[private]
default:
    @just --choose

[private]
list:
    just --list --unsorted

# ---------------------------------------------------------------------------- #
#               ------- VARIABLES ------
# ---------------------------------------------------------------------------- #
# User defined

customer := "customer-name"
name := "app-name"
name_snake := "app_name"
python_version := "3.14.10"
uv_app_version := "0.13.10"
uv_type := "trixie-slim"

# Generated

image_tag := `cz version --project`
uv_version := `uv self version --short`

# ---------------------------------------------------------------------------- #
#               ------- Initialization ------
# ---------------------------------------------------------------------------- #

# Install application pre-requisites
[group("initialization")]
pre-requisites:
    curl -fLSs https://astral.sh/uv/install.sh | sh
    curl -fLSs https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh | bash
    brew tap charmbracelet/tap dmno-dev/tap
    brew install freeze gitleaks git-cliff hadolint ls-lint markdownlint-cli2 onefetch tokei varlock

# Initialize environment as a user
[group("initialization")]
[linux]
init:
    uv sync --frozen --no-default-groups
    source .venv/bin/activate

# Initialize environment as a developer
[group("initialization")]
[linux]
init-dev:
    uv sync --frozen
    uv run pre-commit install --install-hooks
    source .venv/bin/activate

# Initialize environment as a tester
[group("initialization")]
[linux]
init-test:
    uv sync --frozen --group test --no-default-groups
    source .venv/bin/activate

# Initialize environment as a new application
[group("initialization")]
[linux]
init-from-scratch:
    uv init --build-backend uv --managed-python --name {{ name }} --python {{ python_version }} --vcs git
    uv sync
    source .venv/bin/activate

# Initialize environment as a user
[group("initialization")]
[windows]
init:
    uv venv --python {{ python_version }}
    uv pip install --editable .
    .venv/Scripts/activate

# Initialize environment as a developer
[group("initialization")]
[windows]
init-dev:
    uv venv --python {{ python_version }}
    uv pip install --group dev --group lint --editable .
    .venv/Scripts/activate

# Initialize environment when there is a proxy enabled
[group("initialization")]
[windows]
init-proxy:
    uv venv --python {{ python_version }}  --allow-insecure-host https://github.com
    uv pip install --trusted-host pypi.org --trusted-host files.pythonhosted.org --editable .
    .venv/Scripts/activate

# ---------------------------------------------------------------------------- #
#               ------- Run ------
# ---------------------------------------------------------------------------- #

# Run application
[group("run")]
run:
    {{ name }}

# Run application using module
[group("run")]
run-module:
    python -m {{ name_snake }}.main

# Run application program directly
[group("run")]
run-program:
    python src/{{ name_snake }}/main.py

# Run application using uv
[group("run")]
run-uv:
    uv run {{ name }}

# ---------------------------------------------------------------------------- #
#               ------- Debug ------
# ---------------------------------------------------------------------------- #

# Run application in debug mode with pdb
[group("debug")]
debug:
    python -m pdb -m {{ name_snake }}.main

# Run application program in debug mode with pdb
[group("debug")]
debug-program:
    python -m pdb src/{{ name_snake }}/main.py

# Run application program in debug mode with pdb from venv
[group("debug")]
debug-program-venv:
    PYTHON_SHORT_VERSION=`uv run -qq python --version | sed 's/Python //' | cut -d. -f1-2` && python -m pdb .venv/lib/python${PYTHON_SHORT_VERSION}/site-packages/{{ name_snake }}/main.py

# ---------------------------------------------------------------------------- #
#               ------- Test ------
# ---------------------------------------------------------------------------- #
# https://docs.pytest.org/en/stable/reference/reference.html
# https://pytest-xdist.readthedocs.io/en/stable/index.html
# Python 3.12+ coverage option: $COVERAGE_CORE="sysmon"

# Run tests with pytest
[group("test")]
test:
    pytest --config-file=pyproject.toml --verbose

# Run tests with pytest in parallel
[group("test")]
test-parallel:
    pytest --config-file=pyproject.toml --dist worksteal -n auto --verbose

# Run coverage
[group("test")]
coverage:
    coverage run --rcfile=pyproject.toml -m pytest --config-file=pyproject.toml --numprocesses=auto --verbose
    coverage report --show-missing

# ---------------------------------------------------------------------------- #
#               ------- Pyenv ------
# ---------------------------------------------------------------------------- #

# Install Python version using pyenv
[group("pyenv")]
pyenv-install target="3.14.10":
    pyenv install --skip-existing {{ target }}
    mkdir -p ~/.pyenv/versions/{{ target }}/envs

# Create symlinks to have venv auto-activation with pyenv
[group("pyenv")]
activate target="3.14.10":
    ln -s `pwd`/.venv ~/.pyenv/versions/{{ target }}/envs/{{ target }}_{{ customer }}_{{ name }}
    ln -s ~/.pyenv/versions/{{ target }}/envs/{{ target }}_{{ customer }}_{{ name }} ~/.pyenv/versions/{{ target }}_{{ customer }}_{{ name }}
    pyenv local {{ target }}_{{ customer }}_{{ name }}

# Remove symlinks
[group("pyenv")]
remove-symlinks:
    rm -f ~/.pyenv/versions/{{ python_version }}/envs/{{ python_version }}_{{ customer }}_{{ name }}
    rm -f ~/.pyenv/versions/{{ python_version }}_{{ customer }}_{{ name }}

# Update symlinks to point to the new Python version
[group("pyenv")]
update-symlinks target="3.14.10":
    rm -f ~/.pyenv/versions/{{ python_version }}/envs/{{ python_version }}_{{ customer }}_{{ name }}
    rm -f ~/.pyenv/versions/{{ python_version }}_{{ customer }}_{{ name }}
    ln -s `pwd`/.venv ~/.pyenv/versions/{{ target }}/envs/{{ target }}_{{ customer }}_{{ name }}
    ln -s ~/.pyenv/versions/{{ target }}/envs/{{ target }}_{{ customer }}_{{ name }} ~/.pyenv/versions/{{ target }}_{{ customer }}_{{ name }}
    pyenv local {{ target }}_{{ customer }}_{{ name }}

# Initialize environment as a developer and create symlinks to have venv auto-activation with pyenv
[group("pyenv")]
init-activate: init-dev activate

# ---------------------------------------------------------------------------- #
#               ------- Python ------
# ---------------------------------------------------------------------------- #
# just update-patch 3.14.10
# just update-minor 3.15.0

# Update Python version in .pre-commit-config.yaml and pyproject.toml
[group("python"), arg("target", pattern='^([23])\.(\d{1,2})\.(\d{1,2})$')]
update-files source="3.14.10" target="3.14.10":
    #!/usr/bin/env bash
    # Version update for Python full version
    sed -i "s/{{ source }}/{{ target }}/g" docker/Dockerfile docker/alpine.Dockerfile docker/wheel.Dockerfile Justfile pyproject.toml
    # Version update for Python minor
    SOURCE=`echo {{ source }} | cut -d. -f1-2`
    TARGET=`echo {{ target }} | cut -d. -f1-2`
    sed -i "s/${SOURCE}/${TARGET}/g" .pre-commit-config.yaml pyproject.toml
    # Version update for Python upper bound
    SOURCE_UPPER_BOUND=`echo ${SOURCE} | awk -F. '{print $1 "." $2+1 ".0"}'`
    TARGET_UPPER_BOUND=`echo ${TARGET} | awk -F. '{print $1 "." $2+1 ".0"}'`
    sed -i "s/${SOURCE_UPPER_BOUND}/${TARGET_UPPER_BOUND}/g" Justfile pyproject.toml
    # Version update for Python compact form (without dots)
    SOURCE_COMPACT=`echo ${SOURCE} | tr -d .`
    TARGET_COMPACT=`echo ${TARGET} | tr -d .`
    sed -i "s/${SOURCE_COMPACT}/${TARGET_COMPACT}/g" pyproject.toml
    git add .pre-commit-config.yaml Justfile pyproject.toml

# Update Python version, recreate venv, and sync dependencies
[group("python"), arg("target", pattern='^([23])\.(\d{1,2})\.(\d{1,2})$')]
update-venv source="3.14.10" target="3.14.10":
    sed -i "s/{{ source }}/{{ target }}/g" docker/Dockerfile docker/alpine.Dockerfile docker/wheel.Dockerfile Justfile pyproject.toml
    @rm -f .python-version || true
    @rm -rf .venv
    uv python install {{ target }}
    uv sync
    git add docker/Dockerfile docker/alpine.Dockerfile docker/wheel.Dockerfile Justfile pyproject.toml uv.lock

# Update Python version PATCH digit everywhere, recreate venv, sync dependencies, and create symlinks for pyenv venv auto-activation
[group("python"), arg("target", pattern='^([23])\.(\d{1,2})\.(\d{1,2})$')]
update-patch source="3.14.10" target="3.14.10": (update-venv source target) (pyenv-install target) (update-symlinks target)

# update Python version MINOR digit everywhere, recreate venv, sync dependencies, and create symlinks for pyenv venv auto-activation
[group("python"), arg("target", pattern='^([23])\.(\d{1,2})\.(\d{1,2})$')]
update-minor source="3.14.10" target="3.15.0": (update-files source target) (update-venv source target) (pyenv-install target) (update-symlinks target)

# ---------------------------------------------------------------------------- #
#               ------- Uv ------
# ---------------------------------------------------------------------------- #
# https://docs.astral.sh/uv

# Build application
[group("uv")]
build:
    uv sync

# Check for uv updates
[group("uv")]
check:
    uv self update --dry-run

# Check for application outdated dependencies
[group("uv")]
uv-outdated:
    uv pip list --outdated

# Update requirement files
[group("uv")]
uv-requirements:
    uv export --format requirements-txt --no-default-groups --no-emit-project --output-file requirements/requirements.txt --quiet --group cve

# Update uv version in files and self-update uv
[group("uv")]
uv-update:
    uv self update
    sed -i "s/{{ uv_app_version }}/{{ uv_version }}/g" docker/Dockerfile docker/alpine.Dockerfile docker/wheel.Dockerfile .pre-commit-config.yaml Justfile pyproject.toml
    git add docker/Dockerfile docker/alpine.Dockerfile docker/wheel.Dockerfile .pre-commit-config.yaml Justfile pyproject.toml

# ---------------------------------------------------------------------------- #
#               ------- Dependencies ------
# ---------------------------------------------------------------------------- #

# Update all dependency groups
[group("dependencies")]
update-groups:
    # dev
    uv sync --upgrade-package commitizen
    uv sync --upgrade-package howdoi
    uv sync --upgrade-package prek
    uv sync --upgrade-package pyscn
    uv sync --upgrade-package snakeviz
    # doc
    uv sync --upgrade-package csv2md
    uv sync --upgrade-package interrogate
    uv sync --upgrade-package markitdown[docx,pdf]
    uv sync --upgrade-package markitdown-ocr
    uv sync --upgrade-package onnxruntime
    uv sync --upgrade-package pymupdf
    uv sync --upgrade-package python-docx
    uv sync --upgrade-package rapidocr
    # lint
    uv sync --upgrade-package checkov
    uv sync --upgrade-package gitlint
    uv sync --upgrade-package isort
    uv sync --upgrade-package pyright
    uv sync --upgrade-package pyupgrade
    uv sync --upgrade-package refurb
    uv sync --upgrade-package ruff
    uv sync --upgrade-package ty
    uv sync --upgrade-package yamllint
    # observability
    uv sync --upgrade-package opentelemetry-distro
    # test
    uv sync --upgrade-package coverage
    uv sync --upgrade-package pytest
    uv sync --upgrade-package pytest-mock
    uv sync --upgrade-package pytest-sugar
    uv sync --upgrade-package pytest-xdist
    # typing
    # uv sync --upgrade-package pandas-stubs
    uv sync --upgrade-package types-requests
    git add uv.lock

# Update all dependency groups as well as pre-commit hooks
[group("dependencies")]
update: update-groups uv-update hook-update

# ---------------------------------------------------------------------------- #
#               ------- Clean ------
# ---------------------------------------------------------------------------- #

# Clean Python cache files and directories
[group("clean")]
clean:
    @find . -type f -name '*.py[cod]' | xargs rm -rf
    @find . -type f -name '.coverage' | xargs rm -rf
    @find . -type d -name '__pycache__' | xargs rm -rf
    @find . -type d -name '.eggs' | xargs rm -rf
    @find . -type d -name '.egg-info' | xargs rm -rf
    @find . -type d -name '.mypy_cache' | xargs rm -rf
    @find . -type d -name '.pytest_cache' | xargs rm -rf
    @find . -type d -name '.ruff_cache' | xargs rm -rf
    @find . -type d -name 'build' | xargs rm -rf
    @find . -type d -name 'control' | xargs rm -rf
    @find . -type d -name 'dist' | xargs rm -rf

# Remove also the virtual environment
[group("clean")]
pristine: clean
    rm -rf .venv

# Compress Git database and remove unreferenced objects
[group("clean")]
git-prune:
    git gc --prune=now --aggressive

# ---------------------------------------------------------------------------- #
#               ------- Docker Ignore ------
# ---------------------------------------------------------------------------- #

# Test .dockerignore using an alpine image
[group("docker")]
test-dockerignore:
    #!/usr/bin/env bash
    echo -e "FROM alpine\nCOPY . /context\nRUN find /context -type f" | docker build --progress=plain --no-cache -f - .

# ---------------------------------------------------------------------------- #
#               ------- Docker ------
# ---------------------------------------------------------------------------- #
# just build-image
# just build-image builder -builder
# just build-image dhi -dhi

# Get Docker image tag
[group("docker")]
get-tag:
    @echo "export IMAGE_TAG={{ image_tag }}"

# Build Docker image. Targets: builder, distroless, dhi. Tag suffixes: -builder, -distroless, -dhi
[group("docker"), arg("target", pattern='^(production|builder|distroless|dhi)$'), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
build-image target="production" tag_suffix="" $DOCKER_CONTENT_TRUST="1": clean
    docker pull ghcr.io/astral-sh/uv:{{ uv_app_version }}-{{ uv_type }}
    docker pull docker.io/library/debian:{{ uv_type }}
    docker build --build-arg PYTHON_VERSION={{ python_version }} --build-arg UV_VERSION={{ uv_app_version }} --file docker/Dockerfile --tag {{ name }}:{{ image_tag }}{{ tag_suffix }} --target {{ target }} .

# Pull Docker image
[group("docker")]
pull-image:
    docker pull {{ name }}:{{ image_tag }}

# Push Docker image
[group("docker")]
push-image:
    docker push {{ name }}:{{ image_tag }}

# Remove Docker image
[group("docker"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
remove-image tag_suffix="":
    docker image rm {{ name }}:{{ image_tag }}{{ tag_suffix }}

# Test Docker container healthcheck
[group("docker")]
run-healthcheck:
    docker exec {{ name }} python healthcheck.py

# ---------------------------------------------------------------------------- #
#               ------- Docker Create ------
# ---------------------------------------------------------------------------- #

# Create Docker production container
[group("docker")]
create-container:
    docker create --env-file .env --name {{ name }} {{ name }}:{{ image_tag }}

# ---------------------------------------------------------------------------- #
#               ------- Docker Run ------
# ---------------------------------------------------------------------------- #
# just run-container
# just run-container --detach
# just run-container --tag-suffix -dhi

# Run Docker container. Tag suffixes: -builder, -distroless, -dhi
[group("docker-run"), arg("tag_suffix", long="tag-suffix", pattern='^(-builder|-distroless|-dhi)?$')]
run-container detach="" tag_suffix="":
    docker run {{ detach }} --env-file .env --name {{ name }} --rm  --volume /mnt/naos_share/{{ customer }}/{{ name }}:/mnt/naos_share/{{ customer }}/{{ name }} {{ name }}:{{ image_tag }}{{ tag_suffix }}

# ---------------------------------------------------------------------------- #
#               ------- Docker Run Debug ------
# ---------------------------------------------------------------------------- #

# Run Docker production container in debug mode with pdb
[group("docker-run")]
run-container-pdb:
    docker run --entrypoint python --env-file .env --interactive --name {{ name }}-debug --rm  --tty --volume /mnt/naos_share/{{ customer }}/{{ name }}:/mnt/naos_share/{{ customer }}/{{ name }} {{ name }}:{{ image_tag }} -m pdb -m {{ name_snake }}.main

# Run Docker production container in debug mode with debugpy
[group("docker-run")]
run-container-debugpy:
    docker run --env DEBUGPY=true --env-file .env --name {{ name }}-debug --publish 5678:5678 --rm --volume `pwd`/src:/app/src --volume /mnt/naos_share/{{ customer }}/{{ name }}:/mnt/naos_share/{{ customer }}/{{ name }} {{ name }}:{{ image_tag }}

# ---------------------------------------------------------------------------- #
#               ------- Docker Compose ------
# ---------------------------------------------------------------------------- #

# Build Docker Compose services
[group("docker-compose")]
compose-build $IMAGE_TAG=`cz version --project`:
    docker compose -f docker/compose.yaml build

# Bring up Docker Compose services
[group("docker-compose")]
compose-up $IMAGE_TAG=`cz version --project`:
    docker compose -f docker/compose.yaml up -d

# Bring down Docker Compose services
[group("docker-compose")]
compose-down $IMAGE_TAG=`cz version --project`:
    docker compose -f docker/compose.yaml down -v

# ---------------------------------------------------------------------------- #
#               ------- Kubernetes ------
# ---------------------------------------------------------------------------- #

# Run application pod in debug mode with pdb
[group("kubernetes")]
pod-pdb:
    kubectl run {{ name }}-debug --image {{ name }}:{{ image_tag }} --attach --restart Never --rm --stdin --tty --command -- python -m pdb -m {{ name_snake }}.main
    kubectl attach -it {{ name }}-debug --namespace default

# Run application pod in debug mode with debugpy
[group("kubernetes")]
pod-debugpy:
    kubectl run {{ name }}-debug --image {{ name }}:{{ image_tag }} --env "DEBUGPY=true" --port=5678 --restart=Never --rm
    kubectl port-forward pod/{{ name }}-debug 5678:5678 --namespace default

# Create Kubernetes Job object from CronJob
[group("kubernetes")]
job-create:
    kubectl create job --from cronjob/{{ name }} {{ name }}-debug --namespace default

# Delete Kubernetes Job object
[group("kubernetes")]
job-delete:
    kubectl delete job {{ name }}-debug --force --namespace default

# ---------------------------------------------------------------------------- #
#               ------- Helm ------
# ---------------------------------------------------------------------------- #

# Run Helm unittest
[group("helm")]
helm-test:
    helm unittest -o helm_chart/tests/helm_unittest_results.xml -t JUnit -v helm_chart/values.yaml helm_chart/

# ---------------------------------------------------------------------------- #
#               ------- Telemetry ------
# ---------------------------------------------------------------------------- #
# https://opentelemetry.io/

# Initialize telemetry dependencies
[group("telemetry")]
init-telemetry:
    uv run opentelemetry-bootstrap -a requirements | uv pip install --requirement -

# Run application program with OpenTelemetry instrumentation
[group("telemetry")]
run-telemetry: init-telemetry
    opentelemetry-instrument \
    --service_name {{ name }} \
    --logs_exporter console \
    --traces_exporter console \
    --metrics_exporter console \
    python src/{{ name_snake }}/main.py

# ---------------------------------------------------------------------------- #
#               ------- Pre-commit Hooks ------
# ---------------------------------------------------------------------------- #
# https://github.com/j178/prek

# Install pre-commit hooks
[group("hooks")]
hook-install:
    prek install --prepare-hooks

# Run pre-commit hooks against all files
[group("hooks")]
hook-run:
    prek run --all-files

# Check pre-commit hooks update availability
[group("hooks")]
hook-check:
    prek update --check

# Update pre-commit hooks and stage config
[group("hooks")]
hook-update:
    prek update
    git add .pre-commit-config.yaml

# ---------------------------------------------------------------------------- #
#               ------- Lint ------
# ---------------------------------------------------------------------------- #

# Lint code with ruff and fix issues
[group("lint")]
lint:
    ruff check --fix

# Lint repository directories with ls-lint
[group("lint")]
lint-dir:
    ls-lint

# Lint environment file with varlock
[group("lint")]
lint-env:
    varlock load

# ---------------------------------------------------------------------------- #
#               ------- Pyscn ------
# ---------------------------------------------------------------------------- #
# https://github.com/ludo-technologies/pyscn

# Run pyscn analysis
[group("pyscn")]
pyscn-run:
    pyscn analyze src/

# ---------------------------------------------------------------------------- #
#               ------- Dive ------
# ---------------------------------------------------------------------------- #
# https://github.com/wagoodman/dive

# Dive into Docker image
[group("dive"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
dive tag_suffix="":
    dive {{ name }}:{{ image_tag }}{{ tag_suffix }}

# Dive into Docker image in CI mode
[group("dive"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
dive-ci tag_suffix="":
    CI=true dive {{ name }}:{{ image_tag }}{{ tag_suffix }}

# ---------------------------------------------------------------------------- #
#               ------- Syft ------
# ---------------------------------------------------------------------------- #
# https://github.com/anchore/syft
# just syft
# just syft -builder
# just syft -dhi

# Run syft to generate a Software Bill of Materials. Tag suffixes: -builder, -distroless, -dhi
[group("syft"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
syft tag_suffix="":
    mkdir -p sboms
    syft {{ name }}:{{ image_tag }}{{ tag_suffix }} --output cyclonedx-json=sboms/{{ name }}.cdx.json --output spdx-json=sboms/{{ name }}.spdx.json
    jq . sboms/{{ name }}.cdx.json > tmp.json && mv -f tmp.json sboms/{{ name }}.cdx.json
    jq . sboms/{{ name }}.spdx.json > tmp.json && mv -f tmp.json sboms/{{ name }}.spdx.json

# ---------------------------------------------------------------------------- #
#               ------- Grype ------
# ---------------------------------------------------------------------------- #
# https://github.com/anchore/grype
# just grype
# just grype -builder
# just grype -dhi

# Run grype vulnerability scan on image. Tag suffixes: -builder, -distroless, -dhi
[group("grype"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
grype tag_suffix="":
    grype {{ name }}:{{ image_tag }}{{ tag_suffix }} --scope all-layers

# Run grype vulnerability scan on repository
[group("grype")]
grype-repo:
    grype .

# Run grype vulnerability scan on existing SBOM
[group("grype"), arg("sbom", pattern='^(cdx|spdx)$')]
grype-sbom sbom="cdx":
    grype sboms/{{ name }}.{{ sbom }}.json

# Update grype vulnerability database
[group("grype")]
grype-update:
    grype db update

# ---------------------------------------------------------------------------- #
#               ------- Trivy ------
# ---------------------------------------------------------------------------- #
# https://github.com/aquasecurity/trivy
# just trivy
# just trivy -builder
# just trivy -dhi

# Run trivy vulnerability scan on image. Tag suffixes: -builder, -distroless, -dhi
[group("trivy"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
trivy ignore_unfixed="" tag_suffix="":
    trivy image {{ ignore_unfixed }} --image-config-scanners misconfig,secret --misconfig-scanners dockerfile,helm,kubernetes --scanners misconfig,secret,vuln {{ name }}:{{ image_tag }}{{ tag_suffix }}

# Run trivy vulnerability scan on repository
[group("trivy")]
trivy-repo:
    trivy repository --misconfig-scanners dockerfile,helm,kubernetes --scanners misconfig,secret,vuln .

# Clean trivy cache
[group("trivy")]
trivy-clean:
    trivy clean --all

# ---------------------------------------------------------------------------- #
#               ------- Dockle ------
# ---------------------------------------------------------------------------- #
# https://github.com/goodwithtech/dockle
# just dockle
# just dockle -builder
# just dockle -dhi

# Run dockle security scan on image. Tag suffixes: -builder, -distroless, -dhi
[group("dockle"), arg("tag_suffix", pattern='^(-builder|-distroless|-dhi)?$')]
dockle tag_suffix="":
    dockle {{ name }}:{{ image_tag }}{{ tag_suffix }}

# ---------------------------------------------------------------------------- #
#               ------- Checkov ------
# ---------------------------------------------------------------------------- #
# https://github.com/bridgecrewio/checkov

# Run checkov security scan
[group("checkov")]
checkov:
    checkov --config-file checkov.yaml

# ---------------------------------------------------------------------------- #
#               ------- Renovate ------
# ---------------------------------------------------------------------------- #
# https://github.com/renovatebot/renovate

# Run renovate dependency security scan
[group("renovate")]
renovate $LOG_FORMAT="json" $LOG_LEVEL="DEBUG" $RENOVATE_TOKEN="dummy": uv-requirements
    RENOVATE_CONFIG_FILE=~/.config/renovate/config.json renovate --dry-run=full --platform=local 2>&1 | jq -Rrn '[inputs | fromjson? | .msg? | strings] as $msgs | ($msgs | map(capture("^Setting allowed version (?<fix>.+) to fix vulnerability (?<id>\\S+) in (?<pkg>\\S+) ")?) | map({key: (.pkg + " " + .id), value: .fix}) | from_entries) as $fixes | $msgs | map(capture("^Vulnerability (?<id>\\S+) affects (?<pkg>\\S+) (?<ver>\\S+)$")?) | unique | sort_by(.pkg, .id)[] | [.pkg, .ver, .id, ($fixes[.pkg + " " + .id] // "no fix available")] | @tsv'

# ---------------------------------------------------------------------------- #
#               ------- Pull Request ------
# ---------------------------------------------------------------------------- #

# Run different scans prior opening a new pull request
[group("pr")]
pr-scan: build-image (trivy "--ignore-unfixed") renovate remove-image

[group("pr")]
pr-scan-dhi: (build-image "dhi" "-dhi") (trivy "--ignore-unfixed" "-dhi") renovate (remove-image "-dhi")
