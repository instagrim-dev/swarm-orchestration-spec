#!/usr/bin/env bash
# Build reproducible, target-bound spec distribution artifacts (run from anywhere).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT=spec-permaweb-bundle.md
ARCHIVE=spec-archive.zip
INTEGRITY=spec-integrity.json
CHECKSUMS=SHA256SUMS
SOURCE_MANIFEST=spec-source-manifest.txt
STATUS=distribution-status.md
SOURCE_PATHS=(
  README.md
  LICENSE
  PUBLICATION-GOVERNANCE.md
  annex-implementation-notes.md
  annex-visualizations.md
  spec
  scripts/build-spec-artifacts.sh
)
INCLUDED_SOURCE_PATHS=()

COMMIT="$(git rev-parse HEAD)"
SOURCE_DATE="$(git show -s --format=%cI "$COMMIT")"
REPOSITORY="${GITHUB_REPOSITORY:-$(git config --get remote.origin.url | sed -E 's#^git@github.com:##; s#^https://github.com/##; s#\.git$##')}"
REF="${GITHUB_REF:-$(git symbolic-ref -q --short HEAD || printf 'detached:%s' "$COMMIT")}"
PROVENANCE_MODE="local-unverified"

if [[ "${REQUIRE_RELEASE_PROVENANCE:-0}" = "1" ]]; then
  if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "refusing a release build from a dirty tracked tree; commit or discard the tracked changes first" >&2
    exit 1
  fi
  : "${GITHUB_REPOSITORY:?REQUIRE_RELEASE_PROVENANCE requires GITHUB_REPOSITORY}"
  : "${GITHUB_REF:?REQUIRE_RELEASE_PROVENANCE requires GITHUB_REF}"
  : "${GITHUB_SHA:?REQUIRE_RELEASE_PROVENANCE requires GITHUB_SHA}"
  if [[ ! "$GITHUB_REF" =~ ^refs/tags/v ]]; then
    echo "release provenance requires a version-tag ref; got $GITHUB_REF" >&2
    exit 1
  fi
  if [[ "$GITHUB_SHA" != "$COMMIT" ]]; then
    echo "release provenance mismatch: GITHUB_SHA=$GITHUB_SHA, checked-out commit=$COMMIT" >&2
    exit 1
  fi
  if [[ "$(git rev-parse "${GITHUB_REF#refs/tags/}^{commit}")" != "$COMMIT" ]]; then
    echo "release provenance mismatch: $GITHUB_REF does not resolve to $COMMIT" >&2
    exit 1
  fi
  REPOSITORY="$GITHUB_REPOSITORY"
  REF="$GITHUB_REF"
  PROVENANCE_MODE="github-release-bound"
fi

read_source() {
  git show "$COMMIT:$1"
}

for path in "${SOURCE_PATHS[@]}"; do
  if git cat-file -e "$COMMIT:$path" 2>/dev/null; then
    INCLUDED_SOURCE_PATHS+=("$path")
  elif [[ "${REQUIRE_RELEASE_PROVENANCE:-0}" = "1" ]]; then
    echo "release source path is missing from $COMMIT: $path" >&2
    exit 1
  else
    echo "warning: local build omits source path absent from HEAD: $path" >&2
  fi
done
git ls-tree -r --name-only "$COMMIT" -- "${INCLUDED_SOURCE_PATHS[@]}" | sort >"$SOURCE_MANIFEST"
if [[ ! -s "$SOURCE_MANIFEST" ]]; then
  echo "release source manifest is empty for $COMMIT" >&2
  exit 1
fi

{
  echo "# Swarm Orchestration Spec — distribution bundle"
  echo ""
  echo "Repository: $REPOSITORY"
  echo "Ref: $REF"
  echo "SHA: $COMMIT"
  echo "Source date: $SOURCE_DATE"
  echo "Provenance mode: $PROVENANCE_MODE"
  echo ""
  echo "---"
  echo ""
  for f in README.md PUBLICATION-GOVERNANCE.md annex-implementation-notes.md annex-visualizations.md; do
    if git cat-file -e "$COMMIT:$f" 2>/dev/null; then
      echo ""
      echo "## Source file: \`$f\`"
      echo ""
      read_source "$f"
      echo ""
      echo "---"
    fi
  done
  while IFS= read -r f; do
    echo ""
    echo "## Source file: \`$f\`"
    echo ""
    read_source "$f"
    echo ""
    echo "---"
  done < <(git ls-tree -r --name-only "$COMMIT" -- spec | sort)
} >"$OUT"

git archive --format=zip --prefix=swarm-orchestration-spec/ "$COMMIT" -- "${INCLUDED_SOURCE_PATHS[@]}" >"$ARCHIVE"

bundle_sha="$(shasum -a 256 "$OUT" | awk '{print $1}')"
archive_sha="$(shasum -a 256 "$ARCHIVE" | awk '{print $1}')"
source_manifest_sha="$(shasum -a 256 "$SOURCE_MANIFEST" | awk '{print $1}')"
bundle_size="$(wc -c <"$OUT" | tr -d ' ')"
archive_size="$(wc -c <"$ARCHIVE" | tr -d ' ')"
source_manifest_size="$(wc -c <"$SOURCE_MANIFEST" | tr -d ' ')"
cat >"$INTEGRITY" <<EOF
{
  "schema_version": 1,
  "repository": "$REPOSITORY",
  "ref": "$REF",
  "commit": "$COMMIT",
  "source_date": "$SOURCE_DATE",
  "provenance_mode": "$PROVENANCE_MODE",
  "assets": [
    {"name": "$OUT", "sha256": "$bundle_sha", "bytes": $bundle_size},
    {"name": "$ARCHIVE", "sha256": "$archive_sha", "bytes": $archive_size},
    {"name": "$SOURCE_MANIFEST", "sha256": "$source_manifest_sha", "bytes": $source_manifest_size}
  ]
}
EOF
cat >"$STATUS" <<EOF
# Distribution status

- Repository: \`$REPOSITORY\`
- Ref: \`$REF\`
- Commit: \`$COMMIT\`
- GitHub Release: \`not-attempted-manual-approval-required\`
- IPFS via Pinata: \`not-attempted-manual-approval-required\`
- Internet Archive: \`not-attempted-manual-approval-required\`

This build creates evidence artifacts only. A target-bound ledger and authorized manual publication are required before any public distribution action.
EOF
shasum -a 256 "$OUT" "$ARCHIVE" "$SOURCE_MANIFEST" "$INTEGRITY" "$STATUS" | sed "s#  $ROOT/##" >"$CHECKSUMS"

echo "Wrote $OUT ($bundle_size bytes), $ARCHIVE ($archive_size bytes), $SOURCE_MANIFEST, $INTEGRITY, $STATUS, and $CHECKSUMS."
