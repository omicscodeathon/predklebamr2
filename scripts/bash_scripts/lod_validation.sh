#!/bin/bash
# benchmark.sh: Sequential Storage-Safe Validation Suite (Crash-Proof Edition)

set -e

# --- Configurations ---
OUTPUT_DIR="./benchmark_results"
METRICS_CSV="$OUTPUT_DIR/runtime_matrix.csv"
THREADS=$(nproc 2>/dev/null || echo 4)

mkdir -p "$OUTPUT_DIR"

# Initialize the metrics CSV with headers if it does not exist yet
if [ ! -f "$METRICS_CSV" ]; then
    echo "sample_id,target_depth,qc_time_sec,depletion_time_sec,assembly_time_sec,total_time_sec,assembly_success" > "$METRICS_CSV"
fi

echo "=========================================================="
echo "📊 Running Sequential Storage-Safe Validation Suite 📊"
echo "=========================================================="

# List of your target SRA/ENA accessions
SRA_IDS=(
    "ERR14716545" "SRR18531814" "SRR18531813" "SRR18531802" "SRR31787174"
    "SRR31787175" "SRR31787176" "SRR36981249" "SRR36981191" "SRR36981192"
)

# Define the coverage sub-sampling depths
DEPTHS=("10000" "50000" "100000" "250000" "500000")

# --- OUTER LOOP: Iterate through each accession ID ---
for sra_id in "${SRA_IDS[@]}"; do
    echo "----------------------------------------------------------"
    echo "⬇️ Fetching raw data for: $sra_id..."
    echo "----------------------------------------------------------"
    
    LOCAL_FASTQ="$OUTPUT_DIR/${sra_id}.fastq.gz"
    
    # Download raw sample only if it doesn't already exist locally
    if [ ! -f "$LOCAL_FASTQ" ]; then
        fastq-dump --gzip --outdir "$OUTPUT_DIR" "$sra_id" || true
    fi
    
    if [ ! -f "$LOCAL_FASTQ" ]; then
        echo "⚠️ Warning: Failed to download $sra_id, skipping..."
        continue
    fi
    
    # --- INNER LOOP: Sub-sample across all depth tiers ---
    for reads in "${DEPTHS[@]}"; do
        echo "  --> Processing sub-sampling layer: $reads reads for $sra_id"
        
        SUBSET_FASTQ="$OUTPUT_DIR/${sra_id}_${reads}.fastq"
        
        # 1. Downsample using seqtk
        seqtk sample -s 42 "$LOCAL_FASTQ" "$reads" > "$SUBSET_FASTQ"
        
        # 2. Quality Control (chopper)
        START_TIME=$SECONDS
        cat "$SUBSET_FASTQ" | chopper -q 10 -l 500 > "$OUTPUT_DIR/tmp_qc.fastq" || true
        QC_DURATION=$((SECONDS - START_TIME))
        
        # 3. Host Depletion (minimap2 + samtools with --split-prefix fix)
        START_TIME=$SECONDS
        minimap2 -t "$THREADS" -ax map-ont --split-prefix "$OUTPUT_DIR/tmp_idx" ./pipeline_resources/human_ref.mmi "$OUTPUT_DIR/tmp_qc.fastq" | \
        samtools fastq -f 4 - > "$OUTPUT_DIR/tmp_dehosted.fastq"
        DEPLETION_DURATION=$((SECONDS - START_TIME))
        
        # 4. Taxonomic Screening & Extraction (Kraken2 + KrakenTools)
        # We append '|| true' so non-zero exits (e.g. 0 matching reads) don't trigger 'set -e'
        kraken2 --db ./pipeline_resources/local_kraken_db \
                --threads "$THREADS" \
                --output "$OUTPUT_DIR/tmp_kr.out" \
                --report "$OUTPUT_DIR/kraken_report.txt" \
                "$OUTPUT_DIR/tmp_dehosted.fastq" >/dev/null 2>&1 || true
                
        extract_kraken_reads.py -k "$OUTPUT_DIR/tmp_kr.out" \
                                -s "$OUTPUT_DIR/tmp_dehosted.fastq" \
                                -r "$OUTPUT_DIR/kraken_report.txt" \
                                -o "$OUTPUT_DIR/tmp_kleb.fastq" \
                                -t 573 --include-children --fastq-output >/dev/null 2>&1 || true
        
        # 5. Assembly (Raven)
        START_TIME=$SECONDS
        ASSEMBLY_SUCCESS=0
        
        # Only attempt assembly if extracted reads exist and are non-empty
        if [ -s "$OUTPUT_DIR/tmp_kleb.fastq" ]; then
            if raven --threads "$THREADS" "$OUTPUT_DIR/tmp_kleb.fastq" > "$OUTPUT_DIR/tmp_assembly.fasta" 2>/dev/null; then
                if [ -s "$OUTPUT_DIR/tmp_assembly.fasta" ]; then
                    ASSEMBLY_SUCCESS=1
                fi
            fi
        fi
        ASSEMBLY_DURATION=$((SECONDS - START_TIME))
        
        TOTAL_DURATION=$((QC_DURATION + DEPLETION_DURATION + ASSEMBLY_DURATION))
        
        # 6. Log metrics to CSV
        echo "$sra_id,$reads,$QC_DURATION,$DEPLETION_DURATION,$ASSEMBLY_DURATION,$TOTAL_DURATION,$ASSEMBLY_SUCCESS" >> "$METRICS_CSV"
        
        # 7. Clean up intermediate sub-sampling files and temporary indexes
        rm -f "$SUBSET_FASTQ" "$OUTPUT_DIR"/tmp_*
    done
    
    # 8. Storage Purge: Wipe local raw download before moving to next sample
    echo "🧹 Wiping $LOCAL_FASTQ to reclaim disk space..."
    rm -f "$LOCAL_FASTQ"
done

echo "=========================================================="
echo "🎉 Validation run complete! Check results in: $METRICS_CSV"
echo "=========================================================="
