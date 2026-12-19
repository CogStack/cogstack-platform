#!/usr/bin/env bash
# Source from Bash or Zsh to export the same settings as the default Make targets.

_cogstack_load_environment() {
  local loader_path docker_dir
  if [[ -n "${ZSH_VERSION:-}" ]]; then
    eval 'loader_path=${(%):-%x}'
  else
    loader_path="${BASH_SOURCE[0]}"
  fi
  docker_dir="$(cd "$(dirname "$loader_path")" && pwd)" || return 1

  local general="${COGSTACK_GENERAL_ENV_FILE:-$docker_dir/../../../deployment/env/general.env}"
  local nifi="${COGSTACK_NIFI_ENV_FILE:-$docker_dir/../env/nifi.env}"

  # Ask Compose for just the keys declared in the files. Rendering this model
  # needs no running containers and keeps multiline values intact.
  local model resolved assignment
  model=$(jq -Rn '
    [inputs | capture("^\\s*(?:export\\s+)?(?<key>[A-Za-z_][A-Za-z0-9_]*)\\s*=").key] | unique |
    {services: {settings: {image: "scratch", environment: .}}}
  ' "$general" "$nifi") || return 1
  resolved=$(docker compose --env-file "$general" --env-file "$nifi" \
    -f - config --format json <<< "$model") || return 1

  # Compose escapes literal dollars as $$ in rendered configurations.
  while IFS= read -r -d '' assignment; do
    export "${assignment?}" || return 1
  done < <(jq -j '.services.settings.environment // {} | to_entries[] |
    select(.value != null) | .key, "=", (.value | gsub("\\$\\$"; "$")), "\u0000"' <<< "$resolved")

  export COGSTACK_GENERAL_ENV_FILE="$general" COGSTACK_NIFI_ENV_FILE="$nifi"
  export DOLLAR='$'
  echo "Configuration loaded."
}

if _cogstack_load_environment; then
  unset -f _cogstack_load_environment
else
  unset -f _cogstack_load_environment
  # Also support executing the loader instead of sourcing it.
  # shellcheck disable=SC2317
  return 1 2>/dev/null || exit 1
fi
