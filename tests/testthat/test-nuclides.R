# Radionuclide list config/nuclides.csv (ICRP Publication 107, Table A.1) and its use in load_config().

nuc <- read_nuclides()

test_that("the nuclide list is complete and consistent", {
  expect_true(all(c("Lu-177", "Cu-64", "Cu-67", "Ga-68", "Y-90", "Ac-225", "Pb-212", "Tb-161", "I-131", "I-123",
                    "In-111", "Zr-89", "F-18", "Tc-99m", "Sc-44", "Sc-47") %in% nuc$NUCLIDE))
  expect_true(all(nuc$SOURCE == "ICRP Publication 107 (2008) Table A.1"))
  expect_true(all(nuc$SOURCE_PAGE >= 35 & nuc$SOURCE_PAGE <= 120))
  expect_false(anyDuplicated(nuc$NUCLIDE) > 0)
})

test_that("half-lives are the ICRP 107 values (spot check, converted to h)", {
  hl <- setNames(nuc$HALF_LIFE_H, nuc$NUCLIDE)
  expect_equal(hl[["Lu-177"]], 6.647 * 24)          # unchanged from onc-pknca 0.1.x
  expect_equal(hl[["Cu-64"]], 12.700)
  expect_equal(hl[["Ga-68"]], 67.71 / 60)
  expect_equal(hl[["F-18"]], 109.77 / 60)
  expect_equal(hl[["I-131"]], 8.02070 * 24)
  expect_equal(hl[["Ac-225"]], 10.0 * 24)
})

test_that("nuclide names are matched independently of spelling", {
  for (x in c("Lu-177", "Lu177", "177Lu", "lu-177", " Lu 177 ")) expect_equal(lookup_nuclide(x, nuc)$name, "Lu-177")
  expect_equal(lookup_nuclide("99mTc", nuc)$name, "Tc-99m")
  expect_equal(lookup_nuclide("Tc-99M", nuc)$name, "Tc-99m")
  expect_null(lookup_nuclide("Tc-99", nuc))          # the ground state is not the metastable state
  expect_null(lookup_nuclide("Xx-1", nuc))
})

test_that("load_config takes the half-life from the list, or an explicit value with its source", {
  cfg_path <- function(nuclide) {
    raw <- yaml::read_yaml(file.path(project_root, "config", "config.yml"))
    raw$nuclide <- nuclide
    f <- tempfile(fileext = ".yml")
    yaml::write_yaml(raw, f)
    f
  }
  cfg <- load_config(cfg_path(list(name = "Ga-68")))
  expect_equal(cfg$nuclide$half_life_h, 67.71 / 60)
  expect_match(cfg$nuclide$source, "ICRP Publication 107 .*p. 41")
  own <- cfg_path(list(name = "Xx-1", half_life = 2, half_life_unit = "h"))
  expect_equal(load_config(own)$nuclide$half_life_h, 2)
  expect_match(load_config(own)$nuclide$source, "^configuration ")
  expect_error(load_config(cfg_path(list(name = "Xx-1"))), "is not in .*nuclides.csv")
})
