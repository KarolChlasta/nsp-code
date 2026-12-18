
#!/bin/bash
# The S3 bucket of NSP, set as nsp_s3_bucket in config.nsp.
nsp_s3_bucket=$(sed -n 's/^nsp_s3_bucket=//p' "$(dirname "$0")/../../config.nsp" | tr -d '\r')
: "${nsp_s3_bucket:?nsp_s3_bucket is not set in config.nsp}"
# download files from simulation from s3

 filePath='../../nsp-queues/remoteNspQueue.nsp'
# Set default values for parameters

# Process command line arguments
while [[ $# -gt 0 ]]
do
key="$1"

case $key in
    -f|--file)
    filePath="$2"
    shift # past argument
    shift # past value
    ;;
    -h|--help)
    echo "Usage: ./runSimRemotely.sh [ -f  FILE_PATH]"
    echo "Uload remote simulation queue to Cloud for execution."
    echo " -f, --file FILE_PATH: Path to file with experiments commands (default ..\..\nsp-queues\remoteNspQueue.nsp)"
    echo " -h, --help: show this help message"
    exit 0
    ;;
    *)    # unknown option
    shift # past argument
    ;;
esac
done

# run experiments from file
  aws s3 cp $filePath  s3://${nsp_s3_bucket}/requests/remoteSimulationQueue.nsp
  

