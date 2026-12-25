# rhea 0.0.0.9000

* Added S7 session interface (`DodoSession`, `DodoResult`, `dodo_session()`,
  `dodo_close()`, `dodo_data()`, `dodo_put()`, `cmd()`, `put()`) for driving a
  persistent Dodo REPL process from R.
* Added non-interactive testing and comparison helpers (`repo_root()`,
  `dodo_bin()`, `run_dodo()`, `run_do_string()`, `run_oracle_case()`,
  `compare_dta()`, `expect_dta_equal()`, `expect_dta_matches_df()`,
  `expect_results_json_equal()`).
* Registered S7 external generic methods properly via `S7::S7_on_load()` /
  `S7::S7_on_unload()` / `S7::S7_on_build()` and required `S7 (>= 1.0.0)`.
* Switched `run_dodo()` from `system2()` to `processx::run()` to avoid shell
  quoting issues and separate `stdout` / `stderr`.
* Fixed session REPL timeout integer coercion, partial `write_input()` handling,
  absolute paths for `put()` and snapshots after `cd`, `exit` handling,
  `NA_character_` validation, and stale/closed `res$data` guards.
* Improved `compare_dta()` to report column type mismatches and value-label
  differences explicitly.
* Replaced `default.nix` with a Nix flake (`flake.nix` + `flake.lock`) that
  builds and provides `dodo` on `PATH` from `github:b-rodrigues/dodo/main`.
* Switched GitHub Actions CI to run `rcmdcheck::rcmdcheck()` inside
  `nix develop`.
* Added manual pages (`man/*.Rd`), a getting-started vignette, expanded
  `README.md`, and package metadata (`URL`, `BugReports`, `.Rbuildignore`).
