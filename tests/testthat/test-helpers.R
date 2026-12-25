test_that("dodo_bin() reports a missing DODO_BIN clearly", {
  old <- Sys.getenv("DODO_BIN", unset = NA)
  on.exit({
    if (is.na(old)) Sys.unsetenv("DODO_BIN") else Sys.setenv(DODO_BIN = old)
  }, add = TRUE)
  Sys.setenv(DODO_BIN = tempfile("missing-dodo-"))
  expect_error(dodo_bin(), "DODO_BIN points to a missing file")
})

test_that("compare_dta() detects identical and differing datasets", {
  df <- data.frame(
    id = 1:3,
    value = c(1.5, 2.5, 3.5),
    label = c("a", "b", "c"),
    stringsAsFactors = FALSE
  )
  p1 <- tempfile(fileext = ".dta")
  p2 <- tempfile(fileext = ".dta")
  on.exit(unlink(c(p1, p2)), add = TRUE)
  haven::write_dta(df, p1)
  haven::write_dta(df, p2)
  expect_length(compare_dta(p1, p2), 0L)
  expect_invisible(expect_dta_equal(p1, p2))

  df2 <- df
  df2$value[2] <- 9.5
  haven::write_dta(df2, p2)
  diffs <- compare_dta(p1, p2)
  expect_true(any(grepl("Numeric values differ", diffs)))

  df3 <- df
  names(df3)[1] <- "other"
  haven::write_dta(df3, p2)
  diffs3 <- compare_dta(p1, p2)
  expect_true(any(grepl("Variable names or order differ", diffs3)))
})

test_that("expect_dta_matches_df() compares a DTA file to an R data frame", {
  df <- data.frame(x = c(1, 2), y = c("a", "b"), stringsAsFactors = FALSE)
  p <- tempfile(fileext = ".dta")
  on.exit(unlink(p), add = TRUE)
  haven::write_dta(df, p)
  expect_invisible(expect_dta_matches_df(p, df))
})

test_that("expect_results_json_equal() compares JSON result files", {
  a <- tempfile(fileext = ".json")
  b <- tempfile(fileext = ".json")
  on.exit(unlink(c(a, b)), add = TRUE)
  jsonlite::write_json(list(value = 1, name = "a"), a, auto_unbox = TRUE)
  jsonlite::write_json(list(value = 1, name = "a"), b, auto_unbox = TRUE)
  expect_silent(expect_results_json_equal(a, b))

  jsonlite::write_json(list(value = 2, name = "a"), b, auto_unbox = TRUE)
  expect_failure(expect_results_json_equal(a, b))
})

test_that("run_do_string() runs inline Stata code and can seed input.dta", {
  skip_if_no_dodo()
  df <- data.frame(id = 1:3, x = c(10, 20, 30))
  res <- run_do_string(
    'use input.dta, clear\nsummarize x\nsave out.dta, replace',
    input_df = df
  )
  on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
  expect_equal(res$status, 0L)
  expect_true(file.exists(file.path(res$workdir, "out.dta")))
  out <- haven::read_dta(file.path(res$workdir, "out.dta"))
  expect_equal(as.numeric(out$x), c(10, 20, 30))
})

test_that("run_oracle_case() runs a fixture in an isolated workdir", {
  skip_if_no_dodo()
  case_dir <- tempfile("rhea-case-")
  dir.create(case_dir, recursive = TRUE)
  on.exit(unlink(case_dir, recursive = TRUE), add = TRUE)
  writeLines("use input.dta, clear\nsummarize x\nsave out.dta, replace",
             file.path(case_dir, "input.do"))
  haven::write_dta(data.frame(x = c(2, 4, 6)), file.path(case_dir, "input.dta"))

  res <- run_oracle_case(case_dir)
  on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
  expect_equal(res$status, 0L)
  expect_true(file.exists(file.path(res$workdir, "out.dta")))
  out <- haven::read_dta(file.path(res$workdir, "out.dta"))
  expect_equal(as.numeric(out$x), c(2, 4, 6))
})

test_that("compare_dta() reports type mismatches, value labels, and tolerance", {
  p1 <- tempfile(fileext = ".dta")
  p2 <- tempfile(fileext = ".dta")
  on.exit(unlink(c(p1, p2)), add = TRUE)

  haven::write_dta(data.frame(x = c(1, 2)), p1)
  haven::write_dta(data.frame(x = c("1", "2"), stringsAsFactors = FALSE), p2)
  diffs_type <- compare_dta(p1, p2)
  expect_true(any(grepl("Column types differ", diffs_type)))

  v1 <- haven::labelled(c(1, 2), labels = c(no = 1, yes = 2))
  v2 <- haven::labelled(c(1, 2), labels = c(false = 1, true = 2))
  haven::write_dta(data.frame(x = v1), p1)
  haven::write_dta(data.frame(x = v2), p2)
  diffs_lab <- compare_dta(p1, p2)
  expect_true(any(grepl("Value labels differ for 'x':", diffs_lab)))

  haven::write_dta(data.frame(x = c(1.0, 2.0)), p1)
  haven::write_dta(data.frame(x = c(1.001, 2.0)), p2)
  expect_length(compare_dta(p1, p2, tolerance = 0.01), 0L)
  expect_true(any(grepl("beyond tolerance", compare_dta(p1, p2, tolerance = 1e-4))))
})

test_that("run_do_string() handles usernames containing spaces", {
  skip_if_no_dodo()
  res <- run_do_string("display c(username)", username = "jane doe", quiet = FALSE)
  on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
  expect_equal(res$status, 0L)
  expect_match(res$stdout, "jane doe")
})
