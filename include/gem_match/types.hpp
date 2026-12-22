#pragma once

#include <array>
#include <cstdint>

namespace gem_match {

inline constexpr int kBoardSize = 8;
inline constexpr int kGemTypeCount = 6;
inline constexpr int kCellCount = kBoardSize * kBoardSize;

enum class GemType : std::uint8_t {
    Red = 0,
    Orange,
    Yellow,
    Green,
    Blue,
    Purple,
    Empty
};

using Grid = std::array<std::array<GemType, kBoardSize>, kBoardSize>;

enum class SpecialType : std::uint8_t {
    None = 0,
    RowBlaster,
    ColumnBlaster,
    Bomb,
    ColorBomb
};

using SpecialGrid = std::array<std::array<SpecialType, kBoardSize>, kBoardSize>;

[[nodiscard]] constexpr bool isSpecial(SpecialType special) noexcept {
    return special != SpecialType::None;
}

[[nodiscard]] constexpr const char* specialName(SpecialType special) noexcept {
    switch (special) {
        case SpecialType::None:
            return "none";
        case SpecialType::RowBlaster:
            return "row blaster";
        case SpecialType::ColumnBlaster:
            return "column blaster";
        case SpecialType::Bomb:
            return "bomb";
        case SpecialType::ColorBomb:
            return "rainbow gem";
    }
    return "unknown";
}

// A swap is always legal when it combines two specials, or when one of them is
// the rainbow gem (which then clears the color of the other gem).
[[nodiscard]] constexpr bool specialComboTriggers(SpecialType a, SpecialType b) noexcept {
    if (a == SpecialType::None && b == SpecialType::None) {
        return false;
    }
    if (a == SpecialType::ColorBomb || b == SpecialType::ColorBomb) {
        return true;
    }
    return a != SpecialType::None && b != SpecialType::None;
}

[[nodiscard]] constexpr bool isGem(GemType gem) noexcept {
    switch (gem) {
        case GemType::Red:
        case GemType::Orange:
        case GemType::Yellow:
        case GemType::Green:
        case GemType::Blue:
        case GemType::Purple:
            return true;
        case GemType::Empty:
            return false;
    }
    return false;
}

[[nodiscard]] constexpr char gemSymbol(GemType gem) noexcept {
    switch (gem) {
        case GemType::Red:
            return 'R';
        case GemType::Orange:
            return 'O';
        case GemType::Yellow:
            return 'Y';
        case GemType::Green:
            return 'G';
        case GemType::Blue:
            return 'B';
        case GemType::Purple:
            return 'P';
        case GemType::Empty:
            return '.';
    }
    return '?';
}

// All colors share the same base value in the first playable version.
// Keeping this lookup in one place lets special gems get their own values later.
[[nodiscard]] constexpr std::int64_t gemBaseScore(GemType gem) noexcept {
    return isGem(gem) ? 10 : 0;
}

struct Pos {
    int row = 0;
    int col = 0;
};

[[nodiscard]] constexpr bool operator==(const Pos& lhs, const Pos& rhs) noexcept {
    return lhs.row == rhs.row && lhs.col == rhs.col;
}

[[nodiscard]] constexpr bool operator!=(const Pos& lhs, const Pos& rhs) noexcept {
    return !(lhs == rhs);
}

struct Move {
    Pos from{};
    Pos to{};
};

[[nodiscard]] constexpr bool operator==(const Move& lhs, const Move& rhs) noexcept {
    return lhs.from == rhs.from && lhs.to == rhs.to;
}

[[nodiscard]] constexpr int cellIndex(Pos pos) noexcept {
    return pos.row * kBoardSize + pos.col;
}

}  // namespace gem_match
