#!/usr/bin/env bash
# Move an issue's card to a status column on the owner's GitHub Project (v2).
#
# Usage: set-project-status.sh <issue-number> "<status-name>"
#   e.g. set-project-status.sh 15 "In review"
#
# Resolves everything by name at runtime (project, item, Status field, option)
# so no IDs are hardcoded. Requires `gh` with the `project` scope:
#   gh auth refresh -s project
set -euo pipefail

ISSUE="${1:?usage: set-project-status.sh <issue-number> \"<status-name>\"}"
STATUS="${2:?usage: set-project-status.sh <issue-number> \"<status-name>\"}"

# Prefer the repo's .env token (needs the Projects permission) over the default
# gh login, which typically lacks the project scope. Walk up to find .env.
dir="$(pwd)"
while [ "$dir" != "/" ]; do
  if [ -f "$dir/.env" ]; then
    tok="$(grep -E '^GITHUB_TOKEN=' "$dir/.env" | head -1 | cut -d= -f2-)"
    [ -n "$tok" ] && export GH_TOKEN="$tok"
    break
  fi
  dir="$(dirname "$dir")"
done

OWNER="$(gh repo view --json owner -q .owner.login)"

# Find the project (and the card/item) that contains this issue.
PROJECT_NUM=""; ITEM_ID=""
for num in $(gh project list --owner "$OWNER" --format json -q '.projects[].number'); do
  match="$(gh project item-list "$num" --owner "$OWNER" --limit 200 --format json \
    -q ".items[] | select(.content.number == ${ISSUE}) | .id" 2>/dev/null || true)"
  if [ -n "$match" ]; then PROJECT_NUM="$num"; ITEM_ID="$match"; break; fi
done
[ -n "$PROJECT_NUM" ] || { echo "Issue #${ISSUE} not found on any project for ${OWNER}" >&2; exit 1; }

PROJECT_ID="$(gh project view "$PROJECT_NUM" --owner "$OWNER" --format json -q .id)"
FIELD_ID="$(gh project field-list "$PROJECT_NUM" --owner "$OWNER" --format json \
  -q '.fields[] | select(.name=="Status") | .id')"
OPTION_ID="$(gh project field-list "$PROJECT_NUM" --owner "$OWNER" --format json \
  -q ".fields[] | select(.name==\"Status\") | .options[] | select(.name==\"${STATUS}\") | .id")"
[ -n "$OPTION_ID" ] || { echo "Status \"${STATUS}\" not found in project #${PROJECT_NUM}" >&2; exit 1; }

gh project item-edit --id "$ITEM_ID" --project-id "$PROJECT_ID" \
  --field-id "$FIELD_ID" --single-select-option-id "$OPTION_ID"
echo "Issue #${ISSUE} → \"${STATUS}\" (project #${PROJECT_NUM})"
