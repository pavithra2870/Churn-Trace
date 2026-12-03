# Step 8: helper functions for the report. Reads only the small result tables (totals and rates, no chat text, no user keys).
# Kept ASCII-only on purpose (Windows R can misread other characters).

res  <- read.csv("output/results/step7_all_results.csv", stringsAsFactors = FALSE)
surv <- read.csv("output/results/step7_survival_points.csv", stringsAsFactors = FALSE)
inp  <- read.csv("output/results/report_inputs.csv", stringsAsFactors = FALSE)
hc   <- read.csv("output/results/handcheck_summary.csv", stringsAsFactors = FALSE)
tc   <- read.csv("output/results/timing_check.csv", stringsAsFactors = FALSE)

R   <- function(id) res[res$id == id, ]
I   <- function(item) inp$value[inp$item == item]
n0  <- function(x) format(round(as.numeric(x)), big.mark = ",", trim = TRUE)
p1  <- function(x) sprintf("%.1f%%", x)
pts <- function(x) sprintf("%+.1f", x)
f1  <- function(x) sprintf("%.1f", x)
f2  <- function(x) sprintf("%.2f", x)
rg  <- function(lo, hi, f = f1) sprintf("%s to %s", f(lo), f(hi))
rate_txt <- function(r, lo, hi) sprintf("%.1f%% (%s)", r, rg(lo, hi))

# ---- main tables -------------------------------------------------------------------------------------------
rates_table <- function() {
  m1 <- R("M1"); m2 <- R("M2")
  row <- function(g, n, k, r, lo, hi) data.frame(Group = g, Chats = n0(n), `Came back within 7 days` = n0(k),
                                                 `Share` = p1(r), `95% range` = rg(lo, hi), check.names = FALSE)
  rbind(row("No failure flagged", m1$n_comparison, m1$returned_comparison, m1$rate_comp, m1$rate_comp_lo, m1$rate_comp_hi),
        row("Refusal", m1$n_group, m1$returned_group, m1$rate_group, m1$rate_group_lo, m1$rate_group_hi),
        row("No failure flagged, 2+ turns only", m2$n_comparison, m2$returned_comparison, m2$rate_comp, m2$rate_comp_lo, m2$rate_comp_hi),
        row("Strong pushback (2+ turns)", m2$n_group, m2$returned_group, m2$rate_group, m2$rate_group_lo, m2$rate_group_hi))
}

gaps_table <- function() {
  one <- function(id, name) { r <- R(id)
    data.frame(Comparison = name,
               `Gap in points` = sprintf("%s (%s)", pts(r$diff_pp), rg(r$diff_lo, r$diff_hi)),
               `Gap after adjusting` = sprintf("%s (%s)", pts(r$adj_diff_pp), rg(r$adj_lo, r$adj_hi)),
               `Odds ratio after adjusting` = sprintf("%s (%s)", f2(r$odds_ratio), rg(r$or_lo, r$or_hi, f2)),
               check.names = FALSE) }
  rbind(one("M1", "Refusal vs no failure flagged"), one("M2", "Strong pushback vs no failure flagged (2+ turns)"))
}

# both designs next to each other (the all-chats rows are a robustness check, shown beside the main result)
designs_table <- function() {
  one <- function(id, design, name) { r <- R(id)
    data.frame(Design = design, Group = name,
               `Came back: group` = rate_txt(r$rate_group, r$rate_group_lo, r$rate_group_hi),
               `Came back: no failure` = rate_txt(r$rate_comp, r$rate_comp_lo, r$rate_comp_hi),
               `Gap after adjusting (points)` = sprintf("%s (%s)", pts(r$adj_diff_pp), rg(r$adj_lo, r$adj_hi)),
               `Speed of return (hazard ratio)` = sprintf("%s (%s)", f2(r$hazard_ratio), rg(r$hr_lo, r$hr_hi, f2)),
               check.names = FALSE) }
  rbind(one("M1", "First chats (main)", "Refusal"), one("R8a", "All chats", "Refusal"),
        one("M2", "First chats (main)", "Strong pushback"), one("R8b", "All chats", "Strong pushback"))
}

robust_table <- function() {
  ids <- c("R1a", "R1b", "R2a", "R2b", "R3a", "R3b", "R4a", "R4b", "R5", "R6", "R7")
  do.call(rbind, lapply(ids, function(id) { r <- R(id)
    data.frame(`Robustness check` = sub("^ROBUSTNESS[^:]*: ", "", sub(" \\(side-check flag\\)", "", r$label)),
               Group = r$group,
               `Chats: group / comparison` = sprintf("%s / %s", n0(r$n_group), n0(r$n_comparison)),
               `Gap in points` = sprintf("%s (%s)", pts(r$diff_pp), rg(r$diff_lo, r$diff_hi)),
               `Gap after adjusting` = sprintf("%s (%s)", pts(r$adj_diff_pp), rg(r$adj_lo, r$adj_hi)),
               `Hazard ratio` = sprintf("%s (%s)", f2(r$hazard_ratio), rg(r$hr_lo, r$hr_hi, f2)),
               check.names = FALSE) }))
}

surv_table <- function() {
  days <- sort(unique(surv$day))
  do.call(rbind, lapply(unique(surv$curve), function(cv) {
    do.call(rbind, lapply(c("failure", "comparison"), function(g) {
      s <- surv[surv$curve == cv & surv$group == g, ]; s <- s[order(s$day), ]
      lab <- if (g == "failure") cv else if (cv == "Refusal") "No failure flagged" else "No failure flagged, 2+ turns"
      out <- data.frame(Group = lab, check.names = FALSE)
      for (i in seq_along(days)) out[[paste("Day", days[i])]] <- sprintf("%.1f%% (%s)", s$share_back_pct[i], rg(s$lo[i], s$hi[i]))
      out }))
  }))
}

handcheck_table <- function() {
  data.frame(Flag = hc$flag, `Right when it fires` = sprintf("%d of %d (%.0f%%)", hc$right, hc$of, hc$right_pct),
             `95% range` = sprintf("%.0f%% to %.0f%%", hc$lo, hc$hi), `Labelled by` = "models", check.names = FALSE)
}

timing_table <- function() {
  data.frame(Design = tc$design, Group = tc$group, Chats = n0(tc$chats),
             `New chat within 1 hour` = p1(tc$within_1h_pct), `Within 1 day` = p1(tc$within_1d_pct),
             `Within 7 days` = p1(tc$within_7d_pct), check.names = FALSE)
}

# ---- chart: 7-day return rate with 95% ranges --------------------------------------------------------------------
plot_rates <- function() {
  op <- par(mfrow = c(1, 2), mar = c(6, 4.5, 6, 1), oma = c(2, 0, 0, 0)); on.exit(par(op))
  panel <- function(r, g_name, comp_name, extra = "") {
    x <- c(1, 2); y <- c(r$rate_comp, r$rate_group); lo <- c(r$rate_comp_lo, r$rate_group_lo); hi <- c(r$rate_comp_hi, r$rate_group_hi)
    plot(x, y, xlim = c(0.5, 2.9), ylim = c(0, 60), pch = 19, cex = 1.6, col = c("#1E4D3B", "#9E2A2B"), xaxt = "n",
         xlab = "", ylab = "Came back within 7 days (%)", bty = "l",
         main = sprintf("%s: %.0f%% came back,\nagainst %.0f%% with no failure flagged%s", g_name, r$rate_group, r$rate_comp, extra),
         cex.main = 0.8)
    segments(x, lo, x, hi, lwd = 3, col = c("#1E4D3B", "#9E2A2B"))
    axis(1, at = x, labels = c(comp_name, g_name), tick = FALSE)
    text(x + 0.08, y, sprintf("%.1f%%\n(%.1f-%.1f)", y, lo, hi), cex = 0.75, pos = 4)
    mtext(sprintf("Chats: %s and %s", n0(r$n_comparison), n0(r$n_group)), side = 1, line = 3, cex = 0.7)
  }
  panel(R("M1"), "Refusal", "No failure")
  panel(R("M2"), "Strong pushback", "No failure\n(2+ turns)", sprintf("\n(only %s chats: wide range)", n0(R("M2")$n_group)))
  mtext("Vertical lines are 95% ranges. First chats, English only, warm-up users removed. An association, not a cause.",
        side = 1, outer = TRUE, line = -1.2, cex = 0.7)
}
