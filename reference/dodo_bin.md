# Locate the Dodo repository root and executable

Helpers for finding the Dodo workspace root (by searching upward for
`Cargo.toml`) and locating the `dodo` binary.

## Usage

``` r
repo_root()

dodo_bin()
```

## Value

A normalized character path string. `dodo_bin()` checks `DODO_BIN`, then
`PATH`, then `target/debug/dodo` and `target/release/dodo` under
`repo_root()`.

## Examples

``` r
if (FALSE) { # \dontrun{
# Point to an explicit binary
Sys.setenv(DODO_BIN = "/path/to/dodo")
dodo_bin()

# Find the nearest Cargo workspace root
repo_root()
} # }
```
