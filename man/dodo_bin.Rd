\name{dodo_bin}
\alias{dodo_bin}
\alias{repo_root}
\title{Locate the Dodo repository root and executable}
\description{
Helpers for finding the Dodo workspace root (by searching upward for
\code{Cargo.toml}) and locating the \code{dodo} binary.
}
\usage{
repo_root()

dodo_bin()
}
\value{
A normalized character path string. \code{dodo_bin()} checks \code{DODO_BIN},
then \code{PATH}, then \code{target/debug/dodo} and \code{target/release/dodo}
under \code{repo_root()}.
}
\examples{
\dontrun{
# Point to an explicit binary
Sys.setenv(DODO_BIN = "/path/to/dodo")
dodo_bin()

# Find the nearest Cargo workspace root
repo_root()
}
}
