# Shared constants for the NSP bats tests. Load with: load test_helper

REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)

# The sample lines of the paper and of nsp-queues/localNspQueue.nsp.
GENESIS_LINE='runSim.sh --simulator genesis --modelName RetNet40 --simSuffix First-Local-e1 --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 --columnDepth 25 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 --numNodes 1 --modelInput 0;'
GENESIS_ARGS='--simulator genesis --modelName RetNet40 --simSuffix First-Local-e1 --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 --columnDepth 25 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 --numNodes 1 --modelInput 0'
PGENESIS_LINE='runSim.sh --simulator pgenesis --modelName 2neurons --simSuffix First-Local-e4 --simDesc 2neurons --simTimeStepInSec 0.00005 --simTime 1 --parallelMode 1 --numNodes 3;'
PGENESIS_ARGS='--simulator pgenesis --modelName 2neurons --simSuffix First-Local-e4 --simDesc 2neurons --simTimeStepInSec 0.00005 --simTime 1 --parallelMode 1 --numNodes 3'

# The shortest valid line, for tests that change one option.
BASE_LINE='runSim.sh --simulator genesis --modelName RetNet40'
