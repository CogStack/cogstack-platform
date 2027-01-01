#!/bin/Rscript

packages <- c(
    "rlang", "uuid", "digest", "callr", "tidyverse", "dplyr", "rversions",
    "shiny", "DT", "covr", "roxygen2", "formatR", "remotes", "selectr",
    "caTools", "stringi", "curl", "openssl", "git2r", "httr", "gh",
    "usethis", "RJSONIO", "devtools", "nloptr", "lme4", "IRkernel"
)

install.packages(packages)

# install.packages can report individual failures as warnings.
failed <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(failed)) {
    stop("Could not load R packages: ", paste(failed, collapse = ", "))
}

IRkernel::installspec(user = FALSE)
