\name{compare_dta}
\alias{compare_dta}
\alias{expect_dta_equal}
\alias{expect_dta_matches_df}
\alias{expect_results_json_equal}
\title{Compare Stata DTA and JSON outputs}
\description{
Utilities and \code{testthat} expectations for comparing \code{.dta} files
(via \code{haven::read_dta()}) and JSON result files (via \code{jsonlite::fromJSON()}).
}
\usage{
compare_dta(
  actual_path,
  expected_path,
  tolerance = 0,
  check_labels = TRUE,
  check_formats = TRUE
)

expect_dta_equal(
  actual_path,
  expected_path,
  tolerance = 0,
  check_labels = TRUE,
  check_formats = TRUE
)

expect_dta_matches_df(
  actual_path,
  expected_df,
  tolerance = 0,
  check_labels = TRUE,
  check_formats = FALSE
)

expect_results_json_equal(actual_path, expected_path, tolerance = 0)
}
\arguments{
\item{actual_path}{Path to the actual \code{.dta} or JSON file.}
\item{expected_path}{Path to the expected \code{.dta} or JSON file.}
\item{expected_df}{Expected R data frame written to a temporary \code{.dta} file.}
\item{tolerance}{Numeric comparison tolerance; \code{0} requires exact equality.}
\item{check_labels}{Logical; compare dataset, variable, and value labels.}
\item{check_formats}{Logical; compare Stata display formats.}
}
\value{
\code{compare_dta()} returns a character vector of differences (empty when
identical). \code{expect_dta_equal()} and \code{expect_dta_matches_df()} return
that vector invisibly after asserting equality. \code{expect_results_json_equal()}
returns the \code{testthat} expectation result.
}
\examples{
df <- data.frame(id = 1:3, value = c(1.5, 2.5, 3.5))
p1 <- tempfile(fileext = ".dta")
p2 <- tempfile(fileext = ".dta")
haven::write_dta(df, p1)
haven::write_dta(df, p2)

compare_dta(p1, p2)
expect_dta_equal(p1, p2)
expect_dta_matches_df(p1, df)

unlink(c(p1, p2))

a <- tempfile(fileext = ".json")
b <- tempfile(fileext = ".json")
jsonlite::write_json(list(value = 1, name = "a"), a, auto_unbox = TRUE)
jsonlite::write_json(list(value = 1, name = "a"), b, auto_unbox = TRUE)
expect_results_json_equal(a, b)
unlink(c(a, b))
}
