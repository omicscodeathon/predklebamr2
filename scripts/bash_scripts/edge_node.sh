#!/bin/bash

# --- CONFIGURATION & PATH RESOLUTION ---
# Automatically identify and assign the folder where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RAW_FASTQ=$1
HUMAN_FASTA="$SCRIPT_DIR/pipeline_resources/chm13v2.0.fasta.gz"
HUMAN_REF_MMI="$SCRIPT_DIR/pipeline_resources/human_ref.mmi"
KRAKEN_DB="$SCRIPT_DIR/pipeline_resources/local_kraken_db"
OUT_DIR="$SCRIPT_DIR/clinical_output"
THREADS=4

# Exit immediately if any piped command throws an error
set -eo pipefail

# Input Validation
if [ -z "$RAW_FASTQ" ]; then
    echo "❌ Error: No input FASTQ file provided."
    echo "Usage: ./edge_node.sh <input_file.fastq>"
    exit 1
fi

#....Create and Activate the Environment....#
source $(conda info --base)/etc/profile.d/conda.sh

if conda info --envs | grep -q "Edge_Node"; then
   echo "Environment Already Exist"
else
   echo "Creating Environment"
   conda env create -f "$SCRIPT_DIR/Edge_Node_Environment.yaml"
fi

conda activate Edge_Node
echo "ENVIRONMENT ACTIVATED 🚀"

#....Create Resources Directory....#
mkdir -p "$OUT_DIR"
mkdir -p "$KRAKEN_DB"
echo "Pipeline Directory Setup"

# 1. Download official T2T-CHM13 v2.0 FASTA if both FASTA and MMI are missing
if [ ! -f "$HUMAN_REF_MMI" ] || [ ! -s "$HUMAN_REF_MMI" ]; then
    # Clean up potentially corrupt/empty index files from previous failed runs
    rm -f "$HUMAN_REF_MMI"

    if [ ! -f "$HUMAN_FASTA" ]; then
        echo "📥 Downloading Official Human Reference FASTA (T2T-CHM13 v2.0)..."
        wget --no-check-certificate https://t2t.gi.ucsc.edu/chm13/hub/t2t-chm13-v2.0/genome/chm13v2.0.fasta.gz -O "$HUMAN_FASTA"
    fi

    # 2. Generate the minimap2 .mmi index locally using low-memory split indexing
    echo "Building Human Reference Index with Low-Memory Optimization..."
    minimap2 -t $THREADS -I 3G -d "$HUMAN_REF_MMI" "$HUMAN_FASTA"

    # 3. Clean up the heavy compressed FASTA after indexing
    echo "🧹 Cleaning up raw FASTA to save disk space..."
    rm -f "$HUMAN_FASTA"
else
    echo "✅ Human reference index ($HUMAN_REF_MMI) already exists. Skipping build."
fi

# 2. Download and Extract Kraken2 Database 
echo "Verifying Kraken2 Microbial Reference Database..."
if [ ! -f "$KRAKEN_DB/hash.k2d" ]; then
    echo "📥 Downloading 8GB Kraken2 Microbial Reference Database..."
    # Clean out old incorrectly placed directory if it exists
    rm -rf "$SCRIPT_DIR/local_kraken_db" ./local_kraken_db
    
    # Target absolute directory path 
    mkdir -p "$KRAKEN_DB"
    curl -L https://genome-idx.s3.amazonaws.com/kraken/k2_pluspf_08gb_20240112.tar.gz | tar -xzvf - -C "$KRAKEN_DB"
else
    echo "✅ Kraken2 database already exists at $KRAKEN_DB. Skipping download."
fi

echo "🎉 SETUP COMPLETE 🎉"

#....PredKlebAMR Edge Node Pipeline....#
echo "Starting PredKlebAMR Edge Node Pipeline..."

#....STEP 1: Quality Filtering and Adapter Trimming...#
echo "Filtering low quality and short reads with Chopper...."
chopper -q 10 -l 500 < "$RAW_FASTQ" > "$OUT_DIR/qc_filtered.fastq"

#....STEP 2: Human Host Depletion....#
echo "Removing Human Host...."
minimap2 -t $THREADS -ax map-ont --split-prefix "$OUT_DIR/wsl_idx_tmp" "$HUMAN_REF_MMI" "$OUT_DIR/qc_filtered.fastq" \
         | samtools fastq -f 4 - > "$OUT_DIR/dehosted_microbiome.fastq"

#....STEP 3: Adaptive Sub-sampling to Protect System RAM....#
MAX_READS=2000000
echo "Evaluating dataset size for safe assembly..."

TOTAL_LINES=$(wc -l < "$OUT_DIR/dehosted_microbiome.fastq")
ACTUAL_READS=$((TOTAL_LINES / 4))

echo "📊 Post-depletion microbiome contains: $ACTUAL_READS reads."

if [ "$ACTUAL_READS" -le "$MAX_READS" ]; then
    echo "✅ Dataset size is below safety threshold ($MAX_READS)."
    echo "   Skipping sub-sampling to preserve all available Klebsiella reads."
    cp "$OUT_DIR/dehosted_microbiome.fastq" "$OUT_DIR/sampled_microbiome.fastq"
else
    echo "⚠️ Dataset is too large ($ACTUAL_READS reads) for safe assembly."
    echo "   Sub-sampling the top $MAX_READS reads using seqtk to protect RAM..."
    seqtk sample -s100 "$OUT_DIR/dehosted_microbiome.fastq" "$MAX_READS" > "$OUT_DIR/sampled_microbiome.fastq"
fi

#....STEP 4: Taxonomic Screening and Extraction....#
echo "Extracting only Klebsiella reads...."
kraken2 --db "$KRAKEN_DB" --threads $THREADS --output "$OUT_DIR/kraken_raw.out" --report "$OUT_DIR/kraken_report.txt" \
"$OUT_DIR/sampled_microbiome.fastq"

extract_kraken_reads.py -k "$OUT_DIR/kraken_raw.out" \
                        -r "$OUT_DIR/kraken_report.txt" \
                        -s "$OUT_DIR/sampled_microbiome.fastq" \
                        -o "$OUT_DIR/isolated_klebsiella.fastq" \
                        -t 573 --include-children --fastq-output

#....STEP 5: De Novo Target Assembly....#
echo "Assembling Klebsiella reads into a genome...."
raven --threads $THREADS "$OUT_DIR/isolated_klebsiella.fastq" > "$OUT_DIR/patient_klebsiella_assembly.fasta"

#....STEP 6: Open Web Dashboard for Manual Upload....#
DASHBOARD_URL="https://jimmysmilez-predklebamr.hf.space/"
FASTA_OUT="${OUT_DIR:-.}/patient_klebsiella_assembly.fasta"

echo "========================================================"
echo "📊 PIPELINE ANALYSIS COMPLETE!"
echo "📍 Assembly saved to: $FASTA_OUT"
echo "========================================================"
echo "🌐 Opening the PredKlebAMR dashboard in your browser..."

# 1. Broad Cross-Platform Evaluation
if grep -qi microsoft /proc/version 2>/dev/null; then
    # Scenario A: WSL Environment detected.
    if command -v wslview &> /dev/null; then
        # Best modern approach if wsl-utilities are active
        wslview "$DASHBOARD_URL"
    elif [ -f "/mnt/c/Windows/explorer.exe" ]; then
        # Direct fallback path bypassing environment variable restrictions
        /mnt/c/Windows/explorer.exe "$DASHBOARD_URL"
    elif command -v cmd.exe &> /dev/null; then
        cmd.exe /c start "" "$DASHBOARD_URL" 2>/dev/null
    else
        # If paths are completely isolated, display the URL manually
        echo "🔗 Windows browser path isolated. Please manually copy and visit:"
        echo "👉 $DASHBOARD_URL"
    fi
elif command -v xdg-open &> /dev/null; then
    # Scenario B: Native Linux desktop environment
    xdg-open "$DASHBOARD_URL"
elif command -v open &> /dev/null; then
    # Scenario C: Native macOS Environment
    open "$DASHBOARD_URL"
else
    # Scenario D: Headless Server
    echo "🔗 Headless system detected. Please manually copy and visit:"
    echo "👉 $DASHBOARD_URL"
fi
echo "========================================================"
