<div align="center">
  <!-- Project Logo -->
  <img src="figures/project_logo.png" alt="Project Logo" width="800"><br><br>

  <!-- Badges Row -->
  <a href="https://www.gnu.org/software/bash/"><img src="https://img.shields.io/badge/BASH-SCRIPTING-2B3539?style=for-the-badge&logo=gnu-bash&logoColor=white" alt="Bash"></a>
  <a href="https://www.r-project.org/"><img src="https://img.shields.io/badge/R-4.2%2B-1E88E5?style=for-the-badge&logo=R&logoColor=white" alt="R Version"></a>
  <a href="https://docs.conda.io/en/latest/"><img src="https://img.shields.io/badge/CONDA-MINICONDA-3EB049?style=for-the-badge&logo=anaconda&logoColor=white" alt="Conda"></a>
  <a href="https://www.python.org/"><img src="https://img.shields.io/badge/PYTHON-3.12%2B-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Python"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-yellow?style=for-the-badge" alt="License: MIT"></a> 

[![Docker Automated build](https://img.shields.io/badge/docker-ready-blue.svg?logo=docker)](https://www.docker.com/)
[![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey.svg)](#quick-start-launch-guides)

</div>

---

# PredKlebAMR_v2: A Hybrid Decentralized Metagenomic Framework for Same-Day Prediction of Meropenem-resistant *Klebsiella pneumoniae* in Lower Respiratory Tract Infections

---


## 📋 Table of Content
* [Overview](#-overview)
* [Workflow](#-workflow)
* [Pipeline Architecture](#-pipeline-architecture)
* [System Requirements](#-system-requirements)
* [Pipeline Usage](#pipeline-usage)
* [Installation & Setup](#installation-&-setup-for-the-application)
* [Quick Start Launch Guides](#quick-start-launch-guides)
* [Citations](#citations)
* [Acknowledgement](#acknowledgement)
* [License](#license)
* [Contact](#contact)
* [Team](#team)

  
## 🎀 Overview
**PredKlebAMR_v2** is an end-to-end diagnostic pipeline that pairs an **Edge Node** (a local edge-computing pipeline) with a **Cloud Node** (a cloud-hosted machine learning (ML) framework). The Cloud Node has previously been developed as [PredKlebAMR-v1](https://github.com/omicscodeathon/predklebamr).
  
#### 💢 Key Features:
*   **Input**: Raw sputum/saliva metagenomic reads directly from an **Oxford Nanopore** sequencer.
*   **Output**: High-accuracy phenotypic predictions of meropenem-resistance in *Klebsiella pneumoniae* genomes.
*   **Execution Time**: Fully optimized to complete execution within an **1-to-2 hour** runtime window.


## 🔄 Workflow
![workflow](https://github.com/omicscodeathon/predklebamr2/blob/d103797422fc882f0a79429b68a410205e50870c/figures/GitHub%20Workflow.png)


## 🛠️ Pipeline Architecture
The Edge Node standardizes five (5) sequential computational phases locally on your hardware:
1.  **Quality Control:** Filters low-accuracy or short reads via `chopper`. 
2.  **Host Depletion:** Minimizes host background by aligning and stripping human DNA reads with `minimap2` and `samtools`.
3.  **Adaptive Sub-Sampling:** Normalizes sequencing depth to the validated Limit of Detection (LoD) using `seqtk`.
4.  **Taxonomic Extraction:** Isolates target pathogen reads (*Klebsiella pneumoniae*, TaxID 573) using `Kraken2`.
5.  **Pathogen Assembly:** Assembles high-fidelity contigs locally via `Raven` without exposing raw patient data.


## 💻 System Requirements 
- **RAM:** Minimum 16 GB recommended.
- **Disk Space:** At least 15 GB of free drive space.
- **OS:** Linux (Ubuntu recommended), macOS, or Windows (via WSL2).
- **Software:** Docker Desktop (must be running prior to starting the application).
- **Browser:** Modern browser (Chrome, Firefox, or Edge). For WSL2 users, wslu is recommended for automatic browser launching.


## 👨🏽‍💻Pipeline Usage
PredKlebAMR-v2 offers users two (2) options:
1. An **Application** (Interactive Dashboard), where users simply click and upload their metagenomic files (raw fastq).
2. A Command-line interface, where users can run the pipeline locally on their PCs via the master (bash) script.


## ⚙️Installation & Setup for the Application
1. **Install Docker Desktop:** Download and install Docker Desktop for your operating system:
    * [Docker for Windows](https://docs.docker.com/desktop/setup/install/windows-install/)
    * [Docker for Mac](https://docs.docker.com/desktop/setup/install/mac-install/)
2. **Start Docker Desktop** and wait until the status indicator in the bottom corner turns green (Engine running).
3. **Download PredKlebAMR-v2:** Clone or download this repository to your local computer:
      ```bash
      git clone https://github.com/omicscodeathon/predklebamr2.git
      cd PredKlebAMR/PredKlebAMR-v2_pipeline_(Docker)


## 🚀Quick Start Launch Guides
Choose the launch method suited to your environment:

### Option A: Windows (One-Click) 
1. Ensure Docker Desktop is active.
2. Double-click `launch_predklebamr.bat`.
3. Open Docker Desktop, navigate to Containers, and click the blue port link (`8080:3838`) next to `predklebamr_app`.

### Option B: macOS (One-Click) 
1. Ensure Docker Desktop is active.
2. Double-click `launch_predklebamr.command`.
      * (Note: If prompted about permissions on first run, open Terminal once and run `chmod +x launch_predklebamr.command`).
3. Access the dashboard via Docker Desktop or open Safari/Chrome to `http://localhost:8080`.

### Option C: Run the Application on Windows without Docker (One-Click)
1. Navigate to the PredKlebAMR-v2 directory.
      ```bash
      cd PredKlebAMR/PredKlebAMR_v2_pipeline
      ```
3. Double-click `launch_predklebamr.bat`. 

### 🖥️ Using the Application 
1. **Upload Input Data:** Select or drag and drop your raw Nanopore sequencing read file (`.fastq`, `.fq`, or `.fastq.gz`) into the **Metagenome Input field**.
2. **Start Analysis:** Click the gold **START EDGE NODE PIPELINE** button.
3. **Monitor Live Status:**
   * **The Execution Monitor** displays real-time progress percentages across QC, depletion, extraction, and assembly.
   * Switch to the **Live Terminal Console** tab to view standard log outputs directly.
4. **Assembly Handoff:** Once assembly finishes, the output FASTA is automatically staged for the downstream prediction engine.

### 🖲️ App Demo:
A four-minute demonstration showing how to use the tool: 

https://github.com/user-attachments/assets/e5ec93f8-2565-46c7-a47b-ce72aaacab72

### Option D: Run Locally on CLI
To run PredKlebAMR-v2 script manually from any terminal (Command-Line Interface) without using Docker or the Application: 
1. **Clone the Repository**
```bash
git clone https://github.com/omicscodeathon/predklebamr2.git
cd scripts/bash_scripts
```
2. **Conda Environment:**
Ensure you have [Miniconda](https://www.anaconda.com/docs/getting-started/miniconda/main) installed.

3. **Run the Pipeline**

The master script dynamically handles environment creation & activation, multi-step pipeline execution, and Cloud Node (web dashboard) launching.

Execute the pipeline on your clinical sequence file, for example:
```bash
chmod +x edge_node.sh
./edge_node.sh  ERR2868205.fastq.gz
```
Upon successful assembly, your default browser will open automatically to the PredKlebAMR Dashboard to evaluate the output assembly.


## 📚Citations
If you use this tool, please acknowledge the foundational resources:
- **PredKlebAMR-v1:** Babajide, A.A., Mordecai, J., Gyasi, K. et al. "PredKlebAMR: A machine learning framework prioritizing sensitivity in Klebsiella pneumoniae resistance profiling." Sci Rep (2026). https://doi.org/10.1038/s41598-026-74806-8
- **Kleborate:** Lam MMC, et al. (2021). "A genomic surveillance framework and tool for Klebsiella pneumoniae and its complex." Nature Communications, 12(1).
- **Ranger:** Wright MN, Ziegler A. (2017). "ranger: A Fast Implementation of Random Forests." Journal of Statistical Software, 77(1).

## 🤝Acknowledgement
This project was supported by:
- Institute for Genomic Medicine Research (IGMR) https://www.igmr.org
- African Society for Bioinformatics and Computational Biology (ASBCB) https://www.asbcb.org
- National Institutes of Health (NIH) Office of Data Science Strategy (ODSS) https://datascience.nih.gov/about/odss 


## ⚖️License
This project is open-source and available under the [MIT License](https://github.com/omicscodeathon/predklebamr2?tab=MIT-1-ov-file#readme).


## 📞Contact
For questions, contributions, or collaborations, please open an [issue](https://github.com/omicscodeathon/predklebamr2/issues) or contact the project lead at [James Mordecai](https://github.com/JimmySmilez) or the project co-lead at [Abiola Babajide](https://github.com/3880132)


## Team
1. [James Mordecai](https://github.com/JimmySmilez) - **Microbiology | Bioinformatics** - *Microbial Bioinformatician, Bash scripter, Statistical (R) analyst, Bio-illustrator, Writer* - **King Fahd University of Petroleum and Minerals (KFUPM), Saudi Arabia**
2. [Abiola Babajide](https://github.com/3880132) - **Microbiology | Data Science | Pharmacology** - *Writer (Manuscript, GitHub), AL & ML enthusiast* - **University of the Western Cape, South Africa**
3. [Chijioke Christopher Uhegwu](https://github.com/chijiokeuhegwu) - Member - **Bioinformatics and Genomics Research Unit, Genomac Institute, Ogbomoso, Nigeria**
4. [Kafilat T. Salvador-Oke](https://github.com/Kafilat1) - *Member* - **Antimicrobial Research Unit, Pharmaceutical Sciences Department, School of Health Sciences, University of KwaZulu-Natal, South Africa**
5. [Soufiana Traore](https://github.com/soufiana102) - *Member* - **African Center of Excellence in Bioinformatics and Data Science (ACE-B), University of Sciences, Techniques, and Technologies of Bamako, Mali**
6. [Edgar Sungwacha](https://github.com/Edgarmarburg) - *Member* - **School of Biomedical Sciences, College of Health Sciences, Jomo Kenyatta University of Agriculture and Technology (JKUAT), Kenya**
7. [Yasmine Machreki](https://github.com/machrekiyasmine-hash) - *Member* - **Laboratory of Analysis, Treatment and Valorization of Environmental Pollutants and Products. Faculty of Pharmacy of Monastir, Tunisia**
8. [Emmanuel Gyamerah](https://github.com/Surgeonnuel) - *Member* - **University of Ghana Medical Centre Ltd. Accra, Ghana**
9. [Shuaib Usman Karuma](https://github.com/Web3Biochemist) - *Member* - **Department of Medical Biochemistry, College of Health Science, University of Abuja, Nigeria**
10. [Olaitan I. Awe](https://github.com/laitanawe) - *Member* - **Institute of Genomic Medical Research (IGMR), United States**
