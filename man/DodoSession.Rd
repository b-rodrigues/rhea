\name{DodoSession}
\alias{DodoSession}
\alias{DodoResult}
\alias{dodo_session}
\alias{dodo_close}
\alias{dodo_data}
\alias{dodo_put}
\alias{cmd}
\alias{put}
\title{Persistent S7 session interface for the Dodo Stata runtime}
\description{
Start and manage a persistent Dodo REPL process from R using S7 classes
(\code{DodoSession} and \code{DodoResult}) and helper generics/functions.
}
\usage{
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
}
\arguments{
\item{workdir}{Working directory for the Dodo session.}
\item{binary}{Path to the \code{dodo} executable. Defaults to \code{DODO_BIN},
then \code{dodo} on \code{PATH}, then workspace build directories.}
\item{timeout}{Seconds to wait for startup and each command (positive finite number).}
\item{session}{A \code{DodoSession} object.}
\item{data}{A data frame (or object coercible via \code{as.data.frame()}) to load into Dodo.}
\item{name}{File name (relative to \code{workdir}, or absolute) used to transfer the data.}
\item{...}{Arguments passed to methods (e.g., \code{command} for \code{cmd()},
\code{data} and optional \code{name} for \code{put()}).}
\item{command}{Command string executed in the session.}
\item{output}{Character vector of captured output lines.}
\item{text}{Single string formed by collapsing \code{output} with newlines.}
\item{ok}{Logical indicating whether stderr was empty.}
\item{error}{Captured stderr text when \code{ok} is \code{FALSE}.}
\item{state}{Internal session environment.}
\item{version}{Integer session command counter at the time the result was created.}
}
\value{
\code{dodo_session()} returns a \code{DodoSession} object.
\code{cmd()}, \code{put()}, and \code{dodo_put()} return a \code{DodoResult} object.
\code{dodo_data()} returns a tibble/data frame read via \code{haven::read_dta()},
or \code{NULL} if no dataset is loaded.
\code{dodo_close()} returns \code{session} invisibly.
}
\details{
Accessing \code{session$data} or \code{res$data} snapshots the active dataset by
running \code{quietly save "<snapshot>.dta", replace} inside the Dodo REPL using
an absolute path inside \code{workdir} and reading it back via
\code{haven::read_dta()}. Note that \code{save} clears Dodo's dirty flag
(\code{data_changed}). Accessing \code{res$data} after subsequent commands have
run or after the session is closed raises an error rather than returning stale
data or respawning a process.
}
\examples{
\dontrun{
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
}
}
