# Cross-dataset comparison

Run from the repository root:

```r
source("cross_dataset_analysis.R")
```

Requirements: base R, `results/baseline_split.rds`, and the included
`data/uci_mushroom_1987.csv`. The datasets are kept separate.

## Design

1. Reproduce the original 15-feature logistic regression on the original split.
2. Align seven documented categorical concepts between the two codebooks:
   cap shape, cap surface, cap color, gill color, ring presence, ring type,
   and habitat.
3. Fit a seven-feature logistic regression on original training records only.
4. Evaluate that same fitted model on the original test records and all 8,124
   UCI records. The UCI outcomes are not used to fit, tune, select a model,
   or select the fixed 0.5 threshold.

Comparing steps 1 and 3 on the same original test rows shows the cost of the
restricted/coarsened representation. Comparing the shared model across sources
shows transfer under that fixed representation; it does not isolate one cause
of any performance difference.

## Harmonization decisions

Definitions are taken from the authors' `secondary_data_meta.txt` and the UCI
`agaricus-lepiota.names` codebook, not inferred from class labels or model scores.
`feature_mapping.csv` records every mapping, including codes absent in a file.

| Shared feature | Decision |
| --- | --- |
| Cap shape | Preserve bell, conical, convex, flat, and sunken. Pool spherical/other (2020) and knobbed (UCI) into `other`. |
| Cap surface | Match fibrous (`i` in 2020, `f` in UCI), grooves, scaly, and smooth. Other documented 2020 surfaces become `other`. |
| Cap color | Match the nine common named colors. Pool remaining colors into `other`. |
| Gill color | Match eleven common named colors. Pool 2020 blue/absence and UCI chocolate into `other`, explicitly meaning outside the chosen common vocabulary. |
| Ring presence | Map UCI ring-number none to absent; one/two to present. Match 2020's absent/present field. |
| Ring type | Explicitly map flaring (`r` in 2020, `f` in UCI) and none (`f` in 2020, `n` in UCI). Match remaining shared definitions and pool unmatched types. |
| Habitat | Match the seven common habitats. Newer heaths become `other`. |

The `other` groups are coarse common categories, not claims that all detailed
biological states inside a group are equivalent. Their prevalence is audited.
Rows with any `other` category are excluded in an additional, clearly labeled
sensitivity analysis; the primary comparison retains every source record.
No rows are removed merely because they become identical after projection.

We exclude numerical measurements and season because the UCI source lacks them.
We also exclude whole-stem color versus above/below-ring stalk color, bruising
versus bruising-or-bleeding, broad versus detailed gill attachment, and the
different gill-spacing definitions, to avoid forcing those meanings together.
UCI-specific odor and other unavailable features are not added to the model.

Existing missing values receive a `Missing` category. Factor levels and any
unseen-category fallbacks come from original training data only; counts are
saved. The mappings are fixed before evaluating the UCI outcomes.

## Outputs under results/cross_dataset

- `comparison_metrics.csv`: Full-model reference, two primary shared-model
  evaluations, and unpooled sensitivity subsets. Includes a constant predictor
  using the original training majority class.
- `feature_mapping.csv`, `mapping_audit.csv`, and `unseen_category_audit.csv`:
  Explicit mappings, pooling/missingness counts, and unseen-category handling.
- `feature_distributions.csv`: Distributions of aligned features by source.
- `uci_aligned.csv`: The external source in the seven-feature vocabulary,
  before any unseen-category fallback.
- `confusion_matrices.csv`, `predictions.csv`, and `cross_dataset_comparison.png`.
- `signature_overlap.csv`: Counts of reduced feature combinations also seen in
  original training. This is not proof of identical original specimens.
- `shared_feature_model.rds`, `model_warnings.txt`, and `session_info.txt`.

## Limitations

Both datasets describe hypothetical/book-derived mushrooms. This is transfer
between data sources, not validation on independently sampled real mushrooms
or proven unseen species. The original record-level split does not separate
species. Source populations, class proportions, and recording conventions differ.

Pooling discards biological detail and some pooled categories contain different
detailed states across sources. The unpooled sensitivity subsets have different
sample compositions; their metrics cannot be directly attributed to pooling
alone. No causal or real-world identification claims follow from this analysis.

Sources:
- https://archive.ics.uci.edu/dataset/73/mushroom
- https://doi.org/10.24432/C5959T
- https://github.com/ghattab/secondarydata/blob/main/secondary_data_meta.txt
