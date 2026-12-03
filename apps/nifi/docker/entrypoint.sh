#!/bin/sh
set -eu

fail() {
    printf 'NiFi startup: %s\n' "$*" >&2
    exit 1
}

validate_configuration() {
    for name in nifi.properties bootstrap.conf state-management.xml authorizers.xml login-identity-providers.xml logback.xml; do
        file=$1/$name
        if [ ! -f "$file" ] || [ ! -s "$file" ] || [ ! -r "$file" ]; then
            fail "Missing, empty or unreadable configuration file $file."
        fi
        if [ "$2" = writable ] && [ ! -w "$file" ]; then
            fail "Configuration file $file must be writable by the NiFi user."
        fi
    done
}

initialize_configuration() {
    conf="${NIFI_HOME:?NIFI_HOME must be set}/conf"
    defaults=/tmp/cogstack_nifi/conf
    incomplete="$conf/.nifi-bootstrap-incomplete"
    complete="$conf/.nifi-bootstrap-complete"

    mountpoint -q -- "$conf" || fail "Kubernetes mode requires a configuration PVC mounted at $conf."
    if [ ! -r "$conf" ] || [ ! -w "$conf" ] || [ ! -x "$conf" ]; then
        fail "Configuration PVC $conf must be accessible and writable by the NiFi user."
    fi
    if [ -e "$incomplete" ] || [ -L "$incomplete" ]; then
        fail "Interrupted configuration initialization. Restore or verify the PVC before starting NiFi."
    fi
    if [ -f "$complete" ] && [ ! -L "$complete" ]; then
        validate_configuration "$conf" writable
        return
    fi

    contents=$(find "$conf" -mindepth 1 -maxdepth 1 ! \( -type d -name lost+found \) -print -quit)
    if [ -n "$contents" ]; then
        fail "Unverified nonempty configuration PVC. Verify or restore it before creating .nifi-bootstrap-complete."
    fi
    validate_configuration "$defaults" readable

    # Reserve initialization and leave the marker in place if copying fails.
    (set -C; : > "$incomplete") || fail "Could not mark configuration initialization at $conf."
    if [ -e "$complete" ] || [ -L "$complete" ]; then
        rm -- "$incomplete"
        fail "Another process initialized the configuration PVC. Retry startup."
    fi
    sync -f "$conf"
    find "$defaults" -mindepth 1 -maxdepth 1 \
        -exec cp -R --preserve=mode,timestamps -t "$conf" -- {} +
    validate_configuration "$conf" writable
    sync -f "$conf"
    mv -- "$incomplete" "$complete"
    sync -f "$conf"
}

case "${COGSTACK_NIFI_MODE:-docker}" in
    docker) ;;
    kubernetes) initialize_configuration ;;
    *) fail "Unsupported COGSTACK_NIFI_MODE '$COGSTACK_NIFI_MODE'." ;;
esac

exec /opt/nifi/scripts/start.sh "$@"
