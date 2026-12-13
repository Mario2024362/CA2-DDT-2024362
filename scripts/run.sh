# install libraries 
cd "$(dirname "$0")"
#launch everytihng with one command
echo ">> Installing Python libraries"
python -m pip install web3 py-solc-x

echo ">> Deploying and testing Taxi on Ganache"
python deploy_and_test.py http://127.0.0.1:7545 | tee demo_output.txt

echo ">>  Results saved"