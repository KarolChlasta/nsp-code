# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
nsp_s3_bucket=$(sed -n 's/^nsp_s3_bucket=//p' "$(dirname "$0")/../../config.nsp" | tr -d '\r')
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
rm -rf ./nsp-model
git clone --recursive  https://karolchlasta@github.com/KarolChlasta/nsp-model.git
cd nsp-model
aws s3 cp . s3://${nsp_s3_bucket}/models/genesis --recursive --exclude "*.md" --exclude ".*"

