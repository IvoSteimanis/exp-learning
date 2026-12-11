/*******************************************************************************
* Project: Experiential Learning: Evidence from rural Namibia
* File:    run.do
* Purpose: Runs 01_clean.do, 02_analysis.do (Stata) and 03_figures.R (R)
*          for replication
*******************************************************************************/
 	
*   All raw datafiles are stored in /data
*   All figures reported in the main manuscript are outputted to /results/figures
*   All tables are reported in the main manuscript are outputted to /results/tables

*	TO PERFORM A CLEAN RUN, DELETE THE FOLLOWING TWO FOLDERS:
*   /processed
*   /results


/*******************************************************************************
* Set global Working Directory
*******************************************************************************/
* Define this global macro to point where the replication folder is saved locally that includes this run.do script

global projectdir : pwd

di "Working directory: $projectdir"

* Rscript executable (the figures are drawn in R, see below; tested with R 4.6.1).
* Default: "Rscript" found on the system PATH. To use a specific R installation,
* set the environment variable RSCRIPT to the full path of Rscript before
* starting Stata, or replace the line below with e.g.
*   global Rscript "C:/Program Files/R/R-4.6.1/bin/Rscript.exe"
* (forward slashes; interactive mode passes the path unquoted to the shell,
* so it must not contain spaces there).
global Rscript : env RSCRIPT
if `"$Rscript"' == "" global Rscript "Rscript"


/*******************************************************************************
* Program Setup
*******************************************************************************/

* Initialize log and record system parameters
clear
set more off
cap mkdir "$projectdir/scripts/logs"
cap log close
local datetime : di %tcCCYY.NN.DD!-HH.MM.SS `=clock("$S_DATE $S_TIME", "DMYhms")'
local logfile "$projectdir/scripts/logs/`datetime'.log.txt"
log using "`logfile'", text

di "Begin date and time: $S_DATE $S_TIME"
di "Stata version: `c(stata_version)'"
di "Updated as of: `c(born_date)'"
di "Variant:       `=cond( c(MP),"MP",cond(c(SE),"SE",c(flavor)) )'"
di "Processors:    `c(processors)'"
di "OS:            `c(os)' `c(osdtl)'"
di "Machine type:  `c(machine_type)'"

* Results were produced with Stata 16.1 on Windows 11
version 16    // Set Version number for backward compatibility

/*******************************************************************************
* Install community-contributed packages (version-locked)
*******************************************************************************/

* All required ado-files are bundled in /packages so the replication
* package runs without internet access and is immune to future package updates.
* To refresh or populate the local library, uncomment the block below and run once.

cap mkdir "$projectdir/packages"
sysdir set PLUS "$projectdir/packages"
adopath ++ "$projectdir/packages"

/*
foreach pkg in estout catplot coefplot schemepack stripplot outreg2 ///
               mylabels ietoolkit tabout boottest psacalc {
    cap which `pkg'
    if _rc ssc install `pkg', replace
}
*/

* Create directories for output files
cap mkdir "$projectdir/processed"
cap mkdir "$projectdir/results"
cap mkdir "$projectdir/results/intermediate"
cap mkdir "$projectdir/results/tables"
cap mkdir "$projectdir/results/figures"

/*******************************************************************************
* Run processing and analysis scripts
*******************************************************************************/

do "$projectdir/scripts/01_clean.do"
do "$projectdir/scripts/02_analysis.do"

* Figures 3, 4, 5, A2, A3 are drawn in R by scripts/03_figures.R.
* Stata (02_analysis.do) is the only source of estimates; R reads the
* estimate CSVs in results/intermediate/ and the processed data, and writes
* PNGs to results/figures/. Working directory = package root ($projectdir).
* R's console output is written to scripts/logs/03_figures_R.log and copied
* into this log. R writes a completion flag on success; its absence stops
* the run, because shell does not return R's exit status.
* Interactive Stata: R is called with -shell-. In batch mode (stata -b) Stata
* ignores -shell- ("request ignored because of batch mode"), so R is called
* through Stata's Python integration (Stata 16+, requires a Python set with
* -python set exec-), and R's exit status is checked as well.
* Alternatively, run R by hand from the package root after this script:
*   Rscript --vanilla scripts/03_figures.R
cap erase "$projectdir/results/intermediate/03_figures_R.done"
if strpos(`"$Rscript"', "/") | strpos(`"$Rscript"', "\") confirm file "$Rscript"
if "`c(mode)'" == "batch" {
    scalar R_rc = .
    python: import subprocess; from sfi import Scalar; r = subprocess.run(["$Rscript", "--vanilla", "scripts/03_figures.R"], capture_output=True, text=True, encoding="utf-8", errors="replace"); open("scripts/logs/03_figures_R.log", "w", encoding="utf-8").write(r.stdout + r.stderr); Scalar.setValue("R_rc", r.returncode)
    di "Rscript exit status: " R_rc
    assert R_rc == 0
}
else {
    shell $Rscript --vanilla scripts/03_figures.R > scripts/logs/03_figures_R.log 2>&1
}
type "$projectdir/scripts/logs/03_figures_R.log"
confirm file "$projectdir/results/intermediate/03_figures_R.done"

* End log
di "End date and time: $S_DATE $S_TIME"
log close
 

 