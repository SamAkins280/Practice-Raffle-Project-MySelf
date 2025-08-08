//SPDX-License-Identifier: MIT

pragma solidity 0.8.19;

import {Script, console} from "forge-std/Script.sol";
import {HelperConfig, CodeConstants} from "script/HelperConfig.s.sol";
import {Raffle} from "../src/Raffle.sol";
import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts@1.1.1/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "../test/mock/LinkToken.sol";
import {CodeConstants} from "./HelperConfig.s.sol";


// This Contract create the subscription, it will need the vrfCoordinator address & an account to sign the transaction
contract CreateSubscription is Script, CodeConstants {
    function createSubscriptionUsingConfig() public
     returns(uint256, address) {
        HelperConfig helperConfig = new HelperConfig();
        address vrfCoordinatorV2 = helperConfig.getConfigByChainId(block.chainid).vrfCoordinatorV2;
        address account = helperConfig.getConfigByChainId(block.chainid).account;
        return createSubscription(vrfCoordinatorV2, account);
    }
    
    function createSubscription(address vrfCoordinatorV2, address account) public 
    returns (uint256 subId, address) {
       vm.startBroadcast(account);

     if (block.chainid == 31337) {
        // Local: use the mock
        subId = VRFCoordinatorV2_5Mock(vrfCoordinatorV2).createSubscription();
     } 

    vm.stopBroadcast();
    console.log("Your subscription ID is: ", subId);
    return (subId, vrfCoordinatorV2);
}

    function run() external returns(uint256, address){
        return createSubscriptionUsingConfig();
    }

}


/* It's after we createSubscription, we need to fund the subscription 
    to get a subscriptionId, according to chainlink
*/
contract FundSubscription is CodeConstants, Script{
    uint96 public constant FUND_AMOUNT = 3 ether;

    function fundSubscriptionUsingConfig() public {
     HelperConfig helperConfig = new HelperConfig();
     uint256 subId = helperConfig.getConfig().subscriptionId;
     address vrfCoordinatorV2 = helperConfig.getConfig().vrfCoordinatorV2;
     address link = helperConfig.getConfig().link;
     address account = helperConfig.getConfig().account;

     if (subId == 0) {
        CreateSubscription createSub = new CreateSubscription();
        (uint256 updatedSubId, address updatedVrfV2) = createSub.run();
        subId = updatedSubId;
        vrfCoordinatorV2 = updatedVrfV2;

     }   

     fundSubscription(vrfCoordinatorV2, subId, link, account);

    }

    function fundSubscription(address vrfCoordinatorV2,
    uint256 subId, address link, address account) 
    public {
        console.log("Funding subscription: ", subId);
        console.log("Using vrfCoordinator: ", vrfCoordinatorV2);
        console.log("On ChainID: ", block.chainid);

        if (block.chainid == LOCAL_CHAIN_ID) {
            vm.startBroadcast();
            VRFCoordinatorV2_5Mock(vrfCoordinatorV2).fundSubscription(subId, FUND_AMOUNT);
            vm.stopBroadcast();
        } else {
            console.log("Funding with Link: ", LinkToken(link).balanceOf(msg.sender));
            console.log(msg.sender);
            console.log(address(this));
            LinkToken(link).transferAndCall(vrfCoordinatorV2, 
           FUND_AMOUNT, abi.encode(subId)); 
           vm.stopBroadcast();


        }
    }

    function run() external {
        fundSubscriptionUsingConfig();
    }
}


/** After we funded the subscription, its then we add a 
consumer
 */
contract AddConsumer is Script {
    function addConsumerUsingConfig(address mostRecentlyDeployed) 
    public {
    HelperConfig helperConfig = new HelperConfig();
    uint256 subId = helperConfig.getConfig().subscriptionId;
    address vrfCoordinatorV2 = helperConfig.getConfig().vrfCoordinatorV2;
    address account = helperConfig.getConfig().account;

    addConsumer(mostRecentlyDeployed, vrfCoordinatorV2, subId,
    account);
    }

    function addConsumer(address contractToAddTovrf, 
    address vrfCoordinatorV2, uint256 subId,
    address account) public {
    
    vm.startBroadcast(account);
    VRFCoordinatorV2_5Mock(vrfCoordinatorV2).addConsumer(subId, contractToAddTovrf);
    vm.stopBroadcast();
 }

    function run() external {
    address mostRecentlyDeployed = DevOpsTools.get_most_recent_deployment("Raffle", block.chainid);
    addConsumerUsingConfig(mostRecentlyDeployed); 
    }

}