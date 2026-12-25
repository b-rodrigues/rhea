# Persistent S7 session interface for the Dodo Stata runtime

Start and manage a persistent Dodo REPL process from R using S7 classes
(`DodoSession` and `DodoResult`) and helper generics/functions.

## Usage

``` r
dodo_session(workdir = tempdir(), binary = NULL, timeout = 60)

dodo_close(session)

dodo_put(session, data, name = "rhea_data.dta")

dodo_data(session, ...)

cmd(session, ...)

put(session, ...)

DodoSession(
  workdir = character(0),
  binary = character(0),
  timeout = integer(0),
  state = new.env(parent = emptyenv())
)

DodoResult(
  command = character(0),
  output = character(0),
  text = character(0),
  ok = logical(0),
  error = character(0),
  state = new.env(parent = emptyenv()),
  version = integer(0)
)
```

## Arguments

- workdir:

  Working directory for the Dodo session.

- binary:

  Path to the `dodo` executable. Defaults to `DODO_BIN`, then `dodo` on
  `PATH`, then workspace build directories.

- timeout:

  Seconds to wait for startup and each command (positive finite number).

- session:

  A `DodoSession` object.

- data:

  A data frame (or object coercible via
  [`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html)) to
  load into Dodo.

- name:

  File name (relative to `workdir`, or absolute) used to transfer the
  data.

- ...:

  Arguments passed to methods (e.g., `command` for `cmd()`, `data` and
  optional `name` for `put()`).

- command:

  Command string executed in the session.

- output:

  Character vector of captured output lines.

- text:

  Single string formed by collapsing `output` with newlines.

- ok:

  Logical indicating whether stderr was empty.

- error:

  Captured stderr text when `ok` is `FALSE`.

- state:

  Internal session environment.

- version:

  Integer session command counter at the time the result was created.

## Value

`dodo_session()` returns a `DodoSession` object. `cmd()`, `put()`, and
`dodo_put()` return a `DodoResult` object. `dodo_data()` returns a
tibble/data frame read via
[`haven::read_dta()`](https://haven.tidyverse.org/reference/read_dta.html),
or `NULL` if no dataset is loaded. `dodo_close()` returns `session`
invisibly.

## Details

Accessing `session$data` or `res$data` snapshots the active dataset by
running `quietly save "<snapshot>.dta", replace` inside the Dodo REPL
using an absolute path inside `workdir` and reading it back via
[`haven::read_dta()`](https://haven.tidyverse.org/reference/read_dta.html).
Note that `save` clears Dodo's dirty flag (`data_changed`). Accessing
`res$data` after subsequent commands have run or after the session is
closed raises an error rather than returning stale data or respawning a
process.

## Examples

``` r
if (FALSE) { # \dontrun{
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
res$data

s$put(data.frame(a = 1:3, b = c("x", "y", "z")))
s$data
s$close()
} # }
```
