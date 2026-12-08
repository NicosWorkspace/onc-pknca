# Build the lab PK workbook (layout: LAB_WB in R/lab_workbook.R):
#   templates/pk_lab_workbook.xlsx          empty template for up to 12 subjects
#   data-raw/dummy_pk_lab_workbook.xlsx     the synthetic study (8 subjects) entered in the template
#
# Run from the project root:  source("templates/make_pk_lab_workbook.R")
# Rerun after changing LAB_WB or the synthetic study; bump LAB_WB$version when the layout changes.

source("R/functions.R")
source("R/lab_workbook.R")

COL <- list(req = "FFFFD9B3", opt = "FFEDEDED", calc = "FFF7F7F7", head = "FFDDEBF7", block = "FF1F4E79",
            missing = "FFFFC7CE")
DT_FMT <- "dd.mm.yyyy hh:mm"
NUC_COLS <- c("R", "S", "T", "U")   # Subject: hidden radionuclide list (name, half-life, unit, half-life in h)
NUC_FIRST_ROW <- 4L
# Typed as year-month-day, Excel recognises a date in every Windows regional format; dd.mm.yyyy only in German.
DATE_HINT <- "Dates: type e.g. 2024-02-06 11:30 (year-month-day); they are shown as 06.02.2024 11:30."

excel_serial <- function(x) as.numeric(x) / 86400 + 25569   # POSIXct (UTC wall clock) -> Excel serial

build_lab_workbook <- function(path, cfg, example = NULL) {
  wb <- openxlsx2::wb_workbook(creator = "onc-pknca")
  missing_style <- openxlsx2::create_dxfs_style(bg_fill = openxlsx2::wb_color(COL$missing),
                                                font_color = openxlsx2::wb_color("FF9C0006"))
  wb$add_style(missing_style, "missing")
  fill <- function(sheet, dims, color) wb$add_fill(sheet, dims = dims, color = openxlsx2::wb_color(color))
  unlock <- function(sheet, dims) wb$add_cell_style(sheet, dims = dims, apply_protection = "1", locked = "0")
  bold <- function(sheet, dims, ...) wb$add_font(sheet, dims = dims, bold = TRUE, ...)
  txt <- function(sheet, dims, x) wb$add_data(sheet, x = x, dims = dims, col_names = FALSE, na.strings = "")
  rng <- function(col, r1, r2 = r1) sprintf("%s%d:%s%d", col, r1, col, r2)
  date_valid <- function(sheet, dims) {
    wb$add_data_validation(sheet, dims = dims, type = "date", operator = "between",
                           value = as.Date(c("2000-01-01", "2099-12-31")), error_title = "Date and time",
                           error = paste("Type date and time as year-month-day, e.g. 2024-02-06 11:30 (works on every PC;",
                                         "06.02.2024 11:30 only with German Windows settings)."),
                           prompt_title = "Date and time", prompt = "e.g. 2024-02-06 11:30 (year-month-day)")
    wb$add_numfmt(sheet, dims = dims, numfmt = DT_FMT)
  }
  num_valid <- function(sheet, dims, what) {
    wb$add_data_validation(sheet, dims = dims, type = "decimal", operator = "greaterThanOrEqual", value = 0,
                           error_title = what, error = "Enter a number (0 or larger)")
  }


  # ---- Subject ---------------------------------------------------------------------------------
  s <- "Subject"
  wb$add_worksheet(s, grid_lines = FALSE)
  txt(s, "A1", "PK workbook - study and subjects (up to 12 subjects)")
  bold(s, "A1", size = 14)
  txt(s, LAB_WB$version_cell, LAB_WB$version)
  wb$add_font(s, dims = LAB_WB$version_cell, color = openxlsx2::wb_color("FF808080"), size = 8)
  txt(s, "A2", paste("Orange = fill in, grey = optional, white = calculated. One row per subject;",
                     "the subject number links the row to the blocks on the sheets blood, plasma and urine.", DATE_HINT))
  wb$add_font(s, dims = "A2", italic = TRUE)
  st <- LAB_WB$study
  txt(s, paste0("A", st[["studyid"]]), c("Study ID", "Drug", "Radionuclide", "t½phys (h)"))
  bold(s, rng("A", st[["studyid"]], st[["half_life_h"]]))
  # Radionuclide: chosen from the list (config/nuclides.csv, ICRP Publication 107), kept in the hidden
  # columns NUC_COLS of this sheet. t½phys (h) is looked up for the display formulas; R takes the
  # half-life from config/nuclides.csv, not from the workbook.
  nuc <- read_nuclides()
  nr <- NUC_FIRST_ROW + seq_len(nrow(nuc)) - 1
  nuc_rng <- sprintf("$%s$%d:$%s$%d", NUC_COLS[1], min(nr), NUC_COLS[4], max(nr))
  txt(s, sprintf("%s%d", NUC_COLS[1], NUC_FIRST_ROW - 1), "Radionuclide list (ICRP Publication 107, Table A.1)")
  wb$add_data(s, x = data.frame(nuc$NUCLIDE, nuc$HALF_LIFE, nuc$HALF_LIFE_UNIT, nuc$HALF_LIFE_H),
              dims = sprintf("%s%d", NUC_COLS[1], NUC_FIRST_ROW), col_names = FALSE)
  wb$set_col_widths(s, cols = NUC_COLS, widths = 10, hidden = TRUE)
  nb <- paste0("B", st[["nuclide"]])
  wb$add_data_validation(s, dims = nb, type = "list",
                         value = sprintf("$%s$%d:$%s$%d", NUC_COLS[1], min(nr), NUC_COLS[1], max(nr)),
                         error_title = "Radionuclide", error = "Choose the radionuclide from the list.",
                         prompt_title = "Radionuclide", prompt = "Choose from the list")
  wb$add_formula(s, x = sprintf('=IFERROR(VLOOKUP(%s,%s,4,FALSE),"")', nb, nuc_rng), dims = paste0("B", st[["half_life_h"]]))
  wb$add_numfmt(s, dims = paste0("B", st[["half_life_h"]]), numfmt = "0.000")
  txt(s, paste0("C", st[["nuclide"]]), "choose from the list")
  wb$add_formula(s, x = sprintf('=IFERROR(%1$s&": "&VLOOKUP(%1$s,%2$s,2,FALSE)&" "&VLOOKUP(%1$s,%2$s,3,FALSE)&" (ICRP 107)","")', nb, nuc_rng),
                 dims = paste0("C", st[["half_life_h"]]))
  wb$add_font(s, dims = rng("C", st[["nuclide"]], st[["half_life_h"]]), italic = TRUE, color = openxlsx2::wb_color("FF808080"))
  fill(s, rng("B", st[["studyid"]], st[["nuclide"]]), COL$req)
  unlock(s, rng("B", st[["studyid"]], st[["nuclide"]]))
  wb$add_numfmt(s, dims = rng("B", st[["studyid"]], st[["drug"]]), numfmt = "@")

  sc <- LAB_WB$subj_cols
  hdr <- LAB_WB$subj_hdr
  rows <- hdr + seq_len(LAB_WB$n_subjects)
  r1 <- min(rows); r2 <- max(rows)
  heads <- c("No.", "Subject ID", "Injection date&time (start)", "Infusion duration (min), 0 = bolus",
             "Syringe activity before injection (MBq)", "Syringe measured at (empty = at injection)",
             "Residual activity after injection (MBq), syringe + line", "Residual measured at (empty = at injection)",
             "Net injected activity at injection (MBq)", "Sex (M/F)", "Age (years)", "Body weight (kg)", "Comment")
  wb$add_data(s, x = as.data.frame(t(heads)), dims = paste0("A", hdr), col_names = FALSE)
  bold(s, sprintf("A%d:M%d", hdr, hdr))
  fill(s, sprintf("A%d:M%d", hdr, hdr), COL$head)
  wb$add_cell_style(s, dims = sprintf("A%d:M%d", hdr, hdr), wrap_text = "1", vertical = "top")
  wb$set_row_heights(s, rows = hdr, heights = 48)
  txt(s, paste0("A", r1), seq_len(LAB_WB$n_subjects))
  bold(s, rng("A", r1, r2))
  for (c in c("id", "inj", "inf_min", "pre_mbq")) fill(s, rng(sc[[c]], r1, r2), COL$req)
  for (c in c("pre_dt", "res_mbq", "res_dt", "sex", "age", "weight", "comment")) fill(s, rng(sc[[c]], r1, r2), COL$opt)
  unlock(s, sprintf("B%d:H%d", r1, r2)); unlock(s, sprintf("J%d:M%d", r1, r2))
  wb$add_numfmt(s, dims = rng(sc[["id"]], r1, r2), numfmt = "@")
  for (c in c("inj", "pre_dt", "res_dt")) date_valid(s, rng(sc[[c]], r1, r2))
  for (c in c("inf_min", "pre_mbq", "res_mbq", "age", "weight")) num_valid(s, rng(sc[[c]], r1, r2), "Number")
  wb$add_data_validation(s, dims = rng(sc[["sex"]], r1, r2), type = "list", value = '"M,F"',
                         error_title = "Sex", error = "M or F")
  hlc <- sprintf("$B$%d", st[["half_life_h"]])
  net <- sprintf('=IF(OR(B%1$d="",E%1$d=""),"",E%1$d*IF(F%1$d="",1,EXP(-LN(2)/%2$s*(C%1$d-F%1$d)*24))-IF(G%1$d="",0,G%1$d)*IF(H%1$d="",1,EXP(LN(2)/%2$s*(H%1$d-C%1$d)*24)))',
                 rows, hlc)
  for (i in seq_along(rows)) wb$add_formula(s, x = net[i], dims = paste0(sc[["net"]], rows[i]))
  wb$add_numfmt(s, dims = rng(sc[["net"]], r1, r2), numfmt = "0.00")
  for (c in c("inj", "inf_min", "pre_mbq")) {
    wb$add_conditional_formatting(s, dims = rng(sc[[c]], r1, r2), rule = sprintf('AND($B%d<>"",%s%d="")', r1, sc[[c]], r1),
                                  style = "missing")
  }
  wb$set_col_widths(s, cols = 1:13, widths = c(12, 14, 18, 14, 16, 18, 18, 18, 16, 9, 9, 10, 30))
  wb$freeze_pane(s, first_active_row = hdr + 1)

  # ---- Schedule --------------------------------------------------------------------------------
  p <- "Schedule"
  wb$add_worksheet(p, grid_lines = FALSE)
  txt(p, "A1", "Sampling schedule (nominal times from the protocol, the same for all subjects)")
  bold(p, "A1", size = 14)
  txt(p, "A2", paste("Enter only the time points and intervals that are used. Row t1 belongs to the first row of",
                     "every block on blood / plasma, u1 to the first row of every block on urine, and so on."))
  wb$add_font(p, dims = "A2", italic = TRUE)
  th <- LAB_WB$tp_hdr
  tr <- th + seq_len(LAB_WB$n_tp)
  txt(p, paste0("A", th - 1), "Blood / plasma")
  bold(p, paste0("A", th - 1))
  wb$add_data(p, x = as.data.frame(t(c("Time point", "Label (optional)", "Nominal time post-injection (h)"))),
              dims = paste0("A", th), col_names = FALSE)
  txt(p, paste0("A", min(tr)), paste0("t", seq_len(LAB_WB$n_tp)))
  uh <- LAB_WB$ur_hdr
  ur <- uh + seq_len(LAB_WB$n_urine)
  txt(p, paste0("A", uh - 1), "Urine collection intervals")
  bold(p, paste0("A", uh - 1))
  wb$add_data(p, x = as.data.frame(t(c("Interval", "Label (optional)", "Nominal start (h)", "Nominal end (h)"))),
              dims = paste0("A", uh), col_names = FALSE)
  txt(p, paste0("A", min(ur)), paste0("u", seq_len(LAB_WB$n_urine)))
  for (h in c(sprintf("A%d:C%d", th, th), sprintf("A%d:D%d", uh, uh))) { bold(p, h); fill(p, h, COL$head) }
  bold(p, rng("A", min(tr), max(tr))); bold(p, rng("A", min(ur), max(ur)))
  fill(p, rng("C", min(tr), max(tr)), COL$req); fill(p, rng("B", min(tr), max(tr)), COL$opt)
  fill(p, sprintf("C%d:D%d", min(ur), max(ur)), COL$req); fill(p, rng("B", min(ur), max(ur)), COL$opt)
  unlock(p, sprintf("B%d:C%d", min(tr), max(tr))); unlock(p, sprintf("B%d:D%d", min(ur), max(ur)))
  wb$add_data_validation(p, dims = rng("C", min(tr), max(tr)), type = "decimal", operator = "between",
                         value = c(-48, 1e5), error_title = "Nominal time", error = "Enter hours after injection")
  num_valid(p, sprintf("C%d:D%d", min(ur), max(ur)), "Nominal time")
  wb$set_col_widths(p, cols = 1:4, widths = c(14, 22, 20, 18))
  wb$add_cell_style(p, dims = sprintf("A%d:D%d", uh, uh), wrap_text = "1")
  wb$add_cell_style(p, dims = sprintf("A%d:C%d", th, th), wrap_text = "1")

  # ---- blood / plasma --------------------------------------------------------------------------
  bc <- LAB_WB$bp_cols
  subj_ref <- function(k, col) sprintf("Subject!$%s$%d", LAB_WB$subj_cols[[col]], LAB_WB$subj_hdr + k)
  for (sheet in c("blood", "plasma")) {
    wb$add_worksheet(sheet, grid_lines = FALSE)
    txt(sheet, "A1", sprintf("%s: activity concentration per sample, one block per subject", sheet))
    bold(sheet, "A1", size = 14)
    txt(sheet, "A2", paste("Enter sampling date&time and the activity concentration at sampling time (not decay-corrected",
                           "to injection; BLQ if below the quantification limit). Leave unused rows empty.", DATE_HINT))
    wb$add_font(sheet, dims = "A2", italic = TRUE)
    heads <- c("Time point", "Nominal time (h)", "Sampling date&time", "Time post-injection (h)",
               "Activity concentration at sampling (kBq/mL)", "Decay-corrected to injection (kBq/mL)", "Comment")
    for (k in seq_len(LAB_WB$n_subjects)) {
      b <- lab_block_start(k, sheet)
      d1 <- b + 2L; d2 <- b + 1L + LAB_WB$n_tp
      txt(sheet, paste0("A", b), sprintf("Subject %d", k))
      txt(sheet, paste0("B", b), "Subject ID")
      wb$add_formula(sheet, x = sprintf('=IF(%s="","(not used)",%s)', subj_ref(k, "id"), subj_ref(k, "id")), dims = paste0("C", b))
      txt(sheet, paste0("D", b), "Injection")
      wb$add_formula(sheet, x = sprintf('=IF(%s="","",%s)', subj_ref(k, "inj"), subj_ref(k, "inj")), dims = paste0("E", b))
      wb$add_numfmt(sheet, dims = paste0("E", b), numfmt = DT_FMT)
      bold(sheet, sprintf("A%d:E%d", b, b), color = openxlsx2::wb_color("FFFFFFFF"))
      fill(sheet, sprintf("A%d:G%d", b, b), COL$block)
      wb$add_data(sheet, x = as.data.frame(t(heads)), dims = paste0("A", b + 1L), col_names = FALSE)
      bold(sheet, sprintf("A%d:G%d", b + 1L, b + 1L))
      fill(sheet, sprintf("A%d:G%d", b + 1L, b + 1L), COL$head)
      wb$add_cell_style(sheet, dims = sprintf("A%d:G%d", b + 1L, b + 1L), wrap_text = "1", vertical = "top")
      for (i in seq_len(LAB_WB$n_tp)) {
        r <- b + 1L + i; sr <- LAB_WB$tp_hdr + i
        wb$add_formula(sheet, x = sprintf("=Schedule!$A$%d", sr), dims = paste0(bc[["tp"]], r))
        wb$add_formula(sheet, x = sprintf('=IF(Schedule!$C$%1$d="","",Schedule!$C$%1$d)', sr), dims = paste0(bc[["nominal"]], r))
        wb$add_formula(sheet, x = sprintf('=IF(OR(C%1$d="",$E$%2$d=""),"",(C%1$d-$E$%2$d)*24)', r, b), dims = paste0(bc[["time_h"]], r))
        wb$add_formula(sheet, x = sprintf('=IF(OR(D%1$d="",E%1$d=""),"",IF(ISNUMBER(E%1$d),E%1$d*EXP(LN(2)/Subject!%2$s*D%1$d),E%1$d))',
                                          r, sprintf("$B$%d", LAB_WB$study[["half_life_h"]])), dims = paste0(bc[["conc_dc"]], r))
      }
      fill(sheet, rng(bc[["dt"]], d1, d2), COL$req); fill(sheet, rng(bc[["conc"]], d1, d2), COL$req)
      fill(sheet, rng(bc[["comment"]], d1, d2), COL$opt)
      unlock(sheet, rng(bc[["dt"]], d1, d2)); unlock(sheet, rng(bc[["conc"]], d1, d2)); unlock(sheet, rng(bc[["comment"]], d1, d2))
      date_valid(sheet, rng(bc[["dt"]], d1, d2))
      wb$add_numfmt(sheet, dims = rng(bc[["time_h"]], d1, d2), numfmt = "0.00")
      wb$add_numfmt(sheet, dims = rng(bc[["conc_dc"]], d1, d2), numfmt = "0.000")
      wb$add_conditional_formatting(sheet, dims = rng(bc[["conc"]], d1, d2), rule = sprintf('AND($C%d<>"",$E%d="")', d1, d1), style = "missing")
      wb$add_conditional_formatting(sheet, dims = rng(bc[["dt"]], d1, d2), rule = sprintf('AND($E%d<>"",$C%d="")', d1, d1), style = "missing")
    }
    wb$set_col_widths(sheet, cols = 1:7, widths = c(11, 11, 18, 12, 18, 18, 30))
  }

  # ---- urine -----------------------------------------------------------------------------------
  uc <- LAB_WB$ur_cols
  u <- "urine"
  wb$add_worksheet(u, grid_lines = FALSE)
  txt(u, "A1", "urine: collection intervals, one block per subject")
  bold(u, "A1", size = 14)
  txt(u, "A2", paste("Enter per collection: end date&time, total volume and activity concentration at the end of",
                     "collection (not decay-corrected to injection). The start is pre-filled with the end of the",
                     "previous collection (first: injection); overwrite it if different.", DATE_HINT))
  wb$add_font(u, dims = "A2", italic = TRUE)
  heads <- c("Interval", "Nominal start (h)", "Nominal end (h)", "Collection start date&time", "Collection end date&time",
             "Start post-injection (h)", "End post-injection (h)", "Total urine volume (mL)",
             "Activity concentration at end of collection (kBq/mL)", "Decay-corrected to injection (kBq/mL)", "Comment")
  for (k in seq_len(LAB_WB$n_subjects)) {
    b <- lab_block_start(k, u)
    d1 <- b + 2L; d2 <- b + 1L + LAB_WB$n_urine
    txt(u, paste0("A", b), sprintf("Subject %d", k))
    txt(u, paste0("B", b), "Subject ID")
    wb$add_formula(u, x = sprintf('=IF(%s="","(not used)",%s)', subj_ref(k, "id"), subj_ref(k, "id")), dims = paste0("C", b))
    txt(u, paste0("D", b), "Injection")
    wb$add_formula(u, x = sprintf('=IF(%s="","",%s)', subj_ref(k, "inj"), subj_ref(k, "inj")), dims = paste0("E", b))
    wb$add_numfmt(u, dims = paste0("E", b), numfmt = DT_FMT)
    bold(u, sprintf("A%d:E%d", b, b), color = openxlsx2::wb_color("FFFFFFFF"))
    fill(u, sprintf("A%d:K%d", b, b), COL$block)
    wb$add_data(u, x = as.data.frame(t(heads)), dims = paste0("A", b + 1L), col_names = FALSE)
    bold(u, sprintf("A%d:K%d", b + 1L, b + 1L))
    fill(u, sprintf("A%d:K%d", b + 1L, b + 1L), COL$head)
    wb$add_cell_style(u, dims = sprintf("A%d:K%d", b + 1L, b + 1L), wrap_text = "1", vertical = "top")
    for (i in seq_len(LAB_WB$n_urine)) {
      r <- b + 1L + i; sr <- LAB_WB$ur_hdr + i
      wb$add_formula(u, x = sprintf("=Schedule!$A$%d", sr), dims = paste0(uc[["id"]], r))
      wb$add_formula(u, x = sprintf('=IF(Schedule!$C$%1$d="","",Schedule!$C$%1$d)', sr), dims = paste0(uc[["nom_start"]], r))
      wb$add_formula(u, x = sprintf('=IF(Schedule!$D$%1$d="","",Schedule!$D$%1$d)', sr), dims = paste0(uc[["nom_end"]], r))
      prev <- if (i == 1) sprintf("$E$%d", b) else sprintf("E%d", r - 1L)
      wb$add_formula(u, x = sprintf('=IF(OR(%1$s="",E%2$d=""),"",%1$s)', prev, r), dims = paste0(uc[["start_dt"]], r))
      wb$add_formula(u, x = sprintf('=IF(OR(D%1$d="",$E$%2$d=""),"",(D%1$d-$E$%2$d)*24)', r, b), dims = paste0(uc[["start_h"]], r))
      wb$add_formula(u, x = sprintf('=IF(OR(E%1$d="",$E$%2$d=""),"",(E%1$d-$E$%2$d)*24)', r, b), dims = paste0(uc[["end_h"]], r))
      wb$add_formula(u, x = sprintf('=IF(OR(G%1$d="",I%1$d=""),"",IF(ISNUMBER(I%1$d),I%1$d*EXP(LN(2)/Subject!%2$s*G%1$d),I%1$d))',
                                    r, sprintf("$B$%d", LAB_WB$study[["half_life_h"]])), dims = paste0(uc[["conc_dc"]], r))
    }
    fill(u, rng(uc[["start_dt"]], d1, d2), COL$opt)
    for (c in c("end_dt", "volume", "conc")) fill(u, rng(uc[[c]], d1, d2), COL$req)
    fill(u, rng(uc[["comment"]], d1, d2), COL$opt)
    unlock(u, sprintf("D%d:E%d", d1, d2)); unlock(u, sprintf("H%d:I%d", d1, d2)); unlock(u, rng(uc[["comment"]], d1, d2))
    date_valid(u, sprintf("D%d:E%d", d1, d2))
    num_valid(u, rng(uc[["volume"]], d1, d2), "Urine volume")
    wb$add_numfmt(u, dims = sprintf("F%d:G%d", d1, d2), numfmt = "0.00")
    wb$add_numfmt(u, dims = rng(uc[["conc_dc"]], d1, d2), numfmt = "0.000")
    for (c in c("volume", "conc")) {
      wb$add_conditional_formatting(u, dims = rng(uc[[c]], d1, d2), rule = sprintf('AND($E%d<>"",%s%d="")', d1, uc[[c]], d1), style = "missing")
    }
  }
  wb$set_col_widths(u, cols = 1:11, widths = c(10, 10, 10, 18, 18, 11, 11, 11, 18, 18, 30))

  # ---- example data ----------------------------------------------------------------------------
  if (!is.null(example)) fill_example(wb, example)

  for (sh in c("Subject", "Schedule", "blood", "plasma", "urine")) {
    wb$protect_worksheet(sh, protect = TRUE,
                         properties = c("formatCells", "formatColumns", "formatRows", "insertColumns",
                                        "insertRows", "deleteColumns", "deleteRows", "sort", "autoFilter"))
  }
  wb$set_active_sheet("Subject")
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  wb$save(path)
  invisible(path)
}

# Enter a study (concentrations format, CONC decay-corrected to injection) into the workbook, the way
# a user would: date-times from an assumed injection time, concentrations back to sampling time.
fill_example <- function(wb, ex) {
  put_num <- function(sheet, cell, x) if (!is.na(x)) wb$add_data(sheet, x = x, dims = cell, col_names = FALSE)
  put_txt <- function(sheet, cell, x) if (!is.na(x) && nzchar(x)) wb$add_data(sheet, x = x, dims = cell, col_names = FALSE)
  hl <- ex$half_life_h
  st <- LAB_WB$study
  put_txt("Subject", paste0("B", st[["studyid"]]), ex$studyid)
  put_txt("Subject", paste0("B", st[["drug"]]), ex$drug)
  put_txt("Subject", paste0("B", st[["nuclide"]]), ex$nuclide)
  conc <- ex$samples
  bp_nom <- sort(unique(conc$NOMINAL_TIME_H[conc$MATRIX != "URINE"]))
  ur_nom <- unique(conc[conc$MATRIX == "URINE", c("NOMINAL_START_H", "NOMINAL_TIME_H")])
  ur_nom <- ur_nom[order(ur_nom$NOMINAL_START_H), ]
  stopifnot(length(bp_nom) <= LAB_WB$n_tp, nrow(ur_nom) <= LAB_WB$n_urine)
  for (i in seq_along(bp_nom)) {
    r <- LAB_WB$tp_hdr + i
    put_txt("Schedule", paste0("B", r), if (bp_nom[i] == 0) "pre-dose" else sprintf("%g h", bp_nom[i]))
    put_num("Schedule", paste0("C", r), bp_nom[i])
  }
  for (i in seq_len(nrow(ur_nom))) {
    r <- LAB_WB$ur_hdr + i
    put_txt("Schedule", paste0("B", r), sprintf("%g-%g h", ur_nom$NOMINAL_START_H[i], ur_nom$NOMINAL_TIME_H[i]))
    put_num("Schedule", paste0("C", r), ur_nom$NOMINAL_START_H[i])
    put_num("Schedule", paste0("D", r), ur_nom$NOMINAL_TIME_H[i])
  }
  sc <- LAB_WB$subj_cols
  for (k in seq_len(nrow(ex$dosing))) {
    d <- ex$dosing[k, ]
    r <- LAB_WB$subj_hdr + k
    inj <- ex$injection[k]
    put_txt("Subject", paste0(sc[["id"]], r), sub(".*-", "", d$USUBJID))
    put_num("Subject", paste0(sc[["inj"]], r), excel_serial(inj))
    put_num("Subject", paste0(sc[["inf_min"]], r), d$INFUSION_DURATION_MIN)
    put_num("Subject", paste0(sc[["pre_mbq"]], r), d$NET_INJECTED_MBQ)
    put_txt("Subject", paste0(sc[["sex"]], r), d$SEX)
    put_num("Subject", paste0(sc[["age"]], r), d$AGE)
    put_num("Subject", paste0(sc[["weight"]], r), d$WEIGHT_KG)
    for (sheet in c("blood", "plasma", "urine")) {
      x <- conc[conc$USUBJID == d$USUBJID & conc$MATRIX == toupper(sheet), ]
      b <- lab_block_start(k, sheet)
      for (j in seq_len(nrow(x))) {
        if (sheet == "urine") {
          i <- match(x$NOMINAL_START_H[j], ur_nom$NOMINAL_START_H)
          r <- b + 1L + i
          put_num(sheet, paste0(LAB_WB$ur_cols[["start_dt"]], r), excel_serial(inj + x$START_TIME_H[j] * 3600))
          put_num(sheet, paste0(LAB_WB$ur_cols[["end_dt"]], r), excel_serial(inj + x$TIME_H[j] * 3600))
          put_num(sheet, paste0(LAB_WB$ur_cols[["volume"]], r), x$URINE_VOLUME_ML[j])
          ccol <- LAB_WB$ur_cols[["conc"]]
        } else {
          i <- match(x$NOMINAL_TIME_H[j], bp_nom)
          r <- b + 1L + i
          put_num(sheet, paste0(LAB_WB$bp_cols[["dt"]], r), excel_serial(inj + x$TIME_H[j] * 3600))
          ccol <- LAB_WB$bp_cols[["conc"]]
        }
        v <- suppressWarnings(as.numeric(x$CONC[j]))
        if (is.na(v)) {
          put_txt(sheet, paste0(ccol, r), x$CONC[j])
        } else {
          put_num(sheet, paste0(ccol, r), signif(decay_correct(v, t_measured = 0, t_reference = x$TIME_H[j], half_life_h = hl), 8))
        }
      }
    }
  }
}

cfg <- load_config("config/config.yml")
build_lab_workbook("templates/pk_lab_workbook.xlsx", cfg)
message("wrote templates/pk_lab_workbook.xlsx")

dummy_conc <- read_input("data-raw/dummy_concentrations.csv", numeric = INPUT_NUMERIC$concentrations)
dummy_dose <- read_input("data-raw/dummy_dosing_concentrations.csv", numeric = INPUT_NUMERIC$concentrations_dosing)
# Injection of subject k on 04.03.2024 08:00 + (k-1) weeks; sample date-times = injection + TIME_H.
example <- list(studyid = cfg$study$studyid, drug = cfg$study$drug, nuclide = cfg$nuclide$name,
                half_life_h = cfg$nuclide$half_life_h,
                samples = dummy_conc, dosing = dummy_dose,
                injection = as.POSIXct("2024-03-04 08:00:00", tz = "UTC") + (seq_len(nrow(dummy_dose)) - 1) * 7 * 86400)
build_lab_workbook("data-raw/dummy_pk_lab_workbook.xlsx", cfg, example)
message("wrote data-raw/dummy_pk_lab_workbook.xlsx")
