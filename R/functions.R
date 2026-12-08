# Core calculation functions for radiopharmaceutical PK (gamma counter, total radioactivity).
# Sourced by R/preprocess.R, R/run_nca.R and tests/testthat. Pure functions only, no file I/O
# except load_config().

# ---- configuration -----------------------------------------------------------------------------

TIME_UNIT_TO_H <- c(s = 1 / 3600, min = 1 / 60, h = 1, d = 24)
BLQ_RULES <- c("pre_zero_post_missing", "zero", "missing", "half_lloq")
# Radionuclide list (ICRP Publication 107), relative to the project root (tests set an absolute path).
if (!exists("NUCLIDES_CSV")) NUCLIDES_CSV <- "config/nuclides.csv"

# Default: config/config.yml, or the file named in the environment variable ONC_PKNCA_CONFIG
# (set by R/run_workbook.R for the study configuration derived from the PK workbook).
load_config <- function(path = Sys.getenv("ONC_PKNCA_CONFIG", "config/config.yml"),
                        nuclides = NUCLIDES_CSV) {
  cfg <- yaml::read_yaml(path)
  if (is.null(cfg$nuclide$half_life)) {
    # The usual case: the half-life comes from the nuclide table.
    nuc <- lookup_nuclide(cfg$nuclide$name, read_nuclides(nuclides))
    if (is.null(nuc)) {
      stop("Radionuclide '", cfg$nuclide$name, "' (", path, ") is not in ", nuclides,
           ". Use a nuclide from the list, or give nuclide: half_life and half_life_unit in the configuration.")
    }
    cfg$nuclide <- nuc
  } else if (is.null(cfg$nuclide$source)) {
    cfg$nuclide$source <- paste("configuration", path)
  }
  unit <- cfg$nuclide$half_life_unit
  if (!isTRUE(unit %in% names(TIME_UNIT_TO_H))) {
    stop("nuclide$half_life_unit must be one of: ", paste(names(TIME_UNIT_TO_H), collapse = ", "))
  }
  cfg$nuclide$half_life_h <- cfg$nuclide$half_life * TIME_UNIT_TO_H[[unit]]
  cfg$config_file <- path
  stopifnot(
    cfg$input$format %in% c("concentrations", "gamma_counts"),
    cfg$units$dose == "MBq",            # dosing file columns are in MBq
    is.logical(cfg$decay_correction$to_injection),
    cfg$blq$rule %in% BLQ_RULES,
    cfg$blq$rule_urine %in% BLQ_RULES,
    cfg$nca$c0_imputation %in% c("auto", "start_logslope", "start_conc0", "none"),
    is.numeric(cfg$nca$partial_auc_end_h), length(cfg$nca$partial_auc_end_h) == 1, cfg$nca$partial_auc_end_h > 0
  )
  cfg
}

# ---- radionuclides -----------------------------------------------------------------------------

#' The radionuclide list config/nuclides.csv: physical half-lives from ICRP Publication 107
#' (2008), Table A.1, with the page of each value.
read_nuclides <- function(path = NUCLIDES_CSV) {
  nuc <- utils::read.csv(path, stringsAsFactors = FALSE, strip.white = TRUE)
  stopifnot(identical(names(nuc), c("NUCLIDE", "HALF_LIFE", "HALF_LIFE_UNIT", "SOURCE", "SOURCE_PAGE")),
            is.numeric(nuc$HALF_LIFE), all(nuc$HALF_LIFE > 0), all(nuc$HALF_LIFE_UNIT %in% names(TIME_UNIT_TO_H)),
            !anyDuplicated(nuclide_key(nuc$NUCLIDE)))
  nuc$HALF_LIFE_H <- nuc$HALF_LIFE * TIME_UNIT_TO_H[nuc$HALF_LIFE_UNIT]
  nuc
}

#' Spelling-independent key of a nuclide name: "Lu-177", "Lu177", "177Lu", "lu-177" -> "LU177";
#' "Tc-99m", "99mTc" -> "TC99M".
nuclide_key <- function(x) {
  x <- gsub("[^A-Za-z0-9]", "", x)
  x <- sub("^([0-9]+)(m?)([A-Za-z]+)$", "\\3\\1\\2", x)   # 177Lu -> Lu177, 99mTc -> Tc99m
  toupper(x)
}

#' Nuclide entry of the list as used in the configuration (name, half_life, half_life_unit,
#' source), or NULL if the nuclide is not in the list.
lookup_nuclide <- function(name, nuc = read_nuclides()) {
  i <- match(nuclide_key(name), nuclide_key(nuc$NUCLIDE))
  if (length(name) != 1 || is.na(i)) return(NULL)
  list(name = nuc$NUCLIDE[i], half_life = nuc$HALF_LIFE[i], half_life_unit = nuc$HALF_LIFE_UNIT[i],
       source = sprintf("%s, p. %s", nuc$SOURCE[i], nuc$SOURCE_PAGE[i]))
}

#' Human-readable label of the decay-correction mode, written into every output table.
decay_label <- function(to_injection) {
  if (to_injection) {
    "Decay-corrected to injection time (biological half-life)"
  } else {
    "Not decay-corrected to injection time (effective half-life)"
  }
}

#' Multiplicative factor converting a value from unit `from` to unit `to` (units/udunits syntax),
#' e.g. unit_factor("kBq/mL", "MBq/mL") = 0.001.
unit_factor <- function(from, to) {
  as.numeric(units::set_units(units::set_units(1, from, mode = "standard"), to, mode = "standard"))
}

# ---- input files -------------------------------------------------------------------------------

#' Columns that must hold numbers, per input table (names as the config keys). CONC is not listed:
#' it may also hold BLQ text and is checked in R/preprocess.R.
INPUT_NUMERIC <- list(
  concentrations = c("NOMINAL_START_H", "NOMINAL_TIME_H", "START_TIME_H", "TIME_H", "URINE_VOLUME_ML"),
  concentrations_dosing = c("AGE", "WEIGHT_KG", "NET_INJECTED_MBQ", "INFUSION_DURATION_MIN"),
  samples = c("NOMINAL_START_H", "NOMINAL_TIME_H", "URINE_VOLUME_ML", "ALIQUOT_VOLUME_ML", "ALIQUOT_WEIGHT_G",
              "DILUTION_FACTOR", "COUNT_TIME_MIN", "GROSS_COUNTS", "BACKGROUND_CPM", "CAL_CPM_PER_BQ"),
  dosing = c("AGE", "WEIGHT_KG", "INFUSION_DURATION_MIN", "SYRINGE_PRE_MBQ", "SYRINGE_RESIDUAL_MBQ")
)

#' Read an input table from .csv or .xlsx (`sheet`: name or number, default the first sheet).
#' - Completely empty rows are dropped (Excel keeps formatted empty rows).
#' - Text cells are trimmed; Excel date-time cells become "YYYY-MM-DD HH:MM:SS" text (UTC wall
#'   clock, as in the CSV files).
#' - `numeric` columns must be numbers: text such as "1,5" (decimal comma) or "n.a." stops with the
#'   file row, instead of silently turning into NA.
read_input <- function(path, sheet = NULL, numeric = character()) {
  ext <- tolower(tools::file_ext(path))
  if (ext == "csv") {
    df <- utils::read.csv(path, stringsAsFactors = FALSE, na.strings = c("", "NA"), strip.white = TRUE)
    rows <- seq_len(nrow(df)) + 1
  } else if (ext == "xlsx") {
    df <- openxlsx2::read_xlsx(path, sheet = if (is.null(sheet)) 1 else sheet, na.strings = c("", "NA"))
    rows <- as.integer(rownames(df))
    for (col in names(df)) {
      x <- df[[col]]
      if (inherits(x, "POSIXct")) x <- format(x, "%Y-%m-%d %H:%M:%S", tz = "UTC")
      if (inherits(x, "Date")) stop(path, ", column ", col, ": date without time; enter date and time")
      if (is.character(x)) {
        x <- trimws(x)
        x[x == ""] <- NA
      }
      df[[col]] <- x
    }
  } else {
    stop("Input files must be .csv or .xlsx: ", path)
  }
  keep <- rowSums(!is.na(df)) > 0
  df <- df[keep, , drop = FALSE]
  rows <- rows[keep]
  rownames(df) <- NULL
  for (col in intersect(numeric, names(df))) {
    if (is.numeric(df[[col]])) next
    x <- trimws(as.character(df[[col]]))
    num <- suppressWarnings(as.numeric(x))
    bad <- !is.na(x) & is.na(num)
    if (any(bad)) {
      stop(path, ", column ", col, ": not a number in row ",
           paste(sprintf("%d (\"%s\")", rows[bad], x[bad]), collapse = ", "),
           if (any(grepl(",", x[bad], fixed = TRUE))) ". Use a decimal point, not a comma" else "")
    }
    df[[col]] <- num
  }
  df
}

# ---- time and decay ----------------------------------------------------------------------------

#' Parse "YYYY-MM-DD HH:MM[:SS]" as UTC (avoids daylight-saving jumps in time differences).
parse_datetime <- function(x) {
  x <- trimws(as.character(x))
  x[x == ""] <- NA
  out <- as.POSIXct(x, tz = "UTC", tryFormats = c("%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M"))
  out
}

hours_between <- function(from, to) {
  as.numeric(difftime(to, from, units = "hours"))
}

decay_constant <- function(half_life_h) {
  log(2) / half_life_h
}

#' Decay-correct an activity measured at `t_measured` to reference time `t_reference`.
#'
#' A(t_ref) = A(t_meas) * exp(lambda * (t_meas - t_ref)). Times are POSIXct or numeric hours.
#' If the reference time is earlier than the measurement, the activity increases.
decay_correct <- function(activity, t_measured, t_reference, half_life_h) {
  dt_h <- if (inherits(t_measured, "POSIXct")) {
    hours_between(t_reference, t_measured)
  } else {
    t_measured - t_reference
  }
  activity * exp(decay_constant(half_life_h) * dt_h)
}

#' Net injected activity at injection time (MBq): syringe activity before injection minus the
#' residual activity measured afterwards, both decay-corrected to the injection time.
net_injected_activity <- function(pre_mbq, pre_time, residual_mbq, residual_time,
                                  injection_time, half_life_h) {
  residual_mbq[is.na(residual_mbq)] <- 0
  residual_time[is.na(residual_time)] <- injection_time[is.na(residual_time)]
  decay_correct(pre_mbq, pre_time, injection_time, half_life_h) -
    decay_correct(residual_mbq, residual_time, injection_time, half_life_h)
}

# ---- gamma counter -----------------------------------------------------------------------------

#' Net count rate (cpm) = gross counts / counting time - background (cpm).
net_cpm <- function(gross_counts, count_time_min, background_cpm) {
  gross_counts / count_time_min - background_cpm
}

#' Activity (Bq) from net cpm with a counter calibration factor in cpm per Bq
#' (i.e. 60 * counting efficiency for the nuclide/energy window).
cpm_to_bq <- function(net_cpm, cal_cpm_per_bq) {
  net_cpm / cal_cpm_per_bq
}

#' Aliquot volume in mL; falls back to weight / density when no volume was recorded.
aliquot_volume_ml <- function(volume_ml, weight_g, density_g_per_ml) {
  ifelse(is.na(volume_ml), weight_g / density_g_per_ml, volume_ml)
}

#' Activity concentration (MBq/mL) at counting time from raw counter data.
#' `dilution_factor` refers to the original sample (e.g. 20 for a 1:20 pre-dilution).
counts_to_mbq_per_ml <- function(gross_counts, count_time_min, background_cpm,
                                 cal_cpm_per_bq, volume_ml, dilution_factor = 1) {
  dilution_factor[is.na(dilution_factor)] <- 1
  bq <- cpm_to_bq(net_cpm(gross_counts, count_time_min, background_cpm), cal_cpm_per_bq)
  bq * dilution_factor / volume_ml / 1e6
}

# ---- BLQ handling ------------------------------------------------------------------------------

#' Apply a BLQ rule to one concentration-time profile (one subject, one matrix).
#'
#' @param conc concentrations ordered by time.
#' @param lloq LLOQ (scalar or per sample).
#' @param conc_for_blq values compared against the LLOQ (default `conc`); used to judge BLQ on
#'   the as-sampled activity while `conc` may be decay-corrected to injection.
#' @param blq_flag samples already reported as BLQ in the input (e.g. "BLQ" instead of a value).
#' @return list(conc = processed concentrations, blq = logical BLQ flag).
apply_blq_rule <- function(conc, lloq, rule, conc_for_blq = conc, blq_flag = FALSE) {
  rule <- match.arg(rule, BLQ_RULES)
  blq <- (!is.na(conc_for_blq) & conc_for_blq < lloq) | rep_len(blq_flag, length(conc))
  quant <- which(!blq & !is.na(conc))
  before_first <- if (length(quant)) seq_along(conc) < min(quant) else rep(TRUE, length(conc))
  lloq <- rep_len(lloq, length(conc))
  out <- conc
  out[blq] <- switch(rule,
    zero = 0,
    missing = NA_real_,
    pre_zero_post_missing = ifelse(before_first[blq], 0, NA_real_),
    half_lloq = ifelse(before_first[blq], 0, lloq[blq] / 2)
  )
  list(conc = out, blq = blq)
}

# ---- blood-to-plasma ratio ---------------------------------------------------------------------

#' Whole blood-to-plasma ratio per subject and nominal time.
#'
#' @param conc data.frame with USUBJID, PCSPEC (BLOOD/PLASMA), NFRLT, AFRLT, AVAL.
#'   Blood and plasma are matched on USUBJID + NFRLT (plasma separated from the same draw).
#'   Ratios are only calculated where both values are quantifiable (> 0).
bp_ratio <- function(conc) {
  key <- c("USUBJID", "NFRLT")
  b <- conc[conc$PCSPEC == "BLOOD", c(key, "AFRLT", "AVAL")]
  p <- conc[conc$PCSPEC == "PLASMA", c(key, "AVAL")]
  names(b)[names(b) == "AVAL"] <- "BLOOD"
  names(p)[names(p) == "AVAL"] <- "PLASMA"
  m <- merge(b, p, by = key, all = TRUE)
  ok <- !is.na(m$BLOOD) & !is.na(m$PLASMA) & m$BLOOD > 0 & m$PLASMA > 0
  m$BP_RATIO <- ifelse(ok, m$BLOOD / m$PLASMA, NA_real_)
  m[order(m$USUBJID, m$NFRLT), ]
}

# ---- descriptive statistics --------------------------------------------------------------------

#' Descriptive statistics (n, mean, SD, CV%, geometric mean, geometric CV%, median, min, max).
#' Geometric statistics use positive values only.
describe <- function(x) {
  x <- x[!is.na(x)]
  xp <- x[x > 0]
  n <- length(x)
  sd_x <- if (n > 1) stats::sd(x) else NA_real_
  sd_log <- if (length(xp) > 1) stats::sd(log(xp)) else NA_real_
  data.frame(
    N = n,
    MEAN = if (n) mean(x) else NA_real_,
    SD = sd_x,
    CV_PCT = if (n) 100 * sd_x / mean(x) else NA_real_,
    GEOMEAN = if (length(xp)) exp(mean(log(xp))) else NA_real_,
    GEOCV_PCT = 100 * sqrt(exp(sd_log^2) - 1),
    MEDIAN = if (n) stats::median(x) else NA_real_,
    MIN = if (n) min(x) else NA_real_,
    MAX = if (n) max(x) else NA_real_
  )
}

#' Apply describe() to `value_col` within each combination of `by` columns.
summarise_by <- function(df, by, value_col) {
  # No rows (e.g. no subject with both blood and plasma): an empty table with the usual columns.
  if (!nrow(df)) return(cbind(df[0, by, drop = FALSE], describe(numeric())[0, ]))
  groups <- split(df, df[by], drop = TRUE)
  rows <- lapply(groups, function(g) cbind(g[1, by, drop = FALSE], describe(g[[value_col]])))
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out[do.call(order, out[by]), ]
}
