#!/bin/bash
# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
# upload models to s3 from the current folder
# go to the nsp-model repository
# execute the command
aws s3 cp . s3://${nsp_s3_bucket}/models/genesis --recursive --exclude "*.md" --exclude ".*"


























