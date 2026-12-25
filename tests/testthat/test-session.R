new_test_session <- function() {
  skip_if_no_dodo()
  dodo_session(workdir = tempfile("rhea-session-"))
}

test_that("dodo_session() validates inputs and prints useful metadata", {
  expect_error(dodo_session(binary = tempfile("missing-dodo-")),
               "Dodo binary not found")
  expect_error(dodo_session(binary = NA_character_), "single non-empty")

  skip_if_no_dodo()
  expect_error(dodo_session(timeout = 0), "positive finite")
  expect_error(dodo_session(timeout = NA_real_), "positive finite")
  expect_error(dodo_session(workdir = NA_character_), "single non-empty")

  session <- dodo_session(workdir = tempfile("rhea-session-"))
  on.exit(dodo_close(session), add = TRUE)
  expect_true(S7::S7_inherits(session, DodoSession))
  expect_true(file.exists(session$workdir))
  expect_true(file.exists(session$binary))
  expect_match(paste(capture.output(print(session)), collapse = "\n"),
               "<DodoSession>")
})

test_that("session$cmd() runs commands and exposes structured output and data", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)

  res <- session$cmd("clear\nset obs 5\ngen x = _n\nsummarize x")
  expect_true(S7::S7_inherits(res, DodoResult))
  expect_true(res$ok)
  expect_equal(res$error, "")
  expect_match(res$text, "Variable")
  expect_false(any(grepl("^dodo>", res$output)))
  expect_equal(as.numeric(res$data$x), 1:5)
  expect_equal(nrow(res$data), 5L)

  printed <- paste(capture.output(print(res)), collapse = "\n")
  expect_match(printed, "<DodoResult> ok")
  expect_match(printed, "summarize")
})

test_that("session state persists between commands and errors are captured", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)

  session$cmd("clear\nset obs 3\ngen x = _n")
  session$cmd("gen y = x * 2")

  res <- session$cmd("summarize y")
  expect_true(res$ok)
  expect_equal(as.numeric(res$data$y), c(2, 4, 6))

  bad <- session$cmd("notacommand")
  expect_false(bad$ok)
  expect_match(bad$error, "notacommand")
  expect_match(paste(capture.output(print(bad)), collapse = "\n"),
               "<DodoResult> error")

  # Session remains usable after an error.
  after <- session$cmd("display 1 + 1")
  expect_true(after$ok)
  expect_match(after$text, "2")
  expect_length(session$history, 5L)
  expect_equal(session$history[2], "gen y = x * 2")
})

test_that("session$cmd() rejects invalid commands", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)
  expect_error(session$cmd(1), "single non-NA character string")
  expect_error(session$cmd(NA_character_), "single non-NA character string")
  expect_error(session$cmd(c("display 1", "display 2")),
               "single non-NA character string")
})

test_that("session$data is NULL before data is loaded", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)
  expect_null(session$data)
})

test_that("session$put() and dodo_put() load R data frames into the session", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)

  df <- data.frame(
    a = c(1, 2, 3),
    b = c("x", "y", "z"),
    c = c(TRUE, FALSE, TRUE),
    stringsAsFactors = FALSE
  )
  res <- session$put(df)
  expect_true(res$ok)
  back <- session$data
  expect_equal(nrow(back), 3L)
  expect_equal(as.numeric(back$a), df$a)
  expect_equal(as.character(back$b), df$b)
  expect_equal(as.logical(back$c), df$c)

  res2 <- put(session, data.frame(v = c(10, 20)), name = "other.dta")
  expect_true(res2$ok)
  back2 <- session$data
  expect_equal(as.numeric(back2$v), c(10, 20))

  res3 <- dodo_put(session, data.frame(w = c(5, 6)))
  expect_true(res3$ok)
  expect_equal(as.numeric(session$data$w), c(5, 6))
})

test_that("dodo_close() stops the session process", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)
  r1 <- session$cmd("clear\nset obs 2\ngen x = 1")
  expect_invisible(dodo_close(session))
  expect_null(session@state$process)
  expect_error(r1$data, "session is closed")
  expect_error(session$data, "session is closed")
  expect_error(session$cmd("display 1"), "session is closed")
  expect_null(session@state$process)
})

test_that("res$data rejects stale results after subsequent commands", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)

  r1 <- session$cmd("clear\nset obs 2\ngen x = 1")
  session$cmd("replace x = 99")
  expect_error(r1$data, "subsequent commands")
  expect_equal(as.numeric(dodo_data(session)$x), c(99, 99))
})

test_that("session$data and session$put() work after cd without leaking snapshots", {
  session <- new_test_session()
  on.exit({
    dodo_close(session)
    unlink(session$workdir, recursive = TRUE)
  }, add = TRUE)

  subdir <- file.path(session$workdir, "sub")
  dir.create(subdir, recursive = TRUE)
  session$cmd("cd sub")

  rp <- session$put(data.frame(a = c(10, 20)), name = "nested/in.dta")
  expect_true(rp$ok)
  expect_equal(as.numeric(session$data$a), c(10, 20))
  expect_length(list.files(subdir, pattern = "__rhea_snapshot_"), 0L)

  expect_error(session$put(data.frame(a = 1), name = 'bad"name.dta'),
               "quotes or newlines")
})

test_that("session$cmd('exit') closes cleanly and timeouts report cleanly", {
  session <- new_test_session()
  on.exit(dodo_close(session), add = TRUE)
  re <- session$cmd("exit")
  expect_true(re$ok)
  expect_null(session@state$process)
  expect_true(isTRUE(session@state$closed))

  skip_if_no_dodo()
  short <- dodo_session(workdir = tempfile("rhea-timeout-"), timeout = 0.5)
  on.exit(dodo_close(short), add = TRUE)
  expect_error(short$cmd("if 1 {"), "Timed out waiting for Dodo command")
  expect_null(short@state$process)
})
