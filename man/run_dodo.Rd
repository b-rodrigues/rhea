\name{run_dodo}
\alias{run_dodo}
\alias{run_do_string}
\alias{run_oracle_case}
\title{Run Dodo non-interactively}
\description{
Execute Stata \code{.do} scripts, inline code strings, or oracle fixture
directories using \code{dodo run} via \code{processx::run()}.
}
\usage{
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
}
\arguments{
\item{script}{Path to a \code{.do} file.}
\item{workdir}{Working directory passed to \code{dodo run --workdir}.}
\item{ignore_cd}{Logical; pass \code{--ignore-cd} when \code{TRUE}.}
\item{username}{Optional string passed to \code{--username}.}
\item{quiet}{Logical; pass \code{--quiet} when \code{TRUE}.}
\item{extra_args}{Additional command-line arguments passed to \code{dodo run}.}
\item{case_dir}{Fixture directory containing \code{input.do} and optional \code{input.dta}.}
\item{code}{Character vector of Stata commands to write to a temporary \code{test.do}.}
\item{input_df}{Optional data frame written to \code{input_name} via \code{haven::write_dta()}.}
\item{input_name}{Relative file name for seeding \code{input_df}.}
}
\value{
A list with elements \code{status} (integer), \code{output} (combined string),
\code{lines} (character vector), \code{stdout}, and \code{stderr}.
\code{run_oracle_case()} and \code{run_do_string()} also include \code{workdir},
which the caller is responsible for removing when no longer needed.
}
\examples{
\dontrun{
df <- data.frame(id = 1:3, x = c(10, 20, 30))
res <- run_do_string(
  "use input.dta, clear\nsummarize x\nsave out.dta, replace",
  input_df = df
)
on.exit(unlink(res$workdir, recursive = TRUE), add = TRUE)
res$status
expect_dta_matches_df(file.path(res$workdir, "out.dta"), df)
}
}
