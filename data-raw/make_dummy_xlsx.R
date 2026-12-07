# Write the SYNTHETIC "concentrations" dataset as one workbook, the way site data arrive after
# manual transfer to Excel: data-raw/dummy_pk_input.xlsx with sheets CONCENTRATIONS and DOSING.
# tests/testthat/test-input-formats.R checks that it gives the same ADNCA as the CSV files.
#
# Run from the project root (after data-raw/make_dummy_concentrations.R):
#   source("data-raw/make_dummy_xlsx.R")

source("R/functions.R")
source("R/io.R")

write_input_xlsx(
  list(
    CONCENTRATIONS = read_input("data-raw/dummy_concentrations.csv"),
    DOSING = read_input("data-raw/dummy_dosing_concentrations.csv")
  ),
  "data-raw/dummy_pk_input.xlsx",
  numeric = list(CONCENTRATIONS = INPUT_NUMERIC$concentrations, DOSING = INPUT_NUMERIC$concentrations_dosing),
  columns = INPUT_XLSX_COLUMNS
)
message("wrote data-raw/dummy_pk_input.xlsx")
