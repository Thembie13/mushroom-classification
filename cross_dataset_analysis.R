# Compare the 2020 baseline with the older UCI mushroom dataset.
# Run from the repository root: source("cross_dataset_analysis.R")
# Base R only. Both source datasets and the saved baseline split stay unchanged.

run_cross_dataset_analysis <- function(
    split_file = "results/baseline_split.rds",
    uci_file = "data/uci_mushroom_1987.csv",
    output_dir = "results/cross_dataset",
    threshold = 0.5) {
  if (!file.exists(split_file) || !file.exists(uci_file)) {
    stop("The saved baseline split and data/uci_mushroom_1987.csv are required.")
  }
  split <- readRDS(split_file)
  original_train <- split$train
  original_test <- split$test
  uci <- read.csv(uci_file, na.strings = c("", "?"), stringsAsFactors = FALSE)
  stopifnot(nrow(uci) == 8124L, ncol(uci) == 23L)
  stopifnot(all(as.character(uci$class) %in% c("e", "p")))
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  # Semantic mappings fixed from the two published codebooks BEFORE scoring.
  # "other" pools documented categories outside the chosen common vocabulary;
  # it does not mean that their detailed biological meanings are identical.
  colours <- c(n = "brown", b = "buff", g = "gray", r = "green", p = "pink",
               u = "purple", e = "red", w = "white", y = "yellow")
  gill_colours <- c(colours, k = "black", o = "orange")
  common_shape <- c(b = "bell", c = "conical", x = "convex", f = "flat", s = "sunken")
  common_habitat <- c(g = "grasses", l = "leaves", m = "meadows", p = "paths",
                      u = "urban", w = "waste", d = "woods")
  feature_maps <- list(
    cap.shape = list(
      column_2020 = "cap.shape", column_1987 = "cap.shape",
      map_2020 = c(common_shape, p = "other", o = "other"),
      map_1987 = c(common_shape, k = "other")),
    cap.surface = list(
      column_2020 = "cap.surface", column_1987 = "cap.surface",
      map_2020 = c(i = "fibrous", g = "grooves", y = "scaly", s = "smooth",
                   d = "other", h = "other", l = "other", k = "other",
                   t = "other", w = "other", e = "other"),
      map_1987 = c(f = "fibrous", g = "grooves", y = "scaly", s = "smooth")),
    cap.color = list(
      column_2020 = "cap.color", column_1987 = "cap.color",
      map_2020 = c(colours, l = "other", o = "other", k = "other"),
      map_1987 = c(colours, c = "other")),
    gill.color = list(
      column_2020 = "gill.color", column_1987 = "gill.color",
      map_2020 = c(gill_colours, l = "other", f = "other"),
      map_1987 = c(gill_colours, h = "other")),
    has.ring = list(
      column_2020 = "has.ring", column_1987 = "ring.number",
      map_2020 = c(t = "present", f = "absent"),
      map_1987 = c(n = "absent", o = "present", t = "present")),
    ring.type = list(
      column_2020 = "ring.type", column_1987 = "ring.type",
      map_2020 = c(c = "cobwebby", e = "evanescent", r = "flaring", l = "large",
                   p = "pendant", s = "sheathing", z = "zone", f = "none",
                   g = "other", y = "other", m = "other"),
      map_1987 = c(c = "cobwebby", e = "evanescent", f = "flaring", l = "large",
                   p = "pendant", s = "sheathing", z = "zone", n = "none")),
    habitat = list(
      column_2020 = "habitat", column_1987 = "habitat",
      map_2020 = c(common_habitat, h = "other"),
      map_1987 = common_habitat)
  )
  mapping_rows <- list()
  for (feature in names(feature_maps)) {
    spec <- feature_maps[[feature]]
    for (dataset in c("2020", "1987")) {
      dictionary <- spec[[paste0("map_", dataset)]]
      mapping_rows[[length(mapping_rows) + 1L]] <- data.frame(
        dataset = dataset, source_column = spec[[paste0("column_", dataset)]],
        shared_feature = feature, original_code = names(dictionary),
        mapped_value = unname(dictionary), pooled = unname(dictionary) == "other")
    }
  }
  write.csv(do.call(rbind, mapping_rows), file.path(output_dir, "feature_mapping.csv"),
            row.names = FALSE)

  align <- function(data, dataset) {
    result <- data.frame(class = factor(as.character(data$class), levels = c("e", "p")))
    for (feature in names(feature_maps)) {
      spec <- feature_maps[[feature]]
      values <- as.character(data[[spec[[paste0("column_", dataset)]]]])
      missing <- is.na(values) | values %in% c("", "?", "Missing")
      dictionary <- spec[[paste0("map_", dataset)]]
      unknown <- !missing & !values %in% names(dictionary)
      if (any(unknown)) {
        stop(paste("Undocumented codes in", dataset, feature,
                   paste(unique(values[unknown]), collapse = ", ")))
      }
      mapped <- unname(dictionary[values])
      mapped[missing] <- "Missing"
      result[[feature]] <- mapped
    }
    stopifnot(!anyNA(result), nrow(result) == nrow(data))
    result
  }
  training <- align(original_train, "2020")
  testing <- align(original_test, "2020")
  external <- align(uci, "1987")
  features <- names(feature_maps)

  # Save an audit before handling any category unseen in original training.
  audit <- list()
  frames <- list(original_train = training, original_test = testing, uci_1987 = external)
  distributions <- list()
  for (dataset in names(frames)) {
    data <- frames[[dataset]]
    for (feature in features) {
      values <- data[[feature]]
      audit[[length(audit) + 1L]] <- data.frame(
        dataset = dataset, feature = feature, rows = nrow(data),
        missing = sum(values == "Missing"), pooled_other = sum(values == "other"),
        levels = length(unique(values)))
      counts <- table(values)
      distributions[[length(distributions) + 1L]] <- data.frame(
        dataset = dataset, feature = feature, category = names(counts),
        count = as.integer(counts), proportion = as.numeric(counts) / nrow(data))
    }
  }
  write.csv(do.call(rbind, audit), file.path(output_dir, "mapping_audit.csv"), row.names = FALSE)
  write.csv(do.call(rbind, distributions), file.path(output_dir, "feature_distributions.csv"),
            row.names = FALSE)
  write.csv(external, file.path(output_dir, "uci_aligned.csv"), row.names = FALSE)
  unpooled_test <- rowSums(testing[features] == "other") == 0L
  unpooled_external <- rowSums(external[features] == "other") == 0L

  # Diagnose overlap in the REDUCED feature representation. Equal signatures
  # do not prove duplicate physical specimens, particularly for simulated data.
  signature <- function(data) do.call(paste, c(data[features], sep = "|"))
  training_signatures <- unique(signature(training))
  signature_overlap <- data.frame(
    dataset = c("original_test", "uci_1987"),
    rows = c(nrow(testing), nrow(external)),
    signatures_seen_in_original_train = c(
      sum(signature(testing) %in% training_signatures),
      sum(signature(external) %in% training_signatures)))
  write.csv(signature_overlap, file.path(output_dir, "signature_overlap.csv"), row.names = FALSE)

  unseen_rows <- list()
  for (feature in features) {
    levels_training <- sort(unique(training[[feature]]))
    counts <- table(training[[feature]])
    fallback <- if ("Missing" %in% levels_training) "Missing" else names(counts)[which.max(counts)]
    for (dataset in c("original_test", "uci_1987")) {
      data <- if (dataset == "original_test") testing else external
      unseen <- !data[[feature]] %in% levels_training
      unseen_rows[[length(unseen_rows) + 1L]] <- data.frame(
        dataset = dataset, feature = feature, unseen_values = sum(unseen), fallback = fallback)
      data[[feature]][unseen] <- fallback
      data[[feature]] <- factor(data[[feature]], levels = levels_training)
      if (dataset == "original_test") testing <- data else external <- data
    }
    training[[feature]] <- factor(training[[feature]], levels = levels_training)
  }
  write.csv(do.call(rbind, unseen_rows), file.path(output_dir, "unseen_category_audit.csv"),
            row.names = FALSE)

  model_warnings <- character()
  capture_warning <- function(w) {
    model_warnings <<- c(model_warnings, conditionMessage(w))
    invokeRestart("muffleWarning")
  }
  full_model <- withCallingHandlers(
    glm(class ~ ., data = original_train, family = binomial(), control = glm.control(maxit = 50)),
    warning = capture_warning)
  shared_model <- withCallingHandlers(
    glm(class ~ ., data = training, family = binomial(), control = glm.control(maxit = 50)),
    warning = capture_warning)
  if (!full_model$converged || !shared_model$converged) stop("A model failed to converge.")
  majority <- names(which.max(table(original_train$class)))
  prediction_rows <- list()
  confusion_rows <- list()
  score <- function(model, data, name, feature_count) {
    probabilities <- withCallingHandlers(predict(model, newdata = data, type = "response"),
                                         warning = capture_warning)
    stopifnot(all(is.finite(probabilities)))
    predicted <- factor(ifelse(probabilities > threshold, "p", "e"), levels = c("e", "p"))
    actual <- factor(data$class, levels = c("e", "p"))
    cm <- table(Predicted = predicted, Actual = actual)
    tp <- unname(cm["p", "p"]); fn <- unname(cm["e", "p"])
    fp <- unname(cm["p", "e"]); tn <- unname(cm["e", "e"])
    prediction_rows[[length(prediction_rows) + 1L]] <<- data.frame(
      comparison = name, record_number = seq_len(nrow(data)),
      actual = actual, predicted = predicted, poisonous_probability = probabilities)
    confusion_rows[[length(confusion_rows) + 1L]] <<- data.frame(comparison = name, as.data.frame(cm))
    data.frame(comparison = name, features = feature_count, test_rows = nrow(data),
               threshold = threshold, accuracy = (tp + tn) / nrow(data),
               poisonous_as_edible_rate = fn / (tp + fn),
               poisonous_recall = tp / (tp + fn),
               poisonous_precision = if (tp + fp > 0) tp / (tp + fp) else NA_real_,
               poisonous_f1 = 2 * tp / (2 * tp + fp + fn),
               poisonous_as_edible = fn, edible_as_poisonous = fp,
               correctly_poisonous = tp, correctly_edible = tn,
               poisonous_prevalence = mean(actual == "p"),
               original_training_majority = majority,
               training_majority_accuracy = mean(actual == majority))
  }
  metrics <- rbind(
    score(full_model, original_test, "full_model_original_test", 15L),
    score(shared_model, testing, "shared_model_original_test", length(features)),
    score(shared_model, external, "shared_model_uci_1987", length(features)),
    score(shared_model, testing[unpooled_test, ], "shared_model_original_unpooled", length(features)),
    score(shared_model, external[unpooled_external, ], "shared_model_uci_unpooled", length(features)))
  write.csv(metrics, file.path(output_dir, "comparison_metrics.csv"), row.names = FALSE)
  write.csv(do.call(rbind, confusion_rows), file.path(output_dir, "confusion_matrices.csv"), row.names = FALSE)
  write.csv(do.call(rbind, prediction_rows), file.path(output_dir, "predictions.csv"), row.names = FALSE)
  # Avoid serializing this entire function's workspace through formula environments.
  # The fitted coefficients, QR decomposition and factor levels are retained.
  model_for_save <- shared_model
  attr(model_for_save$terms, ".Environment") <- baseenv()
  environment(model_for_save$formula) <- baseenv()
  model_for_save$model <- NULL
  saveRDS(list(model = model_for_save, mappings = feature_maps, threshold = threshold,
               split_md5 = unname(tools::md5sum(split_file)),
               uci_md5 = unname(tools::md5sum(uci_file)), warnings = unique(model_warnings)),
          file.path(output_dir, "shared_feature_model.rds"))
  writeLines(if (length(model_warnings)) unique(model_warnings) else "No model warnings.",
             file.path(output_dir, "model_warnings.txt"))
  writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

  png(file.path(output_dir, "cross_dataset_comparison.png"), width = 1800, height = 950, res = 150)
  par(mfrow = c(1, 2), mar = c(6, 5, 4, 1), oma = c(2, 0, 0, 0))
  primary <- metrics[1:3, ]
  captions <- c("Original test\n15 features", "Original test\n7 shared features", "UCI 1987\n7 shared features")
  colours_plot <- c("#606060", "#2166AC", "#B35806")
  for (metric in c("accuracy", "poisonous_as_edible_rate")) {
    values <- 100 * primary[[metric]]
    positions <- barplot(values, names.arg = captions, col = colours_plot,
                        ylim = c(0, 100), cex.names = 0.8,
                        ylab = if (metric == "accuracy") "Accuracy (%)" else "Actual poisonous predicted edible (%)",
                        main = if (metric == "accuracy") "Accuracy across datasets" else "Missed poisonous mushrooms")
    text(positions, values + 3, labels = sprintf("%.1f%%", values), cex = 0.9)
  }
  mtext("All models trained on original training records only; fixed threshold 0.5.",
        side = 1, outer = TRUE, cex = 0.85)
  dev.off()
  if (length(model_warnings)) warning("Inspect results/cross_dataset/model_warnings.txt.")
  print(metrics[c("comparison", "test_rows", "accuracy", "poisonous_as_edible_rate")], row.names = FALSE)
  cat("\nSaved cross-dataset results in:", normalizePath(output_dir), "\n")
  invisible(list(metrics = metrics, mapping_audit = do.call(rbind, audit)))
}

if (!isTRUE(getOption("mushroom.skip_cross_run", FALSE))) {
  cross_dataset_results <- run_cross_dataset_analysis()
}
