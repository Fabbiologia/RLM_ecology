# models_tabular.R
# GLMNET / ranger / XGBoost wrappers for tabular modeling

suppressPackageStartupMessages({
  library(tidyverse)
  library(glmnet)
  library(ranger)
  library(xgboost)
  library(broom)
})

# Helper: prepare data for modeling (numeric features only)
.prepare_data <- function(feats, target_df, target_col) {
  df <- feats %>%
    inner_join(target_df %>% select(st_id, all_of(target_col)), by = "st_id") %>%
    drop_na(all_of(target_col))
  
  y <- df[[target_col]]
  
  # Select only numeric features for modeling
  numeric_cols <- sapply(df, is.numeric)
  feature_cols <- names(df)[numeric_cols & !names(df) %in% c("st_id", target_col)]
  
  X <- as.matrix(df[, feature_cols, drop = FALSE])
  
  list(X = X, y = y, meta = df %>% select(st_id, split), feature_names = feature_cols)
}

#' Fit GLMNET (elastic net) model
#'
#' @param feats Feature data frame
#' @param target_df Target variables data frame
#' @param target_col Target column name
#' @param alpha Elastic net mixing parameter (0=ridge, 1=lasso)
#' @return Fitted model object
fit_glmnet <- function(feats, target_df, target_col, alpha = 0.5) {
  dm <- .prepare_data(feats, target_df, target_col)
  cv <- cv.glmnet(dm$X, dm$y, alpha = alpha, standardize = TRUE, nfolds = 5)
  list(model = cv, feature_names = dm$feature_names)
}

#' Predict with GLMNET model
#'
#' @param fit Fitted GLMNET model
#' @param feats New feature data
#' @return Numeric predictions
predict_glmnet <- function(fit, feats) {
  # Extract numeric features matching training data
  numeric_cols <- sapply(feats, is.numeric)
  feature_cols <- names(feats)[numeric_cols & !names(feats) %in% c("st_id", "site_id", "mpa_id", "split")]
  
  X <- as.matrix(feats[, feature_cols, drop = FALSE])
  as.numeric(predict(fit$model, newx = X, s = "lambda.min"))
}

#' Fit Random Forest model using ranger
#'
#' @param feats Feature data frame
#' @param target_df Target variables data frame
#' @param target_col Target column name
#' @return Fitted model object
fit_ranger <- function(feats, target_df, target_col) {
  dm <- .prepare_data(feats, target_df, target_col)
  df <- cbind(as.data.frame(dm$X), y = dm$y)
  
  m <- ranger(
    y ~ ., 
    data = df, 
    num.trees = 600, 
    mtry = max(3, floor(ncol(df) / 3)),
    min.node.size = 5, 
    seed = 42
  )
  
  list(model = m, feature_names = dm$feature_names)
}

#' Predict with Random Forest model
#'
#' @param fit Fitted ranger model
#' @param feats New feature data
#' @return Numeric predictions
predict_ranger <- function(fit, feats) {
  # Extract numeric features matching training data
  numeric_cols <- sapply(feats, is.numeric)
  feature_cols <- names(feats)[numeric_cols & !names(feats) %in% c("st_id", "site_id", "mpa_id", "split")]
  
  X <- as.data.frame(feats[, feature_cols, drop = FALSE])
  as.numeric(predict(fit$model, data = X)$predictions)
}

#' Fit XGBoost model
#'
#' @param feats Feature data frame
#' @param target_df Target variables data frame
#' @param target_col Target column name
#' @return Fitted model object
fit_xgb <- function(feats, target_df, target_col) {
  dm <- .prepare_data(feats, target_df, target_col)
  dtrain <- xgb.DMatrix(dm$X, label = dm$y)
  
  params <- list(
    objective = "reg:squarederror",
    eta = 0.05, 
    max_depth = 6, 
    subsample = 0.8, 
    colsample_bytree = 0.8,
    lambda = 1.0, 
    alpha = 0.0, 
    eval_metric = "rmse"
  )
  
  set.seed(42)
  m <- xgb.train(params, dtrain, nrounds = 800, verbose = 0)
  
  list(model = m, feature_names = dm$feature_names)
}

#' Predict with XGBoost model
#'
#' @param fit Fitted XGBoost model
#' @param feats New feature data
#' @return Numeric predictions
predict_xgb <- function(fit, feats) {
  # Extract numeric features matching training data
  numeric_cols <- sapply(feats, is.numeric)
  feature_cols <- names(feats)[numeric_cols & !names(feats) %in% c("st_id", "site_id", "mpa_id", "split")]
  
  X <- as.matrix(feats[, feature_cols, drop = FALSE])
  as.numeric(predict(fit$model, newdata = xgb.DMatrix(X)))
}

#' Fit and predict with all tabular models for a given target
#'
#' @param feats_train Training features
#' @param feats_valtest Validation and test features
#' @param target_df Target variables data frame
#' @param target_col Target column name
#' @return Long format predictions data frame
fit_predict_all_tabular <- function(feats_train, feats_valtest, target_df, target_col) {
  # Get training subset - feats_train should already be filtered to train split
  train_data <- feats_train
  
  # Fit all models on training data
  models <- list(
    glmnet = fit_glmnet(train_data, target_df, target_col),
    ranger = fit_ranger(train_data, target_df, target_col),
    xgb    = fit_xgb(train_data, target_df, target_col)
  )

  # Predict for validation and test sets
  preds <- map(names(models), function(mn) {
    val_data <- feats_valtest %>% filter(split == "val")
    test_data <- feats_valtest %>% filter(split == "test")
    
    p_val  <- do.call(paste0("predict_", mn), list(models[[mn]], val_data))
    p_test <- do.call(paste0("predict_", mn), list(models[[mn]], test_data))
    
    bind_rows(
      tibble(st_id = val_data$st_id, 
             split = "val", model = mn, target = target_col, pred = p_val),
      tibble(st_id = test_data$st_id, 
             split = "test", model = mn, target = target_col, pred = p_test)
    )
  }) %>% 
  list_rbind()

  preds
}
