# S7-based session interface for driving the Dodo Stata runtime from R.

#' S7 class representing a persistent Dodo REPL session
#'
#' @param workdir Working directory for the Dodo session.
#' @param binary Path to the `dodo` executable.
#' @param timeout Seconds to wait for startup and each command.
#' @param state Internal session environment.
#' @return A `DodoSession` S7 object.
#' @name DodoSession
#' @export
DodoSession <- S7::new_class(
  "DodoSession",
  package = "rhea",
  properties = list(
    workdir = S7::class_character,
    binary = S7::class_character,
    timeout = S7::class_numeric,
    state = S7::class_environment
  )
)

#' S7 class representing the result of a Dodo session command
#'
#' @param command Command string executed in the session.
#' @param output Character vector of captured output lines.
#' @param text Single string formed by collapsing `output` with newlines.
#' @param ok Logical indicating whether stderr was empty.
#' @param error Captured stderr text when `ok` is `FALSE`.
#' @param state Internal session environment.
#' @param version Integer session command counter at the time the result was created.
#' @return A `DodoResult` S7 object.
#' @rdname DodoSession
#' @export
DodoResult <- S7::new_class(
  "DodoResult",
  package = "rhea",
  properties = list(
    command = S7::class_character,
    output = S7::class_character,
    text = S7::class_character,
    ok = S7::class_logical,
    error = S7::class_character,
    state = S7::class_environment,
    version = S7::class_integer
  )
)

#' Execute a Stata command in a Dodo session
#'
#' @param session A `DodoSession` object.
#' @param ... Arguments passed to methods (e.g. `command` for `cmd()`).
#' @return A `DodoResult` object.
#' @rdname DodoSession
#' @export
cmd <- S7::new_generic("cmd", "session")

#' Load an R data frame into a Dodo session
#'
#' @param session A `DodoSession` object.
#' @param ... Arguments passed to methods (e.g. `data` and optional `name`).
#' @return A `DodoResult` object.
#' @rdname DodoSession
#' @export
put <- S7::new_generic("put", "session")

#' Snapshot the active dataset from a Dodo session
#'
#' @param session A `DodoSession` object.
#' @param ... Additional arguments passed to methods.
#' @return A tibble/data frame read via `haven::read_dta()`, or `NULL` if no
#'   dataset is loaded.
#' @rdname DodoSession
#' @export
dodo_data <- S7::new_generic("dodo_data", "session")

validate_stata_path <- function(path, arg = "path") {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path)) {
    stop("`", arg, "` must be a single non-empty character string.", call. = FALSE)
  }
  if (grepl('["\r\n]', path)) {
    stop("`", arg, "` cannot contain quotes or newlines.", call. = FALSE)
  }
  path
}

is_absolute_path <- function(path) {
  grepl("^(/|[A-Za-z]:[/\\\\])", path)
}

is_exit_command <- function(command) {
  grepl("^[[:space:]]*(quit|exit)([[:space:]]*,.*|[[:space:]]+[0-9]+)?[[:space:]]*$",
        command, ignore.case = TRUE)
}

# Start a persistent Dodo REPL process for a session.
session_process <- function(state) {
  if (isTRUE(state$closed)) {
    stop("Dodo session is closed.", call. = FALSE)
  }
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
  deadline <- Sys.time() + state$timeout
  startup_err <- character()
  repeat {
    remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (remaining <= 0) {
      p$kill()
      state$process <- NULL
      stop("Timed out waiting for Dodo REPL startup banner.", call. = FALSE)
    }
    ms <- as.integer(min(50, max(1, floor(remaining * 1000))))
    p$poll_io(ms)
    lines <- p$read_output_lines()
    startup_err <- c(startup_err, p$read_error_lines())
    if (length(lines) && any(grepl("Ctrl-D to quit", lines, fixed = TRUE))) {
      break
    }
    if (!isTRUE(p$is_alive())) {
      startup_err <- c(startup_err, p$read_error_lines())
      state$process <- NULL
      detail <- if (length(startup_err)) {
        paste0("\n", paste(startup_err, collapse = "\n"))
      } else {
        ""
      }
      stop("Dodo REPL process exited during startup.", detail, call. = FALSE)
    }
  }
  # Discard any remaining complete banner lines.
  p$poll_io(10L)
  invisible(p$read_output_lines())
  invisible(p$read_error_lines())
  p
}

strip_prompts <- function(lines) {
  sub("^(?:(?:dodo> |\\.\\.\\.\\.> )+)", "", lines, perl = TRUE)
}

write_all_input <- function(p, payload, deadline, raw_out, err_out) {
  remaining_bytes <- charToRaw(payload)
  while (length(remaining_bytes) > 0L) {
    if (!isTRUE(p$is_alive())) {
      break
    }
    rem_sec <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (rem_sec <= 0) {
      p$kill()
      return(list(ok = FALSE, timed_out = TRUE, raw = raw_out, err = err_out))
    }
    remaining_bytes <- p$write_input(remaining_bytes)
    if (length(remaining_bytes) > 0L) {
      ms <- as.integer(min(25, max(1, floor(rem_sec * 1000))))
      p$poll_io(ms)
      raw_out <- c(raw_out, p$read_output_lines())
      err_out <- c(err_out, p$read_error_lines())
    }
  }
  list(ok = length(remaining_bytes) == 0L, timed_out = FALSE, raw = raw_out, err = err_out)
}

# Send one command to the REPL and wait for a unique sentinel printed by Dodo.
session_send <- function(state, command, timeout = state$timeout, expect_exit = FALSE) {
  p <- session_process(state)
  state$counter <- state$counter + 1L
  deadline <- Sys.time() + timeout

  if (isTRUE(expect_exit)) {
    payload <- paste0(command, if (!grepl("\n$", command)) "\n" else "")
    w <- write_all_input(p, payload, deadline, character(), character())
    if (isTRUE(w$timed_out)) {
      state$process <- NULL
      stop("Timed out waiting for Dodo command.", call. = FALSE)
    }
    raw <- w$raw
    err <- w$err
    while (isTRUE(p$is_alive())) {
      remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
      if (remaining <= 0) {
        p$kill()
        state$process <- NULL
        stop("Timed out waiting for Dodo REPL to exit.", call. = FALSE)
      }
      ms <- as.integer(min(50, max(1, floor(remaining * 1000))))
      p$poll_io(ms)
      raw <- c(raw, p$read_output_lines())
      err <- c(err, p$read_error_lines())
    }
    raw <- c(raw, p$read_output_lines())
    err <- c(err, p$read_error_lines())
    state$process <- NULL
    state$closed <- TRUE
    return(list(output = strip_prompts(raw[nzchar(raw)]), error = err))
  }

  marker <- sprintf("__RHEA_DONE_%d_%d__", Sys.getpid(), state$counter)
  payload <- paste0(
    command,
    if (!grepl("\n$", command)) "\n" else "",
    sprintf('display "%s"\n', marker)
  )

  w <- write_all_input(p, payload, deadline, character(), character())
  if (isTRUE(w$timed_out)) {
    state$process <- NULL
    stop("Timed out waiting for Dodo command.", call. = FALSE)
  }

  raw <- w$raw
  err <- w$err
  found <- any(grepl(marker, raw, fixed = TRUE))
  while (!found) {
    out <- p$read_output_lines()
    if (length(out)) {
      raw <- c(raw, out)
      if (any(grepl(marker, raw, fixed = TRUE))) {
        found <- TRUE
        break
      }
    }
    err <- c(err, p$read_error_lines())

    if (!isTRUE(p$is_alive())) {
      raw <- c(raw, p$read_output_lines())
      err <- c(err, p$read_error_lines())
      if (any(grepl(marker, raw, fixed = TRUE))) {
        found <- TRUE
        break
      }
      state$process <- NULL
      detail <- if (length(err)) {
        paste0("\n", paste(err, collapse = "\n"))
      } else {
        ""
      }
      stop("Dodo REPL process exited unexpectedly.", detail, call. = FALSE)
    }

    remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (remaining <= 0) {
      p$kill()
      state$process <- NULL
      stop("Timed out waiting for Dodo command.", call. = FALSE)
    }
    ms <- as.integer(min(100, max(1, floor(remaining * 1000))))
    p$poll_io(ms)
  }
  if (!found) {
    stop("Lost Dodo REPL sentinel.", call. = FALSE)
  }

  # Drain any stderr already written before the sentinel.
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
  before <- before[nzchar(before)]

  while (length(before) && !nzchar(trimws(before[1]))) {
    before <- before[-1]
  }
  while (length(before) && !nzchar(trimws(before[length(before)]))) {
    before <- before[-length(before)]
  }

  list(output = before, error = err)
}

snapshot_dataset <- function(state, require_alive = FALSE) {
  if (isTRUE(state$closed)) {
    stop("Dodo session is closed.", call. = FALSE)
  }
  p <- state$process
  if (is.null(p) || !isTRUE(p$is_alive())) {
    if (isTRUE(require_alive)) {
      stop("Dodo session is no longer active.", call. = FALSE)
    }
    return(NULL)
  }

  state$counter <- state$counter + 1L
  fname <- sprintf("__rhea_snapshot_%d_%d.dta", Sys.getpid(), state$counter)
  path <- normalizePath(file.path(state$workdir, fname), mustWork = FALSE)
  validate_stata_path(path, "snapshot path")
  on.exit(unlink(path), add = TRUE)

  res <- session_send(state, sprintf('quietly save "%s", replace', path))
  if (length(res$error) > 0L) {
    err_text <- paste(res$error, collapse = "\n")
    if (grepl("no data in memory", err_text, ignore.case = TRUE)) {
      return(NULL)
    }
    stop("Failed to snapshot Dodo dataset: ", err_text, call. = FALSE)
  }
  if (!file.exists(path)) {
    return(NULL)
  }
  haven::read_dta(path)
}

S7::method(cmd, DodoSession) <- function(session, command, ...) {
  if (!is.character(command) || length(command) != 1L || is.na(command)) {
    stop("`command` must be a single non-NA character string.", call. = FALSE)
  }
  state <- session@state
  if (isTRUE(state$closed)) {
    stop("Dodo session is closed.", call. = FALSE)
  }
  state$history <- c(state$history, command)
  state$version <- state$version + 1L
  res <- session_send(state, command, expect_exit = is_exit_command(command))
  ok <- length(res$error) == 0L
  err <- if (ok) "" else paste(res$error, collapse = "\n")

  DodoResult(
    command = command,
    output = res$output,
    text = paste(res$output, collapse = "\n"),
    ok = ok,
    error = err,
    state = state,
    version = state$version
  )
}

S7::method(dodo_data, DodoSession) <- function(session) {
  snapshot_dataset(session@state, require_alive = FALSE)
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
    state <- x@state
    if (isTRUE(state$closed)) {
      stop("Dodo session is closed; cannot read dataset for this result.", call. = FALSE)
    }
    if (!identical(state$version, x@version)) {
      stop(
        "Cannot read `res$data` after subsequent commands have modified the session; ",
        "read `res$data` immediately or use `session$data`.",
        call. = FALSE
      )
    }
    return(snapshot_dataset(state, require_alive = TRUE))
  }
  if (name %in% c("command", "output", "text", "ok", "error", "state", "version")) {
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
#' @rdname DodoSession
#' @export
dodo_session <- function(workdir = tempdir(), binary = NULL, timeout = 60) {
  if (is.null(binary)) {
    binary <- dodo_bin()
  } else if (!is.character(binary) || length(binary) != 1L || is.na(binary) || !nzchar(binary)) {
    stop("`binary` must be a single non-empty character string.", call. = FALSE)
  }
  if (!file.exists(binary)) {
    stop("Dodo binary not found: ", binary, call. = FALSE)
  }
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) || !is.finite(timeout) || timeout <= 0) {
    stop("`timeout` must be a single positive finite number.", call. = FALSE)
  }
  if (!is.character(workdir) || length(workdir) != 1L || is.na(workdir) || !nzchar(workdir)) {
    stop("`workdir` must be a single non-empty character string.", call. = FALSE)
  }

  binary <- normalizePath(binary, mustWork = TRUE)
  if (!dir.exists(workdir) && !dir.create(workdir, recursive = TRUE, showWarnings = FALSE)) {
    stop("Could not create workdir: ", workdir, call. = FALSE)
  }
  workdir <- normalizePath(workdir, mustWork = TRUE)

  state <- new.env(parent = emptyenv())
  state$workdir <- workdir
  state$binary <- binary
  state$timeout <- as.numeric(timeout)
  state$process <- NULL
  state$closed <- FALSE
  state$history <- character()
  state$counter <- 0L
  state$version <- 0L
  reg.finalizer(state, function(e) {
    p <- e$process
    if (!is.null(p) && isTRUE(p$is_alive())) {
      try(p$kill(), silent = TRUE)
    }
  }, onexit = TRUE)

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
#' @rdname DodoSession
#' @export
dodo_close <- function(session) {
  state <- session@state
  p <- state$process
  if (!is.null(p) && isTRUE(p$is_alive())) {
    p$kill()
  }
  state$process <- NULL
  state$closed <- TRUE
  invisible(session)
}

S7::method(put, DodoSession) <- function(session, data, name = "rhea_data.dta") {
  validate_stata_path(name, "name")
  if (!is.data.frame(data)) {
    data <- as.data.frame(data)
  }
  target <- if (is_absolute_path(name)) name else file.path(session@workdir, name)
  parent <- dirname(target)
  if (!dir.exists(parent) && !dir.create(parent, recursive = TRUE, showWarnings = FALSE)) {
    stop("Could not create directory: ", parent, call. = FALSE)
  }
  path <- normalizePath(target, mustWork = FALSE)
  validate_stata_path(path, "name")
  haven::write_dta(as.data.frame(data), path)
  session$cmd(sprintf('use "%s", clear', path))
}

#' Load an R data frame into a Dodo session
#'
#' @param session A `DodoSession` object.
#' @param data A data frame.
#' @param name File name (relative to the session workdir, or absolute) used
#'   to transfer the data.
#' @return A `DodoResult` from loading the data.
#' @rdname DodoSession
#' @export
dodo_put <- function(session, data, name = "rhea_data.dta") {
  put(session, data, name)
}
