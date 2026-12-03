# Complex clincal trials in CTIS
Identification and characterisation of complex clincal trials (CCT) in the European Medicines Agencys (EMAs) publicly facing Clinical Trials Information System (CTIS)

## Table of contents

- [Characterisation of complex clinical trials in the European regulatory context](#characterisation-of-complex-clinical-trials-in-the-european-regulatory-context)
- [Technical documentation](#technical-documentation)
  - [Hardware and software needed](#hardware-and-software-needed)
  - [Workflow overview](#workflow-overview)
    - [1) CTIS download](#1-ctis-download-ctis_data_downloadr)
    - [2) CTIS data processing](#2-ctis-data-processing-ctis_data_processingr)
    - [3) LLM identification and characterisation of CCTs](#3-llm-identification-and-characterisation-of-ccts-llm_classificationr)
    - [4) CCT complexity matrix](#4-cct-complexity-matrix-llm_analysisr)

## Characterisation of complex clinical trials in the European regulatory context

This repository is an output of the European Medicines Agency (EMA) tender **"Characterisation of complex clinical trials in the European regulatory context"** (Tender ID EMA/2020/46/TDA/L3.02 – ROC40 – SC04), delivered by the **CONFIRMS** consortium (**CON**sortium **F**or **I**nnovation in **R**egulatory **M**edical **S**tatistics).

The technical documentation supporting the CONFIRMS approach to identifying and characterising complex clinical trials (CCTs) within the Clinical Trials Information System (CTIS) has been consolidated into this publicly accessible code repository. The repository provides the full set of materials required for stakeholders to implement the approach, reproduce the findings, and determine complex clinical trial characteristics in their own settings. It contains the programming code used for data extraction and classification, the search terms and query definitions applied to CTIS records, process descriptions documenting each step of the identification and characterisation workflow, and the characteristics matrix derived from the Delphi consensus that operationalises the CCT criteria. Accompanying documentation (this README and inline comments) describes the environment, dependencies, and execution steps needed to run the code, so that regulators, sponsors, methodologists, and other stakeholders can apply or adapt the methodology independently.

The repository is provided as a self-contained RStudio project, including an `.Rproj` project file and the associated project folder structure, so that stakeholders can open and run the code within a consistent working environment. The analysis scripts are located in the `scripts/` folder, while the input data files they read from are expected in the `data/` folder. Paths within the scripts are specified relative to the project root, so no manual path editing is required once the project is opened. To ensure computational reproducibility, package dependencies are captured using `renv`: the accompanying lockfile records the exact package versions used in this work, allowing the original environment to be restored with a single `renv::restore()` call before the code is executed. The repository additionally includes a `SKILL.md` file and the classification prompt in Markdown format.

All materials are released under an open licence (GNU General Public License, Version 3, 29 June 2007) to support transparency, reuse, and reproducibility.


## Technical documentation

In the following we describe the approach for identifying complex clinical trials (CCTs) in CTIS using an LLM-based workflow that:

1. **downloads** available study protocols from the publicly facing CTIS,
2. **processes and analyses** those protocols,
3. **characterises** the respective trial(s) as complex or non-complex, and
4. **creates a complexity matrix** for the respective trial(s) across the complexity items.

### Hardware and software needed

A local Graphics Processing Unit (GPU) server with restricted access is required to host, prompt, and run the LLM, ensuring data protection and safety.

The local GPU server that this workflow was tested on has the following specifications:

- **Motherboard:** Supermicro MBD-H13SRA-F-O
- **Working memory:** Kingston KSM56R46BD4-64MD, 64 GB
- **Processor:** Ryzen ThreadRipper 9980X, 3.2 GHz, 64 cores, 128 threads
- **GPU:** NVIDIA RTX PRO 6000 Blackwell Max-Q Workstation Edition, 96 GB GDDR7
  - 24,064 CUDA cores
  - 5th-generation tensor cores
  - 4th-generation ray tracing cores
  - 3511 AI TOPS
  - Memory bandwidth 1792 GB/s
  - NVIDIA display driver version 590.44.01
- **Operating system:** Debian GNU/Linux 13.2 (trixie)
- **R:** tested on version 4.5.2 (2025-10-31)
- **Ollama:** tested on version 0.20.6

### Workflow overview

<img src="workflow.png" alt="Workflow overview: from public CTIS download to a per-trial complexity matrix" width="480">

#### 1) CTIS download (`ctis_data_download.R`)

First, a list of all trials of interest must be downloaded directly from CTIS via the [publicly accessible search](https://euclinicaltrials.eu/search-for-clinical-trials/?lang=en) by performing a search with the query terms of interest. The respective csv document should be placed in the data folder and named CTIS_trials_20250929.csv. 

Thereafter, CTIS is queried using the R package `ctrdata` (also searching the publicly accessible CTIS only) via the function `ctrLoadQueryIntoDb()`, with the parameter `queryterm` set to the search criterion `number` (referring to the search field "Trial number") for each of the acquired CTIS trial IDs, and the parameter `documents.regexp` set to `"d1."`. This term restricts the data extraction to trials that have a document available for download containing the term "d1". Data are downloaded into an RSQLite database and into local file storage.

#### 2) CTIS data processing (`ctis_data_processing.R`)

In- and exclusion criteria (see the examples below) are set and executed, and all files that are not study protocols (i.e., synopsis, amendment, memo, manual) are removed. If multiple study protocols per trial are downloaded, the last version uploaded is selected for further downstream processing.

> **Note:** This step has to be checked manually; no automation is currently possible, as no clear document naming convention is enforced in CTIS.

**Example inclusion criteria:**

- Trials labelled in CTIS as Phase II, Phase II and III integrated, Phase III, or Phase III and IV integrated
- Trials in CTIS with a study protocol labelled "D1" uploaded and publicly accessible for download

**Example exclusion criteria:**

- Trials in CTIS with the following status:
  - "Revoked" (status code 10)
  - "Not authorized" (status code 11)

Next, plain text from the study protocols of all included trials is imported into a text corpus. This is done in R using the `tm` package function `Corpus()`, with the parameter `URISource` set to the local file location of the PDFs (i.e., where the study protocol PDF was saved) and `readerControl` set to the PDF engine `pdftools`. `pdftools` is based on `libpoppler`, an open-source PDF rendering library based on the Poppler project (itself derived from Xpdf), widely used to read, render, and extract content from PDF files across applications and programming environments.

The table of contents is then extracted from each study protocol based on the occurrence of more than two consecutive dots. The main problem with study protocols in PDF form is that PDFs are inherently unstructured and messy file types. Leveraging this workaround allows section heading names and their respective starting pages to be retrieved without computationally heavy and error-prone conversions to other file types that make use of formatting (i.e., markdown files).

The table of contents is then searched for the occurrence of the terms "design", "statistic", "appendi", "references", "background", "introduction", and "abbreviations", and the integer (with at least two consecutive digits, to avoid synopsis tables in the first few pages) that immediately follows the term after one or more dots is extracted. The study protocol is then subset to the pages between design and references/appendices/abbreviations only. If design occurs before introduction/background (i.e., in a synopsis), the protocol is subset to the pages between design and background/introduction/abbreviations only.

These steps allow quick searches and text processing in the steps that follow, ensuring that computationally heavy tasks such as tokenisation and embedding in LLMs can be done quickly and seamlessly. This further reduces the token load, as current LLMs are limited by their specific context window and cannot include more text (e.g., study protocol instructions) without complex workarounds.

#### 3) LLM identification and characterisation of CCTs (`LLM_classification.R`)

The LLM is hosted via the platform Ollama. Ollama is a lightweight, open-source platform that allows large language models to be run locally through a simple command-line interface, enabling models such as Llama, Mistral, and Gemma to be downloaded, managed, and interacted with without relying on cloud services. It handles model optimisation, GPU/CPU acceleration, and memory management behind the scenes, allowing the user to chat with models, generate embeddings, or serve a local API with minimal setup. Custom models can be created using Modelfiles, Ollama can be integrated into applications via REST endpoints, and everything can be run completely offline, making it useful for privacy-sensitive workflows, prototyping, and edge-device AI development.

The LLM is prompted from R using the `httr2` package to directly address the Ollama REST API via cURL.

To allow easier handling (i.e., extracting single studies in a `for` loop), the `tm` text corpus object is converted to a `quanteda` text corpus object using the function `corpus()`, with the parameter `docvars` set to the corpus' metadata. The corpus metadata and document names are added with the respective `quanteda` functions (i.e., `docvars()`, `docnames()`).

In a `for` loop running through all included study protocols (one at a time), the corpus object is subset to a single study protocol using the `quanteda` function `corpus_subset()`.

Due to GPU resource and time limitations, and the limited context windows of the LLMs available via Ollama, the original text from the study protocol (already shortened as described above) is cut after 200,000 characters using the function `str_trunc()` from the `stringr` package. Non-ASCII symbols and backslashes are also removed from the text, as they would interfere with the REST API.

The final prompt is created as a character vector consisting of the prompt (outlined below, saved as a plain text document and loaded into R) and the shortened, truncated study protocol.

Next, the LLM is prompted via its REST API using the `request()` function of the `httr2` package, with:

- the URL set to `http://localhost:11434/api/generate` to allow prompt generation,
- the parameter `model` set to the model of interest, e.g., `llama3.3:70b`, `gemma4:31b`, `nemotron:70b`, `gpt-oss:120b`, or `mistral-medium-3.5:128b`,
- the request method set to `POST`, and
- the request body including the final prompt (as outlined below) and the following model parameters:
  - `stream` set to `false`
  - `seed` set to `42`
  - `num_ctx` set to `49152`, corresponding to an increased context window that was handled well by the available GPU and time resources during test runs
  - `logprobs` set to `TRUE`
  - `top_logprobs` set to `20`
  - `top_k` set to `20`

These settings allow the retrieval of the top 20 tokens alongside their logprobs for each token of the response. For reference, the maximum possible context window for Ollama models (128k) corresponds to a `num_ctx` of `131072`.

The model's response is then fetched with the `httr2` function `resp_body_json()`. The received character vector in JSON format is reformatted to a `data.table` (from the `data.table` package) to allow fast and easy downstream processing. In addition, the output is forced into markdown tables, which are fetched using the `extract_md_tables()` function from the `readMDTable` package and directly converted into `data.table` format.

Logprobs are retrieved based on the "FLAG" set in the output to achieve consistency across models and prompts. Logprob outputs are truncated to the occurrence of "FLAG" and the respective table row indicating the binary (0 or 1) response for CCT classification by the LLM, after the thinking output (in thinking models), using regex (with `grepl()`). In detail, the JSON output from the LLM is converted to a table with two columns for each final token: the first column gives the individual tokens (all top 20 potential tokens for the final token), and the second column gives their respective logprobs. Every output occurring before "FLAG" is removed, as these are the tokens and logprobs of the thinking output. Thereafter, the table rows indicating the binary (0 or 1) response tokens are identified using regex, and the respective logprobs for these tokens are retrieved and calculated as a probability score (`elogprob`).

The final results are saved in two CSV files:

- `_results_multiple_dt.csv` — the full classification results, with text answers, numeric answers, and implicit and explicit probabilities.
- `_results_multiple_md_dt.csv` — the full CCT matrix results (i.e., a trial-by-complexity-item matrix).

#### 4) CCT complexity matrix (`LLM_analysis.R`)

This R script takes the raw outputs of the LLM-based CCT classification and turns them into the summary tables and figures.

The first part of the script harmonises the data. Because model outputs are not perfectly regular, it standardises model and field names, strips markdown and parenthetical annotations from the text, and maps the free-text criterion labels onto the complexity items, assigning each a fixed item number. It also coerces the various ways the model expressed "present", "absent", and probability values into clean numeric fields, and removes duplicate records so that each trial–model–prompt combination is represented once.

The remaining sections generate the analytical outputs. A completion-rate calculation quantifies, for each model and prompt, the proportion of protocols that yielded a structurally valid, parseable classification, and displays this as a bar chart. A prevalence calculation then derives the estimated proportion of complex trials under each of the three output encodings (binary, explicit probability, and implicit probability). Finally, the script summarises the complexity profile of the classified trials: the number of items present per trial by CCT label (as a boxplot), the frequency of each individual item by label (as a shaded tile plot), and a per-trial complexity grid across all complexity items for the trials classified as complex (as a heatmap), accompanied by a lookup table linking item numbers to their full criterion definitions.

> **Note:** The denominators used for the completion-rate and prevalence percentages are hard-coded (see the inline comments) and must be updated to match the total number of downloaded and assessed trials before the script is run on a new dataset.

> **Note:** The `elogprob` token probability scores for the answer "1" are defined as the *implicit* probability, and the answer "1" generated directly by the LLM as its response is defined as the *explicit* probability.
