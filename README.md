# rhea

Helper utilities and an S7 session interface for driving the
[Dodo](https://github.com/b-rodrigues/dodo) Stata-compatible runtime from R.

## Session API

`dodo_session()` starts a persistent Dodo REPL process. Send commands with
`$cmd()` and explore the returned `DodoResult` object in R:

```r
library(rhea)

s <- dodo_session()
res <- s$cmd("
  clear
  set obs 5
  gen x = _n
  summarize x
")

res$ok        # TRUE / FALSE
res$error     # error text when ok is FALSE
res$output    # character vector of output lines
res$text      # single output string
res$data      # dataset snapshot (reads via haven; must be called before the next command)

s$data        # snapshot the current dataset via `quietly save` (clears Dodo's dirty flag)
s$history     # commands sent in this session
s$close()     # stop the Dodo REPL process
```

R data frames can be loaded directly into the session with `session$put()`
(or `put()` / `dodo_put()`):

```r
df <- data.frame(x = 1:3, y = c("a", "b", "c"))
s$put(df)
# or: put(s, df)
# or: dodo_put(s, df)
```

A GitHub Actions workflow builds Dodo from source and runs `R CMD check`
against the real binary.

The existing `run_dodo()`, `run_do_string()`, `run_oracle_case()`,
`expect_dta_equal()`, `expect_dta_matches_df()`, and `expect_results_json_equal()`
helpers remain available for test fixtures and `.dta` comparisons.

## Development environment

```sh
nix develop
```
