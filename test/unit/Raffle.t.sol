//SPDX-License-Identifier: MIT

pragma solidity 0.8.19;

import {DeployRaffle} from "../../script/DeployRaffle.s.sol";
import {Raffle} from "../../src/Raffle.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts@1.1.1/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "../../test/mock/LinkToken.sol";
import {CodeConstants} from "../../script/HelperConfig.s.sol";



contract RaffleTest is CodeConstants,Test {
    Raffle public raffle;
    HelperConfig public helperConfig;

    // Variable Declaration
    address public PLAYER = makeAddr("player");
    uint256 private constant STARTING_BALANCE = 10 ether;
    
   
   // Config Declaration
    uint256 public constant LINK_BALANCE = 100 ether;
    uint256 entranceFee;
    uint256 interval;
    uint256 subscriptionId;
    bytes32 gasLane;
    uint32  callbackGasLimit;
    address vrfCoordinatorV2;
    LinkToken link;

    // EVENTS
    event RaffleEnter(address indexed player);
    event RequestRaffleId(uint256 indexed requestId);

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.run();
        vm.deal(PLAYER, STARTING_BALANCE);
     
        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();
        entranceFee = config.entranceFee;
        interval = config.interval;
        subscriptionId = config.subscriptionId;
        gasLane = config.gasLane;
        callbackGasLimit = config.callbackGasLimit;
        vrfCoordinatorV2 = config.vrfCoordinatorV2;
        link = LinkToken(config.link);

        vm.startPrank(msg.sender);
        if (block.chainid == LOCAL_CHAIN_ID) {
            link.mint(msg.sender, LINK_BALANCE);
            VRFCoordinatorV2_5Mock(vrfCoordinatorV2).fundSubscription(subscriptionId, LINK_BALANCE);
        }
        link.approve(vrfCoordinatorV2, LINK_BALANCE);
        vm.stopPrank();
    }


    /*//////////////////////////////////////////////////////////////
                               TEST ENTERRAFFLE
    //////////////////////////////////////////////////////////////*/

    function testEntranceFeeRevertIfAmountSentIsLess() public {
        vm.prank(PLAYER);
        vm.expectRevert(Raffle.Raffle__NotEnoughEthSendMore.selector);
        raffle.enterRaffle();
    }

    function testIfPlayersAreStoreInTheArray() public {
        // Arrange
        vm.prank(PLAYER);
        // Act
        raffle.enterRaffle{value: entranceFee}();
        address playerRecorded = raffle.getPlayerByIndex(0);
        // Assert
        assert(playerRecorded == PLAYER);
    }

    function testIfPlayerWasEmitted() public {   
    // Arrange
    vm.expectEmit(true, false, false, false); // emitting log
    emit RaffleEnter(PLAYER); // This tells Foundry what log to expect

    // Act // Assert
    vm.prank(PLAYER);
    raffle.enterRaffle{value: entranceFee}();
}
        /*//////////////////////////////////////////////////////////////
                            TEST  CHECKUPKEEP
        //////////////////////////////////////////////////////////////*/

        function testCheckUpKeepReturnsFalseIfItHasNoBalance() public {
            vm.prank(PLAYER);
            vm.warp(block.timestamp + interval + 1);
            vm.roll(3);

            (bool upKeepNeeded, ) = raffle.checkUpKeep("");

            assert(!upKeepNeeded);
        }

        function testCheckUpKeepReturnsFalseIfIfEnoughTimeHasnnotPassed() public {
            // Arrange
            vm.prank(PLAYER);
            raffle.enterRaffle{value: entranceFee}();

            // Act
            (bool upKeepNeeded, ) = raffle.checkUpKeep("");
            // Asset
            assert(!upKeepNeeded);

        }

      /*//////////////////////////////////////////////////////////////
                            TEST  PERFORMUPKEEP
        //////////////////////////////////////////////////////////////*/

    function testPerformUpkeepCanOnlyRunIfCheckUpkeepIsTrue() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(3);

        // Act // Assert
        raffle.performUpKeep("");
    }

    function testRaffleStateIsCalculatingWhenPerformUpKeepRuns() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(3);

        // Act
        raffle.performUpKeep("");
         // Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        assert(raffleState == Raffle.RaffleState.CALCULATING);
    }

    function testPerformUpKeepRecordAndEmitRequestRaffleId() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(3);

        // Act
        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        //Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        assert(uint256(requestId) > 0);
        assert(raffleState == Raffle.RaffleState.CALCULATING);
    
}

function testPerformUpKeepRevertsIfCheckUpKeepIsFalse() public  {
    // Arrange
    uint256 currentBalance = 0;
    uint256 numPlayers = 0;

    Raffle.RaffleState rState = raffle.getRaffleState();

    // Act // Assert
    vm.expectRevert(
        abi.encodeWithSelector(Raffle.Raffle__UpKeepNotNeeded.selector,
        currentBalance, numPlayers, rState)
    );
    
    
    raffle.performUpKeep("");
}

 /*//////////////////////////////////////////////////////////////
                            TEST  FULFILLRANDOMWORDS
        //////////////////////////////////////////////////////////////*/
    
    modifier raffleEntered() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(3);
        _;
    }

    modifier skipFork() {
        if (block.chainid != 31337) {
            return;
            _;
        }
    }

    function testFulfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep() public raffleEntered skipFork {
        // Arrange
        // Act / Assert
        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        // vm.mockCall could be used here...
        VRFCoordinatorV2_5Mock(vrfCoordinatorV2).fulfillRandomWords(0, address(raffle));

        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinatorV2).fulfillRandomWords(1, address(raffle));
    }

    function testFulfilRandomWordsPicksWinnerResetsAndSendMoney() public raffleEntered skipFork {
        address expectedWinner = address(1);
        //Arrange
        uint256 additionalEntrance = 3;
        uint256 startingIndex = 1; // since PLAYER is 0

        for (uint256 i = startingIndex; i < startingIndex +
        additionalEntrance; i++) {
            address player = address(uint160(i));
            hoax(player, 1 ether); // we sent each player with 1 ether
            raffle.enterRaffle{value: entranceFee}();
        } 

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 startingBalance = expectedWinner.balance;

        // Act
        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinatorV2).fulfillRandomWords(uint256(requestId), address(raffle));

        // Asset
        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        uint256 winnerBalance = recentWinner.balance;
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 prize = entranceFee * (additionalEntrance + startingIndex);

        assert(recentWinner == expectedWinner);
        assert(uint256(raffleState) == 0);
        assert(winnerBalance == startingBalance + prize);
        assert(endingTimeStamp > startingTimeStamp);
    }

}
