# Lab PK workbook (R/lab_workbook.R): the synthetic study entered in the workbook
# (data-raw/dummy_pk_lab_workbook.xlsx, made by templates/make_pk_lab_workbook.R) must give the same
# data as the CSV it was made from, and input errors must stop with a message naming the place.

example_wb <- file.path(project_root, "data-raw", "dummy_pk_lab_workbook.xlsx")
cfg <- load_config(file.path(project_root, "config", "config.yml"))

ref_conc <- function() read_input(file.path(project_root, "data-raw", "dummy_concentrations.csv"),
                                  numeric = INPUT_NUMERIC$concentrations)
ref_dose <- function() read_input(file.path(project_root, "data-raw", "dummy_dosing_concentrations.csv"),
                                  numeric = INPUT_NUMERIC$concentrations_dosing)

# Example workbook modified by `edit(wb)`, saved to a temp file; returns the path.
edited_wb <- function(edit) {
  wb <- openxlsx2::wb_load(example_wb)
  edit(wb)
  path <- tempfile(fileext = ".xlsx")
  wb$save(path)
  path
}
clear <- function(wb, sheet, dims) wb$clean_sheet(sheet, dims = dims, numbers = TRUE, characters = TRUE,
                                                   styles = FALSE, merged_cells = FALSE)

test_that("the template and the example have the expected layout version", {
  for (f in c(example_wb, file.path(project_root, "templates", "pk_lab_workbook.xlsx"))) {
    wb <- openxlsx2::wb_load(f)
    expect_equal(as_text(wb_cell(wb, "Subject", LAB_WB$version_cell)), LAB_WB$version)
    expect_setequal(openxlsx2::wb_get_sheet_names(wb), c("Subject", "Schedule", "blood", "plasma", "urine"))
  }
})

test_that("the example workbook reproduces the synthetic study", {
  x <- read_lab_workbook(example_wb, cfg)
  ref <- ref_conc()
  expect_equal(nrow(x$samples), nrow(ref))
  m <- merge(ref, x$samples, by = c("USUBJID", "MATRIX", "NOMINAL_TIME_H"), suffixes = c(".ref", ".wb"))
  expect_equal(nrow(m), nrow(ref))
  # the CSV has times to 1e-4 h (0.36 s), the workbook date-times to the second
  expect_equal(m$TIME_H.wb, m$TIME_H.ref, tolerance = 1e-4, scale = 1)
  u <- m$MATRIX == "URINE"
  expect_equal(m$START_TIME_H.wb[u], m$START_TIME_H.ref[u], tolerance = 1e-4, scale = 1)
  expect_equal(m$NOMINAL_START_H.wb[u], m$NOMINAL_START_H.ref[u])
  expect_equal(m$URINE_VOLUME_ML.wb[u], m$URINE_VOLUME_ML.ref[u])
  # workbook: at sampling time; CSV: decay-corrected to injection
  c_ref <- suppressWarnings(as.numeric(m$CONC.ref))
  c_wb <- suppressWarnings(as.numeric(m$CONC.wb))
  expect_identical(is.na(c_wb), is.na(c_ref))
  expect_equal(decay_correct(c_wb, t_measured = m$TIME_H.wb, t_reference = 0, half_life_h = cfg$nuclide$half_life_h),
               c_ref, tolerance = 1e-6)
  expect_identical(m$CONC.wb[is.na(c_wb)], m$CONC.ref[is.na(c_ref)])           # BLQ texts kept
  d <- merge(ref_dose(), x$dosing, by = "USUBJID", suffixes = c(".ref", ".wb"))
  expect_equal(nrow(d), nrow(ref_dose()))
  expect_equal(d$NET_INJECTED_MBQ.wb, d$NET_INJECTED_MBQ.ref)
  expect_equal(d$INFUSION_DURATION_MIN.wb, d$INFUSION_DURATION_MIN.ref)
  expect_identical(d$SEX.wb, d$SEX.ref)
})

test_that("workbook input gives the same ADNCA as the CSV input", {
  x <- read_lab_workbook(example_wb, cfg)
  dir <- tempfile("wbin"); dir.create(dir)
  f_conc <- file.path(dir, "conc.csv"); f_dose <- file.path(dir, "dose.csv")
  utils::write.csv(x$samples, f_conc, row.names = FALSE, na = "")
  utils::write.csv(x$dosing, f_dose, row.names = FALSE, na = "")
  from_wb <- run_preprocess_copy(list(input = list(format = "concentrations", concentrations = f_conc,
                                                   concentrations_dosing = f_dose, conc_unit = "kBq/mL",
                                                   decay_corrected_to_injection = FALSE)))
  from_csv <- run_preprocess_copy(list(input = list(format = "concentrations")))
  key <- c("USUBJID", "PCSPEC", "NFRLT")
  from_wb <- from_wb[do.call(order, from_wb[key]), ]
  from_csv <- from_csv[do.call(order, from_csv[key]), ]
  expect_equal(from_wb[key], from_csv[key], ignore_attr = TRUE)
  for (v in c("AVAL", "AFRLT", "AEFRLT", "DOSEA", "VOLUME")) {
    expect_equal(from_wb[[v]], from_csv[[v]], tolerance = 1e-6, label = v)
  }
  expect_identical(from_wb$BLQFL, from_csv$BLQFL)
})

test_that("input problems stop with a message naming sheet, subject and row", {
  b1 <- lab_block_start(1, "blood")
  expect_error(read_lab_workbook(edited_wb(function(wb) clear(wb, "blood", sprintf("E%d", b1 + 3))), cfg),
               "Sheet 'blood', subject 001, time point t2 .*concentration is empty")
  expect_error(read_lab_workbook(edited_wb(function(wb) wb$add_data("blood", x = "n.a.", dims = sprintf("E%d", b1 + 3))), cfg),
               "'n.a.' is not a number")
  expect_error(read_lab_workbook(edited_wb(function(wb) clear(wb, "Subject", sprintf("B%d", LAB_WB$subj_hdr + 2))), cfg),
               "row 11 [(]subject 2[)]: data entered but no Subject ID")
  expect_error(read_lab_workbook(edited_wb(function(wb) {
    wb$add_data("plasma", x = 5, dims = sprintf("E%d", lab_block_start(12, "plasma") + 2))
  }), cfg), "block of subject 12 .*has no Subject ID")
  expect_error(read_lab_workbook(edited_wb(function(wb) {
    wb$add_data("blood", x = 45355, dims = sprintf("C%d", b1 + 4))   # 04.03.2024 00:00, before t2
  }), cfg), "not in increasing order")
  expect_error(read_lab_workbook(edited_wb(function(wb) clear(wb, "Schedule", sprintf("C%d", LAB_WB$tp_hdr + 2))), cfg),
               "no nominal time for t2")
  expect_error(read_lab_workbook(edited_wb(function(wb) clear(wb, "urine", sprintf("H%d", lab_block_start(1, "urine") + 3))), cfg),
               "Sheet 'urine', subject 001, interval u2 .*urine volume")
  expect_error(read_lab_workbook(edited_wb(function(wb) wb$add_data("Subject", x = "Xx-999", dims = "B6")), cfg),
               "radionuclide 'Xx-999' [(]cell B6[)] is not in the nuclide list")
  expect_error(read_lab_workbook(edited_wb(function(wb) clear(wb, "Subject", "B6")), cfg),
               "choose the radionuclide in cell B6")
  expect_error(read_lab_workbook(edited_wb(function(wb) wb$add_data("Subject", x = "old", dims = LAB_WB$version_cell)), cfg),
               "different template version")
  expect_error(read_lab_workbook(tempfile(fileext = ".xlsx"), cfg), "was not found")
})

test_that("the radionuclide chosen in the workbook sets the half-life (from config/nuclides.csv)", {
  lu <- read_lab_workbook(example_wb, cfg)
  expect_equal(lu$study$nuclide$name, "Lu-177")
  expect_equal(unique(lu$dosing$NUCLIDE), "Lu-177")
  cu <- read_lab_workbook(edited_wb(function(wb) wb$add_data("Subject", x = "64Cu", dims = "B6")), cfg)
  expect_equal(cu$study$nuclide[c("name", "half_life", "half_life_unit")],
               list(name = "Cu-64", half_life = 12.7, half_life_unit = "h"))
  expect_match(cu$study$nuclide$source, "ICRP Publication 107 .*p. 40")
  # The concentrations are entered as measured (decay-corrected later in R/preprocess.R); in the
  # workbook only the net dose uses the half-life: syringe 100 MBq measured 2 h before injection.
  expect_equal(cu$samples, lu$samples)
  r <- LAB_WB$subj_hdr + 1
  sc <- LAB_WB$subj_cols
  inj <- as_excel_datetime(wb_cell(openxlsx2::wb_load(example_wb), "Subject", paste0(sc[["inj"]], r)))
  syringe <- function(nuclide) edited_wb(function(wb) {
    wb$add_data("Subject", x = nuclide, dims = "B6")
    wb$add_data("Subject", x = 100, dims = paste0(sc[["pre_mbq"]], r))
    wb$add_data("Subject", x = as.numeric(inj - 2 * 3600) / 86400 + 25569, dims = paste0(sc[["pre_dt"]], r))
    clear(wb, "Subject", paste0(sc[["res_mbq"]], r, ":", sc[["res_dt"]], r))
  })
  for (n in c("Cu-64", "Lu-177")) {
    expect_equal(read_lab_workbook(syringe(n), cfg)$dosing$NET_INJECTED_MBQ[1],
                 100 * exp(-log(2) / lookup_nuclide(n)$half_life / c(h = 1, d = 24)[[lookup_nuclide(n)$half_life_unit]] * 2),
                 tolerance = 1e-6)
  }
})

test_that("workbooks of layout version 1 (nuclide typed as text) are still read", {
  v1 <- read_lab_workbook(edited_wb(function(wb) wb$add_data("Subject", x = "onc-pknca PK workbook 1",
                                                             dims = LAB_WB$version_cell)), cfg)
  expect_equal(v1, read_lab_workbook(example_wb, cfg))
})
