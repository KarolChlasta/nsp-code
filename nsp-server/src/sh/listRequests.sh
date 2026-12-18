#!/bin/bash
# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
# show list of mod from s3
#!/bin/bash
# show list of experiments from s3


for f in `aws s3 ls s3://${nsp_s3_bucket}/models/genesis/| awk '{print $2}'| sed 's/\///g' `; do echo "$f"; done

