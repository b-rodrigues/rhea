# Reusable helpers for comparing Dodo outputs against Stata ground truth using
# R + haven (ReadStat) + testthat.

#' Locate the Dodo repository root
#'
#' Walks upward from the current working directory until `Cargo.toml` is found.
#'
#' @return A normalized character path to the repository root.
#' @rdname dodo_bin
#' @export
repo_root <- function() {
  # Walk upward from current working directory until Cargo.toml is found.
  dir <- normalizePath(getwd(), mustWork = TRUE)
  repeat {
    if (file.exists(file.path(dir, "Cargo.toml"))) {
      return(dir)
    }
    parent <- dirname(dir)
    if (identical(parent, dir)) {
      stop("Could not locate repository root (Cargo.toml not found).")
    }
    dir <- parent
  }
}

#' Locate the Dodo executable
#'
#' Checks `DODO_BIN`, then `dodo` on `PATH`, then `target/debug/dodo` and
#' `target/release/dodo` under [repo_root()].
#'
#' @return A normalized character path to the `dodo` executable.
#' @export
dodo_bin <- function() {
  env_bin <- Sys.getenv("DODO_BIN", unset = "")
  if (nzchar(env_bin)) {
    if (!file.exists(env_bin)) {
      stop("DODO_BIN points to a missing file: ", env_bin)
    }
    return(normalizePath(env_bin, mustWork = TRUE))
  }

  on_path <- Sys.which("dodo")
  if (nzchar(on_path)) {
    return(unname(on_path))
  }

  root <- tryCatch(repo_root(), error = function(e) NULL)
  if (!is.null(root)) {
    candidates <- c(
      file.path(root, "target", "debug", "dodo"),
      file.path(root, "target", "release", "dodo")
    )
    for (path in candidates) {
      if (file.exists(path)) {
        return(normalizePath(path, mustWork = TRUE))
      }
    }
  }

  stop(
    "dodo binary not found. Build it first with `cargo build -p dodo` ",
    "or set the DODO_BIN environment variable."
  )
}

#' Run Dodo non-interactively on a `.do` file
#'
#' Executes `dodo run` via `processx::run()`.
#'
#' @param script Path to a `.do` file.
#' @param workdir Working directory passed to `dodo run --workdir`.
#' @param ignore_cd Logical; pass `--ignore-cd` when `TRUE`.
#' @param username Optional string passed to `--username`.
#' @param quiet Logical; pass `--quiet` when `TRUE`.
#' @param extra_args Additional command-line arguments passed to `dodo run`.
#' @return A list with `status`, `output`, `lines`, `stdout`, and `stderr`.
#' @export
run_dodo <- function(script,
                     workdir,
                     ignore_cd = TRUE,
                     username = NULL,
                     quiet = TRUE,
                     extra_args = character()) {
  bin <- dodo_bin()
  script_path <- normalizePath(script, mustWork = TRUE)
  workdir_path <- normalizePath(workdir, mustWork = TRUE)
  args <- c("run", script_path, "--workdir", workdir_path)
  if (isTRUE(ignore_cd)) {
    args <- c(args, "--ignore-cd")
  }
  if (!is.null(username)) {
    if (!is.character(username) || length(username) != 1L || is.na(username)) {
      stop("`username` must be NULL or a single non-NA character string.", call. = FALSE)
    }
    args <- c(args, "--username", username)
  }
  if (isTRUE(quiet)) {
    args <- c(args, "--quiet")
  }
  if (length(extra_args)) {
    args <- c(args, as.character(extra_args))
  }

  res <- processx::run(bin, args = args, error_on_status = FALSE)
  split_lines <- function(txt) {
    if (!nzchar(txt)) {
      return(character())
    }
    strsplit(sub("\r?\n$", "", txt), "\r?\n", perl = TRUE)[[1]]
  }
  stdout_lines <- split_lines(res$stdout)
  stderr_lines <- split_lines(res$stderr)
  all_lines <- c(stdout_lines, stderr_lines)

  list(
    status = as.integer(res$status),
    output = paste(all_lines, collapse = "\n"),
    lines = all_lines,
    stdout = res$stdout,
    stderr = res$stderr
  )
}

#' Run a command-level oracle fixture directory in an isolated temp workdir
#'
#' @param case_dir Fixture directory containing `input.do` and optional `input.dta`.
#' @param ignore_cd Logical; pass `--ignore-cd` when `TRUE`.
#' @param username Optional string passed to `--username`.
#' @param quiet Logical; pass `--quiet` when `TRUE`.
#' @return A list from [run_dodo()] plus `workdir` (caller must clean up).
#' @rdname run_dodo
#' @export
run_oracle_case <- function(case_dir,
                            ignore_cd = TRUE,
                            username = NULL,
                            quiet = TRUE) {
  case_dir <- normalizePath(case_dir, mustWork = TRUE)
  input_do <- file.path(case_dir, "input.do")
  if (!file.exists(input_do)) {
    stop("Oracle case is missing input.do: ", input_do)
  }

  workdir <- tempfile("dodo-oracle-")
  if (!dir.create(workdir, recursive = TRUE, showWarnings = FALSE)) {
    stop("Could not create temporary workdir: ", workdir)
  }

  input_dta <- file.path(case_dir, "input.dta")
  if (file.exists(input_dta)) {
    if (!file.copy(input_dta, file.path(workdir, "input.dta"))) {
      unlink(workdir, recursive = TRUE)
      stop("Failed to copy input.dta to temporary workdir: ", input_dta)
    }
  }

  res <- run_dodo(
    script = input_do,
    workdir = workdir,
    ignore_cd = ignore_cd,
    username = username,
    quiet = quiet
  )
  res$workdir <- workdir
  res
}

#' Run an inline Stata `.do` script in a fresh temp workdir
#'
#' @param code Character vector of Stata commands.
#' @param input_df Optional data frame written to `input_name` via `haven::write_dta()`.
#' @param input_name Relative file name for seeding `input_df`.
#' @param ignore_cd Logical; pass `--ignore-cd` when `TRUE`.
#' @param username Optional string passed to `--username`.
#' @param quiet Logical; pass `--quiet` when `TRUE`.
#' @return A list from [run_dodo()] plus `workdir` (caller must clean up).
#' @rdname run_dodo
#' @export
run_do_string <- function(code,
                          input_df = NULL,
                          input_name = "input.dta",
                          ignore_cd = TRUE,
                          username = "dodo",
                          quiet = TRUE) {
  if (!is.character(code)) {
    stop("`code` must be a character vector.", call. = FALSE)
  }
  workdir <- tempfile("dodo-test-")
  if (!dir.create(workdir, recursive = TRUE, showWarnings = FALSE)) {
    stop("Could not create temporary workdir: ", workdir)
  }

  if (!is.null(input_df)) {
    input_path <- file.path(workdir, input_name)
    parent <- dirname(input_path)
    if (!dir.exists(parent) && !dir.create(parent, recursive = TRUE, showWarnings = FALSE)) {
      unlink(workdir, recursive = TRUE)
      stop("Could not create directory for input_name: ", parent)
    }
    haven::write_dta(as.data.frame(input_df), input_path)
  }

  script_path <- file.path(workdir, "test.do")
  writeLines(code, script_path)

  res <- run_dodo(
    script = script_path,
    workdir = workdir,
    ignore_cd = ignore_cd,
    username = username,
    quiet = quiet
  )
  res$workdir <- workdir
  res
}

#' Compare a `.dta` file against an expected R data frame
#'
#' @param actual_path Path to the actual `.dta` file.
#' @param expected_df Expected R data frame written to a temporary `.dta` file.
#' @param tolerance Numeric comparison tolerance; `0` requires exact equality.
#' @param check_labels Logical; compare dataset, variable, and value labels.
#' @param check_formats Logical; compare Stata display formats.
#' @return Character vector of differences, invisibly.
#' @rdname compare_dta
#' @export
expect_dta_matches_df <- function(actual_path,
                                  expected_df,
                                  tolerance = 0,
                                  check_labels = TRUE,
                                  check_formats = FALSE) {
  expected_path <- tempfile(fileext = ".dta")
  on.exit(unlink(expected_path), add = TRUE)
  haven::write_dta(expected_df, expected_path)
  expect_dta_equal(
    actual_path = actual_path,
    expected_path = expected_path,
    tolerance = tolerance,
    check_labels = check_labels,
    check_formats = check_formats
  )
}

#' Compare two `.dta` files read via `haven` (ReadStat)
#'
#' @param actual_path Path to the actual `.dta` file.
#' @param expected_path Path to the expected `.dta` file.
#' @param tolerance Numeric comparison tolerance; `0` requires exact equality.
#' @param check_labels Logical; compare dataset, variable, and value labels.
#' @param check_formats Logical; compare Stata display formats.
#' @return A character vector of differences (empty when identical).
#' @export
compare_dta <- function(actual_path,
                        expected_path,
                        tolerance = 0,
                        check_labels = TRUE,
                        check_formats = TRUE) {
  actual <- haven::read_dta(actual_path)
  expected <- haven::read_dta(expected_path)
  diffs <- character()

  if (!identical(dim(actual), dim(expected))) {
    diffs <- c(
      diffs,
      sprintf(
        "Dataset dimensions differ: actual (%d x %d) vs expected (%d x %d)",
        nrow(actual), ncol(actual), nrow(expected), ncol(expected)
      )
    )
  }

  if (!identical(names(actual), names(expected))) {
    diffs <- c(
      diffs,
      sprintf(
        "Variable names or order differ: actual [%s] vs expected [%s]",
        paste(names(actual), collapse = ", "),
        paste(names(expected), collapse = ", ")
      )
    )
    return(diffs)
  }

  if (isTRUE(check_labels)) {
    a_lab <- attr(actual, "label", exact = TRUE)
    e_lab <- attr(expected, "label", exact = TRUE)
    if (!identical(a_lab, e_lab)) {
      diffs <- c(
        diffs,
        sprintf("Dataset label differs: actual %s vs expected %s", deparse1(a_lab), deparse1(e_lab))
      )
    }
  }

  if (nrow(actual) != nrow(expected)) {
    return(diffs)
  }

  for (col_name in names(expected)) {
    a_col <- actual[[col_name]]
    e_col <- expected[[col_name]]

    if (isTRUE(check_labels)) {
      a_vlab <- attr(a_col, "label", exact = TRUE)
      e_vlab <- attr(e_col, "label", exact = TRUE)
      if (!identical(a_vlab, e_vlab)) {
        diffs <- c(
          diffs,
          sprintf(
            "Variable label differs for '%s': actual %s vs expected %s",
            col_name, deparse1(a_vlab), deparse1(e_vlab)
          )
        )
      }

      a_vallab <- attr(a_col, "labels", exact = TRUE)
      e_vallab <- attr(e_col, "labels", exact = TRUE)
      if (!identical(a_vallab, e_vallab)) {
        diffs <- c(
          diffs,
          sprintf(
            "Value labels differ for '%s': actual %s vs expected %s",
            col_name, deparse1(a_vallab), deparse1(e_vallab)
          )
        )
      }
    }

    if (isTRUE(check_formats)) {
      a_fmt <- attr(a_col, "format.stata", exact = TRUE)
      e_fmt <- attr(e_col, "format.stata", exact = TRUE)
      if (!identical(a_fmt, e_fmt)) {
        diffs <- c(
          diffs,
          sprintf(
            "Stata display format differs for '%s': actual %s vs expected %s",
            col_name, deparse1(a_fmt), deparse1(e_fmt)
          )
        )
      }
    }

    # Strip haven_labelled class to compare underlying values + tagged NAs cleanly.
    a_raw <- haven::zap_labels(a_col)
    e_raw <- haven::zap_labels(e_col)

    if (!identical(is.na(a_raw), is.na(e_raw))) {
      diffs <- c(diffs, sprintf("Missing value positions differ for '%s'", col_name))
      next
    }

    a_num <- is.numeric(a_raw)
    e_num <- is.numeric(e_raw)
    if (a_num != e_num) {
      diffs <- c(
        diffs,
        sprintf(
          "Column types differ for '%s': actual %s vs expected %s",
          col_name, typeof(a_raw), typeof(e_raw)
        )
      )
      next
    }

    if (e_num) {
      if (!identical(haven::na_tag(a_raw), haven::na_tag(e_raw))) {
        diffs <- c(diffs, sprintf("Extended missing value tags (.a..z) differ for '%s'", col_name))
      }
    }

    non_na <- !is.na(e_raw)
    if (e_num) {
      a_vals <- as.numeric(a_raw[non_na])
      e_vals <- as.numeric(e_raw[non_na])
      if (tolerance == 0) {
        if (!identical(a_vals, e_vals)) {
          max_diff <- max(abs(a_vals - e_vals))
          diffs <- c(
            diffs,
            sprintf("Numeric values differ (exact) for '%s' (max abs diff = %g)", col_name, max_diff)
          )
        }
      } else {
        cmp <- all.equal(a_vals, e_vals, tolerance = tolerance)
        if (!isTRUE(cmp)) {
          diffs <- c(
            diffs,
            sprintf(
              "Numeric values differ beyond tolerance %g for '%s': %s",
              tolerance, col_name, paste(cmp, collapse = "; ")
            )
          )
        }
      }
    } else if (!identical(as.character(a_raw[non_na]), as.character(e_raw[non_na]))) {
      diffs <- c(diffs, sprintf("String/non-numeric values differ for '%s'", col_name))
    }
  }

  diffs
}

#' Testthat expectation wrapper around [compare_dta()]
#'
#' @param actual_path Path to the actual `.dta` file.
#' @param expected_path Path to the expected `.dta` file.
#' @param tolerance Numeric comparison tolerance; `0` requires exact equality.
#' @param check_labels Logical; compare dataset, variable, and value labels.
#' @param check_formats Logical; compare Stata display formats.
#' @return Character vector of differences, invisibly.
#' @rdname compare_dta
#' @export
expect_dta_equal <- function(actual_path,
                             expected_path,
                             tolerance = 0,
                             check_labels = TRUE,
                             check_formats = TRUE) {
  diffs <- compare_dta(
    actual_path = actual_path,
    expected_path = expected_path,
    tolerance = tolerance,
    check_labels = check_labels,
    check_formats = check_formats
  )
  testthat::expect(
    length(diffs) == 0L,
    paste(c("DTA datasets differ:", paste0("  - ", diffs)), collapse = "\n")
  )
  invisible(diffs)
}

#' Compare two JSON result files
#'
#' @param actual_path Path to the actual JSON file.
#' @param expected_path Path to the expected JSON file.
#' @param tolerance Numeric comparison tolerance; `0` requires exact equality.
#' @return The `testthat` expectation result.
#' @rdname compare_dta
#' @export
expect_results_json_equal <- function(actual_path, expected_path, tolerance = 0) {
  actual <- jsonlite::fromJSON(actual_path, simplifyVector = TRUE)
  expected <- jsonlite::fromJSON(expected_path, simplifyVector = TRUE)
  if (tolerance == 0) {
    testthat::expect_identical(actual, expected)
  } else {
    testthat::expect_equal(actual, expected, tolerance = tolerance)
  }
}
