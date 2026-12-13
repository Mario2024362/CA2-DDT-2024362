# This script automates the same tests that remix

from web3 import Web3
from solcx import compile_standard, install_solc

# Read and compile the contract
source = open("../contracts/UrbanMoveTaxi.sol").read()

install_solc("0.8.20")
compiled = compile_standard({
    "language": "Solidity",
    "sources": {"UrbanMoveTaxi.sol": {"content": source}},
    "settings": {
               
        "evmVersion": "london", # Ganache 2.7.1 only supports older EVM versions
        "outputSelection": {"*": {"*": ["abi", "evm.bytecode.object"]}}
    }
}, solc_version="0.8.20")

abi = compiled["contracts"]["UrbanMoveTaxi.sol"]["UrbanMoveTaxi"]["abi"]
bytecode = compiled["contracts"]["UrbanMoveTaxi.sol"]["UrbanMoveTaxi"]["evm"]["bytecode"]["object"]

#  Connect to Ganache 
w3 = Web3(Web3.HTTPProvider("http://127.0.0.1:7545"))
print("Connected to Ganache:", w3.is_connected())

owner = w3.eth.accounts[0]       # UrbanMove company
driver = w3.eth.accounts[1]      #  driver
passenger = w3.eth.accounts[2]   # passenger

status_names = ["Requested", "Accepted", "Completed", "Paid", "Cancelled"]
one_eth = w3.to_wei(1, "ether")
pickup = Web3.keccak(text="Dublin Airport")   # to keep it safe
dropoff = Web3.keccak(text="Grafton Street")

# Deploy the contract 
Taxi = w3.eth.contract(abi=abi, bytecode=bytecode)
tx = Taxi.constructor().transact({"from": owner})
receipt = w3.eth.wait_for_transaction_receipt(tx)
taxi = w3.eth.contract(address=receipt.contractAddress, abi=abi)
print("\nContract deployed at:", taxi.address)

# Register the driver 
print("\n--- Register driver ---")
# try if  is egative test
try:
    taxi.functions.registerDriver(driver).transact({"from": passenger})
except Exception:
    print("Passenger tried to register a driver -> rejected (only the owner can)")

taxi.functions.registerDriver(driver).transact({"from": owner})
print("Owner registered the driver. Verified:", taxi.functions.verifiedDrivers(driver).call())

# Book a ride 
print("\n--- Book a ride ---")
try:
    taxi.functions.requestRide(driver, pickup, dropoff).transact({"from": passenger, "value": 0})
except Exception:
    print("Booking with 0 ETH -> rejected (fare must be greater than zero)")

taxi.functions.requestRide(driver, pickup, dropoff).transact({"from": passenger, "value": one_eth})
ride = taxi.functions.getRide(0).call()
print("Ride 0 booked. Status:", status_names[ride[3]])
print("ETH held by the contract:", w3.from_wei(taxi.functions.getContractBalance().call(), "ether"))

# Driver accepts and completes 
print("\n--- Driver accepts and completes ---")
try:
    taxi.functions.acceptRide(0).transact({"from": passenger})
except Exception:
    print("Passenger tried to accept the ride -> rejected (only the driver can)")

taxi.functions.acceptRide(0).transact({"from": driver})
print("Status:", status_names[taxi.functions.getRide(0).call()[3]])
taxi.functions.completeRide(0).transact({"from": driver})
print("Status:", status_names[taxi.functions.getRide(0).call()[3]])

#  Passenger confirms and driver is paid 
print("\n--- Payment ---")
try:
    taxi.functions.confirmPayment(0).transact({"from": driver})
except Exception:
    print("Driver tried to confirm payment -> rejected (only the passenger can)")

before = w3.from_wei(w3.eth.get_balance(driver), "ether")
taxi.functions.confirmPayment(0).transact({"from": passenger})
after = w3.from_wei(w3.eth.get_balance(driver), "ether")
print("Status:", status_names[taxi.functions.getRide(0).call()[3]])
print("Driver balance before:", round(before, 2), "ETH / after:", round(after, 2), "ETH")

#  Cancel before the driver accepts (full refund) 
print("\n--- Cancel before acceptance ---")
taxi.functions.requestRide(driver, pickup, dropoff).transact({"from": passenger, "value": one_eth})
taxi.functions.cancelRide(1).transact({"from": passenger})
print("Ride 1 status:", status_names[taxi.functions.getRide(1).call()[3]], "(full refund)")

# Cancel after the driver accepts 
print("\n--- Cancel after acceptance ---")
taxi.functions.requestRide(driver, pickup, dropoff).transact({"from": passenger, "value": one_eth})
taxi.functions.acceptRide(2).transact({"from": driver})
before = w3.from_wei(w3.eth.get_balance(driver), "ether")
taxi.functions.cancelRide(2).transact({"from": passenger})
after = w3.from_wei(w3.eth.get_balance(driver), "ether")
print("Ride 2 status:", status_names[taxi.functions.getRide(2).call()[3]])
print("Driver received the 10% fee:", round(after - before, 2), "ETH")

# Remove the driver 
print("\n--- Remove driver ---")
taxi.functions.removeDriver(driver).transact({"from": owner})
try:
    taxi.functions.requestRide(driver, pickup, dropoff).transact({"from": passenger, "value": one_eth})
except Exception:
    print("Booking a removed driver -> rejected (driver is not verified)")

print("\nETH left in the contract:", taxi.functions.getContractBalance().call())
print("All tests finished.")