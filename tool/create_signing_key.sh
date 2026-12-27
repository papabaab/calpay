#!/bin/bash
# Creates the key that signs Calpay, once, outside this repository.
# Without it, the installed app can never be updated: keep a copy of the whole
# folder somewhere else. Whoever has it can sign a fake update.
set -euo pipefail
folder="${CALPAY_SIGNING:-$HOME/Calpay-signing}"
if [ -e "$folder" ]; then
  echo "$folder already exists. Nothing was changed." >&2
  exit 1
fi
umask 077
new=$(mktemp -d "$folder.XXXXXX")
trap 'rm -rf "$new"' EXIT
PASSWORD=$(openssl rand -hex 24)
export PASSWORD
keytool -genkeypair -keystore "$new/calpay.p12" -storetype PKCS12 \
  -storepass:env PASSWORD -alias calpay -keyalg RSA -keysize 3072 \
  -validity 18250 -dname "CN=Calpay" >/dev/null
printf 'storePassword=%s\n' "$PASSWORD" > "$new/key.properties"
keytool -list -keystore "$new/calpay.p12" -storepass:env PASSWORD >/dev/null
mv "$new" "$folder"
trap - EXIT
echo "Done: $folder"
echo "Now copy this whole folder somewhere safe, off this computer."
