# Run Dodo non-interactively

Execute Stata `.do` scripts, inline code strings, or oracle fixture
directories using `dodo run` via
[`processx::run()`](http://processx.r-lib.org/reference/run.md).

## Usage

``` r
run_dodo(
  script,
  workdir,
  ignore_cd = TRUE,
  username = NULL,
  quiet = TRUE,
  extra_args = character()
)

run_oracle_case(
  case_dir,
  ignore_cd = TRUE,
  username = NULL,
  quiet = TRUE
)

run_do_string(
  code,
  input_df = NULL,
  input_name = "input.dta",
  ignore_cd = TRUE,
  username = "dodo",
  quiet = TRUE
)
```

## Arguments

- script:

  Path to a `.do` file.

- workdir:

  Working directory passed to `dodo run --workdir`.

- ignore_cd:

  Logical; pass `--ignore-cd` when `TRUE`.

- username:

  Optional string passed to `--username`.

- quiet:

  Logical; pass `--quiet` when `TRUE`.

- extra_args:

  Additional command-line arguments passed to `dodo run`.

- case_dir:

  Fixture directory containing `input.do` and optional `input.dta`.

- code:

  Character vector of Stata commands to write to a temporary `test.do`.

- input_df:

  Optional data frame written to `input_name` via
  [`haven::write_dta()`](https://haven.tidyverse.org/reference/read_dta.html).

- input_name:

  Relative file name for seeding `input_df`.

## Value

A list with elements `status` (integer), `output` (combined string),
`lines` (character vector), `stdout`, and `stderr`. `run_oracle_case()`
and `run_do_string()` also include `workdir`, which the caller is
responsible for removing when no longer needed.

## Examples

``` r
if (FALSE) { # \dontrun{
df <- data.frame(id = 1:3, x = c(10, 20, 30))
res <- run_do_string(
  "use input.dta, clear\nsummarize x\nsave out.dta, replace",
  input_df = df
)
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
res$status
expect_dta_matches_df(file.path(res$workdir, "out.dta"), df)
} # }
```
