# Lab PK workbook: layout (shared by the template generator templates/make_pk_lab_workbook.R and
# the reader below) and reader -> "concentrations" input format (templates/README.md).
#
# Workbook (templates/pk_lab_workbook.xlsx), up to 12 subjects, data entry only:
#   Subject  : study ID, drug, nuclide; one row per subject (ID, injection, infusion, syringe
#              activities, demographics)
#   Schedule : nominal times of blood/plasma time points t1..t15 and urine intervals u1..u8
#   blood, plasma : one block per subject: sampling date&time + activity concentration at sampling
#              time (not decay-corrected to injection) per time point
#   urine    : one block per subject: collection start/end date&time, volume, activity
#              concentration at the end of collection (not decay-corrected to injection)
# Excel formulas (time after injection, decay-corrected values, net activity) are for display only;
# the reader uses the entered values and recalculates everything.

LAB_WB <- list(
  version = "onc-pknca PK workbook 2",     # 2: radionuclide chosen from a list (Subject!B6)
  versions_read = c("onc-pknca PK workbook 1", "onc-pknca PK workbook 2"),   # 1: same cells, nuclide as text
  version_cell = "H1",                     # sheet Subject
  n_subjects = 12L, n_tp = 15L, n_urine = 8L,
  study = c(studyid = 4L, drug = 5L, nuclide = 6L, half_life_h = 7L),   # rows on Subject, value in B
  subj_hdr = 9L,                           # header row of the subject table; subject k in row subj_hdr + k
  subj_cols = c(no = "A", id = "B", inj = "C", inf_min = "D", pre_mbq = "E", pre_dt = "F",
                res_mbq = "G", res_dt = "H", net = "I", sex = "J", age = "K", weight = "L", comment = "M"),
  tp_hdr = 4L,                             # Schedule: time point i in row tp_hdr + i (A id, B label, C nominal h)
  ur_hdr = 22L,                            # Schedule: interval i in row ur_hdr + i (A id, B label, C start, D end)
  bp_first = 4L, bp_step = 20L,            # blood/plasma: block k starts at bp_first + (k-1)*bp_step
  bp_cols = c(tp = "A", nominal = "B", dt = "C", time_h = "D", conc = "E", conc_dc = "F", comment = "G"),
  ur_first = 4L, ur_step = 13L,            # urine: block k starts at ur_first + (k-1)*ur_step
  ur_cols = c(id = "A", nom_start = "B", nom_end = "C", start_dt = "D", end_dt = "E", start_h = "F",
              end_h = "G", volume = "H", conc = "I", conc_dc = "J", comment = "K")
)
# Within a block: row 0 = subject info, row 1 = column headers, rows 2.. = data.
lab_block_start <- function(k, sheet) {
  if (sheet == "urine") LAB_WB$ur_first + (k - 1L) * LAB_WB$ur_step else LAB_WB$bp_first + (k - 1L) * LAB_WB$bp_step
}
BLQ_TEXTS <- c("BLQ", "BQL", "<LLOQ", "<LOQ", "<LOD", "ND")

# ---- reading helpers -----------------------------------------------------------------------------

# One column range as a vector; cells without a value -> NA. Dates come back as numbers (Excel serial).
wb_col <- function(wb, sheet, col, rows) {
  dims <- sprintf("%s%d:%s%d", col, min(rows), col, max(rows))
  x <- openxlsx2::wb_to_df(wb, sheet = sheet, dims = dims, col_names = FALSE, skip_empty_rows = FALSE,
                           skip_empty_cols = FALSE, detect_dates = FALSE, show_formula = FALSE)
  v <- if (ncol(x)) x[[1]] else rep(NA, 0)
  length(v) <- length(rows)
  v
}
wb_cell <- function(wb, sheet, cell) {
  col <- sub("\\d+$", "", cell)
  wb_col(wb, sheet, col, as.integer(sub("^[A-Z]+", "", cell)))
}

as_text <- function(x) {
  x <- trimws(gsub("[[:space:] ]+", " ", as.character(x)))
  x[x %in% c("", "NA")] <- NA
  x
}
# Excel serial number or "YYYY-MM-DD HH:MM[:SS]" text -> POSIXct (UTC, i.e. wall-clock time as entered).
as_excel_datetime <- function(x) {
  out <- rep(as.POSIXct(NA, tz = "UTC"), length(x))
  num <- suppressWarnings(as.numeric(x))
  is_num <- !is.na(num)
  out[is_num] <- as.POSIXct(round(num[is_num] * 86400), origin = "1899-12-30", tz = "UTC")
  txt <- as_text(x)
  is_txt <- !is_num & !is.na(txt)
  for (f in c("%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M", "%d.%m.%Y %H:%M:%S", "%d.%m.%Y %H:%M")) {
    todo <- is_txt & is.na(out)
    if (any(todo)) out[todo] <- as.POSIXct(txt[todo], tz = "UTC", format = f)
  }
  out
}
as_number <- function(x) suppressWarnings(as.numeric(as_text(x)))

# Plain-language error for users.
wb_problem <- function(...) stop(paste0(...), call. = FALSE)
fmt_dt <- function(x) format(x, "%d.%m.%Y %H:%M")

# ---- reader --------------------------------------------------------------------------------------

#' Read a lab PK workbook and return list(samples, dosing, study) in the "concentrations" format.
#' CONC is the activity concentration at sampling time (urine: end of collection), i.e. NOT
#' decay-corrected to injection; use input: decay_corrected_to_injection: false.
read_lab_workbook <- function(path, cfg) {
  if (!file.exists(path)) wb_problem("The PK workbook was not found (", path, "). Open it with the desktop shortcut \"onc-pknca PK workbook\", enter the data and save it.")
  tmp <- tempfile(fileext = ".xlsx")        # a copy: Excel may hold the original open
  if (!file.copy(path, tmp)) wb_problem("The PK workbook could not be read: ", path)
  on.exit(unlink(tmp))
  wb <- tryCatch(openxlsx2::wb_load(tmp), error = function(e) {
    wb_problem("The PK workbook could not be opened (", conditionMessage(e), "). Is it an .xlsx file?")
  })
  sheets <- openxlsx2::wb_get_sheet_names(wb)
  missing_sheets <- setdiff(c("Subject", "Schedule", "blood", "plasma", "urine"), sheets)
  if (length(missing_sheets)) {
    wb_problem("The workbook is not an onc-pknca PK workbook: sheet(s) ", paste(missing_sheets, collapse = ", "),
               " missing. Use the template templates/pk_lab_workbook.xlsx.")
  }
  version <- as_text(wb_cell(wb, "Subject", LAB_WB$version_cell))
  if (!isTRUE(version %in% LAB_WB$versions_read)) {
    wb_problem("The workbook was made from a different template version ('", version, "', expected '",
               LAB_WB$version, "'). Copy the data into a new workbook made from templates/pk_lab_workbook.xlsx.")
  }

  # ---- study ----
  study <- lapply(LAB_WB$study, function(r) wb_cell(wb, "Subject", paste0("B", r)))
  studyid <- as_text(study$studyid)
  drug <- as_text(study$drug)
  if (is.na(studyid)) wb_problem("Sheet 'Subject': the Study ID (cell B", LAB_WB$study[["studyid"]], ") is empty.")
  if (is.na(drug)) wb_problem("Sheet 'Subject': the drug (cell B", LAB_WB$study[["drug"]], ") is empty.")
  # The radionuclide selected in the workbook; its half-life comes from the nuclide list
  # (config/nuclides.csv), never from the workbook cell next to it (display only).
  nuclide <- as_text(study$nuclide)
  if (is.na(nuclide)) {
    wb_problem("Sheet 'Subject': choose the radionuclide in cell B", LAB_WB$study[["nuclide"]], " (list).")
  }
  nuc <- lookup_nuclide(nuclide)
  if (is.null(nuc)) {
    wb_problem("Sheet 'Subject': radionuclide '", nuclide, "' (cell B", LAB_WB$study[["nuclide"]],
               ") is not in the nuclide list. Choose one from the list in that cell; for another nuclide ask the system owner.")
  }
  hl_h <- nuc$half_life * TIME_UNIT_TO_H[[nuc$half_life_unit]]

  # ---- subjects ----
  sc <- LAB_WB$subj_cols
  rows <- LAB_WB$subj_hdr + seq_len(LAB_WB$n_subjects)
  col <- function(name) wb_col(wb, "Subject", sc[[name]], rows)
  subj <- data.frame(k = seq_len(LAB_WB$n_subjects), row = rows, id = as_text(col("id")),
                     inj = as_excel_datetime(col("inj")), inf_min = as_number(col("inf_min")),
                     pre_mbq = as_number(col("pre_mbq")), pre_dt = as_excel_datetime(col("pre_dt")),
                     res_mbq = as_number(col("res_mbq")), res_dt = as_excel_datetime(col("res_dt")),
                     sex = as_text(col("sex")), age = as_number(col("age")), weight = as_number(col("weight")),
                     stringsAsFactors = FALSE)
  other <- c("inj", "inf_min", "pre_mbq", "pre_dt", "res_mbq", "res_dt", "sex", "age", "weight")
  for (i in which(is.na(subj$id))) {
    if (any(!is.na(subj[i, other]))) wb_problem("Sheet 'Subject', row ", subj$row[i], " (subject ", subj$k[i],
                                                "): data entered but no Subject ID.")
  }
  subj <- subj[!is.na(subj$id), ]
  if (!nrow(subj)) wb_problem("Sheet 'Subject': no subject entered (column Subject ID is empty).")
  dup <- unique(subj$id[duplicated(subj$id)])
  if (length(dup)) wb_problem("Sheet 'Subject': Subject ID entered twice: ", paste(dup, collapse = ", "))
  for (i in seq_len(nrow(subj))) {
    s <- subj[i, ]
    where <- sprintf("Sheet 'Subject', row %d (subject %s)", s$row, s$id)
    if (is.na(s$inj)) wb_problem(where, ": injection date&time is empty or not a date-time.")
    if (is.na(s$inf_min) || s$inf_min < 0) wb_problem(where, ": infusion duration (min) is empty; enter 0 for a bolus.")
    if (is.na(s$pre_mbq) || s$pre_mbq <= 0) wb_problem(where, ": syringe activity before injection (MBq) is empty.")
    if (!is.na(s$sex) && !toupper(s$sex) %in% c("M", "F")) wb_problem(where, ": sex must be M or F.")
  }
  subj$pre_dt[is.na(subj$pre_dt)] <- subj$inj[is.na(subj$pre_dt)]
  subj$dose <- net_injected_activity(subj$pre_mbq, subj$pre_dt, subj$res_mbq, subj$res_dt, subj$inj, hl_h)
  bad <- subj$dose <= 0
  if (any(bad)) wb_problem("Sheet 'Subject': net injected activity is not positive for subject ",
                           paste(subj$id[bad], collapse = ", "), " (residual larger than syringe activity?).")

  # ---- schedule ----
  tp_rows <- LAB_WB$tp_hdr + seq_len(LAB_WB$n_tp)
  tp <- data.frame(i = seq_len(LAB_WB$n_tp), id = paste0("t", seq_len(LAB_WB$n_tp)),
                   label = as_text(wb_col(wb, "Schedule", "B", tp_rows)),
                   nominal = as_number(wb_col(wb, "Schedule", "C", tp_rows)), stringsAsFactors = FALSE)
  ur_rows <- LAB_WB$ur_hdr + seq_len(LAB_WB$n_urine)
  ur <- data.frame(i = seq_len(LAB_WB$n_urine), id = paste0("u", seq_len(LAB_WB$n_urine)),
                   label = as_text(wb_col(wb, "Schedule", "B", ur_rows)),
                   nom_start = as_number(wb_col(wb, "Schedule", "C", ur_rows)),
                   nom_end = as_number(wb_col(wb, "Schedule", "D", ur_rows)), stringsAsFactors = FALSE)
  half <- xor(is.na(ur$nom_start), is.na(ur$nom_end))
  if (any(half)) wb_problem("Sheet 'Schedule': urine interval ", paste(ur$id[half], collapse = ", "),
                            " needs both a nominal start and end.")
  bad <- !is.na(ur$nom_start) & ur$nom_end <= ur$nom_start
  if (any(bad)) wb_problem("Sheet 'Schedule': urine interval ", paste(ur$id[bad], collapse = ", "),
                           ": nominal end must be after the nominal start.")

  # ---- blood / plasma ----
  bc <- LAB_WB$bp_cols
  out <- list()
  for (sheet in c("blood", "plasma")) {
    for (k in seq_len(LAB_WB$n_subjects)) {
      rows <- lab_block_start(k, sheet) + 1L + seq_len(LAB_WB$n_tp)
      dt <- wb_col(wb, sheet, bc[["dt"]], rows)
      conc_raw <- as_text(wb_col(wb, sheet, bc[["conc"]], rows))
      comment <- as_text(wb_col(wb, sheet, bc[["comment"]], rows))
      used <- !is.na(as_text(dt)) | !is.na(conc_raw)
      s <- subj[subj$k == k, ]
      if (!any(used)) next
      if (!nrow(s)) wb_problem("Sheet '", sheet, "', block of subject ", k, " (row ", rows[1] - 2L,
                               "): values entered, but subject ", k, " has no Subject ID on sheet 'Subject'.")
      dt <- as_excel_datetime(dt)
      for (i in which(used)) {
        where <- sprintf("Sheet '%s', subject %s, time point t%d (row %d)", sheet, s$id, i, rows[i])
        if (is.na(dt[i])) wb_problem(where, ": sampling date&time is empty or not a date-time (type e.g. 2024-02-06 11:30).")
        if (is.na(conc_raw[i])) wb_problem(where, ": activity concentration is empty (enter the value or BLQ).")
        if (is.na(tp$nominal[i])) wb_problem(where, ": no nominal time for t", i, " on sheet 'Schedule'.")
        if (is.na(as_number(conc_raw[i])) && !toupper(conc_raw[i]) %in% BLQ_TEXTS) {
          wb_problem(where, ": activity concentration '", conc_raw[i], "' is not a number",
                     if (grepl(",", conc_raw[i])) " (use the number format of Excel, not text with a comma)" else "",
                     ". Below the quantification limit: enter BLQ.")
        }
        if (!is.na(as_number(conc_raw[i])) && as_number(conc_raw[i]) < 0) wb_problem(where, ": negative activity concentration.")
      }
      t_h <- hours_between(s$inj, dt[used])
      if (any(diff(t_h) <= 0)) wb_problem("Sheet '", sheet, "', subject ", s$id,
                                          ": sampling times are not in increasing order (check the dates).")
      if (any(abs(t_h) > 24 * 365)) wb_problem("Sheet '", sheet, "', subject ", s$id,
                                               ": a sampling date is more than a year away from the injection.")
      ids <- which(used)
      out[[length(out) + 1]] <- data.frame(
        USUBJID = s$id, MATRIX = toupper(sheet), SAMPLE_ID = sprintf("%s-%s-t%d", s$id, toupper(substr(sheet, 1, 1)), ids),
        NOMINAL_START_H = NA_real_, NOMINAL_TIME_H = tp$nominal[ids], START_TIME_H = NA_real_, TIME_H = t_h,
        CONC = conc_raw[ids], URINE_VOLUME_ML = NA_real_,
        COMMENT = paste0("sampled ", fmt_dt(dt[used]), ifelse(is.na(comment[ids]), "", paste0("; ", comment[ids]))),
        stringsAsFactors = FALSE)
    }
  }

  # ---- urine ----
  uc <- LAB_WB$ur_cols
  for (k in seq_len(LAB_WB$n_subjects)) {
    rows <- lab_block_start(k, "urine") + 1L + seq_len(LAB_WB$n_urine)
    start_dt <- as_excel_datetime(wb_col(wb, "urine", uc[["start_dt"]], rows))
    end_raw <- wb_col(wb, "urine", uc[["end_dt"]], rows)
    vol_raw <- as_text(wb_col(wb, "urine", uc[["volume"]], rows))
    conc_raw <- as_text(wb_col(wb, "urine", uc[["conc"]], rows))
    comment <- as_text(wb_col(wb, "urine", uc[["comment"]], rows))
    used <- !is.na(as_text(end_raw)) | !is.na(vol_raw) | !is.na(conc_raw)   # start may be a pre-filled formula
    s <- subj[subj$k == k, ]
    if (!any(used)) next
    if (!nrow(s)) wb_problem("Sheet 'urine', block of subject ", k, " (row ", rows[1] - 2L,
                             "): values entered, but subject ", k, " has no Subject ID on sheet 'Subject'.")
    end_dt <- as_excel_datetime(end_raw)
    if (any(used[-1] & !used[-length(used)])) {
      wb_problem("Sheet 'urine', subject ", s$id, ": empty interval row between filled rows; fill the intervals from the top.")
    }
    prev_end <- s$inj                       # default start: end of the previous collection, first: injection
    starts <- rep(as.POSIXct(NA, tz = "UTC"), length(rows))
    for (i in which(used)) {
      where <- sprintf("Sheet 'urine', subject %s, interval u%d (row %d)", s$id, i, rows[i])
      if (is.na(end_dt[i])) wb_problem(where, ": collection end date&time is empty or not a date-time.")
      if (is.na(as_number(vol_raw[i])) || as_number(vol_raw[i]) <= 0) wb_problem(where, ": urine volume (mL) is empty or not a positive number.")
      if (is.na(conc_raw[i])) wb_problem(where, ": activity concentration is empty (enter the value or BLQ).")
      if (is.na(as_number(conc_raw[i])) && !toupper(conc_raw[i]) %in% BLQ_TEXTS) {
        wb_problem(where, ": activity concentration '", conc_raw[i], "' is not a number. Below the quantification limit: enter BLQ.")
      }
      if (is.na(ur$nom_start[i])) wb_problem(where, ": no nominal interval for u", i, " on sheet 'Schedule'.")
      starts[i] <- if (!is.na(start_dt[i])) start_dt[i] else prev_end
      if (starts[i] >= end_dt[i]) wb_problem(where, ": collection end (", fmt_dt(end_dt[i]), ") is not after the start (",
                                             fmt_dt(starts[i]), ").")
      if (starts[i] < prev_end - 60) wb_problem(where, ": collection starts before the previous collection ended.")
      prev_end <- end_dt[i]
    }
    ids <- which(used)
    out[[length(out) + 1]] <- data.frame(
      USUBJID = s$id, MATRIX = "URINE", SAMPLE_ID = sprintf("%s-U-u%d", s$id, ids),
      NOMINAL_START_H = ur$nom_start[ids], NOMINAL_TIME_H = ur$nom_end[ids],
      START_TIME_H = hours_between(s$inj, starts[ids]), TIME_H = hours_between(s$inj, end_dt[ids]),
      CONC = conc_raw[ids], URINE_VOLUME_ML = as_number(vol_raw[ids]),
      COMMENT = paste0("collected ", fmt_dt(starts[ids]), " - ", fmt_dt(end_dt[ids]),
                       ifelse(is.na(comment[ids]), "", paste0("; ", comment[ids]))),
      stringsAsFactors = FALSE)
  }
  if (!length(out)) wb_problem("No samples entered on the sheets blood, plasma and urine.")
  samples <- do.call(rbind, out)
  no_samples <- setdiff(subj$id, samples$USUBJID)
  if (length(no_samples)) wb_problem("Subject ", paste(no_samples, collapse = ", "), " has no samples on blood, plasma or urine.")

  usubjid <- function(id) paste0(studyid, "-", id)
  samples$USUBJID <- usubjid(samples$USUBJID)
  samples$SAMPLE_ID <- paste0(studyid, "-", samples$SAMPLE_ID)
  samples <- cbind(STUDYID = studyid, samples, stringsAsFactors = FALSE)
  rownames(samples) <- NULL
  dosing <- data.frame(STUDYID = studyid, USUBJID = usubjid(subj$id), SEX = toupper(subj$sex), AGE = subj$age,
                       WEIGHT_KG = subj$weight, NUCLIDE = nuc$name, DRUG = drug,
                       NET_INJECTED_MBQ = subj$dose, INFUSION_DURATION_MIN = subj$inf_min,
                       INJECTION_DATETIME = format(subj$inj, "%Y-%m-%d %H:%M:%S"), stringsAsFactors = FALSE)
  list(samples = samples, dosing = dosing, study = list(studyid = studyid, drug = drug, nuclide = nuc))
}
