#!/usr/bin/env bash
# Builds the apt repository and signs it with the secret key in the GnuPG keyring.
set -o errexit
set -o nounset
set -o pipefail

package_dir="${1:-}"
site_dir="${2:-}"
apt_url="${APT_URL:-https://packages.benedikt.sh/apt}"
origin="packages.benedikt.sh"
suite="stable"
component="main"

if [[ -z "${package_dir}" || -z "${site_dir}" ]]
then
  echo "Usage: ${0} <package directory> <site directory>" >&2
  exit 1
fi

aptly_dir="$(mktemp --directory)"
aptly_config="${aptly_dir}/aptly.conf"
printf '{"rootDir": "%s"}\n' "${aptly_dir}" > "${aptly_config}"

aptly repo create \
  --config="${aptly_config}" \
  --distribution="${suite}" \
  --component="${component}" \
  tools

aptly repo add \
  --config="${aptly_config}" \
  tools \
  "${package_dir}"

# Users have to confirm changes of origin and label, so both must stay the same.
aptly publish repo \
  --config="${aptly_config}" \
  --batch \
  --gpg-provider=gpg2 \
  --architectures=amd64,arm64 \
  --acquire-by-hash \
  --skip-bz2 \
  --skip-contents \
  --origin="${origin}" \
  --label="${origin}" \
  tools \
  apt

mkdir --parents "${site_dir}"
cp \
  --recursive \
  --dereference \
  "${aptly_dir}/public/." \
  "${site_dir}"

public_key="$(gpg --armor --export-options export-minimal --export)"

# The key is part of a multi-line field: lines are indented, the empty line is a dot.
cat > "${site_dir}/apt/benedikt.sources" <<SOURCES
Types: deb
URIs: ${apt_url}
Suites: ${suite}
Components: ${component}
Signed-By:
$(sed --expression='s/^$/./' --expression='s/^/ /' <<< "${public_key}")
SOURCES
