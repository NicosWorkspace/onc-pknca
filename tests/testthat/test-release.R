test_that("VERSION file is read and follows MAJOR.MINOR.PATCH", {
  version <- app_version(file.path(project_root, "VERSION"))
  expect_match(version, "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z.]+)?$")
  expect_true(is.na(app_version(tempfile())))
})

test_that("NEWS.md has an entry for the current version", {
  version <- app_version(file.path(project_root, "VERSION"))
  news <- readLines(file.path(project_root, "NEWS.md"), warn = FALSE)
  expect_true(paste("##", version) %in% news)
})

test_that("only a clean, tagged commit is a release", {
  expect_match(release_status("1.0.0", "v1.0.0", FALSE), "^RELEASE v1.0.0 \\(check")
  expect_match(release_status("1.0.0", character(0), FALSE), "^NOT A RELEASE \\(commit is not tagged v1.0.0")
  expect_match(release_status("1.0.0", "v0.9.0", FALSE), "^NOT A RELEASE")
  expect_match(release_status("1.0.0", "v1.0.0", TRUE), "^NOT A RELEASE \\(uncommitted changes")
  expect_match(release_status("1.0.0", NULL, NA), "^NOT A RELEASE \\(git not available")
  expect_match(release_status(NA_character_, "v1.0.0", FALSE), "^NOT A RELEASE \\(no VERSION")
})

test_that("release candidates and 0.x releases are marked as not for GxP use", {
  expect_match(release_status("1.1.0-rc.1", "v1.1.0-rc.1", FALSE), "^RELEASE CANDIDATE .*not for GxP use")
  expect_match(release_status("0.1.0", "v0.1.0", FALSE), "not validated")
})

test_that("run_info states version, release status and user", {
  path <- tempfile(fileext = ".txt")
  input <- tempfile(fileext = ".csv")
  writeLines("a", input)
  old <- setwd(project_root)
  on.exit(setwd(old))
  suppressMessages(write_run_info(path, test_cfg(), input, step = "test"))
  info <- readLines(path)
  expect_true(any(startsWith(info, paste("onc-pknca version:", app_version()))))
  expect_true(any(startsWith(info, "Release status: ")))
  expect_true(any(startsWith(info, "Run by: ")))
})
