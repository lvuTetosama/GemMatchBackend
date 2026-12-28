#pragma once

#include "gem_match/board.hpp"

#include <array>
#include <cstdint>
#include <optional>
#include <variant>
#include <vector>

namespace gem_match {

inline constexpr int kLevelCount = 5;
inline constexpr int kFeverChain = 5;

struct LevelConfig {
    int number = 1;
    const char* name = "";
    int targetScore = 0;
    int moves = 0;
};

[[nodiscard]] const std::array<LevelConfig, kLevelCount>& allLevelConfigs() noexcept;
[[nodiscard]] const LevelConfig& levelConfig(int levelNumber);

enum class LevelStatus : std::uint8_t {
    Playing = 0,
    Cleared,
    Failed
};

[[nodiscard]] const char* levelStatusName(LevelStatus status) noexcept;

struct SwappedEvent {
    Pos from{};
    Pos to{};
};

struct SwapRevertedEvent {
    Pos from{};
    Pos to{};
};

struct SpecialCreatedEvent {
    Pos at{};
    GemType gem = GemType::Empty;
    SpecialType special = SpecialType::None;
};

struct SpecialTriggeredEvent {
    Pos at{};
    GemType gem = GemType::Empty;
    SpecialType special = SpecialType::None;
};

struct GemsClearedEvent {
    std::vector<Pos> cells;
    int chain = 1;
    std::int64_t points = 0;
};

struct PerfectClearEvent {
    int chain = 1;
    int level = 1;
    std::int64_t bonus = 0;
    bool fever = false;
};

struct GemFellEvent {
    Pos from{};
    Pos to{};
    GemType gem = GemType::Empty;
    SpecialType special = SpecialType::None;
};

struct GemSpawnedEvent {
    Pos at{};
    GemType gem = GemType::Empty;
};

struct ScoreChangedEvent {
    std::int64_t gained = 0;
    std::int64_t total = 0;
};

struct BoardRearrangedEvent {
    Grid before{};
    Grid after{};
    SpecialGrid specialsBefore{};
    SpecialGrid specialsAfter{};
};

struct LevelClearedEvent {
    int level = 1;
    std::int64_t score = 0;
    int movesLeft = 0;
};

struct LevelFailedEvent {
    int level = 1;
    std::int64_t score = 0;
    int targetScore = 0;
};

using GameEvent = std::variant<
    SwappedEvent,
    SwapRevertedEvent,
    SpecialCreatedEvent,
    SpecialTriggeredEvent,
    GemsClearedEvent,
    PerfectClearEvent,
    GemFellEvent,
    GemSpawnedEvent,
    ScoreChangedEvent,
    BoardRearrangedEvent,
    LevelClearedEvent,
    LevelFailedEvent>;

enum class RejectReason : std::uint8_t {
    None = 0,
    OutOfBounds,
    NotAdjacent,
    EmptyCell,
    NoMatch,
    LevelFinished
};

struct TurnResult {
    bool accepted = false;
    RejectReason reason = RejectReason::None;
    std::int64_t gainedScore = 0;
    // Ordered from the requested swap to the final stable board.
    std::vector<GameEvent> events;
};

class Game {
public:
    explicit Game(std::uint32_t seed);
    explicit Game(const Grid& initial, std::uint32_t seed = 0);
    Game(const Grid& initial, const SpecialGrid& specials, std::uint32_t seed = 0,
         int levelNumber = 1);

    // Starts a fresh five-level campaign from level 1.
    void reset(std::uint32_t seed);

    // Jumps directly to any level 1..5 using the same deterministic seed sequence.
    // Invalid level numbers leave the current game untouched and return false.
    bool startLevel(int levelNumber);

    // Applies a swap. An unmatched swap is rolled back and does not cost a move.
    TurnResult trySwap(Pos a, Pos b);

    // Advance only after clearing the current level; false on the final level.
    bool nextLevel();
    // Restarts the current level with the same deterministic board sequence.
    bool restartLevel();

    [[nodiscard]] std::optional<Move> hint() const;
    [[nodiscard]] const Grid& grid() const noexcept;
    [[nodiscard]] const SpecialGrid& specials() const noexcept;
    [[nodiscard]] SpecialType specialAt(Pos pos) const noexcept;
    [[nodiscard]] std::int64_t score() const noexcept;
    [[nodiscard]] int levelNumber() const noexcept;
    [[nodiscard]] const LevelConfig& levelInfo() const noexcept;
    [[nodiscard]] int movesLeft() const noexcept;
    [[nodiscard]] LevelStatus status() const noexcept;
    [[nodiscard]] bool hasNextLevel() const noexcept;

private:
    void beginLevel(std::uint32_t seed);
    void applyStartingSpecials();
    [[nodiscard]] std::uint32_t seedForLevel(int levelNumber) const noexcept;

    Board board_;
    std::int64_t score_ = 0;
    std::uint32_t baseSeed_ = 0;
    int levelNumber_ = 1;
    int movesLeft_ = 0;
    LevelStatus status_ = LevelStatus::Playing;
};

[[nodiscard]] const char* rejectReasonName(RejectReason reason) noexcept;

}  // namespace gem_match
