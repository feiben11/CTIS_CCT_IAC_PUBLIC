
# Load libraries ----------------------------------------------------------
library(data.table)
library(ctrdata)
library(nodbi)


# Connect to (or create) an SQL database ----------------------------------
db <- nodbi::src_sqlite(
  db="250929_ctis_full_db",
  collection="250929_ctis_full_db"
)


# Query CTIS --------------------------------------------------------------
ctis_list <- fread("data/CTIS_trials_20250929.csv") # manually downloaded
i=1
for(i in 1:nrow(ctis_list))
{
  tryCatch({
  ctrLoadQueryIntoDb(
    queryterm=paste0('https://euclinicaltrials.eu/ctis-public/search#searchCriteria={"number":"', ctis_list$`Trial number`[i], '"}'),
    register="CTIS",
    documents.path="pdf_downloads",
    documents.regexp="d1.",
    con=db
  )
  }, error=function(e){cat(paste0("i=", i, as.character(conditionMessage(e))), sep="\n", file="errors.txt", append=TRUE)})
  message(paste0("Trial # ", i, " of ", nrow(ctis_list), " is done."))
  
  if(i %in% seq(0,10000,100)) {
    Sys.sleep(10)
  }
}

# done on September 29th, 2025
# results: 10,000 trials


# Query SQL database ------------------------------------------------------
# get DB fields
db_fields <- as.data.table(dbFindFields(".*", con=db, sample=FALSE))
fwrite(db_fields, "data/250929_db_fields.csv")
db_fields <- fread("data/250929_db_fields.csv")

# query DB
overview_dt <- as.data.table(dbGetFieldsIntoDf(
  fields = c(
    "trialPhase", "authorizedApplication.eudraCt.isTransitioned",
    "ageGroup", "gender",
    "trialCountries", "trialRegion", "trialRegionCode",
    "totalNumberEnrolled",
    "therapeuticAreas",
    "sponsorType",
    "startDateEU", "endDateEU", "endDate", "lastUpdated", "publishDate", "decisionDate", "decisionDateOverall",
    "authorizedApplication.authorizedPartI.trialDetails.clinicalTrialIdentifiers.secondaryIdentifyingNumbers.nctNumber.number",
    "authorizedApplication.authorizedPartI.trialDetails.scientificAdviceAndPip.paediatricInvestigationPlan.paediatricInvestigationNumber",
    "authorizedApplication.authorizedPartI.trialDetails.associatedClinicalTrials.ctNumber",
    "ctStatus"),
  con = db
))

fwrite(overview_dt, "data/250929_overview_dt.csv")
overview_dt <- fread("data/250929_overview_dt.csv")

titles_dt <- as.data.table(dbGetFieldsIntoDf(
  fields = c(
    "trialPhase", "authorizedApplication.eudraCt.isTransitioned",
    "ageGroup", "gender",
    "trialRegion",
    "sponsorType", "ctStatus",
    "authorizedApplication.authorizedPartI.trialDetails.clinicalTrialIdentifiers.secondaryIdentifyingNumbers.nctNumber.number",
    "authorizedApplication.authorizedPartI.trialDetails.scientificAdviceAndPip.paediatricInvestigationPlan.paediatricInvestigationNumber",
    "authorizedApplication.authorizedPartI.trialDetails.associatedClinicalTrials.ctNumber",
    "authorizedApplication.authorizedPartI.trialDetails.clinicalTrialIdentifiers.fullTitle",
    "authorizedApplication.authorizedPartI.trialDetails.clinicalTrialIdentifiers.publicTitle",
    "documents.title"),
  con = db
))

fwrite(titles_dt, "data/250929_titles_dt.csv")
titles_dt <- fread("data/250929_titles_dt.csv")


# Disconnect and shutdown SQL database ------------------------------------
RSQLite::dbDisconnect(db$con, shutdown=TRUE)