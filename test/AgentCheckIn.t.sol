// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AgentCheckIn} from "../src/AgentCheckIn.sol";
import {MockAgentId} from "./MockAgentId.sol";

/// @dev Minimal Foundry cheatcode interface — avoids a forge-std dependency.
interface Vm {
    function warp(uint256 newTimestamp) external;
    function prank(address newSender) external;
    function expectRevert(bytes4 revertData) external;
    function expectRevert() external;
    function expectEmit(bool checkTopic1, bool checkTopic2, bool checkTopic3, bool checkData) external;
}

contract AgentCheckInTest {
    Vm internal constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    // A realistic base timestamp: 2026-11-19 00:00:00 UTC = day 20386.
    uint256 internal constant T0 = 1795046400;

    MockAgentId internal agentId;
    AgentCheckIn internal checkIn;

    address internal alice = address(0xA11CE); // Agent ID holder
    address internal bob = address(0xB0B); // non-holder

    event CheckedIn(address indexed user, uint256 day, uint256 streak, string note);

    function setUp() public {
        agentId = new MockAgentId();
        checkIn = new AgentCheckIn(address(agentId));
        agentId.mint(alice);
        vm.warp(T0 + 12 hours); // mid-day UTC, safely inside one day
    }

    // --- helpers -----------------------------------------------------------

    function _checkInAs(address user, string memory note) internal {
        vm.prank(user);
        checkIn.checkIn(note);
    }

    function _assertEq(uint256 a, uint256 b, string memory what) internal pure {
        require(a == b, what);
    }

    function _repeat(string memory s, uint256 n) internal pure returns (string memory) {
        bytes memory out;
        for (uint256 i = 0; i < n; i++) {
            out = bytes.concat(out, bytes(s));
        }
        return string(out);
    }

    // --- tests -------------------------------------------------------------

    /// Non-holders are rejected by the Agent ID gate.
    function testNonHolderCannotCheckIn() public {
        vm.prank(bob);
        vm.expectRevert(AgentCheckIn.NotAgentIdHolder.selector);
        checkIn.checkIn("hello");
    }

    /// A holder can check in; stats, totals and the guestbook update, and the
    /// CheckedIn event carries the right day/streak/note.
    function testHolderCanCheckIn() public {
        uint256 today = (T0 + 12 hours) / 1 days;

        vm.prank(alice);
        vm.expectEmit(true, false, false, true);
        emit CheckedIn(alice, today, 1, "first day!");
        checkIn.checkIn("first day!");

        (uint256 total, uint256 streak, uint256 lastDay) = checkIn.statsOf(alice);
        _assertEq(total, 1, "totalCheckIns should be 1");
        _assertEq(streak, 1, "streak should be 1");
        _assertEq(lastDay, today, "lastDay should be today");

        _assertEq(checkIn.totalUsers(), 1, "totalUsers should be 1");
        _assertEq(checkIn.totalCheckIns(), 1, "contract totalCheckIns should be 1");

        AgentCheckIn.NoteEntry[] memory notes = checkIn.recentNotes(0, 10);
        _assertEq(notes.length, 1, "guestbook should have 1 entry");
        require(notes[0].user == alice, "note author mismatch");
        _assertEq(notes[0].day, today, "note day mismatch");
        require(keccak256(bytes(notes[0].note)) == keccak256(bytes("first day!")), "note text mismatch");
    }

    /// A second check-in on the same UTC day reverts.
    function testSecondCheckInSameDayReverts() public {
        _checkInAs(alice, "morning");
        vm.warp(T0 + 23 hours); // still the same UTC day
        vm.prank(alice);
        vm.expectRevert(AgentCheckIn.AlreadyCheckedInToday.selector);
        checkIn.checkIn("again");
    }

    /// Checking in the next day increments the streak.
    function testNextDayCheckInIncrementsStreak() public {
        _checkInAs(alice, "day 1");
        vm.warp(T0 + 1 days + 1 hours);
        _checkInAs(alice, "day 2");
        vm.warp(T0 + 2 days + 2 hours);
        _checkInAs(alice, "day 3");

        (uint256 total, uint256 streak,) = checkIn.statsOf(alice);
        _assertEq(total, 3, "totalCheckIns should be 3");
        _assertEq(streak, 3, "streak should be 3");
    }

    /// Skipping a day resets the streak to 1 (total keeps counting).
    function testBrokenStreakResetsToOne() public {
        _checkInAs(alice, "day 1");
        vm.warp(T0 + 1 days + 1 hours);
        _checkInAs(alice, "day 2");
        // Skip a full day, then check in again.
        vm.warp(T0 + 3 days + 1 hours);
        _checkInAs(alice, "back again");

        (uint256 total, uint256 streak,) = checkIn.statsOf(alice);
        _assertEq(total, 3, "totalCheckIns should be 3");
        _assertEq(streak, 1, "streak should reset to 1");
    }

    /// A note longer than 140 bytes reverts; exactly 140 bytes is accepted.
    function testNoteTooLongReverts() public {
        string memory note141 = _repeat("a", 141);
        vm.prank(alice);
        vm.expectRevert();
        checkIn.checkIn(note141);

        string memory note140 = _repeat("b", 140);
        _checkInAs(alice, note140);
        (uint256 total,,) = checkIn.statsOf(alice);
        _assertEq(total, 1, "140-byte note should be accepted");
    }

    /// Guestbook pagination returns newest first and honours offset/limit.
    function testRecentNotesPagination() public {
        _checkInAs(alice, "one");
        vm.warp(T0 + 1 days + 1 hours);
        _checkInAs(alice, "two");
        vm.warp(T0 + 2 days + 1 hours);
        _checkInAs(alice, "three");

        AgentCheckIn.NoteEntry[] memory page1 = checkIn.recentNotes(0, 2);
        _assertEq(page1.length, 2, "page 1 should have 2 entries");
        require(keccak256(bytes(page1[0].note)) == keccak256(bytes("three")), "newest first");
        require(keccak256(bytes(page1[1].note)) == keccak256(bytes("two")), "second newest");

        AgentCheckIn.NoteEntry[] memory page2 = checkIn.recentNotes(2, 2);
        _assertEq(page2.length, 1, "page 2 should have 1 entry");
        require(keccak256(bytes(page2[0].note)) == keccak256(bytes("one")), "oldest last");

        AgentCheckIn.NoteEntry[] memory empty = checkIn.recentNotes(99, 5);
        _assertEq(empty.length, 0, "out-of-range offset should be empty");
    }
}
