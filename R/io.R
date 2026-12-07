# Output helpers: every table carries the decay-correction mode, every run writes a run_info file.

#' Write a CSV to output/ (or elsewhere) with the decay-correction mode as first column.
write_output <- function(df, path, cfg) {
  df <- cbind(DECAY_CORRECTION = decay_label(cfg$decay_correction$to_injection), df)
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  utils::write.csv(df, path, row.names = FALSE, na = "")
  message("  wrote ", path, " (", nrow(df), " rows)")
  invisible(path)
}

#' Columns of the "concentrations" input workbook: whether they are required ("yes", "urine" =
#' urine rows only, "no"), unit and description. Shown in the INFO sheet and as header colours.
INPUT_XLSX_COLUMNS <- list(
  CONCENTRATIONS = data.frame(
    COLUMN = c("STUDYID", "USUBJID", "MATRIX", "SAMPLE_ID", "NOMINAL_START_H", "NOMINAL_TIME_H",
               "START_TIME_H", "TIME_H", "CONC", "URINE_VOLUME_ML", "COMMENT"),
    REQUIRED = c("yes", "yes", "yes", "yes", "urine", "yes", "urine", "yes", "yes", "urine", "no"),
    UNIT = c("", "", "", "", "h", "h", "h", "h", "see config input: conc_unit (e.g. kBq/mL)", "mL", ""),
    DESCRIPTION = c(
      "Study identifier",
      "Unique subject identifier, must match the DOSING sheet",
      "BLOOD, PLASMA or URINE",
      "Lab sample ID (traceability only)",
      "Urine: nominal start of the collection interval",
      "Blood/plasma: nominal sampling time (pre-dose = 0). Urine: nominal end of the collection interval",
      "Urine: actual start of collection, hours after start of injection",
      "Blood/plasma: actual sampling time. Urine: actual end of collection. Hours after start of injection, pre-dose negative",
      "Activity concentration (decay-corrected to injection if config input: decay_corrected_to_injection is true). A number, or BLQ / <LLOQ / BQL / <LOQ / <LOD / ND when below the limit of quantification",
      "Urine: total voided volume of the interval",
      "Free text"
    )
  ),
  DOSING = data.frame(
    COLUMN = c("STUDYID", "USUBJID", "SEX", "AGE", "WEIGHT_KG", "NUCLIDE", "DRUG", "NET_INJECTED_MBQ",
               "INFUSION_DURATION_MIN"),
    REQUIRED = c("yes", "yes", "no", "no", "no", "no", "no", "yes", "yes"),
    UNIT = c("", "", "", "years", "kg", "", "", "MBq", "min"),
    DESCRIPTION = c(
      "Study identifier", "Unique subject identifier, one row per subject", "Sex", "Age", "Body weight",
      "Informational (the half-life used is the one in the config)", "Informational",
      "Net injected activity at injection time (syringe residual already subtracted)", "0 for bolus"
    )
  )
)

REQUIRED_FILL <- c(yes = "FFF4B183", urine = "FFFFE699", no = "FFD9D9D9")
REQUIRED_LABEL <- c(yes = "required", urine = "required for urine rows", no = "optional")

#' Write input tables as an .xlsx workbook for manual data entry (one sheet per list element),
#' each sheet an Excel table with filter buttons.
#' - `numeric`: per sheet, the columns that must hold numbers (see INPUT_NUMERIC).
#' - `columns`: per sheet, column specification as in INPUT_XLSX_COLUMNS. If given, header cells
#'   are coloured by REQUIRED, empty required cells turn red in rows that have a USUBJID, and an
#'   INFO sheet lists the columns.
#' The first `n_rows` rows are prepared for typing: ID and text columns formatted as text (so
#' "001" stays "001"), MATRIX as a drop-down, numeric columns accept numbers only, *_DATETIME
#' columns as Excel date-times shown as YYYY-MM-DD HH:MM:SS. CONC is written as number cells,
#' BLQ texts as text cells.
write_input_xlsx <- function(sheets, path, numeric = list(), columns = list(), n_rows = 500) {
  wb <- openxlsx2::wb_workbook()
  missing_style <- openxlsx2::create_dxfs_style(bg_fill = openxlsx2::wb_color("FFFFC7CE"),
                                                font_color = openxlsx2::wb_color("FF9C0006"))
  wb$add_style(missing_style, "missing")
  for (nm in names(sheets)) {
    df <- sheets[[nm]]
    dt_cols <- grep("_DATETIME$", names(df), value = TRUE)
    df[dt_cols] <- lapply(df[dt_cols], parse_datetime)
    num_cols <- intersect(numeric[[nm]], names(df))
    conc_text <- NULL
    if ("CONC" %in% names(df) && is.character(df$CONC)) {
      num <- suppressWarnings(as.numeric(df$CONC))
      conc_text <- which(!is.na(df$CONC) & is.na(num))
      txt <- df$CONC[conc_text]
      df$CONC <- num
    }
    wb$add_worksheet(nm)
    wb$add_data_table(x = df, table_name = paste0("tbl_", nm), table_style = "TableStyleLight1", na = "")
    for (i in conc_text) {
      wb$add_data(x = txt[match(i, conc_text)], dims = openxlsx2::wb_dims(rows = i + 1, cols = match("CONC", names(df))))
    }
    wb$add_font(dims = openxlsx2::wb_dims(rows = 1, cols = seq_along(df)), bold = TRUE)
    wb$freeze_pane(first_row = TRUE)
    width <- vapply(seq_along(df), function(j) max(nchar(c(names(df)[j], format(df[[j]])), keepNA = FALSE)), 1)
    wb$set_col_widths(cols = seq_along(df), widths = pmin(pmax(12, width + 3), 40))
    spec <- columns[[nm]]
    for (j in seq_along(df)) {
      col <- names(df)[j]
      dims <- openxlsx2::wb_dims(rows = 2:(n_rows + 1), cols = j)
      level <- if (!is.null(spec)) spec$REQUIRED[match(col, spec$COLUMN)] else NA
      if (!is.na(level)) {
        wb$add_fill(dims = openxlsx2::wb_dims(rows = 1, cols = j), color = openxlsx2::wb_color(REQUIRED_FILL[[level]]))
        cell <- paste0(openxlsx2::int2col(j), "2")
        id <- paste0("$", openxlsx2::int2col(match("USUBJID", names(df))), "2")
        rule <- switch(level,
          yes = sprintf('AND(%s<>"",ISBLANK(%s))', id, cell),
          urine = sprintf('AND($%s2="URINE",ISBLANK(%s))', openxlsx2::int2col(match("MATRIX", names(df))), cell),
          no = NULL
        )
        if (!is.null(rule)) wb$add_conditional_formatting(dims = dims, rule = rule, style = "missing")
      }
      if (col %in% dt_cols) {
        wb$add_numfmt(dims = dims, numfmt = "yyyy-mm-dd hh:mm:ss")
      } else if (col %in% num_cols) {
        wb$add_data_validation(dims = dims, type = "decimal", operator = "between", value = c(-1e12, 1e12),
                               error_title = col, error = "Enter a number")
      } else if (col != "CONC") {
        wb$add_numfmt(dims = dims, numfmt = "@")
      }
      if (col == "MATRIX") {
        wb$add_data_validation(dims = dims, type = "list", value = '"BLOOD,PLASMA,URINE"',
                               error_title = col, error = "BLOOD, PLASMA or URINE")
      }
    }
  }
  if (length(columns)) {
    info <- do.call(rbind, lapply(names(columns), function(nm) {
      cbind(SHEET = nm, transform(columns[[nm]], REQUIRED = REQUIRED_LABEL[REQUIRED]))
    }))
    legend <- data.frame(COLOUR = c(REQUIRED_LABEL, "red cell"),
                         MEANING = c("Fill in for every row", "Fill in when MATRIX is URINE, leave empty otherwise",
                                     "May stay empty", "A required value is missing in this row"))
    wb$add_worksheet("INFO")
    wb$add_data(x = legend, na.strings = "")
    for (k in seq_along(REQUIRED_FILL)) {
      wb$add_fill(dims = openxlsx2::wb_dims(rows = k + 1, cols = 1), color = openxlsx2::wb_color(REQUIRED_FILL[[k]]))
    }
    wb$add_fill(dims = openxlsx2::wb_dims(rows = nrow(legend) + 1, cols = 1), color = openxlsx2::wb_color("FFFFC7CE"))
    start <- nrow(legend) + 3
    wb$add_data(x = info, start_row = start, na.strings = "")
    for (r in seq_len(nrow(info))) {
      lvl <- names(REQUIRED_LABEL)[match(info$REQUIRED[r], REQUIRED_LABEL)]
      wb$add_fill(dims = openxlsx2::wb_dims(rows = start + r, cols = 2:3), color = openxlsx2::wb_color(REQUIRED_FILL[[lvl]]))
    }
    wb$add_font(dims = openxlsx2::wb_dims(rows = c(1, start), cols = 1:5), bold = TRUE)
    wb$set_col_widths(cols = 1:5, widths = c(24, 24, 24, 22, 100))
  }
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  wb$save(path)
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
  md5 <- tools::md5sum(inputs)
  lines <- c(
    paste("Step:", step),
    paste("Run at (UTC):", format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC")),
    release_info_lines(),
    paste("R:", R.version.string),
    paste0("Package ", pkgs, ": ", versions),
    paste("Decay correction:", decay_label(cfg$decay_correction$to_injection)),
    paste0("Physical half-life used: ", cfg$nuclide$half_life, " ", cfg$nuclide$half_life_unit,
           " (", signif(cfg$nuclide$half_life_h, 6), " h), nuclide ", cfg$nuclide$name),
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
