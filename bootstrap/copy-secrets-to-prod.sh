#!/bin/bash
# One time (README "Turning dev into prod"): copies every Parameter Store
# value under /bmc/dev to the same name under /bmc/prod, except the synthetic
# test accounts' two. The values must be the same, not new ones: MySQL,
# Keycloak and RabbitMQ keep their data, and their passwords are in it.
#
#   bootstrap/copy-secrets-to-prod.sh           list what would be copied
#   bootstrap/copy-secrets-to-prod.sh --apply   copy
#
# Never prints a value, never overwrites and never deletes: it stops before
# copying anything if a name already exists in /bmc/prod with another value.
set -euo pipefail

FROM=/bmc/dev
TO=/bmc/prod
SKIP='^/bmc/dev/app/secrets/(bmc_seed_synthetic|bmc_synthetic_user_password)$'
REGION=${AWS_REGION:-eu-north-1}

case "${1:-}" in
  "") apply=false ;;
  --apply) apply=true ;;
  *) echo "usage: $0 [--apply]" >&2; exit 2 ;;
esac

read_all() {
  aws ssm get-parameters-by-path --region "$REGION" --path "$1" --recursive \
    --with-decryption --output json
}
source=$(read_all "$FROM")
target=$(read_all "$TO")
names=$(jq -r --arg skip "$SKIP" '.Parameters[].Name | select(test($skip) | not)' <<<"$source")
[ -n "$names" ] || { echo "Nothing under $FROM" >&2; exit 1; }

value() { jq -r --arg n "$2" '.Parameters[] | select(.Name == $n) | .Value' <<<"$1"; }
exists() { jq -e --arg n "$2" 'any(.Parameters[]; .Name == $n)' <<<"$1" >/dev/null; }

todo=()
conflicts=0
while read -r name; do
  new="$TO${name#"$FROM"}"
  if ! exists "$target" "$new"; then
    todo+=("$name")
    echo "copy      $name -> $new"
  elif [ "$(value "$source" "$name")" = "$(value "$target" "$new")" ]; then
    echo "same      $new"
  else
    echo "DIFFERENT $new" >&2
    conflicts=1
  fi
done <<<"$names"
[ "$conflicts" -eq 0 ] || { echo "Nothing copied: settle the DIFFERENT names first." >&2; exit 1; }

if [ "$apply" = false ]; then
  echo "${#todo[@]} to copy. Run again with --apply."
  exit 0
fi
# Through a file only this user can read, in memory (/dev/shm) where there is
# one: a value on the command line would show up in the process list.
umask 077
dir=$(mktemp -d -p "$([ -d /dev/shm ] && echo /dev/shm || echo "${TMPDIR:-/tmp}")")
trap 'rm -rf "$dir"' EXIT
for name in "${todo[@]}"; do
  jq --arg n "$name" --arg new "$TO${name#"$FROM"}" \
    '.Parameters[] | select(.Name == $n) | {Name: $new, Type, Value}' <<<"$source" >"$dir/parameter.json"
  aws ssm put-parameter --region "$REGION" --cli-input-json "file://$dir/parameter.json" \
    --query Version --output text >/dev/null
done
echo "Copied ${#todo[@]}."
