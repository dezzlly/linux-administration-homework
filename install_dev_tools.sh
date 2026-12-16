#!/usr/bin/env bash
# Install DevOps tools on Ubuntu / Debian. Run as your normal user with sudo access.
set -Eeuo pipefail
trap 'printf "ERROR: command failed at line %s. Fix the error and rerun the script.\n" "$LINENO" >&2' ERR

log() { printf '\n[INFO] %s\n' "$*"; }
die() { printf '[ERROR] %s\n' "$*" >&2; exit 1; }

[[ -r /etc/os-release ]] || die 'Cannot identify this Linux distribution.'
# shellcheck source=/dev/null
source /etc/os-release
case "${ID:-}" in
    ubuntu|debian) ;;
    *) die 'Only Ubuntu and Debian are supported.' ;;
esac
[[ -n "${VERSION_CODENAME:-}" ]] || die 'Distribution codename is missing.'

SUDO=()
if (( EUID != 0 )); then
    command -v sudo >/dev/null || die 'Install sudo or run this script as root.'
    sudo -v
    SUDO=(sudo)
fi

APT_UPDATED=0
apt_update() {
    if (( APT_UPDATED == 0 )); then
        "${SUDO[@]}" apt-get update
        APT_UPDATED=1
    fi
}
apt_install() {
    apt_update
    log "Installing packages: $*"
    "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@"
}
package_installed() {
    [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)" == 'install ok installed' ]]
}

DOCKER_REPO_READY=0
setup_docker_repo() {
    (( DOCKER_REPO_READY == 0 )) || return 0
    local dependencies=() package
    for package in ca-certificates curl; do
        package_installed "$package" || dependencies+=("$package")
    done
    if (( ${#dependencies[@]} )); then
        apt_install "${dependencies[@]}"
    fi
    "${SUDO[@]}" install -m 0755 -d /etc/apt/keyrings
    "${SUDO[@]}" curl --fail --silent --show-error --location --retry 3 \
        "https://download.docker.com/linux/${ID}/gpg" -o /etc/apt/keyrings/docker.asc
    "${SUDO[@]}" chmod a+r /etc/apt/keyrings/docker.asc
    printf 'Types: deb\nURIs: https://download.docker.com/linux/%s\nSuites: %s\nComponents: stable\nArchitectures: %s\nSigned-By: /etc/apt/keyrings/docker.asc\n' \
        "$ID" "$VERSION_CODENAME" "$(dpkg --print-architecture)" \
        | "${SUDO[@]}" tee /etc/apt/sources.list.d/docker.sources >/dev/null
    APT_UPDATED=0
    DOCKER_REPO_READY=1
}

if command -v docker >/dev/null && command -v dockerd >/dev/null; then
    log 'Docker is already installed; skipping installation.'
else
    # Do not silently remove an existing distro container runtime.
    for package in docker.io podman-docker containerd runc; do
        if package_installed "$package"; then
            die "Conflicting package ${package} is installed. Resolve the Docker package conflict first."
        fi
    done
    setup_docker_repo
    apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin
fi

compose_version() {
    if docker compose version >/dev/null 2>&1; then
        docker compose version
    elif command -v docker-compose >/dev/null && docker-compose --version >/dev/null 2>&1; then
        docker-compose --version
    else
        return 1
    fi
}
if compose_version >/dev/null 2>&1; then
    log 'Docker Compose is already installed; skipping installation.'
else
    if package_installed docker.io; then
        # Keep the distribution's Docker installation and use its Compose package.
        apt_update
        if apt-cache show docker-compose-v2 >/dev/null 2>&1; then
            apt_install docker-compose-v2
        else
            apt_install docker-compose
        fi
    else
        setup_docker_repo
        apt_install docker-compose-plugin
    fi
fi

python_supported() {
    command -v python3 >/dev/null && python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))'
}
if python_supported; then
    log 'Python >= 3.9 is already installed; skipping installation.'
else
    apt_install python3
    python_supported || die 'The configured APT repositories must provide Python >= 3.9. Upgrade your OS.'
fi

# A virtual environment avoids modifying the distribution-managed Python (PEP 668).
VENV_DIR="${DEV_TOOLS_VENV:-$HOME/.venvs/dev-tools}"
if python3 -m django --version >/dev/null 2>&1; then
    DJANGO_PYTHON="$(command -v python3)"
    log 'Django is already available in Python; skipping installation.'
else
    if [[ ! -x "$VENV_DIR/bin/python" ]]; then
        log "Creating Python virtual environment: $VENV_DIR"
        if ! python3 -m venv "$VENV_DIR"; then
            apt_install python3-venv
            python3 -m venv "$VENV_DIR"
        fi
    fi
    DJANGO_PYTHON="$VENV_DIR/bin/python"
    "$DJANGO_PYTHON" -c 'import sys; sys.exit(sys.version_info < (3, 9))' \
        || die "The existing environment ${VENV_DIR} needs Python >= 3.9. Choose another DEV_TOOLS_VENV."
    if "$DJANGO_PYTHON" -m django --version >/dev/null 2>&1; then
        log 'Django is already installed in the virtual environment; skipping installation.'
    else
        if ! "$DJANGO_PYTHON" -m pip --version >/dev/null 2>&1; then
            "$DJANGO_PYTHON" -m ensurepip
        fi
        log 'Installing Django with pip.'
        "$DJANGO_PYTHON" -m pip install Django
    fi
fi

# Start the engine and check the server, not just the Docker CLI.
if ! "${SUDO[@]}" docker info >/dev/null 2>&1; then
    log 'Starting Docker.'
    if command -v systemctl >/dev/null && [[ -d /run/systemd/system ]]; then
        "${SUDO[@]}" systemctl enable --now docker
    elif command -v service >/dev/null; then
        "${SUDO[@]}" service docker start
    else
        die 'No service manager found. Start dockerd and rerun this script.'
    fi
fi
DOCKER_READY=0
for (( attempt=0; attempt<30; attempt++ )); do
    if "${SUDO[@]}" docker info >/dev/null 2>&1; then
        DOCKER_READY=1
        break
    fi
    sleep 1
done
(( DOCKER_READY == 1 )) || die 'Docker daemon did not become ready.'

log 'Installed versions:'
"${SUDO[@]}" docker version --format 'Docker client: {{.Client.Version}}; server: {{.Server.Version}}'
compose_version
python3 --version
if "$DJANGO_PYTHON" -m pip --version >/dev/null 2>&1; then
    "$DJANGO_PYTHON" -m pip --version
fi
"$DJANGO_PYTHON" -m django --version
if [[ "$DJANGO_PYTHON" == "$VENV_DIR/bin/python" ]]; then
    printf '\nActivate Django: source %q/bin/activate\n' "$VENV_DIR"
fi
log 'Done. Use sudo docker for Docker commands that require daemon access.'
