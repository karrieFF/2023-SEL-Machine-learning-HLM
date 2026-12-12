# Confirmatory factor analysis for ordinal SEL items
# Install lavaan once with: install.packages("lavaan")

if (!requireNamespace("lavaan", quietly = TRUE)) {
  stop("Install the 'lavaan' package before running this script.")
}

DATA_PATH <- paste0(
  "C:/Users/flyka/OneDrive - University of Utah/EIA-Research/",
  "2023-04 SEL_ML_HLM_PISA2018/HK/01 Data/",
  "3-data_impute_with_weights_CFA.csv"
)
OUT_DIR <- "C:/Others/EIC-Code/00-Python/2023-SEL-Machine-learning-HLM/output"


items <- c(
'ST215Q01HA', 'ST215Q02HA',
'ST216Q01HA', 'ST216Q02HA', 'ST216Q03HA', 'ST216Q04HA',
'ST185Q01HA', 'ST185Q02HA', 'ST185Q03HA',
'ST215Q03HA', 'ST215Q04HA', 'ST215Q05HA',
'ST216Q05HA', 'ST216Q06HA'
)

# Response scale for the ordinal items.
# This is only a sanity check for invalid response values, not a reversal-coding step.
ITEM_MIN <- 1
ITEM_MAX <- 5

# ---- 1. Read and validate the data ------------------------------------------


df <- read.csv(DATA_PATH, check.names = FALSE)

missing_items <- setdiff(items, names(df))
if (length(missing_items) > 0L) {
  stop("Missing CFA item columns: ", paste(missing_items, collapse = ", "))
}

non_numeric_items <- items[!vapply(df[items], is.numeric, logical(1))]
if (length(non_numeric_items) > 0L) {
  stop(
    "These items must be numeric: ",
    paste(non_numeric_items, collapse = ", ")
  )
}

# This check is not about reversed items.
# It flags values that fall outside the expected response range so you can
# recode special missing-value codes (for example -99 or 99) before fitting the CFA.
observed_values <- sort(unique(unlist(df[items], use.names = FALSE)))
observed_values <- observed_values[!is.na(observed_values)]
invalid_values <- observed_values[
  observed_values < ITEM_MIN | observed_values > ITEM_MAX
]
if (length(invalid_values) > 0L) {
  stop(
    "Values outside the declared ", ITEM_MIN, "-", ITEM_MAX, " scale: ",
    paste(invalid_values, collapse = ", "),
    ". Recode missing-value codes before fitting the model."
  )
}

cat("\nItem summaries:\n")
print(summary(df[items]))
cat("\nMissing values by item:\n")
print(colSums(is.na(df[items])))
cat("\nResponse distributions:\n")
print(lapply(df[items], table, useNA = "ifany"))

# ---- 2. Specify and fit the CFA ---------------------------------------------

cfa_model <- "
  RDA    =~ ST215Q01HA + ST215Q02HA
  SM     =~ ST216Q01HA + ST216Q02HA + ST216Q03HA + ST216Q04HA
  SEA    =~ ST185Q01HA + ST185Q02HA + ST185Q03HA
  SOA    =~ ST215Q03HA + ST215Q04HA + ST215Q05HA
  RS     =~ ST216Q05HA + ST216Q06HA
"

fit_args <- list(
  model = cfa_model,
  data = df,
  ordered = items,
  estimator = "WLSMV",
  std.lv = TRUE,
  missing = "pairwise"
)

# This addresses unequal sampling weights. It does not, by itself, adjust
# standard errors for school clustering or implement PISA replicate weights.
if ("W_FSTUWT" %in% names(df)) {
  if (
    !is.numeric(df$W_FSTUWT) ||
    any(!is.finite(df$W_FSTUWT) | df$W_FSTUWT <= 0)
  ) {
    stop("W_FSTUWT must contain finite, strictly positive numeric weights.")
  }
  fit_args$sampling.weights <- "W_FSTUWT"
  cat("\nUsing W_FSTUWT as the sampling weight.\n")
} else {
  warning("W_FSTUWT was not found; fitting an unweighted CFA.")
}

fit <- do.call(lavaan::cfa, fit_args)

if (!lavaan::lavInspect(fit, "converged")) {
  stop("The CFA did not converge; do not interpret its results.")
}

# ---- 3. Results and diagnostics ---------------------------------------------

print(summary(
  fit,
  standardized = TRUE,
  fit.measures = TRUE,
  rsquare = TRUE,
  ci = TRUE,
  level = 0.95
))

requested_measures <- c(
  "chisq.scaled", "df.scaled", "pvalue.scaled",
  "cfi.scaled", "tli.scaled",
  "rmsea.scaled", "rmsea.ci.lower.scaled", "rmsea.ci.upper.scaled",
  "srmr"
)
all_measures <- lavaan::fitMeasures(fit)
fit_statistics <- all_measures[
  intersect(requested_measures, names(all_measures))
]
print(fit_statistics)

standardized_parameters <- lavaan::standardizedSolution(fit)
factor_correlations <- lavaan::lavInspect(fit, "cor.lv")
parameter_estimates <- lavaan::parameterEstimates(
  fit,
  standardized = TRUE,
  ci = TRUE,
  level = 0.95
)
residual_variances <- subset(
  parameter_estimates,
  op == "~~" & lhs == rhs & lhs %in% items
)
modification_indices <- lavaan::modindices(fit, sort. = TRUE)

if (any(residual_variances$est < 0, na.rm = TRUE)) {
  warning("At least one item has a negative residual variance.")
}
if (
  nrow(factor_correlations) > 1L &&
  any(abs(factor_correlations[lower.tri(factor_correlations)]) > 0.90)
) {
  warning("At least one latent-factor correlation exceeds |0.90|.")
}

cat("\nLatent-factor correlations:\n")
print(factor_correlations)
cat("\nLargest modification indices (use only with theoretical support):\n")
print(utils::head(modification_indices, 20L))

# ---- 4. Save outputs ---------------------------------------------------------

dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

utils::write.csv(
  data.frame(measure = names(fit_statistics), value = unname(fit_statistics)),
  file.path(OUT_DIR, "CFA_fit_statistics.csv"),
  row.names = FALSE
)
utils::write.csv(
  standardized_parameters,
  file.path(OUT_DIR, "CFA_standardized_parameters.csv"),
  row.names = FALSE
)
utils::write.csv(
  modification_indices,
  file.path(OUT_DIR, "CFA_modification_indices.csv"),
  row.names = FALSE
)
saveRDS(fit, file.path(OUT_DIR, "CFA_fit.rds"))

cat("\nCFA outputs saved to: ", normalizePath(OUT_DIR), "\n", sep = "")
