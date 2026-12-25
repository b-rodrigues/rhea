# S7-based session interface for driving the Dodo Stata runtime from R.

DodoSession <- S7::new_class(
  "DodoSession",
  properties = list(
    workdir = S7::class_character,
    binary = S7::class_character,
    timeout = S7::class_numeric,
    state = S7::class_environment
  )
)

DodoResult <- S7::new_class(
  "DodoResult",
  properties = list(
    command = S7::class_character,
    output = S7::class_character,
    text = S7::class_character,
    ok = S7::class_logical,
    error = S7::class_character,
    state = S7::class_environment
  )
)

cmd <- S7::new_generic("cmd", "session")
put <- S7::new_generic("put", "session")
dodo_data <- S7::new_generic("dodo_data", "session")

# Start a persistent Dodo REPL process for a session.
session_process <- function(state) {
  p <- state$process
  if (!is.null(p) && isTRUE(p$is_alive())) {
    return(p)
  }

  p <- processx::process$new(
    state$binary,
    args = c("repl", "--workdir", state$workdir),
    stdin = "|",
    stdout = "|",
    stderr = "|",
    wd = state$workdir,
    cleanup = TRUE
  )
  state$process <- p

  # Drain the startup banner, stopping once the final banner line appears so
  # the partial prompt that follows stays buffered for the first command.
  deadline <- Sys.time() + 5
  repeat {
    p$poll_io(50)
    lines <- p$read_output_lines()
    if (length(lines) && any(grepl("Ctrl-D to quit", lines, fixed = TRUE))) {
      break
    }
    if (Sys.time() > deadline || !isTRUE(p$is_alive())) {
      break
    }
  }
  # Discard any remaining complete banner lines.
  p$poll_io(10)
  invisible(p$read_output_lines())
  invisible(p$read_error_lines())
  p
}

strip_prompts <- function(lines) {
  sub("^(?:(?:dodo> |\\.\\.\\.\\.> )+)", "", lines, perl = TRUE)
}

# Send one command to the REPL and wait for a unique sentinel printed by Dodo.
session_send <- function(state, command, timeout = state$timeout) {
  p <- session_process(state)
  state$counter <- state$counter + 1L
  marker <- sprintf("__RHEA_DONE_%d_%d__", Sys.getpid(), state$counter)
  payload <- paste0(
    command,
    if (!grepl("\n$", command)) "\n" else "",
    sprintf('display "%s"\n', marker)
  )
  p$write_input(payload)

  raw <- character()
  err <- character()
  found <- FALSE
  deadline <- Sys.time() + timeout
  repeat {
    if (!isTRUE(p$is_alive())) {
      stop("Dodo REPL process exited unexpectedly.", call. = FALSE)
    }
    remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (remaining <= 0) {
      p$kill()
      state$process <- NULL
      stop("Timed out waiting for Dodo command.", call. = FALSE)
    }
    p$poll_io(min(100, max(1, remaining * 1000)))
    out <- p$read_output_lines()
    if (length(out)) {
      raw <- c(raw, out)
      if (any(grepl(marker, raw, fixed = TRUE))) {
        found <- TRUE
        break
      }
    }
    err <- c(err, p$read_error_lines())
  }
  if (!found) {
    stop("Lost Dodo REPL sentinel.", call. = FALSE)
  }

  # Give stderr a moment to flush before collecting it.
  p$poll_io(25)
  err <- c(err, p$read_error_lines())

  # Keep only output that precedes (or shares a line before) the sentinel.
  marker_line <- which(grepl(marker, raw, fixed = TRUE))[1]
  before <- raw[seq_len(marker_line - 1L)]
  current <- raw[marker_line]
  prefix <- substr(current, 1L, regexpr(marker, current, fixed = TRUE) - 1L)
  prefix <- strip_prompts(prefix)
  prefix <- trimws(prefix)
  if (nzchar(prefix)) {
    before <- c(before, prefix)
  }

  before <- strip_prompts(before)
  # Remove prompt-only lines accumulated between commands.
  before <- before[nzchar(before) | grepl("[^[:space:]]", before)]

  while (length(before) && !nzchar(trimws(before[1]))) {
    before <- before[-1]
  }
  while (length(before) && !nzchar(trimws(before[length(before)]))) {
    before <- before[-length(before)]
  }

  list(output = before, error = err)
}

snapshot_dataset <- function(state) {
  state$counter <- state$counter + 1L
  fname <- sprintf("__rhea_snapshot_%d_%d.dta", Sys.getpid(), state$counter)
  path <- file.path(state$workdir, fname)
  res <- tryCatch(
    session_send(state, sprintf('quietly save "%s", replace', fname)),
    error = function(e) NULL
  )
  if (is.null(res) || !file.exists(path)) {
    return(NULL)
  }
  on.exit(unlink(path), add = TRUE)
  haven::read_dta(path)
}

S7::method(cmd, DodoSession) <- function(session, command, ...) {
  if (!is.character(command) || length(command) != 1L) {
    stop("`command` must be a single character string.", call. = FALSE)
  }
  state <- session@state
  state$history <- c(state$history, command)
  res <- session_send(state, command)
  ok <- length(res$error) == 0L
  err <- if (ok) "" else paste(res$error, collapse = "\n")

  DodoResult(
    command = command,
    output = res$output,
    text = paste(res$output, collapse = "\n"),
    ok = ok,
    error = err,
    state = state
  )
}

S7::method(dodo_data, DodoSession) <- function(session) {
  snapshot_dataset(session@state)
}

S7::method(`$`, DodoSession) <- function(x, name) {
  if (name == "cmd") {
    return(function(command) cmd(x, command))
  }
  if (name == "put") {
    return(function(data, name = "rhea_data.dta") put(x, data, name))
  }
  if (name == "data") {
    return(dodo_data(x))
  }
  if (name == "close") {
    return(function() dodo_close(x))
  }
  if (name == "history") {
    return(x@state$history)
  }
  if (name %in% c("workdir", "binary", "timeout", "state")) {
    return(S7::prop(x, name))
  }
  stop("Unknown DodoSession member: ", name, call. = FALSE)
}

S7::method(`$`, DodoResult) <- function(x, name) {
  if (name == "data") {
    return(snapshot_dataset(x@state))
  }
  if (name %in% c("command", "output", "text", "ok", "error", "state")) {
    return(S7::prop(x, name))
  }
  stop("Unknown DodoResult member: ", name, call. = FALSE)
}

S7::method(print, DodoSession) <- function(x, ...) {
  cat("<DodoSession>\n")
  cat("  workdir: ", x@workdir, "\n", sep = "")
  cat("  binary:  ", x@binary, "\n", sep = "")
  invisible(x)
}

S7::method(print, DodoResult) <- function(x, ...) {
  cat("<DodoResult>", if (isTRUE(x@ok)) "ok" else "error", "\n")
  cat("  command: ", x@command, "\n", sep = "")
  if (!isTRUE(x@ok)) {
    cat("  error:   ", x@error, "\n", sep = "")
  }
  if (length(x@output)) {
    cat("  output:\n")
    cat(paste0("    ", x@output), sep = "\n")
    cat("\n")
  }
  invisible(x)
}

#' Start a persistent Dodo session
#'
#' @param workdir Working directory for the Dodo session.
#' @param binary Path to the `dodo` executable. Defaults to `DODO_BIN`, then
#'   `dodo` on `PATH`, then the workspace build directories.
#' @param timeout Seconds to wait for each command.
#' @return A `DodoSession` S7 object. Call `session$cmd("...")` to run commands,
#'   `session$data` to read the current dataset, and `session$close()` to stop.
#' @export
dodo_session <- function(workdir = tempdir(), binary = NULL, timeout = 60) {
  if (is.null(binary)) {
    binary <- dodo_bin()
  }
  if (!file.exists(binary)) {
    stop("Dodo binary not found: ", binary, call. = FALSE)
  }
  binary <- normalizePath(binary, mustWork = TRUE)
  dir.create(workdir, recursive = TRUE, showWarnings = FALSE)
  workdir <- normalizePath(workdir, mustWork = TRUE)

  state <- new.env(parent = emptyenv())
  state$workdir <- workdir
  state$binary <- binary
  state$timeout <- as.numeric(timeout)
  state$process <- NULL
  state$history <- character()
  state$counter <- 0L
  reg.finalizer(state, function(e) {
    p <- e$process
    if (!is.null(p) && isTRUE(p$is_alive())) {
      try(p$kill(), silent = TRUE)
    }
  })

  DodoSession(
    workdir = workdir,
    binary = binary,
    timeout = as.numeric(timeout),
    state = state
  )
}

#' Close a Dodo session
#'
#' @param session A `DodoSession` object.
#' @return The session, invisibly.
#' @export
dodo_close <- function(session) {
  state <- session@state
  p <- state$process
  if (!is.null(p) && isTRUE(p$is_alive())) {
    p$kill()
  }
  state$process <- NULL
  invisible(session)
}

S7::method(put, DodoSession) <- function(session, data, name = "rhea_data.dta") {
  path <- file.path(session@workdir, name)
  haven::write_dta(as.data.frame(data), path)
  session$cmd(sprintf('use "%s", clear', name))
}

#' Load an R data frame into a Dodo session
#'
#' @param session A `DodoSession` object.
#' @param data A data frame.
#' @param name File name (relative to the session workdir) used to transfer the
#'   data.
#' @return A `DodoResult` from loading the data.
#' @export
dodo_put <- function(session, data, name = "rhea_data.dta") {
  put(session, data, name)
}
