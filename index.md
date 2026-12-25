# rhea

Helper utilities and an S7 session interface for driving the
[Dodo](https://github.com/b-rodrigues/dodo) Stata-compatible runtime
from R.

## Installation

`rhea` is not on CRAN yet and must be installed from GitHub
(`https://github.com/b-rodrigues/rhea`). Requires `S7 (>= 1.0.0)`.

## Development environment (Nix flake)

The repository provides a Nix flake (`flake.nix`) that includes R, all
package dependencies (`S7`, `haven`, `jsonlite`, `processx`, `testthat`,
`devtools`, `knitr`, `rmarkdown`, `pandoc`, etc.), and the `dodo` binary
built from `github:b-rodrigues/dodo/main` on `PATH`:

``` sh
nix develop
```

Run checks inside the flake shell:

``` sh
nix develop --command Rscript -e 'rcmdcheck::rcmdcheck(args = c("--no-manual"), error_on = "warning")'
```

## Locating the `dodo` binary

[`dodo_bin()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
searches in this order:

1.  The `DODO_BIN` environment variable (errors if it points to a
    missing file).
2.  `dodo` on `PATH` (`Sys.which("dodo")`).
3.  `target/debug/dodo` or `target/release/dodo` under
    [`repo_root()`](https://b-rodrigues.github.io/rhea/reference/dodo_bin.md)
    (which walks upward from
    [`getwd()`](https://rdrr.io/r/base/getwd.html) looking for
    `Cargo.toml`).

There is no separate setter function; configure the path via `DODO_BIN`
for all helpers, or pass `binary` directly to
[`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md):

``` r

Sys.setenv(DODO_BIN = "/path/to/dodo")

# Or per session:
s <- dodo_session(binary = "/path/to/dodo")
```

## Session API

[`dodo_session()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
starts a persistent Dodo REPL process. Send commands with `$cmd()` and
inspect the returned `DodoResult` object in R:

``` r

library(rhea)

s <- dodo_session()
res <- s$cmd("
  clear
  set obs 5
  gen x = _n
  summarize x
")

res$ok        # TRUE / FALSE
res$error     # stderr text when ok is FALSE
res$output    # character vector of output lines
res$text      # single output string
res$data      # dataset snapshot (must be read before the next command)

s$data        # snapshot current dataset via `quietly save`
s$history     # commands sent in this session
s$close()     # stop the Dodo REPL process
```

R data frames can be loaded directly into the session with
`session$put()` (or
[`put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md) /
[`dodo_put()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)):

``` r

df <- data.frame(x = 1:3, y = c("a", "b", "c"))
s$put(df)
# or: put(s, df)
# or: dodo_put(s, df)
```

### Session caveats

- `session$data` and `res$data` currently snapshot by running
  `quietly save "<snapshot>.dta", replace` using an absolute path inside
  `workdir`, which works after `cd` and cleans up the temporary file,
  but clears Dodo’s dirty flag (`data_changed`).
- `res$data` errors if subsequent commands have modified the session or
  after
  [`dodo_close()`](https://b-rodrigues.github.io/rhea/reference/DodoSession.md)
  (instead of returning stale data or respawning a process).
- Because the default Dodo REPL has no out-of-band protocol, unclosed
  blocks (`{`, `program define`, `input`), trailing `///` continuations,
  and open `log using` files still interact with the sentinel `display`
  line.
- Dodo’s `rhea` branch adds an opt-in framed protocol
  (`dodo repl --framed` with `RUN <nbytes> <token>`,
  `SNAPSHOT <token> <path>`, and `QUIT <token>`) that avoids sentinel
  injection and preserves `data_changed`.

## Non-interactive testing helpers

Use
[`run_do_string()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
[`run_oracle_case()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md),
and
[`run_dodo()`](https://b-rodrigues.github.io/rhea/reference/run_dodo.md)
(backed by
[`processx::run()`](http://processx.r-lib.org/reference/run.md)) to
execute scripts and compare outputs with `haven`, `jsonlite`, and
`testthat`:

``` r

library(rhea)

df <- data.frame(id = 1:3, x = c(10, 20, 30))
res <- run_do_string(
  "use input.dta, clear\nsummarize x\nsave out.dta, replace",
  input_df = df
)
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)

res$status
expect_dta_matches_df(file.path(res$workdir, "out.dta"), df)
```

For Stata oracle fixtures containing `input.do` and optional
`input.dta`:

``` r

res <- run_oracle_case("tests/summarize/basic")
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
expect_dta_equal(
  file.path(res$workdir, "output.dta"),
  "tests/summarize/basic/expected.dta"
)
expect_results_json_equal(
  file.path(res$workdir, "results.json"),
  "tests/summarize/basic/expected.json",
  tolerance = 1e-6
)
```

## CI

GitHub Actions runs
`rcmdcheck::rcmdcheck(args = c("--no-manual"), error_on = "warning")`
inside `nix develop` using the repository’s flake (including the locked
`dodo` binary).
