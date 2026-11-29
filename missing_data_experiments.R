# Missing-data experiments for the shared mushroom classification project.
# Run from the repository root AFTER mushroom_analysis.R has saved its split:
# source("missing_data_experiments.R")
# Base R only: no extra packages are required.

run_missing_data_experiments <- function(
    split_file = "results/baseline_split.rds",
    output_dir = "results/missing_data",
    repetitions = 5L,
    rates = c(0, 0.10, 0.20, 0.30, 0.40),
    seed = 2026L,
    threshold = 0.5) {
  if (!file.exists(split_file)) {
    stop("Saved split not found. Run mushroom_analysis.R from the repository root first.")
  }
  if (repetitions < 2L || any(rates < 0 | rates >= 1)) {
    stop("Use at least two repetitions and missing rates between 0 and less than 1.")
  }
  split <- readRDS(split_file)
  stopifnot(all(c("train", "test") %in% names(split)))
  train <- split$train
  test <- split$test
  stopifnot(identical(names(train), names(test)), "class" %in% names(train))
  stopifnot(!anyNA(train$class), !anyNA(test$class))
  stopifnot(all(as.character(train$class) %in% c("e", "p")),
            all(as.character(test$class) %in% c("e", "p")))
  features <- setdiff(names(train), "class")
  numeric_features <- features[vapply(train[features], is.numeric, logical(1))]
  categorical_features <- setdiff(features, numeric_features)

  # The baseline encoded original blank cells as "Missing". Restore those
  # cells to NA in COPIES; the saved split and original CSV remain unchanged.
  restore_missing <- function(data) {
    data$class <- factor(as.character(data$class), levels = c("e", "p"))
    for (column in categorical_features) {
      values <- as.character(data[[column]])
      values[!is.na(values) & values == "Missing"] <- NA_character_
      data[[column]] <- values
    }
    data
  }
  train <- restore_missing(train)
  test <- restore_missing(test)
  original_train_missing <- sum(is.na(train[features]))
  original_test_missing <- sum(is.na(test[features]))
  observed_train <- sum(!is.na(train[features]))
  observed_test <- sum(!is.na(test[features]))
  methods <- c("missing_category", "mode_median")
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  # Learn every replacement and factor level from this trial's TRAINING data.
  prepare_pair <- function(training, testing, method) {
    unseen_count <- 0L
    for (column in numeric_features) {
      training_missing <- is.na(training[[column]])
      testing_missing <- is.na(testing[[column]])
      replacement <- median(training[[column]], na.rm = TRUE)
      if (!is.finite(replacement)) stop(paste("No observed training values:", column))
      training[[column]][training_missing] <- replacement
      testing[[column]][testing_missing] <- replacement
      # Explicit-missingness method: preserve numerical absence as an indicator.
      # A constant indicator is omitted to avoid a redundant model column.
      if (method == "missing_category" && length(unique(training_missing)) > 1L) {
        indicator <- paste0(column, ".was_missing")
        training[[indicator]] <- as.integer(training_missing)
        testing[[indicator]] <- as.integer(testing_missing)
      }
    }
    for (column in categorical_features) {
      counts <- table(training[[column]], useNA = "no")
      if (length(counts) == 0L) stop(paste("No observed training categories:", column))
      mode_value <- names(counts)[which.max(counts)]
      replacement <- if (method == "missing_category") "Missing" else mode_value
      training[[column]][is.na(training[[column]])] <- replacement
      testing[[column]][is.na(testing[[column]])] <- replacement
      training_levels <- sort(unique(training[[column]]))
      unseen <- !testing[[column]] %in% training_levels
      unseen_count <- unseen_count + sum(unseen)
      # An unseen category cannot get an estimated coefficient. Use the
      # training missing category if available, otherwise the training mode.
      fallback <- if (method == "missing_category" && "Missing" %in% training_levels) {
        "Missing"
      } else mode_value
      testing[[column]][unseen] <- fallback
      training[[column]] <- factor(training[[column]], levels = training_levels)
      testing[[column]] <- factor(testing[[column]], levels = training_levels)
    }
    stopifnot(!anyNA(training), !anyNA(testing))
    list(train = training, test = testing, unseen = unseen_count)
  }

  score <- function(probabilities, actual) {
    if (any(!is.finite(probabilities))) stop("Non-finite model predictions.")
    predicted <- factor(ifelse(probabilities > threshold, "p", "e"), levels = c("e", "p"))
    confusion <- table(Predicted = predicted, Actual = actual)
    tp <- unname(confusion["p", "p"])
    fn <- unname(confusion["e", "p"])
    fp <- unname(confusion["p", "e"])
    tn <- unname(confusion["e", "e"])
    precision <- if (tp + fp > 0) tp / (tp + fp) else NA_real_
    recall <- tp / (tp + fn)
    list(accuracy = (tp + tn) / sum(confusion),
         poisonous_recall = recall, poisonous_precision = precision,
         poisonous_f1 = 2 * tp / (2 * tp + fp + fn),
         poisonous_as_edible_rate = fn / (tp + fn),
         poisonous_as_edible = fn, edible_as_poisonous = fp,
         correctly_poisonous = tp, correctly_edible = tn)
  }

  # Uniform random masks simulate MCAR (missing completely at random).
  # Independent masks for train and test; shared between treatments.
  # Within each repetition  masks nested as  rate increases.
  trial_results <- list()
  zero_cache <- list()
  result_number <- 0L
  for (repetition in seq_len(repetitions)) {
    set.seed(seed + repetition)
    uniforms_train <- matrix(runif(nrow(train) * length(features)), nrow = nrow(train))
    uniforms_test <- matrix(runif(nrow(test) * length(features)), nrow = nrow(test))
    for (rate in rates) {
      masked_train <- train
      masked_test <- test
      for (j in seq_along(features)) {
        column <- features[j]
        masked_train[[column]][!is.na(train[[column]]) & uniforms_train[, j] < rate] <- NA
        masked_test[[column]][!is.na(test[[column]]) & uniforms_test[, j] < rate] <- NA
      }
      added_train <- sum(is.na(masked_train[features])) - original_train_missing
      added_test <- sum(is.na(masked_test[features])) - original_test_missing
      stopifnot(identical(masked_train$class, train$class),
                identical(masked_test$class, test$class))
      for (method in methods) {
        cat(sprintf("Repeat %d/%d | additional missingness %.0f%% | %s\n",
                    repetition, repetitions, 100 * rate, method))
        if (rate == 0 && !is.null(zero_cache[[method]])) {
          outcome <- zero_cache[[method]]
        } else {
          prepared <- prepare_pair(masked_train, masked_test, method)
          captured_warnings <- character()
          model <- withCallingHandlers(
            glm(class ~ ., data = prepared$train, family = binomial(),
                control = glm.control(maxit = 50)),
            warning = function(w) {
              captured_warnings <<- c(captured_warnings, conditionMessage(w))
              invokeRestart("muffleWarning")
            })
          probabilities <- withCallingHandlers(
            predict(model, newdata = prepared$test, type = "response"),
            warning = function(w) {
              captured_warnings <<- c(captured_warnings, conditionMessage(w))
              invokeRestart("muffleWarning")
            })
          outcome <- c(score(probabilities, prepared$test$class),
                       list(converged = model$converged,
                            model_rank = model$rank,
                            unseen_test_values = prepared$unseen,
                            warnings = paste(unique(captured_warnings), collapse = " | ")))
          if (rate == 0) zero_cache[[method]] <- outcome
        }
        result_number <- result_number + 1L
        trial_results[[result_number]] <- as.data.frame(c(
          list(repetition = repetition, seed = seed + repetition,
               additional_missing_rate = rate, method = method, threshold = threshold,
               training_rows = nrow(train), test_rows = nrow(test),
               original_train_missing = original_train_missing,
               original_test_missing = original_test_missing,
               added_train_missing = added_train, added_test_missing = added_test,
               realised_train_mask_rate = added_train / observed_train,
               realised_test_mask_rate = added_test / observed_test), outcome),
          stringsAsFactors = FALSE)
        # Checkpoint after every trial so a long run can be inspected immediately.
        write.csv(do.call(rbind, trial_results),
                  file.path(output_dir, "trial_results.csv"), row.names = FALSE)
      }
    }
  }
  trials <- do.call(rbind, trial_results)
  metrics <- c("accuracy", "poisonous_recall", "poisonous_precision", "poisonous_f1",
               "poisonous_as_edible_rate", "poisonous_as_edible", "edible_as_poisonous")
  summary_rows <- list()
  for (method in methods) {
    for (rate in rates) {
      group <- trials[trials$method == method & trials$additional_missing_rate == rate, ]
      row <- list(method = method, additional_missing_rate = rate, repeats = nrow(group))
      for (metric in metrics) {
        row[[paste0(metric, "_mean")]] <- mean(group[[metric]])
        row[[paste0(metric, "_sd")]] <- sd(group[[metric]])
      }
      summary_rows[[length(summary_rows) + 1L]] <- as.data.frame(row)
    }
  }
  summary <- do.call(rbind, summary_rows)
  write.csv(summary, file.path(output_dir, "summary_results.csv"), row.names = FALSE)
  saveRDS(list(settings = list(rates = rates, repetitions = repetitions,
                              seed = seed, threshold = threshold,
                              split_md5 = unname(tools::md5sum(split_file))),
               trials = trials, summary = summary),
          file.path(output_dir, "experiment_results.rds"))
  writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

  # Error bars show +/- one SD across masks, NOT confidence intervals.
  png(file.path(output_dir, "missing_data_comparison.png"),
      width = 1800, height = 950, res = 150)
  par(mfrow = c(1, 2), mar = c(6, 4.5, 4, 1), oma = c(2, 0, 0, 0))
  colours <- c("#2166AC", "#B35806")
  labels <- c("Explicit missingness", "Mode / median imputation")
  for (metric in c("accuracy", "poisonous_as_edible_rate")) {
    means <- 100 * summary[[paste0(metric, "_mean")]]
    spreads <- 100 * summary[[paste0(metric, "_sd")]]
    limits <- range(c(means - spreads, means + spreads))
    padding <- max(diff(limits) * 0.15, 1)
    plot(NA, xlim = range(100 * rates),
         ylim = c(max(0, limits[1] - padding), min(100, limits[2] + padding)),
         xlab = "Additional observed feature values hidden (%)",
         ylab = if (metric == "accuracy") "Accuracy (%)" else "Poisonous predicted as edible (%)",
         main = if (metric == "accuracy") "Overall prediction accuracy" else "Missed poisonous mushrooms")
    grid()
    for (i in seq_along(methods)) {
      group <- summary[summary$method == methods[i], ]
      group <- group[order(group$additional_missing_rate), ]
      x <- 100 * group$additional_missing_rate
      y <- 100 * group[[paste0(metric, "_mean")]]
      spread <- 100 * group[[paste0(metric, "_sd")]]
      lines(x, y, type = "b", col = colours[i], pch = 15 + i, lwd = 2)
      nonzero <- spread > 0
      if (any(nonzero)) arrows(x[nonzero], pmax(0, y[nonzero] - spread[nonzero]),
                              x[nonzero], pmin(100, y[nonzero] + spread[nonzero]),
                              angle = 90, code = 3, length = 0.04, col = colours[i])
    }
    legend("bottomleft", legend = labels, col = colours, pch = c(16, 17), lwd = 2,
           bty = "n", cex = 0.8)
  }
  mtext(sprintf("Same held-out rows; threshold %.2f. Bars: +/- 1 SD across %d masks.",
                threshold, repetitions), outer = TRUE, side = 1, cex = 0.8)
  dev.off()
  if (any(!trials$converged)) warning("Some fits did not converge; inspect trial_results.csv.")
  if (any(nzchar(trials$warnings))) warning("Model warnings were recorded in trial_results.csv.")
  cat("\nFinished. Results saved in:", normalizePath(output_dir), "\n")
  print(summary[c("method", "additional_missing_rate", "accuracy_mean",
                  "poisonous_as_edible_rate_mean")], row.names = FALSE)
  invisible(list(trials = trials, summary = summary))
}

# Normal source() runs the full experiment. Set this option only when checking
# the function with a smaller configuration: options(mushroom.skip_run = TRUE).
if (!isTRUE(getOption("mushroom.skip_run", FALSE))) {
  missing_data_results <- run_missing_data_experiments()
}
