
# Load libraries ----------------------------------------------------------
library(data.table)
library(ctrdata)
library(tm)
library(textcat)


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
downloaded_files <- list.files(path="250929_ctis_full_db/pdf_downloads/", recursive=TRUE)
saveRDS(downloaded_files, "data/250929_ctis_full_db_pdf_downloads.rds")
downloaded_files <- readRDS("data/250929_ctis_full_db_pdf_downloads.rds")

# Subset to until now included trials only
downloaded_files <- c(downloaded_files[grepl(paste(ctis_dt$ctis_id[1:2000], sep="|", collapse="|"), downloaded_files)], downloaded_files[grepl(paste(ctis_dt$ctis_id[2001:length(ctis_dt$ctis_id)], sep="|", collapse="|"), downloaded_files)])

# Subset filenames to study protocols
tmp <- downloaded_files[grepl("d1", downloaded_files, ignore.case=TRUE)]

# Remove files that are not study protocols
# NOTE: This step must be checked and changed manually!
tmp <- tmp[! grepl(paste(c("synopsis","synopis", "Synpss", "Rcrtmnt", "Patient facing", "manual", "modification", "sub", "SS", "SM", "TMG", "Amedment", "Statistical Analysis plan", "clasi-a", "ISA", "PACL", "D10", "D12", "Cover page", "page signee", "score", "justification", "PSP", "SbjctInfaICF", "Assessment", "lay", "summary", "clarification", "letter", "tc", "cc", "appendix", "memo", "amendment", "form", "questionnaire", "list", "administrative", "track", "annexe", "annex", "addendum", "sigpage", "signature", "statement", "GR", "GR", "GRC", "EL", "BE FR", "BE NL", "HU", "IT", "SK", "ES", "BG", "PL", "CZ", "german", "italian", "spanish", "soc", "redline", "changes", "pregnancy", "scale", "DE", "eCRF", "Revision History", "Approval From", "Note to File", "Instructions", "admin-change", "add", "pcl", "Blank", "Supporting Document", "ECM", "Arriens", "Anexo", "Note", "flow chart", "CRF", "Module,", "Carte patient", "NSCLC", "PDAC", "FR"), collapse='|'), tmp, ignore.case=TRUE)]
doc_dt <- data.table(ctis_id=substr(tmp, 1, 17), doc=tmp)
doc_dt <- doc_dt[,count:=uniqueN(doc), by="ctis_id"]

# Remove specific cases manually (e.g., because of duplets)
# NOTE: This step must be checked and changed manually!
doc_dt <- doc_dt[ctis_id=="2023-509607-32-00" & doc!="2023-509607-32-00/Protocol - D1 LiLaprotocol 2023-509607-32-00 - 76760.PDF", doc:=NA]
doc_dt <- doc_dt[is.na(doc)==FALSE]

# For multiple real study protocols select last version
doc_dt <- doc_dt[,.SD[.N], by="ctis_id"]

# Subset to trials with downloaded PDFs
ctis_dt <- ctis_dt[ctis_id %in% doc_dt$ctis_id]


# Import PDF study protocols ----------------------------------------------
# create full paths for documents
doc_dt <- doc_dt[,main_doc_path:=paste0("250929_ctis_full_db/pdf_downloads/", doc)]

# import ISO 639-2 language codes, downloaded from https://www.iso.org/iso-639-language-code
iso_language_codes <- fread("data/ISO-639-2_utf-8.txt")
iso_language_codes_mod <- iso_language_codes[is.na(V3)==FALSE & V3!=""]

# create text corpus from all study protocols
sp_corpus <- list()
i=1
for(i in 1:nrow(doc_dt))
{
  tryCatch({
    # select PDF to import
    pdf_to_import <- doc_dt$main_doc_path[i]
    # first import to check language on first 10 pages for "real" import (language used on most pages of the first 10 pages)
    language_for_import <- textcat(Corpus(URISource(pdf_to_import), readerControl=list(reader=readPDF(engine="pdftools"), language="en"))[[1]]$content[1:10])
    language_for_import <- names(sort(table(language_for_import),decreasing=TRUE)[1])
    # convert language to ISO 639-2 code
    language_for_import_iso <- iso_language_codes_mod[grepl(stringr::str_to_title(language_for_import), V4)]$V3
    # create corpus of single document
    document <- Corpus(URISource(pdf_to_import), readerControl=list(reader=readPDF(engine="pdftools"), language=language_for_import_iso))
    # add meta data, first CTIS ID
    meta(document, tag="ctis_id") <- doc_dt$ctis_id[i]
    # add language
    meta(document, tag="language") <- language_for_import
    # add language ISO code
    meta(document, tag="language_iso") <- language_for_import_iso
    # add document page number
    meta(document, tag="pages") <- length(document[[1]]$content)
    # add file name
    meta(document, tag="From") <- substr(doc_dt$doc[i], 19, nchar(doc_dt$doc[i]))
    eval(parse(text=paste0("sp_corpus$`", i, "` <- document")))
    print(meta(document))
  }, error=function(e){})
}
sp_corpus <- do.call(function(...) c(..., recursive = TRUE), sp_corpus)
meta(sp_corpus, tag="strings", type="corpus") <- "Study protocols"
saveRDS(sp_corpus, "data/251026_ctis_full_db_sp_corpus_down250929.rds")
sp_corpus <- readRDS("data/251026_ctis_full_db_sp_corpus_down250929.rds")
sp_corpus_dt <- data.table(meta(sp_corpus))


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

sp_corpus_short <- list()
pages_to_extract <- na.omit(data.table(From=as.character(NA), i=as.numeric(NA), design=as.numeric(NA), statistics=as.numeric(NA), stop=as.numeric(NA)))
i=1
for(i in 1:nrow(sp_corpus_dt))
{
  tryCatch({
    pdf_txt_for_extraction <- eval(parse(text=paste0("content(sp_corpus)$`", i, "`[1]$content")))
    idx <- eval(parse(text=paste0("content(sp_corpus)$`", i, "`[2]$meta$id")))
    pages <- extract_relevant_pages(pdf_txt_for_extraction)
    if(is.null(idx)==TRUE) idx=NA
    tmp <- data.table(From=idx, i=i, design=pages[1], statistics=pages[2], stop=pages[3])

    pages_to_extract <- rbind(pages_to_extract, tmp)

    if(is.na(pages[1])==FALSE) {
      if(is.na(pages[3])==FALSE)
      {
        # shorten PDF in corpus accordingly
        eval(parse(text=paste0("doc <- VCorpus(VectorSource(PlainTextDocument(content(sp_corpus)$`", i, "`[1]$content[pages[1]:pages[3]])))")))
        doc$content$meta <- NULL
        meta(doc, tag="ctis_id") <- sp_corpus_dt[From==idx]$ctis_id
        meta(doc, tag="language") <- sp_corpus_dt[From==idx]$language
        meta(doc, tag="language_iso") <- sp_corpus_dt[From==idx]$language_iso
        meta(doc, tag="pages") <- sp_corpus_dt[From==idx]$pages
        meta(doc, tag="pages_short") <- length(doc$content$content$content)
        meta(doc, tag="From") <- sp_corpus_dt[From==idx]$From
        doc$dmeta <- meta(doc)[-c(2),]
        eval(parse(text=paste0("sp_corpus_short$`", i, "` <- doc")))
      }
    }
  }, error=function(e){})
}

sp_corpus_short <- do.call(function(...) c(..., recursive = TRUE), sp_corpus_short)
meta(sp_corpus_short, tag="strings", type="corpus") <- "Study protocols short"
fwrite(pages_to_extract, "data/251026_ctis_full_db_pages_to_extract_down250929.csv")
saveRDS(sp_corpus_short, "data/251026_ctis_full_db_sp_corpus_short_down250929.rds")

sp_corpus_short <- readRDS("data/251026_ctis_full_db_sp_corpus_short_down250929.rds")
pages_to_extract <- fread("data/251026_ctis_full_db_pages_to_extract_down250929.csv")
doc_dt <- doc_dt[,From:=gsub(paste0(ctis_id, "/"), "", doc), by="doc"]
pages_to_extract <- merge(pages_to_extract, doc_dt[,.(ctis_id, From)], all.x=TRUE, by="From")