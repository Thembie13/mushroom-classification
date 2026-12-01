# UCI Mushroom dataset

Source: https://archive.ics.uci.edu/dataset/73/mushroom

DOI: https://doi.org/10.24432/C5959T

License: Creative Commons Attribution 4.0 International (CC BY 4.0).

Download: https://archive.ics.uci.edu/static/public/73/mushroom.zip

The official archive's `agaricus-lepiota.data` was downloaded and verified
against the unmodified UCI copy in the newer dataset authors' repository:
https://github.com/ghattab/secondarydata/tree/main/UCIMushroomDataSet1987

The only changes in `uci_mushroom_1987.csv` are adding the 23 column names from
the UCI codebook and writing a standard comma-separated CSV. All 8,124 records,
their original order, category codes, and labels are preserved.

Raw official data SHA-256:
`e65d082030501a3ebcbcd7c9f7c71aa9d28fdfff463bf4cf4716a3fe13ac360e`

There are 22 input features and a class label. Labels are edible (`e`) and
poisonous (`p`); the latter includes unknown edibility/not recommended.
Counts: 4,208 edible and 3,916 poisonous.

The data consists of hypothetical samples based on field-guide descriptions
of 23 species, not 8,124 independently collected real specimens.

UCI reference: Mushroom [Dataset]. (1981). UCI Machine Learning Repository.
https://doi.org/10.24432/C5959T. The repository lists donation in 1987, hence
the filename convention used here.
