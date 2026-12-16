#!/bin/bash
# HAProxy does not start without the file of its `default-crt` (the certificate for clients without SNI, e.g. a browser
# opening the panel by an IP: hiddifypanel/acme/default_cert.py writes and renews it). When it is missing (a panel that
# has not written it yet, or it was deleted), a self-signed stand-in is made; the panel replaces it. Nothing else here.
# Run as root: from ensure_cert_dir (install, apply, HAProxy's run.sh) and the unit's ExecStartPre.
DIR=/opt/hiddify-manager/data/cert/_default
CRT=$DIR/default.crt
KEY=$DIR/default.crt.key

# Both files there and the key is the certificate's (a write cut between the two files leaves a pair HAProxy refuses)
pair_ok() {
    [ -s "$CRT" ] && [ -s "$KEY" ] || return 1
    local crt_pub key_pub
    crt_pub=$(openssl x509 -in "$CRT" -noout -pubkey 2>/dev/null) || return 1
    key_pub=$(openssl pkey -in "$KEY" -pubout 2>/dev/null) || return 1
    [ -n "$crt_pub" ] && [ "$crt_pub" = "$key_pub" ]
}

pair_ok && exit 0

mkdir -p "$DIR" || exit 0
tmp=$(mktemp -d) || exit 0
if openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 90 -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost" -keyout "$tmp/key" -out "$tmp/crt" >/dev/null 2>&1; then
    # the panel writes this folder under a lock on data/cert: do not swap the pair in the middle of its write
    (
        flock -w 10 9
        pair_ok && exit 0
        install -m 640 "$tmp/key" "$KEY" && install -m 640 "$tmp/crt" "$CRT"
        if id -u hiddify-panel >/dev/null 2>&1; then
            chown hiddify-panel:hiddify-common "$DIR" "$CRT" "$KEY" 2>/dev/null
        fi
        chmod 2750 "$DIR"
        echo "made a self-signed stand-in for the default certificate ($CRT)"
    ) 9<"$(dirname "$DIR")"
fi
rm -rf "$tmp"
exit 0
