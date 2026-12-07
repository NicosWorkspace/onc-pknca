# Start the aNCA GUI with a session record, so that GUI analyses are traceable like scripted runs.
#
# Run from the project root:  source("R/start_anca.R")   (runs R/preprocess.R first if needed)
# or double-click the desktop shortcut (launcher/README.md).
# Inputs  : data/adnca.csv (preloaded into aNCA), config/config.yml
# Outputs : output/run_info_anca_<UTC time>.txt   version and release status, user, package versions,
#                                                 MD5 of data/adnca.csv, configuration
# File the session record together with aNCA's results ZIP and the settings download (which holds
# the manual slope selections) in the project folder.

source("R/functions.R")
source("R/io.R")

if (!file.exists("data/adnca.csv")) source("R/preprocess.R")
cfg <- load_config()

session_file <- paste0("output/run_info_anca_", format(Sys.time(), "%Y%m%d-%H%M%S", tz = "UTC"), ".txt")
write_run_info(session_file, cfg, c("data/adnca.csv", cfg$config_file), step = "R/start_anca.R (aNCA GUI session)")
message(paste(release_info_lines()[1:2], collapse = "\n"))
message("aNCA starts with data/adnca.csv preloaded (MD5 ", tools::md5sum("data/adnca.csv"), ")")

# Interactive R session, or the Windows launcher (launcher/onc-pknca-anca.cmd sets ONC_PKNCA_GUI=1).
# data/adnca.csv is preloaded, so the analysed file is the one whose MD5 is in the session record.
if (interactive() || identical(Sys.getenv("ONC_PKNCA_GUI"), "1")) {
  aNCA::run_app(datapath = normalizePath("data/adnca.csv"), launch.browser = TRUE)
}
