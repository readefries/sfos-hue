#!/bin/sh
# Throwaway keys for the mutual TLS test, not used anywhere else. The password is "test".
set -eu
cd "$(dirname "$0")"
days=36500
openssl req -x509 -newkey rsa:2048 -noenc -days $days -subj /CN=localhost \
    -addext subjectAltName=DNS:localhost -keyout server.key -out server.pem
openssl req -x509 -newkey rsa:2048 -noenc -days $days -subj /CN=test-phone \
    -addext extendedKeyUsage=clientAuth -keyout client.key -out client.pem
openssl pkcs12 -export -inkey client.key -in client.pem -name test-phone -passout pass:test \
    -out client.p12
rm client.key
chmod 644 server.key client.p12   # the build container runs as another user
