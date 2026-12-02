## Jira projects

- AX

## 1. Risk assessment

### High risk

An MR is **High** risk when it does any of the following:

- Breaks the public API of the `deepl-rb` gem: removes or renames a public class, module,
  method, keyword argument, attribute, constant or exception class; changes a signature, a
  return type or a default value; or changes the behavior of an existing public method. The
  public API is in `lib/deepl.rb`, `lib/deepl/client.rb`, `lib/deepl/admin_client.rb`,
  `lib/deepl/configuration.rb`, `lib/http_client_options.rb`, `lib/deepl/resources/**`,
  `lib/deepl/constants/**` and `lib/deepl/exceptions/**`.
- Raises the minimum supported Ruby version: `required_ruby_version` in `Rakefile` or
  `deepl-rb.gemspec`, `TargetRubyVersion` in `.rubocop.yml`, or the oldest `ruby:` image of the
  test matrix in `.gitlab-ci.yml`.
- Changes how the library builds or sends requests: the Free/Pro server URL selection
  (`DEEPL_SERVER_URL_FREE` and the `:fx` key check in `lib/deepl/client.rb`), the
  `Authorization` or `User-Agent` header, the redaction of the auth key or proxy credentials,
  retries and backoff (`lib/deepl/requests/base.rb`, `lib/deepl/utils/backoff_timer.rb`),
  timeouts, proxy or TLS handling (`lib/deepl/api.rb`, `lib/deepl/utils/http_client_builder.rb`).
- Makes a create request retryable after it was sent: it changes `retry_only_unprocessed?` in
  `lib/deepl/requests/base.rb`, or removes or changes its override in a create request under
  `lib/deepl/requests/**` (for example `document/upload.rb`, `glossary/create.rb`,
  `admin/create_developer_key.rb`), or adds a create request without that override.
- Changes the package or publishing metadata: the gem name, `gem.files` or `GEM_FILES_EXCLUDE`
  in `Rakefile`, the `s.files` list or metadata in `deepl-rb.gemspec`, or adds, removes or
  updates a runtime dependency of the gem.
- Changes the release or publish setup: `.releaserc.mjs`, `.bumpversion.toml`,
  `.github/workflows/release.yml` or the `gem push` job in `.gitlab-ci.yml`.
- Adds internal references (internal hostnames, internal URLs, chat channels, people's names)
  to a tracked file. The public mirror publishes every tracked file.
- Changes `.auto-approve.yaml` or `renovate.json5`. They decide which merge requests
  bots approve or merge without a review.
- Cuts a release: it updates the version numbers in the files that `.bumpversion.toml` lists
  (`VERSION`, `deepl-rb.gemspec`, `lib/version.rb`), or moves the `[Unreleased]` section of
  `CHANGELOG.md`.

### Medium risk

An MR is **Medium** risk when it does any of the following and nothing in the High list:

- Changes other logic in `lib/**`, such as request parameters in `lib/deepl/requests/**` or
  response parsing in `lib/deepl/utils/**`.
- Adds a tracked file outside `lib/**` and `spec/**` that `GEM_FILES_EXCLUDE` in `Rakefile` does
  not exclude, because it ships in the gem.
- Adds or changes a development dependency in `Gemfile`.
- Removes, skips or weakens a check: a job in `.gitlab-ci.yml` or `.circleci/config.yml`, a cop
  in `.rubocop.yml`, `license_checker.sh`, or a test in `spec/**`.
- Changes other parts of `.gitlab-ci.yml` or `.circleci/config.yml`.
- Changes more than 10 files or 400 lines outside `spec/**` and documentation.

## 2. Auto-approval criteria

None beyond the central policy.

## 3. Auto-apply criteria

Gitar must **not** apply changes on its own when:

- The change touches the public API files listed under High risk.
- The change touches `VERSION`, `lib/version.rb`, `deepl-rb.gemspec` or a released section of
  `CHANGELOG.md`.
- The change alters behavior: logic, defaults, error handling or retries.
