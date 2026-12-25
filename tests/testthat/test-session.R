test_that("session$cmd() runs commands and exposes structured output and data", {
  session <- dodo_session(workdir = tempfile("rhea-session-"))
  on.exit(dodo_close(session), add = TRUE)

  res <- session$cmd("clear\nset obs 5\ngen x = _n\nsummarize x")
  expect_true(S7::S7_inherits(res, DodoResult))
  expect_true(res$ok)
  expect_equal(res$error, "")
  expect_match(res$text, "Variable")
  expect_false(any(grepl("^dodo>", res$output)))
  expect_equal(nrow(res$data), 5L)
  expect_equal(as.numeric(res$data$x), 1:5)
})

test_that("session state persists between commands and errors are captured", {
  session <- dodo_session(workdir = tempfile("rhea-session-"))
  on.exit(dodo_close(session), add = TRUE)

  session$cmd("clear\nset obs 3\ngen x = _n")
  session$cmd("gen y = x * 2")

  res <- session$cmd("summarize y")
  expect_true(res$ok)
  expect_equal(as.numeric(res$data$y), c(2, 4, 6))

  bad <- session$cmd("notacommand")
  expect_false(bad$ok)
  expect_match(bad$error, "notacommand")

  # Session remains usable after an error.
  after <- session$cmd("display 1 + 1")
  expect_true(after$ok)
  expect_match(after$text, "2")
  expect_true(is.character(session$history))
})

test_that("dodo_put() loads an R data frame into the session", {
  session <- dodo_session(workdir = tempfile("rhea-session-"))
  on.exit(dodo_close(session), add = TRUE)

  res <- dodo_put(session, data.frame(a = c(1, 2), b = c("x", "y")))
  expect_true(res$ok)
  df <- session$data
  expect_equal(nrow(df), 2L)
  expect_equal(as.numeric(df$a), c(1, 2))
  expect_equal(as.character(df$b), c("x", "y"))
})
