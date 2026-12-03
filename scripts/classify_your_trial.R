
# Load libraries ----------------------------------------------------------
library(svDialogs)
library(data.table)
library(tm)
library(textcat)
library(httr2)
library(ggplot2)
library(gt)
library(stringr)


# Let user enter study protocol filename ----------------------------------
# IMPORTANT notice: the study protocol file MUST be placed in the "protocols" folder
filename <- dlgInput("Enter the study protocol filename", Sys.info()["user"])$res
ctis_id <- dlgInput("Enter the trials CTIS identifier", Sys.info()["user"])$res


# Import PDF study protocol -----------------------------------------------
# import ISO 639-2 language codes, downloaded from https://www.iso.org/iso-639-language-code
iso_language_codes <- fread("data/ISO-639-2_utf-8.txt")
iso_language_codes_mod <- iso_language_codes[is.na(V3)==FALSE & V3!=""]

# create text corpus from study protocol

# select PDF to import
pdf_to_import <- paste0("protocols/", filename)
# first import to check language on first 10 pages for "real" import (language used on most pages of the first 10 pages)
language_for_import <- textcat(Corpus(URISource(pdf_to_import), readerControl=list(reader=readPDF(engine="pdftools"), language="en"))[[1]]$content[1:10])
language_for_import <- names(sort(table(language_for_import),decreasing=TRUE)[1])
# convert language to ISO 639-2 code
language_for_import_iso <- iso_language_codes_mod[grepl(stringr::str_to_title(language_for_import), V4)]$V3
# create corpus of single document
document <- Corpus(URISource(pdf_to_import), readerControl=list(reader=readPDF(engine="pdftools"), language=language_for_import_iso))
# add meta data, first CTIS ID
meta(document, tag="ctis_id") <- ctis_id
# add language
meta(document, tag="language") <- language_for_import
# add language ISO code
meta(document, tag="language_iso") <- language_for_import_iso
# add document page number
meta(document, tag="pages") <- length(document[[1]]$content)
# add file name
meta(document, tag="From") <- filename
print(meta(document))

meta(document, tag="strings", type="corpus") <- "Study protocol"
document_dt <- data.table(meta(document))


# Extract relevant pages --------------------------------------------------

# extract design, statistics, and stop pages (stop = before references or appendix, whichever comes first)
extract_relevant_pages <- function(pdf_txt)
{
  toc_pages <- pdf_txt[grepl("\\.{2,}", x=pdf_txt)]
  
  design_page <- as.integer(sub(".*?design.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  design_page <- design_page[!is.na(design_page)]
  design_page <- design_page[1]
  
  statistics_page <- as.integer(sub(".*?statistic.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  statistics_page <- statistics_page[!is.na(statistics_page)]
  statistics_page <- statistics_page[1]
  
  appendix_page <- as.integer(sub(".*?appendi.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  appendix_page <- appendix_page[!is.na(appendix_page)]
  appendix_page <- appendix_page[1]
  
  references_page <- as.integer(sub(".*?references.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  references_page <- references_page[!is.na(references_page)]
  references_page <- references_page[1]
  
  bibliography_page <- as.integer(sub(".*?bibliography.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  bibliography_page <- bibliography_page[!is.na(bibliography_page)]
  bibliography_page <- bibliography_page[1]
  
  background_page <- as.integer(sub(".*?background.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  background_page <- background_page[!is.na(background_page)]
  background_page <- background_page[1]
  
  introduction_page <- as.integer(sub(".*?introduction.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  introduction_page <- introduction_page[!is.na(introduction_page)]
  introduction_page <- introduction_page[1]
  
  abbreviations_page <- as.integer(sub(".*?abbreviations.*?(\\d+{2}).*", "\\1", toc_pages, ignore.case=TRUE))
  abbreviations_page <- abbreviations_page[!is.na(abbreviations_page)]
  abbreviations_page <- abbreviations_page[1]
  
  scientific_background <- NA
  stop_page <- NA
  
  if(is.na(references_page)==TRUE) references_page=bibliography_page
  
  if(is.na(design_page)==FALSE) {
    if(is.na(appendix_page)==FALSE & is.na(references_page)==FALSE) {
      if(appendix_page<=references_page & appendix_page>design_page) stop_page=appendix_page-1
      if(appendix_page>references_page & appendix_page>design_page) stop_page=appendix_page-1
      if(appendix_page>references_page & references_page>design_page) stop_page=references_page-1
      if(appendix_page<references_page & references_page>design_page) stop_page=references_page-1
    }
    
    if(is.na(appendix_page)==TRUE & is.na(references_page)==FALSE) {
      stop_page=references_page-1
    }
    
    if(is.na(appendix_page)==FALSE & is.na(references_page)==TRUE & appendix_page>design_page) {
      stop_page=appendix_page-1
    }
    
    if(is.na(introduction_page)==TRUE) scientific_background=background_page
    if(is.na(background_page)==TRUE) scientific_background=introduction_page
    if(is.na(introduction_page)==FALSE & is.na(background_page)==FALSE) {
      if(background_page<=introduction_page) scientific_background=background_page
      if(background_page>introduction_page) scientific_background=introduction_page
    } 
    
    if(is.na(scientific_background)==FALSE) {
      if(design_page<scientific_background) {
        if(is.na(abbreviations_page)==FALSE) {
          if(abbreviations_page<scientific_background & abbreviations_page>design_page) {
            stop_page=abbreviations_page-1
          }
          if(abbreviations_page>scientific_background) {
            stop_page=scientific_background-1
          }
        }
        if(is.na(abbreviations_page)==TRUE) {
          stop_page=scientific_background-1
        }
      }
    }
  }
  
  if(is.na(design_page)==TRUE) stop_page=NA
  if(is.na(design_page)==FALSE & is.na(statistics_page)==TRUE & is.na(scientific_background)==TRUE & is.na(abbreviations_page)==TRUE & is.na(appendix_page)==TRUE & is.na(references_page)==TRUE) stop_page=NA
  
  pages <- c(design=design_page, statistics=statistics_page, stop=stop_page)
  return(pages)
}
# cave may take design of synopsis first when synopsis is present

pages_to_extract <- na.omit(data.table(From=as.character(NA), design=as.numeric(NA), statistics=as.numeric(NA), stop=as.numeric(NA)))
pdf_txt_for_extraction <- content(document)[[1]]$content
pages <- extract_relevant_pages(pdf_txt_for_extraction)
tmp <- data.table(From=ctis_id, design=pages[1], statistics=pages[2], stop=pages[3])
pages_to_extract <- rbind(pages_to_extract, tmp)
    
if(is.na(pages[1])==FALSE) {
  if(is.na(pages[3])==FALSE)
  {
    # shorten PDF in corpus accordingly
    doc <- VCorpus(VectorSource(PlainTextDocument(content(document)[[1]]$content[pages[1]:pages[3]])))
    doc$content$meta <- NULL
    meta(doc, tag="ctis_id") <- document_dt[From==filename]$ctis_id
    meta(doc, tag="language") <- document_dt[From==filename]$language
    meta(doc, tag="language_iso") <- document_dt[From==filename]$language_iso
    meta(doc, tag="pages") <- document_dt[From==filename]$pages
    meta(doc, tag="pages_short") <- length(doc$content$content$content)
    meta(doc, tag="From") <- document_dt[From==filename]$From
    doc$dmeta <- meta(doc)[-c(2),]
    sp_corpus_short <- copy(doc)
  }
}

meta(sp_corpus_short, tag="strings", type="corpus") <- "Study protocol short"
pages_to_extract <- pages_to_extract[,From:=filename]
pages_to_extract <- pages_to_extract[,ctis_id:=ctis_id]


# LLM classification ------------------------------------------------------
# NOTE: This script must be run on a GPU server with ollama and nemotron:70b (or another LLM of interest) installed!

# Convert to quanteda corpus for easier operations
meta_sp_corpus_short_dt <- as.data.table(sp_corpus_short$dmeta)

q_corpus <- quanteda::corpus(sp_corpus_short, docvars=sp_corpus_short$dmeta)
quanteda::docvars(q_corpus) <- sp_corpus_short$dmeta
quanteda::docnames(q_corpus) <- sp_corpus_short$dmeta$ctis_id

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
        txt <- as.character(quanteda::corpus_subset(q_corpus, ctis_id==ctis_id[i]))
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


# LLM analysis ------------------------------------------------------------
# Import data
res_md <- fread("data/260729_results_multiple_md_dt.csv")
res_dt <- fread("data/260729_results_multiple_dt.csv")
res_dt <- res_dt[field!="raw_response"]

# Harmonize filenames
res_dt <- res_dt[,field:=gsub("\\*", "", field)]
res_dt <- res_dt[,field:=tolower(field)]
res_dt <- res_dt[field=="adaptions", field:="adaptations"]
res_dt <- res_dt[field!=""]
res_dt <- res_dt[model=="llama3.3:70b", model:="llama 3.3 70b"]
res_dt <- res_dt[model=="gemma4:31b", model:="gemma 4 31b"]
res_dt <- res_dt[model=="gpt-oss:120b", model:="gpt-oss 120b"]
res_dt <- res_dt[model=="nemotron:70b", model:="nemotron 70b"]
res_dt <- res_dt[model=="mistral-medium-3.5:128b", model:="mistral medium 3.5 128b"]

res_md <- res_md[model=="llama3.3:70b", model:="llama 3.3 70b"]
res_md <- res_md[model=="gemma4:31b", model:="gemma 4 31b"]
res_md <- res_md[model=="gpt-oss:120b", model:="gpt-oss 120b"]
res_md <- res_md[model=="nemotron:70b", model:="nemotron 70b"]
res_md <- res_md[model=="mistral-medium-3.5:128b", model:="mistral medium 3.5 128b"]

res_md <- res_md[,criterion:=gsub("1. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("2. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("3. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("4. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("5. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("6. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("7. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("8. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("9. ", "", criterion)]
res_md <- res_md[,criterion:=gsub("\\.", "", criterion)]

res_md <- res_md[grepl("Master", criterion), criterion:="Master protocols that contain several sub-protocols or sub-trials"]
res_md <- res_md[grepl("Master", criterion), item_nr:=1]
res_md <- res_md[grepl("design", criterion), criterion:="Adaptive design features, including adaptive design features demanding real-time decision-making"]
res_md <- res_md[grepl("design", criterion), item_nr:=2]
res_md <- res_md[grepl("assignment", criterion), criterion:="Re-assignment of participants across sub-protocols or randomisation of a single patient several times"]
res_md <- res_md[grepl("assignment", criterion), item_nr:=3]
res_md <- res_md[grepl("impact", criterion), criterion:="Response adaptive randomisation or changing allocation probabilities with an impact on recruitment, consent, and participant management"]
res_md <- res_md[grepl("impact", criterion), item_nr:=4]
res_md <- res_md[grepl("Response", criterion), criterion:="Response adaptive randomisation or changing allocation probabilities with an impact on recruitment, consent, and participant management"]
res_md <- res_md[grepl("Response", criterion), item_nr:=4]
res_md <- res_md[grepl("External", criterion), criterion:="External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data"]
res_md <- res_md[grepl("historical", criterion), criterion:="External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data"]
res_md <- res_md[grepl("outside", criterion), criterion:="External information (collected outside the trial) to augment trial data or external information (collected outside the trial) to replace trial data"]
res_md <- res_md[grepl("External", criterion), item_nr:=5]
res_md <- res_md[grepl("investigational", criterion), criterion:="The trial evaluates multiple investigational products, dose levels, or treatment arms, increasing allocation and dosing complexity"]
res_md <- res_md[grepl("investigational", criterion), item_nr:=6]
res_md <- res_md[grepl("omics", criterion), criterion:="Data integration from diverse sources, such as EHR, imaging, omics, or real-world data"]
res_md <- res_md[grepl("omics", criterion), item_nr:=7]
res_md <- res_md[grepl("integration", criterion), criterion:="Data integration from diverse sources, such as EHR, imaging, omics, or real-world data"]
res_md <- res_md[grepl("integration", criterion), item_nr:=7]
res_md <- res_md[grepl("Borrowing", criterion), criterion:="Borrowing across sub-groups or treatment arms"]
res_md <- res_md[grepl("Borrowing", criterion), item_nr:=8]
res_md <- res_md[grepl("emergency", criterion), criterion:="Trials in public health emergency situations"]
res_md <- res_md[grepl("emergency", criterion), item_nr:=9]

res_md <- res_md[,present:=gsub(r"{\s*\([^\)]+\)}","",present)]
res_md <- res_md[,present:=gsub("\\*", "", present)]
res_md <- res_md[present=="1 ", present:=1]
res_md <- res_md[present=="1 - Multiple dose levels based on body weight, but not multiple investigational products or treatment arms beyond placebo.", present:=1]
res_md <- res_md[present=="Potential", present:=1]
res_md <- res_md[present=="Possibly 1", present:=1]
res_md <- res_md[present=="1 Adjusted to 0 upon reevaluation", present:=0]
res_md$present <- as.numeric(res_md$present)

res_dt <- res_dt[field=="decision", value:=gsub(r"{\s*\([^\)]+\)}","", value)]
res_dt <- res_dt[field=="decision", value:=gsub("\\*", "", value)]
res_dt <- res_dt[field=="decision", value:=tolower(value)]

res_dt <- res_dt[field=="binary", value:=gsub(r"{\s*\([^\)]+\)}","", value)]
res_dt <- res_dt[field=="binary", value:=gsub("\\*", "", value)]

res_dt <- res_dt[field=="score", value:=gsub(r"{\s*\([^\)]+\)}","", value)]
res_dt <- res_dt[field=="score", value:=gsub("\\*", "", value)]
res_dt <- res_dt[field=="score" & value=="0.2 - indicates low complexity based on the provided criteria", value:=0.2]
res_dt <- res_dt[field=="score" & value=="0.2 - _Low Complexity_", value:=0.2]
res_dt <- res_dt[field=="score" & value=="0. nine", value:=0.9]

# Remove duplicates
res_dt <- unique(res_dt, by=c("field", "ctis_id", "model", "prompt_nr"))
res_md <- unique(res_md, by=c("criterion", "ctis_id", "model", "prompt_nr"))

# single trial tables
res_md_single <- res_md[ctis_id==gsub("\\.PDF", "", filename, ignore.case=TRUE)]
res_dt_single <- res_dt[ctis_id==gsub("\\.PDF", "", filename, ignore.case=TRUE)]
res_dt_single$prompt_nr <- as.numeric(res_dt_single$prompt_nr)

# Complexity grid
res_md_single <- merge(res_md_single, res_dt_single[field=="binary",.(value, ctis_id, prompt_nr, model)], all.x=TRUE, by=c("ctis_id", "prompt_nr", "model"))
setnames(res_md_single, "value", "cct")
res_md_single <- res_md_single[cct=="`1`", cct:=1]
res_md_single <- res_md_single[cct=="Hypothetical Answer: `1`", cct:=1]

ggplot(res_md_single, aes(y=str_wrap(criterion,60), x=ctis_id, fill=as.character(present)))+
  geom_tile(color="black")+
  scale_fill_manual(values=c(`1`="blue", `0`="white"))+
  theme_classic()+
  xlab("")+
  ylab("")+
  labs(fill="Item\npresent")

res_md_gt <- unique(res_md_single[,.(item_nr, criterion, present)])

# Final results tables
gt(res_md_gt)
gt(res_dt_single[field %in% c("prob_1", "decision", "score", "binary", "reason")])
