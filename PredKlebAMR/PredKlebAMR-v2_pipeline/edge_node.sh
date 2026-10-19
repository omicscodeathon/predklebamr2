#!/bin/bash

# --- CONFIGURATION & PATH RESOLUTION ---
# The absolute path of the directory containing this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RAW_FASTQ=$1
HUMAN_FASTA="$SCRIPT_DIR/pipeline_resources/chm13v2.0.fasta.gz"
HUMAN_REF_MMI="$SCRIPT_DIR/pipeline_resources/human_ref.mmi"
KRAKEN_DB="$SCRIPT_DIR/pipeline_resources/local_kraken_db"
OUT_DIR="$SCRIPT_DIR/clinical_output"
THREADS=4

# Exit immediately if input FASTQ is missing
if [ -z "$RAW_FASTQ" ]; then
    echo "❌ Error: No input FASTQ file provided."
    echo "Usage: ./edge_node.sh <input_file.fastq>"
    exit 1
fi

echo "PROGRESS:5:Initializing cross-platform environment..."

# --- UNIVERSAL CONDA DETECTION ENGINE ---
set +e # Temporarily allow non-zero returns during probing

CONDA_SH=""

# Method 1: Check if conda is already in PATH
if command -v conda &> /dev/null; then
    CONDA_BASE_DIR="$(conda info --base 2>/dev/null)"
    if [ -f "$CONDA_BASE_DIR/etc/profile.d/conda.sh" ]; then
        CONDA_SH="$CONDA_BASE_DIR/etc/profile.d/conda.sh"
    fi
fi

# Method 2: Probe shell profile configs (.bashrc, .bash_profile, .zshrc, .profile)
if [ -z "$CONDA_SH" ]; then
    for profile in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc" "$HOME/.profile"; do
        if [ -f "$profile" ]; then
            # Extract conda.sh path referenced in user shell configuration
            EXTRACTED_PATH=$(grep -oE "['\"][^'\"]*etc/profile\.d/conda\.sh['\"]" "$profile" | tr -d "'\"" | head -n 1)
            if [ -n "$EXTRACTED_PATH" ] && [ -f "$EXTRACTED_PATH" ]; then
                CONDA_SH="$EXTRACTED_PATH"
                break
            fi
        fi
    done
fi

# Method 3: Direct filesystem search across Linux & macOS standard directories
if [ -z "$CONDA_SH" ]; then
    SEARCH_LOCATIONS=(
        "$HOME/miniconda3/etc/profile.d/conda.sh"
        "$HOME/anaconda3/etc/profile.d/conda.sh"
        "$HOME/miniforge3/etc/profile.d/conda.sh"
        "$HOME/.local/share/mamba/etc/profile.d/conda.sh"
        "/opt/conda/etc/profile.d/conda.sh"
        "/opt/homebrew/Caskroom/miniconda/base/etc/profile.d/conda.sh"
        "/usr/local/miniconda3/etc/profile.d/conda.sh"
        "/usr/local/anaconda3/etc/profile.d/conda.sh"
    )

    # Dynamically include all user directories (/home/* on Linux, /Users/* on macOS)
    for base_user in /home/* /Users/*; do
        if [ -d "$base_user" ]; then
            SEARCH_LOCATIONS+=(
                "$base_user/miniconda3/etc/profile.d/conda.sh"
                "$base_user/anaconda3/etc/profile.d/conda.sh"
                "$base_user/miniforge3/etc/profile.d/conda.sh"
            )
        fi
    done

    for candidate in "${SEARCH_LOCATIONS[@]}"; do
        if [ -f "$candidate" ]; then
            CONDA_SH="$candidate"
            break
        fi
    done
fi

# Validate Conda sourcing
if [ -n "$CONDA_SH" ]; then
    echo "✅ Conda engine located at: $CONDA_SH"
    source "$CONDA_SH"
else
    echo "❌ ERROR: Unable to locate Conda installation on this system."
    echo "Please ensure Miniconda, Anaconda, or Miniforge is installed."
    exit 1
fi

# Enable strict error checking for pipeline execution
set -eo pipefail

# Activate or create Edge_Node environment
if conda info --envs | grep -q "Edge_Node"; then
   echo "✅ Conda Environment 'Edge_Node' verified."
else
   echo "📦 Creating 'Edge_Node' Conda environment from YAML..."
   conda env create -f "$SCRIPT_DIR/Edge_Node_Environment.yaml"
fi

conda activate Edge_Node
echo "🚀 ENVIRONMENT ACTIVATED SUCCESSFULLY"

# --- DIRECTORY SETUP & RESOURCE VERIFICATION ---
mkdir -p "$OUT_DIR"
mkdir -p "$KRAKEN_DB"
mkdir -p "$SCRIPT_DIR/pipeline_resources"

# Human Reference Check
if [ ! -f "$HUMAN_REF_MMI" ] || [ ! -s "$HUMAN_REF_MMI" ]; then
    rm -f "$HUMAN_REF_MMI"
    if [ ! -f "$HUMAN_FASTA" ]; then
        echo "PROGRESS:10:Downloading Human Reference Genome (T2T-CHM13 v2.0)..."
        wget --no-check-certificate https://t2t.gi.ucsc.edu/chm13/hub/t2t-chm13-v2.0/genome/chm13v2.0.fasta.gz -O "$HUMAN_FASTA"
    fi
    echo "PROGRESS:12:Building Minimap2 Human Reference Index..."
    minimap2 -t $THREADS -I 3G -d "$HUMAN_REF_MMI" "$HUMAN_FASTA"
    rm -f "$HUMAN_FASTA"
else
    echo "✅ Human reference index already exists."
fi

# Kraken2 Database Check
if [ ! -f "$KRAKEN_DB/hash.k2d" ]; then
    echo "PROGRESS:15:Downloading 8GB Kraken2 Microbial Database..."
    rm -rf "$SCRIPT_DIR/local_kraken_db" ./local_kraken_db
    mkdir -p "$KRAKEN_DB"
    curl -L https://genome-idx.s3.amazonaws.com/kraken/k2_pluspf_08gb_20240112.tar.gz | tar -xzvf - -C "$KRAKEN_DB"
else
    echo "✅ Kraken2 database already exists at $KRAKEN_DB."
fi

echo "🎉 SETUP COMPLETE 🎉"

# --- PIPELINE EXECUTION ---

# Step 1: Quality Control
echo "PROGRESS:20:Step 1/5 - Quality Filtering with Chopper"
chopper -q 10 -l 500 < "$RAW_FASTQ" > "$OUT_DIR/qc_filtered.fastq"

# Step 2: Human Host Depletion
echo "PROGRESS:40:Step 2/5 - Removing Human Host Reads"
minimap2 -t $THREADS -ax map-ont --split-prefix "$OUT_DIR/wsl_idx_tmp" "$HUMAN_REF_MMI" "$OUT_DIR/qc_filtered.fastq" \
          | samtools fastq -f 4 - > "$OUT_DIR/dehosted_microbiome.fastq"

# Step 3: Adaptive Sub-sampling
echo "PROGRESS:55:Step 3/5 - Evaluating Dataset Size & Sub-sampling"
MAX_READS=2000000
TOTAL_LINES=$(wc -l < "$OUT_DIR/dehosted_microbiome.fastq")
ACTUAL_READS=$((TOTAL_LINES / 4))

if [ "$ACTUAL_READS" -le "$MAX_READS" ]; then
    cp "$OUT_DIR/dehosted_microbiome.fastq" "$OUT_DIR/sampled_microbiome.fastq"
else
    seqtk sample -s100 "$OUT_DIR/dehosted_microbiome.fastq" "$MAX_READS" > "$OUT_DIR/sampled_microbiome.fastq"
fi

# Step 4: Taxonomic Extraction
echo "PROGRESS:70:Step 4/5 - Extracting Klebsiella Reads via Kraken2"
kraken2 --db "$KRAKEN_DB" --threads $THREADS --output "$OUT_DIR/kraken_raw.out" --report "$OUT_DIR/kraken_report.txt" \
"$OUT_DIR/sampled_microbiome.fastq"

extract_kraken_reads.py -k "$OUT_DIR/kraken_raw.out" \
                        -r "$OUT_DIR/kraken_report.txt" \
                        -s "$OUT_DIR/sampled_microbiome.fastq" \
                        -o "$OUT_DIR/isolated_klebsiella.fastq" \
                        -t 573 --include-children --fastq-output

# --- STEP 5: ASSEMBLY ---
echo "PROGRESS:88:Step 5/5 - Assembling Target Genome with Raven"
ASSEMBLY_FASTA="$OUT_DIR/patient_klebsiella_assembly.fasta"

# Execute Raven assembly
raven --threads $THREADS "$OUT_DIR/isolated_klebsiella.fastq" > "$ASSEMBLY_FASTA"

# --- ASSEMBLY VERIFICATION CHECK ---
# Check if assembly file is missing, empty (0 bytes), or lacks valid FASTA headers ('>')
if [ ! -s "$ASSEMBLY_FASTA" ] || ! grep -q "^>" "$ASSEMBLY_FASTA"; then
    echo "======================================================="
    echo "❌ ASSEMBLY ERROR:"
    echo "There isn't enough Klebsiella pneumoniae reads to create a genome (FASTA) file in the sample"
    echo "======================================================="
    # Remove empty or invalid assembly artifact
    rm -f "$ASSEMBLY_FASTA"
    exit 1
fi

echo "✅ Genome assembly successful!"
echo "PROGRESS:100:Pipeline Execution Complete! Launching Cloud Dashboard..."

# --- STEP 6: BROWSER HANDOFF ---
DASHBOARD_URL="https://jimmysmilez-predklebamr.hf.space/"

if grep -qi microsoft /proc/version 2>/dev/null; then
    if command -v wslview &> /dev/null; then
        wslview "$DASHBOARD_URL"
    elif [ -f "/mnt/c/Windows/explorer.exe" ]; then
        /mnt/c/Windows/explorer.exe "$DASHBOARD_URL"
    elif command -v cmd.exe &> /dev/null; then
        cmd.exe /c start "" "$DASHBOARD_URL" 2>/dev/null
    fi
elif command -v open &> /dev/null; then
    open "$DASHBOARD_URL"
elif command -v xdg-open &> /dev/null; then
    xdg-open "$DASHBOARD_URL"
else
    echo "🔗 Please manually visit: $DASHBOARD_URL"
fi

echo "PROGRESS:100:Pipeline Execution Complete! Launching Cloud Dashboard..."

