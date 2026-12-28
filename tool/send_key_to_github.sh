#!/bin/bash
# Gives GitHub a copy of the key that signs Calpay, so that it can publish the
# updates (.github/workflows/release.yml). To run once, by the owner. GitHub
# encrypts it, never shows it again, and gives it to the main branch only.
# Whoever takes over the GitHub account can sign a fake update: keep its
# two-factor sign-in on.
set -euo pipefail
repo=papabaab/calpay
folder="${CALPAY_SIGNING:-$HOME/Calpay-signing}"
for file in calpay.p12 key.properties; do
  if [ ! -s "$folder/$file" ]; then echo "$folder/$file is missing." >&2; exit 1; fi
done

# The limit to main comes first, before any secret is there.
gh api -X PUT "repos/$repo/environments/release" --silent --input - <<'JSON'
{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
JSON
rules="repos/$repo/environments/release/deployment-branch-policies"
if [ "$(gh api "$rules" --jq '[.branch_policies[].name] | join(",")')" != main ]; then
  gh api -X POST "$rules" --silent -f name=main
fi
[ "$(gh api "$rules" --jq '[.branch_policies[].name] | join(",")')" = main ]

base64 < "$folder/calpay.p12" | gh secret set SIGNING_KEY --env release -R "$repo"
gh secret set SIGNING_PROPERTIES --env release -R "$repo" < "$folder/key.properties"
echo "Done. GitHub can now sign Calpay."
