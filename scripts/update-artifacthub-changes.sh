#!/bin/bash
# Update the artifacthub.io/changes annotation in Chart.yaml from git history
# Usage: scripts/update-artifacthub-changes.sh <chart-name>
set -euo pipefail

CHART_NAME="${1:?Usage: $0 <chart-name>}"
CHART_DIR="charts/$CHART_NAME"

if [ ! -f "$CHART_DIR/Chart.yaml" ]; then
    echo "Error: $CHART_DIR/Chart.yaml not found" >&2
    exit 1
fi

# Previous release of this chart. HEAD is the release commit, already tagged.
last_tag=$(git describe --tags --abbrev=0 --match "${CHART_NAME}-[0-9]*" HEAD^ 2>/dev/null || echo "")

if [ -z "$last_tag" ]; then
    log_range="HEAD"
else
    log_range="${last_tag}..HEAD"
fi

# Map conventional commit types to ArtifactHub change kinds
# Valid kinds: added, changed, deprecated, removed, fixed, security
map_kind() {
    case "$1" in
        feat)     echo "added" ;;
        fix)      echo "fixed" ;;
        security) echo "security" ;;
        *)        echo "changed" ;;
    esac
}

changes_file=$(mktemp)
trap 'rm -f "$changes_file"' EXIT

# Parse conventional commits, skip merge/release commits and CI-only types
git log --format="%s" "$log_range" | while IFS= read -r msg; do
    # Skip merge commits and release-please's own commit
    [[ "$msg" =~ ^(Merge|chore\(main\):\ release) ]] && continue

    # Match conventional commit format: type(scope)!: description
    # The (scope) is optional, so scope-less commits (e.g. "feat: ...") are
    # captured too. It is its own group, so the description is BASH_REMATCH[3].
    if [[ "$msg" =~ ^(feat|fix|docs|refactor|perf|build|chore|security)(\(.*\))?\!?:\ (.+) ]]; then
        kind=$(map_kind "${BASH_REMATCH[1]}")
        desc="${BASH_REMATCH[3]}"
        # Escape double quotes in description
        desc="${desc//\"/\\\"}"
        echo "- kind: $kind"              >> "$changes_file"
        echo "  description: \"$desc\""   >> "$changes_file"
    fi
done

if [ ! -s "$changes_file" ]; then
    echo "No conventional commits found for annotation, skipping update"
    exit 0
fi

echo "Updating artifacthub.io/changes annotation for $CHART_NAME:"
cat "$changes_file"

# Pass the temp-file path via env() rather than interpolating it into the yq
# expression, so a path with spaces/quotes/backslashes can't break the expression.
YQ_CHANGES_FILE="$changes_file" \
    yq -i '.annotations["artifacthub.io/changes"] = load_str(env(YQ_CHANGES_FILE))' "$CHART_DIR/Chart.yaml"
