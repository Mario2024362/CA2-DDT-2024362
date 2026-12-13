// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;                                   // Use a Solidity 0.8.x compiler.



contract UrbanMoveTaxi {                               

    address public owner;                                 
    uint256 public rideCount;                             

    enum Status { Requested, Accepted, Completed, Paid, Cancelled }   // Possible states of a ride.

    struct Ride {                                         
        address passenger;                                
        address driver;                                   
        uint256 fare;                                    
        bytes32 pickupHash;                             
        bytes32 dropoffHash;                              
        Status status;                                    
    }
    mapping(uint256 => Ride) public rides;                // Look up rides by ID.
    mapping(address => bool) public verifiedDrivers;      // True if the driver has a valid NTA licence.

    event DriverRegistered(address driver);                                     // Log a new verified driver.
    event DriverRemoved(address driver);                                        // Log a removed driver.
    event RideRequested(uint256 rideId, address passenger, address driver, uint256 fare);   // Log a booking.
    event RideAccepted(uint256 rideId);                                         // Log when the driver accepts.
    event RideCompleted(uint256 rideId);                                        // Log when the journey ends.
    event PaymentReleased(uint256 rideId, address driver, uint256 amount);      // Log the payment to the driver.
    event RideCancelled(uint256 rideId, uint256 refund, uint256 fee);           // Log a cancellation.

    modifier onlyOwner() {                                
        require(msg.sender == owner, "Only the owner can perform this action.");
        _;

    }
   
    modifier validRide(uint256 _rideId) {                 // Check that the ride exists.
        require(_rideId < rideCount, "Invalid ride ID.");
        _;
    }

    constructor() {                                      
        owner = msg.sender;                               
    }

    // ---------------- Driver management ----------------

    function registerDriver(address _driver) public onlyOwner {     
        verifiedDrivers[_driver] = true;                            
        emit DriverRegistered(_driver);                             
    }

    function removeDriver(address _driver) public onlyOwner {      
        verifiedDrivers[_driver] = false;                           
        emit DriverRemoved(_driver);
    }

    
      // ---------------- Ride lifecycle ----------------

    function requestRide(address _driver, bytes32 _pickupHash, bytes32 _dropoffHash) public payable {  
        require(verifiedDrivers[_driver], "Driver is not verified.");          
        require(_driver != msg.sender, "You cannot book yourself.");          
        require(msg.value > 0, "Fare must be greater than zero.");             

        rides[rideCount] = Ride(msg.sender, _driver, msg.value, _pickupHash, _dropoffHash, Status.Requested); 
        emit RideRequested(rideCount, msg.sender, _driver, msg.value);          
        rideCount++;                                                           
    }

     function acceptRide(uint256 _rideId) public validRide(_rideId) {           
        Ride storage ride = rides[_rideId];                                     
        require(msg.sender == ride.driver, "Only the assigned driver can do this.");
        require(ride.status == Status.Requested, "Ride is not in Requested state.");
        ride.status = Status.Accepted;                                          
        emit RideAccepted(_rideId);
    }

    function completeRide(uint256 _rideId) public validRide(_rideId) {         
        Ride storage ride = rides[_rideId];
        require(msg.sender == ride.driver, "Only the assigned driver can do this.");
        require(ride.status == Status.Accepted, "Ride is not in Accepted state.");
        ride.status = Status.Completed;
        emit RideCompleted(_rideId);
    }
      function confirmPayment(uint256 _rideId) public validRide(_rideId) {       // Passenger confirms and the driver is paid.
        Ride storage ride = rides[_rideId];
        require(msg.sender == ride.passenger, "Only the passenger can confirm payment.");
        require(ride.status == Status.Completed, "Ride is not completed yet.");

        uint256 amount = ride.fare;                                             // Read the fare.
        ride.fare = 0;                                                          // Clear it before sending Ether (safe pattern).
        ride.status = Status.Paid;                                              // Update the state.
        (bool sent, ) = payable(ride.driver).call{value: amount}("");           
        require(sent, "Payment failed.");                                       
        emit PaymentReleased(_rideId, ride.driver, amount);
    }

    function cancelRide(uint256 _rideId) public validRide(_rideId) {        
        Ride storage ride = rides[_rideId];
        require(msg.sender == ride.passenger, "Only the passenger can cancel.");
        require(ride.status == Status.Requested || ride.status == Status.Accepted, "Ride cannot be cancelled now.");

        uint256 fee = 0;                                                        
        if (ride.status == Status.Accepted) {
            fee = ride.fare * 10 / 100;                                         
        }
    uint256 refund = ride.fare - fee;                                       // The rest goes back to the passenger.

        ride.fare = 0;                                                          // Clear the fare before sending Ether.
        ride.status = Status.Cancelled;

        (bool ok1, ) = payable(ride.passenger).call{value: refund}("");         // Refund the passenger.
        require(ok1, "Refund failed.");
        if (fee > 0) {
            (bool ok2, ) = payable(ride.driver).call{value: fee}("");           // Pay the cancellation fee to the driver.
            require(ok2, "Fee payment failed.");
        }
        emit RideCancelled(_rideId, refund, fee);
    }

    // ---------------- View functions (not recorded on the blockchain) ----------------

    function getRide(uint256 _rideId) public view validRide(_rideId)
        returns (address passenger, address driver, uint256 fare, Status status)
    {
        Ride storage ride = rides[_rideId];
        return (ride.passenger, ride.driver, ride.fare, ride.status);
    }

    function getContractBalance() public view returns (uint256) {               // Money currently held in escrow.
        return address(this).balance;
    }
}