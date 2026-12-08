# Output helpers: every table carries the decay-correction mode, every run writes a run_info file.

#' Write a CSV to output/ (or elsewhere) with the decay-correction mode as first column.
write_output <- function(df, path, cfg) {
  df <- cbind(DECAY_CORRECTION = rep(decay_label(cfg$decay_correction$to_injection), nrow(df)), df)
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  utils::write.csv(df, path, row.names = FALSE, na = "")
  message("  wrote ", path, " (", nrow(df), " rows)")
  invisible(path)
}

#' Run git and return its output lines, or NULL if git is not available or the call fails
#' (e.g. the project was copied without its .git folder).
git_lines <- function(args) {
  out <- tryCatch(
    suppressWarnings(system2("git", args, stdout = TRUE, stderr = FALSE)),
    error = function(e) NULL
  )
  if (!is.null(attr(out, "status")) && attr(out, "status") != 0) return(NULL)
  out
}

git_commit <- function() {
  out <- git_lines(c("rev-parse", "--short", "HEAD"))
  if (length(out) == 0) return("unknown")
  paste0(out[1], if (isTRUE(git_dirty())) " (uncommitted changes)" else "")
}

git_dirty <- function() {
  out <- git_lines(c("status", "--porcelain"))
  if (is.null(out)) NA else length(out) > 0
}

#' onc-pknca version from the VERSION file (single source of truth, see docs/VERSIONING.md).
app_version <- function(path = "VERSION") {
  if (!file.exists(path)) return(NA_character_)
  trimws(readLines(path, n = 1, warn = FALSE))
}

#' Release status of the code that is running. Only a clean working tree whose commit carries
#' the tag v<VERSION> is a release; whether that release is validated for GxP use is decided by
#' the validated version range of SYS-004 in the computerized system inventory (F-CS-01).
release_status <- function(version, tags_at_head, dirty) {
  if (is.na(version) || !nzchar(version)) return("NOT A RELEASE (no VERSION file)")
  tag <- paste0("v", version)
  if (is.na(dirty)) return(paste0("NOT A RELEASE (git not available, ", tag, " cannot be confirmed)"))
  if (dirty) return(paste0("NOT A RELEASE (uncommitted changes on top of ", tag, ")"))
  if (!tag %in% tags_at_head) return(paste0("NOT A RELEASE (commit is not tagged ", tag, ")"))
  if (grepl("-", version, fixed = TRUE)) {
    return(paste0("RELEASE CANDIDATE ", tag, " (for validation runs only, not for GxP use)"))
  }
  if (startsWith(version, "0.")) return(paste0("RELEASE ", tag, " (0.x test setup, not validated)"))
  paste0("RELEASE ", tag, " (check against the validated version range of SYS-004 in F-CS-01)")
}

#' Person running the analysis: operating system account and git user name.
run_by <- function() {
  os_user <- Sys.info()[["user"]]
  git_user <- git_lines(c("config", "user.name"))
  paste0(os_user, if (length(git_user)) paste0(" (git: ", git_user[1], ")") else "")
}

#' Version and release lines shared by run_info and the aNCA session record.
release_info_lines <- function() {
  version <- app_version()
  c(
    paste("onc-pknca version:", if (is.na(version)) "unknown" else version),
    paste("Release status:", release_status(version, git_lines(c("tag", "--points-at", "HEAD")), git_dirty())),
    paste("Git commit:", git_commit()),
    paste("Run by:", run_by())
  )
}

#' Traceability record: time, version and release status, user, R/package versions,
#' input checksums, full config.
write_run_info <- function(path, cfg, inputs, step) {
  pkgs <- c("PKNCA", "aNCA", "renv")
  versions <- vapply(pkgs, function(p) {
    if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else "not installed"
  }, character(1))
  if (file.exists(NUCLIDES_CSV)) inputs <- unique(c(inputs, NUCLIDES_CSV))   # source of the half-life
  md5 <- tools::md5sum(inputs)
  lines <- c(
    paste("Step:", step),
    paste("Run at (UTC):", format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC")),
    release_info_lines(),
    paste("R:", R.version.string),
    paste0("Package ", pkgs, ": ", versions),
    paste("Decay correction:", decay_label(cfg$decay_correction$to_injection)),
    paste0("Physical half-life used: ", cfg$nuclide$half_life, " ", cfg$nuclide$half_life_unit,
           " (", signif(cfg$nuclide$half_life_h, 6), " h), nuclide ", cfg$nuclide$name,
           ", source: ", cfg$nuclide$source),
    "",
    "Input files (MD5):",
    paste0("  ", names(md5), "  ", md5),
    "",
    "Configuration:",
    paste0("  ", strsplit(yaml::as.yaml(cfg), "\n")[[1]])
  )
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  writeLines(lines, path)
  message("  wrote ", path)
  invisible(path)
}
