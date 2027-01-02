#!/usr/bin/env bash
# Check a published app release before updating its deployment defaults in CI.
set -euo pipefail

fail() {
    echo "$*" >&2
    exit 1
}

app=${1:?Set an app name}
case "$app" in
    ocr-service|nifi) images=("$app") ;;
    jupyter-hub) images=(jupyter-hub jupyter-singleuser) ;;
    *) fail "Unknown app $app" ;;
esac

version=$(jq -er --arg app "apps/$app" '.[$app]' .release-please-manifest.json)
component=$(jq -er --arg app "apps/$app" '.packages[$app].component' release-please-config.json)
if [[ $GITHUB_REF != refs/heads/main && $GITHUB_REF != "refs/tags/$component-v$version" ]]; then
    echo "Skipping $GITHUB_REF, current release is $component-v$version"
    exit 0
fi

env_file="apps/$app/env/$app.env"
key=$(printf '%s' "$app" | tr '[:lower:]-' '[:upper:]_')_IMAGE_RELEASE_VERSION
[[ $(grep -c "^$key=" "$env_file") == 1 ]] || fail "Expected one $key in $env_file"
value=$(sed -n "s/^$key=//p" "$env_file")

# OCR allows an environment override. Preserve the wrapper around its default.
default_pattern='^\$\{'"$key"':-(.+)\}$'
current=$value
if [[ $value =~ $default_pattern ]]; then
    current=${BASH_REMATCH[1]}
fi

stable='^[0-9]+\.[0-9]+\.[0-9]+$'
[[ $current =~ $stable && $version =~ $stable ]] || fail "Expected stable versions"
newest=$(printf '%s\n' "$current" "$version" | sort -V | tail -n 1)
if [[ $newest == "$current" ]]; then
    echo "Keeping $key=$current"
    exit 0
fi

# Refuse to update a shared pin if the set of images has changed.
image_pattern='^[[:alnum:]_]+=cogstacksystems/([[:alnum:]_-]+):\$\{'"$key"'\}$'
if [[ $app == jupyter-hub ]]; then
    image_pattern='^[[:alnum:]_]+=\$\{[[:alnum:]_]+:-cogstacksystems/([[:alnum:]_-]+):\$\{'"$key"'\}\}$'
fi
actual=$(sed -En "s|$image_pattern|\\1|p" "$env_file" | sort -u)
expected=$(printf '%s\n' "${images[@]}" | sort -u)
[[ $actual == "$expected" ]] || fail "Unexpected images for $key in $env_file"

# JupyterHub's image picker derives the GPU tag from the shared version outside the env file.
if [[ $app == jupyter-hub ]]; then
    images+=(jupyter-singleuser-gpu)
fi

for name in "${images[@]}"; do
    image="cogstacksystems/$name:$version"
    for platform in linux/amd64 linux/arm64; do
        if [[ $name == jupyter-singleuser-gpu && $platform == linux/arm64 ]]; then
            continue
        fi
        echo "Pulling $image for $platform"
        docker pull --quiet --platform "$platform" "$image"
        docker image inspect --platform "$platform" "$image" >/dev/null
        # Keep only one architecture on the disposable runner. The notebook is large.
        if [[ ${RUNNER_ENVIRONMENT:-} == github-hosted ]]; then
            docker image rm "$image"
        fi
    done
done

if [[ $app == ocr-service ]]; then
    chart="deployment/charts/$app/Chart.yaml"
    grep -Fxq "appVersion: \"$current\"" "$chart" || fail "$chart appVersion differs from $current"
    sed "s/^appVersion: .*/appVersion: \"$version\"/" "$chart" > "$chart.tmp"
    mv "$chart.tmp" "$chart"
fi
sed "s/^$key=.*/$key=${value/$current/$version}/" "$env_file" > "$env_file.tmp"
mv "$env_file.tmp" "$env_file"
echo "version=$version" >> "$GITHUB_OUTPUT"
