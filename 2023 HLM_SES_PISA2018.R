#install.packages("WeMix")

library(lme4)
library (jtools)
library(lmerTest)
library(dtplyr)
library(dplyr)
library(WeMix)

data = read.csv('C:\\Users\\flyka\\OneDrive - University of Utah\\EIA-Research\\2023-04 SEL_ML_HLM_PISA2018\\HK\\01 Data\\3-data_impute_with_weights.csv')

# rename DV
rename_data = rename(data, c(RDM=Responsible_decsion_making,
                             SEM=Self_management,
                             SEA=Self_awareness,
                             SOA=Social_awareness,
                             RES=Relationship_skills))
colnames(data)
# select variables
rdm_data = c('RDM',
                'CNTSCHID',
                'ATTLNACT','BELONG','ESCS',
                'DISCRIM','STIMREAD','CURSUPP','SOCONPA','PERCOOP','DISCLIMA',
                "W_FSTUWT","W_SCHGRNRABWT")

SEM_data = c('SEM',
             'CNTSCHID',
             'BELONG','ATTLNACT','ESCS',
             'DIRINS','CURSUPP','PERCOOP','STIMREAD','JOYREADP','SATJOB',
             "W_FSTUWT","W_SCHGRNRABWT")

SEA_data = c('SEA',
             'CNTSCHID',
             'BELONG','EMOSUPS','ATTLNACT',
             'PERCOOP','CURSUPP','ESCS','SATJOB','STIMREAD',
             "W_FSTUWT","W_SCHGRNRABWT")

SOA_data = c('SOA',
             'CNTSCHID',
             'BELONG','STIMREAD','ATTLNACT',
             'ESCS','DISCRIM','EMOSUPS','CURSUPP','SATJOB','TCOTLCOMP', 'DISCLIMA',
             'JOYREADP','PERCOMP',
             "W_FSTUWT","W_SCHGRNRABWT")

RES_data = c('RES',
             'CNTSCHID',
             'BELONG','ESCS','ATTLNACT',
             'PERCOOP','STIMREAD','DIRINS','CURSUPP','SATJOB','PERCOMP', 
             "W_FSTUWT","W_SCHGRNRABWT")

new_data = rename_data[rdm_data]

# create new dataset for analysis
new_data <- new_data %>%
  group_by(CNTSCHID) %>%
  mutate(
    n_school = n(),
    w_student_ml =
      W_FSTUWT / sum(W_FSTUWT, na.rm = TRUE) * n_school,
    w_school_ml =
      sum(W_FSTUWT, na.rm = TRUE)
  ) %>%
  ungroup()

# HLM analysis
m1 <- WeMix::mix(
  RDM ~ STIMREAD + DISCLIMA + TCOTLCOMP + BELONG +
    SATJOB + ATTLNACT + DISCRIM + PERCOOP + PERCOMP +
    PASCHPOL + ESCS + EMOSUPS + CURSUPP + JOYREADP +
    (1 | CNTSCHID),
  data = new_data,
  weights = c("w_student_ml", "w_school_ml"),
  cWeights = TRUE
)

m1 <- WeMix::mix(
  RDM ~ STIMREAD + DISCLIMA + TCOTLCOMP + BELONG +
    SATJOB + ATTLNACT + DISCRIM + PERCOOP + PERCOMP +
    PASCHPOL + ESCS + EMOSUPS + CURSUPP + JOYREADP +
    (1 | CNTSCHID),
  data = new_data,
  weights = c("w_student_ml", "w_school_ml"),
  cWeights = TRUE
)


summary (m1)
#summ(m1)
