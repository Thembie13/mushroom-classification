# Mushroom Classification and Missing-Data Analysis

This project investigates how incomplete mushroom characteristics affect edible-versus-poisonous classification. We compare two ways of handling missing information using logistic regression.

## Dataset

We use `secondary_data_shuffled.csv` from the Classification Mushroom Data 2020 dataset:

https://visualization.group/data/mushroom/

Authors' repository:
https://github.com/ghattab/secondarydata

The dataset contains 61,069 simulated mushroom records based on descriptions of 173 species, with 20 input features and an edible (`e`) or poisonous (`p`) label. The CSV uses semicolons as separators.

## Baseline preparation

The baseline script:
- Examines data types, distributions, and missing values.
- Removes five features with over 50% missing values.
- Encodes remaining missing categorical values as `Missing`.
- Removes duplicate rows after preprocessing.
- Splits the remaining 60,923 records into 80% training and 20% testing data using seed 13.
- Fits logistic regression using 15 input features.

The saved split contains 48,738 training records and 12,185 testing records.

The baseline examines thresholds of 0.5, 0.3, and 0.2. Our missing-data experiment fixes the threshold at 0.5; we do not select a threshold using test performance.

## Missing-data experiment

We randomly hide additional observed feature values in both training and test data at rates of 0%, 10%, 20%, 30%, and 40%.

Class labels remain unchanged. Existing missing values are tracked separately from deliberately hidden values. A 0% rate means no additional missingness, rather than completely observed data.

We compare:

1. **Explicit missingness (`missing_category`):** Use a `Missing` category for categorical gaps. Fill numerical gaps with the training median and add missingness indicators.
2. **Mode/median imputation (`mode_median`):** Fill categorical gaps with the training mode and numerical gaps with the training median, without missingness indicators.

Replacement values and category levels are learned from training data only.

We use five random repetitions, sharing the same masks between methods. Within each repetition, higher missingness rates include the lower-rate masks. The unchanged 0% results are reused across repeats.

## Results

Mean test accuracy across the five repetitions:

| Additional missingness | Explicit missingness | Mode/median imputation |
| --- | --- | --- |
| 0% | 77.62% | 76.50% |
| 10% | 75.48% | 74.79% |
| 20% | 73.90% | 73.29% |
| 30% | 72.07% | 71.67% |
| 40% | 70.32% | 69.71% |

Accuracy decreased as more information was hidden. Explicit missingness performed slightly better across the tested rates.

We also report poisonous-class precision, recall, F1, and poisonous-as-edible errors. The poisonous-as-edible rate uses actual poisonous test records as its denominator.

## Running the project

Requirements: R and the `dplyr` package. RStudio can be used to run the scripts.

Install the baseline dependency if needed:

```r
install.packages("dplyr")
```

Set the working directory to the repository root.

To reproduce the missing-data experiment using the included saved split:

```r
source("missing_data_experiments.R")
```

To rebuild the baseline and then run the experiment:

```r
source("mushroom_analysis.R")
source("missing_data_experiments.R")
```

The experiment requires no additional packages.

## Output files

The baseline saves `results/baseline_split.rds`.

The experiment saves these files under `results/missing_data/`:

- `trial_results.csv`: Individual trial metrics, confusion counts, masking counts, convergence, and warnings.
- `summary_results.csv`: Means and standard deviations by method and missingness rate.
- `missing_data_comparison.png`: Accuracy and poisonous-as-edible error graphs.
- `experiment_results.rds`: Results and experiment settings.
- `session_info.txt`: R environment information.

Rerunning the experiment overwrites these output files.

## Limitations

The records are simulated, and the split is by record rather than species. Results do not establish performance on unfamiliar species or real-world mushroom identification.

Artificial missingness is completely random; real missingness may follow different patterns. Conclusions apply to the 15 retained features.

Graph error bars show one standard deviation across random masks, not confidence intervals across datasets or train/test splits.

A second-dataset comparison is planned but has not yet been completed.
