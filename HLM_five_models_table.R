# =============================================================================
# Fits all five SEL outcome models with WeMix and writes ONE combined results
# table: fixed effects (beta + p) side by side, then random effects.
#
# Notes on choices made here:
#  * WeMix::mix returns no p-values, so they are computed from the t values
#    with a normal approximation (justified at N = 6037 / 152 schools).
#  * Level-2 weight is sum(W_FSTUWT) within school. W_SCHGRNRABWT is the PISA
#    school base weight and is the more conventional choice; swap it into the
#    w_school_ml line in section 3 if you want it.
# =============================================================================

library(WeMix)
library(dplyr)
library(tidyr)

DATA_PATH <- 'C:\\Users\\flyka\\OneDrive - University of Utah\\EIA-Research\\2023-04 SEL_ML_HLM_PISA2018\\HK\\01 Data\\3-data_impute_with_weights.csv'
# Absolute, so output does not follow R's working directory (which in RStudio
# is often not this script's folder). Run getwd() to see where '.' would point.
OUT_DIR   <- 'c:/Others/EIC-Code/00-Python/2023-SEL-Machine-learning-HLM'

# ---- 1. data ----------------------------------------------------------------
data <- read.csv(DATA_PATH)

data <- dplyr::rename(data,
                      RDM = Responsible_decsion_making,
                      SEM = Self_management,
                      SEA = Self_awareness,
                      SOA = Social_awareness,
                      RES = Relationship_skills)

# ---- 2. one predictor set per outcome ---------------------------------------
# Add/remove terms here; the table rebuilds itself automatically.
predictors <- list(
  RDM = c('ATTLNACT','BELONG','ESCS','DISCRIM','STIMREAD','CURSUPP','SOCONPA','PERCOOP','DISCLIMA'),
  SEM = c('BELONG','ATTLNACT','ESCS','DIRINS','CURSUPP','PERCOOP','STIMREAD','JOYREADP','SATJOB'),
  SEA = c('BELONG','EMOSUPS','ATTLNACT','PERCOOP','CURSUPP','ESCS','SATJOB','STIMREAD'),
  SOA = c('BELONG','STIMREAD','ATTLNACT','ESCS','DISCRIM','EMOSUPS','CURSUPP','SATJOB','TCOTLCOMP','DISCLIMA','JOYREADP','PERCOMP'),
  RES = c('BELONG','ESCS','ATTLNACT','PERCOOP','STIMREAD','DIRINS','CURSUPP','SATJOB','PERCOMP')
)


# Fail loudly and early if a predictor is not in the file, rather than
# midway through a 5-model run.
missing <- setdiff(unique(unlist(predictors)), names(data))
if (length(missing)) {
  stop('These predictors are not columns in the data: ',
       paste(missing, collapse = ', '))
}

# Row order, short names and full names for the final table.
# Order follows the variable-importance table; rows not entered in any of the
# five models are dropped from the output (set KEEP_UNUSED_ROWS to keep them
# as all-dash rows).
KEEP_UNUSED_ROWS <- FALSE

label_map <- tibble::tribble(
  ~block,       ~term,           ~label,
  'Classroom',  'STIMREAD',      'Stimulating instruction',
  'Classroom',  'DIRINS',        'Teacher-directed instruction',
  'Classroom',  'ADAPTIVITY',    'Adapted instruction',
  'Classroom',  'DISCLIMA',      'Classroom disciplinary climate',
  'Classroom',  'TCOTLCOMP',     'Classroom learning opportunity',
  'Classroom',  'PERFEED',       'Feedback from teacher',
  'Classroom',  'TEACHSUP',      'Learning support from teacher',
  'School',     'BELONG',        'School belonging',
  'School',     'ATTLNACT',      'School learning attitude',
  'School',     'PERCOOP',       'School cooperation',
  'School',     'SATJOB',        'Teacher\'s job satisfaction',
  'School',     'PERCOMP',       'School competitiveness',
  'School',     'DISCRIM',       'School discriminating climate',
  'School',     'PASCHPOL',      'School policies',
  'School',     'EDUSHORT',      'School educational material',
  'School',     'BEINGBULLIED',  'School bullying',
  'School',     'CREACTIV',      'Creative extra-curricular activities',
  'Family',     'ESCS',          'Socioeconomic status',
  'Family',     'CURSUPP',       'Learning support from parents',
  'Family',     'JOYREADP',      'Parents\' reading enjoyment',
  'Family',     'SOCONPA',       'Social connections with parents',
  'Family',     'EMOSUPS',       'Emotional support from parents'
)

# ---- 3. multilevel survey weights -------------------------------------------
# Level 1: student weight scaled to sum to the school's n (cluster scaling).
# Level 2: school weight, constant within school. cWeights = TRUE tells WeMix
#          the level-1 weights are conditional on level 2.
data <- data %>%
  group_by(CNTSCHID) %>%
  mutate(
    n_school = n(),
    
    # Level 1: student weight scaled within school
    w_student_ml =
      W_FSTUWT /
      sum(W_FSTUWT, na.rm = TRUE) *
      n_school,
    
    # Level 2: school weight
    w_school_ml =
      sum(W_FSTUWT, na.rm = TRUE)
  ) %>%
  ungroup()

# ---- 4. fit the five models -------------------------------------------------
# HOW TO RUN THIS BLOCK
# `outcome` is created by the `for` statement itself -- it is not assigned
# anywhere else. Putting the cursor on an inner line and pressing Ctrl+Enter
# runs that line ALONE, so the loop never starts and R reports
#     Error: object 'outcome' not found
# Run the whole loop at once: select from `models <- list()` through the closing
# `}` and press Ctrl+Enter, or Source the whole file (Ctrl+Shift+S).
#
# To inspect a single model interactively, assign the loop variable yourself:
#     outcome <- 'RDM'
#     rhs     <- predictors[[outcome]]
# then run the body lines one at a time.
model_data <- as.data.frame(data)

models <- list()
for (outcome in names(predictors)) {
  rhs <- predictors[[outcome]]
  f <- as.formula(paste(outcome, '~', paste(rhs, collapse = ' + '),
                        '+ (1 | CNTSCHID)'))
  message('Fitting ', outcome, ' (', length(rhs), ' predictors) ...')
  models[[outcome]] <- WeMix::mix(
    f, data = model_data,
    weights = c('w_student_ml', 'w_school_ml'), cWeights = TRUE)
}

# ---- 5. fixed effects -------------------------------------------------------
stars <- function(p) ifelse(is.na(p), '',
                     ifelse(p < .001, '***',
                     ifelse(p < .01,  '**',
                     ifelse(p < .05,  '*', ''))))

fixed_long <- bind_rows(lapply(names(models), function(nm) {
  co <- summary(models[[nm]])$coef
  data.frame(
    model = nm,
    term  = rownames(co),
    beta  = co[, 'Estimate'],
    se    = co[, 'Std. Error'],
    t     = co[, 't value'],
    # WeMix supplies no denominator df; normal approximation is appropriate
    # at this sample size. Swap in 2*pt(-abs(t), df) if you prefer.
    p     = 2 * pnorm(-abs(co[, 't value'])),
    row.names = NULL, stringsAsFactors = FALSE
  )
}))
fixed_long$sig <- stars(fixed_long$p)

# ---- 6. random effects, ICC, sample sizes -----------------------------------
random_long <- bind_rows(lapply(names(models), function(nm) {
  m  <- models[[nm]]
  vm <- summary(m)$varsmat
  tau00  <- vm$Variance[vm$Group == 'CNTSCHID'][1]
  sigma2 <- vm$Variance[vm$Group == 'Residual'][1]
  data.frame(
    model = nm,
    term  = c('sigma2', 'tau00', 'ICC', 'N_student', 'N_school'),
    value = c(sigma2, tau00, as.numeric(m$ICC),
              as.numeric(m$ngroups['Number of obs']),
              as.numeric(m$ngroups['CNTSCHID'])),
    row.names = NULL, stringsAsFactors = FALSE
  )
}))

# ---- 7. assemble the manuscript-style wide table ----------------------------
model_order <- names(predictors)

fx <- fixed_long %>%
  filter(term != '(Intercept)') %>%
  left_join(label_map, by = 'term') %>%
  mutate(label = coalesce(label, term),
         block = coalesce(block, 'Other'))

# Warn about anything fitted but absent from label_map, so a new predictor
# never silently lands at the bottom of the table under its raw name.
unlabelled <- setdiff(unique(fx$term), label_map$term)
if (length(unlabelled)) {
  warning('Not in label_map, appended under raw name: ',
          paste(unlabelled, collapse = ', '))
}

# keep intercept as its own leading row
icept <- fixed_long %>% filter(term == '(Intercept)') %>%
  mutate(term = '(Intercept)', label = '(Intercept)', block = 'Fixed effects')

fx_all <- bind_rows(icept, fx) %>%
  mutate(beta_fmt = sprintf('%.3f%s', beta, sig),
         p_fmt    = sprintf('%.3f', p))

wide_fixed <- fx_all %>%
  select(block, term, label, model, beta_fmt, p_fmt) %>%
  pivot_wider(names_from = model, values_from = c(beta_fmt, p_fmt),
              names_glue = '{model}_{.value}')

# optionally carry rows for predictors not entered in any model
if (KEEP_UNUSED_ROWS) {
  unused <- label_map %>% filter(!term %in% wide_fixed$term)
  if (nrow(unused)) wide_fixed <- bind_rows(wide_fixed, unused)
}

# order rows: intercept first, then label_map order (Classroom / School / Family)
row_order <- c('(Intercept)', label_map$term)
wide_fixed <- wide_fixed[order(match(wide_fixed$term, row_order),
                               na.last = TRUE), ]

# blank cells for predictors not entered in a given model
wide_fixed[is.na(wide_fixed)] <- '-'

wide_random <- random_long %>%
  mutate(var_name = term,
         label = recode(term,
                        sigma2    = 'Within-school residual variance (sigma2)',
                        tau00     = 'Between-school variance (tau00_school)',
                        ICC       = 'Intra-class correlation (ICC_school)',
                        N_student = 'Number of students (N_student)',
                        N_school  = 'Number of schools (N_school)'),
         block = 'Random effects',
         beta_fmt = ifelse(term %in% c('N_student', 'N_school'),
                           sprintf('%.0f', value), sprintf('%.3f', value)),
         p_fmt = '') %>%
  select(block, term = var_name, label, model, beta_fmt, p_fmt) %>%
  pivot_wider(names_from = model, values_from = c(beta_fmt, p_fmt),
              names_glue = '{model}_{.value}')

col_order <- c('block', 'term', 'label',
               as.vector(rbind(paste0(model_order, '_beta_fmt'),
                               paste0(model_order, '_p_fmt'))))

final_table <- bind_rows(wide_fixed, wide_random)[, col_order]
names(final_table)[1:3] <- c('Block', 'Variables', 'Full name')

# ---- 8. output --------------------------------------------------------------
if (!dir.exists(OUT_DIR)) dir.create(OUT_DIR, recursive = TRUE)

out_files <- c(
  main   = file.path(OUT_DIR, 'HLM_five_models_table.csv'),
  fixed  = file.path(OUT_DIR, 'HLM_fixed_effects_long.csv'),
  random = file.path(OUT_DIR, 'HLM_random_effects_long.csv')
)
write.csv(final_table, out_files['main'],   row.names = FALSE, na = '-')
write.csv(fixed_long,  out_files['fixed'],  row.names = FALSE)
write.csv(random_long, out_files['random'], row.names = FALSE)

print(as.data.frame(final_table), row.names = FALSE)

cat('\nWorking directory: ', getwd(), '\n', sep = '')
cat('Files written:\n')
for (f in out_files) cat('  ', normalizePath(f, winslash = '/'), '\n', sep = '')
