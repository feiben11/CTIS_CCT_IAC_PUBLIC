
# Load libraries ----------------------------------------------------------
library(data.table)
library(tm)
library(httr2)

# NOTE: This script must be run on a GPU server with ollama and nemotron:70b (or another LLM of interest) installed!


# Import trial table ------------------------------------------------------
titles_dt <- fread("data/250929_titles_dt.csv")
colnames(titles_dt) <- c("ctis_id", "trialPhase", "isTransitioned", "ageGroup", "gender", "trialRegion", "sponsorType", "ctStatus", "NCT", "PIP", "associatedCTIS", "full_title", "public_title", "documents")
ctis_dt <- copy(titles_dt)


# Apply in- and exclusion criteria ----------------------------------------
# NOTE: This should be changed in accordance with the in- and exclusion criteria of interest
ctis_dt <- ctis_dt[! ctStatus %in% c(10, 11)]
ctis_dt <- ctis_dt[trialPhase %in% c("Therapeutic confirmatory  (Phase III)",
                                     "Phase II and Phase III (Integrated)",
                                     "Phase III and phase IV (Integrated)",
                                     "Therapeutic exploratory (Phase II)")]

# List all downloaded files
downloaded_files <- readRDS("data/250929_ctis_full_db_pdf_downloads.rds")

# Subset to until now included trials only
downloaded_files <- c(downloaded_files[grepl(paste(ctis_dt$ctis_id[1:2000], sep="|", collapse="|"), downloaded_files)], downloaded_files[grepl(paste(ctis_dt$ctis_id[2001:length(ctis_dt$ctis_id)], sep="|", collapse="|"), downloaded_files)])

# Subset filenames to study protocols
tmp <- downloaded_files[grepl("d1", downloaded_files, ignore.case=TRUE)]

# Remove files that are not study protocols
tmp <- tmp[! grepl(paste(c("synopsis","synopis", "Synpss", "Rcrtmnt", "Patient facing", "manual", "modification", "sub", "SS", "SM", "TMG", "Amedment", "Statistical Analysis plan", "clasi-a", "ISA", "PACL", "D10", "D12", "Cover page", "page signee", "score", "justification", "PSP", "SbjctInfaICF", "Assessment", "lay", "summary", "clarification", "letter", "tc", "cc", "appendix", "memo", "amendment", "form", "questionnaire", "list", "administrative", "track", "annexe", "annex", "addendum", "sigpage", "signature", "statement", "GR", "GR", "GRC", "EL", "BE FR", "BE NL", "HU", "IT", "SK", "ES", "BG", "PL", "CZ", "german", "italian", "spanish", "soc", "redline", "changes", "pregnancy", "scale", "DE", "eCRF", "Revision History", "Approval From", "Note to File", "Instructions", "admin-change", "add", "pcl", "Blank", "Supporting Document", "ECM", "Arriens", "Anexo", "Note", "flow chart", "CRF", "Module,", "Carte patient", "NSCLC", "PDAC", "FR"), collapse='|'), tmp, ignore.case=TRUE)]
doc_dt <- data.table(ctis_id=substr(tmp, 1, 17), doc=tmp)
doc_dt <- doc_dt[,count:=uniqueN(doc), by="ctis_id"]

# Specific cases
doc_dt <- doc_dt[ctis_id=="2023-509607-32-00" & doc!="2023-509607-32-00/Protocol - D1 LiLaprotocol 2023-509607-32-00 - 76760.PDF", doc:=NA]
doc_dt <- doc_dt[is.na(doc)==FALSE]

# For multiple real study protocols select last version
doc_dt <- doc_dt[,.SD[.N], by="ctis_id"]

# Subset to trials with downloaded PDFs
ctis_dt <- ctis_dt[ctis_id %in% doc_dt$ctis_id]

# create full paths for documents
doc_dt <- doc_dt[,main_doc_path:=paste0("data/250929_ctis_full_db/pdf_downloads/", doc)]

# import corpus data
sp_corpus_short <- readRDS("data/251026_ctis_full_db_sp_corpus_short_down250929.rds")
pages_to_extract <- fread("data/251026_ctis_full_db_pages_to_extract_down250929.csv")
doc_dt <- doc_dt[,From:=gsub(paste0(ctis_id, "/"), "", doc), by="doc"]
pages_to_extract <- merge(pages_to_extract, doc_dt[,.(ctis_id, From)], all.x=TRUE, by="From")


# Apply exclusion criteria ------------------------------------------------
# Trials were the PDF file was not readable
# Trials were no “design” section was found within the study protocol
ctis_dt <- ctis_dt[ctis_id %in% pages_to_extract[is.na(ctis_id)==FALSE & is.na(design)==FALSE & is.na(stop)==FALSE]$ctis_id]


# LLM search --------------------------------------------------------------
# Convert to quanteda corpus for easier operations
meta_sp_corpus_short_dt <- as.data.table(sp_corpus_short$dmeta)
meta_sp_corpus_short_dt[ctis_id %in% ctis_dt$ctis_id]
ctis_dt[! ctis_id %in%  meta_sp_corpus_short_dt$ctis_id]$ctis_id

q_corpus <- quanteda::corpus(sp_corpus_short, docvars=sp_corpus_short$dmeta)
quanteda::docvars(q_corpus) <- sp_corpus_short$dmeta
quanteda::docnames(q_corpus) <- sp_corpus_short$dmeta$ctis_id
q_rnd_corpus <- quanteda::corpus_subset(q_corpus, ctis_id %in% ctis_dt$ctis_id)

results_dt <- na.omit(data.table(model=as.character(NA),
                                 prompt_nr=as.numeric(NA),
                                 ctis_id=as.character(NA), 
                                 logprob_yes=as.character(NA),
                                 prob_yes=as.character(NA),
                                 logprob_no=as.character(NA),
                                 prob_no=as.character(NA),
                                 logprob_1=as.character(NA),
                                 prob_1=as.character(NA),
                                 logprob_0=as.character(NA),
                                 prob_0=as.character(NA),
                                 cct=as.character(NA),
                                 binary=as.character(NA),
                                 score=as.character(NA),
                                 quote=as.character(NA),
                                 reason=as.character(NA),
                                 design_elements=as.character(NA),
                                 adaptations=as.character(NA),
                                 nchar_protocol_txt_original=as.numeric(NA),
                                 nchar_protocol_txt_prompted=as.numeric(NA),
                                 raw_response=as.character(NA)))

ctis_id=quanteda::docnames(q_rnd_corpus)

# llms_to_use <- c("llama3.3:70b", "gemma4:31b", "gpt-oss:120b", "nemotron:70b", "mistral-medium-3.5:128b")
llms_to_use <- c("nemotron:70b")

prompt_4 <- paste(readLines("data/260729_prompt_4.txt"), collapse="\n")
prompts <- list(prompt_4)

k=1
for(k in 1:length(prompts))
{
  user_prompt <- prompts[[k]]
  
  j=1
  for(j in 1:length(llms_to_use))
  {
    i=1
    for(i in 1:length(ctis_id))
    {
      tryCatch({
        txt <- as.character(quanteda::corpus_subset(q_rnd_corpus, ctis_id==ctis_id[i]))
        txt_length <- nchar(txt)
        
        txt <- stringr::str_trunc(txt, 200000)
        final_prompt <- paste0(user_prompt, txt)
        final_prompt <- gsub("\\\n", "", final_prompt)
        final_prompt <- gsub("[[:punct:]]", " ", final_prompt)
        final_prompt <- iconv(final_prompt, from='UTF-8', to='ASCII//TRANSLIT')
        final_prompt <- gsub("\\\020", "", final_prompt)
        final_prompt <- gsub('[(\")(\\)]', '', deparse(final_prompt))
        
        # context window of 128k = 131072, 32768 works great for all purposes
        if(llms_to_use[j] %in% c("gpt-oss:120b", "gemma4:31b", "mistral-medium-3.5:128b")) {
          resp <- request("http://localhost:11434/api/generate") |>
            req_method("POST") |>
            req_body_raw(
              paste0('{\n\t"model": "',llms_to_use[j] ,'",\n\t"prompt": "',
                     final_prompt,
                     '",\n\t"stream": false, \n\t"think": "low", \n\t"logprobs": true,\n\t"top_logprobs": 20,\n\t"options": {\n\t\t"num_ctx": 49152,\n\t\t"top_k": 20,\n\t\t"seed": 42\n\t}\n}'),
              type = "application/x-www-form-urlencoded") |>
            req_perform()
        } else {
          resp <- request("http://localhost:11434/api/generate") |>
            req_method("POST") |>
            req_body_raw(
              paste0('{\n\t"model": "',llms_to_use[j] ,'",\n\t"prompt": "',
                     final_prompt,
                     '",\n\t"stream": false,\n\t"logprobs": true,\n\t"top_logprobs": 20,\n\t"options": {\n\t\t"num_ctx": 49152,\n\t\t"top_k": 20,\n\t\t"seed": 42\n\t}\n}'),
              type = "application/x-www-form-urlencoded") |>
            req_perform()
        }
        
        rsvp_txt <- resp_body_json(resp)$response
        
        tmp_res_md <- NA
        tryCatch(expr={tmp_res_md <- as.data.table(readMDTable::extract_md_tables(rsvp_txt))}, error=function(e){})
        
        if(any(is.na(tmp_res_md))==TRUE) {
          tmp_res_md <- data.table(field=NA, value=NA)
          tmp_res_md <- tmp_res_md[,model:=llms_to_use[j]]
          tmp_res_md <- tmp_res_md[,prompt_nr:=k]
          tmp_res_md <- tmp_res_md[,ctis_id:=ctis_id[i]]
        } else {
          tmp_md <- tmp_res_md[,c(3:4)]
          
          tmp_res_md <- tmp_res_md[,c(1:2)]
          tmp_res_md <- tmp_res_md[1:7,]
          
          colnames(tmp_md) <- c("criterion", "present")
          tmp_md <- tmp_md[,model:=llms_to_use[j]]
          tmp_md <- tmp_md[,prompt_nr:=k]
          tmp_md <- tmp_md[,ctis_id:=ctis_id[i]]
          
          colnames(tmp_res_md) <- c("field", "value")
          tmp_res_md <- tmp_res_md[,model:=llms_to_use[j]]
          tmp_res_md <- tmp_res_md[,prompt_nr:=k]
          tmp_res_md <- tmp_res_md[,ctis_id:=ctis_id[i]]
          
          logprobs_dt <- as.data.table(do.call(rbind, resp_body_json(resp)$logprobs))
          logprobs_dt <- logprobs_dt[grepl('\\"', token)==FALSE]
          start=tail(logprobs_dt[grepl("FLAG", token, ignore.case=TRUE), which=TRUE], n=1)
          stop=nrow(logprobs_dt)
          if(stop-start<50) {
            start=head(logprobs_dt[grepl("FLAG", token, ignore.case=TRUE), which=TRUE], n=1)
          }
          logprobs_dt <- logprobs_dt[start:stop,]
          logprobs_dt <- logprobs_dt[!grepl("FLAG", token, ignore.case=TRUE)]
          if(logprobs_dt$token[1] %in% c(":", " :", ": ")) logprobs_dt <- logprobs_dt[-1]
          
          start=head(logprobs_dt[grepl("decision|dec*", token, ignore.case=TRUE), which=TRUE], n=1)
          stop=nrow(logprobs_dt)
          logprobs_dt <- logprobs_dt[start:stop,]
          selection=head(logprobs_dt[grepl("yes|no", token, ignore.case=TRUE), which=TRUE], n=1)
          top_logprobs_YN <- logprobs_dt[selection]$top_logprobs
          top_logprobs_YN_dt <- rbindlist(lapply(top_logprobs_YN, function(outer){
            rbindlist(lapply(outer, function(item) {
              data.table(
                token   = item$token,
                logprob = item$logprob,
                bytes   = list(unlist(item$bytes))  # keep as list-column
              )
            }))
          }))
          
          logprobs_dt <- as.data.table(do.call(rbind, resp_body_json(resp)$logprobs))
          logprobs_dt <- logprobs_dt[grepl('\\"', token)==FALSE]
          start=tail(logprobs_dt[grepl("FLAG", token, ignore.case=TRUE), which=TRUE], n=1)
          stop=nrow(logprobs_dt)
          if(stop-start<50) {
            start=head(logprobs_dt[grepl("FLAG", token, ignore.case=TRUE), which=TRUE], n=1)
          }
          logprobs_dt <- logprobs_dt[start:stop,]
          logprobs_dt <- logprobs_dt[!grepl("FLAG", token, ignore.case=TRUE)]
          if(logprobs_dt$token[1] %in% c(":", " :", ": ")) logprobs_dt <- logprobs_dt[-1]
          
          top_logprobs_YN_dt <- top_logprobs_YN_dt[,token:=tolower(token)]
          rsvp_logprob_yes <- NA
          rsvp_logprob_no <- NA
          rsvp_prob_yes <- NA
          rsvp_prob_no <- NA
          tryCatch(expr={rsvp_logprob_yes <- top_logprobs_YN_dt[grepl("yes", token)]$logprob[[1]]}, error=function(e){})
          tryCatch(expr={rsvp_logprob_no <- top_logprobs_YN_dt[grepl("no", token)]$logprob[[1]]}, error=function(e){})
          rsvp_prob_yes <- exp(rsvp_logprob_yes)
          rsvp_prob_no <- exp(rsvp_logprob_no)
          
          rsvp_logprob_1 <- NA
          rsvp_logprob_0 <- NA
          rsvp_prob_1 <- NA
          rsvp_prob_0 <- NA
          
          start=head(logprobs_dt[grepl("binary", token, ignore.case=TRUE), which=TRUE], n=1)
          stop=nrow(logprobs_dt)
          logprobs_dt <- logprobs_dt[start:stop,]
          selection=head(logprobs_dt[grepl("1|0", token, ignore.case=TRUE), which=TRUE], n=1)
          top_logprobs_10 <- logprobs_dt[selection]$top_logprobs
          top_logprobs_10_dt <- rbindlist(lapply(top_logprobs_10, function(outer){
            rbindlist(lapply(outer, function(item) {
              data.table(
                token   = item$token,
                logprob = item$logprob,
                bytes   = list(unlist(item$bytes))  # keep as list-column
              )
            }))
          }))
          
          top_logprobs_10_dt <- top_logprobs_10_dt[,token:=tolower(token)]
          tryCatch(expr={rsvp_logprob_1 <- top_logprobs_10_dt[token=="1"]$logprob[[1]]}, error=function(e){})
          tryCatch(expr={rsvp_logprob_0 <- top_logprobs_10_dt[token=="0"]$logprob[[1]]}, error=function(e){})
          rsvp_prob_1 <- exp(rsvp_logprob_1)
          rsvp_prob_0 <- exp(rsvp_logprob_0)
          
          tmp <- data.table(field=c("logprob_yes", "prob_yes", "logprob_no", "prob_no", "logprob_1", "prob_1",
                                    "logprob_0", "prob_0", "nchar_protocol_txt_original", "nchar_protocol_txt_prompted", "raw_response"),
                            value=c(rsvp_logprob_yes, rsvp_prob_yes, rsvp_logprob_no, rsvp_prob_no, rsvp_logprob_1,
                                    rsvp_prob_1, rsvp_logprob_0, rsvp_prob_0, txt_length, nchar(txt), rsvp_txt))
          tmp <- tmp[,model:=llms_to_use[j]]
          tmp <- tmp[,prompt_nr:=k]
          tmp <- tmp[,ctis_id:=ctis_id[i]]
          tmp_res_md <- rbind(tmp_res_md, tmp)
        }
        
        fwrite(tmp_res_md, "260729_results_multiple_dt.csv", append=TRUE)
    
        tryCatch(expr={
          fwrite(tmp_md, "260729_results_multiple_md_dt.csv", append=TRUE)
        }, error=function(e){})
        
        print(paste(k, j, i))
      }, error=function(e){})
    }
  }
}
print("finished")