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
    }}