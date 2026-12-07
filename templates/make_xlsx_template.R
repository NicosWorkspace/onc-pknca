# Build templates/pk_input_template.xlsx (format "concentrations") from the CSV templates:
# sheets CONCENTRATIONS and DOSING with the example rows, prepared for manual data entry.
#
# Run from the project root:  source("templates/make_xlsx_template.R")

source("R/functions.R")
source("R/io.R")

write_input_xlsx(
  list(
    CONCENTRATIONS = read_input("templates/concentrations_template.csv"),
    DOSING = read_input("templates/dosing_concentrations_template.csv")
  ),
  "templates/pk_input_template.xlsx",
  numeric = list(CONCENTRATIONS = INPUT_NUMERIC$concentrations, DOSING = INPUT_NUMERIC$concentrations_dosing),
  columns = INPUT_XLSX_COLUMNS
)
message("wrote templates/pk_input_template.xlsx")
