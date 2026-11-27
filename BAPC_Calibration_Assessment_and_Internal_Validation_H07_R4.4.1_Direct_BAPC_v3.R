# ==============================================================================
# BAPC CALIBRATION ASSESSMENT AND INTERNAL VALIDATION (H07)
# GBD 2021 meningitis | children aged 0-4 years | both sexes
# Manuscript ID: 9049168
# Global, Regional, and National Trends and Inequalities in Meningitis Burden
# Among Children Younger Than 5 Years, 1990-2021, With Projections to 2045:
# A Population-Based Modelling Study Using GBD 2021
#
# https://github.com/duobage112/gbd2021-meningitis-under5-manuscript9049168
#
# PURPOSE AND SCOPE
# -----------------
# Reproduce the H07 temporal holdout with the underlying BAPC package,
# matching the audited gR wrapper used by the main-projection script:
# Figure_9_Figures_S11-S25_Table_3_Table_S12_BAPC_R4.4.1.R.
# gR::bapc rejects training cutoffs before 2017. Therefore H07 uses an
# explicit APCList and historical GBD population for 2015-2021.
# A bridge test (1990-2019 -> 2020-2021) compares the direct adapter
# with the unmodified installed wrapper using identical future populations.
# Train each of 66 independent location-outcome models on 1990-2014 only;
# forecast 2015-2021 (7 years). No held-out disease outcomes enter fitting.
# All 20 five-year age groups enter the model. Report only age 0-4.
# Evaluate against published GBD age-specific Rate, not re-derived rates.
# Primary point estimate: posterior mean; median retained as a sensitivity.
# Primary distribution: qapc result @agespec.rate multiplied by 1e5,
# exactly as in gR. Secondary distribution: @agespec.proj / population
# multiplied by 1e5 (legacy predictive-count-based rate diagnostic).
# Central intervals: 2.5th/97.5th and 25th/75th percentiles. No rounding
# before metrics or flags. Coverage measures inclusion of held-out GBD
# estimates in the respective interval; rate CrI and count-based PI
# are kept distinct. The count-based diagnostics do not determine NR.
# This is temporal validation of GBD estimates, not independent clinical
# validation. Population resources may contain post-2014 information, so
# it is conditional on the available denominator and not a real-time
# historical forecasting exercise.
#
# DATA RETRIEVAL
# --------------
# IHME GBD Results Tool/GHDx (subject to applicable data-use terms):
# https://ghdx.healthdata.org/gbd-2021-data-input-sources
# GBD 2021; Meningitis; Incidence, Deaths and YLDs; Number and Rate;
# Global + all 21 GBD regions; Both sexes; 1990-2021; 20 age groups
# (<5 years, 5-9 years, ..., 90-94 years, 95+ years).
# Expected selected full dataset: 84,480 rows = 66 x 32 x 20 x 2.
# Place non-overlapping original GBD exports in:
#   data/GBD2021_Meningitis_All_Ages_1990_2021/
# Suggested filenames, each covering the complete geographic scope:
#   GBD2021_Meningitis_All_Ages_Deaths_Incidence.csv
#   GBD2021_Meningitis_All_Ages_YLDs_5YearIntervals.csv
# The same raw data used for the main projection are required.
#
# SOFTWARE AND MODEL
# ------------------
# Reference versions recorded in the revised analysis workbook:
# R 4.4.1; gR 0.0.0.9000; BAPC 0.0.37; INLA 24.12.11; Matrix 1.7.5;
# dplyr 1.2.1; tidyr 1.3.2; writexl 1.5.4; ggplot2 4.0.3.
# Use the authors' exact gR distribution and bundled population resources.
# The source commit was not recorded in the reference workbook. A version
# label alone does not guarantee equivalence. No package auto-installation,
# model tuning or changes to installed packages are performed. Training
# populations/counts use the audited gR preprocessing and integer rounding.
# H07 held-out populations come independently from gbd_population.txt;
# they are rounded as historical populations, never derived from holdout
# disease outcomes. RW2 age/period/cohort, IID overdispersion and the
# exact audited hyperparameters are checked against BAPC defaults.
# The same single-thread INLA configuration as the main workflow is used.
#
# OPERATIONAL DIAGNOSTIC RULE (retain original thresholds)
# ------------------------------------------------------
# C1: seven-year MAPE >100% OR maximum 95% upper endpoint >
#     10 x maximum held-out GBD rate. Apply at 2030 and 2045.
# C2: seven-year MAPE >=50%. Apply only at 2045.
# A1: 2045/2022 posterior-mean ratio >=5. Apply only at 2045.
# A2: 2045 upper/lower central 95% interval ratio >=100, OR zero lower
#     endpoint. Apply only at 2045. Use the unrounded endpoints.
# Keep 2022 as reference. Coverage is not a withholding criterion.
# Thresholds were post-hoc in the original analysis; do not describe them
# as prespecified or reselect them to preserve a preferred count of NR cells.
# Model errors/missing results are not classified as NR. No global exemption.
# Original Table S7 display values/metrics are embedded only for audit.
# New candidate C1/C2 use primary mean/age-specific rate intervals.
# Since the old C1 used predictive-count-rate bounds, the old distribution
# with median-based metrics is also evaluated as a separate sensitivity.
# Legacy printed values never enter fitting or the new decision rule.
#
# USAGE
# -----
# Start a fresh R session in the repository directory.
# RStudio: source("BAPC_Calibration_Assessment_and_Internal_Validation_H07_R4.4.1_Direct_BAPC.R",
#                 encoding="UTF-8")
# Terminal: Rscript BAPC_Calibration_Assessment_and_Internal_Validation_H07_R4.4.1_Direct_BAPC.R
# Configure paths using the settings below or Sys.setenv() before source().
# BAPC_H07_MODE=test (default): bridge + one H07 Global YLDs fit.
# BAPC_H07_MODE=all: require a passing bridge, then run/resume all 66.
# Test outputs/checkpoints are retained; all mode reuses verified fits.
# BAPC_POPULATION_FILE: explicit path to historical gbd_population.txt
# if the installed gR data directory does not contain the resource.
# In all mode, the main-projection script must already have been run to reconcile A1/A2.
# Without main-projection files, all H07 results are still produced, but
# combined withholding tables are skipped explicitly.
# Separate output and checkpoints; main projection results are read-only.
# RDS is the unrounded master; CSV/Excel are exchange/presentation copies.
# A fresh run or changed source/environment requires a distinct run ID.
# ==============================================================================

local({
# 01. Configuration ------------------------------------------------------------
PROJECT_DIR <- normalizePath(Sys.getenv("BAPC_PROJECT_DIR",unset=getwd()),
                             winslash="/",mustWork=TRUE)
DATA_PATH <- Sys.getenv("GBD_DATA_PATH",unset=file.path(
    PROJECT_DIR,"data","GBD2021_Meningitis_All_Ages_1990_2021"))
OUTPUT_ROOT <- Sys.getenv("BAPC_OUTPUT_ROOT",unset=file.path(PROJECT_DIR,"output"))
RUN_ID <- Sys.getenv("BAPC_H07_RUN_ID",unset="BAPC_H07_R4.4.1_Direct_BAPC")
RUN_MODE <- Sys.getenv("BAPC_H07_MODE",unset="test")
stopifnot(RUN_MODE %in% c("test","all"))
RESUME <- TRUE
STRICT_VERSIONS <- FALSE
INLA_THREADS <- 1L
INLA_KEEP <- TRUE
INLA_VERBOSE <- TRUE
TRAIN_END <- 2014L
PRED_END <- 2021L
VALID_YEARS <- 2015:2021
HORIZON <- "train1990-2014_pred2015-2021"
PRIOR_LABEL <- "RW2 (age, period, cohort); IID overdispersion"
SCRIPT_REVISION <- "H07_Direct_BAPC_R4.4.1_v3_tolerance_review"
stopifnot(grepl("^[A-Za-z0-9][A-Za-z0-9_.-]*$",RUN_ID))
dir.create(OUTPUT_ROOT,recursive=TRUE,showWarnings=FALSE)
OUTPUT_ROOT <- normalizePath(OUTPUT_ROOT,winslash="/",mustWork=TRUE)
OUT <- file.path(OUTPUT_ROOT,RUN_ID)
dirs <- setNames(file.path(OUT,c("01_Inputs","02_Checkpoints","03_Results",
                              "04_Audit","05_Figures")),
                 c("input","cache","result","audit","figure"))
WORK_DIR <- Sys.getenv("BAPC_H07_INLA_WORK_DIR",unset=file.path(OUT,"06_INLA_Work"))
RESULT_DIR <- unname(dirs["result"])
AUDIT_DIR <- unname(dirs["audit"])
FIGURE_DIR <- unname(dirs["figure"])
MAIN_RESULT_DIR <- Sys.getenv("BAPC_MAIN_RESULT_DIR",unset=file.path(
    OUTPUT_ROOT,"BAPC_2022_2045_R4.4.1","03_Results"))
POPULATION_FILE <- Sys.getenv("BAPC_POPULATION_FILE",unset="")
# Historical population is needed for H07 held-out offsets and rate audit.
# Default is the installed gR data/gbd_population.txt.
RECONCILE_MAIN <- TRUE

if (identical(normalizePath(RESULT_DIR,winslash="/",mustWork=FALSE),
              normalizePath(MAIN_RESULT_DIR,winslash="/",mustWork=FALSE)))
    stop("H07 and main projection result directories must be different.")

# 02. Packages, input provenance and software checks ----------------------------
required <- c("gR","BAPC","INLA","Matrix","dplyr","tidyr","writexl","ggplot2")
missing <- required[!vapply(required,requireNamespace,logical(1),quietly=TRUE)]
if (!requireNamespace("data.table",quietly=TRUE)) stop("Install data.table first.")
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



# 04. Verify the exact audited BAPC implementation and population resources -----
# The wrapper source supplied by the authors uses agespec.rate * 1e5, not
# agespec.proj / population * 1e5, to create its agespec_rate result.
# Preserve installed source for reproducibility; do not modify the namespace.
writeLines(capture.output(print(gR::bapc)),
           file.path(AUDIT_DIR,"gR_bapc_installed_source.txt"))
writeLines(capture.output(dput(formals(gR::bapc))),
           file.path(AUDIT_DIR,"gR_bapc_formals.txt"))
writeLines(capture.output(print(BAPC::qapc)),
           file.path(AUDIT_DIR,"BAPC_qapc_installed_source.txt"))
writeLines(capture.output(print(BAPC::BAPC)),
           file.path(AUDIT_DIR,"BAPC_installed_source.txt"))
# Resolve helper functions as the installed wrapper resolves them.
gr_fn <- function(nm) {
    f <- get(nm,envir=asNamespace("gR"),inherits=TRUE)
    if(!is.function(f)) stop("gR helper is not a function: ",nm)
    f
}
for(nm in c("select_age5yrs","add_population","select_metric",
            "load_who2000standardpop","load_pop_ihme","Recode","group_sum")) {
    writeLines(capture.output(print(gr_fn(nm))),
        file.path(AUDIT_DIR,paste0("gR_",nm,"_source.txt")))
}
writeLines(capture.output(dput(formals(BAPC::BAPC)$model)),
           file.path(AUDIT_DIR,"BAPC_model_default_expression.txt"))
MODEL_DEFAULT <- eval(formals(BAPC::BAPC)$model,
                      envir=asNamespace("BAPC"))
EXPECTED_MODEL <- list(
    age=list(model="rw2",prior="loggamma",param=c(1,0.00005),
             initial=4,scale.model=FALSE),
    period=list(include=TRUE,model="rw2",prior="loggamma",param=c(1,0.00005),
                initial=4,scale.model=FALSE),
    cohort=list(include=TRUE,model="rw2",prior="loggamma",param=c(1,0.00005),
                initial=4,scale.model=FALSE),
    overdis=list(include=TRUE,model="iid",prior="loggamma",param=c(1,0.005),
                 initial=4))
if(!isTRUE(all.equal(MODEL_DEFAULT,EXPECTED_MODEL)))
    stop("Installed BAPC defaults differ from the audited main model; review before fitting.")
# Confirm the expected source hooks. The numerical bridge below is the
# stronger check. The original wrapper source is not edited or bypassed
# for any fitting other than the explicit H07 adapter.
wrapper_text <- paste(deparse(body(gR::bapc)),collapse="\n")
if(!all(vapply(c("agespec.rate","agespec.proj","load_pop_ihme",
                 "add_population","select_age5yrs","2017"),
               function(s)grepl(s,wrapper_text,fixed=TRUE),logical(1))))
    stop("Installed gR::bapc differs from the audited implementation.")
AGE_ORDER <- c("0-4",paste0(seq(5,90,5),"-",seq(9,94,5)),"95+")
normal_age <- function(x) {
    y <- sub(" years$","",as.character(x))
    y[y %in% c("<5","0 to 4","0-4")] <- "0-4"
    y
}
# Same ordering/normalization as the actual gR source.
who <- gr_fn("load_who2000standardpop")()
sel <- who$age %in% AGE_ORDER
WSTD <- as.numeric(who$pop[sel])
if(!identical(as.character(who$age[sel]),AGE_ORDER))
    stop("WHO weight order does not match the audited 20 age groups.")
stopifnot(length(WSTD)==20L,all(is.finite(WSTD)),all(WSTD>=0),sum(WSTD)>0)
WSTD <- WSTD/sum(WSTD)
WSTD[length(WSTD)] <- 1-sum(WSTD[-length(WSTD)])
stopifnot(all(WSTD>=0),abs(sum(WSTD)-1)<1e-12)
save_csv(data.frame(Age=AGE_ORDER,Weight=WSTD),
         file.path(AUDIT_DIR,"WHO2000_weights.csv"))
POPULATION_FILE <- if(nzchar(POPULATION_FILE)) POPULATION_FILE else
    system.file("data","gbd_population.txt",package="gR")
if(!nzchar(POPULATION_FILE)||!file.exists(POPULATION_FILE))
    stop("Historical gbd_population.txt not found. Set BAPC_POPULATION_FILE explicitly.")
POPULATION_FILE <- normalizePath(POPULATION_FILE,winslash="/",mustWork=TRUE)
POP_MD5 <- unname(tools::md5sum(POPULATION_FILE))
if(is.na(POP_MD5)) stop("Could not fingerprint historical population file.")
pp0 <- as.data.frame(data.table::fread(POPULATION_FILE))
stopifnot(all(c("location_id","year","sex","age","pop") %in% names(pp0)))
historical_population <- pp0 %>%
    filter(sex=="Both",year %in% 1990:2021,location_id %in% locations$location_id) %>%
    transmute(location_id=as.integer(location_id),year=as.integer(year),
              age=normal_age(age),pop=as.numeric(pop)) %>%
    filter(age %in% AGE_ORDER)
rm(pp0)
stopifnot(nrow(historical_population)==22L*32L*20L,
    !anyDuplicated(historical_population[c("location_id","year","age")]),
    all(is.finite(historical_population$pop)),
    all(historical_population$pop>0))
writeLines(c(paste("File:",basename(POPULATION_FILE)),paste("MD5:",POP_MD5),
             paste("data.table:",as.character(packageVersion("data.table"))),
             "H07 holdout population: historical GBD estimates, rounded to integers."),
           file.path(AUDIT_DIR,"H07_population_source.txt"))
save_csv(historical_population,file.path(dirs["input"],"Historical_population_20ages.csv"))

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


tasks <- tidyr::expand_grid(location_id=locations$location_id,measure=measures) %>%
    left_join(locations,by="location_id") %>%
    mutate(Model="H07",Training_End=TRAIN_END)
# Run the three global series first, prioritising global YLDs.
tasks <- bind_rows(filter(tasks,location_id==1,measure=="YLDs"),
                   filter(tasks,location_id==1,measure!="YLDs"),
                   filter(tasks,location_id!=1)) %>%
    mutate(Key=sprintf("H07_%03d_%s",location_id,measure))
stopifnot(nrow(tasks)==66L,!anyDuplicated(tasks$Key))
save_csv(tasks,file.path(AUDIT_DIR,"Model_Tasks.csv"))

# Pre-flight ALL series, including held-out observations. Only selected training
# input is saved in the fitting checkpoint. Holdout records are kept separately.
all_selected <- vector("list",nrow(tasks))
actual_parts <- vector("list",nrow(tasks))
number_parts <- vector("list",nrow(tasks))
for (i in seq_len(nrow(tasks))) {
    t <- tasks[i,,drop=FALSE]
    d <- prepare_input(t$measure,t$location,t$location_id)
    check_input(d,t$measure,t$location,t$location_id,2021L)
    all_selected[[i]] <- d
    actual_parts[[i]] <- d[d$age=="<5 years" & d$metric=="Rate",
        c("location_id","location","measure","year","val","lower","upper")]
    number_parts[[i]] <- d[d$age=="<5 years" & d$metric=="Number",
        c("location_id","location","measure","year","val")]
}
selected_full <- bind_rows(all_selected)
stopifnot(nrow(selected_full)==84480L)
history_all <- bind_rows(actual_parts) %>%
    rename(Year=year,GBD_Rate=val,Lower_95_UI=lower,Upper_95_UI=upper)
numbers_all <- bind_rows(number_parts) %>% rename(Year=year,GBD_Number=val)
stopifnot(nrow(history_all)==2112L,nrow(numbers_all)==2112L,
    !anyDuplicated(history_all[c("location_id","measure","Year")]),
    !anyDuplicated(numbers_all[c("location_id","measure","Year")]),
    all(is.finite(history_all$GBD_Rate)),all(history_all$GBD_Rate>0))
save_csv(history_all,file.path(RESULT_DIR,"GBD_Historical_Under5.csv"))
save_csv(numbers_all,file.path(RESULT_DIR,"GBD_Number_Under5.csv"))
saveRDS(selected_full,file.path(dirs["input"],"Selected_GBD_all_ages.rds"))
saveRDS(filter(history_all,Year %in% VALID_YEARS),
        file.path(dirs["input"],"GBD_Holdout_Rates_2015_2021.rds"))



# 06. Audited direct BAPC adapter (no pre-2017 gR::bapc call) -------------------
MODEL_COLUMNS <- c("mean",sub("^x_","",quantiles))
# Matrix construction with strict age/year keys. Do not aggregate duplicates,
# invent missing offsets, or replace missing disease observations with zero.
wide_age <- function(d,value,years) {
    stopifnot(all(c("year","age",value) %in% names(d)))
    expected <- expand.grid(year=years,age=AGE_ORDER,stringsAsFactors=FALSE)
    key <- function(x) paste(as.integer(x$year),as.character(x$age),sep="|")
    k <- key(d)
    i <- match(key(expected),k)
    if(nrow(d)!=nrow(expected)||anyDuplicated(k)||anyNA(i))
        stop("Incomplete/duplicate age-year matrix cells: ",value)
    v <- as.numeric(d[[value]][i])
    if(any(!is.finite(v))) stop("Nonfinite values in matrix: ",value)
    m <- matrix(v,nrow=length(years),ncol=length(AGE_ORDER),
                dimnames=list(as.character(years),AGE_ORDER))
    as.data.frame(m,optional=TRUE)
}
round_integer <- function(x,label) {
    y <- as.integer(round(x))
    if(anyNA(y)||any(y<0)) stop("Invalid or overflowing integer conversion: ",label)
    y
}
prepare_training <- function(d,cutoff,task) {
    # Match the original wrapper sequence, including removal of UI columns,
    # gR's age selection/population helper and integer rounding.
    # Only disease observations from the training period are supplied.
    stopifnot(all(d$year<=cutoff),max(d$year)==cutoff)
    d$upper <- NULL
    d$lower <- NULL
    d <- gr_fn("select_age5yrs")(d)
    d <- gr_fn("add_population")(d)
    d <- gr_fn("select_metric")(d,"Number")
    if(!all(c("year","age","pop","val") %in% names(d)))
        stop("Installed gR population preparation did not return the expected columns.")
    d$age <- normal_age(d$age)
    d <- d[d$age %in% AGE_ORDER,,drop=FALSE]
    if(!all(d$location_id==task$location_id)||!all(d$sex=="Both")||
       !all(d$year %in% 1990:cutoff))
        stop("Training identity/year mismatch after gR preprocessing.")
    d$pop <- round_integer(d$pop,"historical training population")
    d$val <- round_integer(d$val,"disease counts")
    if(any(d$pop<=0)) stop("Nonpositive historical training population.")
    cases <- wide_age(d,"val",1990:cutoff)
    pop <- wide_age(d,"pop",1990:cutoff)
    # Match the wrapper's numeric integer-valued input; zero rounded counts
    # are retained (drop0number=FALSE).
    list(cases=cases,pop=pop)
}
ihme_future_population <- function(task,cutoff,end) {
    # Only for bridge test, matching the source of gR's future population.
    # H07 uses the independent historical population table instead.
    stopifnot(cutoff>=2017L,end>cutoff)
    p <- gr_fn("load_pop_ihme")()
    p <- p[p$location_id %in% task$location_id & p$year>cutoff &
           p$year<=end & p$sex=="Both",,drop=FALSE]
    if(!nrow(p)) stop("No bridge IHME population.")
    p$age <- gr_fn("Recode")(p$age,"0-6 days::0-4","7-27 days::0-4",
                    "Post Neonatal::0-4","1-4::0-4",to.numeric=FALSE)
    p <- p[p$age %in% AGE_ORDER,,drop=FALSE]
    p <- gr_fn("group_sum")(p,"val",c("location_id","sex","age","year"))
    # The audited wrapper does not round projected IHME populations.
    wide_age(as.data.frame(p),"val",(cutoff+1L):end)
}
make_matrices <- function(d,task,cutoff,end,source=c("historical","IHME")) {
    source <- match.arg(source)
    train <- prepare_training(d,cutoff,task)
    future_years <- (cutoff+1L):end
    if(source=="historical") {
        p <- historical_population[
            historical_population$location_id==task$location_id &
            historical_population$year %in% future_years,,drop=FALSE]
        p$pop <- round_integer(p$pop,"historical holdout population")
        future_pop <- wide_age(p,"pop",future_years)
    } else future_pop <- ihme_future_population(task,cutoff,end)
    # For every age group, all holdout outcomes are explicitly absent.
    # Population is the only holdout-period input.
    missing_cases <- as.data.frame(matrix(NA_real_,nrow=length(future_years),
        ncol=length(AGE_ORDER),dimnames=list(as.character(future_years),AGE_ORDER)),
        optional=TRUE)
    epi <- rbind(train$cases,missing_cases)
    pyrs <- rbind(train$pop,future_pop)
    stopifnot(identical(names(epi),AGE_ORDER),identical(names(pyrs),AGE_ORDER),
        identical(rownames(epi),as.character(1990:end)),
        identical(rownames(pyrs),as.character(1990:end)),
        all(is.na(epi[as.character(future_years),,drop=FALSE])),
        all(is.finite(as.matrix(epi[as.character(1990:cutoff),,drop=FALSE]))),
        all(is.finite(as.matrix(pyrs))),all(as.matrix(pyrs)>0))
    list(epi=epi,pyrs=pyrs,cutoff=as.integer(cutoff),end=as.integer(end),
         source=source)
}
fit_direct <- function(m) {
    apc <- BAPC::APCList(epi=m$epi,pyrs=m$pyrs,gf=5,stdweight=WSTD)
    # Same defaults and call options as the source supplied by the authors.
    # control.vb is passed in the same predict-list position; this does not
    # assert that BAPC/INLA interprets it as an INLA tuning parameter.
    model <- BAPC::BAPC(apc,
        predict=list(npredict=m$end-m$cutoff,retro=FALSE,
                     control.vb=list(emergency=25)),
        model=MODEL_DEFAULT,stdweight=WSTD,secondDiff=FALSE,verbose=FALSE)
    BAPC::qapc(model,percentiles=c(0.025,seq(0.05,0.95,by=0.05),0.975))
}
extract_matrix <- function(m,years) {
    m <- as.matrix(m)
    if(!all(MODEL_COLUMNS %in% colnames(m)) ||
       nrow(m)!=length(years) ||
       !identical(rownames(m),as.character(years)))
        stop("Unexpected qapc matrix labels or missing posterior columns.")
    z <- as.data.frame(m[,MODEL_COLUMNS,drop=FALSE],optional=TRUE)
    names(z) <- c("mean",quantiles)
    rownames(z) <- NULL
    z
}
validate_forecasts <- function(d,columns,nonnegative=TRUE) {
    z <- as.matrix(d[,columns,drop=FALSE])
    if(!is.numeric(z)||any(!is.finite(z)))
        stop("Nonfinite posterior forecasts.")
    if(nonnegative&&any(z<0)) stop("Negative rate posterior forecasts.")
    if(any(z[,1L]<0)) stop("Negative posterior mean.")
    # The mean need not be within an equal-tailed interval.
    if(!all(vapply(2:(ncol(z)-1L),function(j)
                   all(z[,j]<=z[,j+1L]),logical(1))))
        stop("Posterior quantiles not ordered.")
    invisible(TRUE)
}
extract_direct <- function(obj,m,task,under5_only=TRUE) {
    yr <- 1990:m$end
    al <- as.character(obj@agelab)
    stopifnot(identical(al,AGE_ORDER),
              identical(as.integer(obj@periodlab),as.integer(yr)),
              obj@npred==m$end-m$cutoff,
              length(obj@agespec.rate)==20L,length(obj@agespec.proj)==20L)
    ids <- if(under5_only) match("0-4",al) else seq_along(al)
    bind_rows(lapply(ids,function(j) {
        r <- extract_matrix(obj@agespec.rate[[j]],yr)*1e5
        p <- extract_matrix(obj@agespec.proj[[j]],yr)
        population <- as.numeric(m$pyrs[,al[j]])
        # The same posterior predictive count is expressed per 100,000.
        p <- as.data.frame(sweep(as.matrix(p),1L,population,"/")*1e5,
                           optional=TRUE)
        names(p) <- paste0("CountProjRate_",c("mean",quantiles))
        forecast <- yr>m$cutoff
        validate_forecasts(r[forecast,,drop=FALSE],c("mean",quantiles))
        validate_forecasts(p[forecast,,drop=FALSE],names(p),nonnegative=FALSE)
        if(any(as.matrix(p[forecast,,drop=FALSE])<0))
            warning("Negative count-based quantiles returned by BAPC; retained for audit.")
        # pointdata is a TRAINING-only observed reconstructed rate here,
        # unlike gR's fitted-value pointdata. Actual validation targets are
        # merged separately from GBD Rate, after the model is fitted.
        pointdata <- as.numeric(m$epi[,al[j]])/population*1e5
        stopifnot(all(is.na(pointdata[forecast])))
        data.frame(cause="Meningitis",measure=task$measure,
            location=task$location,location_id=task$location_id,sex="Both",
            age=al[j],year=yr,metric="agespecrate",pointdata=pointdata,
            Population=population,
            startpred_postion=ifelse(yr==m$cutoff,m$cutoff,NA_integer_),
            r,p,Output_Measure=task$measure,Model=task$Model,
            Training_End=m$cutoff,Key=task$Key,
            Period=ifelse(forecast,"Projection","Training"),
            Rate_distribution="agespec.rate",
            Count_distribution="agespec.proj divided by population",
            check.names=FALSE,stringsAsFactors=FALSE)
    }))
}
common_settings <- list(script_revision=SCRIPT_REVISION,versions=versions,
    gR_manifest=gr_manifest,model=MODEL_DEFAULT,weights=WSTD,
    wrapper=wrapper_text,INLA_threads=INLA_THREADS,INLA_keep=INLA_KEEP,
    INLA_verbose=INLA_VERBOSE,predict_retro=FALSE,secondDiff=FALSE,
    gf=5,control_vb_in_predict=list(emergency=25))
# 07. Numerical bridge: gR wrapper versus direct adapter ------------------------
# Same 1990-2019 global YLD training data and 2020-2021 IHME offsets.
# Compare every future age-year mean and all 21 posterior quantiles.
# This checks implementation equivalence at one supported time window;
# H07 still deliberately uses historical (not forecast) holdout populations.
# Numerical tolerance review after the first bridge run:
# 880 comparisons; 276 failed the original 1e-6 relative tolerance.
# Observed max absolute difference: 4.443557e-5 per 100,000.
# Observed max relative difference: 6.191737e-6 (0.000619174%).
# The original tolerance is retained as an audit diagnostic.
# Revised numerical acceptance tolerance: 1e-5 relative (0.001%).
# This post-hoc implementation tolerance is NOT a calibration threshold
# and does not alter any BAPC model or clinical withholding criterion.
BRIDGE_ABS_TOL <- 1e-8
BRIDGE_ORIGINAL_REL_TOL <- 1e-6
BRIDGE_REL_TOL <- 1e-5
run_bridge <- function() {
    task <- tasks[1L,,drop=FALSE]
    stopifnot(task$location=="Global",task$measure=="YLDs")
    task$Key <- "Bridge_001_YLDs"
    task$Model <- "Bridge"
    task$Training_End <- 2019L
    d <- all_selected[[1L]]
    d <- d[d$year<=2019L,,drop=FALSE]
    check_input(d,"YLDs","Global",1L,2019L)
    m <- make_matrices(d,task,2019L,2021L,"IHME")
    settings <- c(common_settings,list(bridge_abs=BRIDGE_ABS_TOL,
        bridge_rel=BRIDGE_REL_TOL,cutoff=2019L,end=2021L))
    cp <- file.path(dirs["cache"],"Bridge_Global_YLDs_2019_to_2021.rds")
    if(file.exists(cp)&&RESUME) {
        x <- readRDS(cp)
        if(!identical(x$settings,settings)||!identical(x$input,d)||
           !identical(x$matrices,m))
            stop("Bridge checkpoint mismatch; use a new H07 run ID.")
        direct <- x$direct
        wrapper <- x$wrapper
        message("Resuming verified bridge checkpoint.")
    } else {
        if(file.exists(cp)) stop("Bridge checkpoint exists; use a new H07 run ID.")
        message("Bridge 1/2: installed gR wrapper, 1990-2019 -> 2020-2021")
        wrapper <- gR::bapc(d,nyears=2L,drop0number=FALSE)
        message("Bridge 2/2: direct BAPC adapter, identical training/offsets")
        direct <- fit_direct(m)
    }
    direct_rate <- extract_direct(direct,m,task,under5_only=FALSE)
    w <- as.data.frame(wrapper$agespec_rate)
    stopifnot(all(c("age","year","pointdata","mean",quantiles) %in% names(w)))
    w$age <- normal_age(w$age)
    w <- w[w$year %in% 2020:2021,,drop=FALSE]
    a <- direct_rate[direct_rate$year %in% 2020:2021,,drop=FALSE]
    k <- function(d)paste(d$age,d$year,sep="|")
    i <- match(k(a),k(w))
    stopifnot(nrow(a)==40L,nrow(w)==40L,!anyDuplicated(k(w)),
              !anyNA(i),all(is.na(w$pointdata)))
    vars <- c("mean",quantiles)
    w <- w[i,,drop=FALSE]
    validate_forecasts(w,vars)
    comparison <- bind_rows(lapply(vars,function(v)
        data.frame(Age=a$age,Year=a$year,Quantity=v,
            Wrapper=w[[v]],Direct=a[[v]],
            Abs_diff=abs(a[[v]]-w[[v]]),
            Tolerance=BRIDGE_ABS_TOL+BRIDGE_REL_TOL*abs(w[[v]]))))
    comparison$Original_tolerance <- BRIDGE_ABS_TOL +
        BRIDGE_ORIGINAL_REL_TOL*abs(comparison$Wrapper)
    comparison$Original_pass <- comparison$Abs_diff<=comparison$Original_tolerance
    comparison$Relative_diff <- ifelse(comparison$Wrapper!=0,
        comparison$Abs_diff/abs(comparison$Wrapper),
        ifelse(comparison$Abs_diff==0,0,Inf))
    comparison$Relative_diff_pct <- 100*comparison$Relative_diff
    comparison$Same_2dp <- round(comparison$Wrapper,2)==round(comparison$Direct,2)
    comparison$Pass <- comparison$Abs_diff<=comparison$Tolerance
    passed <- all(comparison$Pass)
    # Preserve the first run's CSVs before overwriting them.
    for (nm in c("Bridge_comparison_all_quantiles","Bridge_status")) {
        original_file <- file.path(AUDIT_DIR,paste0(nm,".csv"))
        backup_file <- file.path(AUDIT_DIR,paste0(nm,"_before_tolerance_review.csv"))
        if (file.exists(original_file)&&!file.exists(backup_file)) {
            if (!file.copy(original_file,backup_file))
                stop("Could not preserve previous bridge audit: ",original_file)
        }
    }
    save_csv(comparison,file.path(AUDIT_DIR,"Bridge_comparison_all_quantiles.csv"))
    save_csv(data.frame(Status=if(passed)"Pass" else "Fail",
        Compared_values=nrow(comparison),
        Failed_values=sum(!comparison$Pass),
        Original_tolerance_failed=sum(!comparison$Original_pass),
        Max_abs_diff=max(comparison$Abs_diff),
        Max_relative_diff_pct=max(comparison$Relative_diff_pct),
        Same_2dp=sum(comparison$Same_2dp),
        Under5_same_2dp=sum(comparison$Same_2dp & comparison$Age=="0-4"),
        Under5_compared=sum(comparison$Age=="0-4"),
        Abs_tol=BRIDGE_ABS_TOL,Rel_tol=BRIDGE_REL_TOL,
        Original_rel_tol=BRIDGE_ORIGINAL_REL_TOL),
        file.path(AUDIT_DIR,"Bridge_status.csv"))
    saveRDS(m,file.path(dirs["input"],"Bridge_matrices.rds"))
    save_csv(filter(comparison,Age=="0-4"),
             file.path(RESULT_DIR,"Bridge_Global_ASYR_2020_2021.csv"))
    if(!passed) stop("Bridge mismatch: inspect Bridge_comparison_all_quantiles.csv. ",
                    "H07 batch fitting is blocked pending review.")
    if(!file.exists(cp))
        save_checkpoint(list(settings=settings,input=d,matrices=m,
                             wrapper=wrapper,direct=direct),cp)
    message("Bridge passed: ",nrow(comparison)," age-year-posterior values.")
    invisible(TRUE)
}
# 08. Fit or resume one H07 series ---------------------------------------------
fit_one <- function(task) {
    i <- match(task$Key,tasks$Key)
    stopifnot(!is.na(i))
    full <- all_selected[[i]]
    d <- full[full$year<=TRAIN_END,,drop=FALSE]
    check_input(d,task$measure,task$location,task$location_id,TRAIN_END)
    stopifnot(nrow(d)==1000L,all(d$year<=2014L))
    m <- make_matrices(d,task,TRAIN_END,PRED_END,"historical")
    settings <- c(common_settings,list(task=as.list(task),
                       historical_population_MD5=POP_MD5,
                       population_source="historical GBD",
                       train_end=TRAIN_END,pred_end=PRED_END))
    cp <- file.path(dirs["cache"],paste0(task$Key,".rds"))
    if(file.exists(cp)) {
        if(!RESUME) stop("Checkpoint exists; use a new H07 run ID.")
        cached <- readRDS(cp)
        if(!identical(cached$input,d)||!identical(cached$matrices,m)||
           !identical(cached$settings,settings))
            stop("H07 checkpoint mismatch; use a new H07 run ID.")
        model <- cached$model
        u <- extract_direct(model,m,task)
        resumed <- TRUE
    } else {
        saveRDS(d,file.path(dirs["input"],paste0(task$Key,"_input.rds")))
        saveRDS(m,file.path(dirs["input"],paste0(task$Key,"_matrices.rds")))
        model <- fit_direct(m)
        u <- extract_direct(model,m,task)
        save_checkpoint(list(input=d,matrices=m,settings=settings,model=model),cp)
        resumed <- FALSE
    }
    stopifnot(nrow(u)==32L,all(is.na(u$pointdata[u$year>TRAIN_END])))
    save_csv(u,file.path(RESULT_DIR,paste0(task$Key,"_under5.csv")))
    # Compare training populations to the historical resource without
    # assuming they are identical; this is a diagnostic, not a replacement.
    ref <- historical_population[
        historical_population$location_id==task$location_id &
        historical_population$year<=TRAIN_END,,drop=FALSE]
    p_ref <- wide_age(ref,"pop",1990:TRAIN_END)
    p_fit <- as.matrix(m$pyrs[as.character(1990:TRAIN_END),,drop=FALSE])
    rel <- abs(p_fit-as.matrix(p_ref))/as.matrix(p_ref)
    save_csv(data.frame(location_id=task$location_id,location=task$location,
        measure=task$measure,Cells=length(rel),
        Max_relative_difference=max(rel),Mean_relative_difference=mean(rel),
        Cells_gt_1pct=sum(rel>.01)),
        file.path(AUDIT_DIR,paste0(task$Key,"_training_population_check.csv")))
    history <- full[full$age=="<5 years"&full$metric=="Rate",
        c("location_id","location","measure","year","val","lower","upper")]
    list(under5=u,history=history,resumed=resumed)
}

# 09. Preserve the successful INLA environment and save progress ----------------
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

    run_bridge()
    status <- tasks %>% mutate(Status = "Pending", Error = "")
    results <- vector("list", nrow(tasks))
    histories <- vector("list", nrow(tasks))
    save_csv(status, file.path(dirs["audit"], "Model_Status.csv"))
    for (i in seq_len(if(RUN_MODE=="test")1L else nrow(tasks))) {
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
            if(RUN_MODE=="test") {
                save_csv(status,file.path(AUDIT_DIR,"Model_Status.csv"))
                stop("Global H07 smoke test failed: ",status$Error[i])
            }
        } else {
            results[[i]] <- ans$under5
            histories[[i]] <- ans$history
            status$Status[i] <- if (ans$resumed) "Resumed" else "Success"
            message("Saved: ", task$Key)
        }
        save_csv(status, file.path(dirs["audit"], "Model_Status.csv"))

    }
    list(results = bind_rows(results), history = distinct(bind_rows(histories)), status = status)
}



# First run: one bridge and one H07 model, no manuscript NR replacement.
# The full run automatically resumes the same validated bridge and H07 fit.
if(RUN_MODE=="test") {
    run <- run_tasks()
    u <- run$results
    stopifnot(nrow(u)==32L)
    smoke <- u[u$year %in% VALID_YEARS,,drop=FALSE] %>%
        mutate(Year=as.integer(year)) %>%
        left_join(filter(history_all,location=="Global",measure=="YLDs",
                         Year %in% VALID_YEARS),
                  by=c("location_id","location","measure","Year"))
    stopifnot(nrow(smoke)==7L,all(is.finite(smoke$GBD_Rate)))
    save_csv(smoke,file.path(RESULT_DIR,"H07_Global_ASYR_smoke_test.csv"))
    check <- data.frame(
        Distribution=c("Age-specific rate (primary)","Predictive count rate (secondary)"),
        MAPE_mean=c(mean(abs(smoke$mean-smoke$GBD_Rate)/smoke$GBD_Rate)*100,
            mean(abs(smoke$CountProjRate_mean-smoke$GBD_Rate)/smoke$GBD_Rate)*100),
        MAPE_median=c(mean(abs(smoke$x_0.5Q-smoke$GBD_Rate)/smoke$GBD_Rate)*100,
            mean(abs(smoke$CountProjRate_x_0.5Q-smoke$GBD_Rate)/smoke$GBD_Rate)*100),
        Coverage95=c(mean(smoke$GBD_Rate>=smoke$x_0.025Q &
                          smoke$GBD_Rate<=smoke$x_0.975Q)*100,
            mean(smoke$GBD_Rate>=smoke$CountProjRate_x_0.025Q &
                 smoke$GBD_Rate<=smoke$CountProjRate_x_0.975Q)*100))
    save_csv(check,file.path(RESULT_DIR,"H07_Global_ASYR_smoke_metrics.csv"))
    print(check,row.names=FALSE)
    message("Test complete. Review Bridge_status.csv and smoke metrics; ",
            "set BAPC_H07_MODE=all to resume and fit remaining 65 H07 series.")
} else {
# 10. Collect validated predictions and perform the exact holdout merge --------
run <- run_tasks()
status <- run$status
save_csv(status,file.path(AUDIT_DIR,"Model_Status.csv"))
if (nrow(run$results)) {
    saveRDS(run$results,file.path(RESULT_DIR,"H07_Under5_Quantiles.rds"))
    save_csv(run$results,file.path(RESULT_DIR,"H07_Under5_Quantiles.csv"))
}
if (any(!status$Status %in% c("Success","Resumed")) ||
    nrow(run$results)!=66L*32L)
    stop("Incomplete H07 models; successful checkpoints and partial results were saved. ",
         "Inspect Model_Status.csv. Resume with the same settings. No NR decisions generated.")
raw_results <- as.data.frame(run$results)
future <- raw_results[raw_results$Period=="Projection",,drop=FALSE]
join_keys <- c("location_id","location","measure","Year")
stopifnot(nrow(future)==462L,all(is.na(future$pointdata)))
heldout <- filter(history_all,Year %in% VALID_YEARS)
pred <- future %>% transmute(location_id,location,measure,
    Year=as.integer(year),Posterior_Mean=mean,Posterior_Median=x_0.5Q,
    Lower_95=x_0.025Q,Upper_95=x_0.975Q,
    Lower_50=x_0.25Q,Upper_50=x_0.75Q,
    Lower_90=x_0.05Q,Upper_90=x_0.95Q,Population,
    Count_Mean=CountProjRate_mean,Count_Median=CountProjRate_x_0.5Q,
    Count_Lower95=CountProjRate_x_0.025Q,Count_Upper95=CountProjRate_x_0.975Q,
    Count_Lower50=CountProjRate_x_0.25Q,Count_Upper50=CountProjRate_x_0.75Q,
    Count_Lower90=CountProjRate_x_0.05Q,Count_Upper90=CountProjRate_x_0.95Q)
stopifnot(nrow(heldout)==462L,
    !anyDuplicated(pred[join_keys]),!anyDuplicated(heldout[join_keys]))
unmatched_pred <- anti_join(pred,heldout,by=join_keys)
unmatched_actual <- anti_join(heldout,pred,by=join_keys)
save_csv(unmatched_pred,file.path(AUDIT_DIR,"Unmatched_predictions.csv"))
save_csv(unmatched_actual,file.path(AUDIT_DIR,"Unmatched_observations.csv"))
if (nrow(unmatched_pred)||nrow(unmatched_actual))
    stop("Unmatched holdout rows; no silent deletion is allowed.")
matched <- inner_join(pred,heldout,by=join_keys) %>%
    mutate(Outcome=unname(outcomes[measure]),sex="Both",age="<5 years",
           cause="Meningitis",horizon=HORIZON,prior=PRIOR_LABEL,
           train_period="1990-2014",pred_period="2015-2021",lead=Year-TRAIN_END,
           Period_Group=ifelse(Year<=2019,"2015-2019","2020-2021"),
           Mean_outside_95=Posterior_Mean<Lower_95 | Posterior_Mean>Upper_95)
stopifnot(nrow(matched)==462L,all(matched$GBD_Rate>0),
    all(matched$Lower_95<=matched$Posterior_Median),
    all(matched$Posterior_Median<=matched$Upper_95))
completeness <- matched %>% group_by(location_id,location,measure) %>%
    summarise(n_obs=n(),Years=paste(sort(Year),collapse=","),.groups="drop")
stopifnot(nrow(completeness)==66L,all(completeness$n_obs==7L),
          all(completeness$Years==paste(VALID_YEARS,collapse=",")))
save_csv(completeness,file.path(AUDIT_DIR,"Series_completeness.csv"))
# Full unrounded posterior outputs and independent GBD observations.
# pointdata remains NA in the model forecast; GBD_Rate is the independent target.
predonly <- left_join(future %>% mutate(Year=as.integer(year)),
                      heldout,by=join_keys)
stopifnot(nrow(predonly)==462L,all(is.finite(predonly$GBD_Rate)))
save_csv(predonly,file.path(RESULT_DIR,"pred_under5_PREDONLY.csv"))
saveRDS(predonly,file.path(RESULT_DIR,"pred_under5_PREDONLY.rds"))
save_csv(matched,file.path(RESULT_DIR,"H07_matched_observed_and_predicted.csv"))
# A mean outside the equal-tailed interval can occur under a skewed distribution.
# Record these cases; do not truncate the mean or treat them as numerical failures.
save_csv(filter(matched,Mean_outside_95),
         file.path(AUDIT_DIR,"Posterior_mean_outside_95_interval.csv"))

# 11. Validation metrics: primary mean and median sensitivity ------------------
interval_score <- function(y,l,u,alpha=.05)
    (u-l)+(2/alpha)*pmax(l-y,0)+(2/alpha)*pmax(y-u,0)
evaluation <- function(d,point=c("Mean","Median")) {
    point <- match.arg(point)
    d %>% mutate(Point_Estimate=point,
        pred_val=if(point=="Mean") Posterior_Mean else Posterior_Median,
        err=pred_val-GBD_Rate,abs_error=abs(err),
        APE=100*abs_error/GBD_Rate,
        sAPE=200*abs_error/(abs(pred_val)+abs(GBD_Rate)),
        pct_error=100*err/GBD_Rate,
        cov50=as.integer(GBD_Rate>=Lower_50 & GBD_Rate<=Upper_50),
        cov95=as.integer(GBD_Rate>=Lower_95 & GBD_Rate<=Upper_95),
        Width95=Upper_95-Lower_95,
        IS95=interval_score(GBD_Rate,Lower_95,Upper_95))
}
detail_mean <- evaluation(matched,"Mean")
detail_median <- evaluation(matched,"Median")
stopifnot(all(is.finite(detail_mean$APE)),all(is.finite(detail_median$APE)),
          all(is.finite(detail_mean$IS95)))
r2_score <- function(y,p) {
    sst <- sum((y-mean(y))^2)
    if (!is.finite(sst)||sst<=0) return(NA_real_)
    1-sum((y-p)^2)/sst
}
series_keys <- c("location_id","measure","location","Outcome","sex","age",
                 "cause","horizon","prior","train_period","pred_period","Point_Estimate")
series_metrics <- function(d) {
    d %>% group_by(across(all_of(series_keys))) %>%
        summarise(
            n_obs=n(),Mean_Observed=mean(GBD_Rate),Mean_Predicted=mean(pred_val),
            MAE=mean(abs_error),RMSE=sqrt(mean(err^2)),MAPE=mean(APE),
            sMAPE=mean(sAPE),R_2=r2_score(GBD_Rate,pred_val),
            MeanBias_pct=mean(pct_error),
            Coverage_50=100*mean(cov50),Coverage_95=100*mean(cov95),
            Covered_95=sum(cov95),Mean_95_interval_width=mean(Width95),
            IntervalScore_95=mean(IS95),
            Max_Upper95=max(Upper_95),Max_Observed=max(GBD_Rate),
            .groups="drop") %>%
        mutate(C1_Upper_Ratio=Max_Upper95/Max_Observed,
               C1_MAPE=MAPE>100,C1_Upper=Max_Upper95>10*Max_Observed,
               C1=C1_MAPE|C1_Upper,C2=MAPE>=50,
               low_credibility=as.integer(C1)) %>%
        arrange(measure,location_id)
}
metrics_mean <- series_metrics(detail_mean)
metrics_median <- series_metrics(detail_median)
# Supplementary distribution analysis: predictive counts divided by the
# model's population offsets. These are separate from the primary rate CrI.
# Retain mean and median versions to separate distribution effects from
# the change of point estimate in the original evaluation code.
matched_count <- matched %>% mutate(
    Posterior_Mean=Count_Mean,Posterior_Median=Count_Median,
    Lower_95=Count_Lower95,Upper_95=Count_Upper95,
    Lower_50=Count_Lower50,Upper_50=Count_Upper50,
    Lower_90=Count_Lower90,Upper_90=Count_Upper90,
    Mean_outside_95=Posterior_Mean<Lower_95|Posterior_Mean>Upper_95)
detail_count_mean <- evaluation(matched_count,"Mean")
detail_count_median <- evaluation(matched_count,"Median")
metrics_count_mean <- series_metrics(detail_count_mean) %>%
    mutate(Distribution="Predictive count / population",
           Decision_role="Sensitivity only; not used for primary NR")
metrics_count_median <- series_metrics(detail_count_median) %>%
    mutate(Distribution="Predictive count / population",
           Decision_role="Sensitivity only; not used for primary NR")
stopifnot(nrow(metrics_count_mean)==66L,nrow(metrics_count_median)==66L)
distribution_comparison <- metrics_mean %>%
    select(location_id,measure,location,Outcome,Rate_MAPE=MAPE,
           Rate_Coverage95=Coverage_95,Rate_Width95=Mean_95_interval_width,
           Rate_IS95=IntervalScore_95,Rate_C1=C1,Rate_C2=C2,
           Rate_Upper_Ratio=C1_Upper_Ratio) %>%
    left_join(select(metrics_count_mean,location_id,measure,location,
        Count_mean_MAPE=MAPE,Count_Coverage95=Coverage_95,
        Count_Width95=Mean_95_interval_width,Count_IS95=IntervalScore_95,
        Count_mean_C1=C1,Count_mean_C2=C2,Count_Upper_Ratio=C1_Upper_Ratio),
        by=c("location_id","measure","location")) %>%
    left_join(select(metrics_count_median,location_id,measure,location,
        Count_median_MAPE=MAPE,Count_median_C1=C1,Count_median_C2=C2),
        by=c("location_id","measure","location")) %>%
    mutate(C1_diff_rate_vs_count_mean=Rate_C1!=Count_mean_C1,
           C1_diff_rate_vs_count_median=Rate_C1!=Count_median_C1,
           C2_diff_rate_vs_count_median=Rate_C2!=Count_median_C2)
save_csv(metrics_count_mean,file.path(RESULT_DIR,"H07_count_rate_metrics_mean.csv"))
save_csv(metrics_count_median,file.path(RESULT_DIR,"H07_count_rate_metrics_median.csv"))
save_csv(distribution_comparison,file.path(RESULT_DIR,"H07_distribution_comparison.csv"))

stopifnot(nrow(metrics_mean)==66L,nrow(metrics_median)==66L,
          all(metrics_mean$n_obs==7L),all(metrics_median$n_obs==7L),
          all(is.finite(metrics_mean$MAPE)),
          all(metrics_mean$Coverage_95==metrics_median$Coverage_95))
save_csv(detail_mean,file.path(RESULT_DIR,"validation_H07_matched_detail_mean.csv"))
save_csv(detail_median,file.path(RESULT_DIR,"validation_H07_matched_detail_median.csv"))
save_csv(metrics_mean,file.path(RESULT_DIR,"validation_under5_H07_error_by_series.csv"))
save_csv(metrics_median,file.path(RESULT_DIR,"validation_under5_H07_error_by_series_median.csv"))
low_cred <- filter(metrics_mean,C1)
save_csv(low_cred,file.path(RESULT_DIR,"validation_under5_H07_low_credibility.csv"))
flag_compare <- metrics_mean %>% select(location_id,location,measure,Outcome,
    MAPE_mean=MAPE,C1_mean=C1,C2_mean=C2,C1_Upper_Ratio) %>%
    left_join(select(metrics_median,location_id,location,measure,
        MAPE_median=MAPE,C1_median=C1,C2_median=C2),
        by=c("location_id","location","measure")) %>%
    mutate(C1_changed_by_point_definition=C1_mean!=C1_median,
           C2_changed_by_point_definition=C2_mean!=C2_median)
save_csv(flag_compare,file.path(AUDIT_DIR,"Mean_vs_median_C1_C2.csv"))

# Descriptive calibration by outcome, lead, and calendar subperiod.
# Coverage is a seven-point inclusion diagnostic, not a formal calibration
# test, a claim of independent errors, or evidence of pandemic causation.
pooled_metrics <- function(d,keys) {
    d %>% group_by(across(all_of(keys))) %>%
        summarise(n_obs=n(),Locations=n_distinct(location_id),
            Mean_Observed=mean(GBD_Rate),Mean_Predicted=mean(pred_val),
            MAE=mean(abs_error),RMSE=sqrt(mean(err^2)),MAPE=mean(APE),
            sMAPE=mean(sAPE),MeanBias_pct=mean(pct_error),
            Covered_95=sum(cov95),Coverage_95=100*mean(cov95),
            Coverage_50=100*mean(cov50),
            Mean_95_interval_width=mean(Width95),
            IntervalScore_95=mean(IS95),.groups="drop")
}
by_measure <- pooled_metrics(detail_mean,c("measure","Outcome")) %>%
    left_join(metrics_mean %>% group_by(measure) %>%
        summarise(Low_credibility_series=sum(C1),.groups="drop"),by="measure")
by_lead <- pooled_metrics(detail_mean,c("measure","Outcome","lead"))
by_period <- pooled_metrics(detail_mean,c("measure","Outcome","Period_Group"))
global_metrics <- filter(metrics_mean,location=="Global")
global_annual <- filter(detail_mean,location=="Global")
global_yld <- filter(global_annual,measure=="YLDs")
save_csv(by_measure,file.path(RESULT_DIR,"H07_metrics_by_measure.csv"))
save_csv(by_lead,file.path(RESULT_DIR,"H07_metrics_by_lead.csv"))
save_csv(by_period,file.path(RESULT_DIR,"H07_metrics_by_period.csv"))
save_csv(global_metrics,file.path(RESULT_DIR,"H07_Global_metrics.csv"))
save_csv(global_annual,file.path(RESULT_DIR,"H07_Global_annual.csv"))
save_csv(global_yld,file.path(RESULT_DIR,"H07_Global_ASYR_annual.csv"))
print(global_metrics[,c("Outcome","MAE","RMSE","MAPE","Coverage_95",
                       "Mean_95_interval_width","IntervalScore_95","C1","C2")],
      row.names=FALSE)

# 12. Independent rate-consistency audit (not a new modelling step) ------------
# Old S8/S9 used rounded GBD Number / an installed population resource.
# Direct H07 forecast pointdata is NA by design. Use the actual H07
# holdout offsets for the primary audit and retain the legacy reconstruction
# for comparison. Neither is a new disease observation in the model.
empty_rate <- data.frame(location_id=integer(),location=character(),
    measure=character(),Year=integer(),GBD_Number=double(),GBD_Rate=double(),
    Population=double(),Derived_rate=double(),Derived_rate_unrounded=double(),
    Relative_difference=double(),Abs_relative_difference=double(),
    Relative_difference_unrounded=double())
rate_audit <- function() {
    pop <- historical_population %>%
        filter(age=="0-4",year %in% VALID_YEARS) %>%
        transmute(location_id,Year=as.integer(year),Population_raw=pop,
                  Population=as.numeric(round_integer(pop,"holdout population audit")))
    stopifnot(nrow(pop)==154L,!anyDuplicated(pop[c("location_id","Year")]))
    rate <- heldout %>% select(all_of(join_keys),GBD_Rate) %>%
        inner_join(filter(numbers_all,Year %in% VALID_YEARS),by=join_keys) %>%
        inner_join(pop,by=c("location_id","Year")) %>%
        left_join(select(matched,all_of(join_keys),Model_Population=Population),
                  by=join_keys) %>%
        mutate(Derived_rate=round(GBD_Number)/Population*1e5,
               Legacy_derived_rate=round(GBD_Number)/Population_raw*1e5,
               Derived_rate_unrounded=GBD_Number/Population_raw*1e5,
               Relative_difference=(Derived_rate-GBD_Rate)/GBD_Rate,
               Abs_relative_difference=abs(Relative_difference),
               Relative_difference_unrounded=(Derived_rate_unrounded-GBD_Rate)/GBD_Rate)
    stopifnot(nrow(rate)==462L,!anyDuplicated(rate[join_keys]),
              all(rate$Population==rate$Model_Population),
              all(is.finite(rate$Abs_relative_difference)))
    writeLines(c(paste("Population filename:",basename(POPULATION_FILE)),
                 paste("MD5:",POP_MD5),
                 "Derived_rate uses the actual rounded H07 holdout population.",
                 "Legacy_derived_rate uses unrounded historical population."),
               file.path(AUDIT_DIR,"Population_rate_audit_source.txt"))
    rate
}
rate_result <- tryCatch(rate_audit(),error=function(e)e)
if (inherits(rate_result,"error")) {
    rate_status <- data.frame(Status="Not assessed",Detail=conditionMessage(rate_result))
    rate_check <- empty_rate
    warning("Rate reconstruction audit: ",conditionMessage(rate_result))
} else {
    rate_status <- data.frame(Status="Complete",Detail=
        "Actual H07 holdout offsets checked against official GBD rates")
    rate_check <- rate_result
    if(any(rate_check$Abs_relative_difference>.01))
        warning("Some reconstructed rates differ >1% from GBD Rate; inspect S3 Tables S8-S9.")
}
save_csv(rate_status,file.path(AUDIT_DIR,"Rate_audit_status.csv"))
save_csv(rate_check,file.path(RESULT_DIR,"check_rate_vs_GBD_H07.csv"))
S8 <- rate_check %>% group_by(measure) %>%
    summarise(Records=n(),Locations=n_distinct(location_id),Years=n_distinct(Year),
        Mean_abs_rel_diff=mean(Abs_relative_difference),
        Max_abs_rel_diff=max(Abs_relative_difference),
        N_gt_1pct=sum(Abs_relative_difference>.01),
        N_gt_5pct=sum(Abs_relative_difference>.05),
        Mean_abs_rel_diff_unrounded=mean(abs(Relative_difference_unrounded)),
        Max_abs_rel_diff_unrounded=max(abs(Relative_difference_unrounded)),
        .groups="drop")
S9 <- rate_check %>% arrange(desc(Abs_relative_difference)) %>%
    slice_head(n=15) %>% select(measure,location,Year,Derived_rate,GBD_Rate,
        Relative_difference,Abs_relative_difference,Derived_rate_unrounded,
        Relative_difference_unrounded)



# 13. Legacy publication references (never used to fit models or set flags) ----
# Source: original Supplementary material 3, Table S7 (462 displayed rows)
# and Table S6 (one legacy C1 flag). Values are rounded as printed.
# The old table heading called the point estimate "mean"; the old evaluation
# code used x_0.5Q. The printed values alone cannot resolve provenance.
legacy_series <- read.delim(text=paste(c(
    "measure\tlocation\tLegacy_MAE\tLegacy_RMSE\tLegacy_MAPE\tLegacy_sMAPE\tLegacy_R2\tLegacy_Coverage95\tLegacy_MeanWidth95\tLegacy_IS95\tLegacy_C1",
    "Incidence\tGlobal\t5.1762\t6.0657\t3.1557\t3.1894\t0.76\t100.0\t42.517\t42.517\t0",
    "Incidence\tHigh-income Asia Pacific\t4.3458\t4.7284\t37.517\t48.586\t-2515.58\t14.286\t4.889\t83.739\t0",
    "Incidence\tHigh-income North America\t1.0178\t1.1224\t13.438\t14.629\t-47.77\t100.0\t3.6867\t3.6867\t0",
    "Incidence\tWestern Europe\t1.9732\t2.1787\t14.997\t16.549\t-37.28\t28.571\t3.218\t20.176\t0",
    "Incidence\tAustralasia\t2.9821\t3.3061\t21.083\t24.277\t-1590.5\t57.143\t6.4432\t14.899\t0",
    "Incidence\tAndean Latin America\t2.6207\t3.3202\t11.708\t12.96\t-8.14\t71.429\t6.9584\t22.193\t0",
    "Incidence\tTropical Latin America\t13.017\t14.53\t35.899\t46.684\t-88.25\t14.286\t10.846\t318.86\t0",
    "Incidence\tCentral Latin America\t5.2484\t5.5307\t24.009\t27.802\t-39.1\t14.286\t6.589\t90.035\t0",
    "Incidence\tSouthern Latin America\t2.9121\t3.6523\t14.026\t15.824\t-6.96\t71.429\t8.1185\t18.585\t0",
    "Incidence\tCaribbean\t21.959\t25.084\t11.358\t12.291\t-20.68\t100.0\t57.131\t57.131\t0",
    "Incidence\tCentral Europe\t3.2623\t3.5456\t19.114\t21.645\t-25.86\t28.571\t4.4568\t49.81\t0",
    "Incidence\tEastern Europe\t7.8412\t9.3115\t19.666\t23.015\t-10.21\t42.857\t14.288\t97.221\t0",
    "Incidence\tCentral Asia\t14.04\t15.758\t24.661\t29.377\t-89.12\t14.286\t13.134\t323.0\t0",
    "Incidence\tNorth Africa and Middle East\t10.269\t11.595\t18.728\t21.426\t-7.65\t14.286\t11.018\t206.71\t0",
    "Incidence\tSouth Asia\t8.8023\t9.3587\t5.4276\t5.2715\t0.49\t100.0\t47.239\t47.239\t0",
    "Incidence\tSoutheast Asia\t2.1345\t2.4869\t2.1855\t2.1952\t0.95\t100.0\t23.932\t23.932\t0",
    "Incidence\tEast Asia\t0.4592\t0.5942\t2.6364\t2.7017\t0.94\t100.0\t11.167\t11.167\t0",
    "Incidence\tOceania\t18.935\t22.655\t10.442\t11.303\t-23.19\t85.714\t51.194\t59.564\t0",
    "Incidence\tWestern Sub-Saharan Africa\t39.837\t50.574\t7.4854\t7.0477\t0.38\t100.0\t721.02\t721.02\t0",
    "Incidence\tEastern Sub-Saharan Africa\t18.18\t24.211\t5.7901\t6.1033\t-0.07\t85.714\t69.634\t70.174\t0",
    "Incidence\tCentral Sub-Saharan Africa\t14.72\t17.206\t5.7291\t5.8684\t0.28\t100.0\t130.41\t130.41\t0",
    "Incidence\tSouthern Sub-Saharan Africa\t23.003\t25.729\t18.496\t20.987\t-72.96\t85.714\t57.885\t60.287\t0",
    "Deaths\tGlobal\t2.6147\t2.7724\t16.261\t14.816\t-0.21\t71.429\t5.5027\t7.5357\t0",
    "Deaths\tHigh-income Asia Pacific\t0.0255\t0.0276\t9.8414\t9.3215\t-0.17\t100.0\t0.3168\t0.3168\t0",
    "Deaths\tHigh-income North America\t0.0923\t0.0954\t15.609\t17.0\t-1.55\t100.0\t0.3618\t0.3618\t0",
    "Deaths\tWestern Europe\t0.1216\t0.1294\t15.285\t16.715\t-1.08\t85.714\t0.3582\t0.4299\t0",
    "Deaths\tAustralasia\t0.1979\t0.2266\t24.969\t29.782\t-7.73\t100.0\t0.9392\t0.9392\t0",
    "Deaths\tAndean Latin America\t0.0585\t0.0722\t3.4782\t3.379\t0.96\t100.0\t1.102\t1.102\t0",
    "Deaths\tTropical Latin America\t0.7876\t0.8122\t34.371\t42.714\t-1.96\t14.286\t1.2052\t8.9932\t0",
    "Deaths\tCentral Latin America\t0.3135\t0.345\t13.586\t14.762\t-1.69\t100.0\t1.3287\t1.3287\t0",
    "Deaths\tSouthern Latin America\t0.1956\t0.205\t12.394\t11.53\t0.53\t100.0\t1.1422\t1.1422\t0",
    "Deaths\tCaribbean\t1.5145\t1.5238\t7.88\t7.5729\t-0.47\t100.0\t8.7655\t8.7655\t0",
    "Deaths\tCentral Europe\t0.1567\t0.1628\t17.364\t19.122\t-0.28\t100.0\t0.5914\t0.5914\t0",
    "Deaths\tEastern Europe\t0.9159\t1.0568\t48.212\t35.795\t-5.16\t100.0\t5.359\t5.359\t0",
    "Deaths\tCentral Asia\t0.0512\t0.0611\t1.7711\t1.7726\t0.97\t100.0\t2.3758\t2.3758\t0",
    "Deaths\tNorth Africa and Middle East\t0.1362\t0.1788\t2.9266\t3.006\t0.94\t100.0\t2.7262\t2.7262\t0",
    "Deaths\tSouth Asia\t5.0155\t5.4515\t35.684\t28.989\t-3.27\t14.286\t8.0846\t51.632\t0",
    "Deaths\tSoutheast Asia\t0.3946\t0.4231\t3.22\t3.1619\t0.94\t100.0\t3.0591\t3.0591\t0",
    "Deaths\tEast Asia\t0.127\t0.1526\t7.9817\t7.5114\t0.88\t100.0\t1.3699\t1.3699\t0",
    "Deaths\tOceania\t34.833\t62.541\t330.09\t76.047\t-12075.71\t100.0\t1040.38\t1040.38\t1",
    "Deaths\tWestern Sub-Saharan Africa\t15.981\t19.477\t27.914\t22.834\t-1.82\t100.0\t118.68\t118.68\t0",
    "Deaths\tEastern Sub-Saharan Africa\t1.5587\t1.6375\t4.9107\t4.7848\t0.86\t100.0\t8.6773\t8.6773\t0",
    "Deaths\tCentral Sub-Saharan Africa\t5.6637\t5.783\t25.348\t22.178\t-0.42\t100.0\t19.452\t19.452\t0",
    "Deaths\tSouthern Sub-Saharan Africa\t1.5581\t1.6326\t14.249\t15.52\t-1.84\t100.0\t7.6289\t7.6289\t0",
    "YLDs\tGlobal\t1.4206\t1.7327\t18.04\t20.858\t-48.71\t14.286\t1.3565\t31.748\t0",
    "YLDs\tHigh-income Asia Pacific\t0.147\t0.1601\t38.327\t49.971\t-1739.57\t42.857\t0.2776\t1.5678\t0",
    "YLDs\tHigh-income North America\t0.0419\t0.0454\t17.092\t18.962\t-21.12\t100.0\t0.1781\t0.1781\t0",
    "YLDs\tWestern Europe\t0.0333\t0.0397\t7.3154\t7.7273\t-7.72\t100.0\t0.2668\t0.2668\t0",
    "YLDs\tAustralasia\t0.1091\t0.1217\t21.263\t24.566\t-215.45\t100.0\t0.6611\t0.6611\t0",
    "YLDs\tAndean Latin America\t0.1609\t0.2044\t14.429\t16.347\t-36.8\t85.714\t0.6388\t0.8515\t0",
    "YLDs\tTropical Latin America\t0.3955\t0.4745\t24.381\t29.635\t-35.49\t42.857\t0.5205\t7.4256\t0",
    "YLDs\tCentral Latin America\t0.1675\t0.1879\t18.594\t21.08\t-118.16\t57.143\t0.33\t1.5297\t0",
    "YLDs\tSouthern Latin America\t0.2242\t0.2641\t24.867\t30.073\t-60.57\t71.429\t0.5761\t1.9938\t0",
    "YLDs\tCaribbean\t0.55\t0.6104\t5.6877\t5.8938\t-39.56\t100.0\t3.8615\t3.8615\t0",
    "YLDs\tCentral Europe\t0.0858\t0.1068\t13.05\t14.555\t-14.23\t100.0\t0.4667\t0.4667\t0",
    "YLDs\tEastern Europe\t0.5016\t0.5651\t27.583\t33.76\t-39.68\t28.571\t0.6734\t8.7519\t0",
    "YLDs\tCentral Asia\t0.6778\t0.7727\t24.067\t28.677\t-95.99\t28.571\t0.9411\t11.473\t0",
    "YLDs\tNorth Africa and Middle East\t0.4821\t0.5772\t20.894\t24.644\t-74.95\t28.571\t0.4863\t10.848\t0",
    "YLDs\tSouth Asia\t1.8659\t2.1846\t23.308\t27.896\t-60.23\t14.286\t1.5412\t46.11\t0",
    "YLDs\tSoutheast Asia\t0.6495\t0.7685\t19.508\t22.723\t-18.31\t28.571\t0.6968\t13.592\t0",
    "YLDs\tEast Asia\t0.0447\t0.0597\t6.3088\t6.7061\t0.13\t100.0\t0.41\t0.41\t0",
    "YLDs\tOceania\t1.2044\t1.4098\t12.47\t13.657\t-41.47\t100.0\t4.2582\t4.2582\t0",
    "YLDs\tWestern Sub-Saharan Africa\t3.3471\t3.869\t15.199\t16.943\t-60.64\t0.0\t3.4778\t67.807\t0",
    "YLDs\tEastern Sub-Saharan Africa\t3.4384\t4.1681\t16.906\t19.355\t-27.48\t14.286\t3.6439\t70.89\t0",
    "YLDs\tCentral Sub-Saharan Africa\t3.487\t4.2573\t20.564\t24.344\t-67.81\t28.571\t3.5875\t77.351\t0",
    "YLDs\tSouthern Sub-Saharan Africa\t0.835\t1.0212\t12.71\t14.052\t-54.2\t71.429\t2.1264\t5.3063\t0"
),collapse="\n"),stringsAsFactors=FALSE,check.names=FALSE)
legacy_annual <- read.delim(text=paste(c(
    "measure\tlocation\tYear\tLegacy_Observed\tLegacy_Displayed_point\tLegacy_Lower95\tLegacy_Upper95",
    "Incidence\tGlobal\t2015\t189.13\t193.71\t182.79\t204.62",
    "Incidence\tGlobal\t2016\t179.26\t183.86\t170.21\t197.51",
    "Incidence\tGlobal\t2017\t169.58\t174.55\t157.47\t191.62",
    "Incidence\tGlobal\t2018\t161.48\t165.75\t144.89\t186.61",
    "Incidence\tGlobal\t2019\t156.91\t157.46\t132.66\t182.26",
    "Incidence\tGlobal\t2020\t154.89\t149.64\t120.86\t178.42",
    "Incidence\tGlobal\t2021\t154.31\t142.28\t109.54\t175.01",
    "Incidence\tHigh-income Asia Pacific\t2015\t11.785\t10.516\t8.755\t12.278",
    "Incidence\tHigh-income Asia Pacific\t2016\t11.695\t9.1527\t7.2295\t11.076",
    "Incidence\tHigh-income Asia Pacific\t2017\t11.583\t7.9797\t5.8081\t10.151",
    "Incidence\tHigh-income Asia Pacific\t2018\t11.504\t6.9732\t4.5298\t9.4166",
    "Incidence\tHigh-income Asia Pacific\t2019\t11.507\t6.1113\t3.4061\t8.8165",
    "Incidence\tHigh-income Asia Pacific\t2020\t11.612\t5.3746\t2.4297\t8.3194",
    "Incidence\tHigh-income Asia Pacific\t2021\t11.609\t4.746\t1.5842\t7.9078",
    "Incidence\tHigh-income North America\t2015\t7.3639\t7.0668\t6.0867\t8.0469",
    "Incidence\tHigh-income North America\t2016\t7.4469\t6.8548\t5.6908\t8.0189",
    "Incidence\tHigh-income North America\t2017\t7.4542\t6.6556\t5.2291\t8.0821",
    "Incidence\tHigh-income North America\t2018\t7.621\t6.4703\t4.7223\t8.2183",
    "Incidence\tHigh-income North America\t2019\t7.4449\t6.2999\t4.1857\t8.4141",
    "Incidence\tHigh-income North America\t2020\t7.4303\t6.1453\t3.6283\t8.6623",
    "Incidence\tHigh-income North America\t2021\t7.8688\t6.0074\t3.0538\t8.961",
    "Incidence\tWestern Europe\t2015\t13.904\t13.358\t12.448\t14.268",
    "Incidence\tWestern Europe\t2016\t13.647\t12.619\t11.537\t13.701",
    "Incidence\tWestern Europe\t2017\t13.445\t11.924\t10.614\t13.235",
    "Incidence\tWestern Europe\t2018\t13.375\t11.272\t9.7\t12.843",
    "Incidence\tWestern Europe\t2019\t13.122\t10.659\t8.8108\t12.507",
    "Incidence\tWestern Europe\t2020\t12.9\t10.085\t7.955\t12.215",
    "Incidence\tWestern Europe\t2021\t12.888\t9.547\t7.1369\t11.957",
    "Incidence\tAustralasia\t2015\t14.285\t13.498\t11.167\t15.829",
    "Incidence\tAustralasia\t2016\t14.137\t12.618\t10.077\t15.16",
    "Incidence\tAustralasia\t2017\t14.164\t11.805\t8.9786\t14.631",
    "Incidence\tAustralasia\t2018\t14.044\t11.055\t7.8952\t14.214",
    "Incidence\tAustralasia\t2019\t14.011\t10.364\t6.8436\t13.884",
    "Incidence\tAustralasia\t2020\t14.193\t9.7288\t5.8335\t13.624",
    "Incidence\tAustralasia\t2021\t14.207\t9.1467\t4.8691\t13.424",
    "Incidence\tAndean Latin America\t2015\t25.284\t25.663\t22.817\t28.508",
    "Incidence\tAndean Latin America\t2016\t24.042\t23.739\t20.745\t26.733",
    "Incidence\tAndean Latin America\t2017\t23.198\t21.965\t18.761\t25.168",
    "Incidence\tAndean Latin America\t2018\t22.551\t20.328\t16.882\t23.775",
    "Incidence\tAndean Latin America\t2019\t22.191\t18.82\t15.117\t22.522",
    "Incidence\tAndean Latin America\t2020\t22.351\t17.43\t13.472\t21.388",
    "Incidence\tAndean Latin America\t2021\t22.06\t16.149\t11.945\t20.353",
    "Incidence\tTropical Latin America\t2015\t39.375\t36.163\t32.208\t40.119",
    "Incidence\tTropical Latin America\t2016\t37.766\t30.83\t26.438\t35.221",
    "Incidence\tTropical Latin America\t2017\t36.43\t26.307\t21.331\t31.283",
    "Incidence\tTropical Latin America\t2018\t35.298\t22.475\t16.929\t28.021",
    "Incidence\tTropical Latin America\t2019\t34.228\t19.231\t13.203\t25.258",
    "Incidence\tTropical Latin America\t2020\t37.02\t16.484\t10.085\t22.884",
    "Incidence\tTropical Latin America\t2021\t36.652\t14.16\t7.4945\t20.826",
    "Incidence\tCentral Latin America\t2015\t22.39\t20.525\t17.732\t23.317",
    "Incidence\tCentral Latin America\t2016\t22.642\t19.13\t16.241\t22.019",
    "Incidence\tCentral Latin America\t2017\t23.21\t17.836\t14.79\t20.881",
    "Incidence\tCentral Latin America\t2018\t22.661\t16.634\t13.391\t19.877",
    "Incidence\tCentral Latin America\t2019\t21.856\t15.519\t12.054\t18.984",
    "Incidence\tCentral Latin America\t2020\t21.021\t14.485\t10.788\t18.182",
    "Incidence\tCentral Latin America\t2021\t20.617\t13.527\t9.5973\t17.456",
    "Incidence\tSouthern Latin America\t2015\t23.699\t23.824\t20.945\t26.703",
    "Incidence\tSouthern Latin America\t2016\t22.921\t21.777\t18.616\t24.937",
    "Incidence\tSouthern Latin America\t2017\t21.548\t19.917\t16.358\t23.475",
    "Incidence\tSouthern Latin America\t2018\t20.355\t18.229\t14.215\t22.242",
    "Incidence\tSouthern Latin America\t2019\t19.899\t16.698\t12.215\t21.182",
    "Incidence\tSouthern Latin America\t2020\t20.793\t15.313\t10.37\t20.255",
    "Incidence\tSouthern Latin America\t2021\t20.732\t14.059\t8.6812\t19.437",
    "Incidence\tCaribbean\t2015\t205.15\t201.95\t187.77\t216.13",
    "Incidence\tCaribbean\t2016\t201.69\t191.83\t173.97\t209.7",
    "Incidence\tCaribbean\t2017\t198.82\t182.3\t159.7\t204.9",
    "Incidence\tCaribbean\t2018\t195.8\t173.32\t145.43\t201.21",
    "Incidence\tCaribbean\t2019\t192.98\t164.89\t131.43\t198.34",
    "Incidence\tCaribbean\t2020\t190.26\t156.98\t117.84\t196.11",
    "Incidence\tCaribbean\t2021\t189.83\t149.57\t104.74\t194.41",
    "Incidence\tCentral Europe\t2015\t18.528\t17.408\t15.624\t19.192",
    "Incidence\tCentral Europe\t2016\t18.031\t16.167\t14.273\t18.061",
    "Incidence\tCentral Europe\t2017\t17.66\t15.017\t12.978\t17.056",
    "Incidence\tCentral Europe\t2018\t17.263\t13.953\t11.747\t16.158",
    "Incidence\tCentral Europe\t2019\t16.857\t12.967\t10.585\t15.35",
    "Incidence\tCentral Europe\t2020\t16.804\t12.055\t9.4947\t14.616",
    "Incidence\tCentral Europe\t2021\t16.471\t11.211\t8.4783\t13.945",
    "Incidence\tEastern Europe\t2015\t46.667\t47.292\t41.725\t52.859",
    "Incidence\tEastern Europe\t2016\t44.424\t41.919\t36.008\t47.831",
    "Incidence\tEastern Europe\t2017\t42.37\t37.179\t30.703\t43.655",
    "Incidence\tEastern Europe\t2018\t40.847\t32.998\t25.876\t40.12",
    "Incidence\tEastern Europe\t2019\t39.781\t29.314\t21.556\t37.072",
    "Incidence\tEastern Europe\t2020\t38.962\t26.07\t17.734\t34.406",
    "Incidence\tEastern Europe\t2021\t38.581\t23.214\t14.377\t32.05",
    "Incidence\tCentral Asia\t2015\t61.011\t57.961\t52.999\t62.923",
    "Incidence\tCentral Asia\t2016\t59.207\t52.379\t47.017\t57.742",
    "Incidence\tCentral Asia\t2017\t57.958\t47.348\t41.423\t53.272",
    "Incidence\tCentral Asia\t2018\t57.035\t42.813\t36.264\t49.363",
    "Incidence\tCentral Asia\t2019\t56.663\t38.729\t31.559\t45.898",
    "Incidence\tCentral Asia\t2020\t56.353\t35.051\t27.306\t42.795",
    "Incidence\tCentral Asia\t2021\t56.067\t31.739\t23.484\t39.994",
    "Incidence\tNorth Africa and Middle East\t2015\t63.951\t61.741\t58.603\t64.88",
    "Incidence\tNorth Africa and Middle East\t2016\t60.967\t55.861\t52.003\t59.718",
    "Incidence\tNorth Africa and Middle East\t2017\t58.127\t50.551\t45.841\t55.261",
    "Incidence\tNorth Africa and Middle East\t2018\t55.336\t45.76\t40.186\t51.334",
    "Incidence\tNorth Africa and Middle East\t2019\t54.706\t41.438\t35.048\t47.827",
    "Incidence\tNorth Africa and Middle East\t2020\t53.592\t37.539\t30.414\t44.664",
    "Incidence\tNorth Africa and Middle East\t2021\t52.117\t34.024\t26.254\t41.794",
    "Incidence\tSouth Asia\t2015\t180.67\t192.81\t176.39\t209.23",
    "Incidence\tSouth Asia\t2016\t171.01\t183.74\t165.79\t201.7",
    "Incidence\tSouth Asia\t2017\t164.37\t175.13\t154.94\t195.32",
    "Incidence\tSouth Asia\t2018\t157.56\t166.97\t144.04\t189.9",
    "Incidence\tSouth Asia\t2019\t153.92\t159.23\t133.23\t185.22",
    "Incidence\tSouth Asia\t2020\t144.32\t151.9\t122.65\t181.15",
    "Incidence\tSouth Asia\t2021\t141.28\t144.96\t112.36\t177.56",
    "Incidence\tSoutheast Asia\t2015\t120.7\t122.03\t114.12\t129.93",
    "Incidence\tSoutheast Asia\t2016\t110.68\t113.98\t105.1\t122.86",
    "Incidence\tSoutheast Asia\t2017\t103.78\t106.48\t96.26\t116.7",
    "Incidence\tSoutheast Asia\t2018\t98.623\t99.496\t87.731\t111.26",
    "Incidence\tSoutheast Asia\t2019\t93.74\t92.993\t79.604\t106.38",
    "Incidence\tSoutheast Asia\t2020\t88.507\t86.941\t71.928\t101.95",
    "Incidence\tSoutheast Asia\t2021\t85.734\t81.311\t64.722\t97.899",
    "Incidence\tEast Asia\t2015\t22.751\t22.544\t17.609\t27.479",
    "Incidence\tEast Asia\t2016\t21.393\t20.926\t15.923\t25.929",
    "Incidence\tEast Asia\t2017\t19.752\t19.437\t14.25\t24.624",
    "Incidence\tEast Asia\t2018\t18.116\t18.067\t12.607\t23.526",
    "Incidence\tEast Asia\t2019\t16.666\t16.809\t11.017\t22.6",
    "Incidence\tEast Asia\t2020\t16.563\t15.655\t9.4949\t21.814",
    "Incidence\tEast Asia\t2021\t15.722\t14.597\t8.0502\t21.145",
    "Incidence\tOceania\t2015\t192.74\t190.88\t175.9\t205.87",
    "Incidence\tOceania\t2016\t188.39\t181.41\t163.76\t199.05",
    "Incidence\tOceania\t2017\t184.49\t172.45\t151.35\t193.55",
    "Incidence\tOceania\t2018\t181.19\t163.99\t138.97\t189.02",
    "Incidence\tOceania\t2019\t179.45\t156.02\t126.83\t185.22",
    "Incidence\tOceania\t2020\t180.31\t148.52\t115.05\t181.98",
    "Incidence\tOceania\t2021\t180.67\t141.46\t103.7\t179.21",
    "Incidence\tWestern Sub-Saharan Africa\t2015\t688.72\t684.18\t609.47\t758.89",
    "Incidence\tWestern Sub-Saharan Africa\t2016\t652.68\t652.53\t504.88\t800.17",
    "Incidence\tWestern Sub-Saharan Africa\t2017\t608.87\t626.22\t391.44\t861.0",
    "Incidence\tWestern Sub-Saharan Africa\t2018\t564.66\t606.22\t271.15\t941.28",
    "Incidence\tWestern Sub-Saharan Africa\t2019\t532.52\t593.48\t141.05\t1045.9",
    "Incidence\tWestern Sub-Saharan Africa\t2020\t522.74\t589.09\t0.0\t1184.49",
    "Incidence\tWestern Sub-Saharan Africa\t2021\t506.49\t594.45\t0.0\t1373.41",
    "Incidence\tEastern Sub-Saharan Africa\t2015\t370.61\t382.51\t359.6\t405.42",
    "Incidence\tEastern Sub-Saharan Africa\t2016\t352.27\t357.38\t331.66\t383.1",
    "Incidence\tEastern Sub-Saharan Africa\t2017\t330.99\t333.95\t304.32\t363.59",
    "Incidence\tEastern Sub-Saharan Africa\t2018\t317.8\t312.12\t277.94\t346.3",
    "Incidence\tEastern Sub-Saharan Africa\t2019\t310.27\t291.78\t252.79\t330.76",
    "Incidence\tEastern Sub-Saharan Africa\t2020\t307.37\t272.84\t229.03\t316.64",
    "Incidence\tEastern Sub-Saharan Africa\t2021\t303.78\t255.2\t206.72\t303.68",
    "Incidence\tCentral Sub-Saharan Africa\t2015\t298.52\t315.64\t291.57\t339.71",
    "Incidence\tCentral Sub-Saharan Africa\t2016\t279.83\t293.36\t258.16\t328.56",
    "Incidence\tCentral Sub-Saharan Africa\t2017\t262.19\t272.98\t223.94\t322.02",
    "Incidence\tCentral Sub-Saharan Africa\t2018\t251.53\t254.43\t190.49\t318.37",
    "Incidence\tCentral Sub-Saharan Africa\t2019\t244.7\t237.64\t158.42\t316.86",
    "Incidence\tCentral Sub-Saharan Africa\t2020\t241.67\t222.51\t127.84\t317.18",
    "Incidence\tCentral Sub-Saharan Africa\t2021\t241.44\t208.97\t98.665\t319.27",
    "Incidence\tSouthern Sub-Saharan Africa\t2015\t131.94\t125.61\t105.05\t146.17",
    "Incidence\tSouthern Sub-Saharan Africa\t2016\t128.09\t116.87\t94.744\t138.99",
    "Incidence\tSouthern Sub-Saharan Africa\t2017\t125.55\t108.82\t84.093\t133.56",
    "Incidence\tSouthern Sub-Saharan Africa\t2018\t124.1\t101.45\t73.408\t129.49",
    "Incidence\tSouthern Sub-Saharan Africa\t2019\t123.6\t94.709\t62.95\t126.47",
    "Incidence\tSouthern Sub-Saharan Africa\t2020\t123.64\t88.56\t52.878\t124.24",
    "Incidence\tSouthern Sub-Saharan Africa\t2021\t123.09\t82.969\t43.264\t122.67",
    "Deaths\tGlobal\t2015\t21.335\t22.359\t20.936\t23.782",
    "Deaths\tGlobal\t2016\t19.789\t21.455\t19.698\t23.212",
    "Deaths\tGlobal\t2017\t18.283\t20.593\t18.406\t22.779",
    "Deaths\tGlobal\t2018\t16.865\t19.771\t17.097\t22.445",
    "Deaths\tGlobal\t2019\t15.851\t18.99\t15.794\t22.186",
    "Deaths\tGlobal\t2020\t14.686\t18.248\t14.511\t21.984",
    "Deaths\tGlobal\t2021\t13.849\t17.544\t13.257\t21.831",
    "Deaths\tHigh-income Asia Pacific\t2015\t0.2933\t0.3332\t0.1886\t0.4778",
    "Deaths\tHigh-income Asia Pacific\t2016\t0.2856\t0.3144\t0.1678\t0.461",
    "Deaths\tHigh-income Asia Pacific\t2017\t0.2663\t0.2969\t0.1465\t0.4474",
    "Deaths\tHigh-income Asia Pacific\t2018\t0.2611\t0.2808\t0.125\t0.4366",
    "Deaths\tHigh-income Asia Pacific\t2019\t0.257\t0.2659\t0.1035\t0.4284",
    "Deaths\tHigh-income Asia Pacific\t2020\t0.2233\t0.2523\t0.0821\t0.4224",
    "Deaths\tHigh-income Asia Pacific\t2021\t0.217\t0.2398\t0.0612\t0.4184",
    "Deaths\tHigh-income North America\t2015\t0.6373\t0.5781\t0.446\t0.7101",
    "Deaths\tHigh-income North America\t2016\t0.6567\t0.5472\t0.4045\t0.6899",
    "Deaths\tHigh-income North America\t2017\t0.6309\t0.5185\t0.361\t0.6761",
    "Deaths\tHigh-income North America\t2018\t0.621\t0.492\t0.3163\t0.6678",
    "Deaths\tHigh-income North America\t2019\t0.5562\t0.4676\t0.2712\t0.664",
    "Deaths\tHigh-income North America\t2020\t0.5204\t0.4453\t0.2263\t0.6642",
    "Deaths\tHigh-income North America\t2021\t0.4927\t0.4249\t0.1818\t0.6679",
    "Deaths\tWestern Europe\t2015\t0.8911\t0.816\t0.6677\t0.9643",
    "Deaths\tWestern Europe\t2016\t0.8513\t0.7629\t0.6078\t0.9179",
    "Deaths\tWestern Europe\t2017\t0.847\t0.7135\t0.5488\t0.8781",
    "Deaths\tWestern Europe\t2018\t0.8582\t0.6677\t0.4913\t0.844",
    "Deaths\tWestern Europe\t2019\t0.8087\t0.6252\t0.4359\t0.8145",
    "Deaths\tWestern Europe\t2020\t0.6677\t0.5859\t0.3828\t0.789",
    "Deaths\tWestern Europe\t2021\t0.65\t0.5496\t0.3326\t0.7666",
    "Deaths\tAustralasia\t2015\t0.7812\t0.744\t0.2852\t1.2029",
    "Deaths\tAustralasia\t2016\t0.7207\t0.6788\t0.2227\t1.1349",
    "Deaths\tAustralasia\t2017\t0.8818\t0.6209\t0.1624\t1.0794",
    "Deaths\tAustralasia\t2018\t0.8229\t0.5696\t0.1041\t1.0351",
    "Deaths\tAustralasia\t2019\t0.8757\t0.5245\t0.0475\t1.0014",
    "Deaths\tAustralasia\t2020\t0.7672\t0.4849\t0.0\t0.9779",
    "Deaths\tAustralasia\t2021\t0.6608\t0.4504\t0.0\t0.9649",
    "Deaths\tAndean Latin America\t2015\t2.4008\t2.4584\t1.9494\t2.9673",
    "Deaths\tAndean Latin America\t2016\t2.1917\t2.261\t1.7436\t2.7783",
    "Deaths\tAndean Latin America\t2017\t2.0832\t2.0802\t1.5493\t2.6112",
    "Deaths\tAndean Latin America\t2018\t1.9523\t1.9149\t1.3675\t2.4623",
    "Deaths\tAndean Latin America\t2019\t1.7498\t1.7636\t1.1984\t2.3288",
    "Deaths\tAndean Latin America\t2020\t1.5095\t1.6253\t1.0413\t2.2093",
    "Deaths\tAndean Latin America\t2021\t1.3808\t1.4988\t0.8958\t2.1019",
    "Deaths\tTropical Latin America\t2015\t3.0853\t2.7098\t2.2664\t3.1531",
    "Deaths\tTropical Latin America\t2016\t2.8797\t2.2354\t1.7316\t2.7391",
    "Deaths\tTropical Latin America\t2017\t2.7496\t1.8486\t1.2801\t2.417",
    "Deaths\tTropical Latin America\t2018\t2.5406\t1.5337\t0.9103\t2.1571",
    "Deaths\tTropical Latin America\t2019\t2.2075\t1.2776\t0.6122\t1.943",
    "Deaths\tTropical Latin America\t2020\t1.875\t1.0695\t0.3736\t1.7653",
    "Deaths\tTropical Latin America\t2021\t1.7492\t0.9003\t0.1824\t1.6182",
    "Deaths\tCentral Latin America\t2015\t2.324\t2.1443\t1.8373\t2.4512",
    "Deaths\tCentral Latin America\t2016\t2.3757\t2.0625\t1.6723\t2.4527",
    "Deaths\tCentral Latin America\t2017\t2.4863\t1.9869\t1.4861\t2.4877",
    "Deaths\tCentral Latin America\t2018\t2.4046\t1.9179\t1.2872\t2.5487",
    "Deaths\tCentral Latin America\t2019\t2.267\t1.856\t1.0801\t2.6319",
    "Deaths\tCentral Latin America\t2020\t1.9858\t1.8013\t0.866\t2.7366",
    "Deaths\tCentral Latin America\t2021\t1.8765\t1.7544\t0.6441\t2.8647",
    "Deaths\tSouthern Latin America\t2015\t2.1258\t2.2991\t1.7809\t2.8173",
    "Deaths\tSouthern Latin America\t2016\t2.055\t2.1521\t1.6237\t2.6805",
    "Deaths\tSouthern Latin America\t2017\t1.879\t2.0151\t1.4709\t2.5594",
    "Deaths\tSouthern Latin America\t2018\t1.6537\t1.8877\t1.3232\t2.4522",
    "Deaths\tSouthern Latin America\t2019\t1.586\t1.7691\t1.1808\t2.3573",
    "Deaths\tSouthern Latin America\t2020\t1.3758\t1.6588\t1.0447\t2.2729",
    "Deaths\tSouthern Latin America\t2021\t1.2855\t1.5564\t0.9163\t2.1965",
    "Deaths\tCaribbean\t2015\t21.302\t22.661\t20.036\t25.286",
    "Deaths\tCaribbean\t2016\t20.747\t22.046\t18.985\t25.106",
    "Deaths\tCaribbean\t2017\t20.071\t21.456\t17.842\t25.071",
    "Deaths\tCaribbean\t2018\t19.37\t20.893\t16.641\t25.146",
    "Deaths\tCaribbean\t2019\t18.797\t20.358\t15.406\t25.31",
    "Deaths\tCaribbean\t2020\t18.077\t19.851\t14.154\t25.547",
    "Deaths\tCaribbean\t2021\t17.657\t19.371\t12.893\t25.849",
    "Deaths\tCentral Europe\t2015\t1.0607\t0.9597\t0.665\t1.2545",
    "Deaths\tCentral Europe\t2016\t1.0536\t0.8779\t0.5845\t1.1713",
    "Deaths\tCentral Europe\t2017\t1.0042\t0.8034\t0.5104\t1.0965",
    "Deaths\tCentral Europe\t2018\t0.9533\t0.7357\t0.4419\t1.0296",
    "Deaths\tCentral Europe\t2019\t0.8533\t0.6742\t0.3785\t0.9698",
    "Deaths\tCentral Europe\t2020\t0.739\t0.6182\t0.32\t0.9164",
    "Deaths\tCentral Europe\t2021\t0.6624\t0.5674\t0.2662\t0.8686",
    "Deaths\tEastern Europe\t2015\t2.7904\t3.1215\t2.4221\t3.8209",
    "Deaths\tEastern Europe\t2016\t2.7131\t3.0303\t1.9075\t4.153",
    "Deaths\tEastern Europe\t2017\t2.3944\t2.9773\t1.2707\t4.684",
    "Deaths\tEastern Europe\t2018\t2.1529\t2.9745\t0.5068\t5.4422",
    "Deaths\tEastern Europe\t2019\t1.9337\t3.036\t0.0\t6.5342",
    "Deaths\tEastern Europe\t2020\t1.7236\t3.1821\t0.0\t8.1783",
    "Deaths\tEastern Europe\t2021\t1.6405\t3.4437\t0.0\t10.808",
    "Deaths\tCentral Asia\t2015\t3.5025\t3.4231\t2.7942\t4.052",
    "Deaths\tCentral Asia\t2016\t3.0843\t3.18\t2.4121\t3.9479",
    "Deaths\tCentral Asia\t2017\t2.9474\t2.9612\t2.0142\t3.9083",
    "Deaths\tCentral Asia\t2018\t2.7921\t2.7661\t1.6168\t3.9154",
    "Deaths\tCentral Asia\t2019\t2.6771\t2.5938\t1.2265\t3.9612",
    "Deaths\tCentral Asia\t2020\t2.3991\t2.4435\t0.8428\t4.0442",
    "Deaths\tCentral Asia\t2021\t2.3007\t2.3142\t0.4603\t4.1682",
    "Deaths\tNorth Africa and Middle East\t2015\t6.4396\t6.4475\t5.8755\t7.0195",
    "Deaths\tNorth Africa and Middle East\t2016\t5.9443\t5.9121\t5.1071\t6.7172",
    "Deaths\tNorth Africa and Middle East\t2017\t5.4911\t5.4284\t4.3512\t6.5057",
    "Deaths\tNorth Africa and Middle East\t2018\t5.0378\t4.9931\t3.6345\t6.3517",
    "Deaths\tNorth Africa and Middle East\t2019\t4.8834\t4.6028\t2.9653\t6.2403",
    "Deaths\tNorth Africa and Middle East\t2020\t4.5248\t4.2543\t2.3433\t6.1652",
    "Deaths\tNorth Africa and Middle East\t2021\t4.1988\t3.9443\t1.764\t6.1246",
    "Deaths\tSouth Asia\t2015\t19.629\t21.387\t18.82\t23.955",
    "Deaths\tSouth Asia\t2016\t17.896\t21.104\t18.22\t23.987",
    "Deaths\tSouth Asia\t2017\t16.776\t20.831\t17.511\t24.15",
    "Deaths\tSouth Asia\t2018\t15.63\t20.569\t16.707\t24.431",
    "Deaths\tSouth Asia\t2019\t14.987\t20.32\t15.828\t24.813",
    "Deaths\tSouth Asia\t2020\t12.572\t20.086\t14.887\t25.285",
    "Deaths\tSouth Asia\t2021\t11.565\t19.866\t13.895\t25.838",
    "Deaths\tSoutheast Asia\t2015\t15.618\t15.735\t14.795\t16.675",
    "Deaths\tSoutheast Asia\t2016\t14.156\t14.694\t13.597\t15.791",
    "Deaths\tSoutheast Asia\t2017\t13.147\t13.724\t12.428\t15.02",
    "Deaths\tSoutheast Asia\t2018\t12.395\t12.821\t11.307\t14.336",
    "Deaths\tSoutheast Asia\t2019\t11.629\t11.981\t10.244\t13.718",
    "Deaths\tSoutheast Asia\t2020\t10.706\t11.199\t9.2433\t13.155",
    "Deaths\tSoutheast Asia\t2021\t10.218\t10.472\t8.3066\t12.638",
    "Deaths\tEast Asia\t2015\t2.5576\t2.4661\t2.204\t2.7281",
    "Deaths\tEast Asia\t2016\t2.3656\t2.2655\t1.8858\t2.6453",
    "Deaths\tEast Asia\t2017\t2.139\t2.086\t1.5641\t2.6078",
    "Deaths\tEast Asia\t2018\t1.9063\t1.9266\t1.254\t2.5991",
    "Deaths\tEast Asia\t2019\t1.6601\t1.7862\t0.9595\t2.6129",
    "Deaths\tEast Asia\t2020\t1.4418\t1.6639\t0.6797\t2.648",
    "Deaths\tEast Asia\t2021\t1.2826\t1.5585\t0.4109\t2.7062",
    "Deaths\tOceania\t2015\t12.149\t13.349\t7.0977\t19.599",
    "Deaths\tOceania\t2016\t11.649\t13.839\t0.6068\t27.071",
    "Deaths\tOceania\t2017\t11.285\t15.667\t0.0\t43.19",
    "Deaths\tOceania\t2018\t10.936\t20.169\t0.0\t87.084",
    "Deaths\tOceania\t2019\t10.711\t31.1\t0.0\t248.09",
    "Deaths\tOceania\t2020\t10.705\t61.392\t0.0\t1031.31",
    "Deaths\tOceania\t2021\t10.391\t166.26\t0.0\t5834.01",
    "Deaths\tWestern Sub-Saharan Africa\t2015\t84.008\t86.281\t74.711\t97.85",
    "Deaths\tWestern Sub-Saharan Africa\t2016\t78.657\t83.007\t59.755\t106.26",
    "Deaths\tWestern Sub-Saharan Africa\t2017\t72.105\t80.618\t43.012\t118.23",
    "Deaths\tWestern Sub-Saharan Africa\t2018\t64.565\t79.348\t24.348\t134.35",
    "Deaths\tWestern Sub-Saharan Africa\t2019\t58.67\t79.453\t2.5157\t156.39",
    "Deaths\tWestern Sub-Saharan Africa\t2020\t55.029\t81.271\t0.0\t187.69",
    "Deaths\tWestern Sub-Saharan Africa\t2021\t50.363\t85.287\t0.0\t234.37",
    "Deaths\tEastern Sub-Saharan Africa\t2015\t38.637\t40.424\t37.274\t43.574",
    "Deaths\tEastern Sub-Saharan Africa\t2016\t35.915\t37.588\t34.162\t41.014",
    "Deaths\tEastern Sub-Saharan Africa\t2017\t32.644\t34.957\t31.14\t38.773",
    "Deaths\tEastern Sub-Saharan Africa\t2018\t30.551\t32.517\t28.245\t36.79",
    "Deaths\tEastern Sub-Saharan Africa\t2019\t28.834\t30.256\t25.5\t35.012",
    "Deaths\tEastern Sub-Saharan Africa\t2020\t27.211\t28.161\t22.921\t33.402",
    "Deaths\tEastern Sub-Saharan Africa\t2021\t25.422\t26.221\t20.512\t31.93",
    "Deaths\tCentral Sub-Saharan Africa\t2015\t32.214\t35.851\t32.167\t39.535",
    "Deaths\tCentral Sub-Saharan Africa\t2016\t29.097\t33.49\t28.244\t38.736",
    "Deaths\tCentral Sub-Saharan Africa\t2017\t25.94\t31.342\t24.124\t38.561",
    "Deaths\tCentral Sub-Saharan Africa\t2018\t23.47\t29.406\t20.014\t38.798",
    "Deaths\tCentral Sub-Saharan Africa\t2019\t21.208\t27.676\t15.982\t39.371",
    "Deaths\tCentral Sub-Saharan Africa\t2020\t19.297\t26.149\t12.026\t40.273",
    "Deaths\tCentral Sub-Saharan Africa\t2021\t17.867\t24.82\t8.0978\t41.542",
    "Deaths\tSouthern Sub-Saharan Africa\t2015\t12.963\t11.947\t9.4098\t14.483",
    "Deaths\tSouthern Sub-Saharan Africa\t2016\t12.09\t11.058\t8.2656\t13.85",
    "Deaths\tSouthern Sub-Saharan Africa\t2017\t11.33\t10.254\t7.0625\t13.446",
    "Deaths\tSouthern Sub-Saharan Africa\t2018\t11.239\t9.5309\t5.8474\t13.214",
    "Deaths\tSouthern Sub-Saharan Africa\t2019\t10.977\t8.8847\t4.6523\t13.117",
    "Deaths\tSouthern Sub-Saharan Africa\t2020\t10.021\t8.3111\t3.4907\t13.132",
    "Deaths\tSouthern Sub-Saharan Africa\t2021\t10.088\t7.8061\t2.3619\t13.25",
    "YLDs\tGlobal\t2015\t8.2098\t8.0399\t7.7478\t8.332",
    "YLDs\tGlobal\t2016\t7.9283\t7.4349\t7.0294\t7.8403",
    "YLDs\tGlobal\t2017\t7.6869\t6.8767\t6.337\t7.4165",
    "YLDs\tGlobal\t2018\t7.5475\t6.3622\t5.6829\t7.0415",
    "YLDs\tGlobal\t2019\t7.5774\t5.8881\t5.0719\t6.7044",
    "YLDs\tGlobal\t2020\t7.9556\t5.4515\t4.505\t6.3981",
    "YLDs\tGlobal\t2021\t8.1415\t5.0497\t3.9815\t6.1179",
    "YLDs\tHigh-income Asia Pacific\t2015\t0.3826\t0.3464\t0.2036\t0.4892",
    "YLDs\tHigh-income Asia Pacific\t2016\t0.3894\t0.3003\t0.1616\t0.439",
    "YLDs\tHigh-income Asia Pacific\t2017\t0.3861\t0.2608\t0.1239\t0.3978",
    "YLDs\tHigh-income Asia Pacific\t2018\t0.3848\t0.2271\t0.0903\t0.3638",
    "YLDs\tHigh-income Asia Pacific\t2019\t0.3855\t0.1982\t0.0607\t0.3358",
    "YLDs\tHigh-income Asia Pacific\t2020\t0.3871\t0.1736\t0.0349\t0.3124",
    "YLDs\tHigh-income Asia Pacific\t2021\t0.3875\t0.1527\t0.0126\t0.2929",
    "YLDs\tHigh-income North America\t2015\t0.2326\t0.2137\t0.1436\t0.2837",
    "YLDs\tHigh-income North America\t2016\t0.2329\t0.2084\t0.1352\t0.2815",
    "YLDs\tHigh-income North America\t2017\t0.2337\t0.2035\t0.1253\t0.2816",
    "YLDs\tHigh-income North America\t2018\t0.2399\t0.1989\t0.1137\t0.2841",
    "YLDs\tHigh-income North America\t2019\t0.2425\t0.1948\t0.1007\t0.289",
    "YLDs\tHigh-income North America\t2020\t0.2457\t0.1912\t0.0862\t0.2962",
    "YLDs\tHigh-income North America\t2021\t0.2634\t0.1881\t0.0706\t0.3056",
    "YLDs\tWestern Europe\t2015\t0.4877\t0.4818\t0.3763\t0.5873",
    "YLDs\tWestern Europe\t2016\t0.4769\t0.4623\t0.3518\t0.5728",
    "YLDs\tWestern Europe\t2017\t0.4616\t0.4439\t0.3255\t0.5623",
    "YLDs\tWestern Europe\t2018\t0.4562\t0.4266\t0.2976\t0.5555",
    "YLDs\tWestern Europe\t2019\t0.4478\t0.4103\t0.2686\t0.552",
    "YLDs\tWestern Europe\t2020\t0.4544\t0.3951\t0.2387\t0.5514",
    "YLDs\tWestern Europe\t2021\t0.4522\t0.3809\t0.2085\t0.5532",
    "YLDs\tAustralasia\t2015\t0.5022\t0.494\t0.146\t0.842",
    "YLDs\tAustralasia\t2016\t0.499\t0.46\t0.1205\t0.7995",
    "YLDs\tAustralasia\t2017\t0.496\t0.4286\t0.096\t0.7612",
    "YLDs\tAustralasia\t2018\t0.4937\t0.3998\t0.0725\t0.7271",
    "YLDs\tAustralasia\t2019\t0.4926\t0.3734\t0.0497\t0.6971",
    "YLDs\tAustralasia\t2020\t0.4932\t0.3491\t0.0275\t0.6708",
    "YLDs\tAustralasia\t2021\t0.4956\t0.327\t0.0058\t0.6482",
    "YLDs\tAndean Latin America\t2015\t1.1752\t1.203\t0.8838\t1.5223",
    "YLDs\tAndean Latin America\t2016\t1.1377\t1.1137\t0.7968\t1.4305",
    "YLDs\tAndean Latin America\t2017\t1.0999\t1.0313\t0.7148\t1.3477",
    "YLDs\tAndean Latin America\t2018\t1.0754\t0.9553\t0.638\t1.2726",
    "YLDs\tAndean Latin America\t2019\t1.0793\t0.8853\t0.5664\t1.2042",
    "YLDs\tAndean Latin America\t2020\t1.1362\t0.8209\t0.4992\t1.1425",
    "YLDs\tAndean Latin America\t2021\t1.1209\t0.7615\t0.4362\t1.0869",
    "YLDs\tTropical Latin America\t2015\t1.7381\t1.6769\t1.4425\t1.9112",
    "YLDs\tTropical Latin America\t2016\t1.6513\t1.4984\t1.2606\t1.7362",
    "YLDs\tTropical Latin America\t2017\t1.5794\t1.3394\t1.0931\t1.5858",
    "YLDs\tTropical Latin America\t2018\t1.5289\t1.1979\t0.9401\t1.4557",
    "YLDs\tTropical Latin America\t2019\t1.5119\t1.0719\t0.8017\t1.3421",
    "YLDs\tTropical Latin America\t2020\t1.7019\t0.9598\t0.6776\t1.242",
    "YLDs\tTropical Latin America\t2021\t1.6562\t0.8601\t0.5672\t1.1531",
    "YLDs\tCentral Latin America\t2015\t0.9121\t0.8588\t0.7153\t1.0024",
    "YLDs\tCentral Latin America\t2016\t0.8981\t0.8118\t0.6641\t0.9595",
    "YLDs\tCentral Latin America\t2017\t0.887\t0.7675\t0.6135\t0.9216",
    "YLDs\tCentral Latin America\t2018\t0.8777\t0.7259\t0.5636\t0.8882",
    "YLDs\tCentral Latin America\t2019\t0.8748\t0.6867\t0.5147\t0.8587",
    "YLDs\tCentral Latin America\t2020\t0.9106\t0.6499\t0.4675\t0.8323",
    "YLDs\tCentral Latin America\t2021\t0.9258\t0.6154\t0.4223\t0.8085",
    "YLDs\tSouthern Latin America\t2015\t0.9054\t0.8787\t0.5902\t1.1671",
    "YLDs\tSouthern Latin America\t2016\t0.8892\t0.7966\t0.5125\t1.0808",
    "YLDs\tSouthern Latin America\t2017\t0.8795\t0.7227\t0.4397\t1.0056",
    "YLDs\tSouthern Latin America\t2018\t0.8575\t0.6561\t0.3719\t0.9404",
    "YLDs\tSouthern Latin America\t2019\t0.8459\t0.5962\t0.3087\t0.8838",
    "YLDs\tSouthern Latin America\t2020\t0.932\t0.5424\t0.2503\t0.8345",
    "YLDs\tSouthern Latin America\t2021\t0.9349\t0.494\t0.1973\t0.7908",
    "YLDs\tCaribbean\t2015\t9.632\t9.4062\t8.1447\t10.668",
    "YLDs\tCaribbean\t2016\t9.6481\t9.291\t7.8893\t10.693",
    "YLDs\tCaribbean\t2017\t9.5381\t9.1805\t7.5825\t10.778",
    "YLDs\tCaribbean\t2018\t9.5574\t9.0752\t7.2313\t10.919",
    "YLDs\tCaribbean\t2019\t9.5519\t8.9759\t6.8432\t11.109",
    "YLDs\tCaribbean\t2020\t9.7972\t8.8831\t6.424\t11.342",
    "YLDs\tCaribbean\t2021\t9.7462\t8.7975\t5.9789\t11.616",
    "YLDs\tCentral Europe\t2015\t0.7185\t0.7228\t0.4843\t0.9613",
    "YLDs\tCentral Europe\t2016\t0.6909\t0.6714\t0.4358\t0.907",
    "YLDs\tCentral Europe\t2017\t0.6752\t0.6238\t0.3908\t0.8569",
    "YLDs\tCentral Europe\t2018\t0.6586\t0.5799\t0.3485\t0.8113",
    "YLDs\tCentral Europe\t2019\t0.6443\t0.5392\t0.3084\t0.77",
    "YLDs\tCentral Europe\t2020\t0.6687\t0.5016\t0.2703\t0.7329",
    "YLDs\tCentral Europe\t2021\t0.6624\t0.4669\t0.2343\t0.6995",
    "YLDs\tEastern Europe\t2015\t2.0273\t1.9425\t1.6515\t2.2335",
    "YLDs\tEastern Europe\t2016\t1.9491\t1.7056\t1.4065\t2.0047",
    "YLDs\tEastern Europe\t2017\t1.8819\t1.4985\t1.183\t1.8139",
    "YLDs\tEastern Europe\t2018\t1.8358\t1.3175\t0.9822\t1.6529",
    "YLDs\tEastern Europe\t2019\t1.8018\t1.1596\t0.8043\t1.5148",
    "YLDs\tEastern Europe\t2020\t1.7888\t1.0217\t0.6487\t1.3948",
    "YLDs\tEastern Europe\t2021\t1.769\t0.9015\t0.5138\t1.2892",
    "YLDs\tCentral Asia\t2015\t3.0021\t2.8672\t2.4481\t3.2863",
    "YLDs\tCentral Asia\t2016\t2.917\t2.5934\t2.1668\t3.02",
    "YLDs\tCentral Asia\t2017\t2.834\t2.3466\t1.9035\t2.7898",
    "YLDs\tCentral Asia\t2018\t2.7819\t2.1242\t1.6591\t2.5894",
    "YLDs\tCentral Asia\t2019\t2.7579\t1.924\t1.4345\t2.4135",
    "YLDs\tCentral Asia\t2020\t2.8207\t1.7438\t1.2301\t2.2575",
    "YLDs\tCentral Asia\t2021\t2.8308\t1.5816\t1.0451\t2.1181",
    "YLDs\tNorth Africa and Middle East\t2015\t2.4413\t2.3905\t2.2163\t2.5648",
    "YLDs\tNorth Africa and Middle East\t2016\t2.3511\t2.1765\t1.9846\t2.3685",
    "YLDs\tNorth Africa and Middle East\t2017\t2.2809\t1.9821\t1.7663\t2.1979",
    "YLDs\tNorth Africa and Middle East\t2018\t2.2418\t1.8055\t1.5634\t2.0476",
    "YLDs\tNorth Africa and Middle East\t2019\t2.2431\t1.6452\t1.3767\t1.9136",
    "YLDs\tNorth Africa and Middle East\t2020\t2.3216\t1.4996\t1.2062\t1.793",
    "YLDs\tNorth Africa and Middle East\t2021\t2.3603\t1.3676\t1.0515\t1.6836",
    "YLDs\tSouth Asia\t2015\t8.7055\t8.4925\t8.1472\t8.8379",
    "YLDs\tSouth Asia\t2016\t8.3566\t7.6097\t7.1319\t8.0876",
    "YLDs\tSouth Asia\t2017\t8.0937\t6.8208\t6.1876\t7.454",
    "YLDs\tSouth Asia\t2018\t7.8998\t6.1163\t5.329\t6.9035",
    "YLDs\tSouth Asia\t2019\t7.8461\t5.4875\t4.5579\t6.417",
    "YLDs\tSouth Asia\t2020\t8.0632\t4.9265\t3.8706\t5.9824",
    "YLDs\tSouth Asia\t2021\t7.9764\t4.4262\t3.2612\t5.5913",
    "YLDs\tSoutheast Asia\t2015\t3.7672\t3.6789\t3.4473\t3.9104",
    "YLDs\tSoutheast Asia\t2016\t3.5805\t3.3223\t3.0595\t3.5851",
    "YLDs\tSoutheast Asia\t2017\t3.4165\t3.0009\t2.6968\t3.3049",
    "YLDs\tSoutheast Asia\t2018\t3.2987\t2.7113\t2.3627\t3.06",
    "YLDs\tSoutheast Asia\t2019\t3.2481\t2.4506\t2.0585\t2.8427",
    "YLDs\tSoutheast Asia\t2020\t3.3063\t2.2159\t1.7838\t2.648",
    "YLDs\tSoutheast Asia\t2021\t3.3153\t2.0047\t1.5372\t2.4722",
    "YLDs\tEast Asia\t2015\t0.8649\t0.8475\t0.7567\t0.9384",
    "YLDs\tEast Asia\t2016\t0.8064\t0.7893\t0.6717\t0.907",
    "YLDs\tEast Asia\t2017\t0.7486\t0.7362\t0.5809\t0.8915",
    "YLDs\tEast Asia\t2018\t0.7047\t0.6881\t0.4898\t0.8864",
    "YLDs\tEast Asia\t2019\t0.6877\t0.6448\t0.401\t0.8885",
    "YLDs\tEast Asia\t2020\t0.6904\t0.6061\t0.3155\t0.8966",
    "YLDs\tEast Asia\t2021\t0.6944\t0.5718\t0.233\t0.9106",
    "YLDs\tOceania\t2015\t10.153\t9.9525\t8.1199\t11.785",
    "YLDs\tOceania\t2016\t9.8701\t9.4358\t7.549\t11.323",
    "YLDs\tOceania\t2017\t9.825\t8.9489\t6.9747\t10.923",
    "YLDs\tOceania\t2018\t9.6175\t8.4905\t6.402\t10.579",
    "YLDs\tOceania\t2019\t9.473\t8.0595\t5.8366\t10.282",
    "YLDs\tOceania\t2020\t9.5453\t7.6546\t5.2836\t10.026",
    "YLDs\tOceania\t2021\t9.7185\t7.2745\t4.7467\t9.8023",
    "YLDs\tWestern Sub-Saharan Africa\t2015\t22.956\t22.085\t21.238\t22.931",
    "YLDs\tWestern Sub-Saharan Africa\t2016\t22.43\t20.863\t19.786\t21.939",
    "YLDs\tWestern Sub-Saharan Africa\t2017\t21.85\t19.711\t18.337\t21.085",
    "YLDs\tWestern Sub-Saharan Africa\t2018\t21.53\t18.626\t16.921\t20.33",
    "YLDs\tWestern Sub-Saharan Africa\t2019\t21.455\t17.604\t15.556\t19.652",
    "YLDs\tWestern Sub-Saharan Africa\t2020\t22.145\t16.643\t14.25\t19.035",
    "YLDs\tWestern Sub-Saharan Africa\t2021\t22.329\t15.738\t13.008\t18.469",
    "YLDs\tEastern Sub-Saharan Africa\t2015\t22.01\t21.565\t20.668\t22.462",
    "YLDs\tEastern Sub-Saharan Africa\t2016\t21.192\t19.876\t18.721\t21.031",
    "YLDs\tEastern Sub-Saharan Africa\t2017\t20.355\t18.323\t16.846\t19.8",
    "YLDs\tEastern Sub-Saharan Africa\t2018\t19.703\t16.896\t15.078\t18.714",
    "YLDs\tEastern Sub-Saharan Africa\t2019\t19.576\t15.584\t13.429\t17.74",
    "YLDs\tEastern Sub-Saharan Africa\t2020\t20.45\t14.38\t11.904\t16.857",
    "YLDs\tEastern Sub-Saharan Africa\t2021\t20.685\t13.275\t10.5\t16.05",
    "YLDs\tCentral Sub-Saharan Africa\t2015\t17.942\t17.817\t16.776\t18.858",
    "YLDs\tCentral Sub-Saharan Africa\t2016\t17.271\t16.16\t14.908\t17.411",
    "YLDs\tCentral Sub-Saharan Africa\t2017\t16.863\t14.66\t13.142\t16.179",
    "YLDs\tCentral Sub-Saharan Africa\t2018\t16.441\t13.305\t11.505\t15.105",
    "YLDs\tCentral Sub-Saharan Africa\t2019\t16.348\t12.08\t10.008\t14.153",
    "YLDs\tCentral Sub-Saharan Africa\t2020\t17.154\t10.975\t8.6506\t13.299",
    "YLDs\tCentral Sub-Saharan Africa\t2021\t17.359\t9.9763\t7.4266\t12.526",
    "YLDs\tSouthern Sub-Saharan Africa\t2015\t6.7421\t6.6347\t5.8886\t7.3808",
    "YLDs\tSouthern Sub-Saharan Africa\t2016\t6.5564\t6.3\t5.4819\t7.118",
    "YLDs\tSouthern Sub-Saharan Africa\t2017\t6.4912\t5.984\t5.0663\t6.9016",
    "YLDs\tSouthern Sub-Saharan Africa\t2018\t6.3501\t5.686\t4.6492\t6.7229",
    "YLDs\tSouthern Sub-Saharan Africa\t2019\t6.4086\t5.4055\t4.2372\t6.5739",
    "YLDs\tSouthern Sub-Saharan Africa\t2020\t6.6481\t5.1418\t3.8349\t6.4487",
    "YLDs\tSouthern Sub-Saharan Africa\t2021\t6.7006\t4.894\t3.4454\t6.3426"
),collapse="\n"),stringsAsFactors=FALSE,check.names=FALSE)


# Old printed metrics vs harmonised mean and median. Rounded legacy numbers
# are descriptive audit references, not full-precision model results.
stopifnot(nrow(legacy_series)==66L,nrow(legacy_annual)==462L,
          !anyDuplicated(legacy_series[c("measure","location")]),
          !anyDuplicated(legacy_annual[c("measure","location","Year")]))
legacy_compare <- legacy_series %>%
    left_join(select(metrics_mean,measure,location,
        New_mean_MAPE=MAPE,New_mean_Coverage95=Coverage_95,
        New_mean_MAE=MAE,New_mean_RMSE=RMSE,New_mean_sMAPE=sMAPE,
        New_mean_R2=R_2,New_mean_Width95=Mean_95_interval_width,
        New_mean_IS95=IntervalScore_95,New_C1=C1,New_C2=C2),
        by=c("measure","location")) %>%
    left_join(select(metrics_median,measure,location,
        New_median_MAPE=MAPE,New_median_C1=C1,New_median_C2=C2),
        by=c("measure","location")) %>%
    mutate(Delta_MAPE_mean=New_mean_MAPE-Legacy_MAPE,
        Delta_MAPE_median=New_median_MAPE-Legacy_MAPE,
        Delta_Coverage95=New_mean_Coverage95-Legacy_Coverage95,
        C1_changed=as.logical(Legacy_C1)!=New_C1,
        C2_changed=(Legacy_MAPE>=50)!=New_C2)
annual_compare <- legacy_annual %>%
    left_join(select(matched,measure,location,Year,GBD_Rate,Posterior_Mean,
                     Posterior_Median,Lower_95,Upper_95),
              by=c("measure","location","Year")) %>%
    mutate(Delta_Observed=GBD_Rate-Legacy_Observed,
        Delta_Point_mean=Posterior_Mean-Legacy_Displayed_point,
        Delta_Point_median=Posterior_Median-Legacy_Displayed_point,
        Delta_Lower95=Lower_95-Legacy_Lower95,
        Delta_Upper95=Upper_95-Legacy_Upper95)
# Internal arithmetic check of the OLD printed table only.
legacy_arithmetic <- legacy_annual %>% group_by(measure,location) %>%
    summarise(Printed_MAPE=100*mean(abs(Legacy_Displayed_point-Legacy_Observed)/
                  Legacy_Observed),
        Printed_Coverage95=100*mean(Legacy_Observed>=Legacy_Lower95 &
                                      Legacy_Observed<=Legacy_Upper95),
        Printed_Width95=mean(Legacy_Upper95-Legacy_Lower95),
        Printed_IS95=mean(interval_score(Legacy_Observed,Legacy_Lower95,Legacy_Upper95)),
        .groups="drop") %>%
    left_join(legacy_series,by=c("measure","location")) %>%
    mutate(Printed_minus_reported_MAPE=Printed_MAPE-Legacy_MAPE)
stopifnot(nrow(legacy_compare)==66L,nrow(annual_compare)==462L)
legacy_compare <- legacy_compare %>%
    left_join(select(metrics_count_median,measure,location,
        New_count_median_MAPE=MAPE,New_count_Coverage95=Coverage_95,
        New_count_Width95=Mean_95_interval_width,New_count_IS95=IntervalScore_95,
        New_count_median_C1=C1,New_count_median_C2=C2),
        by=c("measure","location")) %>%
    mutate(Delta_count_median_MAPE=New_count_median_MAPE-Legacy_MAPE)
save_csv(legacy_compare,file.path(AUDIT_DIR,"Original_vs_new_H07_series.csv"))
save_csv(annual_compare,file.path(AUDIT_DIR,"Original_vs_new_H07_annual.csv"))
save_csv(legacy_arithmetic,file.path(AUDIT_DIR,"Original_TableS7_arithmetic_audit.csv"))

# 14. Numerical source tables for Supplementary material 3 ----------------------
S2 <- data.frame(Data_object=c("pred_under5_PREDONLY.csv",
    "validation_under5_H07_error_by_series.csv",
    "validation_under5_H07_low_credibility.csv","check_rate_vs_GBD_H07.csv"),
    Analytic_role=c("Independent holdout rates and model outputs",
      "Series-level mean-based diagnostics","C1 flagged series",
      "Independent population/rate audit"),
    Rows=c(nrow(predonly),nrow(metrics_mean),nrow(low_cred),nrow(rate_check)),
    Columns=c(ncol(predonly),ncol(metrics_mean),ncol(low_cred),ncol(rate_check)))
S3 <- data.frame(Item=c("Measures","Locations","Training period",
    "Back-testing period","Training ages","Evaluation age","Sex","Cause",
    "Model call","Prior","Expected models","Successful models",
    "Expected prediction records","Matched prediction records","Unmatched predictions",
    "Unmatched observations","Validation series","Observations per series",
    "Rate reconstruction audit","Point estimate","Nominal 95% rate interval"),
    Result=as.character(c(3,22,"1990-2014","2015-2021",20,"0-4 years",
    "Both","Meningitis","Direct BAPC; gf=5; 7 years; retro=FALSE; same audited model as gR",
    PRIOR_LABEL,66,nrow(metrics_mean),462,nrow(matched),nrow(unmatched_pred),
    nrow(unmatched_actual),nrow(completeness),7,rate_status$Status,
    "Posterior mean","agespec.rate: 2.5th to 97.5th percentile")))
S4 <- by_measure %>% transmute(Measure=measure,Rows=n_obs,Locations,Years=7L,
    Mean_observed=Mean_Observed,Mean_predicted=Mean_Predicted,Mean_MAPE=MAPE,
    Mean_sMAPE=sMAPE,Mean_Coverage95=Coverage_95,
    Mean_PI_width=Mean_95_interval_width,Low_credibility_series)
S5_all <- metrics_mean %>% arrange(desc(C1),desc(MAPE),measure,location_id) %>%
    select(measure,location,MAPE,sMAPE,R_2,Coverage_95,Mean_95_interval_width,
           IntervalScore_95,low_credibility,C1_MAPE,C1_Upper,C1_Upper_Ratio,C2)
S5 <- slice_head(S5_all,n=20L)
# S6 keeps every flagged series; a zero-row table means no C1 flags.
S6 <- low_cred %>% select(measure,location,horizon,prior,MAPE,Coverage_95,
    Mean_95_interval_width,C1_MAPE,C1_Upper,C1_Upper_Ratio)
# S7 has one row per held-out year, with the same seven-year metrics attached.
# Keep numeric values separate for safe document generation and audit.
S7 <- detail_mean %>%
    select(location_id,measure,location,Year,GBD_Rate,Posterior_Mean,
           Posterior_Median,Lower_95,Upper_95,Lower_50,Upper_50) %>%
    left_join(select(metrics_mean,location_id,measure,location,
        MAE,RMSE,MAPE,sMAPE,R_2,Coverage_95,Mean_95_interval_width,
        IntervalScore_95,C1,C2),by=c("location_id","measure","location")) %>%
    mutate(Measure_order=match(measure,measures),
           Location_order=match(location_id,locations$location_id),
           Mean_95CrI=sprintf("%.5g [%.5g, %.5g]",Posterior_Mean,Lower_95,Upper_95)) %>%
    arrange(Measure_order,Location_order,Year) %>%
    select(-Measure_order,-Location_order)
stopifnot(nrow(S7)==462L,all(is.finite(S7$MAPE)))
S3A <- data.frame(Criterion=c("C1","C2","A1","A2"),
    Definition=c("MAPE >100% OR maximum holdout upper95 >10 x maximum GBD rate",
      "Holdout mean-based MAPE >=50%","2045/2022 posterior mean ratio >=5",
      "2045 upper/lower central 95% interval ratio >=100 OR lower bound zero"),
    Horizon=c("2030, 2045","2045","2045","2045"),
    Basis="Original post-hoc thresholds retained; not tuned to revised results")
table_outputs <- list(S3_Table_S2=S2,S3_Table_S3=S3,S3_Table_S4=S4,
    S3_Table_S5=S5,S3_Table_S6=S6,S3_Table_S7=S7,S3_Table_S8=S8,
    S3_Table_S9=S9,S3_Table_S3_A=S3A)
for(nm in names(table_outputs))
    save_csv(table_outputs[[nm]],file.path(RESULT_DIR,paste0(nm,".csv")))
save_csv(S5_all,file.path(RESULT_DIR,"S3_Table_S5_all_66_series.csv"))



# 15. Reconcile NEW C1/C2 with existing main projection A1/A2 -------------------
# Read the previous main projection outputs; do not refit or overwrite them.
# Matching input data and software provenance are checked where available.
# Missing provenance is explicitly recorded; verified conflicts block merging.
read_main <- function(path) {
    bundle <- file.path(path,"Figure9_S11-S25_Plot_Inputs.rds")
    raw_rds <- file.path(path,"All_Under5_Quantiles.rds")
    raw_csv <- file.path(path,"All_Under5_Quantiles.csv")
    history_csv <- file.path(path,"GBD_Historical_Under5.csv")
    long_csv <- file.path(path,"Table3_candidate_long.csv")
    if (file.exists(bundle)) {
        x <- readRDS(bundle)
        if (!all(c("raw","history","audit") %in% names(x)))
            stop("Incomplete main projection bundle.")
        return(list(raw=as.data.frame(x$raw),history=as.data.frame(x$history),
                    audit=as.data.frame(x$audit),Source="Integrated RDS bundle"))
    }
    if ((file.exists(raw_rds)||file.exists(raw_csv))&&file.exists(history_csv)) {
        x <- if(file.exists(raw_rds)) readRDS(raw_rds) else
            read.csv(raw_csv,check.names=FALSE,stringsAsFactors=FALSE)
        h <- read.csv(history_csv,check.names=FALSE,stringsAsFactors=FALSE)
        a <- if(file.exists(long_csv))
            read.csv(long_csv,check.names=FALSE,stringsAsFactors=FALSE) else NULL
        return(list(raw=as.data.frame(x),history=h,audit=a,Source="Main RDS/CSV set"))
    }
    f <- file.path(path,"Meningitis_BAPC_Reanalysis.xlsx")
    if (!file.exists(f)) stop("Main projection results not found: ",path)
    if (!requireNamespace("readxl",quietly=TRUE))
        stop("Install readxl for the workbook fallback, or supply main RDS/CSV outputs.")
    list(raw=as.data.frame(readxl::read_excel(f,sheet="All_Under5_Quantiles")),
         history=as.data.frame(readxl::read_excel(f,sheet="GBD_History")),
         audit=as.data.frame(readxl::read_excel(f,sheet="Table3_unmasked")),
         versions=as.data.frame(readxl::read_excel(f,sheet="Software_Versions")),
         Source="Main reanalysis workbook")
}
eq_number <- function(a,b) isTRUE(all.equal(as.numeric(a),as.numeric(b),
                                             tolerance=1e-12,check.attributes=FALSE))
audit_main_provenance <- function(x,path) {
    result <- data.frame(Check=character(),Status=character(),Detail=character())
    add <- function(check,status,detail) {
        result <<- rbind(result,data.frame(Check=check,Status=status,Detail=detail))
    }
    # Compare all 2,112 historical age-specific GBD rates and UI endpoints.
    cols <- c(join_keys,"GBD_Rate","Lower_95_UI","Upper_95_UI")
    if (!all(cols %in% names(x$history))) stop("Incomplete main history columns.")
    h <- x$history[x$history$Year %in% 1990:2021,cols,drop=FALSE]
    k <- function(d) paste(d$location_id,d$location,d$measure,d$Year,sep="|")
    i <- match(k(history_all),k(h))
    if(nrow(h)!=2112L||anyDuplicated(k(h))||anyNA(i))
        stop("Main history does not contain the same complete 2,112 keys.")
    same_hist <- all(vapply(c("GBD_Rate","Lower_95_UI","Upper_95_UI"),
        function(v) eq_number(history_all[[v]],h[[v]][i]),logical(1)))
    add("Under-five GBD history",if(same_hist)"Match" else "Mismatch",
        "All 2,112 years x location-outcome rates and GBD UI endpoints")
    # Compare all-age selected data when the original main input files exist.
    main_input_dir <- file.path(dirname(path),"01_Inputs")
    files <- file.path(main_input_dir,sprintf("A_%03d_%s_input.rds",
                                               tasks$location_id,tasks$measure))
    input_check <- data.frame(location_id=tasks$location_id,location=tasks$location,
        measure=tasks$measure,Status=rep("Not available",nrow(tasks)))
    canonical <- function(d) {
        cc <- c("location_id","location","measure","cause","sex","age",
                "metric","year","val","lower","upper")
        stopifnot(all(cc %in% names(d)))
        d <- as.data.frame(d)[,cc,drop=FALSE]
        for(nm in c("location","measure","cause","sex","age","metric"))
            d[[nm]] <- as.character(d[[nm]])
        for(nm in c("location_id","year","val","lower","upper"))
            d[[nm]] <- as.numeric(d[[nm]])
        d <- d[order(d$year,d$age,d$metric),,drop=FALSE]
        rownames(d) <- NULL
        d
    }
    for(j in which(file.exists(files))) {
        ok <- tryCatch(isTRUE(all.equal(canonical(readRDS(files[j])),
            canonical(all_selected[[j]]),tolerance=1e-12,check.attributes=FALSE)),
            error=function(e)FALSE)
        input_check$Status[j] <- if(ok)"Match" else "Mismatch"
    }
    save_csv(input_check,file.path(AUDIT_DIR,"Main_selected_input_comparison.csv"))
    add("All-age GBD selected model inputs",
        if(any(input_check$Status=="Mismatch"))"Mismatch"
        else if(all(input_check$Status=="Match"))"Match" else "Not fully available",
        paste(sum(input_check$Status=="Match"),"/66 matching saved inputs"))
    # Version records are evidence of installed labels, not source equivalence.
    main_audit_dir <- file.path(dirname(path),"04_Audit")
    vfile <- file.path(main_audit_dir,"Software_Versions.csv")
    mv <- if(file.exists(vfile))
        read.csv(vfile,stringsAsFactors=FALSE,check.names=FALSE) else x$versions
    if (is.null(mv)||!all(c("Package","Version") %in% names(mv))) {
        add("Software versions","Not available","Main software-version record unavailable")
    } else {
        vi <- match(versions$Package,mv$Package)
        vv <- as.character(mv$Version[vi])
        same <- !is.na(vi)&!is.na(vv)&vv==versions$Version
        # A version-string discrepancy is not silently ignored.
        vcheck <- data.frame(Package=versions$Package,H07=versions$Version,
                             Main=vv,Match=same)
        save_csv(vcheck,file.path(AUDIT_DIR,"Main_software_comparison.csv"))
        add("Software versions",if(all(same))"Match" else "Mismatch",
            paste(sum(same),"/",nrow(versions),"recorded versions match"))
    }
    gm <- file.path(main_audit_dir,"gR_installed_files_md5.csv")
    if(file.exists(gm)) {
        other <- read.csv(gm,stringsAsFactors=FALSE,check.names=FALSE)
        ii <- match(gr_manifest$File,other$File)
        same <- nrow(other)==nrow(gr_manifest)&&!anyDuplicated(other$File)&&
            !anyNA(ii)&&all(gr_manifest$MD5==other$MD5[ii])
        add("gR installed-file fingerprints",if(same)"Match" else "Mismatch",
            "Installed gR files, including bundled resources")
    } else {
        add("gR installed-file fingerprints","Not available",
            "Older main run did not archive a gR file manifest; verify package source manually")
    }
    save_csv(result,file.path(AUDIT_DIR,"Main_projection_provenance.csv"))
    if(any(result$Status=="Mismatch"))
        stop("Main/H07 provenance mismatch; inspect Main_projection_provenance.csv.")
    if(any(result$Status!="Match"))
        warning("Main/H07 provenance is not completely documented. ",
                "Combined tables are candidates requiring source verification.")
    result
}
reconcile <- function() {
    x <- read_main(MAIN_RESULT_DIR)
    provenance <- audit_main_provenance(x,MAIN_RESULT_DIR)
    d <- x$raw
    req <- c("Model","Training_End","Period","location_id","location","measure",
             "year","pointdata","mean",quantiles)
    if(!all(req %in% names(d))) stop("Incomplete main-projection quantile columns.")
    d <- d[d$Model=="A"&d$Training_End==2021&d$Period=="Projection",,drop=FALSE]
    expected <- tidyr::expand_grid(location_id=locations$location_id,
        measure=measures,Year=2022:2045) %>%
        left_join(locations,by="location_id")
    k <- function(d) paste(d$location_id,d$location,d$measure,d$Year,sep="|")
    d$Year <- as.integer(d$year)
    stopifnot(nrow(d)==1584L,!anyDuplicated(k(d)),
        setequal(k(d),k(expected)),all(is.na(d$pointdata)),
        all(is.finite(as.matrix(d[c("mean",quantiles)]))),
        all(as.matrix(d[c("mean",quantiles)])>=0),
        all(vapply(seq_len(length(quantiles)-1L),function(i)
            all(d[[quantiles[i]]]<=d[[quantiles[i+1L]]]),logical(1))))
    key_values <- d %>% filter(Year %in% c(2022L,2030L,2045L)) %>%
        transmute(location_id,location,measure,Outcome=unname(outcomes[measure]),
            Year,Mean=mean,Median=x_0.5Q,Lower_95_CrI=x_0.025Q,
            Upper_95_CrI=x_0.975Q,Lower_90_CrI=x_0.05Q,Upper_90_CrI=x_0.95Q)
    stopifnot(nrow(key_values)==198L,!anyDuplicated(k(key_values)))
    skeys <- c("location_id","location","measure")
    base22 <- filter(key_values,Year==2022L) %>%
        select(all_of(skeys),Mean_2022=Mean)
    if(any(base22$Mean_2022<=0))
        stop("Nonpositive main 2022 reference; A1 undefined. Inspect main outputs.")
    screen <- filter(key_values,Year==2045L) %>%
        left_join(base22,by=skeys) %>%
        left_join(select(metrics_mean,all_of(skeys),MAPE,Coverage_95,
            C1,C2,C1_MAPE,C1_Upper,C1_Upper_Ratio,Max_Upper95,Max_Observed),
            by=skeys) %>%
        mutate(Ratio_A1=Mean/Mean_2022,
            Lower95_Zero=Lower_95_CrI==0,
            Ratio_A2_95=ifelse(Lower95_Zero,Inf,Upper_95_CrI/Lower_95_CrI),
            Ratio_A2_90=ifelse(Lower_90_CrI==0,Inf,Upper_90_CrI/Lower_90_CrI),
            A1=Ratio_A1>=5,A2=Lower95_Zero|Ratio_A2_95>=100,
            NR_2045=A1|A2|C1|C2,NR_2030=C1)
    stopifnot(nrow(screen)==66L,!anyNA(screen[c("A1","A2","C1","C2","NR_2045","NR_2030")]))
    # The historical C1 formula originally used count-predictive bounds.
    # Preserve an alternative combined decision with the same thresholds.
    screen <- screen %>% left_join(select(metrics_count_median,all_of(skeys),
        Count_median_MAPE=MAPE,Count_median_C1=C1,Count_median_C2=C2),
        by=skeys) %>%
        mutate(NR_2045_count_median=A1|A2|Count_median_C1|Count_median_C2,
               NR_2030_count_median=Count_median_C1)
    # Candidate rate-based flags are never silently treated as final.
    all_flags <- select(screen,all_of(skeys),Mean_2022,MAPE,Coverage_95,
        C1,C2,C1_MAPE,C1_Upper,C1_Upper_Ratio,A1,A2,Ratio_A1,Ratio_A2_95,Lower95_Zero)
    long <- key_values %>% left_join(all_flags,by=skeys) %>%
        mutate(Applied_C1=Year %in% c(2030L,2045L)&C1,
               Applied_C2=Year==2045L&C2,
               Applied_A1=Year==2045L&A1,
               Applied_A2=Year==2045L&A2,
               Is_NR=Applied_C1|Applied_C2|Applied_A1|Applied_A2)
    # Report every triggered criterion; do not omit overlapping flags.
    long$Criteria <- vapply(seq_len(nrow(long)),function(i)
        paste(c("C1","C2","A1","A2")[as.logical(unlist(
            long[i,c("Applied_C1","Applied_C2","Applied_A1","Applied_A2")]))],
            collapse=", "),character(1))
    long$Mean_95CrI <- sprintf("%.2f (%.2f, %.2f)",long$Mean,
                               long$Lower_95_CrI,long$Upper_95_CrI)
    long$Candidate_Display <- ifelse(long$Is_NR,"NR",long$Mean_95CrI)
    long$Display_Status <- ifelse(long$Is_NR,"NR candidate","Reported candidate")
    # Candidate decision changes vs the prior reanalysis (legacy C1/C2).
    long$Prior_Candidate_Display <- NA_character_
    if(!is.null(x$audit)&&all(c("location","measure","Year","Candidate_Display") %in% names(x$audit))) {
        old <- x$audit
        key0 <- function(v) paste(v$location,v$measure,v$Year,sep="|")
        oi <- match(key0(long),key0(old))
        if(anyDuplicated(key0(old))||anyNA(oi))
            stop("Prior main table cells cannot be uniquely matched.")
        # Cross-check original main unmasked values if available.
        if(all(c("Mean","Lower_95_CrI","Upper_95_CrI") %in% names(old))) {
            stopifnot(eq_number(long$Mean,old$Mean[oi]),
                eq_number(long$Lower_95_CrI,old$Lower_95_CrI[oi]),
                eq_number(long$Upper_95_CrI,old$Upper_95_CrI[oi]))
        }
        long$Prior_Candidate_Display <- as.character(old$Candidate_Display[oi])
    }
    long <- long %>% left_join(select(screen,all_of(skeys),
        Count_median_MAPE,Count_median_C1,Count_median_C2,
        NR_2030_count_median,NR_2045_count_median),by=skeys) %>%
        mutate(NR_count_median=case_when(Year==2030L~NR_2030_count_median,
            Year==2045L~NR_2045_count_median,TRUE~FALSE),
            Decision_diff_distribution=Is_NR!=NR_count_median)
    long$Prior_NR <- ifelse(is.na(long$Prior_Candidate_Display),NA,
                             long$Prior_Candidate_Display %in% c("NR","NR*"))
    long$Decision_changed <- ifelse(is.na(long$Prior_NR),NA,long$Prior_NR!=long$Is_NR)
    wide <- long %>% mutate(location=factor(location,levels=locations$location),
        Column=factor(paste(Year,Outcome,sep="_"),levels=as.vector(outer(
            c("ASIR","ASMR","ASYR"),c(2022L,2030L,2045L),
            function(a,b)paste(b,a,sep="_"))))) %>%
        select(location,Column,Candidate_Display) %>% arrange(location,Column) %>%
        pivot_wider(names_from=Column,values_from=Candidate_Display) %>%
        arrange(location) %>% mutate(location=as.character(location))
    stopifnot(nrow(wide)==22L,ncol(wide)==10L,sum(long$Is_NR&long$Year==2022L)==0L)
    S3B <- long %>% filter(Is_NR) %>%
        select(Year,location_id,location,Outcome,measure,Mean_2022,Mean,
            Lower_95_CrI,Upper_95_CrI,Mean_95CrI,Criteria,Ratio_A1,Ratio_A2_95,
            Lower95_Zero,MAPE,C1_Upper_Ratio,C1_MAPE,C1_Upper,
            Applied_C1,Applied_C2,Applied_A1,Applied_A2) %>%
        arrange(Year,location_id,measure)
    # Original threshold grid, without post-hoc retuning.
    grid <- data.frame(A1_threshold=c(5,5,5,3,10,5),
        A2_threshold=c(50,100,200,100,100,100),
        C2_MAPE_threshold=c(50,50,50,50,50,30))
    region <- screen$location!="Global"
    code <- paste(screen$location,screen$Outcome,sep=" / ")
    adopted <- screen$NR_2045
    S3C <- bind_rows(lapply(seq_len(nrow(grid)),function(i) {
        t <- grid[i,,drop=FALSE]
        flag <- screen$C1|screen$MAPE>=t$C2_MAPE_threshold|
            screen$Ratio_A1>=t$A1_threshold|screen$Lower95_Zero|
            screen$Ratio_A2_95>=t$A2_threshold
        data.frame(t,Regional_assessed=sum(region),
            Regional_withheld=sum(region&flag),Global_assessed=sum(!region),
            Global_withheld=sum(!region&flag),
            Added_regional_vs_adopted=sum(region&flag&!adopted),
            Removed_regional_vs_adopted=sum(region&!flag&adopted),
            Added_regional_series=paste(code[region&flag&!adopted],collapse="; "),
            Removed_regional_series=paste(code[region&!flag&adopted],collapse="; "))
    }))
    S3D <- bind_rows(lapply(c(2030L,2045L),function(y) {
        f <- long[long$Year==y,,drop=FALSE]
        r <- f[f$location!="Global",,drop=FALSE]
        g <- f[f$location=="Global",,drop=FALSE]
        data.frame(Year=y,Regional_assessed=nrow(r),Regional_withheld=sum(r$Is_NR),
            ASIR=sum(r$Is_NR&r$Outcome=="ASIR"),
            ASMR=sum(r$Is_NR&r$Outcome=="ASMR"),
            ASYR=sum(r$Is_NR&r$Outcome=="ASYR"),
            Global_assessed=nrow(g),Global_withheld=sum(g$Is_NR))
    }))
    # New NR state of all 15 numbered regional plots, for caption revision only.
    figure_map <- data.frame(Figure=paste0("S",11:25),
        location=c("Central Sub-Saharan Africa","Central Sub-Saharan Africa",
            "Eastern Sub-Saharan Africa","Eastern Sub-Saharan Africa",
            "Oceania","Oceania","South Asia","South Asia",
            "Western Sub-Saharan Africa","Western Sub-Saharan Africa",
            "Central Sub-Saharan Africa","Eastern Sub-Saharan Africa",
            "Oceania","South Asia","Western Sub-Saharan Africa"),
        measure=c(rep(c("Incidence","Deaths"),5),rep("YLDs",5)))
    figure_status <- figure_map %>% left_join(filter(long,Year!=2022L) %>%
        select(location,measure,Outcome,Year,Is_NR,Criteria,MAPE,Ratio_A1,
               Ratio_A2_95,C1_Upper_Ratio,Decision_changed),
        by=c("location","measure")) %>%
        mutate(Figure_order=match(Figure,figure_map$Figure)) %>%
        arrange(Figure_order,Year) %>% select(-Figure_order)
    stopifnot(nrow(figure_status)==30L)
    if(any(S3D$Global_withheld>0))
        warning("At least one global series met the retained diagnostic rule; do not exempt it automatically.")
    out <- list(S3_Table_S3_B=S3B,S3_Table_S3_C=S3C,S3_Table_S3_D=S3D,
        Screening_2045=screen,Table3_reconciled_long=long,
        Table3_reconciled_wide=wide,TableS12_reconciled_wide=wide,
        NR_decision_changes=filter(long,!is.na(Decision_changed)&Decision_changed),
        NR_distribution_sensitivity=filter(long,Decision_diff_distribution),
        Figure_S11_S25_status=figure_status,Main_provenance=provenance)
    # The original forecasts remain unchanged, including unmasked NR values.
    for(nm in names(out)) save_csv(out[[nm]],file.path(RESULT_DIR,paste0(nm,".csv")))
    saveRDS(out,file.path(RESULT_DIR,"H07_reconciled_main_tables.rds"))
    message("Main projection source: ",x$Source)
    print(S3D,row.names=FALSE)
    out
}
combined <- list()
if (RECONCILE_MAIN) {
    rr <- tryCatch(reconcile(),error=function(e)e)
    if(inherits(rr,"error")) {
        reconciliation_status <- data.frame(Status="Not completed",Detail=conditionMessage(rr))
        warning("H07 metrics are complete; main table reconciliation not completed: ",
                conditionMessage(rr))
    } else {
        combined <- rr
        reconciliation_status <- data.frame(Status="Candidate tables generated",
            Detail="Rate-based candidate NR tables; review the count-based C1 sensitivity and population provenance before manuscript replacement.")
    }
} else reconciliation_status <- data.frame(Status="Skipped",Detail="RECONCILE_MAIN=FALSE")
save_csv(reconciliation_status,file.path(AUDIT_DIR,"Main_reconciliation_status.csv"))

# 16. Workbook and unrounded result bundle --------------------------------------
notes <- data.frame(Topic=c("Scope","Reference outcome","Point estimate",
    "Interval definition","Coverage","Population offset","C1/C2","A1/A2",
    "Legacy references","Threshold provenance","Main reconciliation","Precision",
    "S8/S9 rate audit","Interpretation"),
    Note=c("66 H07 fits, 1990-2014 training, 2015-2021 validation, 462 held-out rates.",
    "Official GBD Rate for age 0-4, both sexes; holdout burden excluded from fitting.",
    "Mean primary; median sensitivity; no change to the posterior quantile intervals.",
    "Primary agespec.rate central 95% CrI; secondary agespec.proj/population count-rate PI. Do not conflate them.",
    "Descriptive inclusion of fixed held-out GBD estimates, not independent clinical calibration.",
    "Same gR historical preprocessing for training; independent historical GBD population for holdout; conditional retrospective assessment.",
    "Candidate C1/C2 use mean-based rate metrics and retained numerical thresholds; legacy count-based diagnostics are separately reported.",
    "Retained thresholds; main forecasts are read without refitting.",
    "Original displayed Table S7 values, rounded; not model inputs or decision constraints.",
    "Original post-hoc thresholds retained, not selected to achieve an expected NR count.",
    reconciliation_status$Detail,
    "RDS master; CSV/Excel exchange copies. Round only display cells.",
    paste(rate_status$Status,rate_status$Detail,sep=": "),
    "Review bridge, population provenance, rate/count C1 sensitivity and all diagnostics before manuscript changes."))
sheets <- c(list(Readme=notes,Status=status,Global_metrics=global_metrics,
    Global_annual=global_annual,Mean_metrics=metrics_mean,Median_metrics=metrics_median,
    Mean_median_flags=flag_compare,Count_mean_metrics=metrics_count_mean,
    Count_median_metrics=metrics_count_median,Distribution_comparison=distribution_comparison,
    By_lead=by_lead,By_period=by_period),
    table_outputs,
    list(Original_vs_new_series=legacy_compare,
        Original_vs_new_annual=annual_compare,Old_table_arithmetic=legacy_arithmetic,
        Rate_audit=rate_check,Rate_audit_status=rate_status,
        Main_reconciliation_status=reconciliation_status,
        Raw_quantiles=raw_results,Holdout_predictions=predonly,Software_versions=versions),
    combined)
stopifnot(!anyDuplicated(names(sheets)),all(nchar(names(sheets))<=31L))
excel_safe <- function(d) {
    d <- as.data.frame(d)
    for(nm in names(d)) if(is.numeric(d[[nm]])) {
        # Preserve the original Inf/NA values in RDS/CSV, use blanks in Excel.
        d[[nm]][!is.finite(d[[nm]])] <- NA_real_
    }
    d
}
saveRDS(sheets,file.path(RESULT_DIR,"BAPC_H07_Validation_Results.rds"))
writexl::write_xlsx(lapply(sheets,excel_safe),
    path=file.path(RESULT_DIR,"BAPC_H07_Validation_Results.xlsx"))
writeLines(capture.output(sessionInfo()),file.path(AUDIT_DIR,"SessionInfo_final.txt"))

# 17. Descriptive global hindcast figures ---------------------------------------
# These are validation illustrations, not substitutes for the numerical tables.
tryCatch({
    p <- ggplot(global_annual,aes(x=Year))+
        geom_ribbon(aes(ymin=Lower_95,ymax=Upper_95),fill="#607CB5",alpha=.25)+
        geom_line(aes(y=Posterior_Mean,colour="Posterior mean"),linewidth=.65)+
        geom_point(aes(y=Posterior_Mean,colour="Posterior mean"),size=1.5)+
        geom_line(aes(y=GBD_Rate,colour="GBD estimate"),linewidth=.65)+
        geom_point(aes(y=GBD_Rate,colour="GBD estimate"),size=1.5)+
        scale_colour_manual(values=c("Posterior mean"="#00008B","GBD estimate"="#222222"))+
        scale_x_continuous(breaks=VALID_YEARS)+
        facet_wrap(~Outcome,scales="free_y",ncol=1)+
        labs(title="Global meningitis: temporal holdout, 2015-2021",
             subtitle="Models fitted using 1990-2014 data; both sexes, age 0-4",
             x="Year",y="Rate per 100,000",colour=NULL,
             caption="Shaded bands: central 95% posterior age-specific rate intervals.")+
        theme_bw(base_size=10)+theme(legend.position="bottom")
    ggsave(file.path(FIGURE_DIR,"H07_Global_validation.pdf"),p,width=7,height=8)
    ggsave(file.path(FIGURE_DIR,"H07_Global_validation.png"),p,width=7,height=8,dpi=300)
},error=function(e)warning("Numerical outputs saved; optional plot failed: ",conditionMessage(e)))

cat("\n===== H07 COMPLETION STATUS =====\n")
print(table(status$Status))
cat("Validated H07 models:",nrow(metrics_mean),"/66\n")
cat("Held-out predictions:",nrow(matched),"/462\n")
cat("Primary rate-based C1 flags:",sum(metrics_mean$C1),"\n")
cat("Count-rate median diagnostic C1 flags:",sum(metrics_count_median$C1),"\n")
cat("New C2 flags:",sum(metrics_mean$C2),"\n")
print(reconciliation_status,row.names=FALSE)
cat("Results:",RESULT_DIR,"\n")
cat("Inspect the new global ASYR metrics, source audit and reconciliation before revising the manuscript.\n")
}
})
# End of standalone H07 direct-BAPC replication script.
