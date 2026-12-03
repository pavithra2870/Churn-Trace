# Step 7: return rates, adjusted effects and survival curves. Base R + survival only. No chat text is used.
# Plan is written in the project notes BEFORE this was run. Main comparison = first chats, English, warm-up removed,
# main user key, 7-day return: refusal vs no failure; strong pushback vs no failure with 2+ turns.
# Everything else is labelled ROBUSTNESS.
options(stringsAsFactors = FALSE, width = 220, warn = 1)
suppressPackageStartupMessages(library(survival))
dir.create("output/results", recursive = TRUE, showWarnings = FALSE)
dir.create("output/figures", recursive = TRUE, showWarnings = FALSE)

# ---------- loading ----------
load_data <- function(file) {
  d <- read.csv(file)
  d$week <- factor(d$week_start)
  d$model <- factor(d$model)
  d$turn_bin <- cut(d$turns, c(0, 1, 2, 3, 5, Inf), labels = c("1", "2", "3", "4-5", "6+"))
  d$prior_bin <- cut(d$prior_chats, c(-1, 0, 1, 4, 9, 24, Inf), labels = c("0", "1", "2-4", "5-9", "10-24", "25+"))
  d
}

# ---------- who is compared with whom ----------
build <- function(d, kind, warm_removed = TRUE, heavy_removed = FALSE) {
  if (warm_removed) d <- d[d$user_first_in_warmup == 0, ]
  if (heavy_removed) d <- d[d$user_is_heavy == 0, ]
  na0 <- function(x) ifelse(is.na(x), 0, x)
  side <- na0(d$refusal_any_length) == 1 | na0(d$pushback_weak_only) == 1   # caught by a side-check flag
  if (kind == "refusal")            { tr <- d$flag_refusal == 1;                        ct <- d$flag_any == 0 }
  else if (kind == "pushback")      { tr <- na0(d$flag_pushback) == 1;                  ct <- d$flag_any == 0 & d$turns >= 2 }
  else if (kind == "any")           { tr <- d$flag_any == 1;                            ct <- d$flag_any == 0 }
  else if (kind == "weak_pushback") { tr <- na0(d$pushback_weak_only) == 1 & d$flag_refusal == 0; ct <- d$flag_any == 0 & d$turns >= 2 & !side }
  else if (kind == "refusal_any_length") { tr <- d$refusal_any_length == 1;             ct <- d$flag_any == 0 & !side }
  else stop("unknown kind")
  keep <- tr | ct
  out <- d[keep, ]
  out$grp <- as.integer(tr[keep])
  out$model <- droplevels(out$model); out$week <- droplevels(out$week)
  out$turn_bin <- droplevels(out$turn_bin); out$prior_bin <- droplevels(out$prior_bin)
  out
}

# ---------- statistics ----------
wilson <- function(x, n) as.numeric(prop.test(x, n, correct = FALSE)$conf.int)
newcombe <- function(x1, n1, x0, n0) {            # difference in rates (group 1 minus group 0), 95% range
  p1 <- x1 / n1; p0 <- x0 / n0; l1 <- wilson(x1, n1); l0 <- wilson(x0, n0)
  d <- p1 - p0
  c(d, d - sqrt((p1 - l1[1])^2 + (l0[2] - p0)^2), d + sqrt((l1[2] - p1)^2 + (p0 - l0[1])^2))
}
cluster_vcov <- function(fit, cluster) {          # errors that allow one user to appear many times
  keep <- !is.na(coef(fit))
  X <- model.matrix(fit)[, keep, drop = FALSE]
  U <- X * residuals(fit, type = "response")
  S <- rowsum(U, cluster)
  G <- nrow(S)
  bread <- summary(fit)$cov.unscaled
  bread %*% crossprod(S) %*% bread * (G / max(G - 1, 1))
}
effect <- function(d, formula) {                  # odds ratio + adjusted difference among chats that had the failure
  fit <- glm(formula, data = d, family = binomial)
  keep <- !is.na(coef(fit))
  b <- coef(fit)[keep]; V <- cluster_vcov(fit, d$user_id)
  X <- model.matrix(fit)[, keep, drop = FALSE]
  gi <- which(colnames(X) == "grp")
  X1 <- X[d$grp == 1, , drop = FALSE]; X0 <- X1; X0[, gi] <- 0
  p1 <- as.vector(plogis(X1 %*% b)); p0 <- as.vector(plogis(X0 %*% b))
  g <- colMeans(p1 * (1 - p1) * X1 - p0 * (1 - p0) * X0)
  se <- sqrt(as.numeric(t(g) %*% V %*% g)); rd <- mean(p1 - p0)
  se_b <- sqrt(V[gi, gi])
  c(rd = rd, rd_lo = rd - 1.96 * se, rd_hi = rd + 1.96 * se,
    or = unname(exp(b[gi])), or_lo = unname(exp(b[gi] - 1.96 * se_b)), or_hi = unname(exp(b[gi] + 1.96 * se_b)))
}
cluster_rate_ci <- function(y, cluster) {         # a rate with a range that allows repeated users
  fit <- glm(y ~ 1, family = binomial); V <- cluster_vcov(fit, cluster)
  b <- coef(fit); se <- sqrt(V[1, 1])
  plogis(c(b, b - 1.96 * se, b + 1.96 * se))
}

# ---------- one comparison ----------
analyse <- function(d, id, label, group, design, kind, adjust_prior = FALSE) {
  x1 <- sum(d$returned_7d[d$grp == 1]); n1 <- sum(d$grp == 1)
  x0 <- sum(d$returned_7d[d$grp == 0]); n0 <- sum(d$grp == 0)
  if (design == "first chats") {
    r1 <- c(x1 / n1, wilson(x1, n1)); r0 <- c(x0 / n0, wilson(x0, n0)); df <- newcombe(x1, n1, x0, n0)
  } else {                                        # all chats: ranges that allow repeated users
    r1 <- cluster_rate_ci(d$returned_7d[d$grp == 1], d$user_id[d$grp == 1])
    r0 <- cluster_rate_ci(d$returned_7d[d$grp == 0], d$user_id[d$grp == 0])
    u <- effect(d, returned_7d ~ grp); df <- u[1:3]
  }
  f <- if (adjust_prior) returned_7d ~ grp + model + turn_bin + week + prior_bin else returned_7d ~ grp + model + turn_bin + week
  a <- effect(d, f)
  cf <- if (adjust_prior) Surv(days_observed, returned_any) ~ grp + model + turn_bin + week + prior_bin + cluster(user_id)
        else              Surv(days_observed, returned_any) ~ grp + model + turn_bin + week
  cx <- summary(coxph(cf, data = d))$conf.int["grp", ]
  data.frame(id = id, label = label, group = group, design = design,
             n_group = n1, n_comparison = n0, returned_group = x1, returned_comparison = x0,
             rate_group = 100 * r1[1], rate_group_lo = 100 * r1[2], rate_group_hi = 100 * r1[3],
             rate_comp = 100 * r0[1], rate_comp_lo = 100 * r0[2], rate_comp_hi = 100 * r0[3],
             diff_pp = 100 * df[1], diff_lo = 100 * df[2], diff_hi = 100 * df[3],
             adj_diff_pp = 100 * a["rd"], adj_lo = 100 * a["rd_lo"], adj_hi = 100 * a["rd_hi"],
             odds_ratio = a["or"], or_lo = a["or_lo"], or_hi = a["or_hi"],
             hazard_ratio = cx["exp(coef)"], hr_lo = cx["lower .95"], hr_hi = cx["upper .95"], row.names = NULL)
}

# ---------- survival curves ----------
km_plot <- function(d, file, group_name, comparison_name, res) {
  fit <- survfit(Surv(days_observed, returned_any) ~ grp, data = d)
  grid <- seq(0, 30, by = 0.05)
  s <- summary(fit, times = grid, extend = TRUE)
  st <- as.character(s$strata)
  png(file, width = 1100, height = 700, res = 130, bg = "#FAF8F3")
  par(mar = c(6.5, 4.5, 4, 1))
  plot(NA, xlim = c(0, 30), ylim = c(0, 60), xlab = "Days after the chat ended", ylab = "Share who have come back (%)",
       main = sprintf("%s: %.1f%% came back within 7 days, against %.1f%% with %s",
                      group_name, res$rate_group, res$rate_comp, comparison_name), cex.main = 0.95)
  cols <- c("grp=0" = "#1E4D3B", "grp=1" = "#9E2A2B")
  for (g in names(cols)) {
    i <- st == g
    tt <- s$time[i]
    polygon(c(tt, rev(tt)), c(100 * (1 - s$upper[i]), rev(100 * (1 - s$lower[i]))),
            col = adjustcolor(cols[g], 0.2), border = NA)
    lines(tt, 100 * (1 - s$surv[i]), col = cols[g], lwd = 2)
  }
  abline(v = 7, lty = 2, col = "grey40")
  legend("bottomright", c(sprintf("%s (n = %s)", group_name, format(res$n_group, big.mark = ",")),
                          sprintf("%s (n = %s)", comparison_name, format(res$n_comp, big.mark = ","))),
         col = c(cols["grp=1"], cols["grp=0"]), lwd = 2, bty = "n")
  mtext("Shaded bands are 95% ranges. Failure flags are rules; their accuracy was labelled by models, not by a person.", side = 1, line = 5, cex = 0.7)
  dev.off()
  at <- c(1, 3, 7, 14, 30)
  s2 <- summary(fit, times = at, extend = TRUE)
  data.frame(curve = group_name, day = rep(at, 2), group = ifelse(grepl("grp=1", as.character(s2$strata)), "failure", "comparison"),
             share_back_pct = 100 * (1 - s2$surv), lo = 100 * (1 - s2$upper), hi = 100 * (1 - s2$lower))
}

# ---------- run ----------
first_main <- load_data("data/analysis/first_main.csv")
first_ip <- load_data("data/analysis/first_ip_only.csv")
first_lang <- load_data("data/analysis/first_ip_ua_lang.csv")
all_main <- load_data("data/analysis/all_main.csv")

specs <- list(
  # id, label, group, data, kind, warm_removed, heavy_removed, design
  list("M1", "MAIN", "Refusal", first_main, "refusal", TRUE, FALSE, "first chats"),
  list("M2", "MAIN", "Strong pushback", first_main, "pushback", TRUE, FALSE, "first chats"),
  list("R1a", "ROBUSTNESS: warm-up users kept", "Refusal", first_main, "refusal", FALSE, FALSE, "first chats"),
  list("R1b", "ROBUSTNESS: warm-up users kept", "Strong pushback", first_main, "pushback", FALSE, FALSE, "first chats"),
  list("R2a", "ROBUSTNESS: heavy keys removed", "Refusal", first_main, "refusal", TRUE, TRUE, "first chats"),
  list("R2b", "ROBUSTNESS: heavy keys removed", "Strong pushback", first_main, "pushback", TRUE, TRUE, "first chats"),
  list("R3a", "ROBUSTNESS: user = IP only", "Refusal", first_ip, "refusal", TRUE, FALSE, "first chats"),
  list("R3b", "ROBUSTNESS: user = IP only", "Strong pushback", first_ip, "pushback", TRUE, FALSE, "first chats"),
  list("R4a", "ROBUSTNESS: user = IP + browser + language", "Refusal", first_lang, "refusal", TRUE, FALSE, "first chats"),
  list("R4b", "ROBUSTNESS: user = IP + browser + language", "Strong pushback", first_lang, "pushback", TRUE, FALSE, "first chats"),
  list("R5", "ROBUSTNESS: any failure (refusal or strong pushback)", "Any failure", first_main, "any", TRUE, FALSE, "first chats"),
  list("R6", "ROBUSTNESS (side-check flag): weak pushback phrases only", "Weak pushback", first_main, "weak_pushback", TRUE, FALSE, "first chats"),
  list("R7", "ROBUSTNESS (side-check flag): refusal at any reply length", "Refusal, any length", first_main, "refusal_any_length", TRUE, FALSE, "first chats"),
  list("R8a", "ROBUSTNESS: all chats, adjusted for prior chats", "Refusal", all_main, "refusal", FALSE, FALSE, "all chats"),
  list("R8b", "ROBUSTNESS: all chats, adjusted for prior chats", "Strong pushback", all_main, "pushback", FALSE, FALSE, "all chats")
)
results <- list(); km <- list(); frames <- list()
for (s in specs) {
  t0 <- Sys.time()
  d <- build(s[[4]], s[[5]], warm_removed = s[[6]], heavy_removed = s[[7]])
  r <- analyse(d, s[[1]], s[[2]], s[[3]], s[[8]], s[[5]], adjust_prior = (s[[8]] == "all chats"))
  results[[s[[1]]]] <- r; frames[[s[[1]]]] <- d
  cat(sprintf("%-4s %-60s %-20s n=%s vs %s  (%.0f sec)\n", s[[1]], s[[2]], s[[3]], format(r$n_group, big.mark = ","),
              format(r$n_comparison, big.mark = ","), as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}
res <- do.call(rbind, results)
write.csv(res, "output/results/step7_all_results.csv", row.names = FALSE)

# survival curves for the two main comparisons
for (id in c("M1", "M2")) {
  r <- res[res$id == id, ]; r$n_comp <- r$n_comparison
  nm <- if (id == "M1") "no failure" else "no failure (2+ turns)"
  km[[id]] <- km_plot(frames[[id]], sprintf("output/figures/survival_%s.png", id), r$group, nm, r)
}
write.csv(do.call(rbind, km), "output/results/step7_survival_points.csv", row.names = FALSE)
cat("\nDone. Results: output/results/step7_all_results.csv ; curves: output/figures/\n")
