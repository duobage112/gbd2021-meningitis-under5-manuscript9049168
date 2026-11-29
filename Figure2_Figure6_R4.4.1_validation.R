# =============================================================================
# Figure 4 and Figure 6: SDI-rate correlation verification (GBD 2021)
# Revised from Figure2_Figure6_R4.4.1.R; target R version 4.4.1.
# =============================================================================
# The regional SDI plot previously called Figure 2 is Figure 4 in the latest
# manuscript. The old input folder names are retained for compatibility.
#
# Purpose:
#   Independently verify the correlations and confirm that each plotted rate
#   belongs to its intended measure, age group, location and year.
#
# Figure 6: 204 countries and territories, 2021, both sexes, under-five Rate:
#   A = Incidence (ASIR); B = Deaths (ASMR); C = YLDs (ASYR).
# Figure 4 (optional): Global + 21 GBD regions, 1990-2021.
#   The regional plot retains the original pooled location-year analysis.
#   A separate calculation uses ONLY the 21 regions in 2021, matching the
#   scope of the Results statement. Global is excluded from that calculation.
#
# Original GBD rates are used unchanged. "Age-standardized" is assigned only
# as a compatibility label AFTER selecting the original under-five Rate.
# No age standardization, age aggregation, weighting or rate recalculation.
# No coefficient is hard-coded. No Stata installation is required here.
#
# QUICK START
#   1. Edit PROJECT_DIR below if necessary.
#   2. Use the existing Figure 6 raw-data folder from the original script.
#      Put original IHME CSV exports inside it (not supplementary tables).
#   3. Download GBD 2021, Meningitis, Both, Under 5, Rate,
#      Incidence + Deaths + YLDs, 204 countries/territories, year 2021.
#      Download portal: https://vizhub.healthdata.org/gbd-results/
#   4. To verify Figure 4 as well, place the regional exports in the old
#      Figure2 raw-data folder: Global + 21 GBD regions, all years 1990-2021.
#      RUN_REGIONAL defaults to TRUE if that folder exists.
#   5. Configure/install easyGBDR (including any required access), ggplot2,
#      ggpmisc, ggrepel, dplyr, grid. The previous package audit used
#      easyGBDR 3.1.2; using the same version is recommended.
#   6. Source this file in RStudio, or run Rscript from the project folder.
#      Read the CSV verification results before using the new figures.
#
# Optional independent reference:
#   Put CIX_weight_audit.csv in PROJECT_DIR (or edit AUDIT_REFERENCE_FILE).
#   Its expected_rate and expected_sdi columns for 2021 will be compared
#   by country and measure. This file is NEVER used to calculate the plots.
#
# All outputs are written to a fresh directory, leaving old figures intact.
# =============================================================================

options(stringsAsFactors = FALSE, digits = 17)
required_packages <- c("easyGBDR", "ggplot2", "ggpmisc", "ggrepel", "dplyr", "grid")
missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_packages)) {
  stop("Install the required package(s): ", paste(missing_packages, collapse = ", "),
       call. = FALSE)
}
suppressPackageStartupMessages({
  library(easyGBDR)
  library(ggplot2)
  library(ggrepel)
  library(dplyr)
  library(grid)
})
GBD_edition(edition = 2021)
set.seed(20210708)
message("R: ", getRversion(), "; easyGBDR: ", packageVersion("easyGBDR"))

# 1. Configuration -------------------------------------------------------------

# Reuse the old project directory when it exists; otherwise use getwd().
# This setting is portable and may also be overridden by an environment variable.
legacy_project <- "D:/Meningitis_Figure2_Figure6_SDI_Reproducibility"
PROJECT_DIR <- Sys.getenv("GBD_SDI_PROJECT_DIR", unset =
  if (dir.exists(legacy_project)) legacy_project else getwd())

COUNTRY_RAW_FOLDER <- file.path(PROJECT_DIR, "01_raw_GBD_data",
  "Figure6_Meningitis_204Countries_BothSex_Under5_Incidence_Deaths_YLD_Rate_2021")
REGIONAL_RAW_FOLDER <- file.path(PROJECT_DIR, "01_raw_GBD_data",
  "Figure2_Meningitis_Global_21GBDRegions_BothSex_Under5_Incidence_Deaths_YLD_Rate_1990_2021")

RUN_REGIONAL <- dir.exists(REGIONAL_RAW_FOLDER)  # set FALSE for Figure 6 only
AUDIT_REFERENCE_FILE <- file.path(PROJECT_DIR, "CIX_weight_audit.csv")

if (!dir.exists(COUNTRY_RAW_FOLDER)) {
  stop("Figure 6 input folder not found:\n", COUNTRY_RAW_FOLDER,
       "\nEdit PROJECT_DIR or COUNTRY_RAW_FOLDER and supply original GBD CSVs.",
       call. = FALSE)
}
OUTPUT_PARENT <- file.path(PROJECT_DIR, "02_validation_outputs")
dir.create(OUTPUT_PARENT, recursive = TRUE, showWarnings = FALSE)
OUTPUT_DIR <- tempfile(pattern = paste0("SDI_validation_", format(Sys.time(), "%Y%m%d_%H%M%S"), "_"),
                       tmpdir = OUTPUT_PARENT)
stopifnot(dir.create(OUTPUT_DIR))
OUTPUT_DIR <- normalizePath(OUTPUT_DIR, mustWork = TRUE)
message("Validation output: ", OUTPUT_DIR)

CAUSE_NAME <- "Meningitis"
SEX_NAME <- "Both"
SOURCE_METRIC_NAME <- "Rate"
TOOL_COMPATIBLE_AGE_NAME <- "Age-standardized"
TOOL_COMPATIBLE_METRIC_NAME <- "Rate"
GGBD_RATE_ARGUMENT <- "Age-standardized"
YEAR_FIGURE6 <- 2021
START_YEAR_FIGURE4 <- 1990
END_YEAR_FIGURE4 <- 2021

UNDER_FIVE_AGE_CANDIDATES <- c(
  "<5",
  "< 5",
  "<5 years",
  "0 to 4",
  "0 to 4 years",
  "0-4",
  "0-4 years",
  "Under 5",
  "Under 5 years",
  "Under 5 Years"
)

FIGURE4_PANEL_SPECS <- list(
  list(
    panel_id = "Figure4A_ASIR",
    panel_label = "A",
    measure_name = "Incidence",
    y_axis_title = "Under-five incidence rate (per 100,000)",
    input_csv_name = "Figure4A_ASIR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure4A_ASIR_Incidence_panel.pdf"
  ),
  list(
    panel_id = "Figure4B_ASMR",
    panel_label = "B",
    measure_name = "Deaths",
    y_axis_title = "Under-five mortality rate (per 100,000)",
    input_csv_name = "Figure4B_ASMR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure4B_ASMR_Mortality_panel.pdf"
  ),
  list(
    panel_id = "Figure4C_ASYR",
    panel_label = "C",
    measure_name = "YLDs (Years Lived with Disability)",
    y_axis_title = "Under-five YLD rate (per 100,000)",
    input_csv_name = "Figure4C_ASYR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure4C_ASYR_YLDs_panel.pdf"
  )
)

FIGURE6_PANEL_SPECS <- list(
  list(
    panel_id = "Figure6A_ASIR",
    panel_label = "A",
    measure_name = "Incidence",
    y_axis_title = "Under-five incidence rate (per 100,000)",
    input_csv_name = "Figure6A_ASIR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure6A_ASIR_Incidence_panel.pdf"
  ),
  list(
    panel_id = "Figure6B_ASMR",
    panel_label = "B",
    measure_name = "Deaths",
    y_axis_title = "Under-five mortality rate (per 100,000)",
    input_csv_name = "Figure6B_ASMR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure6B_ASMR_Mortality_panel.pdf"
  ),
  list(
    panel_id = "Figure6C_ASYR",
    panel_label = "C",
    measure_name = "YLDs (Years Lived with Disability)",
    y_axis_title = "Under-five YLD rate (per 100,000)",
    input_csv_name = "Figure6C_ASYR_directUnder5Rate_input_data.csv",
    panel_pdf_name = "Figure6C_ASYR_YLDs_panel.pdf"
  )
)

FIGURE4_TIFF_WIDTH_PX <- 4005
FIGURE4_TIFF_HEIGHT_PX <- 3511
FIGURE4_TIFF_DPI <- 600

FIGURE6_TIFF_WIDTH_PX <- 5000
FIGURE6_TIFF_HEIGHT_PX <- 1800
FIGURE6_TIFF_DPI <- 600

WRITE_PANEL_PDFS <- TRUE
WRITE_COMBINED_PDFS <- TRUE
FIGURE6_SHOW_COUNTRY_LABELS <- TRUE

# Location aliases retained from the corrected inequality analysis.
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

# 2. Country and region references, and direct CSV input ------------------------

country_locations <- as.character(easyGBDR::GBDRegion2021$location)
active_country_locations <- as.character(easyGBDR::GBDRegion$location)
stopifnot(length(country_locations) == 204L, !anyNA(country_locations),
          !anyDuplicated(country_locations),
          setequal(country_locations, active_country_locations))

regional_locations <- c("Global", unique(as.character(easyGBDR::GBDRegion2021$region)))
stopifnot(length(regional_locations) == 22L, !anyNA(regional_locations))
sdi_reference <- as.data.frame(easyGBDR::SDI2021)[, c("location", "year", "SDI")]
stopifnot(is.numeric(sdi_reference$SDI))

# Exact canonical matching, then case-insensitive matching for capitalization
# differences in regional names. Do not silently drop a missing country.
location_key <- function(x) tolower(canonical_name(as.character(x)))

match_locations <- function(x, reference) {
  reference_key <- location_key(reference)
  stopifnot(!anyDuplicated(reference_key))
  reference[match(location_key(x), reference_key)]
}

MEASURES <- c("Incidence", "Deaths", "YLDs (Years Lived with Disability)")
SHORT <- setNames(c("ASIR", "ASMR", "ASYR"), MEASURES)

normalize_measure <- function(x) {
  x <- trimws(as.character(x))
  yld <- tolower(x) %in% c("ylds", "ylds (years lived with disability)")
  x[yld] <- MEASURES[3L]
  x
}

# Read the downloaded CSVs directly to avoid any implicit rate conversion.
# Standard IHME *_name columns and the plain column names are supported.
read_one_csv <- function(path) {
  d <- read.csv(path, check.names = TRUE, stringsAsFactors = FALSE,
                fileEncoding = "UTF-8-BOM")
  aliases <- list(
    measure = c("measure", "measure_name"),
    location = c("location", "location_name"),
    sex = c("sex", "sex_name"),
    age = c("age", "age_name"),
    cause = c("cause", "cause_name"),
    metric = c("metric", "metric_name"),
    year = "year",
    val = c("val", "value", "mean")
  )
  cols <- tolower(gsub("\\.", "_", names(d)))
  out <- lapply(names(aliases), function(nm) {
    matches <- match(aliases[[nm]], cols, nomatch = 0L)
    matches <- matches[matches > 0L]
    if (!length(matches)) stop("Missing ", nm, " in ", basename(path), call. = FALSE)
    d[[matches[1L]]]
  })
  names(out) <- names(aliases)
  out <- as.data.frame(out, stringsAsFactors = FALSE)
  for (nm in c("upper", "lower")) {
    idx <- match(nm, cols, nomatch = 0L)
    if (idx > 0L) out[[nm]] <- d[[idx]]
  }
  for (nm in c("measure", "location", "sex", "age", "cause", "metric")) {
    out[[nm]] <- trimws(as.character(out[[nm]]))
  }
  for (nm in c("year", "val")) {
    if (!is.numeric(out[[nm]])) out[[nm]] <- as.numeric(as.character(out[[nm]]))
  }
  out$measure <- normalize_measure(out$measure)
  out$source_file <- basename(path)
  out
}

read_folder <- function(folder, scope) {
  if (!dir.exists(folder)) stop(scope, " input folder not found: ", folder, call. = FALSE)
  paths <- sort(list.files(folder, "\\.csv$", full.names = TRUE, ignore.case = TRUE))
  if (!length(paths)) stop("No CSV files in ", folder, call. = FALSE)
  message(scope, " CSVs: ", paste(basename(paths), collapse = "; "))
  bind_rows(lapply(paths, read_one_csv))
}

prepare_input <- function(raw, locations, years, scope) {
  # Filter to one original age-specific Rate, never accept actual
  # age-standardized rates or select DALYs as incidence.
  age_candidates <- unique(raw$age[raw$age %in% UNDER_FIVE_AGE_CANDIDATES])
  if (!length(age_candidates)) {
    stop(scope, ": original under-five age group not found. Available age labels: ",
         paste(unique(raw$age), collapse = " | "), call. = FALSE)
  }
  d <- raw |>
    filter(measure %in% MEASURES, sex == SEX_NAME, cause == CAUSE_NAME,
           metric == SOURCE_METRIC_NAME, age %in% age_candidates, year %in% years)
  d$source_location <- d$location
  d$location <- match_locations(d$location, locations)
  d <- d[!is.na(d$location), , drop = FALSE]
  expected <- expand.grid(location = locations, year = years, measure = MEASURES,
                          stringsAsFactors = FALSE)
  id <- function(x) paste(as.character(x$location), x$year, x$measure, sep = "\r")
  if (anyDuplicated(id(d))) {
    stop(scope, ": duplicate location-year-measure rows. Check overlapping CSVs ",
         "or multiple labels for the same age group.", call. = FALSE)
  }
  missing <- expected[!id(expected) %in% id(d), , drop = FALSE]
  if (nrow(missing) || nrow(d) != nrow(expected)) {
    write.csv(missing, file.path(OUTPUT_DIR, paste0(scope, "_missing_records.csv")),
              row.names = FALSE)
    stop(scope, ": expected ", nrow(expected), " rows; found ", nrow(d),
         ". Missing keys: ", nrow(missing), ". See the missing-records CSV.",
         call. = FALSE)
  }
  if (any(!is.finite(d$val)) || any(d$val < 0)) {
    stop(scope, ": missing, non-finite or negative rates.", call. = FALSE)
  }
  d$source_age <- d$age
  d$source_metric <- d$metric
  d$source_rate_value <- d$val
  d$age <- TOOL_COMPATIBLE_AGE_NAME
  stopifnot(identical(d$val, d$source_rate_value))
  d <- d[order(d$measure, d$location, d$year), , drop = FALSE]
  rownames(d) <- NULL
  d
}

# Use exactly the same SDI2021 table and location-year keys as easyGBDR.
# Check uniqueness and match coverage before any plotting.
link_sdi <- function(d, scope) {
  s <- sdi_reference[sdi_reference$location %in% unique(d$location) &
                     sdi_reference$year %in% unique(d$year), , drop = FALSE]
  if (anyDuplicated(s[c("location", "year")])) {
    stop(scope, ": duplicate location-year SDI keys.", call. = FALSE)
  }
  z <- left_join(d, s, by = c("location", "year"))
  if (nrow(z) != nrow(d) || any(!is.finite(z$SDI)) ||
      any(z$SDI < 0 | z$SDI > 1)) {
    stop(scope, ": SDI linkage is incomplete or invalid.", call. = FALSE)
  }
  stopifnot(identical(z$val, z$source_rate_value))
  z
}

# 3. Independent correlation and comparison utilities ---------------------------

summarize_spearman <- function(d, scope) {
  bind_rows(lapply(MEASURES, function(m) {
    z <- d[d$measure == m, , drop = FALSE]
    stopifnot(nrow(z) >= 3L, all(is.finite(z$SDI)), all(is.finite(z$val)))
    # Asymptotic two-sided Spearman test; ties are handled by average ranks.
    test <- stats::cor.test(z$SDI, z$val, method = "spearman", exact = FALSE)
    top <- which.max(z$val)
    data.frame(scope = scope, measure = m, outcome = unname(SHORT[m]),
      n = nrow(z), n_locations = length(unique(z$location)),
      first_year = min(z$year), last_year = max(z$year),
      spearman_rho = unname(test$estimate), p_value = test$p.value,
      rho_2dp = sprintf("%.2f", unname(test$estimate)),
      min_SDI = min(z$SDI), max_SDI = max(z$SDI),
      max_rate_location = as.character(z$location[top]), max_rate = z$val[top],
      stringsAsFactors = FALSE)
  }))
}

write_result <- function(d, name) {
  write.csv(d, file.path(OUTPUT_DIR, name), row.names = FALSE, fileEncoding = "UTF-8")
}

# Optional comparison with the previously audited inequality data. Never use
# this table as the analysis input; verify agreement by independent keys.
compare_prior_audit <- function(country_linked) {
  if (!nzchar(AUDIT_REFERENCE_FILE) || !file.exists(AUDIT_REFERENCE_FILE)) {
    message("Optional CIX_weight_audit.csv not supplied; prior-data comparison skipped.")
    return(invisible(NULL))
  }
  ref <- read.csv(AUDIT_REFERENCE_FILE, stringsAsFactors = FALSE,
                  fileEncoding = "UTF-8-BOM")
  required <- c("location", "year", "measure", "expected_rate", "expected_sdi")
  stopifnot(all(required %in% names(ref)))
  ref$measure <- normalize_measure(ref$measure)
  ref$location <- match_locations(ref$location, country_locations)
  ref <- ref[ref$year == 2021 & ref$measure %in% MEASURES & !is.na(ref$location),
             required, drop = FALSE]
  stopifnot(nrow(ref) == 612L, !anyDuplicated(ref[c("location", "year", "measure")]))
  z <- left_join(country_linked[, c("location", "year", "measure", "val", "SDI")],
                 ref, by = c("location", "year", "measure"))
  z$rate_difference <- z$val - z$expected_rate
  z$SDI_difference <- z$SDI - z$expected_sdi
  # Allow harmless CSV roundoff; report all differences, not only failures.
  z$passed <- is.finite(z$rate_difference) & is.finite(z$SDI_difference) &
    abs(z$rate_difference) <= pmax(1e-8, abs(z$expected_rate) * 1e-9) &
    abs(z$SDI_difference) <= 1e-8
  write_result(z, "Figure6_comparison_with_prior_CIX_audit.csv")
  if (!all(z$passed)) {
    stop("Figure 6 input differs from the optional prior audit. Inspect comparison CSV.",
         call. = FALSE)
  }
  message("Optional prior-audit comparison passed: 612 country-outcome records.")
  invisible(z)
}

# Confirm the independent SDI/rate linkage agrees with the exact data returned
# by easyGBDR::ggGBDsdiASR(), not just the pre-plot CSV.
check_plot_data <- function(p, expected, panel_id) {
  z <- as.data.frame(p$data)
  required <- c("location", "year", "measure", "SDI", "val")
  if (!all(required %in% names(z))) {
    stop(panel_id, ": plotting function did not expose the expected data columns.",
         call. = FALSE)
  }
  z$location <- as.character(z$location)
  z$year <- as.numeric(as.character(z$year))
  z$measure <- normalize_measure(z$measure)
  id <- function(x) paste(x$location, x$year, x$measure, sep = "\r")
  i <- match(id(z), id(expected))
  stopifnot(nrow(z) == nrow(expected), !anyDuplicated(id(z)), !anyNA(i),
            all(is.finite(z$SDI)), all(is.finite(z$val)),
            all(abs(z$SDI - expected$SDI[i]) <= 1e-8),
            all(abs(z$val - expected$val[i]) <= pmax(1e-8, abs(expected$val[i]) * 1e-9)))
  # Inspect the actual point layer after ggplot applies scales/statistics.
  point_layers <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomPoint"),
                               logical(1)))
  if (length(point_layers) != 1L) {
    stop(panel_id, ": expected one point layer in the original plotting function.",
         call. = FALSE)
  }
  built_plot <- ggplot_build(p)
  built <- built_plot$data[[point_layers]]
  stopifnot(nrow(built) == nrow(expected), all(is.finite(built$x)), all(is.finite(built$y)))

  # Retain the original stat_correlation annotation and export the values
  # it actually calculated, including labels, for direct verification.
  correlation_layers <- which(vapply(p$layers, function(l) {
    any(grepl("StatCorrelation", class(l$stat), ignore.case = TRUE))
  }, logical(1)))
  if (length(correlation_layers)) {
    for (k in correlation_layers) {
      annotation <- as.data.frame(built_plot$data[[k]])
      # Keep scalar columns only; list columns can occur in ggplot objects.
      annotation <- annotation[, vapply(annotation, is.atomic, logical(1)), drop = FALSE]
      write_result(annotation, paste0(panel_id, "_plot_correlation_layer_", k, ".csv"))
    }
  } else {
    warning(panel_id, ": no StatCorrelation layer identified; inspect the plotted label.")
  }
  a <- data.frame(x = built$x, y = built$y)
  b <- data.frame(x = expected$SDI, y = expected$val)
  a <- a[order(a$x, a$y), , drop = FALSE]
  b <- b[order(b$x, b$y), , drop = FALSE]
  stopifnot(isTRUE(all.equal(a$x, b$x, tolerance = 1e-9)),
            isTRUE(all.equal(a$y, b$y, tolerance = 1e-9)))
  actual_rho <- stats::cor(z$SDI, z$val, method = "spearman")
  expected_rho <- stats::cor(expected$SDI, expected$val, method = "spearman")
  stopifnot(isTRUE(all.equal(actual_rho, expected_rho, tolerance = 1e-12)))
  message(panel_id, ": ", nrow(z), " plotted points verified; rho = ",
          sprintf("%.10f", actual_rho))
  data.frame(panel = panel_id, expected_n = nrow(expected), plot_n = nrow(z),
             rendered_point_n = nrow(built), independent_rho = expected_rho,
             plot_data_rho = actual_rho, passed = TRUE)
}

# 4. Original plotting and export functions (full SDI range) --------------------

remove_repel_label_layers <- function(plot_object) {
  if (length(plot_object$layers) == 0) {
    return(plot_object)
  }

  keep_layer <- vapply(
    plot_object$layers,
    function(layer) {
      geom_class <- class(layer$geom)[1]
      !(geom_class %in% c("GeomTextRepel", "GeomLabelRepel"))
    },
    logical(1)
  )

  plot_object$layers <- plot_object$layers[keep_layer]
  return(plot_object)
}

make_figure4_panel <- function(
  panel_data,
  panel_spec,
  show_legend
) {
  panel_plot <- ggGBDsdiASR(
    data = panel_data,
    span_val = 0.5,
    se_plot = FALSE,
    rate = GGBD_RATE_ARGUMENT,
    cor = "spearman",
    fig_type = "region"
  )

  panel_plot <- remove_repel_label_layers(panel_plot)

  panel_plot <- panel_plot +
    labs(
      x = "SDI",
      y = panel_spec$y_axis_title,
      title = panel_spec$panel_label
    ) +
    scale_x_continuous(
      limits = c(0, 1),
      breaks = seq(0, 1, by = 0.1)
    ) +
    theme(
      panel.background = element_rect(fill = "white", color = NA),
      plot.background = element_rect(fill = "white", color = NA),
      axis.line = element_line(color = "black"),
      axis.ticks = element_line(color = "black"),
      axis.text.x = element_text(
        angle = 0,
        hjust = 0.5,
        vjust = 0.5,
        size = 10
      ),
      axis.text.y = element_text(
        angle = 0,
        hjust = 1,
        vjust = 0.5,
        size = 10
      ),
      axis.title.x = element_text(size = 12),
      axis.title.y = element_text(size = 12),
      plot.title = element_text(
        face = "bold",
        size = 18,
        hjust = 0
      ),
      legend.title = element_text(size = 10),
      legend.text = element_text(size = 8),
      legend.key.width = unit(0.45, "cm"),
      legend.key.height = unit(0.35, "cm")
    )

  if (!show_legend) {
    panel_plot <- panel_plot +
      theme(legend.position = "none")
  } else {
    panel_plot <- panel_plot +
      theme(legend.position = "right")
  }

  return(panel_plot)
}

make_figure6_panel <- function(
  panel_data,
  panel_spec
) {
  panel_plot <- ggGBDsdiASR(
    data = panel_data,
    span_val = 0.5,
    se_plot = FALSE,
    rate = GGBD_RATE_ARGUMENT,
    cor = "spearman",
    fig_type = "country"
  )

  panel_plot <- remove_repel_label_layers(panel_plot)

  panel_plot <- panel_plot +
    labs(
      x = "SDI",
      y = panel_spec$y_axis_title,
      title = panel_spec$panel_label
    ) +
    scale_x_continuous(
      limits = c(0, 1),
      breaks = seq(0, 1, by = 0.1)
    ) +
    theme(
      panel.background = element_rect(fill = "white", color = NA),
      plot.background = element_rect(fill = "white", color = NA),
      axis.line = element_line(color = "black"),
      axis.ticks = element_line(color = "black"),
      axis.text.x = element_text(
        angle = 0,
        hjust = 0.5,
        vjust = 0.5,
        size = 8
      ),
      axis.text.y = element_text(
        angle = 0,
        hjust = 1,
        vjust = 0.5,
        size = 8
      ),
      axis.title.x = element_text(size = 10),
      axis.title.y = element_text(size = 10),
      plot.title = element_text(
        face = "bold",
        size = 16,
        hjust = 0
      ),
      legend.position = "none"
    )

  if (FIGURE6_SHOW_COUNTRY_LABELS) {
    panel_plot <- panel_plot +
      ggrepel::geom_text_repel(
        aes(
          label = location,
          color = location
        ),
        size = 1.6,
        fontface = "plain",
        max.overlaps = Inf,
        min.segment.length = 0.1,
        box.padding = 0.15,
        point.padding = 0.05,
        show.legend = FALSE
      )
  }

  return(panel_plot)
}

extract_legend <- function(plot_object) {
  g <- ggplotGrob(plot_object)
  candidates <- which(vapply(g$grobs, function(x) {
    identical(x$name, "guide-box") && !inherits(x, "zeroGrob")
  }, logical(1)))
  if (!length(candidates)) {
    candidates <- which(grepl("^guide-box", g$layout$name) &
      !vapply(g$grobs, inherits, logical(1), what = "zeroGrob"))
  }
  if (!length(candidates)) {
    stop("Regional plot legend could not be extracted.", call. = FALSE)
  }
  g$grobs[[candidates[1L]]]
}

make_legend_panel <- function(legend_grob) {
  legend_panel <- ggplot() +
    theme_void() +
    theme(
      plot.background = element_rect(
        fill = "white",
        color = NA
      ),
      panel.background = element_rect(
        fill = "white",
        color = NA
      )
    )

  if (!is.null(legend_grob)) {
    legend_panel <- legend_panel +
      annotation_custom(
        grob = legend_grob,
        xmin = -Inf,
        xmax = Inf,
        ymin = -Inf,
        ymax = Inf
      )
  }

  return(legend_panel)
}

save_figure4_tiff <- function(
  panel_a,
  panel_b,
  panel_c,
  legend_panel,
  output_file
) {
  grDevices::tiff(
    filename = output_file,
    width = FIGURE4_TIFF_WIDTH_PX,
    height = FIGURE4_TIFF_HEIGHT_PX,
    units = "px",
    res = FIGURE4_TIFF_DPI,
    compression = "lzw"
  )

  grid::grid.newpage()

  figure_layout <- grid::viewport(
    layout = grid::grid.layout(
      nrow = 2,
      ncol = 2,
      widths = grid::unit(c(1, 1), "null"),
      heights = grid::unit(c(1, 1), "null")
    )
  )

  grid::pushViewport(figure_layout)

  print(
    panel_a,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    panel_b,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  print(
    panel_c,
    vp = grid::viewport(
      layout.pos.row = 2,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    legend_panel,
    vp = grid::viewport(
      layout.pos.row = 2,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  grid::upViewport()
  grDevices::dev.off()
}

save_figure4_pdf <- function(
  panel_a,
  panel_b,
  panel_c,
  legend_panel,
  output_file
) {
  grDevices::pdf(
    file = output_file,
    width = FIGURE4_TIFF_WIDTH_PX / FIGURE4_TIFF_DPI,
    height = FIGURE4_TIFF_HEIGHT_PX / FIGURE4_TIFF_DPI
  )

  grid::grid.newpage()

  figure_layout <- grid::viewport(
    layout = grid::grid.layout(
      nrow = 2,
      ncol = 2,
      widths = grid::unit(c(1, 1), "null"),
      heights = grid::unit(c(1, 1), "null")
    )
  )

  grid::pushViewport(figure_layout)

  print(
    panel_a,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    panel_b,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  print(
    panel_c,
    vp = grid::viewport(
      layout.pos.row = 2,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    legend_panel,
    vp = grid::viewport(
      layout.pos.row = 2,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  grid::upViewport()
  grDevices::dev.off()
}

save_figure6_tiff <- function(
  panel_a,
  panel_b,
  panel_c,
  output_file
) {
  grDevices::tiff(
    filename = output_file,
    width = FIGURE6_TIFF_WIDTH_PX,
    height = FIGURE6_TIFF_HEIGHT_PX,
    units = "px",
    res = FIGURE6_TIFF_DPI,
    compression = "lzw"
  )

  grid::grid.newpage()

  figure_layout <- grid::viewport(
    layout = grid::grid.layout(
      nrow = 1,
      ncol = 3,
      widths = grid::unit(c(1, 1, 1), "null"),
      heights = grid::unit(1, "null")
    )
  )

  grid::pushViewport(figure_layout)

  print(
    panel_a,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    panel_b,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  print(
    panel_c,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 3
    ),
    newpage = FALSE
  )

  grid::upViewport()
  grDevices::dev.off()
}

save_figure6_pdf <- function(
  panel_a,
  panel_b,
  panel_c,
  output_file
) {
  grDevices::pdf(
    file = output_file,
    width = FIGURE6_TIFF_WIDTH_PX / FIGURE6_TIFF_DPI,
    height = FIGURE6_TIFF_HEIGHT_PX / FIGURE6_TIFF_DPI
  )

  grid::grid.newpage()

  figure_layout <- grid::viewport(
    layout = grid::grid.layout(
      nrow = 1,
      ncol = 3,
      widths = grid::unit(c(1, 1, 1), "null"),
      heights = grid::unit(1, "null")
    )
  )

  grid::pushViewport(figure_layout)

  print(
    panel_a,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 1
    ),
    newpage = FALSE
  )

  print(
    panel_b,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 2
    ),
    newpage = FALSE
  )

  print(
    panel_c,
    vp = grid::viewport(
      layout.pos.row = 1,
      layout.pos.col = 3
    ),
    newpage = FALSE
  )

  grid::upViewport()
  grDevices::dev.off()
}

# 5. Figure 6: country-level verification and export ----------------------------

country_raw <- read_folder(COUNTRY_RAW_FOLDER, "Figure6")
country_input <- prepare_input(country_raw, country_locations, 2021, "Figure6")
country_linked <- link_sdi(country_input, "Figure6")
country_stats <- summarize_spearman(country_linked, "204 countries and territories, 2021")
stopifnot(all(country_stats$n == 204L))
write_result(country_linked, "Figure6_model_input_with_SDI.csv")
write_result(country_stats, "Figure6_country_Spearman_2021.csv")
top10 <- country_linked |>
  group_by(measure) |>
  arrange(desc(val), location, .by_group = TRUE) |>
  slice_head(n = 10L) |>
  ungroup() |>
  select(measure, location, year, SDI, val, source_age, source_file)
write_result(top10, "Figure6_top10_rates.csv")
cat("\nIndependent country-level Spearman results:\n")
print(country_stats[, c("outcome", "n", "spearman_rho", "p_value", "rho_2dp",
                         "max_rate_location", "max_rate")], row.names = FALSE)
compare_prior_audit(country_linked)

# Build Figure 6 with the original plotting function. The independent SDI
# linkage is deliberately NOT supplied to ggGBDsdiASR; it performs its own join.
country_plots <- list()
country_checks <- list()
for (spec in FIGURE6_PANEL_SPECS) {
  d <- country_input[country_input$measure == spec$measure_name, , drop = FALSE]
  expected <- country_linked[country_linked$measure == spec$measure_name, , drop = FALSE]
  stopifnot(nrow(d) == 204L)
  p <- make_figure6_panel(d, spec)
  country_checks[[spec$panel_id]] <- check_plot_data(p, expected, spec$panel_id)
  country_plots[[spec$panel_id]] <- p
  write_result(expected, spec$input_csv_name)
  if (WRITE_PANEL_PDFS) {
    ggsave(file.path(OUTPUT_DIR, spec$panel_pdf_name), p, width = 5.5, height = 4.2, dpi = 600)
  }
}
write_result(bind_rows(country_checks), "Figure6_plot_validation.csv")
save_figure6_tiff(country_plots[["Figure6A_ASIR"]], country_plots[["Figure6B_ASMR"]],
                  country_plots[["Figure6C_ASYR"]], file.path(OUTPUT_DIR, "Figure 6.tif"))
if (WRITE_COMBINED_PDFS) {
  save_figure6_pdf(country_plots[["Figure6A_ASIR"]], country_plots[["Figure6B_ASMR"]],
                   country_plots[["Figure6C_ASYR"]], file.path(OUTPUT_DIR, "Figure 6.pdf"))
}
saveRDS(country_plots, file.path(OUTPUT_DIR, "Figure6_plot_objects.rds"))

# 6. Optional Figure 4: regional validation ------------------------------------

if (RUN_REGIONAL) {
  regional_raw <- read_folder(REGIONAL_RAW_FOLDER, "Figure4")
  regional_input <- prepare_input(regional_raw, regional_locations, 1990:2021, "Figure4")
  regional_linked <- link_sdi(regional_input, "Figure4")
  regional_2021 <- regional_linked[regional_linked$year == 2021 &
                                   regional_linked$location != "Global", , drop = FALSE]
  stats_2021 <- summarize_spearman(regional_2021, "21 GBD regions, 2021, excluding Global")
  stats_pooled <- summarize_spearman(regional_linked, "Global + 21 regions, pooled 1990-2021")
  stopifnot(all(stats_2021$n == 21L), all(stats_pooled$n == 704L))
  write_result(regional_linked, "Figure4_model_input_with_SDI.csv")
  write_result(stats_2021, "Figure4_regional_Spearman_2021.csv")
  write_result(stats_pooled, "Figure4_regional_Spearman_pooled_1990_2021.csv")
  cat("\nRegional correlation, 21 regions in 2021 (manuscript comparison):\n")
  print(stats_2021, row.names = FALSE)
  cat("\nPooled regional correlation, 1990-2021 (original figure scope):\n")
  print(stats_pooled, row.names = FALSE)
  message("The pooled figure annotations are descriptive; repeated region-years are not independent.")
  regional_plots <- list()
  regional_checks <- list()
  legend_plot <- NULL
  for (spec in FIGURE4_PANEL_SPECS) {
    d <- regional_input[regional_input$measure == spec$measure_name, , drop = FALSE]
    expected <- regional_linked[regional_linked$measure == spec$measure_name, , drop = FALSE]
    stopifnot(nrow(d) == 704L)
    p <- make_figure4_panel(d, spec, show_legend = FALSE)
    regional_checks[[spec$panel_id]] <- check_plot_data(p, expected, spec$panel_id)
    regional_plots[[spec$panel_id]] <- p
    if (is.null(legend_plot)) legend_plot <- make_figure4_panel(d, spec, show_legend = TRUE)
    write_result(expected, spec$input_csv_name)
    if (WRITE_PANEL_PDFS) {
      ggsave(file.path(OUTPUT_DIR, spec$panel_pdf_name), p, width = 6, height = 5, dpi = 600)
    }
  }
  write_result(bind_rows(regional_checks), "Figure4_plot_validation.csv")
  legend_panel <- make_legend_panel(extract_legend(legend_plot))
  save_figure4_tiff(regional_plots[["Figure4A_ASIR"]], regional_plots[["Figure4B_ASMR"]],
                    regional_plots[["Figure4C_ASYR"]], legend_panel,
                    file.path(OUTPUT_DIR, "Figure 4.tif"))
  if (WRITE_COMBINED_PDFS) {
    save_figure4_pdf(regional_plots[["Figure4A_ASIR"]], regional_plots[["Figure4B_ASMR"]],
                     regional_plots[["Figure4C_ASYR"]], legend_panel,
                     file.path(OUTPUT_DIR, "Figure 4.pdf"))
  }
  saveRDS(regional_plots, file.path(OUTPUT_DIR, "Figure4_plot_objects.rds"))
} else {
  message("Regional verification skipped. Set RUN_REGIONAL <- TRUE and supply its raw CSVs to run it.")
}

capture.output(sessionInfo(), file = file.path(OUTPUT_DIR, "00_R_sessionInfo.txt"))
writeLines(c(
  "SDI-rate verification: GBD 2021, meningitis, both sexes, under-five Rate.",
  "Figure 6: 204 countries per outcome; 2021; unweighted Spearman correlation.",
  "Figure 4: optional regional validation; pooled and 2021-only results are separate.",
  "The 2021-only regional comparison excludes Global.",
  "Original under-five rates were not recalculated or age-standardized.",
  "Plot inputs and rendered points were checked against the independent SDI linkage.",
  "Compare country and regional CSVs with the manuscript before replacing figures.",
  "A successful run does not establish the cause of any error in older figure files."
), file.path(OUTPUT_DIR, "00_README_validation.txt"))
cat("\nVerification completed.\nOutput directory: ", OUTPUT_DIR, "\n", sep = "")
print(list.files(OUTPUT_DIR))
