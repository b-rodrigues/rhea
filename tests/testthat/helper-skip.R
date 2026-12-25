skip_if_no_dodo <- function() {
  env_bin <- Sys.getenv("DODO_BIN", unset = "")
  if (nzchar(env_bin) && file.exists(env_bin)) {
    return(invisible(TRUE))
  }
  if (nzchar(Sys.which("dodo"))) {
    return(invisible(TRUE))
  }
  testthat::skip("dodo binary is not available")
}
