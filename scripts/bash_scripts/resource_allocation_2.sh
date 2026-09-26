#!/bin/bash
# resource_allocation.sh: Full-Scale Metagenome Resource Profiling Suite (Storage-Optimized)

set -e

# --- Configurations ---
OUTPUT_DIR="./benchmark_results"
METRICS_CSV="$OUTPUT_DIR/full_sample_resource_matrix.csv"
THREADS=$(nproc 2>/dev/null || echo 8)

mkdir -p "$OUTPUT_DIR"

# --- Dynamic GNU 'time' Binary Detection ---
EDGE_NODE_TIME="/opt/conda/envs/Edge_Node/bin/time"

if [ -x "$EDGE_NODE_TIME" ]; then
    TIME_BIN="$EDGE_NODE_TIME"
elif command -v time >/dev/null 2>&1 && [ "$(command -v time)" != "time" ]; then
    TIME_BIN=$(command -v time)
elif [ -x "/usr/bin/time" ]; then
    TIME_BIN="/usr/bin/time"
else
    echo "❌ ERROR: GNU 'time' utility not found."
    echo "Please install it into your Conda environment using:"
    echo "  conda install -n Edge_Node -c conda-forge time -y"
    exit 1
fi

echo "✅ Using GNU time utility at: $TIME_BIN"

# Initialize CSV Header if missing
if [ ! -f "$METRICS_CSV" ]; then
    echo "sample_id,stage,elapsed_sec,max_ram_mb,cpu_percent" > "$METRICS_CSV"
fi

# Helper function to run a command through GNU time -v and extract kernel metrics
profile_stage() {
    local sample_id="$1"
    local stage_name="$2"
    shift 2
    
    local LOG_FILE="$OUTPUT_DIR/tmp_time.log"
    
    # Run command wrapped in GNU time -v
    "$TIME_BIN" -v -o "$LOG_FILE" "$@" >/dev/null 2>&1 || true
    
    # Parse metrics from verbose time output
    if [ -f "$LOG_FILE" ]; then
        local raw_time=$(grep "Elapsed (wall clock) time" "$LOG_FILE" | awk '{print $8}')
        local elapsed_sec=0
        if [[ "$raw_time" =~ ([0-9]+):([0-9]+)\.([0-9]+) ]]; then
            local mins=${BASH_REMATCH[1]}
            local secs=${BASH_REMATCH[2]}
            elapsed_sec=$(awk -v m="$mins" -v s="$secs" 'BEGIN { printf "%.2f", (m * 60) + s }')
        elif [[ "$raw_time" =~ ([0-9]+):([0-9]+):([0-9]+) ]]; then
            local hrs=${BASH_REMATCH[1]}
            local mins=${BASH_REMATCH[2]}
            local secs=${BASH_REMATCH[3]}
            elapsed_sec=$((hrs * 3600 + mins * 60 + secs))
        else
            elapsed_sec=$(echo "$raw_time" | awk -F: '{if (NF==2) print $1*60+$2; else if (NF==3) print $1*3600+$2*60+$3; else print $1}')
        fi
        
        local max_ram_kb=$(grep "Maximum resident set size" "$LOG_FILE" | awk '{print $6}')
        local max_ram_mb=$(awk -v kb="${max_ram_kb:-0}" 'BEGIN { printf "%.2f", kb / 1024 }')
        local cpu_pct=$(grep "Percent of CPU this job got" "$LOG_FILE" | awk '{print $7}' | tr -d '%')
        
        echo "$sample_id,$stage_name,${elapsed_sec:-0},${max_ram_mb:-0},${cpu_pct:-0}" >> "$METRICS_CSV"
    fi
    
    rm -f "$LOG_FILE"
}

echo "=========================================================="
echo "📊 Storage-Optimized Metagenome Profiling Suite 📊"
echo "=========================================================="

SRA_IDS=(
    "ERR14716545" "SRR18531814" "SRR18531813" "SRR18531802" "SRR31787174"
    "SRR31787175" "SRR31787176" "SRR36981249" "SRR36981191" "SRR36981192"
)

for sra_id in "${SRA_IDS[@]}"; do
    echo "----------------------------------------------------------"
    echo "⬇️ Downloading & Processing Full Sample: $sra_id..."
    echo "----------------------------------------------------------"
    
    LOCAL_FASTQ="$OUTPUT_DIR/${sra_id}.fastq"
    
    # Download raw uncompressed sample if missing
    if [ ! -f "$LOCAL_FASTQ" ] && [ ! -f "${LOCAL_FASTQ}.gz" ]; then
        fastq-dump --outdir "$OUTPUT_DIR" "$sra_id" || true
    fi
    
    # Handle gzipped files if downloaded as .gz
    if [ -f "${LOCAL_FASTQ}.gz" ] && [ ! -f "$LOCAL_FASTQ" ]; then
        gunzip "${LOCAL_FASTQ}.gz"
    fi

    if [ ! -f "$LOCAL_FASTQ" ]; then
        echo "⚠️ Warning: Failed to retrieve $sra_id, skipping..."
        continue
    fi
    
    # --- Step 1: Quality Control (chopper) ---
    echo "  [1/4] Profiling Quality Control (chopper)..."
    profile_stage "$sra_id" "QC_chopper" \
        bash -c "cat '$LOCAL_FASTQ' | chopper -q 10 -l 500 > '$OUTPUT_DIR/tmp_qc.fastq'"
        
    # 🧹 IMMEDIATE STORAGE PURGE: Raw download is no longer needed after QC streaming
    echo "  🧹 Purging raw input file ($LOCAL_FASTQ) to recover disk space..."
    rm -f "$LOCAL_FASTQ" "${LOCAL_FASTQ}.gz"
        
    # --- Step 2: Host Depletion (minimap2 + samtools) ---
    echo "  [2/4] Profiling Host Depletion & Calculating Contamination..."
    profile_stage "$sra_id" "Depletion_minimap2" \
        bash -c "minimap2 -t $THREADS -ax map-ont --split-prefix '$OUTPUT_DIR/tmp_idx' ./pipeline_resources/human_ref.mmi '$OUTPUT_DIR/tmp_qc.fastq' | samtools fastq -f 4 - > '$OUTPUT_DIR/tmp_dehosted.fastq'"
        
    # -------------------------------------------------------------------------
    # 📊 Host Contamination Calculation (bc replaced with awk)
    # -------------------------------------------------------------------------
    HOST_CSV="$OUTPUT_DIR/host_contamination_summary.csv"
    if [ ! -f "$HOST_CSV" ]; then
        echo "sample_id,total_qc_reads,unhosted_reads,human_reads,host_contamination_pct" > "$HOST_CSV"
    fi

    TOTAL_READS=$(grep -c "^@" "$OUTPUT_DIR/tmp_qc.fastq" 2>/dev/null || echo 0)
    UNHOSTED_READS=$(grep -c "^@" "$OUTPUT_DIR/tmp_dehosted.fastq" 2>/dev/null || echo 0)
    HUMAN_READS=$((TOTAL_READS - UNHOSTED_READS))

    if [ "$TOTAL_READS" -gt 0 ]; then
        CONTAM_PCT=$(awk -v h="$HUMAN_READS" -v t="$TOTAL_READS" 'BEGIN { printf "%.2f", (h / t) * 100 }')
    else
        CONTAM_PCT="0.00"
    fi

    echo "$sra_id,$TOTAL_READS,$UNHOSTED_READS,$HUMAN_READS,$CONTAM_PCT" >> "$HOST_CSV"
    echo "      └─ Host Contamination: ${CONTAM_PCT}% ($HUMAN_READS / $TOTAL_READS reads)"

    
    # 🧹 CASCADE CLEANUP: Purge QC file once host depletion completes
    rm -f "$OUTPUT_DIR/tmp_qc.fastq" "$OUTPUT_DIR"/tmp_idx*
        
    # --- Step 3: Taxonomic Screening (Kraken2) ---
    echo "  [3/4] Profiling Taxonomic Screening (Kraken2)..."
    profile_stage "$sra_id" "Classification_kraken2" \
        kraken2 --db ./pipeline_resources/local_kraken_db --threads "$THREADS" --output "$OUTPUT_DIR/tmp_kr.out" --report "$OUTPUT_DIR/kraken_report.txt" "$OUTPUT_DIR/tmp_dehosted.fastq"
        
    extract_kraken_reads.py -k "$OUTPUT_DIR/tmp_kr.out" -r "$OUTPUT_DIR/kraken_report.txt" -s "$OUTPUT_DIR/tmp_dehosted.fastq" -o "$OUTPUT_DIR/tmp_kleb.fastq" -t 573 --include-children --fastq-output >/dev/null 2>&1 || true
    
        
   # --- Step 4: Pathogen Assembly (Raven) ---
    echo "  [4/4] Profiling Assembly (Raven)..."
    
    # Define a permanent output FASTA path for this sample's assembly
    ASSEMBLY_FASTA="$OUTPUT_DIR/${sra_id}_raven_assembly.fasta"
    
    # Check if extracted pathogen reads exist and count them
    KLEB_READ_COUNT=0
    if [ -s "$OUTPUT_DIR/tmp_kleb.fastq" ]; then
        KLEB_READ_COUNT=$(grep -c "^@" "$OUTPUT_DIR/tmp_kleb.fastq" 2>/dev/null || echo 0)
    fi

    echo "      └─ Extracted Pathogen Reads: $KLEB_READ_COUNT reads"

    # Only run Raven if pathogen reads were extracted
    if [ "$KLEB_READ_COUNT" -gt 0 ]; then
        # Profile Raven while saving the stdout contigs directly to ASSEMBLY_FASTA
        profile_stage "$sra_id" "Assembly_raven" \
            bash -c "raven --threads '$THREADS' '$OUTPUT_DIR/tmp_kleb.fastq' > '$ASSEMBLY_FASTA'"
        
        # Verify and report assembled contig metrics
        if [ -s "$ASSEMBLY_FASTA" ]; then
            CONTIG_COUNT=$(grep -c "^>" "$ASSEMBLY_FASTA" 2>/dev/null || echo 0)
            echo "      └─ ✅ Saved Assembly: $ASSEMBLY_FASTA ($CONTIG_COUNT contigs)"
        else
            echo "      └─ ⚠️ Warning: Raven executed but produced 0 contigs."
        fi
    else
        echo "      └─ ⏭️ Skipping Raven: No pathogen reads extracted for $sra_id."
        echo "$sra_id,Assembly_raven,0,0,0" >> "$METRICS_CSV"
    fi
    
    # 🧹 SAFE CLEANUP: Purge temporary intermediate FASTQ reads ONLY.
    # The final $ASSEMBLY_FASTA file is kept permanently in $OUTPUT_DIR!
    rm -f "$OUTPUT_DIR/tmp_kleb.fastq"
    
done

echo "=========================================================="
echo "🎉 Full-scale profiling complete! Data saved to: $METRICS_CSV"
echo "=========================================================="
