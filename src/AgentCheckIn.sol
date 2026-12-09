// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Minimal ERC-721 interface — only what AgentCheckIn needs.
/// @dev Defined inline so this file has zero external dependencies.
interface IERC721 {
    function balanceOf(address owner) external view returns (uint256);
}

/// @title AgentCheckIn — the daily guestbook for Agent ID holders
/// @notice A non-financial daily check-in dApp gated by Binance Agent ID
///         (the "SPACE ID Agent ID" ERC-721 on BNB Chain mainnet).
///         Only addresses holding at least one Agent ID may check in.
///         Each holder may check in once per UTC day, building a streak,
///         and may leave a short public note in the guestbook.
///
/// @dev OWNER PERMISSIONS DISCLOSURE (hackathon requirement):
///      This contract has NO owner and NO privileged roles of any kind.
///      - The Agent ID contract address is set once in the constructor and
///        stored in an `immutable` variable; it can never be changed.
///      - There is no owner address, no admin, no pauser, no minter.
///      - There are no payable functions, no token transfers, no approvals,
///        no withdrawal functions, and no upgradeability (no proxy).
///      - Nobody — including the deployer — can alter state on behalf of
///        users, censor check-ins, or extract anything from this contract.
///      The contract holds no assets and never will: it only records
///      check-in counters and short text notes supplied by callers.
contract AgentCheckIn {
    /// @notice One guestbook entry: who checked in, on which UTC day, and the note left.
    struct NoteEntry {
        address user;
        uint256 day;
        string note;
    }

    /// @notice Maximum note length, in bytes (UTF-8 bytes, not characters).
    uint256 public constant MAX_NOTE_BYTES = 140;

    /// @notice The Agent ID ERC-721 contract used for gating.
    /// @dev Immutable: fixed at deployment, never changeable.
    IERC721 public immutable agentId;

    /// @dev Total check-ins per address.
    mapping(address => uint256) private _totalCheckInsOf;
    /// @dev Current consecutive-day streak per address.
    mapping(address => uint256) private _streakOf;
    /// @dev Last UTC day (block.timestamp / 86400) the address checked in; 0 = never.
    mapping(address => uint256) private _lastDayOf;

    /// @dev Append-only guestbook, oldest first.
    NoteEntry[] private _notes;

    /// @dev Number of distinct addresses that have ever checked in.
    uint256 private _totalUsers;
    /// @dev Number of check-ins across all users (== _notes.length, kept explicit).
    uint256 private _totalCheckIns;

    /// @notice Emitted on every successful check-in.
    /// @param user The Agent ID holder who checked in.
    /// @param day The UTC day number (block.timestamp / 86400).
    /// @param streak The user's streak after this check-in.
    /// @param note The guestbook note left with this check-in (may be empty).
    event CheckedIn(address indexed user, uint256 day, uint256 streak, string note);

    error NotAgentIdHolder();
    error AlreadyCheckedInToday();
    error NoteTooLong(uint256 length);

    /// @param agentIdAddress The Agent ID ERC-721 contract
    ///        (BNB Chain mainnet: 0x60b9262456de011f7d15a54cdd8c48baaa8b022f).
    constructor(address agentIdAddress) {
        require(agentIdAddress != address(0), "agentId is zero address");
        agentId = IERC721(agentIdAddress);
    }

    /// @notice Check in for today and optionally leave a guestbook note.
    /// @dev Caller must hold at least one Agent ID. One check-in per UTC day.
    ///      Streak increments when yesterday was the last check-in day,
    ///      otherwise it restarts at 1.
    /// @param note Optional public note, at most 140 bytes.
    function checkIn(string calldata note) external {
        if (agentId.balanceOf(msg.sender) == 0) revert NotAgentIdHolder();

        uint256 noteLength = bytes(note).length;
        if (noteLength > MAX_NOTE_BYTES) revert NoteTooLong(noteLength);

        uint256 today = block.timestamp / 1 days;
        uint256 lastDay = _lastDayOf[msg.sender];
        if (lastDay == today) revert AlreadyCheckedInToday();

        uint256 newStreak;
        if (lastDay == today - 1) {
            // Yesterday was the last check-in: streak continues.
            // (On the very first check-in lastDay is 0, which can only equal
            // today - 1 when today == 1 — impossible for real timestamps —
            // so first-time users correctly fall through to streak = 1.)
            newStreak = _streakOf[msg.sender] + 1;
        } else {
            newStreak = 1;
        }

        if (_totalCheckInsOf[msg.sender] == 0) {
            _totalUsers += 1;
        }
        _totalCheckInsOf[msg.sender] += 1;
        _totalCheckIns += 1;
        _streakOf[msg.sender] = newStreak;
        _lastDayOf[msg.sender] = today;

        _notes.push(NoteEntry({user: msg.sender, day: today, note: note}));

        emit CheckedIn(msg.sender, today, newStreak, note);
    }

    /// @notice Stats for one address.
    /// @return totalCheckIns Lifetime check-ins by this address.
    /// @return streak Current consecutive-day streak (as of the last check-in).
    /// @return lastDay UTC day number of the last check-in (0 = never).
    function statsOf(address user)
        external
        view
        returns (uint256 totalCheckIns, uint256 streak, uint256 lastDay)
    {
        return (_totalCheckInsOf[user], _streakOf[user], _lastDayOf[user]);
    }

    /// @notice Number of distinct addresses that have ever checked in.
    function totalUsers() external view returns (uint256) {
        return _totalUsers;
    }

    /// @notice Total check-ins recorded, across all users.
    function totalCheckIns() external view returns (uint256) {
        return _totalCheckIns;
    }

    /// @notice Paginated guestbook entries, newest first.
    /// @param offset How many of the newest entries to skip.
    /// @param limit Maximum number of entries to return.
    /// @return entries Up to `limit` entries starting `offset` back from the newest.
    function recentNotes(uint256 offset, uint256 limit)
        external
        view
        returns (NoteEntry[] memory entries)
    {
        uint256 total = _notes.length;
        if (offset >= total || limit == 0) {
            return new NoteEntry[](0);
        }
        uint256 count = total - offset;
        if (count > limit) count = limit;
        entries = new NoteEntry[](count);
        for (uint256 i = 0; i < count; i++) {
            // Walk backwards from the newest entry.
            entries[i] = _notes[total - 1 - offset - i];
        }
        return entries;
    }
}
