# Package check before every start of the desktop launcher (launcher/onc-pknca-anca.cmd); also
# usable by hand:  Rscript R/setup.R   (from the project root)
#
# Compares the packages in renv.lock with the installed ones. If any is missing or has another
# version (first start on a PC, or after an update of onc-pknca), it runs renv::restore() from
# SNAPSHOT_REPO: Posit Package Manager's copy of CRAN on the date renv.lock was written. It serves
# ready-made Windows packages of exactly the locked versions, so no compiler (Rtools) is needed;
# plain CRAN only has the newest versions as Windows packages and would compile the older ones.
# The recommended packages (MASS, Matrix, lattice, ...) in renv.lock are those shipped with R 4.6.1.
# Exit status 1 with a plain-language message if the packages cannot be installed.

SNAPSHOT_REPO <- "https://packagemanager.posit.co/cran/2026-10-27"   # update with renv.lock

setup_problem <- function(...) {
  cat("", strrep("=", 78), "onc-pknca is not set up completely on this PC:", "",
      strwrap(paste0(...), 76, prefix = "  "), "",
      "Ask the system owner (README.md, Quick start). This is not a problem of the PK workbook.",
      strrep("=", 78), "", sep = "\n")
  quit(save = "no", status = 1)
}

if (!requireNamespace("renv", quietly = TRUE)) {
  setup_problem("The package manager renv could not be loaded (see the messages above). ",
                "renv installs itself at the first start of R in the onc-pknca folder; this needs internet access.")
}

lock_mismatch <- function() {
  lock <- renv::lockfile_read("renv.lock")$Packages
  want <- vapply(lock, function(p) p$Version, "")
  have <- installed.packages(lib.loc = .libPaths())
  have <- have[!duplicated(have[, "Package"]), "Version"]       # first in .libPaths() wins, as for library()
  names(want)[is.na(have[names(want)]) | have[names(want)] != want]
}

todo <- lock_mismatch()
if (length(todo)) {
  message(sprintf("Installing %d R package(s) from renv.lock (first start on this PC or after an update).", length(todo)))
  message("This needs internet access and takes about 5-20 minutes. Do not close this window.")
  ok <- tryCatch({
    renv::restore(prompt = FALSE, repos = c(CRAN = SNAPSHOT_REPO))
    TRUE
  }, error = function(e) {
    message(conditionMessage(e))
    FALSE
  })
  todo <- lock_mismatch()
  if (!ok || length(todo)) {
    setup_problem("The R packages could not be installed",
                  if (length(todo)) paste0(" (still missing: ", paste(utils::head(todo, 8), collapse = ", "),
                                           if (length(todo) > 8) ", ...", ")"),
                  ". Check the internet connection (proxy, firewall: ", SNAPSHOT_REPO, " must be reachable) ",
                  "and start again.")
  }
  message("R packages installed.")
}
