#include "gem_match/game.hpp"

#include <chrono>
#include <cstdint>
#include <iostream>
#include <limits>
#include <optional>
#include <random>
#include <sstream>
#include <string>
#include <variant>

namespace {

using namespace gem_match;

template <typename... Ts>
struct Overloaded : Ts... {
    using Ts::operator()...;
};

template <typename... Ts>
Overloaded(Ts...) -> Overloaded<Ts...>;

std::uint32_t makeRandomSeed() {
    std::random_device device;
    const std::uint64_t high = static_cast<std::uint64_t>(device());
    const std::uint64_t low = static_cast<std::uint64_t>(device());
    const auto clock = static_cast<std::uint64_t>(
        std::chrono::high_resolution_clock::now().time_since_epoch().count());
    return static_cast<std::uint32_t>((high << 32) ^ low ^ clock);
}

std::optional<std::uint32_t> parseSeed(const std::string& text) {
    try {
        std::size_t used = 0;
        const unsigned long long value = std::stoull(text, &used, 10);
        if (used != text.size() || value > std::numeric_limits<std::uint32_t>::max()) {
            return std::nullopt;
        }
        return static_cast<std::uint32_t>(value);
    } catch (...) {
        return std::nullopt;
    }
}

std::string formatPos(Pos pos) {
    return "(" + std::to_string(pos.row + 1) + "," + std::to_string(pos.col + 1) + ")";
}

void printHelp() {
    std::cout << "Commands:\n"
              << "  swap r1 c1 r2 c2  swap two adjacent gems (1-based coordinates)\n"
              << "  hint              show one legal swap (including special combos)\n"
              << "  next              enter the next level after clearing this one\n"
              << "  level N           jump directly to any level from 1 to 5\n"
              << "  retry             restart the current level with the same seed\n"
              << "  new [seed]        start a new five-level campaign\n"
              << "  help              show this help\n"
              << "  quit              exit\n";
}

std::string tokenAt(const Game& game, Pos pos) {
    const SpecialType special = game.specialAt(pos);
    if (special == SpecialType::ColorBomb) {
        return "**";
    }
    char marker = ' ';
    switch (special) {
        case SpecialType::RowBlaster:
            marker = '-';
            break;
        case SpecialType::ColumnBlaster:
            marker = '|';
            break;
        case SpecialType::Bomb:
            marker = '*';
            break;
        case SpecialType::None:
        case SpecialType::ColorBomb:
            break;
    }
    return std::string{gemSymbol(game.grid()[pos.row][pos.col]), marker};
}

void printBoard(const Game& game) {
    const LevelConfig& info = game.levelInfo();
    const Grid& grid = game.grid();
    std::cout << "\nLevel " << game.levelNumber() << "/" << kLevelCount << "  "
              << info.name << "   Target: " << info.targetScore
              << "   Score: " << game.score() << "   Moves left: " << game.movesLeft()
              << "   Status: " << levelStatusName(game.status()) << "\n";
    std::cout << "     ";
    for (int col = 0; col < kBoardSize; ++col) {
        std::cout << (col + 1) << "  ";
    }
    std::cout << "\n";
    for (int row = 0; row < kBoardSize; ++row) {
        std::cout << (row + 1) << "   ";
        for (int col = 0; col < kBoardSize; ++col) {
            if (grid[row][col] == GemType::Empty) {
                std::cout << ".  ";
            } else {
                std::cout << tokenAt(game, {row, col}) << ' ';
            }
        }
        std::cout << "\n";
    }
    std::cout << "Colors: R/O/Y/G/B/P   Specials: X- clears row, X| clears column, "
                 "X* bomb, ** rainbow\n";
}

void printEvent(const GameEvent& event) {
    std::visit(
        Overloaded{
            [](const SwappedEvent& e) {
                std::cout << "  swap " << formatPos(e.from) << " <-> " << formatPos(e.to)
                          << "\n";
            },
            [](const SwapRevertedEvent&) {
                std::cout << "  no match: swap reverted\n";
            },
            [](const SpecialCreatedEvent& e) {
                std::cout << "  NEW " << specialName(e.special) << " at "
                          << formatPos(e.at) << " [" << gemSymbol(e.gem) << "]\n";
            },
            [](const SpecialTriggeredEvent& e) {
                if (e.special == SpecialType::ColorBomb) {
                    std::cout << "  RAINBOW BOOM at " << formatPos(e.at)
                              << "! The board lights up!\n";
                } else {
                    std::cout << "  BOOM! " << specialName(e.special) << " at "
                              << formatPos(e.at) << "\n";
                }
            },
            [](const GemsClearedEvent& e) {
                std::cout << "  chain " << e.chain << ": cleared " << e.cells.size()
                          << " gems (+" << e.points << ")\n";
            },
            [](const PerfectClearEvent& e) {
                std::cout << (e.fever ? "  *** FEVER PERFECT CLEAR! ***\n"
                                      : "  *** PERFECT CLEAR! ***\n")
                          << "  Whole board wiped on chain " << e.chain << "! Bonus +"
                          << e.bonus << "\n";
            },
            [](const GemFellEvent&) {},
            [](const GemSpawnedEvent&) {},
            [](const ScoreChangedEvent& e) {
                std::cout << "  score +" << e.gained << " (total " << e.total << ")\n";
            },
            [](const BoardRearrangedEvent&) {
                std::cout << "  no legal move left: board rearranged\n";
            },
            [](const LevelClearedEvent& e) {
                std::cout << "  LEVEL " << e.level << " CLEARED! Score " << e.score
                          << ", moves left " << e.movesLeft << "\n";
            },
            [](const LevelFailedEvent& e) {
                std::cout << "  LEVEL " << e.level << " FAILED: " << e.score << " / "
                          << e.targetScore << "\n";
            }},
        event);
}

void printEvents(const std::vector<GameEvent>& events) {
    int falls = 0;
    int spawns = 0;
    for (const GameEvent& event : events) {
        if (std::get_if<GemFellEvent>(&event) != nullptr) {
            ++falls;
        } else if (std::get_if<GemSpawnedEvent>(&event) != nullptr) {
            ++spawns;
        } else {
            printEvent(event);
        }
    }
    if (falls > 0 || spawns > 0) {
        std::cout << "  ... " << falls << " gem falls, " << spawns
                  << " new gems settled.\n";
    }
}

}  // namespace

int main(int argc, char** argv) {
    std::uint32_t initialSeed = 0;
    if (argc > 1) {
        const std::optional<std::uint32_t> parsed = parseSeed(argv[1]);
        if (!parsed || argc > 2) {
            std::cerr << "Usage: gem_match_cli [seed]\n";
            return 2;
        }
        initialSeed = *parsed;
    } else {
        initialSeed = makeRandomSeed();
    }

    Game game(initialSeed);
    std::cout << "Gem Match backend CLI - five-level campaign. seed=" << initialSeed
              << "\nType 'help' for commands.\n";
    printBoard(game);

    std::string line;
    while (true) {
        std::cout << "\n> " << std::flush;
        if (!std::getline(std::cin, line)) {
            break;
        }

        std::istringstream input(line);
        std::string command;
        if (!(input >> command)) {
            continue;
        }

        if (command == "quit" || command == "exit") {
            break;
        }
        if (command == "help") {
            printHelp();
            continue;
        }
        if (command == "hint") {
            const std::optional<Move> hint = game.hint();
            if (hint) {
                std::cout << "Hint: swap " << formatPos(hint->from) << " <-> "
                          << formatPos(hint->to) << "\n";
            } else {
                std::cout << "No legal move. Current status: " << levelStatusName(game.status())
                          << ".\n";
            }
            continue;
        }
        if (command == "new") {
            std::string seedText;
            std::uint32_t nextSeed = 0;
            if (input >> seedText) {
                const std::optional<std::uint32_t> parsed = parseSeed(seedText);
                if (!parsed) {
                    std::cout << "Invalid seed. Usage: new [seed]\n";
                    continue;
                }
                nextSeed = *parsed;
            } else {
                nextSeed = makeRandomSeed();
            }
            game.reset(nextSeed);
            std::cout << "New five-level campaign. seed=" << nextSeed << "\n";
            printBoard(game);
            continue;
        }
        if (command == "next") {
            if (game.status() != LevelStatus::Cleared) {
                std::cout << "Clear the current level first.\n";
            } else if (game.nextLevel()) {
                std::cout << "Entering Level " << game.levelNumber() << "!\n";
                printBoard(game);
            } else {
                std::cout << "All five levels are already cleared! Type 'new [seed]' to replay.\n";
            }
            continue;
        }
        if (command == "retry") {
            const int currentLevel = game.levelNumber();
            game.restartLevel();
            std::cout << "Level " << currentLevel << " restarted with the same seed.\n";
            printBoard(game);
            continue;
        }
        if (command == "level") {
            int requestedLevel = 0;
            if (!(input >> requestedLevel) || !game.startLevel(requestedLevel)) {
                std::cout << "Usage: level N  (N must be 1..5)\n";
                continue;
            }
            std::cout << "Jumped to Level " << game.levelNumber() << "!\n";
            printBoard(game);
            continue;
        }
        if (command == "swap") {
            int r1 = 0;
            int c1 = 0;
            int r2 = 0;
            int c2 = 0;
            if (!(input >> r1 >> c1 >> r2 >> c2)) {
                std::cout << "Usage: swap r1 c1 r2 c2  (coordinates are 1-based)\n";
                continue;
            }

            const TurnResult result =
                game.trySwap({r1 - 1, c1 - 1}, {r2 - 1, c2 - 1});
            printEvents(result.events);
            if (result.accepted) {
                std::cout << "Accepted: +" << result.gainedScore << " points.\n";
            } else {
                std::cout << "Rejected: " << rejectReasonName(result.reason) << ".\n";
            }
            printBoard(game);
            if (game.status() == LevelStatus::Cleared) {
                if (game.hasNextLevel()) {
                    std::cout << "Type 'next' to enter Level " << (game.levelNumber() + 1)
                              << ".\n";
                } else {
                    std::cout << "ALL FIVE LEVELS CLEARED! Type 'new [seed]' to play again.\n";
                }
            } else if (game.status() == LevelStatus::Failed) {
                std::cout << "Out of moves. Type 'retry' to try this level again.\n";
            }
            continue;
        }

        std::cout << "Unknown command. Type 'help' for commands.\n";
    }

    return 0;
}
