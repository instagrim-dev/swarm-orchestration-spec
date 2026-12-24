# Publication Governance

This contract governs a first public release, a repository visibility change, and a post-publication recertification. Its purpose is to bind the decision to the exact hosted target rather than treating a local review or a green workflow as public-release proof.

## Release rule

Do not make a repository public, create a release, or claim a prior release was governed until one evidence record covers the exact repository, ref, and commit. A new tag, force-push, rebuilt asset, or changed external mirror requires a new record.

The record is a tracked Markdown file at `publication-ledger/<YYYY-MM-DD>-<target-sha>.md`. It is a decision record, not a narrative summary. Its front matter and tables must name:

- repository URL and visibility at review time;
- release tag/ref and the dereferenced commit SHA;
- reviewer, approver with authority to change visibility/publish, and UTC decision time;
- scan command, scanner version, scope, result, and evidence location;
- rights inventory: repository license, third-party material, generated assets, and any exception;
- full external-surface inventory and a positive or explicit-negative disposition for source refs, releases/assets, Actions artifacts, packages, Pages, IPFS, Internet Archive, and any other mirror or distribution endpoint;
- remediation disposition for every finding, with the final approval tied to this target SHA.

Missing hosted authority, an unscanned surface, an unverified rights assertion, or a stale target binding is a **block**, not an inferred approval. A local build may support the evidence record but never substitutes for it.

## Release assets

`scripts/build-spec-artifacts.sh` is the only distribution-evidence builder. In release mode (`REQUIRE_RELEASE_PROVENANCE=1`), it fails unless GitHub supplies a version-tag ref, repository, and SHA that agree with the checked-out commit and tag target. It emits the following evidence artifacts; it does not publish them:

| Asset | Purpose |
|---|---|
| `spec-permaweb-bundle.md` | Canonical rendered source bundle with repository/ref/commit provenance. |
| `spec-archive.zip` | Deterministic archive of the bound commit's explicit source manifest. |
| `spec-source-manifest.txt` | Exact tracked source paths included in the archive; excludes repository-control files and Finder metadata. |
| `spec-integrity.json` | Machine-readable target binding and digests/sizes for the content assets. |
| `distribution-status.md` | Explicit `not-attempted-manual-approval-required` disposition for every publication channel. |
| `SHA256SUMS` | SHA-256 checksums for every evidence artifact above. |

The workflow uploads these artifacts to Actions and has read-only repository permissions. GitHub Release, IPFS, and Internet Archive publication are manual actions after the ledger's target-bound approval. The later ledger records `published`, `skipped-missing-credential`, or `absent` for each channel; a successful evidence build is not publication proof.

## Evidence-record template

```markdown
---
repository: https://github.com/instagrim-dev/swarm-orchestration-spec
target_ref: refs/tags/vX.Y.Z
target_commit: <40-hex SHA>
reviewed_at_utc: <RFC3339 UTC>
reviewer: <identity>
visibility_approver: <identity and authority>
decision: approved | blocked
---

## Target binding

| Ref | Dereferenced SHA | Hosted verification command | Result |
|---|---|---|---|

## Rights and scanning

| Scope | Command/evidence | Result | Finding disposition |
|---|---|---|---|

## External-surface ledger

| Surface | URL/identifier | Asset or ref digest | Reviewed | Disposition |
|---|---|---|---|---|
| Source refs | | | | |
| GitHub Release assets | | | | |
| Actions artifacts | | | | |
| Packages / Pages | | | | |
| IPFS | | | | published / skipped-missing-credential / absent |
| Internet Archive | | | | published / skipped-missing-credential / absent |

## Approval

<Approver confirms this exact target and ledger are approved for the stated public action.>
```

## Verification commands

Run these against the intended repository and tag before approval; record their output or a durable artifact location in the ledger.

```bash
git ls-remote origin refs/heads/main 'refs/tags/v*'
gh release view vX.Y.Z --repo instagrim-dev/swarm-orchestration-spec --json tagName,targetCommitish,assets
gh api repos/instagrim-dev/swarm-orchestration-spec/actions/artifacts?per_page=100
REQUIRE_RELEASE_PROVENANCE=1 GITHUB_REPOSITORY=instagrim-dev/swarm-orchestration-spec \
  GITHUB_REF=refs/tags/vX.Y.Z GITHUB_SHA=<target-sha> \
  bash scripts/build-spec-artifacts.sh
shasum -a 256 -c SHA256SUMS
```

The release workflow publishes the integrity assets and channel-status record. The evidence ledger still requires a human authority decision; publication automation does not grant it.
