#!/bin/bash
#
# Copyright 2019 Hitachi, Ltd. (author: Yusuke Fujita)
#           2025 Maoxuan Sha (author: Maoxuan Sha)
# Licensed under the MIT license.
#
# This script downloads the AMI corpus from the University of Edinburgh AMI corpus mirror.
# It downloads individual .wav files and annotations rather than tarballs.
set -e

# 自动设置数据目录为脚本所在目录下的 ami_data 文件夹
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
data_base="${script_dir}/ami_data"

echo "Data will be downloaded to: $data_base"

# Check if the corpus has already been downloaded and prepared
if [ -f "${data_base}/AMI_Corpus_Root/.done" ]; then
    echo "AMI corpus already found in ${data_base}/AMI_Corpus_Root. Skipping download."
    exit 0
fi

echo "Downloading AMI corpus from University of Edinburgh AMI mirror..."

# Create directory structure
mkdir -p "${data_base}/AMI_Corpus_Root/audio"

# 自动从 segments 目录下所有 .segments.xml 文件提取会议ID（去重）
segments_dir="${script_dir}/ami_public_manual_1.6.2/segments"

# Check if segments directory exists
if [ ! -d "$segments_dir" ]; then
    echo "Error: Segments directory not found: $segments_dir"
    echo "Please check the path and make sure the segments directory exists."
    exit 1
fi

# Extract meeting IDs from segments files - 修正正则表达式
meetings=($(ls $segments_dir/*.segments.xml 2>/dev/null | xargs -n1 basename | sed 's/\([A-Z0-9]*\)\.[A-Z]\.segments\.xml/\1/' | sort -u))

if [ ${#meetings[@]} -eq 0 ]; then
    echo "Error: No segments files found in $segments_dir"
    echo "Please check if the segments directory contains *.segments.xml files."
    exit 1
fi

echo "Found ${#meetings[@]} meetings to download:"
printf '%s\n' "${meetings[@]}" | head -10
if [ ${#meetings[@]} -gt 10 ]; then
    echo "... and $(( ${#meetings[@]} - 10 )) more"
fi
echo ""

# Download audio files
successful_downloads=0
failed_downloads=0

for i in "${!meetings[@]}"; do
    meeting="${meetings[$i]}"
    echo "[$((i+1))/${#meetings[@]}] Processing meeting: $meeting"
    
    audio_url="https://groups.inf.ed.ac.uk/ami/AMICorpusMirror/amicorpus/${meeting}/audio/${meeting}.Mix-Headset.wav"
    audio_dir="${data_base}/AMI_Corpus_Root/audio/${meeting}"
    audio_file="${audio_dir}/${meeting}.Mix-Headset.wav"
    
    # Create directory
    mkdir -p "$audio_dir"
    
    # Check if file already exists
    if [ -f "$audio_file" ]; then
        echo "  ✓ File already exists, skipping: $audio_file"
        successful_downloads=$((successful_downloads+1))
        continue
    fi
    
    echo "  Downloading $audio_url ..."
    
    # Try to download with wget using -P parameter (like the working examples)
    if wget -q --show-progress -P "$audio_dir" "$audio_url" 2>/dev/null; then
        echo "  ✓ Successfully downloaded: $meeting"
        successful_downloads=$((successful_downloads+1))
    else
        echo "  ✗ Failed to download: $meeting"
        failed_downloads=$((failed_downloads+1))
        # Remove partial file if download failed
        rm -f "$audio_file"
    fi
done

echo ""
echo "Download Summary:"
echo "  Successful: $successful_downloads"
echo "  Failed: $failed_downloads"
echo "  Total: ${#meetings[@]}"

# Create a .done file to indicate successful preparation
if [ $failed_downloads -eq 0 ]; then
    touch "${data_base}/AMI_Corpus_Root/.done"
    echo ""
    echo "Successfully downloaded AMI corpus (${#meetings[@]} meetings)."
    echo "Audio files are in: ${data_base}/AMI_Corpus_Root/audio/"

else
    echo ""
    echo "Warning: Some downloads failed. Please check the failed meetings and retry if needed."
    echo "You can run this script again to download only the missing files."
fi

