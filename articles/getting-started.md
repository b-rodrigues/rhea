# Getting started with rhea

`rhea` provides two complementary interfaces for working with the
[Dodo](https://github.com/b-rodrigues/dodo) Stata-compatible runtime
from R:

1.  **Non-interactive oracle helpers**
    ([`run_dodo()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
    [`run_do_string()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
    [`run_oracle_case()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
    [`compare_dta()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
    [`expect_dta_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
    [`expect_dta_matches_df()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md),
    [`expect_results_json_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md)).
2.  **An S7 interactive session API**
    ([`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
    [`cmd()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
    [`put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
    [`dodo_data()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
    [`dodo_put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md),
    [`dodo_close()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)).

## Locating the `dodo` binary

When using the repository’s Nix flake (`nix develop`), `dodo` is
automatically built from `github:b-rodrigues/dodo/main` and placed on
`PATH`.

Outside the flake shell,
[`dodo_bin()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
searches:

1.  `Sys.getenv("DODO_BIN")`
2.  `Sys.which("dodo")`
3.  `target/debug/dodo` and `target/release/dodo` under
    [`repo_root()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
    (nearest parent directory containing `Cargo.toml`)

To point `rhea` at a specific binary:

``` r

Sys.setenv(DODO_BIN = "/path/to/dodo")

# Or only for a single session:
s <- rhea::dodo_session(binary = "/path/to/dodo")
```

## Comparing `.dta` and JSON files

The comparison helpers work without a `dodo` binary and read `.dta`
files independently via `haven` (ReadStat):

``` r

library(rhea)

df <- data.frame(
  id = 1:3,
  value = c(1.5, 2.5, 3.5),
  label = c("a", "b", "c"),
  stringsAsFactors = FALSE
)

p1 <- tempfile(fileext = ".dta")
p2 <- tempfile(fileext = ".dta")
haven::write_dta(df, p1)
haven::write_dta(df, p2)

compare_dta(p1, p2)
#> character(0)
expect_dta_equal(p1, p2)
expect_dta_matches_df(p1, df)

df_diff <- df
df_diff$value[2] <- 9.5
haven::write_dta(df_diff, p2)
compare_dta(p1, p2)
#> [1] "Numeric values differ (exact) for 'value' (max abs diff = 7)"

unlink(c(p1, p2))
```

JSON stored results can be compared with
[`expect_results_json_equal()`](https://b-rodrigues.github.io/rhea/reference/compare_dta.md):

``` r

a <- tempfile(fileext = ".json")
b <- tempfile(fileext = ".json")
jsonlite::write_json(list(b = 1.25, n = 10), a, auto_unbox = TRUE)
jsonlite::write_json(list(b = 1.25, n = 10), b, auto_unbox = TRUE)

expect_results_json_equal(a, b)
expect_results_json_equal(a, b, tolerance = 1e-8)

unlink(c(a, b))
```

## Running non-interactive scripts and oracle fixtures

Use
[`run_do_string()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
to execute inline Stata code in an isolated temporary working directory
(optionally seeded with an R data frame):

``` r

df <- data.frame(id = 1:3, x = c(10, 20, 30))
res <- run_do_string(
  "use input.dta, clear\nsummarize x\nsave out.dta, replace",
  input_df = df
)
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)

res$status
res$stdout
res$stderr
expect_dta_matches_df(file.path(res$workdir, "out.dta"), df)
```

Use
[`run_oracle_case()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
for fixture directories containing `input.do` and an optional
`input.dta`. It copies `input.dta` into a fresh temporary `workdir` so
fixtures are never mutated:

``` r

res <- run_oracle_case("tests/summarize/basic")
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
expect_dta_equal(
  file.path(res$workdir, "output.dta"),
  "tests/summarize/basic/expected.dta"
)
```

Remember to remove `res$workdir` when you are finished with it.

## Driving a persistent Dodo REPL session

[`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
launches a persistent `dodo repl` subprocess backed by `processx`:

``` r

s <- dodo_session()
on.exit(dodo_close(s), add = TRUE)

res <- s$cmd("
  clear
  set obs 5
  gen x = _n
  summarize x
")

res$ok
res$text
res$data  # snapshot right after the command

# Load an R data frame into the session
s$put(data.frame(id = 1:3, y = c(2, 4, 6)))
s$data

# Inspect command history and close cleanly
s$history
s$close()
```

### Important session notes

- `session$data` and `res$data` currently snapshot the active dataset by
  executing `quietly save "<snapshot>.dta", replace` with an absolute
  path inside `workdir`. This works after `cd` and removes the snapshot
  file on exit, **but `save` clears Dodo’s dirty flag
  (`data_changed`)**.
- Reading `res$data` after a subsequent command has modified the session
  (or after
  [`dodo_close()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md))
  raises an error rather than returning stale data or respawning a
  closed process.
- Plain `dodo repl` relies on a trailing `display "<marker>"` sentinel
  line, so unclosed blocks (`{`, `program define`, `input`), trailing
  `///` continuations, and open `log using` files interact with it.
  Dodo’s `rhea` branch adds an opt-in framed protocol
  (`dodo repl --framed`) with byte-counted `RUN` frames and a
  non-mutating `SNAPSHOT` command to address those limitations once
  adopted by `rhea`.
