# Changelog

## rhea 0.0.0.9000

- Added S7 session interface (`DodoSession`, `DodoResult`,
  [`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
  [`dodo_close()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
  [`dodo_data()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
  [`dodo_put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
  [`cmd()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
  [`put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md))
  for driving a persistent Dodo REPL process from R.
- Added non-interactive testing and comparison helpers
  ([`repo_root()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md),
  [`dodo_bin()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md),
  [`run_dodo()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
  [`run_do_string()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
  [`run_oracle_case()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
  [`compare_dta()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
  [`expect_dta_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
  [`expect_dta_matches_df()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
  [`expect_results_json_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)).
- Registered S7 external generic methods properly via
  [`S7::S7_on_load()`](https://rconsortium.github.io/S7/reference/S7_on_load.html)
  /
  [`S7::S7_on_unload()`](https://rconsortium.github.io/S7/reference/S7_on_load.html)
  /
  [`S7::S7_on_build()`](https://rconsortium.github.io/S7/reference/S7_on_load.html)
  and required `S7 (>= 1.0.0)`.
- Switched
  [`run_dodo()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
  from [`system2()`](https://rdrr.io/r/base/system2.html) to
  [`processx::run()`](http://processx.r-lib.org/reference/run.md) to
  avoid shell quoting issues and separate `stdout` / `stderr`.
- Fixed session REPL timeout integer coercion, partial `write_input()`
  handling, absolute paths for
  [`put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  and snapshots after `cd`, `exit` handling, `NA_character_` validation,
  and stale/closed `res$data` guards.
- Improved
  [`compare_dta()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)
  to report column type mismatches and value-label differences
  explicitly.
- Replaced `default.nix` with a Nix flake (`flake.nix` + `flake.lock`)
  that builds and provides `dodo` on `PATH` from
  `github:b-rodrigues/dodo/main`.
- Switched GitHub Actions CI to run
  [`rcmdcheck::rcmdcheck()`](http://r-lib.github.io/rcmdcheck/reference/rcmdcheck.md)
  inside `nix develop`.
- Added manual pages (`man/*.Rd`), a getting-started vignette, expanded
  `README.md`, and package metadata (`URL`, `BugReports`,
  `.Rbuildignore`).
