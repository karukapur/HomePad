#!/bin/sh
set -eu
export HP_TLS_TEST="$(mktemp -d)"
trap 'rm -rf "$HP_TLS_TEST"' EXIT
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=127.0.0.1 -addext extendedKeyUsage=serverAuth -addext basicConstraints=critical,CA:FALSE -addext subjectAltName=IP:127.0.0.1 -keyout "$HP_TLS_TEST/test.key" -out "$HP_TLS_TEST/test.crt" 2>/dev/null
openssl pkcs12 -export -inkey "$HP_TLS_TEST/test.key" -in "$HP_TLS_TEST/test.crt" -out "$HP_TLS_TEST/test.p12" -passout pass:fixture -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
swift test "$@"
