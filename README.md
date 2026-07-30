# Social and Emotional Learning: Machine Learning and HLM

This repository analyzes social and emotional learning (SEL) outcomes in the
Hong Kong PISA 2018 data. The workflow combines survey-weighted machine
learning with hierarchical linear models (HLMs) to:

- preprocess and merge student, school, and teacher data;
- impute missing values and attach PISA survey weights;
- compare seven regression algorithms using school-aware train/test splits;
- evaluate random-forest feature subsets and feature importance; and
- estimate weighted, two-level models for five SEL outcomes.

## Analysis workflow

Run the files in this order:

1. `00 Data Preprocessing.ipynb`
   - Reads the full student, school, and teacher CSV files.
   - Selects the variables used in the analysis.
   - Replaces PISA missing-value codes with `NaN`.
   - Aggregates teacher variables to the school level.
   - Merges the three data sources.
   - Imputes missing values with MissForest.
   - Adds student (`W_FSTUWT`) and school (`W_SCHGRNRABWT`) weights.

2. `01 Main analysis_consider_weights.ipynb`
   - Compares Bayesian ridge, decision tree, k-nearest neighbors, random
     forest, support vector regression, XGBoost, and multilayer perceptron
     models.
   - Uses 20 group-aware splits, holding out entire schools rather than
     individual students.
   - Reports weighted R², RMSE, and MAE, plus unweighted R².
   - Evaluates random-forest performance as the number of predictors changes.
   - Calculates impurity, permutation, and SHAP feature importance.

3. `2023 HLM_five_models_table.R`
   - Fits a weighted random-intercept model for each SEL outcome using
     `WeMix`.
   - Scales student weights within schools and constructs a school-level
     weight.
   - Produces manuscript-style fixed-effect and random-effect tables,
     including ICCs and sample sizes.

## Outcomes

The five modeled outcomes are:

- responsible decision-making (`Responsible_decsion_making`, renamed `RDM` in
  the R script);
- self-management (`Self_management`, `SEM`);
- self-awareness (`Self_awareness`, `SEA`);
- social awareness (`Social_awareness`, `SOA`); and
- relationship skills (`Relationship_skills`, `RES`).

> **Note:** `Responsible_decsion_making` retains the spelling used in the
> analysis data. Renaming it requires updating both notebooks and the R script.

## Requirements

### Python

The preprocessing notebook records Python 3.8.9 and scikit-learn 1.1.2. Its
main dependencies are:

- `pandas`
- `numpy`
- `scikit-learn`
- `missingpy`
- `xgboost`
- `shap`
- `openpyxl`
- Jupyter Notebook or JupyterLab

Create and activate a virtual environment, then install the packages:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install pandas numpy scikit-learn==1.1.2 missingpy xgboost shap openpyxl jupyter
```

The preprocessing notebook contains a compatibility alias for `missingpy` and
scikit-learn. If using newer package versions causes an import error, reproduce
the recorded Python and scikit-learn versions in a separate environment.

### R

Install R and the required packages:

```r
install.packages(c("WeMix", "dplyr", "tidyr"))
```

## Data setup

The source data are not included in this repository. Obtain the required PISA
2018 Hong Kong extracts and configure these inputs:

- `HK_Full_Stu.csv`
- `HK_Full_Sch.csv`
- `HK_Full_Tch.csv`

Before running the analysis, replace the machine-specific absolute paths in:

- the input cells of `00 Data Preprocessing.ipynb`;
- the input cell of `01 Main analysis_consider_weights.ipynb`; and
- `DATA_PATH` and `OUT_DIR` in `2023 HLM_five_models_table.R`.

The notebooks currently expect the processed dataset to be named
`3-data_impute_with_weights.csv`.

Because PISA data may have licensing or redistribution restrictions, verify the
applicable terms before sharing raw or processed files.

## Running the project

Start Jupyter from the repository:

```powershell
jupyter lab
```

Open each notebook and run its cells from top to bottom. After preprocessing
and machine-learning analysis are complete, run the entire R script:

```powershell
Rscript ".\2023 HLM_five_models_table.R"
```

In RStudio, source the whole script rather than executing individual lines
inside the model loop; the loop creates the `outcome` variable.

## Outputs

The machine-learning notebook writes:

- `model_performance_summary.xlsx`
- `RF_mean_weighted_R2.xlsx`
- `RF_importance_all_outcomes.xlsx`
- `all_feature_importance.xlsx`
- `top_variables.csv`
- `top_variables_value.csv`

The HLM script writes:

- `HLM_five_models_table.csv`
- `HLM_fixed_effects_long.csv`
- `HLM_random_effects_long.csv`

Generated outputs are ignored by Git when placed in `output/`. Some current
cells write to the repository root, so change their output paths to `output/`
if all generated files should remain untracked.

## Methodological notes

- Train/test separation is performed by `CNTSCHID`, preventing students from
  the same school from appearing in both sets.
- Student weights are normalized to mean one for machine-learning estimation
  and weighted evaluation.
- Models that expose a `sample_weight` argument are trained with weights;
  unsupported models are trained unweighted but still evaluated with weights.
- The HLM analysis uses conditional level-one weights and a random intercept
  for school.
- Because `WeMix::mix` does not return p-values, the R script derives them from
  model t statistics using a normal approximation.
- Random seeds are fixed where supported, but exact results can still vary
  across package versions and computing environments.

## Repository structure

```text
.
|-- 00 Data Preprocessing.ipynb
|-- 01 Main analysis_consider_weights.ipynb
|-- 2023 HLM_five_models_table.R
|-- old_script/                 # archived scripts (ignored by Git)
`-- output/                     # generated analysis outputs (ignored by Git)
```

