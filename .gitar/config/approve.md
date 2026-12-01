# Auto-approval policy for deepl-ruby

This repository adopts the global policy. It removes no allowed class and adds the deny rules below.

As a review-by-risk pilot repository (`P-1`), it is rated against `.gitar/config/risk.md`.

## Deny rules

Leave the merge request for human review when it:

- updates a dependency in `Gemfile` or `deepl-rb.gemspec`. Renovate labels its non-major dev
  dependency MRs `automerge`, and a bot approves and merges them. Updates to runtime
  dependencies change what users of the published package install, so they always wait for a
  human. Do not auto-approve dependency update MRs;
- changes `.auto-approve.yaml` or `renovate.json5`;
- cuts a release: it updates the version numbers in the files that `.bumpversion.toml` lists
  (`VERSION`, `deepl-rb.gemspec`, `lib/version.rb`), or moves the `[Unreleased]` section of
  `CHANGELOG.md`.
