/*******************************************************************************
* Project:  Experiential Learning Namibia
* File:     02_analysis.do
* Purpose:  Replicates appendix tables and exports the estimates plotted in
*           Figures 4 and 5 (figures themselves: scripts/03_figures.R)
* Data:     processed/survey_explearning.dta
*
* Notes:	This script is organized by paper output.
*******************************************************************************/


clear all
set more off


/*****************************************************************************
* 1. Load analysis data
*****************************************************************************/

use "$projectdir/processed/survey_explearning.dta", clear
xtset ind_ID followup

/*******************************************************************************
* 2. Common globals
*******************************************************************************/

global controls gender_female age_above34 married educ_level role_gov

* Pre-registered outcome set (10 outcomes, incl. threat appraisal).
* Kept for reference; no table uses it since Table A8 switched to $outcomes.
global outcomes_prereg z_threat z_selfeff z_outeff z_costs intergen_empathy_dum intergen_image_dum intergen_approval_dum intergen_concern_dum info_impact_dum info_strat_dum

* Main outcome set (9 outcomes). Threat appraisal (z_threat) is reported
* separately in Table A23 (see decisions.md, 2026-10-06).
global outcomes z_selfeff z_outeff z_costs intergen_empathy_dum intergen_image_dum intergen_approval_dum intergen_concern_dum info_impact_dum info_strat_dum
global outcome_threat z_threat

* Column titles for the main outcome set (same order as $outcomes)
global mt_long `""Self-efficacy" "Outcome-efficacy" "Perceived Costs" "Empathy toward future generation" "Imagination of future generations" "Care about today's & future's social approval" "Consideration of immediate & future concerns" "Interest in information about climate impacts" "Interest in information about adaptation strategies""'
global mt_short `""Self-eff" "Out-eff" "Costs" "Empathy" "Imagination" "Approval" "Concern" "Info Impact" "Info Strat""'

* Wild cluster bootstrap options (identical across all boottest calls)
global wcb_opts cluster(site_ID) boottype(wild) reps(9999) seed(12345)

* Outcome labels for the R figures (same order as $outcomes); written into
* the estimate CSVs so that R takes its labels from Stata.
global fig_labels `""Self-efficacy" "Outcome-efficacy" "Perceived costs" "Empathy toward future generations" "Imagination of future generations" "Social approval: today and future generations" "Concerns: immediate and future" "Interest in information: climate impacts" "Interest in information: adaptation strategies""'

*------------------------------------------------------------------------------*
* Program fig_est_csv: export coefficients of stored models for the R figures
*   models(): stored estimates, one per outcome, in the order of labels()
*   coefs():  coefficient names to export from each model
*   arms():   arm label for each coefficient (same order as coefs())
*   file():   output CSV
* Values are written at full precision (%18.0g). CIs use the t distribution
* with the model's residual df (e(df_r) = clusters - 1 under vce(cluster)),
* i.e. the same intervals Stata reports. Units: "SD" for z_ indices, "pp" for
* binary outcomes (values stay proportions; R multiplies by 100).
*------------------------------------------------------------------------------*
capture program drop fig_est_csv
program define fig_est_csv
    syntax, MODels(string) COEFs(string) ARMs(string asis) LABels(string asis) FILE(string)
    tempname fh
    file open `fh' using "`file'", write replace text
    file write `fh' "outcome,outcome_label,unit,arm,b,se,ci90_lo,ci90_hi,ci95_lo,ci95_hi,p,N,df" _n
    local i 0
    foreach m of local models {
        local ++i
        local lab : word `i' of `labels'
        qui estimates restore `m'
        local y "`e(depvar)'"
        local unit = cond(substr("`y'", 1, 2) == "z_", "SD", "pp")
        local df = e(df_r)
        local N  = e(N)
        * Replay to obtain Stata's own r(table) for an internal consistency check
        qui regress
        tempname T
        matrix `T' = r(table)
        local j 0
        foreach c of local coefs {
            local ++j
            local arm : word `j' of `arms'
            scalar __b   = _b[`c']
            scalar __se  = _se[`c']
            scalar __t90 = invttail(`df', 0.05)
            scalar __t95 = invttail(`df', 0.025)
            scalar __p   = 2 * ttail(`df', abs(__b / __se))
            * Check against r(table) (95% level, t with e(df_r))
            local col = colnumb(`T', "`c'")
            assert reldif(__b, `T'[1, `col']) < 1e-12
            assert reldif(__b - __t95 * __se, `T'[5, `col']) < 1e-10
            assert reldif(__b + __t95 * __se, `T'[6, `col']) < 1e-10
            assert reldif(__p, `T'[4, `col']) < 1e-8
            file write `fh' `"`y',"`lab'",`unit',"`arm'","'
            foreach v in b se {
                local s = strtrim(string(__`v', "%18.0g"))
                file write `fh' "`s',"
            }
            local s1 = strtrim(string(__b - __t90 * __se, "%18.0g"))
            local s2 = strtrim(string(__b + __t90 * __se, "%18.0g"))
            local s3 = strtrim(string(__b - __t95 * __se, "%18.0g"))
            local s4 = strtrim(string(__b + __t95 * __se, "%18.0g"))
            local s5 = strtrim(string(__p, "%18.0g"))
            file write `fh' "`s1',`s2',`s3',`s4',`s5',`N',`df'" _n
        }
    }
    file close `fh'
    scalar drop __b __se __t90 __t95 __p
    di as txt "fig_est_csv: wrote `i' models to `file'"
end


/*******************************************************************************
* 3.-4. Figures (main and appendix): moved to R on 2026-10-06
*******************************************************************************/
* All data figures (Figures 3, 4, 5, A2, A3) are drawn in R by
* scripts/03_figures.R, which run.do calls after this script.
* Stata remains the only source of estimates: the coefficients plotted in
* Figures 4 and 5 are exported at full precision to
*   results/intermediate/fig_main_effects_estimates.csv  (after Table A9)
*   results/intermediate/fig_persistence_estimates.csv   (after Table A10)
* from the same stored models that produce Tables A9 and A10.
* Figures 3, A2 and A3 are descriptive and read processed/survey_explearning.dta.


/*******************************************************************************
* 5. Appendix tables: descriptives, balance, attrition, main results
*******************************************************************************/

*------------------------------------------------------------------------------*
* Table A3
* Average socio-economic sample characteristics
*------------------------------------------------------------------------------*

estpost summarize gender_female educ_level_low educ_level_mid educ_level_high age ///
    years_residence_com role_gov trust_high income_employed income_farming ///
    income_business income_remittances food_insec_month adapt_effort_no respon_external ///
    if followup == 0

esttab using "$projectdir/results/tables/TableA3_sample_characteristics.rtf", replace ///
    cells("mean(fmt(2)) sd(fmt(2)) count") collabels("Mean" "SD" "N") ///
    nomtitle nonumber noobs label
	
*------------------------------------------------------------------------------*
* Table A4
* Perceived challenges in the community today and in 20 years
*------------------------------------------------------------------------------*
eststo clear

estpost summarize severity1_unempl severity1_poverty severity1_climate ///
                  severity1_electricity severity1_crime severity1_health ///
                  severity1_landuse severity1_economy severity1_corruption ///
                  severity1_youth if followup==0
eststo today
esttab today using "$projectdir/results/tables/TableA4_severity_today.rtf", ///
    cells("mean(fmt(2)) sd(fmt(2)) count(fmt(0))") ///
    label noobs nonumber nomtitle replace


estpost summarize severity2_unempl severity2_climate severity2_poverty ///
                  severity2_health severity2_corruption severity2_crime ///
                  severity2_youth severity2_economy severity2_landuse ///
                  severity2_childabuse severity2_electricity if followup==0
eststo future
esttab future using "$projectdir/results/tables/TableA4_severity_future.rtf", ///
    cells("mean(fmt(2)) sd(fmt(2)) count(fmt(0))") ///
    label noobs nonumber nomtitle replace
	
*------------------------------------------------------------------------------*
* Table A5
* Balance table of socio-economic characteristics across treatment groups
*------------------------------------------------------------------------------*
iebaltab gender_female  age_above34 married educ_level_low educ_level_mid  educ_level_high role_gov if followup==0, vce(robust) grpvar(time_treat) rowvarlabels format(%9.2f) savexlsx("$projectdir/results/tables/TableA5_balance_treatment.xlsx") replace

*------------------------------------------------------------------------------*
* Table A6
* Attrition rates by treatment arm
*------------------------------------------------------------------------------*

preserve
keep if followup == 0

    quietly tab time_treat attrited, chi2
    local p : display %5.3f r(p)

    tempname mem
    tempfile a6
    postfile `mem' str30 treatment_arm int N str18 returned str18 attrited using `a6', replace

    * Overall
    quietly count
    local N = r(N)
    quietly count if attrited == 0
    local nret = r(N)
    quietly count if attrited == 1
    local nattr = r(N)
    local pret  : display %5.2f 100*`nret'/`N'
    local pattr : display %5.2f 100*`nattr'/`N'

    post `mem' ("Overall") (`N') ("`nret' (`pret'%)") ("`nattr' (`pattr'%)")

    * By treatment arm
    levelsof time_treat, local(levels)
    foreach t of local levels {
        local lab : label (time_treat) `t'
        quietly count if time_treat == `t'
        local N = r(N)
        quietly count if time_treat == `t' & attrited == 0
        local nret = r(N)
        quietly count if time_treat == `t' & attrited == 1
        local nattr = r(N)
        local pret  : display %5.2f 100*`nret'/`N'
        local pattr : display %5.2f 100*`nattr'/`N'

        post `mem' ("`lab'") (`N') ("`nret' (`pret'%)") ("`nattr' (`pattr'%)")
    }

    post `mem' ("p-value (chi2 test)") (.) ("") ("`p'")
    postclose `mem'

    use `a6', clear
    export excel using "$projectdir/results/tables/TableA6_attrition_rates.xlsx", firstrow(variables) replace

restore

*------------------------------------------------------------------------------*
* Table A7
* Balance table by attrition status
*------------------------------------------------------------------------------*

iebaltab gender_female  age_above34 married educ_level_low educ_level_mid  educ_level_high role_gov if followup == 0, grpvar(attrited) vce(robust) rowvarlabels format(%9.2f) savexlsx("$projectdir/results/tables/TableA7_balance_attrition.xlsx") replace

*------------------------------------------------------------------------------*
* Table A8
* Pairwise t-tests for outcome variables
*------------------------------------------------------------------------------*
* Descriptive t-tests use the 9 main outcomes; threat appraisal is reported
* only in Table A23 (decisions.md, 2026-10-06, appendix-table refresh)
iebaltab $outcomes if followup == 0, grpvar(time_treat) vce(robust) ftest rowvarlabels ///
    format(%9.2f) savexlsx("$projectdir/results/tables/TableA8_pairwise_ttests.xlsx") replace

*------------------------------------------------------------------------------*
* Table A9
* Main average treatment effects
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    
    * Without controls
    qui reg `y' i.time_treat i.site_ID if followup == 0, vce(cluster site_ID)
    qui test 2.time_treat = 1.time_treat
    estadd scalar F_t2t1 = r(F)
    estadd scalar p_t2t1 = r(p)
    eststo `y'_nc

    * With controls
    qui reg `y' i.time_treat $controls i.site_ID if followup == 0, vce(cluster site_ID)
    qui test 2.time_treat = 1.time_treat
    estadd scalar F_t2t1 = r(F)
    estadd scalar p_t2t1 = r(p)
    eststo `y'_c
}

* Build model list in outcome order
local models
foreach y of global outcomes {
    local models `models' `y'_nc `y'_c
}

esttab `models' ///
    using "$projectdir/results/tables/TableA9_main_ATE.rtf", replace ///
    se(%4.2f) b(%4.2f) star(* 0.10 ** 0.05 *** 0.01) label ///
    keep(1.time_treat 2.time_treat gender_female age_above34 married educ_level role_gov _cons) ///
    stats(N r2_a F_t2t1 p_t2t1, fmt(0 3 2 3) labels("Observations" "Adj. R-squared" "F-test: T2 = T1" "p-value: T2 = T1")) ///
    mgroups($mt_long, pattern(1 0) span)

* Figure 4 estimates (R: scripts/03_figures.R): the "with controls" models of
* Table A9, coefficients 1.time_treat (T1) and 2.time_treat (T2).
local figmodels
foreach y of global outcomes {
    local figmodels `figmodels' `y'_c
}
fig_est_csv, models(`figmodels') coefs(1.time_treat 2.time_treat) arms(T1 T2) ///
    labels($fig_labels) file("$projectdir/results/intermediate/fig_main_effects_estimates.csv")

*------------------------------------------------------------------------------*
* Table A10
* Within-subject time trends eight months after the intervention (T2 group)
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.balanced_followup $controls i.site_ID if time_treat == 2, vce(cluster ind_ID)
    eststo `y'_p
}

local models
foreach y of global outcomes {
    local models `models' `y'_p
}

esttab `models' ///
       using "$projectdir/results/tables/TableA10_persistence_T2.rtf", replace ///
	   star(* 0.10 ** 0.05 *** 0.01) se(%4.2f) b(%4.2f) label ///
	   keep(1.balanced_followup gender_female age_above34 married educ_level role_gov _cons) ///
stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at individual level including control variables (unbalanced socio-economic characteristics); standard errors in parentheses; * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

* Figure 5 estimates (R: scripts/03_figures.R): the Table A10 models,
* coefficient 1.balanced_followup.
fig_est_csv, models(`models') coefs(1.balanced_followup) ///
    arms("Follow-up vs post-workshop") ///
    labels($fig_labels) file("$projectdir/results/intermediate/fig_persistence_estimates.csv")

/*******************************************************************************
* 6. Appendix tables: heterogeneity
*******************************************************************************/

*------------------------------------------------------------------------------*
* Table A11
* Heterogeneous effects by gender
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.gender_female age_above34 married educ_level role_gov i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_g
}

local models
foreach y of global outcomes {
    local models `models' `y'_g
}

esttab `models' ///
       using "$projectdir/results/tables/TableA11_heterogeneity_gender.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.gender_female 1.time_treat#1.gender_female 2.time_treat#1.gender_female age_above34 married educ_level role_gov _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f) b(%4.2f) stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

*------------------------------------------------------------------------------*
* Table A12
* Heterogeneous effects by age
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.age_above34 gender_female married educ_level role_gov i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_a
}

local models
foreach y of global outcomes {
    local models `models' `y'_a
}

esttab `models' ///
       using "$projectdir/results/tables/TableA12_heterogeneity_age.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.age_above34 1.time_treat#1.age_above34 2.time_treat#1.age_above34 gender_female married educ_level role_gov _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f)  b(%4.2f)   stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

*------------------------------------------------------------------------------*
* Table A13
* Heterogeneous effects by education
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.educ_level_high gender_female age_above34 married educ_level role_gov i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_e
}

local models
foreach y of global outcomes {
    local models `models' `y'_e
}

esttab `models' ///
       using "$projectdir/results/tables/TableA13_heterogeneity_education.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.educ_level_high 1.time_treat#1.educ_level_high 2.time_treat#1.educ_level_high gender_female age_above34 married educ_level role_gov _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f)  b(%4.2f)   stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

*------------------------------------------------------------------------------*
* Table A14
* Heterogeneous effects by socio-economic status
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.SES_above_median gender_female age_above34 married educ_level role_gov i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_s
}

local models
foreach y of global outcomes {
    local models `models' `y'_s
}

esttab `models' ///
       using "$projectdir/results/tables/TableA14_heterogeneity_ses.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.SES_above_median 1.time_treat#1.SES_above_median 2.time_treat#1.SES_above_median gender_female age_above34 married educ_level role_gov _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f)  b(%4.2f)   stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

*------------------------------------------------------------------------------*
* Table A15
* Heterogeneous effects by community leadership
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.role_gov gender_female age_above34 married educ_level i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_l
}

local models
foreach y of global outcomes {
    local models `models' `y'_l
}

esttab `models' ///
       using "$projectdir/results/tables/TableA15_heterogeneity_leadership.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.role_gov 1.time_treat#1.role_gov 2.time_treat#1.role_gov gender_female age_above34 married educ_level _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f)  b(%4.2f)   stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))
	   
*------------------------------------------------------------------------------*
* Table A16
* Heterogeneous effects by receiving framing during the workshop day
*------------------------------------------------------------------------------*
eststo clear
foreach y of varlist $outcomes {
    qui reg `y' i.time_treat##i.framing gender_female age_above34 married educ_level role_gov i.site_ID ///
        if followup == 0, vce(cluster site_ID)
    eststo `y'_f
}

local models
foreach y of global outcomes {
    local models `models' `y'_f
}

esttab `models' ///
       using "$projectdir/results/tables/TableA16_heterogeneity_framing.rtf", replace ///
       keep(1.time_treat 2.time_treat 1.framing 1.time_treat#1.framing 2.time_treat#1.framing ///
            gender_female age_above34 married educ_level role_gov _cons) star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f)  b(%4.2f)   stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared")) addnotes("Notes: Estimates are from linear regression models with site fixed effects and standard errors clustered at site level. * p < 0.10, ** p < 0.05, *** p < 0.01.") mtitles($mt_long) varlabels(,elist(weight:_cons "{break}{hline @width}"))

*------------------------------------------------------------------------------*
* Table A17
* Between-subject comparison by meditation treatment
*------------------------------------------------------------------------------*

eststo clear
foreach y of varlist $outcomes {
	
	* Without controls
    qui reg `y' i.meditation if time_treat == 1 & followup == 0, vce(cluster site_ID)
    eststo `y'_m_nc
    
	* With controls
    qui reg `y' i.meditation $controls if time_treat == 1 & followup == 0, vce(cluster site_ID)
    eststo `y'_m_c
}

* Build model list in outcome order
local models
foreach y of global outcomes {
    local models `models' `y'_m_nc `y'_m_c
}

esttab `models' ///
    using "$projectdir/results/tables/TableA17_meditation_comparison.rtf", replace ///
    keep(1.meditation gender_female age_above34 married educ_level role_gov _cons) ///
    star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f) b(%4.2f) ///
    stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared"))

/*******************************************************************************
* 7. Appendix tables: robustness
*******************************************************************************/

*------------------------------------------------------------------------------*
* Table A18
* Placebo outcome tests:
* 	These variables should NOT be affected by the game/workshop.
* 	- ladder_today: self-assessed current position on ladder of life (1-10)
* 	- food_insec_month: food insecurity at least monthly (general survey, binary)
* 	- ladder_parents: self-placement of parents on the ladder of life (0-10)
* 	> A significant treatment coefficient would flag balance problems or
* 	  demand contamination.
*------------------------------------------------------------------------------*
eststo clear
foreach y in ladder_today food_insec_month ladder_parents {
    qui reg `y' i.time_treat $controls i.site_ID if followup == 0, vce(cluster site_ID)
    eststo placebo_`y'
}

esttab placebo_ladder_today placebo_food_insec_month placebo_ladder_parents using "$projectdir/results/tables/TableA18_placebo_tests.rtf", replace ///
    keep(1.time_treat 2.time_treat) ///
    star(* 0.10 ** 0.05 *** 0.01) label se(%4.2f) b(%4.2f) ///
    stats(N r2_a, fmt(0 3) labels("Observations" "Adj. R-squared"))

*------------------------------------------------------------------------------*
* Tables A19
* Wild cluster bootstrap p-values and BH q-values:
* 	With only 26 clusters, conventional cluster-robust SEs may over-reject.
* 	Wild cluster bootstrap (Cameron, Gelbach & Miller 2008; Roodman et al.
* 	2019) provides asymptotic refinement for more reliable p-values.
*------------------------------------------------------------------------------*

cap which boottest
if _rc {
    ssc install boottest, replace
}



* Matrix to store results: rows = outcomes, cols = conv_p_T1, wcb_p_T1, conv_p_T2, wcb_p_T2
local nout : word count $outcomes
matrix WCB_immediate = J(`nout', 4, .)
matrix colnames WCB_immediate = "Conv_p_T1" "WCB_p_T1" "Conv_p_T2" "WCB_p_T2"
local rownames ""

local i = 0
foreach v of varlist $outcomes {
    local ++i

    reg `v' i.time_treat $controls i.site_ID if followup==0, vce(cluster site_ID)

    * Conventional p-values from regression
    matrix WCB_immediate[`i', 1] = 2 * ttail(e(df_r), abs(_b[1.time_treat] / _se[1.time_treat]))
    matrix WCB_immediate[`i', 3] = 2 * ttail(e(df_r), abs(_b[2.time_treat] / _se[2.time_treat]))

    * Wild cluster bootstrap for T1 (after game)
    boottest 1.time_treat, $wcb_opts
    matrix WCB_immediate[`i', 2] = r(p)

    * Wild cluster bootstrap for T2 (after game+workshop)
    boottest 2.time_treat, $wcb_opts
    matrix WCB_immediate[`i', 4] = r(p)

    local rownames `rownames' `v'
}

matrix rownames WCB_immediate = `rownames'
matlist WCB_immediate, format(%6.4f) title("Immediate Effects: Conventional vs. Wild Cluster Bootstrap p-values")

* Export WCB results to RTF
* Immediate effects
eststo clear
local i = 0
foreach v of varlist $outcomes {
    local ++i
    reg `v' i.time_treat $controls i.site_ID if followup==0, vce(cluster site_ID)
    estadd scalar wcb_p_t1 = WCB_immediate[`i', 2]
    estadd scalar wcb_p_t2 = WCB_immediate[`i', 4]
    eststo wcb`i'
}

local wcbmodels
forvalues j = 1/`: word count $outcomes' {
    local wcbmodels `wcbmodels' wcb`j'
}
esttab `wcbmodels' ///
    using "$projectdir/results/tables/TableA19_wcb_immediate.rtf", replace ///
    se(%4.2f) b(%4.2f) star(* 0.10 ** 0.05 *** 0.01) label ///
    keep(1.time_treat 2.time_treat) ///
    stats(wcb_p_t1 wcb_p_t2 N r2_a, fmt(2 2 0 2) ///
        labels("WCB p-value: T1" "WCB p-value: T2" "Observations" "Adj. R-squared")) ///
    addnotes("Notes: Wild cluster bootstrap p-values (9,999 replications) using boottest." ///
             "Roodman et al. (2019). Clusters: site_ID (26 clusters).") ///
    mtitles($mt_short)


*------------------------------------------------------------------------------*
* Tables A20
* Wild cluster bootstrap p-values and BH q-values:
* 	With only 26 clusters, conventional cluster-robust SEs may over-reject.
* 	Wild cluster bootstrap (Cameron, Gelbach & Miller 2008; Roodman et al.
* 	2019) provides asymptotic refinement for more reliable p-values.
*------------------------------------------------------------------------------*

local nout : word count $outcomes
matrix WCB_persist = J(`nout', 2, .)
matrix colnames WCB_persist = "Conv_p" "WCB_p"
local rownames ""

local i = 0
foreach v of varlist $outcomes {
    local ++i

    * NOTE: Main persistence spec (Table A10 / Figure 5) clusters at ind_ID
    * (within-subject panel). Here we cluster at site_ID for WCB because
    * site is the level where the few-cluster problem bites (26 clusters).
    * Conventional p-values in this table are therefore not directly comparable
    * to Table A10.
    reg `v' i.balanced_followup $controls i.site_ID if time_treat==2, vce(cluster site_ID)

    matrix WCB_persist[`i', 1] = 2 * ttail(e(df_r), abs(_b[1.balanced_followup] / _se[1.balanced_followup]))

    boottest 1.balanced_followup, $wcb_opts
    matrix WCB_persist[`i', 2] = r(p)

    local rownames `rownames' `v'
}

matrix rownames WCB_persist = `rownames'
matlist WCB_persist, format(%6.4f) title("Persistence Effects: Conventional vs. Wild Cluster Bootstrap p-values")


* Export WCB persistence to RTF
eststo clear
local i = 0
foreach v of varlist $outcomes {
    local ++i
    reg `v' i.balanced_followup $controls i.site_ID if time_treat==2, vce(cluster site_ID)
    estadd scalar wcb_p = WCB_persist[`i', 2]
    eststo wcbp`i'
}

local wcbpmodels
forvalues j = 1/`: word count $outcomes' {
    local wcbpmodels `wcbpmodels' wcbp`j'
}
esttab `wcbpmodels' ///
    using "$projectdir/results/tables/TableA20_wcb_persistence.rtf", replace ///
    se(%4.2f) b(%4.2f) star(* 0.10 ** 0.05 *** 0.01) label ///
    keep(1.balanced_followup) ///
    stats(wcb_p N r2_a, fmt(2 0 2) ///
        labels("WCB p-value" "Observations" "Adj. R-squared")) ///
    addnotes("Notes: Wild cluster bootstrap p-values (9,999 replications) using boottest." ///
             "Roodman et al. (2019). Clusters: site_ID (26 clusters)." ///
             "Sample: T2 participants interviewed post-workshop and at 8-month follow-up.") ///
    mtitles($mt_short)




*------------------------------------------------------------------------------*
* Tables A21
* Oster delta:
* 	how strong selection on unobservables must be (relative to observables)
*	to explain away the treatment effect. delta > 1 means
* 	unobservables would need more explanatory power than observables.
* 	Rmax = min(1.3 * R2_full, 1) following Oster's recommendation.
*------------------------------------------------------------------------------*
cap which psacalc
if _rc {
    ssc install psacalc, replace
}

local nout : word count $outcomes
matrix OSTER_immediate = J(`nout', 4, .)
matrix colnames OSTER_immediate = "delta_T1" "delta_T2" "R2_short" "R2_full"
local rownames ""

local i = 0
foreach v of varlist $outcomes {
    local ++i

    * Short regression (treatment + site FE only)
    qui reg `v' i.time_treat i.site_ID if followup==0
    local r2_short = e(r2)

    * Full regression (treatment + controls + site FE)
    qui reg `v' i.time_treat $controls i.site_ID if followup==0
    local r2_full = e(r2)
    local rmax = min(1.3 * `r2_full', 1)

    matrix OSTER_immediate[`i', 3] = `r2_short'
    matrix OSTER_immediate[`i', 4] = `r2_full'

    * Delta for T1 (after game)
    cap psacalc delta 1.time_treat, rmax(`rmax') mcontrol($controls)
    if !_rc {
        matrix OSTER_immediate[`i', 1] = r(delta)
    }
    else {
        matrix OSTER_immediate[`i', 1] = .
    }

    * Delta for T2 (after game+workshop)
    cap psacalc delta 2.time_treat, rmax(`rmax') mcontrol($controls)
    if !_rc {
        matrix OSTER_immediate[`i', 2] = r(delta)
    }
    else {
        matrix OSTER_immediate[`i', 2] = .
    }

    local rownames `rownames' `v'
}

matrix rownames OSTER_immediate = `rownames'
matlist OSTER_immediate, format(%8.3f) title("Oster (2019) delta -- Immediate Effects (Rmax = 1.3 * R2_full)")

* Export Oster immediate to RTF
esttab matrix(OSTER_immediate, fmt(%8.2f)) ///
    using "$projectdir/results/tables/TableA21_oster_immediate.rtf", replace ///
    title("Oster (2019) delta -- Immediate Effects") ///
    addnotes("Notes: delta = ratio of selection on unobservables to selection on observables" ///
             "needed to drive the treatment coefficient to zero. |delta| > 1 is the standard" ///
             "benchmark (Oster 2019, QJE). Rmax = min(1.3 * R2_full, 1)." ///
             "Controls: gender, age, education, marital status, community leadership." ///
             "Negative delta means controls increased the coefficient." ///
             "Caveat: The Oster (2019) framework assumes continuous outcomes;" ///
             "results for binary dummies (empathy, imagination, approval, concern," ///
             "info impact, info strategy) should be interpreted with caution.")


*------------------------------------------------------------------------------*
* Tables A22
* Oster delta:
* 	how strong selection on unobservables must be (relative to observables)
*	to explain away the treatment effect. delta > 1 means
* 	unobservables would need more explanatory power than observables.
* 	Rmax = min(1.3 * R2_full, 1) following Oster's recommendation.
*------------------------------------------------------------------------------*

local nout : word count $outcomes
matrix OSTER_persist = J(`nout', 3, .)
matrix colnames OSTER_persist = "delta" "R2_short" "R2_full"
local rownames ""

local i = 0
foreach v of varlist $outcomes {
    local ++i

    * Short regression
    qui reg `v' i.balanced_followup i.site_ID if time_treat==2
    local r2_short = e(r2)

    * Full regression
    qui reg `v' i.balanced_followup $controls i.site_ID if time_treat==2
    local r2_full = e(r2)
    local rmax = min(1.3 * `r2_full', 1)

    matrix OSTER_persist[`i', 2] = `r2_short'
    matrix OSTER_persist[`i', 3] = `r2_full'

    cap psacalc delta 1.balanced_followup, rmax(`rmax') mcontrol($controls)
    if !_rc {
        matrix OSTER_persist[`i', 1] = r(delta)
    }
    else {
        matrix OSTER_persist[`i', 1] = .
    }

    local rownames `rownames' `v'
}

matrix rownames OSTER_persist = `rownames'
matlist OSTER_persist, format(%8.3f) title("Oster (2019) delta -- Persistence Effects (Rmax = 1.3 * R2_full)")

* Export Oster persistence to RTF
esttab matrix(OSTER_persist, fmt(%8.2f)) ///
    using "$projectdir/results/tables/TableA22_oster_persistence.rtf", replace ///
    title("Oster (2019) delta -- Persistence Effects") ///
    addnotes("Notes: delta = ratio of selection on unobservables to selection on observables" ///
             "needed to drive the treatment coefficient to zero. |delta| > 1 is the standard" ///
             "benchmark (Oster 2019, QJE). Rmax = min(1.3 * R2_full, 1)." ///
             "Controls: gender, age, education, marital status, community leadership." ///
             "Missing (.) means coefficient was unchanged by controls (R2 barely moved)." ///
             "Sample: T2 participants, post-workshop vs. 8-month follow-up." ///
             "Caveat: The Oster (2019) framework assumes continuous outcomes;" ///
             "results for binary dummies should be interpreted with caution.")



/*******************************************************************************
* 8. T2 vs T1 contrast (all outcomes) and threat appraisal appendix table
*******************************************************************************/

*------------------------------------------------------------------------------*
* Table A24
* Difference between T2 (game + workshop) and T1 (game only), main specification
* 	H0: _b[2.time_treat] = _b[1.time_treat]
* 	Conventional cluster-robust F-test (site_ID clusters) and wild cluster
* 	bootstrap p-value using the same boottest options as Tables A19/A20
* 	($wcb_opts). Rows 1-9: main outcomes; last row: threat appraisal
* 	(reported in Table A23, kept in the CSV for completeness).
*------------------------------------------------------------------------------*
local nall : word count $outcomes $outcome_threat
matrix T2T1 = J(`nall', 8, .)
matrix colnames T2T1 = b_T1 b_T2 diff F df1 df2 p_conv p_wcb

local i = 0
foreach v of varlist $outcomes $outcome_threat {
    local ++i
    qui reg `v' i.time_treat $controls i.site_ID if followup == 0, vce(cluster site_ID)
    matrix T2T1[`i', 1] = _b[1.time_treat]
    matrix T2T1[`i', 2] = _b[2.time_treat]
    matrix T2T1[`i', 3] = _b[2.time_treat] - _b[1.time_treat]
    test 2.time_treat = 1.time_treat
    matrix T2T1[`i', 4] = r(F)
    matrix T2T1[`i', 5] = r(df)
    matrix T2T1[`i', 6] = r(df_r)
    matrix T2T1[`i', 7] = r(p)
    boottest (2.time_treat = 1.time_treat), $wcb_opts
    matrix T2T1[`i', 8] = r(p)
}
matrix rownames T2T1 = $outcomes $outcome_threat
matlist T2T1, format(%12.6f) title("T2 vs T1 contrast (main specification)")

* Full-precision CSV (main outcomes + threat appraisal)
preserve
    clear
    svmat double T2T1, names(col)
    gen str32 outcome = ""
    local rn : rownames T2T1
    forvalues j = 1/`nall' {
        local v : word `j' of `rn'
        qui replace outcome = "`v'" in `j'
    }
    gen byte in_main_set = outcome != "$outcome_threat"
    order outcome in_main_set b_T1 b_T2 diff F df1 df2 p_conv p_wcb
    rename (F p_conv p_wcb) (F_stat p_conventional p_wcb)
    format b_T1 b_T2 diff F_stat p_conventional p_wcb %20.15f
    format df1 df2 %3.0f
    export delimited using "$projectdir/results/tables/TableA24_T2_vs_T1.csv", datafmt replace
restore

* RTF: main outcomes only
local nmain : word count $outcomes
matrix T2T1_main = T2T1[1..`nmain', 1...]
esttab matrix(T2T1_main, fmt(%4.2f %4.2f %4.2f %4.2f %3.0f %3.0f %5.3f %5.3f)) ///
    using "$projectdir/results/tables/TableA24_T2_vs_T1.rtf", replace ///
    title("Difference between T2 (game + workshop) and T1 (game only)") ///
    mlabels(none) ///
    collabels("T1" "T2" "T2 - T1" "F" "df1" "df2" "p-value" "WCB p-value") ///
    varlabels(z_selfeff "Self-efficacy" z_outeff "Outcome-efficacy" z_costs "Perceived Costs" ///
              intergen_empathy_dum "Empathy toward future generation" ///
              intergen_image_dum "Imagination of future generations" ///
              intergen_approval_dum "Care about today's & future's social approval" ///
              intergen_concern_dum "Consideration of immediate & future concerns" ///
              info_impact_dum "Interest in information about climate impacts" ///
              info_strat_dum "Interest in information about adaptation strategies") ///
    addnotes("Notes: T1 and T2 are the coefficients on 1.time_treat and 2.time_treat from the main" ///
             "specification (site fixed effects, controls, standard errors clustered at site level," ///
             "26 clusters). F-test of H0: T2 = T1 with df1 and df2 as shown. WCB p-value: wild cluster" ///
             "bootstrap (boottest; 9,999 replications, Rademacher weights, seed 12345, site clusters).")

*------------------------------------------------------------------------------*
* Table A23
* Threat appraisal (pre-registered outcome, reported outside the main set)
* 	Column 1: main specification (workshop day; site FE, controls, site clusters)
* 	Column 2: persistence specification (T2 participants; ind_ID clusters,
* 	          as in Table A10). WCB p-value for persistence uses site_ID
* 	          clusters, as in Table A20.
*------------------------------------------------------------------------------*
matrix WCB_threat = J(1, 4, .)
matrix colnames WCB_threat = "WCB_p_T1" "WCB_p_T2" "WCB_p_T2vT1" "WCB_p_persist"

* WCB persistence p-value (site_ID clusters, as in Table A20)
qui reg $outcome_threat i.balanced_followup $controls i.site_ID if time_treat == 2, vce(cluster site_ID)
boottest 1.balanced_followup, $wcb_opts
matrix WCB_threat[1, 4] = r(p)

eststo clear

* (1) Immediate effects, main specification
reg $outcome_threat i.time_treat $controls i.site_ID if followup == 0, vce(cluster site_ID)
boottest 1.time_treat, $wcb_opts
matrix WCB_threat[1, 1] = r(p)
boottest 2.time_treat, $wcb_opts
matrix WCB_threat[1, 2] = r(p)
* T2 vs T1 WCB p-value taken from the Table A24 loop (same call, same seed)
matrix WCB_threat[1, 3] = T2T1[`nall', 8]
test 2.time_treat = 1.time_treat
estadd scalar F_t2t1     = r(F)
estadd scalar p_t2t1     = r(p)
estadd scalar wcb_p_t1   = WCB_threat[1, 1]
estadd scalar wcb_p_t2   = WCB_threat[1, 2]
estadd scalar wcb_p_t2t1 = WCB_threat[1, 3]
eststo thr_imm

* (2) Persistence, T2 participants (spec of Table A10)
reg $outcome_threat i.balanced_followup $controls i.site_ID if time_treat == 2, vce(cluster ind_ID)
estadd scalar wcb_p_pers = WCB_threat[1, 4]
eststo thr_pers

matlist WCB_threat, format(%12.6f) title("Threat appraisal: WCB p-values")

esttab thr_imm thr_pers ///
    using "$projectdir/results/tables/TableA23_threat_appraisal.rtf", replace ///
    se(%4.2f) b(%4.2f) star(* 0.10 ** 0.05 *** 0.01) label ///
    keep(1.time_treat 2.time_treat 1.balanced_followup gender_female age_above34 married educ_level role_gov _cons) ///
    stats(N r2_a F_t2t1 p_t2t1 wcb_p_t1 wcb_p_t2 wcb_p_t2t1 wcb_p_pers, fmt(0 3 2 3 3 3 3 3) ///
        labels("Observations" "Adj. R-squared" "F-test: T2 = T1" "p-value: T2 = T1" ///
               "WCB p-value: T1" "WCB p-value: T2" "WCB p-value: T2 = T1" "WCB p-value: 8-month follow-up")) ///
    mtitles("Threat appraisal: immediate" "Threat appraisal: persistence (T2)") ///
    addnotes("Notes: Column 1 uses the main specification (site fixed effects, controls, standard errors" ///
             "clustered at site level). Column 2 uses the persistence specification of Table A10 (T2" ///
             "participants, standard errors clustered at individual level); its WCB p-value clusters at site" ///
             "level as in Table A20. WCB: wild cluster bootstrap (boottest; 9,999 replications, Rademacher" ///
             "weights, seed 12345). * p < 0.10, ** p < 0.05, *** p < 0.01.")


/*******************************************************************************
* 9. Multiple hypothesis testing -- Benjamini-Hochberg (FDR), Table A19
*******************************************************************************/

*------------------------------------------------------------------------------*
* Benjamini-Hochberg adjusted p-values (q-values) on WCB p-values, within
* outcome families. Two versions:
* 	Main (Table A19, TableA19_mht_bh_qvalues.xlsx):
*   	Family 1: self-efficacy, outcome-efficacy, perceived costs   (3)
*   	Family 2: empathy, imagination, approval, concern           (4)
*   	Family 3: info_impact, info_strat                           (2)
* 	Comparison (TableA19b_mht_bh_4outcome_family.xlsx; pre-registered family):
*   	Family 1: threat appraisal + the 3 outcomes above            (4)
*   	Families 2 and 3 unchanged.
* 	q_i = min over {j in family: p_j >= p_i} of min(1, m * p_j / rank_j),
* 	rank with ties at the largest rank (= R's p.adjust(method = "BH")).
*------------------------------------------------------------------------------*

cap program drop bh_q
program define bh_q
    syntax varname(numeric), FAMily(varname numeric) GENerate(name) RAW(name)
    * raw(): min(1, m * p / rank) before the step-up monotonicity step
    tempvar m r
    qui gen double `m' = .
    qui gen double `r' = .
    qui gen double `raw' = .
    qui gen double `generate' = .
    local N = _N
    forvalues i = 1/`N' {
        if !missing(`family'[`i']) & !missing(`varlist'[`i']) {
            qui count if `family' == `family'[`i'] & !missing(`varlist')
            qui replace `m' = r(N) in `i'
            qui count if `family' == `family'[`i'] & `varlist' <= `varlist'[`i'] & !missing(`varlist')
            qui replace `r' = r(N) in `i'
            qui replace `raw' = min(1, `varlist' * `m' / `r') in `i'
        }
    }
    forvalues i = 1/`N' {
        if !missing(`raw'[`i']) {
            qui summarize `raw' if `family' == `family'[`i'] & `varlist' >= `varlist'[`i'] & !missing(`raw'), meanonly
            qui replace `generate' = r(min) in `i'
        }
    }
end

local nmain : word count $outcomes

preserve
clear
set obs `= `nmain' + 1'

gen int    order   = _n
gen str32  outcome = ""
gen double p_t1 = .
gen double p_t2 = .
gen double p_persist = .

* Row 1: threat appraisal; rows 2..: main outcomes in $outcomes order
replace outcome   = "$outcome_threat" in 1
replace p_t1      = WCB_threat[1, 1] in 1
replace p_t2      = WCB_threat[1, 2] in 1
replace p_persist = WCB_threat[1, 4] in 1
forvalues j = 1/`nmain' {
    local v : word `j' of $outcomes
    replace outcome   = "`v'" in `= `j' + 1'
    replace p_t1      = WCB_immediate[`j', 2] in `= `j' + 1'
    replace p_t2      = WCB_immediate[`j', 4] in `= `j' + 1'
    replace p_persist = WCB_persist[`j', 2] in `= `j' + 1'
}

* Family assignments
gen byte family_main = .
replace family_main = 1 if inlist(outcome, "z_selfeff", "z_outeff", "z_costs")
replace family_main = 2 if inlist(outcome, "intergen_empathy_dum", "intergen_image_dum", "intergen_approval_dum", "intergen_concern_dum")
replace family_main = 3 if inlist(outcome, "info_impact_dum", "info_strat_dum")
gen byte family_comp = family_main
replace family_comp = 1 if outcome == "$outcome_threat"

foreach arm in t1 t2 persist {
    bh_q p_`arm', family(family_main) generate(q_`arm'_main) raw(qraw_`arm'_main)
    bh_q p_`arm', family(family_comp) generate(q_`arm'_comp) raw(qraw_`arm'_comp)
}

sort order
list outcome family_main family_comp p_t1 q_t1_main q_t1_comp p_t2 q_t2_main q_t2_comp p_persist q_persist_main q_persist_comp, noobs abbreviate(14)

* Full-precision CSV, both versions side by side
format p_* q_* qraw_* %20.15f
export delimited outcome family_main family_comp ///
    p_t1 q_t1_main q_t1_comp p_t2 q_t2_main q_t2_comp p_persist q_persist_main q_persist_comp ///
    qraw_t1_main qraw_t1_comp qraw_t2_main qraw_t2_comp qraw_persist_main qraw_persist_comp ///
    using "$projectdir/results/intermediate/TableA19_bh_main_vs_4outcome_family.csv", datafmt replace

* Matrix of main-version q-values (rows in $outcomes order) for the RTF table
matrix BH_main = J(`nmain', 2, .)
matrix colnames BH_main = "bh_q_t1" "bh_q_t2"
forvalues j = 1/`nmain' {
    matrix BH_main[`j', 1] = q_t1_main[`j' + 1]
    matrix BH_main[`j', 2] = q_t2_main[`j' + 1]
}

* Readable labels
gen str40 outcome_label = ""
replace outcome_label = "Threat appraisal" if outcome == "z_threat"
replace outcome_label = "Self-efficacy"   if outcome == "z_selfeff"
replace outcome_label = "Outcome-efficacy" if outcome == "z_outeff"
replace outcome_label = "Perceived costs" if outcome == "z_costs"
replace outcome_label = "Empathy"         if outcome == "intergen_empathy_dum"
replace outcome_label = "Imagination"     if outcome == "intergen_image_dum"
replace outcome_label = "Approval"        if outcome == "intergen_approval_dum"
replace outcome_label = "Concern"         if outcome == "intergen_concern_dum"
replace outcome_label = "Info: impact"    if outcome == "info_impact_dum"
replace outcome_label = "Info: strategy"  if outcome == "info_strat_dum"
label var outcome_label "Outcome"

* Export one xlsx per version, same layout as the previous Table A19 BH file
foreach ver in main comp {
    tempfile bhver
    save `bhver', replace

    keep if !missing(family_`ver')
    gen family = family_`ver'

    gen str32 family_label = ""
    if "`ver'" == "main" replace family_label = "Perceived behavior control" if family == 1
    if "`ver'" == "comp" replace family_label = "Risk perceptions"           if family == 1
    replace family_label = "Intergenerational norms" if family == 2
    replace family_label = "Interest in information"      if family == 3

    foreach arm in t1 t2 persist {
        gen bh_q_`arm' = q_`arm'_`ver'
        gen str3 sig_`arm' = ""
        replace sig_`arm' = "***" if bh_q_`arm' < 0.01
        replace sig_`arm' = "**"  if bh_q_`arm' >= 0.01 & bh_q_`arm' < 0.05
        replace sig_`arm' = "*"   if bh_q_`arm' >= 0.05 & bh_q_`arm' < 0.10
    }

    label var family_label "Family"
    label var p_t1 "WCB p (T1)"
    label var bh_q_t1 "BH q (T1)"
    label var p_t2 "WCB p (T2)"
    label var bh_q_t2 "BH q (T2)"
    label var p_persist "WCB p (Persist)"
    label var bh_q_persist "BH q (Persist)"
    label var sig_t1 "Sig (T1)"
    label var sig_t2 "Sig (T2)"
    label var sig_persist "Sig (Persist)"
    format p_t1 bh_q_t1 p_t2 bh_q_t2 p_persist bh_q_persist %7.2f

    if "`ver'" == "main" local bhfile "TableA19_mht_bh_qvalues.xlsx"
    if "`ver'" == "comp" local bhfile "TableA19b_mht_bh_4outcome_family.xlsx"

    sort family order
    export excel outcome_label family_label ///
        p_t1 bh_q_t1 sig_t1 ///
        p_t2 bh_q_t2 sig_t2 ///
        p_persist bh_q_persist sig_persist ///
        using "$projectdir/results/intermediate/`bhfile'", ///
        firstrow(varlabels) replace

    use `bhver', clear
}

restore

matlist BH_main, format(%12.6f) title("BH q-values, main families (Table A19)")

* Table A19 RTF: WCB p-values and main-version BH q-values
eststo clear
local i = 0
foreach v of varlist $outcomes {
    local ++i
    qui reg `v' i.time_treat $controls i.site_ID if followup==0, vce(cluster site_ID)
    estadd scalar wcb_p_t1 = WCB_immediate[`i', 2]
    estadd scalar wcb_p_t2 = WCB_immediate[`i', 4]
    estadd scalar bh_q_t1 = BH_main[`i', 1]
    estadd scalar bh_q_t2 = BH_main[`i', 2]
    eststo wcb`i'
}

local wcbmodels
forvalues j = 1/`nmain' {
    local wcbmodels `wcbmodels' wcb`j'
}
esttab `wcbmodels' ///
    using "$projectdir/results/tables/TableA19_wcb_immediate.rtf", replace ///
    se(%4.2f) b(%4.2f) star(* 0.10 ** 0.05 *** 0.01) label ///
    keep(1.time_treat 2.time_treat) ///
    stats(wcb_p_t1 bh_q_t1 wcb_p_t2 bh_q_t2 N r2_a, fmt(2 2 2 2 0 2) ///
        labels("WCB p-value: T1" "BH q-value: T1" ///
               "WCB p-value: T2" "BH q-value: T2" ///
               "Observations" "Adj. R-squared")) ///
    addnotes("Notes: Wild cluster bootstrap p-values (9,999 reps) and Benjamini-Hochberg" ///
             "q-values correcting for MHT within outcome families (perceived behavior control [3]," ///
             "intergenerational concerns [4], interest in information [2]).") ///
    mtitles($mt_short)


*------------------------------------------------------------------------------*
* Table A25
* Equivalence bounds and minimum detectable effects (all outcomes)
* 	For each estimate: 90% CI; the one-sided equivalence bound in the
* 	hypothesized direction (H1-H3: increase for all outcomes except perceived
* 	costs, hypothesized to fall), i.e. the largest effect in that direction
* 	not ruled out by a one-sided t-test at the 5% level (upper end of the 90%
* 	CI; lower end for costs); and the minimum detectable effect at 80% power
* 	and 5% two-sided size, (t(0.975, df) + t(0.80, df)) * SE.
* 	Models: main specification of Table A9 (with controls) for T1 and T2;
* 	follow-up change for the T2 panel as in Table A10.
* 	Added 2026-10-08 (referee point on power; decisions.md).
*------------------------------------------------------------------------------*
local nmain : word count $outcomes
local nrow = 3 * `nmain'
matrix EQB = J(`nrow', 7, .)
matrix colnames EQB = b se df ci90_lo ci90_hi eq_bound mde
local rn ""
local i = 0
foreach arm in T1 T2 FU {
    foreach v of global outcomes {
        local ++i
        if "`arm'" == "FU" {
            qui reg `v' i.balanced_followup $controls i.site_ID if time_treat == 2, vce(cluster ind_ID)
            local c "1.balanced_followup"
        }
        else {
            qui reg `v' i.time_treat $controls i.site_ID if followup == 0, vce(cluster site_ID)
            local c = cond("`arm'" == "T1", "1.time_treat", "2.time_treat")
        }
        local b   = _b[`c']
        local se  = _se[`c']
        local df  = e(df_r)
        local t90 = invttail(`df', 0.05)
        matrix EQB[`i', 1] = `b'
        matrix EQB[`i', 2] = `se'
        matrix EQB[`i', 3] = `df'
        matrix EQB[`i', 4] = `b' - `t90' * `se'
        matrix EQB[`i', 5] = `b' + `t90' * `se'
        matrix EQB[`i', 6] = cond("`v'" == "z_costs", `b' - `t90' * `se', `b' + `t90' * `se')
        matrix EQB[`i', 7] = (invttail(`df', 0.025) + invttail(`df', 0.20)) * `se'
        local rn `rn' `arm':`v'
    }
}
matrix rownames EQB = `rn'
matlist EQB, format(%12.6f) title("Equivalence bounds and MDE (Table A25)")

* Full-precision CSV
preserve
    clear
    svmat double EQB, names(col)
    gen str3 arm = ""
    gen str32 outcome = ""
    local k = 0
    foreach arm in T1 T2 FU {
        foreach v of global outcomes {
            local ++k
            qui replace arm = "`arm'" in `k'
            qui replace outcome = "`v'" in `k'
        }
    }
    gen str4 direction = cond(outcome == "z_costs", "down", "up")
    order arm outcome direction b se df ci90_lo ci90_hi eq_bound mde
    format b se ci90_lo ci90_hi eq_bound mde %20.15f
    format df %3.0f
    export delimited using "$projectdir/results/tables/TableA25_equivalence_mde.csv", datafmt replace
restore

esttab matrix(EQB, fmt(%4.2f %4.2f %3.0f %4.2f %4.2f %4.2f %4.2f)) ///
    using "$projectdir/results/tables/TableA25_equivalence_mde.rtf", replace ///
    title("Equivalence bounds and minimum detectable effects") ///
    mlabels(none) ///
    collabels("Estimate" "SE" "df" "90% CI low" "90% CI high" "Equivalence bound" "MDE") ///
    eqlabels("After the game (T1) vs Baseline" "After all components (T2) vs Baseline" ///
             "Follow-up vs end of intervention day (T2 panel)") ///
    varlabels(z_selfeff "Self-efficacy" z_outeff "Outcome-efficacy" z_costs "Perceived Costs" ///
              intergen_empathy_dum "Empathy toward future generation" ///
              intergen_image_dum "Imagination of future generations" ///
              intergen_approval_dum "Care about today's & future's social approval" ///
              intergen_concern_dum "Consideration of immediate & future concerns" ///
              info_impact_dum "Interest in information about climate impacts" ///
              info_strat_dum "Interest in information about adaptation strategies") ///
    addnotes("Notes: Estimates and SEs from the main specification (Table A9, with controls; site" ///
             "clusters) and the follow-up specification (Table A10; participant clusters). Indices in SD," ///
             "binary outcomes as proportions. Equivalence bound: largest effect in the hypothesized" ///
             "direction not rejected by a one-sided t-test at the 5% level (upper end of the 90% CI;" ///
             "lower end for perceived costs, hypothesized to fall). MDE: minimum detectable effect at" ///
             "80% power and 5% two-sided size, (t(0.975, df) + t(0.80, df)) x SE.")

display "TABLE_A25_DONE"


/*******************************************************************************
* Robustness: coding of the two intergenerational norm items (added 2026-12-09)
*   Main coding (01_clean.do): 1 = midpoint ("both"), 0 = future-oriented (4-5),
*   present-oriented answers (1-2) left missing. Alternative: 1-2 coded 0, so
*   every non-missing answer stays in the sample. One alternative only, decided
*   before estimation (see decisions.md, 2026-12-09); reported whatever it shows.
*   Specification identical to Table A9 (controls, site FE, site clusters) and
*   Table A19 (WCB p-values).
*******************************************************************************/

use "$projectdir/processed/survey_explearning.dta", clear
keep if followup == 0

foreach v in approval concern {
    gen intergen_`v'_alt = (intergen_`v' == 3) if !missing(intergen_`v')
    count if inlist(intergen_`v', 1, 2)
    display "Norm item `v': answers 1-2 recoded from missing to 0: " r(N)
}

matrix NC = J(4, 8, .)
matrix colnames NC = b_T1 se_T1 wcbp_T1 b_T2 se_T2 wcbp_T2 N mean_base
local r = 0
foreach v in approval concern {
    foreach cod in dum alt {
        local ++r
        qui reg intergen_`v'_`cod' i.time_treat $controls i.site_ID, vce(cluster site_ID)
        matrix NC[`r', 1] = _b[1.time_treat]
        matrix NC[`r', 2] = _se[1.time_treat]
        matrix NC[`r', 4] = _b[2.time_treat]
        matrix NC[`r', 5] = _se[2.time_treat]
        matrix NC[`r', 7] = e(N)
        qui boottest 1.time_treat, $wcb_opts nograph
        matrix NC[`r', 3] = r(p)
        qui reg intergen_`v'_`cod' i.time_treat $controls i.site_ID, vce(cluster site_ID)
        qui boottest 2.time_treat, $wcb_opts nograph
        matrix NC[`r', 6] = r(p)
        qui sum intergen_`v'_`cod' if time_treat == 0 & e(sample)
        matrix NC[`r', 8] = r(mean)
    }
}
matrix rownames NC = approval:main approval:alt concern:main concern:alt
matlist NC, format(%12.6f) title("Norm coding robustness")

preserve
    clear
    svmat double NC, names(col)
    gen str8 outcome = cond(_n <= 2, "approval", "concern")
    gen str4 coding  = cond(mod(_n, 2) == 1, "main", "alt")
    order outcome coding
    format b_* se_* wcbp_* mean_base %20.15f
    export delimited using "$projectdir/results/tables/TableA26_norm_coding.csv", datafmt replace
restore

esttab matrix(NC, fmt(%4.2f %4.2f %4.3f %4.2f %4.2f %4.3f %3.0f %4.2f)) ///
    using "$projectdir/results/tables/TableA26_norm_coding.rtf", replace ///
    title("Intergenerational norm items: alternative coding of present-oriented answers") ///
    mlabels(none) ///
    collabels("T1" "SE" "WCB p" "T2" "SE" "WCB p" "N" "Baseline mean") ///
    eqlabels("Care about today's & future's social approval" ///
             "Consideration of immediate & future concerns") ///
    varlabels(main "Main coding (1-2 missing)" alt "Alternative (1-2 coded 0)") ///
    addnotes("Notes: Main specification of Table A9 (controls, site fixed effects, standard errors" ///
             "clustered at site level, 26 clusters). Outcome = 1 if the respondent answers the" ///
             "midpoint (present and future generations equally), 0 if future-oriented (4-5). Main" ///
             "coding leaves present-oriented answers (1-2) missing; the alternative codes them 0." ///
             "WCB p: wild cluster bootstrap, 9,999 replications. Binary outcomes as proportions.")

display "TABLE_NORM_CODING_DONE"


clear all
