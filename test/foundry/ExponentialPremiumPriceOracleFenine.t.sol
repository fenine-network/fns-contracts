// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import {DummyOracle} from "../../contracts/ethregistrar/DummyOracle.sol";
import {ExponentialPremiumPriceOracle} from "../../contracts/ethregistrar/ExponentialPremiumPriceOracle.sol";
import {IPriceOracle} from "../../contracts/ethregistrar/IPriceOracle.sol";
import {AggregatorInterface} from "../../contracts/ethregistrar/StablePriceOracle.sol";

interface Vm {
    function warp(uint256) external;
}

contract ExponentialPremiumPriceOracleFenineTest {
    address internal constant HEVM_ADDRESS = address(uint160(uint256(keccak256("hevm cheat code"))));
    Vm internal constant vm = Vm(HEVM_ADDRESS);

    uint256 internal constant YEAR = 365 days;
    uint256 internal constant START_PREMIUM = 100000000000000000000000000;
    uint256 internal constant TOTAL_DAYS = 21;
    uint256 internal constant ETH_USD = 160000000000;
    uint256 internal constant PRICE_3_LETTER = 20294266869609;
    uint256 internal constant PRICE_4_LETTER = 5073566717402;
    uint256 internal constant PRICE_5_LETTER = 158548959919;

    DummyOracle internal oracle;
    ExponentialPremiumPriceOracle internal priceOracle;

    function setUp() public {
        vm.warp(365 days);

        oracle = new DummyOracle(int256(ETH_USD));

        uint256[] memory rentPrices = new uint256[](5);
        rentPrices[0] = 0;
        rentPrices[1] = 0;
        rentPrices[2] = PRICE_3_LETTER;
        rentPrices[3] = PRICE_4_LETTER;
        rentPrices[4] = PRICE_5_LETTER;

        priceOracle = new ExponentialPremiumPriceOracle(
            AggregatorInterface(address(oracle)),
            rentPrices,
            START_PREMIUM,
            TOTAL_DAYS
        );
    }

    function assertEqUint(uint256 actual, uint256 expected, string memory message) internal pure {
        require(actual == expected, message);
    }

    function testFenineFiveLetterAnnualBasePrice() public view {
        IPriceOracle.Price memory price = priceOracle.price("soejoyo", 0, YEAR);
        assertEqUint(price.base, 3125000000003490, "unexpected 5+ letter annual price");
        assertEqUint(price.premium, 0, "first registration should have zero premium");
    }

    function testFenineFourLetterAnnualBasePrice() public view {
        IPriceOracle.Price memory price = priceOracle.price("test", 0, YEAR);
        assertEqUint(price.base, 99999999999993420, "unexpected 4 letter annual price");
    }

    function testFenineThreeLetterAnnualBasePrice() public view {
        IPriceOracle.Price memory price = priceOracle.price("fen", 0, YEAR);
        assertEqUint(price.base, 399999999999993390, "unexpected 3 letter annual price");
    }

    function testFeninePremiumStartsVeryHighAtExpiry() public view {
        uint256 expires = block.timestamp - 90 days;
        uint256 premium = priceOracle.premium("soejoyo", expires, 0);
        assertEqUint(premium, 62499970197677612304687, "unexpected premium at expiry");
    }

    function testFeninePremiumZeroAfter21Days() public view {
        uint256 expires = block.timestamp - 90 days - TOTAL_DAYS * 1 days;
        uint256 premium = priceOracle.premium("soejoyo", expires, 0);
        assertEqUint(premium, 0, "premium should decay to zero after 21 days");
    }
}
