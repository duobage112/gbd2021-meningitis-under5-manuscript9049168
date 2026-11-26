# ==============================================================================
# GBD 2021 UNDER-5 MENINGITIS | BAPC PROJECTIONS AND FIGURE REPRODUCTION
# Manuscript ID: 9049168
# Global, Regional, and National Trends and Inequalities in Meningitis Burden
# Among Children Younger Than 5 Years, 1990-2021, With Projections to 2045:
# A Population-Based Modelling Study Using GBD 2021
#
# Repository:
# https://github.com/duobage112/gbd2021-meningitis-under5-manuscript9049168
#
# Scope
# -----
# This standalone script integrates model fitting, Table 3/Table S12 numerical
# outputs, training-window sensitivity analysis and Figure 9/Figures S11-S25.
# It supersedes the projection/plotting workflow in the former R 4.3.3 script.
# It does NOT rerun the separate 1990-2014/2015-2021 temporal back-testing study.
# C1/C2 screening uses the archived validation metrics; NR* is provisional.
#
# Data availability and retrieval
# -------------------------------
# Obtain the GBD 2021 estimates via IHME's GBD Results Tool/GHDx, subject to
# applicable data-use terms. The code does not download or distribute raw data.
# https://ghdx.healthdata.org/gbd-2021-data-input-sources
# Select GBD 2021, cause Meningitis, both sexes, years 1990-2021 inclusive,
# Number AND Rate, Global AND all 21 GBD regions (IDs below).
# Age groups: <5 years, 5-9 years, ... , 90-94 years, 95+ years (20 groups).
# Do not select Age-standardized rates or All ages as the age-specific input.
# Download all three measures: Incidence, Deaths, YLDs.
#
# Suggested descriptive file names (both files must cover all 22 locations):
#   GBD2021_Meningitis_All_Ages_Deaths_Incidence.csv
#   GBD2021_Meningitis_All_Ages_YLDs_5YearIntervals.csv
# Store the two non-overlapping exports, or the original non-overlapping
# split GBD exports in the format accepted by gR::read_GBD, in:
#   data/GBD2021_Meningitis_All_Ages_1990_2021/
# This input directory should contain only the intended GBD exports.
# The expected selected dataset is 84,480 age-year-measure-location-metric
# records (66 series x 32 years x 20 age groups x 2 metrics).
# Additional years, measures, sexes and ages are filtered as in the source
# analysis; incomplete or duplicated selected observations are rejected.
#
# Model and environment
# ---------------------
# A: 66 location-outcome models, training 1990-2021, forecasts 2022-2045.
# B: global YLDs only, training 1990-2019, forecasts 2020-2045.
# The original gR::bapc(..., nyears=..., drop0number=FALSE) call is retained,
# with the same single-thread INLA settings used for the revised analysis.
# All 20 age groups enter model fitting. Only age 0-4 is reported.
# The posterior mean and central equal-tailed 95% CrI (2.5th/97.5th
# percentiles) are used in tables and plots. The median, 90% CrI and all
# available quantiles are retained separately. A1/A2 are calculated before
# rounding. A1 threshold=5, A2 threshold=100; original C1/C2 metrics are used.
#
# Reference environment recorded in the revised workbook:
# R 4.4.1; gR 0.0.0.9000; BAPC 0.0.37; INLA 24.12.11; Matrix 1.7.5;
# dplyr 1.2.1; tidyr 1.3.2; writexl 1.5.4; ggplot2 4.0.3.
# Install the matching packages in an isolated R library before running.
# In particular, use the SAME gR distribution used by the authors, including
# its population/projection resources and BAPC implementation. gR's exact
# source commit was not recorded in the supplied reference workbook. A
# matching version label alone does not establish source/data equivalence.
# Do not substitute an unrelated package with a similar name.
# No automatic installation or upgrade is performed. Different versions
# may change predictions; reference checks warn rather than replace results.
#
# Running this script
# -------------------
# Start a fresh R session with the repository as the working directory.
# RStudio: source("Figure_9_Figures_S11-S25_Table_3_Table_S12_BAPC_R4.4.1.R", encoding="UTF-8")
# Terminal: Rscript "Figure_9_Figures_S11-S25_Table_3_Table_S12_BAPC_R4.4.1.R"
# Default mode "all" starts from the raw GBD files and produces all outputs.
# Mode "figures_only" redraws the figures from an existing complete run;
# it does not require the original GBD files or refit the models.
# Configure paths/mode below or through the documented environment variables.
# All paths are configurable; no personal paths or drive letters are assumed.
# For INLA on Windows, use an ASCII-only working directory.
#
# Output
# ------
# output/BAPC_2022_2045_R4.4.1/
#   01_Inputs/      selected model input records
#   02_Checkpoints/ independent models for safe resumption
#   03_Results/     complete quantiles, history, sensitivity, Table 3/Table S12
#   04_Audit/       software, input checksums, legacy comparison, A1/A2/C1/C2
#   05_Figures/     sensitivity plot and original-style Figure 9/Figures S11-S25
#   06_INLA_Work/   local INLA working directory (if not overridden)
# All 16 numbered figures show 2022-2045 without censoring, on linear axes.
# Extreme/withheld model outputs remain visible for diagnostic transparency;
# NR decisions in the tables are not changed by the plotting procedure.
# Do not interpret withheld outputs as credible regional forecasts.
# ==============================================================================

# 01. Public configuration ------------------------------------------------------
# Environment variables can also be set with Sys.setenv() before source().
PROJECT_DIR <- normalizePath(Sys.getenv("BAPC_PROJECT_DIR", unset=getwd()),
                             winslash="/", mustWork=TRUE)
DATA_PATH <- Sys.getenv("GBD_DATA_PATH", unset=file.path(
    PROJECT_DIR,"data","GBD2021_Meningitis_All_Ages_1990_2021"))
OUTPUT_ROOT <- Sys.getenv("BAPC_OUTPUT_ROOT", unset=file.path(PROJECT_DIR,"output"))
RUN_ID <- Sys.getenv("BAPC_RUN_ID", unset="BAPC_2022_2045_R4.4.1")
RUN_MODE <- Sys.getenv("BAPC_RUN_MODE", unset="all") # "all" or "figures_only"
RESUME <- TRUE
STRICT_VERSIONS <- FALSE # TRUE stops if a recorded reference version differs.
INLA_THREADS <- 1L
INLA_KEEP <- TRUE
INLA_VERBOSE <- TRUE
PRED_END <- 2045L
YEARS_KEY <- c(2022L,2030L,2045L)
DPI <- 600
SCRIPT_REVISION <- "Integrated_BAPC_Figure9_S11-S25_R4.4.1_v1"

stopifnot(RUN_MODE %in% c("all","figures_only"),
          grepl("^[A-Za-z0-9][A-Za-z0-9_.-]*$",RUN_ID))
dir.create(OUTPUT_ROOT,recursive=TRUE,showWarnings=FALSE)
OUTPUT_ROOT <- normalizePath(OUTPUT_ROOT,winslash="/",mustWork=TRUE)
OUT <- file.path(OUTPUT_ROOT,RUN_ID)
dirs <- setNames(file.path(OUT,c("01_Inputs","02_Checkpoints","03_Results",
                              "04_Audit","05_Figures")),
                 c("input","cache","result","audit","figure"))
WORK_DIR <- Sys.getenv("BAPC_INLA_WORK_DIR",unset=file.path(OUT,"06_INLA_Work"))
RESULT_DIR <- unname(dirs["result"])
FIGURE_DIR <- file.path(dirs["figure"],"Figure_9_Figures_S11-S25")
if (RUN_MODE=="figures_only" && !dir.exists(RESULT_DIR))
    stop("Existing result directory not found: ",RESULT_DIR)

# Shared package/graphics checks, before any time-consuming model fit.
if (!requireNamespace("ggplot2",quietly=TRUE)) stop("Install ggplot2 first.")
if (!capabilities("cairo"))
    stop("Cairo graphics support is required for PDF/TIFF exports.")
library(ggplot2)

# PART I: FIT MODELS AND GENERATE TABLES (skip in figures_only mode) -------------
if (RUN_MODE=="all") {
    # 02. Packages, input provenance and software checks ----------------------------
    required <- c("gR","BAPC","INLA","Matrix","dplyr","tidyr","writexl","ggplot2")
    missing <- required[!vapply(required,requireNamespace,logical(1),quietly=TRUE)]
    if (length(missing)) stop("Install the required reference packages: ",
                              paste(missing,collapse=", "))
    suppressPackageStartupMessages({
        library(gR)
        library(INLA)
        library(dplyr)
        library(tidyr)
        library(ggplot2)
    })
    if (!file.exists(DATA_PATH)) stop("GBD input not found: ",DATA_PATH,
        "\nSee the data retrieval instructions at the top of this script.")
    DATA_PATH <- normalizePath(DATA_PATH,winslash="/",mustWork=TRUE)
    for (p in c(OUT,dirs,WORK_DIR)) {
        dir.create(p,recursive=TRUE,showWarnings=FALSE)
        if (!dir.exists(p) || file.access(p,2L)!=0L) stop("Directory not writable: ",p)
    }
    WORK_DIR <- normalizePath(WORK_DIR,winslash="/",mustWork=TRUE)
    if (is.na(iconv(WORK_DIR,from="",to="ASCII")))
        stop("Use an ASCII-only INLA work path via BAPC_INLA_WORK_DIR.")

    save_csv <- function(x,path) {
        # RDS is the lossless numerical master. Do not round computation results.
        old <- options(digits=17)
        on.exit(options(old),add=TRUE)
        write.csv(x,path,row.names=FALSE,na="")
    }
    save_checkpoint <- function(x,path) {
        tmp <- tempfile(pattern="checkpoint_",tmpdir=dirname(path),fileext=".rds")
        on.exit(unlink(tmp),add=TRUE)
        saveRDS(x,tmp)
        if (file.exists(path)) stop("Checkpoint exists; choose a new RUN_ID: ",path)
        if (!file.rename(tmp,path)) stop("Could not finalize checkpoint: ",path)
    }
    reference_versions <- c(R="4.4.1",gR="0.0.0.9000",BAPC="0.0.37",
                             INLA="24.12.11",Matrix="1.7.5",dplyr="1.2.1",
                             tidyr="1.3.2",writexl="1.5.4",ggplot2="4.0.3")
    actual_versions <- c(R=as.character(getRversion()),
        setNames(vapply(required,function(p) as.character(packageVersion(p)),""),required))
    package_field <- function(p,field) {
        x <- utils::packageDescription(p)[[field]]
        if (is.null(x)) "" else paste(as.character(x),collapse="; ")
    }
    versions <- data.frame(
        Package=c("R",required),
        Version=c(R.version.string,unname(actual_versions[required])),
        RemoteSha=c("",vapply(required,package_field,"",field="RemoteSha")),
        Reference=unname(reference_versions[c("R",required)]),
        Version_matches=unname(actual_versions[c("R",required)]==
                               reference_versions[c("R",required)]),
        stringsAsFactors=FALSE)
    save_csv(versions,file.path(dirs["audit"],"Software_Versions.csv"))
    capture.output(sessionInfo(),file=file.path(dirs["audit"],"SessionInfo.txt"))
    print(versions,row.names=FALSE)
    if (any(!versions$Version_matches)) {
        msg <- paste("Reference software versions differ:",
                     paste(versions$Package[!versions$Version_matches],collapse=", "),
                     "- numerical reproduction is not assured.")
        if (STRICT_VERSIONS) stop(msg) else warning(msg)
    }
    # Record the installed gR metadata and fingerprints of its bundled files.
    # These are not a substitute for making the exact package source available.
    capture.output(utils::packageDescription("gR"),
                   file=file.path(dirs["audit"],"gR_package_description.txt"))
    gr_root <- normalizePath(system.file(package="gR"),winslash="/",mustWork=TRUE)
    gr_files <- list.files(gr_root,recursive=TRUE,full.names=TRUE)
    gr_files <- gr_files[file.info(gr_files)$isdir %in% FALSE]
    gr_manifest <- data.frame(File=substring(gr_files,nchar(gr_root)+2L),
                               MD5=unname(tools::md5sum(gr_files)),
                               stringsAsFactors=FALSE)
    save_csv(gr_manifest,file.path(dirs["audit"],"gR_installed_files_md5.csv"))
    if (!nzchar(versions$RemoteSha[versions$Package=="gR"]))
        warning("gR source commit not recorded; verify exact author distribution and population resources.")
    # Record the actual data file names and checksums, not personal absolute paths.
    input_files <- if (dir.exists(DATA_PATH))
        list.files(DATA_PATH,recursive=TRUE,full.names=TRUE) else DATA_PATH
    input_files <- input_files[file.info(input_files)$isdir %in% FALSE]
    if (!length(input_files)) stop("No input data files found.")
    input_manifest <- data.frame(
        File=if(dir.exists(DATA_PATH)) substring(input_files,nchar(DATA_PATH)+2L)
             else basename(input_files),
        Bytes=unname(file.info(input_files)$size),
        MD5=unname(tools::md5sum(input_files)),
        stringsAsFactors=FALSE)
    if (anyNA(input_manifest$MD5) || anyNA(gr_manifest$MD5))
        stop("Could not fingerprint the data or installed gR package.")
    save_csv(input_manifest,file.path(dirs["audit"],"GBD_input_files_md5.csv"))

    # 03. Exact GBD locations and ages, from the original gR scripts -----------------
    locations <- data.frame(
        location_id = c(1, 100, 120, 124, 134, 96, 70, 21, 104, 65, 5, 159,
                        9, 32, 73, 42, 56, 138, 167, 199, 174, 192),
        location = c("Global", "High-income North America", "Andean Latin America",
                     "Central Latin America", "Tropical Latin America",
                     "Southern Latin America", "Australasia", "Oceania", "Caribbean",
                     "High-income Asia Pacific", "East Asia", "South Asia",
                     "Southeast Asia", "Central Asia", "Western Europe", "Central Europe",
                     "Eastern Europe", "North Africa and Middle East",
                     "Central Sub-Saharan Africa", "Western Sub-Saharan Africa",
                     "Eastern Sub-Saharan Africa", "Southern Sub-Saharan Africa"),
        stringsAsFactors = FALSE
    )
    measures <- c("Incidence", "Deaths", "YLDs")
    outcomes <- c(Incidence = "ASIR", Deaths = "ASMR", YLDs = "ASYR")
    ages <- c("<5 years", paste0(seq(5, 90, 5), "-", seq(9, 94, 5), " years"), "95+ years")
    age_tokens <- paste0(ages, "::")
    age_output <- c("0-4", "0 to 4", "<5", "<5 years", "0 to 4 years", "0-4 years")
    quantiles <- c("x_0.025Q","x_0.05Q","x_0.1Q","x_0.15Q","x_0.2Q",
                   "x_0.25Q","x_0.3Q","x_0.35Q","x_0.4Q","x_0.45Q","x_0.5Q",
                   "x_0.55Q","x_0.6Q","x_0.65Q","x_0.7Q","x_0.75Q","x_0.8Q",
                   "x_0.85Q","x_0.9Q","x_0.95Q","x_0.975Q")
    selectors <- function(fun, data, values, sentinel = "---ignore---") {
        do.call(fun, c(list(data), as.list(as.character(values)), list(sentinel)))
    }

    # 04. Original results: audit references, not inputs to any model ---------------
    old_table3 <- read.delim(text = paste(c(
        "location\tmeasure\tYear\tOld_Status\tOld_Mean\tOld_Lower\tOld_Upper",
        "Global\tIncidence\t2022\tReported\t148.75\t141.15\t156.60",
        "Global\tDeaths\t2022\tReported\t13.17\t12.37\t14.00",
        "Global\tYLDs\t2022\tReported\t8.21\t7.91\t8.52",
        "Global\tIncidence\t2030\tReported\t125.87\t93.30\t164.84",
        "Global\tDeaths\t2030\tReported\t8.31\t6.23\t10.77",
        "Global\tYLDs\t2030\tReported\t9.80\t6.82\t13.47",
        "Global\tIncidence\t2045\tReported\t109.14\t30.36\t256.37",
        "Global\tDeaths\t2045\tReported\t4.04\t1.26\t9.01",
        "Global\tYLDs\t2045\tReported\t18.18\t3.29\t49.89",
        "High-income North America\tIncidence\t2022\tReported\t7.40\t6.29\t8.63",
        "High-income North America\tDeaths\t2022\tReported\t0.52\t0.45\t0.59",
        "High-income North America\tYLDs\t2022\tReported\t0.24\t0.21\t0.27",
        "High-income North America\tIncidence\t2030\tReported\t7.50\t4.09\t12.26",
        "High-income North America\tDeaths\t2030\tReported\t0.43\t0.21\t0.73",
        "High-income North America\tYLDs\t2030\tReported\t0.26\t0.14\t0.43",
        "High-income North America\tIncidence\t2045\tReported\t14.11\t0.91\t47.18",
        "High-income North America\tDeaths\t2045\tReported\t0.65\t0.03\t2.13",
        "High-income North America\tYLDs\t2045\tReported\t0.57\t0.04\t1.91",
        "Andean Latin America\tIncidence\t2022\tReported\t21.12\t19.01\t23.37",
        "Andean Latin America\tDeaths\t2022\tReported\t1.39\t1.22\t1.57",
        "Andean Latin America\tYLDs\t2022\tReported\t1.10\t0.98\t1.23",
        "Andean Latin America\tIncidence\t2030\tReported\t16.76\t11.36\t23.56",
        "Andean Latin America\tDeaths\t2030\tReported\t0.74\t0.48\t1.09",
        "Andean Latin America\tYLDs\t2030\tReported\t1.06\t0.67\t1.59",
        "Andean Latin America\tIncidence\t2045\tReported\t13.82\t2.86\t36.12",
        "Andean Latin America\tDeaths\t2045\tReported\t0.29\t0.06\t0.77",
        "Andean Latin America\tYLDs\t2045\tReported\t1.37\t0.22\t3.94",
        "Central Latin America\tIncidence\t2022\tReported\t20.71\t18.15\t23.47",
        "Central Latin America\tDeaths\t2022\tReported\t1.89\t1.71\t2.08",
        "Central Latin America\tYLDs\t2022\tReported\t0.90\t0.83\t0.97",
        "Central Latin America\tIncidence\t2030\tReported\t17.17\t12.14\t23.31",
        "Central Latin America\tDeaths\t2030\tReported\t1.39\t0.64\t2.51",
        "Central Latin America\tYLDs\t2030\tReported\t0.87\t0.63\t1.17",
        "Central Latin America\tIncidence\t2045\tReported\t14.15\t4.01\t32.78",
        "Central Latin America\tDeaths\t2045\tNR\t\t\t",
        "Central Latin America\tYLDs\t2045\tReported\t0.98\t0.28\t2.30",
        "Tropical Latin America\tIncidence\t2022\tReported\t36.44\t32.47\t40.68",
        "Tropical Latin America\tDeaths\t2022\tReported\t1.66\t1.46\t1.87",
        "Tropical Latin America\tYLDs\t2022\tReported\t1.71\t1.58\t1.84",
        "Tropical Latin America\tIncidence\t2030\tReported\t37.04\t16.18\t68.86",
        "Tropical Latin America\tDeaths\t2030\tReported\t0.94\t0.35\t1.92",
        "Tropical Latin America\tYLDs\t2030\tReported\t1.95\t1.00\t3.28",
        "Tropical Latin America\tIncidence\t2045\tNR\t\t\t",
        "Tropical Latin America\tDeaths\t2045\tNR\t\t\t",
        "Tropical Latin America\tYLDs\t2045\tNR\t\t\t",
        "Southern Latin America\tIncidence\t2022\tReported\t19.03\t17.25\t20.91",
        "Southern Latin America\tDeaths\t2022\tReported\t1.23\t1.07\t1.41",
        "Southern Latin America\tYLDs\t2022\tReported\t0.93\t0.82\t1.06",
        "Southern Latin America\tIncidence\t2030\tReported\t15.01\t9.37\t22.37",
        "Southern Latin America\tDeaths\t2030\tReported\t0.63\t0.41\t0.91",
        "Southern Latin America\tYLDs\t2030\tReported\t1.13\t0.59\t1.92",
        "Southern Latin America\tIncidence\t2045\tReported\t14.35\t1.75\t43.10",
        "Southern Latin America\tDeaths\t2045\tReported\t0.22\t0.05\t0.53",
        "Southern Latin America\tYLDs\t2045\tReported\t3.36\t0.16\t11.41",
        "Australasia\tIncidence\t2022\tReported\t14.38\t12.95\t15.89",
        "Australasia\tDeaths\t2022\tReported\t0.78\t0.59\t1.00",
        "Australasia\tYLDs\t2022\tReported\t0.52\t0.42\t0.65",
        "Australasia\tIncidence\t2030\tReported\t15.78\t8.37\t26.15",
        "Australasia\tDeaths\t2030\tReported\t0.85\t0.26\t1.93",
        "Australasia\tYLDs\t2030\tReported\t0.58\t0.28\t1.06",
        "Australasia\tIncidence\t2045\tReported\t37.86\t1.95\t125.50",
        "Australasia\tDeaths\t2045\tNR\t\t\t",
        "Australasia\tYLDs\t2045\tReported\t1.51\t0.07\t5.00",
        "Oceania\tIncidence\t2022\tReported\t178.81\t168.62\t189.36",
        "Oceania\tDeaths\t2022\tReported\t10.40\t7.34\t14.13",
        "Oceania\tYLDs\t2022\tReported\t9.58\t8.76\t10.46",
        "Oceania\tIncidence\t2030\tReported\t177.23\t123.38\t243.81",
        "Oceania\tDeaths\t2030\tNR\t\t\t",
        "Oceania\tYLDs\t2030\tReported\t9.77\t6.54\t13.96",
        "Oceania\tIncidence\t2045\tReported\t224.45\t45.76\t586.53",
        "Oceania\tDeaths\t2045\tNR\t\t\t",
        "Oceania\tYLDs\t2045\tReported\t13.27\t2.54\t35.80",
        "Caribbean\tIncidence\t2022\tReported\t186.14\t175.94\t196.63",
        "Caribbean\tDeaths\t2022\tReported\t17.11\t15.79\t18.50",
        "Caribbean\tYLDs\t2022\tReported\t10.06\t9.35\t10.79",
        "Caribbean\tIncidence\t2030\tReported\t168.52\t110.15\t242.01",
        "Caribbean\tDeaths\t2030\tReported\t13.50\t9.36\t18.72",
        "Caribbean\tYLDs\t2030\tReported\t11.19\t7.79\t15.34",
        "Caribbean\tIncidence\t2045\tReported\t199.98\t27.99\t583.55",
        "Caribbean\tDeaths\t2045\tReported\t10.77\t2.47\t27.13",
        "Caribbean\tYLDs\t2045\tReported\t17.02\t3.80\t43.05",
        "High-income Asia Pacific\tIncidence\t2022\tReported\t12.40\t10.63\t14.34",
        "High-income Asia Pacific\tDeaths\t2022\tReported\t0.23\t0.18\t0.27",
        "High-income Asia Pacific\tYLDs\t2022\tReported\t0.41\t0.35\t0.48",
        "High-income Asia Pacific\tIncidence\t2030\tReported\t17.76\t5.87\t38.18",
        "High-income Asia Pacific\tDeaths\t2030\tReported\t0.17\t0.09\t0.29",
        "High-income Asia Pacific\tYLDs\t2030\tReported\t0.56\t0.19\t1.19",
        "High-income Asia Pacific\tIncidence\t2045\tNR\t\t\t",
        "High-income Asia Pacific\tDeaths\t2045\tReported\t0.17\t0.01\t0.53",
        "High-income Asia Pacific\tYLDs\t2045\tNR\t\t\t",
        "East Asia\tIncidence\t2022\tReported\t15.04\t12.48\t17.88",
        "East Asia\tDeaths\t2022\tReported\t1.19\t1.09\t1.29",
        "East Asia\tYLDs\t2022\tReported\t0.65\t0.61\t0.69",
        "East Asia\tIncidence\t2030\tReported\t8.83\t5.41\t13.29",
        "East Asia\tDeaths\t2030\tReported\t0.52\t0.23\t0.99",
        "East Asia\tYLDs\t2030\tReported\t0.55\t0.27\t0.95",
        "East Asia\tIncidence\t2045\tReported\t4.41\t0.69\t12.52",
        "East Asia\tDeaths\t2045\tNR\t\t\t",
        "East Asia\tYLDs\t2045\tNR\t\t\t",
        "South Asia\tIncidence\t2022\tReported\t140.59\t129.72\t151.98",
        "South Asia\tDeaths\t2022\tReported\t11.65\t10.17\t13.25",
        "South Asia\tYLDs\t2022\tReported\t7.84\t7.56\t8.12",
        "South Asia\tIncidence\t2030\tReported\t118.21\t85.66\t157.44",
        "South Asia\tDeaths\t2030\tReported\t8.10\t5.81\t10.96",
        "South Asia\tYLDs\t2030\tReported\t7.53\t4.85\t10.96",
        "South Asia\tIncidence\t2045\tReported\t102.74\t26.81\t246.66",
        "South Asia\tDeaths\t2045\tReported\t4.74\t1.46\t10.77",
        "South Asia\tYLDs\t2045\tReported\t10.77\t1.21\t33.51",
        "Southeast Asia\tIncidence\t2022\tReported\t80.03\t74.81\t85.45",
        "Southeast Asia\tDeaths\t2022\tReported\t9.32\t8.79\t9.86",
        "Southeast Asia\tYLDs\t2022\tReported\t3.25\t3.11\t3.39",
        "Southeast Asia\tIncidence\t2030\tReported\t50.29\t39.31\t63.05",
        "Southeast Asia\tDeaths\t2030\tReported\t5.17\t4.07\t6.45",
        "Southeast Asia\tYLDs\t2030\tReported\t3.19\t2.18\t4.46",
        "Southeast Asia\tIncidence\t2045\tReported\t23.30\t8.93\t47.03",
        "Southeast Asia\tDeaths\t2045\tReported\t1.89\t0.74\t3.77",
        "Southeast Asia\tYLDs\t2045\tReported\t4.21\t0.70\t11.83",
        "Central Asia\tIncidence\t2022\tReported\t55.06\t50.28\t60.10",
        "Central Asia\tDeaths\t2022\tReported\t2.19\t1.92\t2.47",
        "Central Asia\tYLDs\t2022\tReported\t2.80\t2.60\t3.01",
        "Central Asia\tIncidence\t2030\tReported\t49.34\t31.97\t71.62",
        "Central Asia\tDeaths\t2030\tReported\t1.48\t0.60\t2.88",
        "Central Asia\tYLDs\t2030\tReported\t2.80\t1.77\t4.14",
        "Central Asia\tIncidence\t2045\tReported\t57.05\t8.18\t166.21",
        "Central Asia\tDeaths\t2045\tNR\t\t\t",
        "Central Asia\tYLDs\t2045\tReported\t4.16\t0.51\t12.61",
        "Western Europe\tIncidence\t2022\tReported\t12.33\t11.61\t13.09",
        "Western Europe\tDeaths\t2022\tReported\t0.64\t0.57\t0.70",
        "Western Europe\tYLDs\t2022\tReported\t0.45\t0.41\t0.50",
        "Western Europe\tIncidence\t2030\tReported\t10.29\t7.28\t13.97",
        "Western Europe\tDeaths\t2030\tReported\t0.42\t0.26\t0.62",
        "Western Europe\tYLDs\t2030\tReported\t0.46\t0.29\t0.68",
        "Western Europe\tIncidence\t2045\tReported\t9.26\t2.02\t23.72",
        "Western Europe\tDeaths\t2045\tReported\t0.26\t0.04\t0.75",
        "Western Europe\tYLDs\t2045\tReported\t0.66\t0.09\t1.97",
        "Central Europe\tIncidence\t2022\tReported\t15.15\t13.93\t16.43",
        "Central Europe\tDeaths\t2022\tReported\t0.67\t0.57\t0.78",
        "Central Europe\tYLDs\t2022\tReported\t0.61\t0.54\t0.68",
        "Central Europe\tIncidence\t2030\tReported\t10.78\t7.72\t14.37",
        "Central Europe\tDeaths\t2030\tReported\t0.40\t0.22\t0.61",
        "Central Europe\tYLDs\t2030\tReported\t0.47\t0.32\t0.65",
        "Central Europe\tIncidence\t2045\tReported\t6.73\t1.81\t15.64",
        "Central Europe\tDeaths\t2045\tReported\t0.21\t0.03\t0.58",
        "Central Europe\tYLDs\t2045\tReported\t0.34\t0.09\t0.82",
        "Eastern Europe\tIncidence\t2022\tReported\t35.51\t30.30\t41.23",
        "Eastern Europe\tDeaths\t2022\tReported\t1.57\t1.27\t1.91",
        "Eastern Europe\tYLDs\t2022\tReported\t1.65\t1.52\t1.78",
        "Eastern Europe\tIncidence\t2030\tReported\t24.97\t14.27\t39.47",
        "Eastern Europe\tDeaths\t2030\tReported\t1.30\t0.14\t4.04",
        "Eastern Europe\tYLDs\t2030\tReported\t1.32\t0.77\t2.07",
        "Eastern Europe\tIncidence\t2045\tReported\t21.45\t1.84\t68.65",
        "Eastern Europe\tDeaths\t2045\tNR\t\t\t",
        "Eastern Europe\tYLDs\t2045\tReported\t1.53\t0.11\t5.11",
        "North Africa and Middle East\tIncidence\t2022\tReported\t49.12\t45.99\t52.38",
        "North Africa and Middle East\tDeaths\t2022\tReported\t3.98\t3.71\t4.25",
        "North Africa and Middle East\tYLDs\t2022\tReported\t2.30\t2.19\t2.41",
        "North Africa and Middle East\tIncidence\t2030\tReported\t35.26\t24.63\t48.32",
        "North Africa and Middle East\tDeaths\t2030\tReported\t2.55\t1.40\t4.13",
        "North Africa and Middle East\tYLDs\t2030\tReported\t2.39\t1.64\t3.33",
        "North Africa and Middle East\tIncidence\t2045\tReported\t24.29\t4.97\t63.85",
        "North Africa and Middle East\tDeaths\t2045\tReported\t2.33\t0.12\t7.66",
        "North Africa and Middle East\tYLDs\t2045\tReported\t3.45\t0.61\t9.58",
        "Central Sub-Saharan Africa\tIncidence\t2022\tReported\t221.54\t204.55\t239.33",
        "Central Sub-Saharan Africa\tDeaths\t2022\tReported\t16.18\t14.70\t17.75",
        "Central Sub-Saharan Africa\tYLDs\t2022\tReported\t17.21\t16.47\t17.98",
        "Central Sub-Saharan Africa\tIncidence\t2030\tReported\t156.53\t101.54\t226.98",
        "Central Sub-Saharan Africa\tDeaths\t2030\tReported\t7.75\t4.23\t12.69",
        "Central Sub-Saharan Africa\tYLDs\t2030\tReported\t18.89\t12.31\t27.26",
        "Central Sub-Saharan Africa\tIncidence\t2045\tReported\t119.37\t16.09\t348.40",
        "Central Sub-Saharan Africa\tDeaths\t2045\tReported\t4.23\t0.20\t13.65",
        "Central Sub-Saharan Africa\tYLDs\t2045\tReported\t33.29\t4.22\t100.43",
        "Western Sub-Saharan Africa\tIncidence\t2022\tReported\t482.11\t441.30\t525.06",
        "Western Sub-Saharan Africa\tDeaths\t2022\tReported\t47.07\t42.36\t52.09",
        "Western Sub-Saharan Africa\tYLDs\t2022\tReported\t22.72\t22.01\t23.44",
        "Western Sub-Saharan Africa\tIncidence\t2030\tReported\t439.82\t102.05\t1106.68",
        "Western Sub-Saharan Africa\tDeaths\t2030\tReported\t36.76\t5.64\t105.71",
        "Western Sub-Saharan Africa\tYLDs\t2030\tReported\t25.94\t19.29\t33.81",
        "Western Sub-Saharan Africa\tIncidence\t2045\tNR\t\t\t",
        "Western Sub-Saharan Africa\tDeaths\t2045\tNR\t\t\t",
        "Western Sub-Saharan Africa\tYLDs\t2045\tReported\t40.38\t10.38\t97.42",
        "Eastern Sub-Saharan Africa\tIncidence\t2022\tReported\t286.25\t270.97\t302.01",
        "Eastern Sub-Saharan Africa\tDeaths\t2022\tReported\t23.65\t21.94\t25.44",
        "Eastern Sub-Saharan Africa\tYLDs\t2022\tReported\t20.69\t19.95\t21.43",
        "Eastern Sub-Saharan Africa\tIncidence\t2030\tReported\t217.93\t169.47\t274.20",
        "Eastern Sub-Saharan Africa\tDeaths\t2030\tReported\t13.26\t9.83\t17.33",
        "Eastern Sub-Saharan Africa\tYLDs\t2030\tReported\t22.81\t15.74\t31.48",
        "Eastern Sub-Saharan Africa\tIncidence\t2045\tReported\t147.29\t51.93\t309.42",
        "Eastern Sub-Saharan Africa\tDeaths\t2045\tReported\t5.20\t1.57\t11.73",
        "Eastern Sub-Saharan Africa\tYLDs\t2045\tReported\t37.01\t6.35\t102.77",
        "Southern Sub-Saharan Africa\tIncidence\t2022\tReported\t119.96\t102.35\t139.33",
        "Southern Sub-Saharan Africa\tDeaths\t2022\tReported\t10.34\t8.40\t12.53",
        "Southern Sub-Saharan Africa\tYLDs\t2022\tReported\t6.70\t6.27\t7.15",
        "Southern Sub-Saharan Africa\tIncidence\t2030\tReported\t111.82\t60.80\t183.65",
        "Southern Sub-Saharan Africa\tDeaths\t2030\tReported\t9.22\t3.93\t17.56",
        "Southern Sub-Saharan Africa\tYLDs\t2030\tReported\t7.19\t4.94\t9.99",
        "Southern Sub-Saharan Africa\tIncidence\t2045\tReported\t187.72\t11.08\t636.00",
        "Southern Sub-Saharan Africa\tDeaths\t2045\tNR\t\t\t",
        "Southern Sub-Saharan Africa\tYLDs\t2045\tReported\t10.64\t2.08\t28.34"
    ), collapse = "\n"), stringsAsFactors = FALSE, na.strings = "")
    legacy_diagnostics <- read.delim(text = paste(c(
        "location\tmeasure\tLegacy_MAPE\tLegacy_C1",
        "Global\tIncidence\t3.1557\tFALSE",
        "High-income Asia Pacific\tIncidence\t37.517\tFALSE",
        "High-income North America\tIncidence\t13.438\tFALSE",
        "Western Europe\tIncidence\t14.997\tFALSE",
        "Australasia\tIncidence\t21.083\tFALSE",
        "Andean Latin America\tIncidence\t11.708\tFALSE",
        "Tropical Latin America\tIncidence\t35.899\tFALSE",
        "Central Latin America\tIncidence\t24.009\tFALSE",
        "Southern Latin America\tIncidence\t14.026\tFALSE",
        "Caribbean\tIncidence\t11.358\tFALSE",
        "Central Europe\tIncidence\t19.114\tFALSE",
        "Eastern Europe\tIncidence\t19.666\tFALSE",
        "Central Asia\tIncidence\t24.661\tFALSE",
        "North Africa and Middle East\tIncidence\t18.728\tFALSE",
        "South Asia\tIncidence\t5.4276\tFALSE",
        "Southeast Asia\tIncidence\t2.1855\tFALSE",
        "East Asia\tIncidence\t2.6364\tFALSE",
        "Oceania\tIncidence\t10.442\tFALSE",
        "Western Sub-Saharan Africa\tIncidence\t7.4854\tFALSE",
        "Eastern Sub-Saharan Africa\tIncidence\t5.7901\tFALSE",
        "Central Sub-Saharan Africa\tIncidence\t5.7291\tFALSE",
        "Southern Sub-Saharan Africa\tIncidence\t18.496\tFALSE",
        "Global\tDeaths\t16.261\tFALSE",
        "High-income Asia Pacific\tDeaths\t9.8414\tFALSE",
        "High-income North America\tDeaths\t15.609\tFALSE",
        "Western Europe\tDeaths\t15.285\tFALSE",
        "Australasia\tDeaths\t24.969\tFALSE",
        "Andean Latin America\tDeaths\t3.4782\tFALSE",
        "Tropical Latin America\tDeaths\t34.371\tFALSE",
        "Central Latin America\tDeaths\t13.586\tFALSE",
        "Southern Latin America\tDeaths\t12.394\tFALSE",
        "Caribbean\tDeaths\t7.88\tFALSE",
        "Central Europe\tDeaths\t17.364\tFALSE",
        "Eastern Europe\tDeaths\t48.212\tFALSE",
        "Central Asia\tDeaths\t1.7711\tFALSE",
        "North Africa and Middle East\tDeaths\t2.9266\tFALSE",
        "South Asia\tDeaths\t35.684\tFALSE",
        "Southeast Asia\tDeaths\t3.22\tFALSE",
        "East Asia\tDeaths\t7.9817\tFALSE",
        "Oceania\tDeaths\t330.09\tTRUE",
        "Western Sub-Saharan Africa\tDeaths\t27.914\tFALSE",
        "Eastern Sub-Saharan Africa\tDeaths\t4.9107\tFALSE",
        "Central Sub-Saharan Africa\tDeaths\t25.348\tFALSE",
        "Southern Sub-Saharan Africa\tDeaths\t14.249\tFALSE",
        "Global\tYLDs\t18.04\tFALSE",
        "High-income Asia Pacific\tYLDs\t38.327\tFALSE",
        "High-income North America\tYLDs\t17.092\tFALSE",
        "Western Europe\tYLDs\t7.3154\tFALSE",
        "Australasia\tYLDs\t21.263\tFALSE",
        "Andean Latin America\tYLDs\t14.429\tFALSE",
        "Tropical Latin America\tYLDs\t24.381\tFALSE",
        "Central Latin America\tYLDs\t18.594\tFALSE",
        "Southern Latin America\tYLDs\t24.867\tFALSE",
        "Caribbean\tYLDs\t5.6877\tFALSE",
        "Central Europe\tYLDs\t13.05\tFALSE",
        "Eastern Europe\tYLDs\t27.583\tFALSE",
        "Central Asia\tYLDs\t24.067\tFALSE",
        "North Africa and Middle East\tYLDs\t20.894\tFALSE",
        "South Asia\tYLDs\t23.308\tFALSE",
        "Southeast Asia\tYLDs\t19.508\tFALSE",
        "East Asia\tYLDs\t6.3088\tFALSE",
        "Oceania\tYLDs\t12.47\tFALSE",
        "Western Sub-Saharan Africa\tYLDs\t15.199\tFALSE",
        "Eastern Sub-Saharan Africa\tYLDs\t16.906\tFALSE",
        "Central Sub-Saharan Africa\tYLDs\t20.564\tFALSE",
        "Southern Sub-Saharan Africa\tYLDs\t12.71\tFALSE"
    ), collapse = "\n"), stringsAsFactors = FALSE)
    stopifnot(nrow(old_table3) == 198L, nrow(legacy_diagnostics) == 66L)
    save_csv(old_table3, file.path(dirs["audit"], "Original_Table3_reference.csv"))
    save_csv(legacy_diagnostics, file.path(dirs["audit"], "Original_S3_TableS7_MAPE_reference.csv"))

    # 05. Read and validate GBD data -------------------------------------------------
    message("Reading original GBD data: ", DATA_PATH)
    raw <- gR::read_GBD(DATA_PATH)
    need <- c("year", "cause", "measure", "metric", "location_id", "location",
              "sex", "age", "val", "lower", "upper")
    if (!all(need %in% names(raw))) stop("Missing GBD columns: ", paste(setdiff(need, names(raw)), collapse = ", "))
    message("Raw data: ", nrow(raw), " rows; ", ncol(raw), " columns.")
    print(sort(unique(raw$measure)))
    print(sort(unique(raw$year)))
    base <- raw %>% filter(cause == "Meningitis")
    base <- select_metric(base, "Number", "Rate", "---ignore---")
    if (!nrow(base)) stop("No meningitis Number/Rate data found.")
    rm(raw)

    # Validate complete age-year-metric cells before any fitting.
    check_input <- function(d, measure_name, loc, loc_id, end_year) {
        expected <- expand.grid(year = 1990:end_year, age = ages,
                                metric = c("Number", "Rate"), stringsAsFactors = FALSE)
        if (!nrow(d)) stop("No selected data.")
        if (!all(d$cause == "Meningitis") || !all(d$measure == measure_name) ||
            !all(d$location == loc) || !all(d$location_id == loc_id) || !all(d$sex == "Both"))
            stop("Input identity mismatch.")
        k <- paste(d$year, d$age, d$metric, sep = "|")
        e <- paste(expected$year, expected$age, expected$metric, sep = "|")
        if (anyDuplicated(k) || !setequal(k, e) || nrow(d) != nrow(expected)) {
            stop("Incomplete/duplicate/unexpected input cells. Rows=", nrow(d),
                 "; expected=", nrow(expected), "; missing=", length(setdiff(e, k)),
                 "; extra=", length(setdiff(k, e)), ".")
        }
        if (!is.numeric(d$val) || any(!is.finite(d$val)) || any(d$val < 0))
            stop("Invalid Number/Rate values; inspect original data.")
        # A zero Number/Rate pair may prevent a population offset from being derived.
        # Do not silently delete zero observations, add constants, or impute values.
        if (any(d$val == 0))
            stop("Zero input value: review population offsets/zero counts before fitting. No data altered.")
        invisible(TRUE)
    }
    prepare_input <- function(measure_name, loc, loc_id) {
        # Preserve the selection functions and order of the successful gR workflow.
        d <- select_measure(base, measure_name, "---ignore---")
        d <- select_location(d, paste0(loc_id, "-->", loc), "----ignore----")
        d <- selectors(select_year, d, 1990:2021)
        d <- selectors(select_age, d, age_tokens)
        d <- select_sex(d, "Both", "---ignore---")
        d
    }

    tasks_a <- tidyr::expand_grid(location_id = locations$location_id, measure = measures) %>%
        left_join(locations, by = "location_id") %>%
        mutate(Model = "A", Training_End = 2021L)
    # Run Global YLDs A and B first so reviewer sensitivity results can be saved early.
    tasks <- bind_rows(
        filter(tasks_a, location_id == 1, measure == "YLDs"),
        filter(tasks_a, location_id == 1, measure == "YLDs") %>%
            mutate(Model = "B", Training_End = 2019L),
        filter(tasks_a, !(location_id == 1 & measure == "YLDs"))
    ) %>%
        mutate(Key = sprintf("%s_%03d_%s", Model, location_id, measure))
    stopifnot(nrow(tasks) == 67L, !anyDuplicated(tasks$Key))
    save_csv(tasks, file.path(dirs["audit"], "Model_Tasks.csv"))

    # 06. Validate and extract model output -----------------------------------------
    extract_output <- function(obj, task) {
        if (!is.list(obj) || !"agespec_rate" %in% names(obj)) stop("Missing agespec_rate.")
        d <- as.data.frame(obj$agespec_rate)
        cols <- c("cause", "measure", "location", "location_id", "sex", "age",
                  "year", "pointdata", "mean", quantiles)
        if (!all(cols %in% names(d))) stop("Incomplete gR result columns.")
        if (nrow(d) != 56L * 20L || length(unique(d$age)) != 20L ||
            !setequal(as.integer(d$year), 1990:2045) ||
            anyDuplicated(d[c("age", "year")]) != 0L)
            stop("Unexpected age/year dimensions in agespec_rate.")
        allowed_measure <- if (task$measure == "YLDs")
            c("YLDs", "YLDs (Years Lived with Disability)") else task$measure
        if (!all(d$cause == "Meningitis") || !all(d$measure %in% allowed_measure) ||
            !all(d$location_id == task$location_id) || !all(d$location == task$location) ||
            !all(d$sex == "Both"))
            stop("Result identity mismatch.")
        future <- d[d$year > task$Training_End, , drop = FALSE]
        if (nrow(future) != (PRED_END - task$Training_End) * 20L ||
            !all(is.na(future$pointdata))) stop("Unexpected future observation or forecast length.")
        u <- d[d$age %in% age_output, , drop = FALSE]
        if (nrow(u) != 56L || anyDuplicated(u$year) != 0L ||
            !setequal(as.integer(u$year), 1990:2045)) stop("Unexpected under-five output.")
        f <- u[u$year > task$Training_End, , drop = FALSE]
        if (!all(vapply(f[c("mean", quantiles)], is.numeric, logical(1))) ||
            any(!is.finite(as.matrix(f[c("mean", quantiles)]))))
            stop("Nonfinite under-five forecasts.")
        if (any(f$mean < 0) || any(as.matrix(f[quantiles]) < 0))
            stop("Negative rate forecasts; inspect numerical output.")
        if (!all(vapply(seq_len(length(quantiles)-1L),function(i)
            all(f[[quantiles[i]]] <= f[[quantiles[i+1L]]]),logical(1))))
            stop("Posterior quantiles not ordered.")
        # Keep every source quantile and retain source labels; no rounding.
        u$Output_Measure <- u$measure
        u$measure <- task$measure
        u$Model <- task$Model
        u$Training_End <- task$Training_End
        u$Key <- task$Key
        u$Period <- ifelse(u$year <= task$Training_End, "Training", "Projection")
        u[order(u$year), , drop = FALSE]
    }

    # 07. Fit or resume one independent series --------------------------------------
    fit_one <- function(task) {
        d <- prepare_input(task$measure, task$location, task$location_id)
        check_input(d, task$measure, task$location, task$location_id, 2021L)
        history <- d[d$age == "<5 years" & d$metric == "Rate",
                     c("location_id", "location", "measure", "year", "val", "lower", "upper")]
        if (task$Model == "B") {
            # The only change is exclusion of 2020 and 2021 disease data.
            d <- d[d$year <= 2019L, , drop = FALSE]
        }
        check_input(d, task$measure, task$location, task$location_id, task$Training_End)
        settings <- list(
            script_revision = SCRIPT_REVISION, versions = versions, task = as.list(task),
            gR_manifest = gr_manifest,
            nyears = PRED_END - task$Training_End, drop0number = FALSE,
            INLA_threads = INLA_THREADS, INLA_keep = INLA_KEEP, INLA_verbose = INLA_VERBOSE
        )
        path <- file.path(dirs["cache"], paste0(task$Key, ".rds"))
        if (file.exists(path)) {
            if (!RESUME) stop("Checkpoint exists. Use RESUME=TRUE or a new RUN_ID.")
            cached <- readRDS(path)
            if (!identical(cached$input, d) || !identical(cached$settings, settings))
                stop("Checkpoint input/software/settings mismatch. Use a new RUN_ID.")
            model <- cached$model
            u <- extract_output(model, task)
            resumed <- TRUE
        } else {
            saveRDS(d, file.path(dirs["input"], paste0(task$Key, "_input.rds")))
            # Same core model call as the previously successful Global YLDs fit.
            model <- gR::bapc(d, nyears = PRED_END - task$Training_End, drop0number = FALSE)
            u <- extract_output(model, task)
            save_checkpoint(list(input = d, settings = settings, model = model), path)
            resumed <- FALSE
        }
        save_csv(u, file.path(dirs["result"], paste0(task$Key, "_under5.csv")))
        list(under5 = u, history = history, resumed = resumed)
    }

    # 08. Preserve the successful INLA environment and save progress ----------------
    run_tasks <- function() {
        old_wd <- getwd()
        old_threads <- INLA::inla.getOption("num.threads")
        old_keep <- tryCatch(INLA::inla.getOption("keep"), error = function(e) NULL)
        trace_active <- FALSE
        on.exit({
            if (trace_active) try(untrace("inla", where = asNamespace("INLA")), silent = TRUE)
            if (!is.null(old_threads)) try(INLA::inla.setOption(num.threads = old_threads), silent = TRUE)
            if (!is.null(old_keep)) try(INLA::inla.setOption(keep = old_keep), silent = TRUE)
            setwd(old_wd)
        }, add = TRUE)
        setwd(WORK_DIR)
        INLA::inla.setOption(num.threads = INLA_THREADS)
        INLA::inla.setOption(keep = INLA_KEEP)
        # Reproduce the trace configuration that worked in the user's R session.
        tracer_expr <- substitute({
            verbose <- VERBOSE_VALUE
            num.threads <- THREAD_VALUE
            keep <- KEEP_VALUE
        }, list(VERBOSE_VALUE = INLA_VERBOSE, THREAD_VALUE = INLA_THREADS, KEEP_VALUE = INLA_KEEP))
        trace("inla", where = asNamespace("INLA"), tracer = tracer_expr, print = FALSE)
        trace_active <- TRUE

        status <- tasks %>% mutate(Status = "Pending", Error = "")
        results <- vector("list", nrow(tasks))
        histories <- vector("list", nrow(tasks))
        save_csv(status, file.path(dirs["audit"], "Model_Status.csv"))
        for (i in seq_len(nrow(tasks))) {
            task <- tasks[i, , drop = FALSE]
            message("\n===== ", i, "/", nrow(tasks), " | ", task$Key, " | ", task$location, " =====")
            status$Status[i] <- "Running"
            save_csv(status, file.path(dirs["audit"], "Model_Status.csv"))
            ans <- tryCatch(fit_one(task), error = function(e) e)
            if (inherits(ans, "error")) {
                status$Status[i] <- "Failed"
                status$Error[i] <- conditionMessage(ans)
                message("FAILED: ", status$Error[i])
                # A numerical or data problem is not automatically a clinical NR.
            } else {
                results[[i]] <- ans$under5
                histories[[i]] <- ans$history
                status$Status[i] <- if (ans$resumed) "Resumed" else "Success"
                message("Saved: ", task$Key)
            }
            save_csv(status, file.path(dirs["audit"], "Model_Status.csv"))
            # Early reviewer endpoint, written as soon as A and B are available.
            if (i == 2L && !is.null(results[[1]]) && !is.null(results[[2]])) {
                early <- bind_rows(results[1:2]) %>% filter(year %in% c(2020, 2021, 2022, 2030, 2045),
                                                                   Period == "Projection")
                save_csv(early, file.path(dirs["result"], "Global_ASYR_Sensitivity_Early.csv"))
            }
        }
        list(results = bind_rows(results), history = distinct(bind_rows(histories)), status = status)
    }

    run <- run_tasks()
    status <- run$status
    if (!nrow(run$results)) stop("No successful model outputs. Inspect 04_Audit/Model_Status.csv.")
    raw_results <- run$results
    history <- run$history %>%
        rename(Year = year, GBD_Rate = val, Lower_95_UI = lower, Upper_95_UI = upper)
    saveRDS(raw_results, file.path(dirs["result"], "All_Under5_Quantiles.rds"))
    save_csv(raw_results, file.path(dirs["result"], "All_Under5_Quantiles.csv"))
    save_csv(history, file.path(dirs["result"], "GBD_Historical_Under5.csv"))

    # 09. Formal result definition ---------------------------------------------------
    summary_all <- raw_results %>% transmute(
        Key, Model, Training_End, location_id, location, measure,
        Outcome = unname(outcomes[measure]), Year = as.integer(year), Period,
        Pointdata = pointdata, Mean = mean, Median = x_0.5Q,
        Lower_90_CrI = x_0.05Q, Upper_90_CrI = x_0.95Q,
        Lower_95_CrI = x_0.025Q, Upper_95_CrI = x_0.975Q
    )
    future <- summary_all %>% filter(Period == "Projection")
    save_csv(summary_all, file.path(dirs["result"], "All_Under5_Summary.csv"))
    save_csv(future, file.path(dirs["result"], "All_Projections.csv"))
    main <- future %>% filter(Model == "A")
    key_predictions <- main %>% filter(Year %in% YEARS_KEY)

    # 10. Major Point 1: Global ASYR sensitivity ------------------------------------
    global_reference <- history %>%
        filter(location == "Global", measure == "YLDs", Year %in% c(2019, 2021)) %>%
        arrange(Year)
    sensitivity <- future %>% filter(location == "Global", measure == "YLDs",
                                   Year %in% c(2020, 2021, 2022, 2030, 2045))
    sensitivity_2030 <- filter(sensitivity, Year == 2030)
    direction <- function(delta) ifelse(is.na(delta), NA_character_,
                                        ifelse(delta > 0, "Increase", ifelse(delta < 0, "Decrease", "Equal")))
    if (nrow(global_reference) == 2L && nrow(sensitivity_2030) > 0L) {
        ref19 <- global_reference$GBD_Rate[global_reference$Year == 2019]
        ref21 <- global_reference$GBD_Rate[global_reference$Year == 2021]
        sensitivity_2030 <- sensitivity_2030 %>%
            mutate(GBD_2021 = ref21, GBD_Training_End = ifelse(Training_End == 2019, ref19, ref21),
                   Change_vs_2021_pct = 100 * (Mean / GBD_2021 - 1),
                   Direction_vs_2021 = direction(Mean - GBD_2021),
                   Change_vs_Training_End_pct = 100 * (Mean / GBD_Training_End - 1),
                   Direction_vs_Training_End = direction(Mean - GBD_Training_End),
                   Includes_fixed_2021_point = Lower_95_CrI <= GBD_2021 & Upper_95_CrI >= GBD_2021,
                   Includes_fixed_training_end_point = Lower_95_CrI <= GBD_Training_End &
                                                       Upper_95_CrI >= GBD_Training_End)
        if (all(c("A", "B") %in% sensitivity_2030$Model)) {
            a <- sensitivity_2030$Mean[sensitivity_2030$Model == "A"]
            sensitivity_2030 <- sensitivity_2030 %>%
                mutate(Difference_vs_A = Mean - a, Relative_difference_vs_A_pct = 100 * (Mean/a - 1))
        }
    }
    save_csv(sensitivity_2030, file.path(dirs["result"], "Sensitivity_2030.csv"))
    print(as.data.frame(sensitivity_2030), digits = 10, row.names = FALSE)

    # 11. Reconcile every original Table 3 cell --------------------------------------
    # Always retain failed/missing rows in the 198-cell audit; no fabricated estimates.
    audit <- old_table3 %>%
        left_join(select(key_predictions, location, measure, Year, Mean, Median,
                         Lower_90_CrI, Upper_90_CrI, Lower_95_CrI, Upper_95_CrI),
                  by = c("location", "measure", "Year")) %>%
        left_join(select(filter(status, Model == "A"), location, measure, Status, Error),
                  by = c("location", "measure")) %>%
        mutate(Outcome = unname(outcomes[measure]),
               Mean_difference = Mean - Old_Mean,
               Lower_90_difference = Lower_90_CrI - Old_Lower,
               Upper_90_difference = Upper_90_CrI - Old_Upper,
               Match_old_90_at_2dp = ifelse(Old_Status == "Reported" & is.finite(Mean),
                   round(Mean, 2) == Old_Mean &
                   round(Lower_90_CrI, 2) == Old_Lower &
                   round(Upper_90_CrI, 2) == Old_Upper, NA),
               Match_old_95_at_2dp = ifelse(Old_Status == "Reported" & is.finite(Mean),
                   round(Mean, 2) == Old_Mean &
                   round(Lower_95_CrI, 2) == Old_Lower &
                   round(Upper_95_CrI, 2) == Old_Upper, NA))
    save_csv(audit, file.path(dirs["audit"], "Original_vs_Reanalysis_Table3.csv"))

    # 12. Recheck A1/A2; legacy validation metrics are explicitly separated ----------
    # A1: 2045 posterior mean / 2022 posterior mean >= 5.
    # A2: 2045 upper / lower nominal 95% CrI >= 100, or lower bound zero.
    # C1/C2 below are copied from original Supplementary material 3 for AUDIT ONLY.
    # Do not treat the hybrid screening as fully revalidated model performance.
    baseline22 <- key_predictions %>% filter(Year == 2022) %>%
        transmute(location, measure, Mean_2022 = Mean)
    screen <- audit %>%
        filter(Year == 2045) %>%
        left_join(baseline22, by = c("location", "measure")) %>%
        left_join(legacy_diagnostics, by = c("location", "measure")) %>%
        mutate(
            Valid_Forecast = Status %in% c("Success", "Resumed") &
                             is.finite(Mean) & Mean >= 0 & is.finite(Mean_2022) & Mean_2022 > 0 &
                             is.finite(Lower_95_CrI) & is.finite(Upper_95_CrI) &
                             Lower_95_CrI >= 0 & Upper_95_CrI >= Lower_95_CrI,
            Ratio_A1 = ifelse(Valid_Forecast, Mean / Mean_2022, NA_real_),
            Lower95_Zero = ifelse(Valid_Forecast, Lower_95_CrI == 0, NA),
            Ratio_A2_95 = ifelse(Valid_Forecast & Lower_95_CrI > 0,
                                 Upper_95_CrI / Lower_95_CrI, NA_real_),
            Ratio_A2_90 = ifelse(is.finite(Lower_90_CrI) & Lower_90_CrI > 0,
                                 Upper_90_CrI / Lower_90_CrI, NA_real_),
            A1 = ifelse(Valid_Forecast, Ratio_A1 >= 5, NA),
            A2_95 = ifelse(Valid_Forecast, Lower95_Zero | Ratio_A2_95 >= 100, NA),
            C1_legacy = Legacy_C1,
            C2_legacy = Legacy_MAPE >= 50,
            Provisional_Flag = ifelse(Valid_Forecast, A1 | A2_95 | C1_legacy | C2_legacy, NA),
            Screening_Status = case_when(
                !Valid_Forecast ~ "Review missing/invalid model",
                Provisional_Flag ~ "NR candidate - verify",
                TRUE ~ "Report candidate - verify"
            )
        )
    save_csv(screen, file.path(dirs["audit"], "Screening_2045_95CrI.csv"))

    # Same original threshold grid; counts conditional on legacy C1/C2 and new projections.
    thresholds <- data.frame(A1_Threshold = c(5, 5, 5, 3, 10, 5),
                             A2_Threshold = c(50, 100, 200, 100, 100, 100),
                             C2_MAPE_Threshold = c(50, 50, 50, 50, 50, 30))
    threshold_counts <- bind_rows(lapply(seq_len(nrow(thresholds)), function(i) {
        t <- thresholds[i, , drop = FALSE]
        f <- with(screen, Valid_Forecast & (Ratio_A1 >= t$A1_Threshold |
                  Lower95_Zero | Ratio_A2_95 >= t$A2_Threshold |
                  C1_legacy | Legacy_MAPE >= t$C2_MAPE_Threshold))
        regional <- screen$location != "Global"
        data.frame(t, Regional_expected = 63,
                   Regional_assessed = sum(regional & screen$Valid_Forecast, na.rm = TRUE),
                   Regional_candidates = sum(regional & f, na.rm = TRUE),
                   Regional_unassessed = sum(regional & !screen$Valid_Forecast, na.rm = TRUE),
                   Global_candidates = sum(!regional & f, na.rm = TRUE),
                   Global_assessed = sum(!regional & screen$Valid_Forecast, na.rm = TRUE),
                   Validation_source = "Legacy Supplementary 3; not recalculated")
    }))
    save_csv(threshold_counts, file.path(dirs["audit"], "Provisional_Threshold_Sensitivity.csv"))

    # 13. Table 3 candidate: keep raw estimates, apply flags only to display ----------
    # "Review" is not NR. C1 applies to 2030/2045; other criteria only to 2045.
    # No automatic final withholding or replacement of the original manuscript.
    table_long <- audit %>%
        left_join(select(screen, location, measure, Provisional_Flag, Screening_Status),
                  by = c("location", "measure")) %>%
        left_join(legacy_diagnostics, by = c("location", "measure")) %>%
        mutate(
            Display_Status = case_when(
                !Status %in% c("Success", "Resumed") | !is.finite(Mean) |
                    !is.finite(Lower_95_CrI) | !is.finite(Upper_95_CrI) |
                    Mean < 0 | Lower_95_CrI < 0 | Upper_95_CrI < Lower_95_CrI ~ "Review",
                Year == 2045 & is.na(Provisional_Flag) ~ "Review",
                Year == 2045 & Provisional_Flag ~ "NR candidate",
                Year == 2030 & Legacy_C1 ~ "NR candidate",
                TRUE ~ "Reported candidate"
            ),
            Mean_95CrI = ifelse(is.finite(Mean) & is.finite(Lower_95_CrI) & is.finite(Upper_95_CrI),
                               sprintf("%.2f (%.2f, %.2f)", Mean, Lower_95_CrI, Upper_95_CrI), NA_character_),
            Candidate_Display = case_when(
                Display_Status == "Review" ~ "Review",
                Display_Status == "NR candidate" ~ "NR*",
                TRUE ~ Mean_95CrI
            )
        )
    # Use the original location order and year/outcome order.
    table_wide <- table_long %>%
        mutate(location = factor(location, levels = locations$location),
               Column = factor(paste(Year, Outcome, sep = "_"),
                               levels = as.vector(outer(c("ASIR", "ASMR", "ASYR"),
                                                        YEARS_KEY, function(a, b) paste(b, a, sep = "_"))))) %>%
        select(location, Column, Candidate_Display) %>%
        arrange(location, Column) %>%
        pivot_wider(names_from = Column, values_from = Candidate_Display) %>%
        arrange(location) %>%
        mutate(location = as.character(location))
    save_csv(table_long, file.path(dirs["result"], "Table3_candidate_long.csv"))
    save_csv(table_wide, file.path(dirs["result"], "Table3_candidate_wide.csv"))
    # Table 3 and Table S12 use the same numerical grid.
    # NR* remains a provisional flag until C1/C2 are independently reconciled.
    save_csv(table_wide,file.path(dirs["result"],"TableS12_candidate_wide.csv"))

    # 14. Excel export --------------------------------------------------------------
    # Use RDS/CSV as unrounded master; Excel presentation is not the fitting source.
    # Avoid exporting infinite values as numbers to Excel.
    excel_safe <- function(d) {
        d <- as.data.frame(d)
        for (nm in names(d)) if (is.numeric(d[[nm]])) d[[nm]][!is.finite(d[[nm]])] <- NA_real_
        d
    }
    audit_notes <- data.frame(
        Topic = c("Primary interval", "Audit interval", "Point estimate", "Input age groups",
                  "Global YLDs sensitivity", "Original Table3 comparison",
                  "C1/C2 status", "A2 rule", "NR*", "Review", "Software", "Coverage",
                  "Zero inputs", "Precision", "Input source"),
        Note = c("2.5th to 97.5th percentiles; nominal 95% CrI",
                 "5th to 95th percentiles; central 90% CrI",
                 "Posterior mean; median exported separately",
                 "All 20 groups fitted; age 0-4 extracted",
                 "A: train 1990-2021; B: train 1990-2019; compare 2030",
                 "Original submitted Table 3; audit reference only, not model input",
                 "Original Supplementary material 3 validation metrics; not recalculated",
                 "2045 upper/lower 95% interval ratio >=100 or zero lower bound",
                 "Provisional NR candidate using new A1/A2 and legacy C1/C2; not final",
                 "Missing, failed or invalid output; no invented result",
                 "Same versions for A and B; see Software_Versions.csv",
                 "No new back-test or coverage claim; baseline inclusion is descriptive",
                 "No imputation/deletion; inspect any failed zero-valued input",
                 "RDS master preserves R numeric precision; round only displayed Table3 cells",
                 "See GBD_input_files_md5.csv for the input file manifest")
    )
    sheets <- list(
        Readme = audit_notes,
        Status = status,
        Table3_candidate = table_wide,
        Table3_unmasked = table_long,
        Sensitivity_2030 = sensitivity_2030,
        Sensitivity_key_years = sensitivity,
        GBD_Global_Reference = global_reference,
        Original_Table3_Audit = audit,
        A1_A2_2045 = screen,
        Threshold_audit = threshold_counts,
        All_Projections = future,
        All_Under5_Quantiles = raw_results,
        GBD_History = history,
        Legacy_MAPE_C1 = legacy_diagnostics,
        Software_Versions = versions
    )
    xlsx_path <- file.path(dirs["result"], "Meningitis_BAPC_Reanalysis.xlsx")
    writexl::write_xlsx(lapply(sheets, excel_safe), path = xlsx_path)

    # 15. Global ASYR sensitivity figure (separate from numbered figures) ------------
    splot <- future %>% filter(location == "Global", measure == "YLDs", Year <= 2030)
    if (nrow(splot) && all(c("A", "B") %in% splot$Model)) {
        h <- filter(history, location == "Global", measure == "YLDs", Year >= 2010)
        p <- ggplot() +
            geom_ribbon(data = splot, aes(Year, ymin = Lower_95_CrI, ymax = Upper_95_CrI, fill = Model),
                        alpha = .15) +
            geom_line(data = splot, aes(Year, Mean, color = Model), linewidth = .9) +
            geom_line(data = h, aes(Year, GBD_Rate), color = "#222222", linewidth = .75) +
            geom_point(data = h, aes(Year, GBD_Rate), color = "#222222", size = 1.2) +
            geom_vline(xintercept = 2021, linetype = "dotted", color = "grey50") +
            scale_color_manual(values = c(A = "#2166AC", B = "#B35806"),
                               labels = c(A = "1990-2021", B = "1990-2019")) +
            scale_fill_manual(values = c(A = "#2166AC", B = "#B35806"),
                              labels = c(A = "1990-2021", B = "1990-2019")) +
            labs(title = "Sensitivity of global ASYR projections",
                 subtitle = "Model training ending in 2021 versus 2019",
                 x = "Year", y = "YLD rate per 100,000 population",
                 color = "Training", fill = "Training",
                 caption = "Black: historical GBD estimates. Ribbons: nominal 95% CrI.") +
            theme_bw(base_size = 11) + theme(legend.position = "bottom")
        ggsave(file.path(dirs["figure"], "Global_ASYR_Sensitivity_2030.pdf"), p, width = 8, height = 5.5)
        ggsave(file.path(dirs["figure"], "Global_ASYR_Sensitivity_2030.png"), p, width = 8, height = 5.5, dpi = 300)
    }

    # 16. Reference checks (the revised analysis, not fitting inputs) ---------------
    # These comparisons use two-decimal display precision only. Differences are
    # recorded and warned about; no computed values are ever overwritten.
    reference_global <- read.delim(text=paste(c(
        "measure\tYear\tReference_Mean95CrI",
        "Incidence\t2022\t147.81 (138.29, 157.79)",
        "Deaths\t2022\t13.14 (12.18, 14.15)",
        "YLDs\t2022\t8.20 (7.84, 8.57)",
        "Incidence\t2030\t121.76 (86.01, 167.56)",
        "Deaths\t2030\t8.21 (5.82, 11.25)",
        "YLDs\t2030\t9.76 (6.36, 14.31)",
        "Incidence\t2045\t99.08 (23.67, 279.40)",
        "Deaths\t2045\t3.92 (1.00, 10.70)",
        "YLDs\t2045\t17.88 (2.50, 64.04)"
    ),collapse="\n"),stringsAsFactors=FALSE)

    reference_global_check <- reference_global %>%
        left_join(select(filter(table_long,location=="Global"),
                         measure,Year,Mean_95CrI,Display_Status),by=c("measure","Year")) %>%
        mutate(Matches=!is.na(Mean_95CrI) & Mean_95CrI==Reference_Mean95CrI)
    save_csv(reference_global_check,file.path(dirs["audit"],"Revised_global_reference_check.csv"))
    if (!all(reference_global_check$Matches))
        warning("Global reference values differ; inspect input and software provenance.")
    reference_sensitivity <- read.delim(text=paste(c(
        "Model\tReference_Mean95CrI",
        "A\t9.76 (6.36, 14.31)",
        "B\t7.30 (4.20, 11.82)"
    ),collapse="\n"),stringsAsFactors=FALSE)

    reference_sensitivity_check <- reference_sensitivity %>%
        left_join(mutate(sensitivity_2030,Computed=sprintf("%.2f (%.2f, %.2f)",
                   Mean,Lower_95_CrI,Upper_95_CrI)) %>% select(Model,Computed),by="Model") %>%
        mutate(Matches=!is.na(Computed) & Computed==Reference_Mean95CrI)
    save_csv(reference_sensitivity_check,file.path(dirs["audit"],"Revised_sensitivity_reference_check.csv"))
    if (!all(reference_sensitivity_check$Matches))
        warning("Sensitivity reference values differ; inspect input and software provenance.")

    # 17. Completion status and one coherent plotting bundle ------------------------
    capture.output(sessionInfo(),file=file.path(dirs["audit"],"SessionInfo_final.txt"))
    cat("\n===== REANALYSIS STATUS =====\n")
    print(table(status$Status))
    cat("Main-model success:",sum(status$Model=="A" & status$Status %in% c("Success","Resumed")),"/66\n")
    cat("Sensitivity success:",sum(status$Model=="B" & status$Status %in% c("Success","Resumed")),"/1\n")
    cat("Excel:",xlsx_path,"\n")
    if (any(!status$Status %in% c("Success","Resumed")))
        stop("Partial results saved. Inspect Model_Status.csv and resume the missing models before drawing numbered figures.")
    # Save a single coherent, unrounded bundle, avoiding mixed-run plotting inputs.
    saveRDS(list(raw=raw_results,history=history,audit=table_long,candidate=table_wide),
            file.path(RESULT_DIR,"Figure9_S11-S25_Plot_Inputs.rds"))
    message("All 67 model tasks returned validated outputs.")
    message("NR flags remain provisional: C1/C2 use legacy validation results.")

}

# PART II: NUMBERED FIGURES (both run modes) ------------------------------------
# 18. Retrieve a coherent set of projection outputs -----------------------------
dir.create(FIGURE_DIR,recursive=TRUE,showWarnings=FALSE)
if (!dir.exists(FIGURE_DIR)) stop("Cannot create figure output directory.")
bundle_path <- file.path(RESULT_DIR,"Figure9_S11-S25_Plot_Inputs.rds")
if (RUN_MODE=="all") {
    # No re-import or chance of combining data from different runs.
    plot_inputs <- list(raw=raw_results,history=history,audit=table_long,candidate=table_wide)
} else if (file.exists(bundle_path)) {
    plot_inputs <- readRDS(bundle_path)
} else {
    # Compatibility with previously generated reanalysis outputs.
    # Read a complete set of the previous CSV/RDS results, or use ONE workbook.
    raw_rds <- file.path(RESULT_DIR,"All_Under5_Quantiles.rds")
    raw_csv <- file.path(RESULT_DIR,"All_Under5_Quantiles.csv")
    old_files <- setNames(file.path(RESULT_DIR,c("GBD_Historical_Under5.csv",
        "Table3_candidate_long.csv","Table3_candidate_wide.csv")),
        c("history","audit","candidate"))
    if ((file.exists(raw_rds)||file.exists(raw_csv)) && all(file.exists(old_files))) {
        plot_inputs <- list(raw=if(file.exists(raw_rds)) readRDS(raw_rds) else
                            read.csv(raw_csv,check.names=FALSE,stringsAsFactors=FALSE))
        for (nm in names(old_files))
            plot_inputs[[nm]] <- read.csv(old_files[[nm]],check.names=FALSE,stringsAsFactors=FALSE)
    } else {
        xlsx <- file.path(RESULT_DIR,"Meningitis_BAPC_Reanalysis.xlsx")
        if (!file.exists(xlsx)) stop("Complete previous outputs not found in ",RESULT_DIR)
        if (!requireNamespace("readxl",quietly=TRUE))
            stop("Install readxl for the Excel-only fallback, or restore complete CSV/RDS outputs.")
        sheets <- c(raw="All_Under5_Quantiles",history="GBD_History",
                    audit="Table3_unmasked",candidate="Table3_candidate")
        plot_inputs <- lapply(sheets,function(sh)
            as.data.frame(readxl::read_excel(xlsx,sheet=sh)))
    }
}
if (!all(c("raw","history","audit","candidate") %in% names(plot_inputs)))
    stop("Incomplete plotting input bundle.")
raw <- as.data.frame(plot_inputs$raw)
history <- as.data.frame(plot_inputs$history)
audit <- as.data.frame(plot_inputs$audit)
candidate <- as.data.frame(plot_inputs$candidate)

# 19. Validate plot data and all posterior quantiles -----------------------------
lower <- c("x_0.025Q","x_0.05Q","x_0.1Q","x_0.15Q","x_0.2Q",
           "x_0.25Q","x_0.3Q","x_0.35Q","x_0.4Q","x_0.45Q")
upper <- c("x_0.975Q","x_0.95Q","x_0.9Q","x_0.85Q","x_0.8Q",
           "x_0.75Q","x_0.7Q","x_0.65Q","x_0.6Q","x_0.55Q")
mass <- c(95,90,80,70,60,50,40,30,20,10)
q_order <- c(lower, "x_0.5Q", rev(upper))
needed <- c("Model","Training_End","Period","location","measure","year",
            "mean","pointdata",q_order)
if (!all(needed %in% names(raw))) stop("Missing raw quantile columns.")
if (!all(c("location","measure","Year","GBD_Rate") %in% names(history)))
    stop("Missing history columns.")
if (!all(c("location","measure","Year","Mean","Lower_95_CrI",
           "Upper_95_CrI","Candidate_Display","Display_Status","Status") %in% names(audit)))
    stop("Missing Table 3 audit columns.")

# No use of the 1990-2019 sensitivity model in these figures.
raw <- raw[raw$Model == "A" & raw$Training_End == 2021, , drop = FALSE]
pred <- raw[raw$year >= 2022 & raw$Period == "Projection", , drop = FALSE]
history <- history[history$Year >= 1990 & history$Year <= 2021, , drop = FALSE]
stopifnot(nrow(raw) == 3696L, nrow(pred) == 1584L,
          nrow(history) == 2112L, nrow(audit) == 198L, nrow(candidate) == 22L)
stopifnot(!anyDuplicated(pred[c("location","measure","year")]),
          !anyDuplicated(history[c("location","measure","Year")]),
          !anyDuplicated(audit[c("location","measure","Year")]),
          !anyDuplicated(candidate$location),
          all(is.na(pred$pointdata)),
          all(is.finite(as.matrix(pred[c("mean", q_order)]))),
          all(pred$mean >= 0),
          all(as.matrix(pred[q_order]) >= 0),
          all(vapply(seq_len(length(q_order)-1L), function(i)
              all(pred[[q_order[i]]] <= pred[[q_order[i+1L]]]), logical(1))),
          all(audit$Status %in% c("Success","Resumed")))

# 20. Exact original figure-to-series map --------------------------------------
outcome <- c(Incidence = "ASIR", Deaths = "ASMR", YLDs = "ASYR")
panel_name <- c(Incidence = "Incidence", Deaths = "Mortality", YLDs = "YLDs")
fig_map <- data.frame(
    Figure = paste0("S",11:25),
    location = c(
        "Central Sub-Saharan Africa", "Central Sub-Saharan Africa",
        "Eastern Sub-Saharan Africa", "Eastern Sub-Saharan Africa",
        "Oceania", "Oceania",
        "South Asia", "South Asia",
        "Western Sub-Saharan Africa", "Western Sub-Saharan Africa",
        "Central Sub-Saharan Africa", "Eastern Sub-Saharan Africa",
        "Oceania", "South Asia", "Western Sub-Saharan Africa"),
    measure = c(rep(c("Incidence","Deaths"),5),rep("YLDs",5)),
    stringsAsFactors = FALSE
)
fig_map$Outcome <- unname(outcome[fig_map$measure])

# 21. Verify all 198 publication cells against the unrounded posterior results --
key <- function(loc, measure, year) paste(loc,measure,year,sep="|")
idx <- match(key(audit$location,audit$measure,audit$Year),
             key(pred$location,pred$measure,pred$year))
stopifnot(!anyNA(idx))
same_number <- function(x,y) isTRUE(all.equal(as.numeric(x),as.numeric(y),
                                              tolerance=1e-12,check.attributes=FALSE))
stopifnot(same_number(audit$Mean,pred$mean[idx]),
          same_number(audit$Lower_95_CrI,pred$x_0.025Q[idx]),
          same_number(audit$Upper_95_CrI,pred$x_0.975Q[idx]))

audit$Figure_value <- sprintf("%.2f (%.2f, %.2f)",pred$mean[idx],
                               pred$x_0.025Q[idx],pred$x_0.975Q[idx])
audit$Is_NR <- audit$Candidate_Display %in% c("NR","NR*")
stopifnot(all(audit$Display_Status %in% c("Reported candidate","NR candidate")),
          all(audit$Is_NR == (audit$Display_Status == "NR candidate")),
          all(audit$Figure_value[!audit$Is_NR] == audit$Candidate_Display[!audit$Is_NR]))
for (i in seq_len(nrow(audit))) {
    column <- paste(audit$Year[i],outcome[audit$measure[i]],sep="_")
    j <- match(audit$location[i],candidate$location)
    stopifnot(!is.na(j),column %in% names(candidate))
    x <- sub("\\*$","",as.character(candidate[[column]][j]))
    y <- sub("\\*$","",audit$Candidate_Display[i])
    if (!identical(x,y)) stop("Wide/long table mismatch at row ",i)
}
# The revised reference run had 0, 1 and 23 NR cells in 2022, 2030 and 2045.
# Record deviations from that run, but never force an expected NR count.
nr_count <- data.frame(
    Year=c(2022L,2030L,2045L),Reference_NR=c(0L,1L,23L),
    Recomputed_NR=vapply(c(2022L,2030L,2045L),function(y)
        sum(audit$Is_NR & audit$Year==y),integer(1)))
nr_count$Matches <- nr_count$Reference_NR==nr_count$Recomputed_NR
write.csv(nr_count,file.path(FIGURE_DIR,"Reference_NR_counts.csv"),row.names=FALSE)
if (!all(nr_count$Matches) || any(audit$Is_NR & audit$location=="Global"))
    warning("NR decisions differ from the revised reference run; inspect the screening results.")
write.csv(audit[c("location","measure","Year","Mean","Lower_95_CrI",
                  "Upper_95_CrI","Candidate_Display","Is_NR")],
          file.path(FIGURE_DIR,"Figure_Table3_consistency.csv"),row.names=FALSE)

# 22. Fan styles ---------------------------------------------------------------
# Outer to inner. This preserves the old nested-fan appearance but adds
# the missing 95% envelope. Inner bands are still posterior quantile bands,
# NOT independent 95% intervals. Mean need not be inside every inner band.
global_fills <- grDevices::colorRampPalette(
    c("#D3DEE1","#B5C6DA","#849DD5","#496BC9","#1643BF")
)(10)
supp_fills <- rep("#00008B",10)
supp_alpha <- seq(0.05,0.40,length.out=10)
global_alpha <- rep(1,10)
# Original Figure 9 is Times New Roman and supplementary plots use sans.
font_main <- "Times New Roman"
font_supp <- "sans"
history_line_col <- "#A7B4DA"  # visible but light, matching the original historical line
year_breaks <- seq(1990,2040,10)
# Do not change the y-axis to a reversed axis or crop extreme estimates.
num_label <- function(x) {
    finite <- x[is.finite(x)]
    scientific <- length(finite)>0L && max(abs(finite))>=1e6
    format(x,trim=TRUE,scientific=scientific,big.mark="",digits=6)
}

# 23. Draw a single series -----------------------------------------------------
get_series <- function(loc, meas) {
    h <- history[history$location==loc & history$measure==meas, , drop=FALSE]
    d <- pred[pred$location==loc & pred$measure==meas, , drop=FALSE]
    a <- audit[audit$location==loc & audit$measure==meas, , drop=FALSE]
    h <- h[order(h$Year), , drop=FALSE]
    d <- d[order(d$year), , drop=FALSE]
    a <- a[order(a$Year), , drop=FALSE]
    stopifnot(identical(as.integer(h$Year),1990:2021),
              identical(as.integer(d$year),2022:2045),
              identical(as.integer(a$Year),c(2022L,2030L,2045L)),
              all(is.finite(h$GBD_Rate)), all(h$GBD_Rate>=0))
    list(h=h,d=d,a=a,end_year=2045L)
}
make_panel <- function(loc, meas, global=FALSE, tag=NULL) {
    s <- get_series(loc,meas)
    h <- s$h
    d <- s$d
    stopifnot(nrow(d)==24L, identical(as.integer(d$year),2022:2045))
    title <- if (global) unname(panel_name[meas]) else loc
    h$Panel <- title
    d$Panel <- title

    p <- ggplot()
    # 10 fan layers, broadest first, darkest last. No rounding.
    for (j in seq_along(mass)) {
        # Use the actual posterior percentiles for each band.
        band <- data.frame(year=d$year,lo=d[[lower[j]]],hi=d[[upper[j]]],Panel=d$Panel)
        p <- p + geom_ribbon(data=band,aes(x=year,ymin=lo,ymax=hi),
            fill=if(global)global_fills[j] else supp_fills[j],
            alpha=if(global)global_alpha[j] else supp_alpha[j],
            colour=NA)
    }
    # Original style: a visible historical solid line (1990-2021) plus black points.
    # GBD history is not the fitted posterior median or mean.
    p <- p + geom_line(data=h,aes(x=Year,y=GBD_Rate),
                       colour=history_line_col,
                       linewidth=if(global).70 else .60,
                       linetype="solid",
                       alpha=1,
                       lineend="round")
    # Smaller historical dots in the compact three-panel Figure 9.
    # Keep the original supplementary-figure point size unchanged.
    p <- p + geom_point(data=h,aes(x=Year,y=GBD_Rate),
                        colour="#040404",shape=16,
                        size=if(global)0.55 else 1.5,
                        stroke=if(global)0 else 0.5)
    # Posterior-mean prediction line: keep it visible but not overly thick.
    if (nrow(d)>1L)
        p <- p + geom_line(data=d,aes(x=year,y=mean),
                           colour="#00005E",
                           linewidth=if(global).60 else .75,
                           linetype="solid",
                           alpha=1,
                           lineend="round")
    # Draw posterior-mean points in ALL panels, above the projection line.
    # Figure 9 uses the same small black dots as its historical series.
    # Supplementary figures retain their previous point size.
    p <- p + geom_point(data=d,aes(x=year,y=mean),
                        colour="#040404",shape=16,
                        size=if(global)0.55 else 1.5,
                        stroke=if(global)0 else 0.5)
    # 2021 is the last observed year; vertical boundary is NOT 2020.
    p <- p + geom_vline(xintercept=2021,
                        linetype="dashed",colour="black",
                        linewidth=0.6,alpha=1)

    # All panels show the entire raw projection on a linear y-axis.
    # Axis limits are data-driven; do not hide, cap, or transform extreme values.
    p <- p + scale_x_continuous(breaks=year_breaks,limits=c(1988,2047),
                                expand=expansion(mult=0)) +
        labs(x="Year",y=unname(outcome[meas])) +
        expand_limits(y=0) +
        scale_y_continuous(labels=num_label,expand=expansion(mult=c(.025,.055)))
    if (global) {
        # Recreate the original main-figure panel: grey header, thick frame,
        # vertical decade labels, no grid, Times New Roman, A/B/C.
        p <- p + facet_wrap(~Panel,ncol=1) +
            labs(tag=tag) +
            theme_bw(base_size=9,base_family=font_main) +
            theme(panel.grid=element_blank(),
                  panel.border=element_rect(colour="black",fill=NA,linewidth=.8),
                  strip.background=element_rect(fill="#D0D9DA",colour=NA),
                  strip.text=element_text(size=11,margin=margin(3,0,3,0)),
                  axis.text.x=element_text(angle=90,hjust=1,vjust=.5,colour="black",size=8),
                  axis.text.y=element_text(colour="black",size=8),
                  axis.title=element_text(colour="black",size=9.5),
                  axis.ticks=element_line(colour="black",linewidth=.45),
                  axis.ticks.length=grid::unit(2.3,"pt"),
                  plot.tag=element_text(face="bold",size=12),
                  plot.tag.position=c(.015,.995),
                  plot.margin=margin(4,4,3,4),
                  legend.position="none")
    } else {
        # Match the original square supplementary figure style.
        p <- p + labs(title=title) +
            theme_bw(base_size=10,base_family=font_supp) +
            theme(plot.title=element_text(size=11,face="bold",hjust=.5),
                  plot.subtitle=element_text(size=8,hjust=.5),
                  axis.text=element_text(size=9,colour="black"),
                  axis.title=element_text(size=10),
                  panel.grid.major=element_line(colour="grey85",linewidth=.3),
                  panel.grid.minor=element_blank(),
                  panel.border=element_rect(colour="grey35",fill=NA,linewidth=.5),
                  legend.position="none",
                  plot.margin=margin(10,10,10,10))
    }
    p
}

# 24. Output vector PDF and 600 dpi LZW TIFF (and 300 dpi PNG preview) ------------
# No extra layout packages: grid arranges the three panels horizontally.
export_figure <- function(draw,stem,width,height,family) {
    grDevices::cairo_pdf(paste0(stem,".pdf"),width=width,height=height,
                         family=family,bg="white")
    tryCatch(draw(),finally=grDevices::dev.off())
    grDevices::tiff(paste0(stem,".tif"),width=width,height=height,units="in",
                     res=DPI,compression="lzw",type="cairo",family=family,bg="white")
    tryCatch(draw(),finally=grDevices::dev.off())
    grDevices::png(paste0(stem,"_preview.png"),width=width,height=height,units="in",
                    res=300,type="cairo",family=family,bg="white")
    tryCatch(draw(),finally=grDevices::dev.off())
}
fig9 <- lapply(seq_along(outcome),function(i)
    make_panel("Global",names(outcome)[i],global=TRUE,tag=LETTERS[i]))
draw9 <- function() {
    grid::grid.newpage()
    grid::pushViewport(grid::viewport(layout=grid::grid.layout(1,3)))
    for(i in seq_along(fig9))
        print(fig9[[i]],newpage=FALSE,
              vp=grid::viewport(layout.pos.row=1,layout.pos.col=i))
    grid::popViewport()
}
export_figure(draw9,file.path(FIGURE_DIR,"Figure 9"),170/25.4,50/25.4,font_main)

# 25. Exact S11-S25 numbering and full-horizon figures --------------------------
fig_map$Display_end <- 2045L
fig_map$NR_horizons <- ""
fig_map$Caption <- ""
common_note <- paste(
    "Black points connected by a light solid line represent historical GBD estimates (1990-2021);",
    "the dark-blue projection curve and projected black points represent posterior means.",
    "Nested shaded bands represent central posterior credible intervals",
    "of 10%, 20%, 30%, 40%, 50%, 60%, 70%, 80%, 90%, and 95%",
    "(outermost: 2.5th-97.5th posterior percentiles).",
    "The dashed vertical line marks 2021, the final historical year."
)
for(i in seq_len(nrow(fig_map))) {
    loc <- fig_map$location[i]
    meas <- fig_map$measure[i]
    fn <- paste0("Figure ",fig_map$Figure[i])
    s <- get_series(loc,meas)
    p <- make_panel(loc,meas)
    export_figure(function() print(p),file.path(FIGURE_DIR,fn),6,6,font_supp)
    nr <- s$a$Year[s$a$Is_NR]
    fig_map$NR_horizons[i] <- paste(nr,collapse=", ")
    note <- if(length(nr)) paste0(
        " Under the current provisional withholding rule, the ",
        paste(nr,collapse=" and ")," estimate(s) are not reported in the tables (NR)",
        " and are excluded from regional epidemiological interpretation.",
        " The full unmasked projection is displayed here for diagnostic transparency;",
        " withheld estimates should not be interpreted as reportable projections."
    ) else ""
    fig_map$Caption[i] <- paste0(fn,". ",loc," projected trends of ",
         outcome[meas]," of meningitis among children under 5 years of age, 2022-2045. ",
         common_note,note)
    message("Exported ",fn," | ",loc," | ",outcome[meas],
            " | full projection 2022-2045")
}
write.csv(fig_map,file.path(FIGURE_DIR,"Figure_S11_S25_manifest.csv"),
          row.names=FALSE,fileEncoding="UTF-8")
main_caption <- paste(
    "Figure 9. Projected trends in meningitis ASIR (A), ASMR (B), and ASYR (C)",
    "among children younger than 5 years, globally, 2022-2045.",
    "Black points connected by a light solid line represent historical GBD estimates for 1990-2021.",
    "Black points connected by a solid dark-blue line represent posterior mean projections for 2022-2045.",
    "Nested shaded bands represent central posterior credible intervals",
    "of 10%, 20%, 30%, 40%, 50%, 60%, 70%, 80%, 90%, and 95%",
    "(outermost: 2.5th-97.5th posterior percentiles).",
    "The dashed vertical line marks 2021, the final historical year.",
    "Rates are expressed per 100,000 population."
)
writeLines(c(main_caption,"",fig_map$Caption,
    "", "IMPORTANT: NR status remains provisional pending the harmonised temporal back-test.",
    if(RUN_MODE=="all") "Model fitting and figures were generated by the integrated workflow." else
    "Figures-only mode: no models were fitted or modified."),
    file.path(FIGURE_DIR,"Proposed_captions.txt"),useBytes=TRUE)
writeLines(capture.output(sessionInfo()),file.path(FIGURE_DIR,"Plotting_sessionInfo.txt"))
message("Completed Figure 9 + Figures S11-S25: ",FIGURE_DIR)
message("All figures display 2022-2045. Review NR caption disclosures and extreme model outputs before submission.")

# End of integrated reproduction script.
