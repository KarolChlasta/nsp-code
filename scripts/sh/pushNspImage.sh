
#!/bin/bash
# script that pull image with the tag from parameters to remote docker repository

# Set default values for parameters
tag=dev

# Process command line arguments
while [[ $# -gt 0 ]]
do
key="$1"

case $key in
    -t|--tag)
    tag="$2"
    shift # past argument
    shift # past value
    ;;
    -h|--help)
    echo "Usage: ./pushNspImage.sh [-t TAG]"
    echo "Build docker image from the code."
    echo " -t, --tag TAG: tag of an image to push (default: dev; prod is never overwritten)"
    echo " -h, --help: show this help message"
    exit 0
    ;;
    *)    # unknown option
    shift # past argument
    ;;
esac
done

# Use parameters in script
echo "tag: $tag"
if [[ $tag == prod ]]; then
    echo "The tag prod is the image cited in the paper and stays as published."
    exit 1
fi

docker push karolchlasta/genesis-sim:${tag}

