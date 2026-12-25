# Package index

## Session interface

Drive a persistent Dodo REPL session and inspect its results.

- [`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`dodo_close()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`dodo_put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`dodo_data()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`cmd()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`DodoSession()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  [`DodoResult()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  : Persistent S7 session interface for the Dodo Stata runtime

## Running Dodo

Locate the Dodo executable and run scripts non-interactively.

- [`repo_root()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
  [`dodo_bin()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
  : Locate the Dodo repository root and executable
- [`run_dodo()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
  [`run_oracle_case()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
  [`run_do_string()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
  : Run Dodo non-interactively

## Testing helpers

Compare Dodo outputs against Stata ground truth in testthat tests.

- [`compare_dta()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)
  [`expect_dta_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)
  [`expect_dta_matches_df()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)
  [`expect_results_json_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)
  : Compare Stata DTA and JSON outputs
