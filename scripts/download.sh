#!/usr/bin/env bash
# Downloads the Debian packages of the latest stable releases of every project.
set -o errexit
set -o nounset
set -o pipefail

projects=(
  benedikt-sh/wattwurm
)
releases_per_project=5
target_dir="${1:-}"

if [[ -z "${target_dir}" ]]
then
  echo "Usage: ${0} <target directory>" >&2
  exit 1
fi

mkdir --parents "${target_dir}"

for project in "${projects[@]}"
do
  # Releases without a Debian package are skipped and do not count towards the limit.
  tags="$(
    gh api "repos/${project}/releases?per_page=100" --jq "
      [
        .[]
        | select(.draft or .prerelease | not)
        | select(any(.assets[]; .name | endswith(\".deb\")))
      ][:${releases_per_project}][].tag_name
    "
  )"

  # Without this check, a project with missing packages would disappear from the repository.
  if [[ -z "${tags}" ]]
  then
    echo "No stable release with a Debian package: ${project}" >&2
    exit 1
  fi

  while read -r tag
  do
    echo "${project} ${tag}"
    gh release download "${tag}" \
      --repo "${project}" \
      --pattern '*.deb' \
      --dir "${target_dir}"
  done <<< "${tags}"
done
