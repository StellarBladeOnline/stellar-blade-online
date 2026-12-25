// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// sbo replay eidos7's worker side (story/replay/ask.h) on a temporary account folder. Every refusal comes before any
// write. A replay save touches only coop slot 5: its copy, its mark and the manifest, with the old copy in the backup
// folder first. The source and the player's own saves keep their bytes. Then the mark read once for each load.
#include "story/replay/ask.h"

#include <algorithm>
#include <cassert>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <map>

#include "made_save.h"

namespace rp = sbo::replay;
namespace fs_ = std::filesystem;
using namespace sbo::twins;
using sbo::slot::Saves;

namespace {
std::string slurp(const fs_::path &p) {
  std::ifstream f(p, std::ios::binary);
  return std::string(std::istreambuf_iterator<char>(f), {});
}
void spill(const fs_::path &p, const std::string &bytes) { std::ofstream(p, std::ios::binary) << bytes; }
// The file functions game/twins.h asks for. Every name written, renamed onto or removed in the account folder is kept.
struct Folder {
  fs_::path dir, backups;
  std::vector<std::string> touched;
  std::map<std::string, int> reads;
  std::string fail; // A write of that name fails, as on a full disk.
  Stat stat(const std::string &name) {
    std::error_code e;
    const fs_::path p = dir / name;
    if (!fs_::is_regular_file(p, e))
      return {};
    return {true, fs_::file_size(p, e), uint64_t(fs_::last_write_time(p, e).time_since_epoch().count())};
  }
  static bool read_at(const fs_::path &p, std::string &out, size_t max) {
    std::error_code e;
    if (!fs_::is_regular_file(p, e) || fs_::file_size(p, e) > max)
      return false;
    out = slurp(p);
    return true;
  }
  bool read(const std::string &name, std::string &out, size_t max) {
    ++reads[name];
    return read_at(dir / name, out, max);
  }
  bool write(const std::string &name, const std::string &bytes) {
    touched.push_back(name);
    if (name == fail)
      return false;
    spill(dir / name, bytes);
    return true;
  }
  bool rename(const std::string &from, const std::string &to) {
    touched.push_back(from), touched.push_back(to);
    std::error_code e;
    fs_::rename(dir / from, dir / to, e);
    return !e;
  }
  bool remove(const std::string &name) {
    touched.push_back(name);
    std::error_code e;
    return fs_::remove(dir / name, e);
  }
  std::vector<std::string> list() {
    std::vector<std::string> names;
    for (const auto &entry : fs_::directory_iterator(dir))
      names.push_back(entry.path().filename().string());
    return names;
  }
  std::string backup_dir() {
    fs_::create_directories(backups);
    return backups.string();
  }
  bool backup_write(const std::string &name, const std::string &bytes) {
    spill(backups / name, bytes);
    return true;
  }
  bool backup_read(const std::string &name, std::string &out, size_t max) { return read_at(backups / name, out, max); }
};
struct Game {
  Saves name = Saves::coop;
  bool loaded = false;
  int late = -1; // From this many reads of load_mode() on, the player has chosen Load Game.
  Saves saves() const { return name; }
  std::string why() const { return {}; }
  bool world() const { return loaded; }
  bool title() const { return !loaded; }
  int load_mode() { return late < 0 || late-- > 0 ? 0 : (late = 0, 2); }
  int reloading() const { return 0; }
  std::string swap(bool) { return "no switch here"; }
};
bool has(const std::string &text, const std::string &part) { return text.find(part) != std::string::npos; }
} // namespace

int main() {
  const fs_::path root = fs_::temp_directory_path() / "sbo_replay_ask_test";
  fs_::remove_all(root);
  Folder f;
  f.dir = root / "account", f.backups = root / "backups";
  fs_::create_directories(f.dir);
  const std::string own = wrap(gvas(kStart)), old = wrap(gvas(kStart + kOldStrings));
  spill(f.dir / main_name(0), own);
  spill(f.dir / main_name(4), own);
  spill(f.dir / twin_name(1), kSource);
  spill(f.dir / twin_name(2), own);               // A save with no EVE in it.
  spill(f.dir / twin_name(3), kSource + "x");     // Damaged.
  spill(f.dir / twin_name(4), old);
  std::map<std::string, std::string> before;
  for (const std::string &name : f.list())
    before[name] = slurp(f.dir / name);
  Switch saves;
  Game game;
  rp::Maker maker;
  assert(std::string(maker.word()) == "none");

  // Refused: every check, with nothing written.
  const auto refused = [&](int slot, bool session, const std::string &why) {
    const std::string line = maker.ask(saves, &f, game, slot, session);
    assert(has(line, "replay save refused: ") && has(line, why) && std::string(maker.word()) == "refused");
    assert(f.touched.empty() && !fs_::exists(f.backups) && saves.status() == "convert=idle");
  };
  refused(4, false, "the source is coop save 0 to 3");
  refused(-1, false, "the source is coop save 0 to 3");
  refused(1, true, "a session is open");
  for (Saves s : {Saves::main, Saves::online, Saves::off, Saves::unread}) {
    game.name = s;
    refused(1, false, s == Saves::main ? "coop saves are off" : "the save name reads ");
  }
  game.name = Saves::coop;
  game.loaded = true;
  refused(1, false, "a save is loaded");
  game.loaded = false;
  assert(has(maker.ask(saves, static_cast<Folder *>(nullptr), game, 1, false), "the Steam account is not known yet"));
  refused(0, false, "StellarBladeCoop00.sav is gone");
  refused(2, false, "StellarBladeCoop02.sav: it has no DataMap_FString");
  refused(3, false, "StellarBladeCoop03.sav fails the game's own check");

  // Made: the replay save in slot 5, the old copy kept, every other file as it was.
  const std::string line = maker.ask(saves, &f, game, 1, false);
  assert(has(line, "replay save of Eidos 7 built") && has(line, "writing replay eidos7 from=1 as slot 4's coop copy") &&
         std::string(maker.word()) == "busy");
  assert(has(maker.ask(saves, &f, game, 2, false), "the last one is still being written"));
  assert(std::string(maker.word()) == "busy");
  rp::Maker other; // Another pass of the coop saves runs.
  assert(has(other.ask(saves, &f, game, 1, false), "a conversion is under way"));
  std::string said;
  for (int guard = 0; saves.status().rfind("convert=busy", 0) == 0; ++guard) {
    assert(guard < 100);
    for (const std::string &l : saves.pass(&f, game, false))
      said += l + "\n";
  }
  assert(has(said, "replay save ready in coop slot 5: choose Load Game at the title, then that slot"));
  maker.follow(saves.status());
  assert(std::string(maker.word()) == "ready");
  std::string expected;
  rp::Done done;
  assert(!rp::build(&rp::kEidos7, kSource, expected, done) && slurp(f.dir / twin_name(4)) == expected);
  assert(slurp(f.backups / twin_name(4)) == old && slurp(f.dir / shortcut_name(4)) == "replay eidos7 from=1\n");
  before.erase(twin_name(4));
  for (const auto &[name, bytes] : before)
    assert(slurp(f.dir / name) == bytes);
  for (const std::string &name : f.touched)
    assert(has(name, twin_name(4)) || has(name, shortcut_name(4)) || has(name, "StellarCoopSaves.txt"));
  assert(has(saves.ask(sbo::SavesAsk::export_, &f, game, 4, 0), "StellarCoopShortcut04.txt marks it"));

  // Asked again: busy until the pass ends, then ready. A pass stopped by a load ends refused.
  maker.ask(saves, &f, game, 1, false);
  for (int guard = 0; std::string(maker.word()) == "busy"; ++guard) {
    assert(guard < 100);
    saves.pass(&f, game, false);
    maker.follow(saves.status());
  }
  assert(std::string(maker.word()) == "ready");
  maker.ask(saves, &f, game, 1, false);
  game.loaded = true;
  saves.pass(&f, game, false);
  maker.follow(saves.status());
  assert(std::string(maker.word()) == "refused");

  game.loaded = false;

  // Load Game chosen while the save was read and built: refused, though the pass before ended well.
  maker.ask(saves, &f, game, 1, false);
  while (saves.status().rfind("convert=busy", 0) == 0)
    saves.pass(&f, game, false);
  maker.follow(saves.status());
  assert(std::string(maker.word()) == "ready");
  game.late = 1;
  const std::string late = maker.ask(saves, &f, game, 1, false);
  assert(has(late, "; replay load refused: Continue or Load Game was chosen") && saves.status() == "convert=done");
  maker.follow(saves.status());
  assert(std::string(maker.word()) == "refused");
  game.late = -1;

  // A replay save that cannot be written leaves the old save's own mark. A shortcut save never counts as a replay.
  const auto plant = [&](const std::string &bytes, const std::string &what) {
    saves.plant(&f, game, 4, bytes, what);
    while (saves.status().rfind("convert=busy", 0) == 0)
      saves.pass(&f, game, false);
    return saves.status();
  };
  const auto replays = [&] {
    rp::Maker fresh;
    return fresh.in_play(&f, true);
  };
  assert(plant(own, "shortcut F02 1") == "convert=done" && !replays());
  f.fail = twin_name(4) + ".coop-tmp";
  maker.ask(saves, &f, game, 1, false);
  while (saves.status().rfind("convert=busy", 0) == 0)
    saves.pass(&f, game, false);
  assert(saves.status() == "convert=error:slot 4's copy could not be written" && slurp(f.dir / twin_name(4)) == own);
  assert(slurp(f.dir / shortcut_name(4)) == "shortcut F02 1\n" && !replays());
  // The reverse: the replay save stays one after a shortcut load that failed.
  f.fail.clear();
  assert(plant(expected, rp::kWhat) == "convert=done" && replays());
  f.fail = twin_name(4) + ".coop-tmp";
  assert(plant(own, "shortcut F02 1") != "convert=done" && slurp(f.dir / twin_name(4)) == expected && replays());
  f.fail.clear();

  // The export without the mark, as on another PC: the replay save has no story, played or not. The source has one once
  // its quests name the first.
  fs_::remove(f.dir / shortcut_name(4));
  const auto exported = [&] {
    saves.ask(sbo::SavesAsk::export_, &f, game, 4, 0);
    while (saves.status().rfind("convert=busy", 0) == 0)
      saves.pass(&f, game, false);
    return saves.status();
  };
  assert(has(exported(), "its quests do not name Quest_Epic_01") && slurp(f.dir / main_name(0)) == own);
  spill(f.dir / twin_name(4), kSource);
  assert(has(exported(), "its quests do not name Quest_Epic_01") && slurp(f.dir / main_name(0)) == own);
  const std::string whole = wrap(gvas(kStart + quests("Quest_Epic_01")));
  spill(f.dir / twin_name(4), whole);
  assert(exported() == "convert=done" && slurp(f.dir / main_name(0)) == whole);
  spill(f.dir / twin_name(4), wrap(gvas(quests("Quest_Epic_02") + name_prop("UIStorage", "Quest_Epic_01"))));
  assert(has(exported(), "its quests do not name Quest_Epic_01") && slurp(f.dir / main_name(0)) == whole);
  assert(plant(expected, rp::kWhat) == "convert=done");

  // The mark: read once for each load, only the replay's own text counts.
  f.reads.clear();
  assert(!maker.in_play(&f, false) && f.reads.empty());
  assert(maker.in_play(&f, true) && maker.in_play(&f, true) && f.reads[shortcut_name(4)] == 1);
  assert(!maker.in_play(static_cast<Folder *>(nullptr), true));
  spill(f.dir / shortcut_name(4), "shortcut F02 1\n");
  assert(!maker.in_play(&f, true) && f.reads[shortcut_name(4)] == 2);
  assert(maker.from(1) == "-");
  maker.in_play(&f, false);
  fs_::remove(f.dir / shortcut_name(4));
  assert(!maker.in_play(&f, true));

  // The coop save it came from: from the mark's end, once the quests in play are a replay save's. A mark without one is
  // an old replay save's: nobody's. So is every mark until the quests are read. Any other text is no replay's mark.
  const struct {
    const char *mark;
    bool replay;
    const char *from;
  } marks[] = {{"replay eidos7 from=0\n", true, "0"},   {"replay eidos7 from=3\n", true, "3"},
               {"replay eidos7\n", true, "?"},          {"replay eidos7 from=4\n", false, "-"},
               {"replay eidos7 from=-1\n", false, "-"}, {"replay eidos7 from=1 (not written yet)\n", false, "-"},
               {"replay eidos7 from=1", false, "-"},    {"replay eidos8 from=1\n", false, "-"},
               {"replay eidos7 from=12\n", false, "-"}, {"replay eidos7 (not written yet)\n", false, "-"}};
  for (const auto &m : marks) {
    spill(f.dir / shortcut_name(4), m.mark);
    rp::Maker one;
    assert(one.from(1) == "-" && one.in_play(&f, true) == m.replay && one.from(1) == m.from);
    assert(one.from(-1) == (m.replay ? "?" : "-") && one.from(0) == "-"); // 0: another save beside the mark.
    assert(!one.in_play(&f, false) && one.from(1) == "-");
  }

  // A mission's start on the Online save: the shell shaped as build() makes a replay save, or why not; then in play, by
  // its number, while the save name reads Onln. The character's own shell or another save name ends it.
  {
    std::string out;
    assert(rp::OnlineStart::shape(kSource, out, 1, false).empty());
    std::string built;
    rp::Done done;
    // With the Online save's list (kOnlineOpen).
    assert(!rp::build(&rp::kEidos7, kSource, built, done, true) && out == built);
    assert(out.find(rp::tutorials_done(true)) != std::string::npos);
    std::string none = "x";
    assert(rp::OnlineStart::shape("not a save", none, 1, true) ==
           std::string("mission 1's start: ") + rp::kHeader.text);
    // A mission without a row: refused with its number, and nothing to write.
    for (int mission : {0, 16}) {
      out = "x";
      assert(rp::OnlineStart::shape(kSource, out, mission, true) ==
             "mission " + std::to_string(mission) + "'s start: " + rp::kNoStart.text && out.empty());
    }
    // A finale while the guard on SB's ending data is not in: refused, and nothing to write. Its mission save neither.
    for (int mission = 1; mission <= 15; ++mission) {
      const std::string why = rp::OnlineStart::refused(mission, false);
      assert(why.empty() == (mission < 13) && rp::OnlineStart::refused(mission, true).empty());
      if (mission < 13)
        continue;
      out = "x";
      assert(rp::OnlineStart::shape(kSource, out, mission, false) == why && out.empty());
      assert(why == "mission " + std::to_string(mission) + "'s start: the guard on SB's ending data is not in");
    }
    rp::OnlineStart start;
    assert(!start.in_play(Saves::online, true));
    start.written(9);
    // A reload's load (no world for a while) and a name not read keep it.
    assert(!start.in_play(Saves::online, false) && !start.in_play(Saves::unread, true) &&
           !start.in_play(Saves::off, true) && start.in_play(Saves::online, true) == 9);
    start.written(1, "5be07a91c3d2f460");
    assert(start.in_play(Saves::online, true) == 1 && start.run() == "5be07a91c3d2f460");
    start.written(0);
    assert(!start.in_play(Saves::online, true) && start.run().empty());
    for (Saves other : {Saves::main, Saves::coop}) { // Her own or the coop saves' name: forgotten for good.
      start.written(1);
      assert(!start.in_play(other, true) && !start.in_play(Saves::online, true));
    }
  }
  fs_::remove_all(root);
  std::printf("ask_test: ok\n");
}
