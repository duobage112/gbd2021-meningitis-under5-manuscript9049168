# =============================================================================
# Figure 3: Reproducibility script for cross-country health inequality
# =============================================================================
# Study: Meningitis burden among children younger than 5 years, GBD 2021.
# Outcomes: ASIR, ASMR and ASYR (age-specific rates per 100,000 population).
# Analysis: 204 countries and territories, both sexes, 1990 and 2021.
#
# Methods: Section 2.5.3; Results: Section 3.3; Discussion; Figure 3.
# Target R version: 4.4.1. A licensed Stata installation with conindex is
# required by easyGBDR for the CIX calculation (via RStata).
# Use the same dependency versions as the authors where available;
# the script records the installed versions in SessionInfo_Figure3.txt.
#
# Panel layout:
#   A: ASIR, SII regression       B: ASIR, concentration curve
#   C: ASMR, SII regression       D: ASMR, concentration curve
#   E: ASYR, SII regression       F: ASYR, concentration curve
#
# Core functions:
#   easyGBDR::GBDslope_index(), easyGBDR::GBDconcentration_index(),
#   easyGBDR::ggslope_index(), easyGBDR::ggconcentration_index().
#   SII: Huber robust linear regression (rlm) on population-weighted SDI rank.
#   CIX: Stata conindex via RStata in easyGBDR, retaining its original
#        frequency-weighted implementation and confidence intervals.
#
# IMPORTANT: Under-five population weights are used in BOTH indices:
#   all_age_range = c(0, 0) selects ages 0-4 in easyGBDR.
#   The script uses the released under-five GBD rates directly. It does NOT
#   perform age standardization, recalculate val/upper/lower, or use Table S4
#   as an input. For package compatibility only, the retained under-five
#   records are labelled "Age-standardized" after age-specific selection.
#   This label does not describe a new age-standardization procedure.
#
# REQUIRED GBD DOWNLOAD (GBD Results Tool):
#   Release:   GBD 2021
#   Cause:     Meningitis
#   Location:  All 204 countries and territories (aggregate locations may
#              also be downloaded: global + 5 SDI + 21 GBD regions).
#   Sex:       Both
#   Age:       <5 (under 5 years)
#   Metric:    Rate
#   Measures:  Incidence; Deaths; YLDs (Years Lived with Disability)
#   Years:     1990 and 2021 (all years 1990-2021 are also accepted).
#   Columns:   measure, location, sex, age, cause, metric, year, val,
#              upper, lower (standard IHME *_name headers are also accepted).
#   Download:  https://vizhub.healthdata.org/gbd-results/
#
# SDI and historical population data:
#   The script uses the GBD 2021 tables supplied with easyGBDR:
#   SDI2021, GBDpopulation_2021, GBDRegion2021 and GBDRegion.
#   Linkage is by standardized location name and year (and sex for
#   population), not by numeric location identifier.
#
# Suggested project structure (no absolute or user-specific paths):
#   Figure3_Inequality_Reproducibility/
#     Figure3_Inequality_R4.4.1.R
#     01_raw_GBD_data/
#       Figure3_GBD2021_Meningitis_231Locations_BothSex_Under5_Rate_1990_2021/
#         IHME-GBD_2021_DATA-*.csv
#     02_Figure3_outputs/          # created automatically
#
# HOW TO RUN:
#   1. Set the R working directory to the project folder (or set PROJECT_DIR
#      below). Place one or more non-overlapping CSV exports in the raw-data
#      folder. Do not include duplicate copies, supplementary tables or
#      calculated output tables in this folder.
#   2. Install the required R packages, configure Stata in easyGBDR
#      (see help("config_stata", package = "easyGBDR")), and confirm that
#      Stata can run "which conindex". If needed, install it in Stata with
#      "ssc install conindex". Package access/configuration must be completed
#      before running this script.
#   3. In the project folder run:
#        Rscript Figure3_Inequality_R4.4.1.R
#      Or open the script in RStudio and source it from the project folder.
#   4. Check the validation messages and the files in the new run directory.
#
# Optional: for the authors' previously prepared CSVs only, set INPUT_MODE
# to "prepared_under5". In that mode, "Age-standardized" is accepted ONLY
# when the user has verified that it is a compatibility label for the
# original under-five rates. Never use actual all-age standardized rates.
# Use either raw or prepared files, not both in the same input folder.
#
# Outputs: six single-panel PDFs; two statistics CSVs with 95% CIs;
#          one six-panel PDF; Figure 3.tif (600 dpi, LZW); session information.
# All original rate values, corrected population selection, model settings,
# plot colors and panel arrangement are retained from the corrected analysis.
# =============================================================================

# -----------------------------------------------------------------------------
# 1. Required packages and analysis settings
# -----------------------------------------------------------------------------

required_packages <- c(
  "easyGBDR", "dplyr", "ggplot2", "RStata", "splines",
  "patchwork", "data.table", "grid"
)
missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_packages) > 0L) {
  stop("Install the required R package(s): ",
       paste(missing_packages, collapse = ", "), call. = FALSE)
}

suppressPackageStartupMessages({
  library(easyGBDR)
  library(dplyr)
  library(ggplot2)
  library(RStata)
  library(splines)
  library(patchwork)
  library(grid)
})

options(stringsAsFactors = FALSE, digits = 17)
GBD_edition(edition = 2021)

# Record the installed versions; no packages are silently installed or updated.
message("R version: ", getRversion())
message("easyGBDR version: ", packageVersion("easyGBDR"))
message("RStata version: ", packageVersion("RStata"))

# -----------------------------------------------------------------------------
# 2. Project folders and input data
# -----------------------------------------------------------------------------

PROJECT_DIR <- Sys.getenv("GBD_FIGURE3_PROJECT_DIR", unset = getwd())
INPUT_MODE <- Sys.getenv("GBD_FIGURE3_INPUT_MODE", unset = "raw_under5")
RAW_GBD_FOLDER_NAME <- paste0(
  "Figure3_GBD2021_Meningitis_231Locations_",
  "BothSex_Under5_Rate_1990_2021"
)
RAW_GBD_FOLDER <- file.path(PROJECT_DIR, "01_raw_GBD_data",
                            RAW_GBD_FOLDER_NAME)
OUTPUT_DIR <- file.path(PROJECT_DIR, "02_Figure3_outputs")

if (!INPUT_MODE %in% c("raw_under5", "prepared_under5")) {
  stop("INPUT_MODE must be 'raw_under5' or 'prepared_under5'.", call. = FALSE)
}
if (!dir.exists(RAW_GBD_FOLDER)) {
  stop("Input folder not found:\n", RAW_GBD_FOLDER,
       "\nCreate it and place the required GBD CSV file(s) inside.",
       call. = FALSE)
}
input_files <- sort(list.files(RAW_GBD_FOLDER, pattern = "\\.csv$",
                               full.names = TRUE, ignore.case = TRUE))
if (!length(input_files)) {
  stop("No CSV files found in: ", RAW_GBD_FOLDER, call. = FALSE)
}
if (!dir.exists(OUTPUT_DIR) &&
    !dir.create(OUTPUT_DIR, recursive = TRUE, showWarnings = FALSE)) {
  stop("Cannot create output folder: ", OUTPUT_DIR, call. = FALSE)
}
outdir <- tempfile(
  pattern = paste0("Figure3_", format(Sys.time(), "%Y%m%d_%H%M%S"), "_"),
  tmpdir = OUTPUT_DIR
)
stopifnot(dir.create(outdir))
outdir <- normalizePath(outdir, mustWork = TRUE)
message("Output folder: ", outdir)
message("Input files: ", paste(basename(input_files), collapse = "; "))

# Confirm that easyGBDR has a local Stata configuration. Its CIX function
# obtains the executable/directory and version from this package setting.
# RStata options alone may not replace the easyGBDR-specific configuration.
stata_config <- tryCatch(
  getFromNamespace("get_stata", "easyGBDR")(),
  error = function(e) {
    stop("Configure Stata in easyGBDR before running the CIX analysis.\n",
         conditionMessage(e), call. = FALSE)
  }
)
if (!is.character(stata_config) || length(stata_config) != 1L ||
    is.na(stata_config) || nchar(stata_config) < 3L ||
    !file.exists(substring(stata_config, 3L))) {
  stop("A valid Stata configuration was not found in easyGBDR. ",
       "See help('config_stata', package = 'easyGBDR'). ",
       "Ensure that Stata and conindex are available.", call. = FALSE)
}

# -----------------------------------------------------------------------------
# 3. Read original rates, normalize labels and validate analytical inputs
# -----------------------------------------------------------------------------

# Preserve original numeric values and within-file row order. Read only
# the fields needed by easyGBDR, removing extraneous *_id columns.
read_gbd <- function(path) {
  d <- read.csv(path, stringsAsFactors = FALSE, check.names = TRUE,
                fileEncoding = "UTF-8-BOM")
  alias_pairs <- list(
    measure = c("measure", "measure_name"),
    location = c("location", "location_name"),
    sex = c("sex", "sex_name"),
    age = c("age", "age_name"),
    cause = c("cause", "cause_name"),
    metric = c("metric", "metric_name"),
    year = c("year"),
    val = c("val", "mean", "value"),
    upper = c("upper"),
    lower = c("lower")
  )
  current_names <- tolower(gsub("\\.", "_", names(d)))
  for (target in names(alias_pairs)) {
    if (!target %in% names(d)) {
      idx <- match(alias_pairs[[target]], current_names, nomatch = 0L)
      idx <- idx[idx > 0L]
      if (length(idx)) names(d)[idx[1L]] <- target
    }
  }
  cols <- names(alias_pairs)
  absent <- setdiff(cols, names(d))
  if (length(absent)) {
    stop("Missing columns in ", basename(path), ": ",
         paste(absent, collapse = ", "), call. = FALSE)
  }
  d <- d[, cols, drop = FALSE]
  for (nm in c("measure", "location", "sex", "age", "cause", "metric")) {
    d[[nm]] <- trimws(as.character(d[[nm]]))
  }
  for (nm in c("year", "val", "upper", "lower")) {
    if (!is.numeric(d[[nm]])) {
      d[[nm]] <- as.numeric(as.character(d[[nm]]))
    }
  }
  d$measure[d$measure == "YLDs (Years Lived with Disability)"] <- "YLDs"
  d
}
raw_data <- bind_rows(lapply(input_files, read_gbd))

# Only actual under-five age-specific records are selected by default.
# The alternate mode is restricted to verified, previously relabelled inputs.
under5_labels <- if (INPUT_MODE == "raw_under5") {
  c("<5", "Under 5", "Under 5 years", "0 to 4", "0-4 years", "0-4")
} else {
  "Age-standardized"
}
if (!any(raw_data$age %in% under5_labels)) {
  stop("No eligible under-five records for INPUT_MODE = ", INPUT_MODE,
       ". Observed age labels: ", paste(unique(raw_data$age), collapse = " | "),
       "\nDo not substitute true age-standardized rates for under-five rates.",
       call. = FALSE)
}

# Location-name harmonization retained from the corrected analysis.

alias_map <- c(
  "The Bahamas"="Bahamas",
  "Bolivia"="Bolivia (Plurinational State of)",
  "Brunei"="Brunei Darussalam",
  "Cape Verde"="Cabo Verde",
  "Cote d'Ivoire"="Coted'Ivoire",
  "C\u00f4te d'Ivoire"="Coted'Ivoire",
  "C\u4e48te d'Ivoire"="Coted'Ivoire",
  "Czech Republic"="Czechia",
  "North Korea"="Democratic People's Republic of Korea",
  "Swaziland"="Eswatini",
  "The Gambia"="Gambia",
  "Iran"="Iran (Islamic Republic of)",
  "Laos"="Lao People's Democratic Republic",
  "Federated States of Micronesia"="Micronesia (Federated States of)",
  "Macedonia"="North Macedonia",
  "South Korea"="Republic of Korea",
  "Moldova"="Republic of Moldova",
  "Syria"="Syrian Arab Republic",
  "Tanzania"="United Republic of Tanzania",
  "Virgin Islands, U.S."="United States Virgin Islands",
  "United States"="United States of America",
  "Venezuela"="Venezuela (Bolivarian Republic of)",
  "Vietnam"="Viet Nam"
)

canonical_name <- function(x) {
  x <- trimws(as.character(x))
  i <- match(x, names(alias_map))
  x[!is.na(i)] <- unname(alias_map[i[!is.na(i)]])
  x
}
country_list <- as.character(easyGBDR::GBDRegion2021$location)
country_key <- canonical_name(country_list)
stopifnot(
  length(country_list) == 204L,
  !anyDuplicated(country_key),
  setequal(country_list, as.character(easyGBDR::GBDRegion$location))
)

# Match countries by the original canonical names; aggregate locations
# are excluded. The compatibility label is assigned AFTER age selection.
select_rate <- function(d, measures) {
  d <- d |>
    dplyr::filter(measure %in% measures, sex == "Both",
                  cause == "Meningitis", metric == "Rate",
                  age %in% under5_labels, year %in% c(1990, 2021))
  i <- match(canonical_name(d$location), country_key)
  d <- d[!is.na(i), , drop = FALSE]
  d$location <- country_list[i[!is.na(i)]]
  d$age <- "Age-standardized"
  d
}

# Same outcome grouping as the corrected two-file analysis.
df1 <- bind_rows(
  select_rate(raw_data, c("Incidence", "Deaths")),
  select_rate(raw_data, "YLDs")
)

check_tab <- df1 |> count(measure, year, name = "n")
print(check_tab)
if (nrow(check_tab) != 6L || any(check_tab$n != 204L)) {
  stop("Expected 204 countries per outcome-year combination (1,224 records). ",
       "Check age, sex, cause, measure, metric, years and location labels. ",
       "Do not include overlapping CSV exports.", call. = FALSE)
}
stopifnot(
  nrow(check_tab) == 6L, all(check_tab$n == 204L),
  nrow(df1) == 1224L,
  !anyDuplicated(df1[c("measure", "location", "year")]),
  all(is.finite(df1$val) & df1$val > 0 &
      is.finite(df1$lower) & is.finite(df1$upper) &
      df1$lower <= df1$val & df1$val <= df1$upper)
)

# Check all 408 country-year SDI and under-five population keys.
sdi <- as.data.frame(easyGBDR::SDI2021) |>
  filter(location %in% country_list, year %in% c(1990, 2021)) |>
  select(location, year, SDI)
pop <- as.data.frame(easyGBDR::GBDpopulation_2021) |>
  filter(location %in% country_list, year %in% c(1990, 2021),
         sex == "Both", age == "0 to 4") |>
  select(location, year, expected_pop = val)
keys <- expand.grid(location = country_list, year = c(1990, 2021),
                    stringsAsFactors = FALSE)
stopifnot(!anyDuplicated(sdi[c("location", "year")]),
          !anyDuplicated(pop[c("location", "year")]))
keys <- keys |> left_join(sdi, by = c("location", "year")) |>
  left_join(pop, by = c("location", "year"))
stopifnot(nrow(keys) == 408L, all(is.finite(keys$SDI)),
          all(is.finite(keys$expected_pop) & keys$expected_pop > 0))
print(keys |> group_by(year) |> summarise(
  countries = n(), under5_population = sum(expected_pop), .groups = "drop"))

# -----------------------------------------------------------------------------
# 4. Slope index of inequality (SII): under-five SDI ranking
# -----------------------------------------------------------------------------
# all_age_range = c(0, 0) selects ages 0-4. The SII reported is the
# rlm estimate (Huber robust linear regression), not the lm estimate.

SI_country <- GBDslope_index(
    data=df1 |>
        filter(year %in% c(1990,2021)),
    all_age_range=c(0,0),
    SDI = FALSE,
    GBDregion = FALSE,
    SuperGBDregion = FALSE)

# -----------------------------------------------------------------------------
# 5. Concentration index (CIX): under-five population weights
# -----------------------------------------------------------------------------
# easyGBDR uses Stata conindex through RStata. Keep its temporary
# result.txt isolated and restore the working directory and sink state.

run_cix <- function() {
  old_wd <- getwd()
  old_sink <- sink.number(type = "output")
  temp_dir <- tempfile("easyGBDR_CIX_")
  stopifnot(dir.create(temp_dir))
  on.exit({
    while (sink.number(type = "output") > old_sink) sink(type = "output")
    setwd(old_wd)
    unlink(temp_dir, recursive = TRUE)
  }, add = TRUE)
  setwd(temp_dir)
  GBDconcentration_index(
      data= df1|>
          filter(year %in% c(1990,2021)),
      all_age_range = c(0,0),
      SDI = FALSE,
      GBDregion = FALSE,
      SuperGBDregion = FALSE)
}
CI_country <- run_cix()

# -----------------------------------------------------------------------------
# 6. Validate model inputs and save statistical results
# -----------------------------------------------------------------------------

check_model <- function(x, integer_weights = FALSE) {
  stopifnot(all(c("location", "year", "measure", "pop", "sdi", "val") %in% names(x)))
  x <- as.data.frame(x)
  x$year <- as.numeric(as.character(x$year))
  x$pop <- as.numeric(as.character(x$pop))
  x$sdi <- as.numeric(as.character(x$sdi))
  x$val <- as.numeric(as.character(x$val))
  x$measure <- as.character(x$measure)
  x$measure[x$measure == "YLDs (Years Lived with Disability)"] <- "YLDs"
  stopifnot(nrow(x) == 1224L,
            !anyDuplicated(x[c("location", "year", "measure")]))
  z <- x |> select(location, year, measure, pop, sdi, val) |>
    left_join(keys, by = c("location", "year")) |>
    left_join(df1 |> select(location, year, measure, expected_rate = val),
              by = c("location", "year", "measure"))
  # CIX uses integer frequency weights internally; retain the original tolerance.
  tol <- if (integer_weights) 1.0001 else pmax(1e-5, abs(z$expected_pop)*1e-9)
  stopifnot(
    nrow(z) == 1224L,
    all(is.finite(z$expected_pop) & abs(z$pop - z$expected_pop) <= tol),
    all(is.finite(z$SDI) & abs(z$sdi - z$SDI) < 1e-8),
    all(is.finite(z$expected_rate) &
        abs(z$val - z$expected_rate) <= pmax(1e-8, abs(z$expected_rate)*1e-9))
  )
}
check_model(SI_country[["weigted_order"]])
check_model(CI_country[["data"]], integer_weights = TRUE)
message("Input validation passed for both indices: ",
        "1,224 country-year-outcome records; rates, SDI and population agree.")

# Retain the full original result tables, including 95% confidence limits.
slope <- SI_country[["slope"]]
concentration_index <- CI_country[["Concentration_index"]]
stopifnot(nrow(slope) == 6L, nrow(concentration_index) == 6L,
          all(is.finite(as.numeric(slope$rlm))),
          all(is.finite(as.numeric(slope$rlm_lower))),
          all(is.finite(as.numeric(slope$rlm_upper))),
          all(is.finite(as.numeric(concentration_index$Concentration_index))),
          all(is.finite(as.numeric(concentration_index$lci))),
          all(is.finite(as.numeric(concentration_index$uci))))
write.csv(slope, file.path(outdir, "Table_SII_1990_2021.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")
write.csv(concentration_index, file.path(outdir, "Table_CIX_1990_2021.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")

# -----------------------------------------------------------------------------
# 7. Reproduce the six individual panels
# -----------------------------------------------------------------------------
# Retain original easyGBDR plotting functions, colors, regression curves,
# concentration-curve smoothing, legend settings and 9 x 9 inch PDFs.
# Remove only the country-label layers that were hidden in the source.

remove_country_labels <- function(p) {
  p$layers <- Filter(function(layer) {
    !inherits(layer$geom, c("GeomTextRepel", "GeomLabelRepel"))
  }, p$layers)
  p
}

# Panel C: mortality, SII
p1 <- ggslope_index(
        data = SI_country,
        model = "rlm",
        color_name = c("#6699FF", "#990000"),
        group_name = "year",
        region_name = "All included",
        measure_name = "Deaths",
        sex_name = "Both",
        cause_name = "Meningitis",
        rei_name = NULL,
        age_name = "Age-standardized",
        year_name = c(1990, 2021),
        country_label = NULL,
        population_count = 1e+06
    ) +

        scale_x_continuous(
            limits = c(0, 1.2),
            breaks = seq(0, 1, 0.1),
            labels = function(x) sprintf("%.1f", x)
        ) +

        theme(

            axis.text.x = element_text(angle = 0, hjust = 1, vjust = 1),
            axis.line = element_line(color = "black"),
            axis.ticks = element_line(color = "black"),

            panel.background = element_rect(fill = "white", color = NA),
            plot.background = element_rect(fill = "white", color = NA),

            legend.text = element_text(size = 5),
            legend.title = element_text(size = 6),
            legend.key.width = unit(0.5, "cm")) +

        labs(
            x = "Relative rank by SDI",
            y = "Crude Mortality rate (per 100,000)"
        )+
        theme(legend.position = "none")
p1 <- remove_country_labels(p1)
if (interactive()) print(p1)
ggsave(filename = file.path(outdir, "Figure3C_ASMR_SII.pdf"),
       plot = p1, width = 9, height = 9, dpi = 900)

# Panel A: incidence, SII
p2 <- ggslope_index(
    data = SI_country,
    model = "rlm",
    color_name = c("#6699FF", "#990000"),
    group_name = c("year"),
    region_name = "All included",
    measure_name = "Incidence",
    sex_name = "Both",
    cause_name = "Meningitis",
    rei_name = NULL,
    age_name = "Age-standardized",
    year_name = c(1990, 2021),
    country_label = NULL,
    population_count = 1e+06
)+
    theme(axis.text.x = element_text(angle = 0,hjust = 1,vjust = 1),
          panel.background = element_rect(fill = "white", color = NA),
          plot.background = element_rect(fill = "white", color = NA),
          axis.line = element_line(color = "black"),
          axis.ticks = element_line(color = "black")) +
    scale_x_continuous(limits = c(0,1.2),
                       breaks = c(0,0.1,0.2,0.3,0.4,0.5,0.6,0.7,0.8,0.9,1.0),
                       labels = function(x) sprintf("%.1f", x))+
    theme(legend.text = element_text(size = 5))+
    theme(legend.title = element_text(size = 6))+
    theme(legend.key.width  = unit(0.5, "cm"))+
    theme(legend.position = "none")+
    labs(x="Relative rank by SDI",y=" Crude Incidence rate (per 100,000)")
p2 <- remove_country_labels(p2)
if (interactive()) print(p2)
ggsave(filename = file.path(outdir, "Figure3A_ASIR_SII.pdf"),
       plot = p2, width = 9, height = 9, dpi = 900)

# Restore the full GBD YLD label only for plotting; the statistics are unchanged.
restore_yld_label <- function(result) {
  lapply(result, function(tab) {
    if (is.data.frame(tab) && "measure" %in% names(tab)) {
      if (inherits(tab, "data.table")) tab <- data.table::copy(tab)
      if (is.factor(tab$measure)) {
        levels(tab$measure) <- sub("^YLDs$", "YLDs (Years Lived with Disability)",
                                   levels(tab$measure))
      } else {
        i <- which(tab$measure == "YLDs")
        tab$measure[i] <- "YLDs (Years Lived with Disability)"
      }
    }
    tab
  })
}
SI_country_plot <- restore_yld_label(SI_country)
CI_country_plot <- restore_yld_label(CI_country)

# Panel E: YLD rate, SII
p3 <- ggslope_index(
    data = SI_country_plot,
    model = "rlm",
    color_name = c("#6699FF", "#990000"),
    group_name = c("year"),
    region_name = "All included",
    measure_name = "YLDs (Years Lived with Disability)",
    sex_name = "Both",
    cause_name = "Meningitis",
    rei_name = NULL,
    age_name = "Age-standardized",
    year_name = c(1990, 2021),
    country_label = NULL,
    population_count = 1e+06
)+
    theme(axis.text.x = element_text(angle = 0,hjust = 1,vjust = 1),
          panel.background = element_rect(fill = "white", color = NA),
          plot.background = element_rect(fill = "white", color = NA),
          axis.line = element_line(color = "black"),
          axis.ticks = element_line(color = "black")) +
    scale_x_continuous(limits = c(0,1.2),
                       breaks = c(0,0.1,0.2,0.3,0.4,0.5,0.6,0.7,0.8,0.9,1.0),
                       labels = function(x) sprintf("%.1f", x))+
    theme(legend.text = element_text(size = 5))+
    theme(legend.title = element_text(size = 6))+
    theme(legend.key.width  = unit(0.5, "cm"))+
    theme(legend.position = "none")+
    labs(x="Relative rank by SDI",y=" Crude YLD rate (per 100,000)")
p3 <- remove_country_labels(p3)
if (interactive()) print(p3)
ggsave(filename = file.path(outdir, "Figure3E_ASYR_SII.pdf"),
       plot = p3, width = 9, height = 9, dpi = 900)

# Panel D: mortality, CIX
p4 <- ggconcentration_index(
    data = CI_country,
    color_name = c("#6699FF", "#990000"),
    group_name = c("year"),
    region_name = "All included",
    measure_name = "Deaths",
    sex_name = "Both",
    cause_name = "Meningitis",
    rei_name = NULL,
    age_name = "Age-standardized",
    year_name = c(1990, 2021),
    country_label = NULL,
    population_count = 1e+06,
    line_type = c("geom_smooth")
) +
    theme(
        axis.text.x = element_text(angle = 0, hjust = 1, vjust = 1),
        panel.background = element_rect(fill = "white", color = NA),
        plot.background = element_rect(fill = "white", color = NA),
        axis.line = element_line(color = "black"),
        axis.ticks = element_line(color = "black"),
        legend.text = element_text(size = 5),
        legend.title = element_text(size = 6),
        legend.key.width  = unit(0.5, "cm")
    ) +
    scale_x_continuous(
        limits = c(0, 1.2),
        breaks = seq(0, 1.0, by = 0.1),
        labels = function(x) sprintf("%.1f", x)
    ) +
    scale_size_area(
        "Under-5 population (millions)",
        breaks = c(20, 40, 60, 80, 100)
    ) +
    labs(
        x = "Cumulative fraction of population ranked by SDI",
        y = "Cumulative fraction of Mortality"
    )
p4 <- remove_country_labels(p4)
if (interactive()) print(p4)
ggsave(filename = file.path(outdir, "Figure3D_ASMR_CIX.pdf"),
       plot = p4, width = 9, height = 9, dpi = 900)

# Panel B: incidence, CIX
p5 <- ggconcentration_index(
    data = CI_country,
    color_name = c("#6699FF", "#990000"),
    group_name = c("year"),
    region_name = "All included",
    measure_name = "Incidence",
    sex_name = "Both",
    cause_name = "Meningitis",
    rei_name = NULL,
    age_name = "Age-standardized",
    year_name = c(1990, 2021),
    country_label = NULL,
    population_count = 1e+06,
    line_type = c("geom_smooth")
) +
    theme(
        axis.text.x = element_text(angle = 0, hjust = 1, vjust = 1),
        panel.background = element_rect(fill = "white", color = NA),
        plot.background = element_rect(fill = "white", color = NA),
        axis.line = element_line(color = "black"),
        axis.ticks = element_line(color = "black"),
        legend.text = element_text(size = 5),
        legend.title = element_text(size = 6),
        legend.key.width  = unit(0.5, "cm"),
        legend.position = "none"
    ) +
    scale_x_continuous(
        limits = c(0, 1.2),
        breaks = seq(0, 1.0, by = 0.1),
        labels = function(x) sprintf("%.1f", x)
    ) +
    scale_size_area(
        "Under-5 population (millions)",
        breaks = c(20, 40, 60, 80, 100)
    ) +
    labs(
        x = "Cumulative fraction of population ranked by SDI",
        y = "Cumulative fraction of Incidence"
    )
p5 <- remove_country_labels(p5)
if (interactive()) print(p5)
ggsave(filename = file.path(outdir, "Figure3B_ASIR_CIX.pdf"),
       plot = p5, width = 9, height = 9, dpi = 900)

# Panel F: YLD rate, CIX
p6 <- ggconcentration_index(
    data = CI_country_plot,
    color_name = c("#6699FF", "#990000"),
    group_name = c("year"),
    region_name = "All included",
    measure_name = "YLDs (Years Lived with Disability)",
    sex_name = "Both",
    cause_name = "Meningitis",
    rei_name = NULL,
    age_name = "Age-standardized",
    year_name = c(1990, 2021),
    country_label = NULL,
    population_count = 1e+06,
    line_type = c("geom_smooth")
) +
    theme(
        axis.text.x = element_text(angle = 0, hjust = 1, vjust = 1),
        panel.background = element_rect(fill = "white", color = NA),
        plot.background = element_rect(fill = "white", color = NA),
        axis.line = element_line(color = "black"),
        axis.ticks = element_line(color = "black"),
        legend.text = element_text(size = 5),
        legend.title = element_text(size = 6),
        legend.key.width  = unit(0.5, "cm"),
        legend.position = "none"
    ) +
    scale_x_continuous(
        limits = c(0, 1.2),
        breaks = seq(0, 1.0, by = 0.1),
        labels = function(x) sprintf("%.1f", x)
    ) +
    scale_size_area(
        "Under-5 population (millions)",
        breaks = c(20, 40, 60, 80, 100)
    ) +
    labs(
        x = "Cumulative fraction of population ranked by SDI",
        y = "Cumulative fraction of YLDs"
    )
if (interactive()) print(p6)
ggsave(filename = file.path(outdir, "Figure3F_ASYR_CIX.pdf"),
       plot = p6, width = 9, height = 9, dpi = 900)

# -----------------------------------------------------------------------------
# 8. Assemble Figure 3 (A-F) and export the final PDF and TIFF
# -----------------------------------------------------------------------------

figure_panel <- function(p, x_label = NULL, y_label = NULL) {
  if (!is.null(x_label)) p <- p + labs(x = x_label)
  if (!is.null(y_label)) p <- p + labs(y = y_label)
  p +
    guides(size = guide_legend(title = "Under-5 population\n(millions)")) +
    theme(legend.position = "right")
}

# Wrap the long CIX x-axis title to avoid clipping in the six-panel figure.
cix_x <- "Cumulative fraction of under-5 population\nranked by SDI"

fig_A <- figure_panel(p2, y_label = "ASIR (per 100,000)")
fig_B <- figure_panel(p5, x_label = cix_x)
fig_C <- figure_panel(p1, y_label = "ASMR (per 100,000)")
fig_D <- figure_panel(p4, x_label = cix_x)
fig_E <- figure_panel(p3, y_label = "ASYR (per 100,000)")
fig_F <- figure_panel(p6, x_label = cix_x)

figure3 <- wrap_plots(
  fig_A, fig_B,
  fig_C, fig_D,
  fig_E, fig_F,
  ncol = 2, nrow = 3,
  widths = c(1, 1),
  heights = c(1, 1, 1),
  guides = "keep"
) +
  plot_annotation(tag_levels = "A")

figure3 <- figure3 &
  theme(plot.tag = element_text(face = "bold", size = 14),
        plot.tag.position = c(0, 1),
        plot.margin = margin(6, 6, 6, 6))

if (interactive()) print(figure3)

# Preserve the reference aspect ratio (3934 x 5316 pixels).
figure_width <- 12
figure_height <- figure_width * 5316 / 3934

ggsave(
  filename = file.path(outdir, "Figure3_under5_SII_CIX.pdf"),
  plot = figure3,
  device = "pdf",
  width = figure_width, height = figure_height, units = "in",
  useDingbats = FALSE, bg = "white"
)

ggsave(
  filename = file.path(outdir, "Figure 3.tif"),
  plot = figure3,
  device = "tiff",
  width = figure_width, height = figure_height, units = "in",
  dpi = 600, compression = "lzw", bg = "white"
)

# -----------------------------------------------------------------------------
# 9. Reproducibility record
# -----------------------------------------------------------------------------

capture.output({
  cat("Figure 3: cross-country inequality, GBD 2021\n")
  cat("Input mode:", INPUT_MODE, "\n")
  cat("Input CSV files:", paste(basename(input_files), collapse = "; "), "\n")
  cat("Analysis: 204 countries, both sexes, 1990 and 2021\n")
  cat("Population age range: 0-4; all_age_range = c(0, 0)\n")
  cat("CIX: Stata conindex through RStata and easyGBDR\n")
  cat("Input and model-level consistency checks passed.\n\n")
  print(sessionInfo())
}, file = file.path(outdir, "SessionInfo_Figure3.txt"))

cat("\nFigure 3 analysis completed. Output folder:\n", outdir, "\n", sep = "")
print(list.files(outdir))
