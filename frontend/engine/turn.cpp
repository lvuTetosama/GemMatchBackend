// Godot 只负责显示。把随机种子和至多 20 步操作交给原来的 C++ 棋盘，
// 返回最新分数、提示和最后一步的逐轮消除结果。无需常驻服务。
#include "gem_match/game.hpp"
#include <charconv>
#include <cstring>
#include <iostream>
#include <string>
using namespace gem_match;

static int number(const char* str) {
    int value = -1;
    const auto end = str + std::strlen(str);
    auto result = std::from_chars(str, end, value);
    return result.ec == std::errc{} && result.ptr == end ? value : -1;
}

static Pos pos(int id) { return {id / 8, id % 8}; }

// 棋盘按行展开。字符 0 到 5 与 GemType 的六种颜色一一对应。
static std::string encode(const Grid& grid) {
    std::string s;
    for (const auto& row : grid)
        for (auto gem : row) s += char('0' + int(gem));
    return s;
}

int main(int argc, char* argv[]) {
    if (argc < 2 || argc > 42 || argc % 2 != 0 || number(argv[1]) < 0) return 2;
    Game game(number(argv[1]), Scoring::ByColor);
    Grid state = game.grid();
    TurnResult turn;
    for (int i = 2; i < argc; i += 2) {
        int a = number(argv[i]), b = number(argv[i + 1]);
        if (a < 0 || a >= 64 || b < 0 || b >= 64) return 2;
        state = game.grid();
        turn = game.trySwap(pos(a), pos(b));
        if (i + 2 < argc && !turn.accepted) return 3;
    }
    auto hint = game.hint();
    std::cout << "{\"board\":\"" << encode(game.grid()) << "\",\"score\":" << game.score()
              << ",\"accepted\":" << (turn.accepted ? "true" : "false")
              << ",\"hint\":[";
    if (hint) std::cout << cellIndex(hint->from) << ',' << cellIndex(hint->to);
    std::cout << "],\"rounds\":[";
    // 动画用中间棋盘。消除与补充都按游戏类已给出的事件执行，不重新判定三连。
    bool open = false, shuffled = false;
    auto finish_round = [&]() {
        if (open) std::cout << "],\"after\":\"" << encode(state) << "\"}";
        open = false;
    };
    for (const GameEvent& e : turn.events) {
        if (const auto* s = std::get_if<SwappedEvent>(&e)) {
            std::swap(state[s->from.row][s->from.col], state[s->to.row][s->to.col]);
        } else if (const auto* c = std::get_if<GemsClearedEvent>(&e)) {
            if (open) { finish_round(); std::cout << ','; }
            open = true;
            std::cout << "{\"chain\":" << c->chain << ",\"points\":" << c->points << ",\"clear\":[";
            for (size_t i = 0; i < c->cells.size(); ++i) {
                if (i) std::cout << ',';
                std::cout << cellIndex(c->cells[i]);
            }
        } else if (const auto* fall = std::get_if<GemFellEvent>(&e)) {
            state[fall->to.row][fall->to.col] = fall->gem;
        } else if (const auto* spawn = std::get_if<GemSpawnedEvent>(&e)) {
            state[spawn->at.row][spawn->at.col] = spawn->gem;
        } else if (std::holds_alternative<BoardRearrangedEvent>(e)) {
            shuffled = true;
        }
    }
    finish_round();
    std::cout << "],\"shuffled\":" << (shuffled ? "true" : "false") << "}\n";
    return 0;
}
