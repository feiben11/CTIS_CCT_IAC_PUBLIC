
# Load libraries ----------------------------------------------------------
library(data.table)
library(ggplot2)
library(pheatmap)
library(gt)


# Import data -------------------------------------------------------------
res_md <- fread("data/260729_results_multiple_md_dt.csv")
res_dt <- fread("data/260729_results_multiple_dt.csv")
res_dt <- res_dt[field!="raw_response"]


# Harmonize field names ---------------------------------------------------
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


# Remove duplicates -------------------------------------------------------
res_dt <- unique(res_dt, by=c("field", "ctis_id", "model", "prompt_nr"))
res_md <- unique(res_md, by=c("criterion", "ctis_id", "model", "prompt_nr"))


# Completion rate ---------------------------------------------------------
comp_rate <- unique(res_dt[,.N,by=c("prompt_nr", "model", "field")], by=c("prompt_nr", "model", "N"))
comp_rate <- comp_rate[,!c("field")]
comp_rate <- comp_rate[,N:=N/1687*100] # change 1612 to full number of downloaded trials
cols <- paletteer::paletteer_d("ggsci::lanonc_lancet")[4:4]

plot2 <- ggplot(comp_rate, aes(x=model, y=N, fill=as.character(prompt_nr)))+
  geom_bar(stat="identity", position="dodge", color="black")+
  geom_text(aes(label=paste0(round(N,0), "%")), vjust=3, color="white")+
  theme_classic()+
  labs(fill="Prompt\nNr.")+
  xlab("LLM")+
  ylab("N (%)")+
  scale_fill_manual(values=cols)+
  scale_y_continuous(expand=c(0,0), limits=c(0,100))+
  scale_x_discrete(labels = scales::label_wrap(10))

plot2


# Prevalence figure -------------------------------------------------------
prev <- res_dt[field %in% c("binary", "prob_1", "score"),.(ctis_id, model, prompt_nr, field, value)]
prev <- dcast(prev, ctis_id+model+prompt_nr~field, value.var="value")
prev$binary <- as.numeric(prev$binary)
prev$prob_1 <- as.numeric(prev$prob_1)
prev$score <- as.numeric(prev$score)

binary_dt <- prev[binary==1,.N,by=c("model", "prompt_nr")]
binary_dt <- binary_dt[,perc:=N/1612*100] # change 1612 to full number of assessed trials
imp_prob_dt <- prev[prob_1>0.5,.N,by=c("model", "prompt_nr")]
imp_prob_dt <- imp_prob_dt[,perc:=N/1612*100] # change 1612 to full number of assessed trials
exp_prob_dt <- prev[score>0.5,.N,by=c("model", "prompt_nr")]
exp_prob_dt <- exp_prob_dt[,perc:=N/1612*100] # change 1612 to full number of assessed trials

prev_dt <- merge(binary_dt, imp_prob_dt, all.x=TRUE, by=c("model", "prompt_nr"))
prev_dt <- merge(prev_dt, exp_prob_dt, all.x=TRUE, by=c("model", "prompt_nr"))
prev_dt$N.x <- NULL
prev_dt$N.y <- NULL
prev_dt$N <- NULL
colnames(prev_dt) <- c("model", "prompt_nr", "binary", "implicit_prob", "explicit_prob")
prev_dt <- melt(prev_dt, id.vars=c("model", "prompt_nr"))
prev_dt <- prev_dt[variable=="implicit_prob", variable:="implicit probability"]
prev_dt <- prev_dt[variable=="explicit_prob", variable:="explicit probability"]

cols <- paletteer::paletteer_d("ggsci::lanonc_lancet")[4:4]
plotit <- ggplot(prev_dt, aes(x=model, y=value, fill=as.character(prompt_nr)))+
  geom_bar(stat="identity", position="dodge", color="black")+
  geom_text(aes(label=paste0(round(value,1), "%")), vjust=3, color="white")+
  theme_classic()+
  labs(fill="Prompt\nNr.")+
  xlab("LLM")+
  ylab("Prevalence (%)")+
  scale_fill_manual(values=cols)+
  scale_y_continuous(expand=c(0,0), limits=c(0,100))+
  scale_x_discrete(labels = scales::label_wrap(10))+
  facet_grid(~variable)
plotit

res_dt$prompt_nr <- as.numeric(res_dt$prompt_nr)
res_md_sum <- copy(res_md)
res_md_sum <- res_md_sum[,item_sum:=sum(present), by="ctis_id"]
res_md_sum <- merge(res_md_sum, res_dt[field=="binary",.(value, ctis_id, prompt_nr, model)], all.x=TRUE, by=c("ctis_id", "prompt_nr", "model"))
setnames(res_md_sum, "value", "cct")
res_md_sum <- res_md_sum[cct=="`1`", cct:=1]
res_md_sum <- res_md_sum[cct=="Hypothetical Answer: `1`", cct:=1]
res_md_sum <- res_md_sum[,item_sum_by_cct:=sum(present, na.rm=TRUE), by=c("cct", "item_nr")]
res_md_sum_u <- unique(res_md_sum[,.(cct, item_nr, criterion, item_sum_by_cct)])
res_md_sum_u <- res_md_sum_u[cct==1, item_sum_by_cct_perc:=round(item_sum_by_cct/uniqueN(res_md_sum[cct==1]$ctis_id)*100,0)]
res_md_sum_u <- res_md_sum_u[cct==0, item_sum_by_cct_perc:=round(item_sum_by_cct/uniqueN(res_md_sum[cct==0]$ctis_id)*100,0)]

plotit <- ggplot(res_md_sum_u, aes(x=cct, y=criterion, fill=item_sum_by_cct_perc))+
  geom_tile(color="black")+
  geom_text(data=res_md_sum_u[item_sum_by_cct_perc>50], aes(label=paste0(item_sum_by_cct_perc, "%")), color="white")+
  geom_text(data=res_md_sum_u[item_sum_by_cct_perc<=50], aes(label=paste0(item_sum_by_cct_perc, "%")), color="black")+
  scale_fill_gradient(low="white", high="blue")+
  scale_y_discrete(labels = scales::label_wrap(60))+
  labs(fill="N (%)")+
  xlab("CCT")+
  ylab("Item")+
  ggtitle("CCT label from D6")+
  theme_classic()
plotit

plot1 <- ggplot(res_md_sum, aes(x=cct, y=item_sum, fill=cct))+
  geom_boxplot()+
  theme_bw()+
  xlab("CCT")+
  ylab("Number of items\npresent in study protocol")+
  paletteer::scale_fill_paletteer_d("nbapalettes::cavaliers_retro")+
  theme(legend.position="")

plot1


# Complexity grid ---------------------------------------------------------
res_md <- merge(res_md, res_dt[field=="binary",.(value, ctis_id, prompt_nr, model)], all.x=TRUE, by=c("ctis_id", "prompt_nr", "model"))
setnames(res_md, "value", "cct")
res_md <- res_md[cct=="`1`", cct:=1]
res_md <- res_md[cct=="Hypothetical Answer: `1`", cct:=1]

res_md_wd <- res_md[cct==1,.(ctis_id, item_nr, present)]
res_md_wd <- dcast(res_md_wd, ctis_id~item_nr)
res_md_wd[is.na(res_md_wd)] <- 0
res_md_mt <- as.data.frame(res_md_wd[,-1], row.names=res_md_wd$ctis_id)
res_md_mt <- as.matrix(res_md_mt)

plotit <- pheatmap(res_md_mt,
                   color=c("white", "blue"),
                   border_color="black",
                   cellwidth=10,
                   cellheight=5,
                   fontsize_row=6,
                   legend=FALSE)

res_md_gt <- unique(res_md[,.(item_nr, criterion)])
gt(res_md_gt)
