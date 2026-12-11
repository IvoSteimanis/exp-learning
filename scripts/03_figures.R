################################################################################
# Project: Experiential Learning: Evidence from rural Namibia
# File:    scripts/03_figures.R
# Purpose: Draws all data figures of the paper. Stata (02_analysis.do) is the
#          only source of estimates; this script only plots.
#
# Inputs:  processed/survey_explearning.dta                 (01_clean.do)
#          results/intermediate/fig_main_effects_estimates.csv (02_analysis.do,
#            "with controls" models of Table A9)
#          results/intermediate/fig_persistence_estimates.csv  (02_analysis.do,
#            models of Table A10)
#          scripts/libraries/R/theme_ivo.R                  (figure theme)
# Outputs: results/figures/fig_outcome_distributions.png    (Figure 3, Baseline)
#          results/figures/fig_main_effects.png             (Figure 4)
#          results/figures/fig_persistence.png              (Figure 5)
#          results/figures/fig_A2_index_distributions.png   (Figure A2)
#          results/figures/fig_A3_binary_distributions.png  (Figure A3)
#          results/intermediate/03_figures_R.done           (completion flag
#            checked by run.do)
# Run:     from run.do, with the package root as working directory.
#          Standalone: Rscript scripts/03_figures.R from the package root.
# Requires R >= 4.6 with haven, dplyr, tidyr, ggplot2, patchwork (CRAN).
#
# Threat appraisal is not plotted (removed from the main outcome set,
# decisions.md 2026-10-06; reported in Table A23).
#
# Figure labels: outcome and survey-group names follow the manuscript and are
# set by the lookups in section 1 (keyed on variable names / Stata value
# labels), so the Stata CSVs and value labels are left unchanged.
################################################################################

suppressPackageStartupMessages({
  library(haven)
  library(dplyr)
  library(tidyr)
  library(ggplot2)
  library(patchwork)
})

set.seed(20261006)  # only used for horizontal jitter of points

# ---- 0. Root resolution and inputs -------------------------------------------
if (!file.exists("run.do")) {
  stop("03_figures.R must run with the replication package root as working ",
       "directory (run.do not found in ", getwd(), ").")
}

source(file.path("scripts", "libraries", "R", "theme_ivo.R"))

dir_fig <- file.path("results", "figures")
dir_int <- file.path("results", "intermediate")
done_flag <- file.path(dir_int, "03_figures_R.done")
if (file.exists(done_flag)) file.remove(done_flag)

f_data <- file.path("processed", "survey_explearning.dta")
f_main <- file.path(dir_int, "fig_main_effects_estimates.csv")
f_pers <- file.path(dir_int, "fig_persistence_estimates.csv")
for (f in c(f_data, f_main, f_pers)) {
  if (!file.exists(f)) stop("Input not found: ", f)
}

# Stata-compatible rounding (half away from zero). Not used for any label at
# present; kept so any future annotation does not use sprintf's half-to-even.
r0 <- function(x) sign(x) * floor(abs(x) + 0.5)

# Wrap long labels onto at most two lines
wrap_lab <- function(x, width = 30) {
  vapply(x, function(s) paste(strwrap(s, width = width), collapse = "\n"),
         character(1), USE.NAMES = FALSE)
}

# Check the pixel width written into a PNG header (IHDR, bytes 17-20)
png_width <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  hdr <- readBin(con, "raw", n = 24)
  sum(as.integer(hdr[17:20]) * 256^(3:0))
}

save_fig <- function(file, plot, height) {
  path <- file.path(dir_fig, file)
  ggsave_ivo(path, plot, width = "double", height = height)
  w <- png_width(path)
  if (w != 3900) stop("Unexpected pixel width ", w, " for ", path)
  cat(sprintf("Saved %s (%d px wide, %.2f in high)\n", path, w, height))
}

# ---- 1. Label lookups (manuscript wording) --------------------------------------
# Outcome labels, in the order used in every figure (first = top / left).
outcome_lab <- c(
  z_selfeff             = "Self-efficacy",
  z_outeff              = "Outcome efficacy",
  z_costs               = "Perceived costs",
  intergen_empathy_dum  = "Empathy toward future generations",
  intergen_image_dum    = "Imagining future generations",
  intergen_approval_dum = "Approval from present and future generations",
  intergen_concern_dum  = "Concern for present and future",
  info_impact_dum       = "Interest in information: climate impacts",
  info_strat_dum        = "Interest in information: adaptation strategies"
)

# Survey groups: Stata value labels of time4 -> manuscript names.
group_lab <- c(
  "Baseline"            = "Baseline",
  "T1: Game"            = "T1: After the game",
  "T2: Game + Workshop" = "T2: After all components",
  "Follow-up"           = "8-month follow-up"
)
# Short names for crowded category axes (A2, A3); full names in the legend.
group_short <- setNames(c("Baseline", "T1", "T2", "Follow-up"), group_lab)

# One encoding per survey group, used in every figure. Lightness falls from
# Baseline to follow-up; WCAG relative luminance 0.604 / 0.405 / 0.152 / 0.016,
# so every pair differs by at least 0.136 when printed in greyscale. Shapes
# (open square, open circle, filled triangle, filled diamond) and, in the
# coefficient plots, the T1 dashed 95% CI are redundant colour-free channels.
group_cols   <- setNames(c("#CCCCCC", OKABE_ITO[["skyblue"]],
                           OKABE_ITO[["blue"]], "#222222"), group_lab)
group_shapes <- setNames(c(22, 21, 24, 23), group_lab)
group_fills  <- setNames(c("white", "white", OKABE_ITO[["blue"]], "#222222"),
                         group_lab)
group_ltys   <- setNames(c("solid", "22", "solid", "solid"), group_lab)

# ---- 2. Estimates (from Stata) -------------------------------------------------
est_main <- read.csv(f_main, stringsAsFactors = FALSE)
est_pers <- read.csv(f_pers, stringsAsFactors = FALSE)

expected_cols <- c("outcome", "outcome_label", "unit", "arm", "b", "se",
                   "ci90_lo", "ci90_hi", "ci95_lo", "ci95_hi", "p", "N", "df")
stopifnot(identical(names(est_main), expected_cols),
          identical(names(est_pers), expected_cols),
          nrow(est_main) == 18, nrow(est_pers) == 9,
          !any(is.na(est_main$b)), !any(is.na(est_pers$b)))

# Outcome order and units as written by Stata; labels from the lookup above.
outcome_info <- est_pers %>%
  distinct(outcome, unit) %>%
  mutate(order = row_number())
stopifnot(nrow(outcome_info) == 9,
          identical(outcome_info$outcome, unique(est_main$outcome)),
          identical(outcome_info$outcome, names(outcome_lab)))
lab_of <- outcome_lab

index_vars  <- outcome_info$outcome[outcome_info$unit == "SD"]
binary_vars <- outcome_info$outcome[outcome_info$unit == "pp"]
stopifnot(length(index_vars) == 3, length(binary_vars) == 6)

# ---- 3. Survey data (aggregates only are printed) ------------------------------
norm_vars <- paste0(index_vars, "_norm")   # 0-100 rescaled indices (01_clean.do)
svy <- read_dta(f_data, col_select = all_of(c("followup", "time4", norm_vars,
                                             binary_vars)))
svy <- svy %>%
  mutate(time4 = as_factor(time4, levels = "labels"),
         across(all_of(c(norm_vars, binary_vars)), ~ as.numeric(zap_labels(.x))))
stata_levels <- levels(droplevels(svy$time4))
stopifnot(identical(stata_levels, names(group_lab)))
svy <- svy %>%
  mutate(group = factor(unname(group_lab[as.character(time4)]),
                        levels = unname(group_lab)))
group_levels <- levels(svy$group)
cat("Observations by survey group:\n")
print(table(svy$group, useNA = "ifany"))
cat("Observations on the intervention day (followup == 0):",
    sum(svy$followup == 0), "\n")

# Long format for distribution figures
idx_long <- svy %>%
  select(followup, group, all_of(norm_vars)) %>%
  pivot_longer(all_of(norm_vars), names_to = "var", values_to = "score") %>%
  filter(!is.na(score)) %>%
  mutate(outcome = sub("_norm$", "", var),
         label = factor(lab_of[outcome], levels = lab_of[index_vars]))

bin_long <- svy %>%
  select(followup, group, all_of(binary_vars)) %>%
  pivot_longer(all_of(binary_vars), names_to = "outcome", values_to = "y") %>%
  filter(!is.na(y)) %>%
  mutate(label = factor(lab_of[outcome], levels = lab_of[binary_vars]))

# ---- 4. Shared elements ------------------------------------------------------
base_theme <- theme_ivo(base_size = 9) +
  theme(legend.margin = margin(0, 0, 0, 0),
        legend.box.spacing = unit(4, "pt"),
        legend.key.width = unit(1.6, "lines"))
grid_x <- theme(panel.grid.major.x = element_line(colour = "grey90",
                                                  linewidth = 0.3))
grid_y <- theme(panel.grid.major.y = element_line(colour = "grey90",
                                                  linewidth = 0.3))
tag_theme <- theme(plot.tag = element_text(face = "bold", size = 10))

# ---- 5. Figure 3: outcome distributions before the intervention (Baseline) ----
# Baseline group only (decisions.md 2026-10-07): two thirds of the intervention-day
# sample was surveyed after the game or after all components, so a pooled level
# mixes untreated and treated states. The Baseline group describes where
# participants start, which is the reference for every effect in Figure 4.
base_lab <- group_levels[1]
d3a <- idx_long %>% filter(followup == 0, group == base_lab)
d3b <- bin_long %>% filter(followup == 0, group == base_lab) %>%
  group_by(label) %>%
  summarise(share = 100 * mean(y), n = n(), .groups = "drop")
cat("Figure 3: n per index (Baseline):\n")
print(as.data.frame(d3a %>% count(label)))
cat("Figure 3: share (%) and n per binary outcome (Baseline):\n")
print(as.data.frame(d3b))

# Baseline encoding (light grey) from the shared group palette.
p3a <- ggplot(d3a, aes(x = label, y = score)) +
  geom_boxplot(width = 0.55, outlier.shape = NA, fill = group_cols[[base_lab]],
               alpha = 0.45, colour = "black", linewidth = 0.35) +
  geom_jitter(width = 0.2, height = 0, shape = 21, size = 0.9, stroke = 0.25,
              fill = "grey35", colour = "white", alpha = 0.7) +
  stat_summary(fun = mean, geom = "point", shape = 23, size = 2.2,
               fill = "white", colour = "black", stroke = 0.6) +
  scale_y_continuous(limits = c(-2, 102), breaks = seq(0, 100, 20),
                     expand = expansion(mult = 0.01)) +
  scale_x_discrete(labels = function(x) wrap_lab(x, 10)) +
  labs(x = NULL, y = "Index score (0-100)") +
  base_theme + grid_y

p3b <- ggplot(d3b, aes(x = share,
                       y = factor(label, levels = rev(levels(label))))) +
  geom_col(width = 0.62, fill = group_cols[[base_lab]], colour = "black",
           linewidth = 0.25) +
  scale_x_continuous(limits = c(0, 100), breaks = seq(0, 100, 20),
                     labels = function(x) paste0(x, "%"),
                     expand = expansion(mult = c(0, 0.02))) +
  scale_y_discrete(labels = function(x) wrap_lab(x, 28)) +
  labs(x = "Share of respondents", y = NULL) +
  base_theme + grid_x

fig3 <- (p3a | p3b) + plot_layout(widths = c(1, 1.2)) +
  plot_annotation(tag_levels = "A") & tag_theme

# ---- 6. Coefficient plots (Figures 4 and 5) --------------------------------------
# Every layer uses one numeric y position per (outcome, arm), computed once,
# so points and both intervals cannot be dodged in different orders.
# Thin line = 95% CI (linetype by group), thick line = 90% CI, marker = point
# estimate.
coef_data <- function(est, unit, arms, offset = 0.32) {
  d <- est %>% filter(unit == !!unit)
  scale_fac <- if (unit == "pp") 100 else 1
  d <- d %>%
    mutate(across(c(b, ci90_lo, ci90_hi, ci95_lo, ci95_hi), ~ .x * scale_fac))
  outs <- names(outcome_lab)[names(outcome_lab) %in% d$outcome]  # first on top
  n_arm <- length(arms)
  d %>%
    mutate(arm_f = factor(arm, levels = arms),
           y0 = length(outs) + 1 - match(outcome, outs),
           y = y0 + if (n_arm == 1) 0 else
             offset * ((n_arm + 1) / 2 - as.integer(arm_f)))
}

coef_panel <- function(est, unit, xlab, arms, show_legend = TRUE) {
  d <- coef_data(est, unit, arms)
  outs <- names(outcome_lab)[names(outcome_lab) %in% d$outcome]
  gd <- if (show_legend) "legend" else "none"
  ggplot(d, aes(y = y, colour = arm_f)) +
    geom_vline(xintercept = 0, linewidth = 0.35, colour = "grey35") +
    geom_linerange(aes(xmin = ci95_lo, xmax = ci95_hi, linetype = arm_f),
                   linewidth = 0.45) +
    geom_linerange(aes(xmin = ci90_lo, xmax = ci90_hi), linewidth = 1.4,
                   show.legend = FALSE) +
    geom_point(aes(x = b, shape = arm_f, fill = arm_f), size = 2.1,
               stroke = 0.8) +
    scale_y_continuous(breaks = seq_along(outs),
                       labels = wrap_lab(lab_of[rev(outs)], 30),
                       limits = c(0.45, length(outs) + 0.55),
                       expand = expansion(0)) +
    scale_x_continuous(breaks = function(l) {
      w <- if (unit == "pp") 10 else 0.25
      seq(ceiling(l[1] / w) * w, floor(l[2] / w) * w, by = w)
    }) +
    scale_colour_manual(values = group_cols[arms], name = NULL, drop = FALSE,
                        guide = gd) +
    scale_fill_manual(values = group_fills[arms], name = NULL, drop = FALSE,
                      guide = gd) +
    scale_shape_manual(values = group_shapes[arms], name = NULL, drop = FALSE,
                       guide = gd) +
    scale_linetype_manual(values = group_ltys[arms], name = NULL, drop = FALSE,
                          guide = gd) +
    labs(x = xlab, y = NULL) +
    base_theme + grid_x
}

# ---- 7. Figure 4: main effects ------------------------------------------------------
arm_map <- c(T1 = group_levels[2], T2 = group_levels[3])
stopifnot(setequal(unique(est_main$arm), names(arm_map)))
est_main4 <- est_main %>% mutate(arm = unname(arm_map[arm]))
arms4 <- unname(arm_map)

p4a <- coef_panel(est_main4, "SD", "Difference from Baseline (SD)", arms4)
p4b <- coef_panel(est_main4, "pp",
                  "Difference from Baseline (percentage points)", arms4)
fig4 <- (p4a / p4b) + plot_layout(heights = c(3, 6), guides = "collect") +
  plot_annotation(tag_levels = "A") &
  theme(legend.position = "bottom") & tag_theme

# ---- 8. Figure 5: persistence -------------------------------------------------------
# The persistence panel is the T2 group re-interviewed, so it takes the T2 encoding
# (blue, filled triangle); the follow-up colour is only used where follow-up is
# shown as its own survey group (A2, A3).
stopifnot(length(unique(est_pers$arm)) == 1)
arms5 <- group_levels[3]
est_pers5 <- est_pers %>% mutate(arm = arms5)
p5a <- coef_panel(est_pers5, "SD",
                  "Change from T2 to 8-month follow-up (SD)",
                  arms5, show_legend = FALSE)
p5b <- coef_panel(est_pers5, "pp",
                  "Change from T2 to 8-month follow-up (percentage points)",
                  arms5, show_legend = FALSE)
fig5 <- (p5a / p5b) + plot_layout(heights = c(3, 6)) +
  plot_annotation(tag_levels = "A") & tag_theme

# ---- 9. Spot-check: plotted values equal the CSV --------------------------------------
# Reads the numbers back from the built plots (point layer and both CI layers)
# and compares them with the CSV row, scaled to the plotted unit.
check_plotted <- function(p, est, outcome, arm, unit, arms, label) {
  d <- coef_data(est, unit, arms)
  row <- d[d$outcome == outcome & d$arm == arm, ]
  stopifnot(nrow(row) == 1)
  b <- ggplot_build(p)$data
  pt  <- b[[4]][abs(b[[4]]$y - row$y) < 1e-9, ]
  c95 <- b[[2]][abs(b[[2]]$y - row$y) < 1e-9, ]
  c90 <- b[[3]][abs(b[[3]]$y - row$y) < 1e-9, ]
  stopifnot(nrow(pt) == 1, nrow(c95) == 1, nrow(c90) == 1)
  plotted <- c(pt$x, c95$xmin, c95$xmax, c90$xmin, c90$xmax)
  src_row <- est[est$outcome == outcome & est$arm == arm, ]
  fac <- if (unit == "pp") 100 else 1
  csv <- fac * c(src_row$b, src_row$ci95_lo, src_row$ci95_hi,
                 src_row$ci90_lo, src_row$ci90_hi)
  cat(sprintf("Spot-check %s\n  plotted: %s\n  CSV:     %s\n  max abs diff: %g\n",
              label, paste(sprintf("%.15g", plotted), collapse = ", "),
              paste(sprintf("%.15g", csv), collapse = ", "),
              max(abs(plotted - csv))))
  stopifnot(max(abs(plotted - csv)) < 1e-12)
}
check_plotted(p4a, est_main4, "z_selfeff", arm_map[["T2"]], "SD", arms4,
              "Fig 4A self-efficacy T2 (b, ci95, ci90)")
check_plotted(p5a, est_pers5, "z_costs", arms5, "SD", arms5,
              "Fig 5A perceived costs (b, ci95, ci90)")

# ---- 10. Figure A2: index distributions by survey group ------------------------------
dA2 <- idx_long
cat("Figure A2: n per index and survey group:\n")
print(as.data.frame(dA2 %>% count(label, group)))

pA2 <- ggplot(dA2, aes(x = group, y = score)) +
  geom_jitter(aes(shape = group, fill = group), width = 0.2, height = 0,
              size = 0.85, stroke = 0.2, colour = "grey15", alpha = 0.8) +
  geom_boxplot(width = 0.55, outlier.shape = NA, fill = NA, colour = "black",
               linewidth = 0.35) +
  stat_summary(fun = mean, geom = "point", shape = 23, size = 1.9,
               fill = "white", colour = "black", stroke = 0.6) +
  facet_wrap(~ label, nrow = 1) +
  scale_fill_manual(values = group_cols, name = NULL) +
  scale_shape_manual(values = group_shapes, name = NULL) +
  scale_y_continuous(limits = c(-2, 102), breaks = seq(0, 100, 20),
                     expand = expansion(mult = 0.01)) +
  scale_x_discrete(labels = group_short) +
  guides(fill = guide_legend(override.aes = list(size = 2.2, alpha = 1,
                                                 stroke = 0.4)),
         shape = "legend") +
  labs(x = NULL, y = "Index score (0-100)") +
  base_theme + grid_y

# ---- 11. Figure A3: binary outcomes by survey group --------------------------------------
dA3 <- bin_long %>%
  group_by(label, group) %>%
  summarise(share = 100 * mean(y), n = n(), .groups = "drop")
cat("Figure A3: share (%) and n per binary outcome and survey group:\n")
print(as.data.frame(dA3))

pA3 <- ggplot(dA3, aes(x = group, y = share, fill = group)) +
  geom_col(width = 0.72, colour = "black", linewidth = 0.25) +
  facet_wrap(~ label, ncol = 3, labeller = labeller(label = function(x)
    wrap_lab(x, 26))) +
  scale_fill_manual(values = group_cols, name = NULL) +
  scale_x_discrete(labels = group_short) +
  scale_y_continuous(limits = c(0, 100), breaks = seq(0, 100, 20),
                     labels = function(x) paste0(x, "%"),
                     expand = expansion(mult = c(0, 0.02))) +
  labs(x = NULL, y = "Share of respondents") +
  base_theme + grid_y

# ---- 12. Export ------------------------------------------------------------------------
save_fig("fig_outcome_distributions.png", fig3, height = 3.2)
save_fig("fig_main_effects.png", fig4, height = 6.0)
save_fig("fig_persistence.png", fig5, height = 5.4)
save_fig("fig_A2_index_distributions.png", pA2, height = 3.3)
save_fig("fig_A3_binary_distributions.png", pA3, height = 4.8)

writeLines(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), done_flag)
cat("03_figures.R finished without error.\n")
print(sessionInfo())
