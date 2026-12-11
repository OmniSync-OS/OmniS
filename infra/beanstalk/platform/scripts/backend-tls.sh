#!/bin/bash
set -eu

key_dir=/etc/pki/tls/private
cert_dir=/etc/pki/tls/certs
install -d -m 0700 "$key_dir"
install -d -m 0755 "$cert_dir"
umask 077
tmp_key=$(mktemp "$key_dir/omnisync-key.XXXXXX")
tmp_cert=
trap 'rm -f -- "$tmp_key" "${tmp_cert:-}"' EXIT
tmp_cert=$(mktemp "$cert_dir/omnisync-cert.XXXXXX")

openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
    -subj "/CN=omnisync-instance" \
    -keyout "$tmp_key" -out "$tmp_cert" >/dev/null 2>&1
install -m 0600 "$tmp_key" "$key_dir/omnisync-instance.key"
install -m 0644 "$tmp_cert" "$cert_dir/omnisync-instance.crt"
