#!/bin/bash
# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
# download modelName files from s3 do folder nspModelsPath
# params:
#    modelName
#    nspModelsPath 
# example
# downloadModelFromS3 s3://${nsp_s3_bucket}/models/genesis/ 

modelName=$1
nspModelsPath=$2
aws s3 sync  s3://${nsp_s3_bucket}/models/genesis/${modelName} $nspModelsPath

