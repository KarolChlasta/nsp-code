#!/bin/bash
# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
# save statistics to the global file and 
ststFile="$1"
dataFile="$2"
prefix="$3"
sts="${prefix}"

aws s3 cp  s3://${nsp_s3_bucket}/experiments/globalStatistics.nsp $ststFile
for i in `tail -n 24 ${dataFile}`; do
  sts="${sts}  ${i}"; 
done; 
echo "${sts}" >> $ststFile
aws s3 cp $ststFile s3://${nsp_s3_bucket}/experiments/globalStatistics.nsp

