// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online request's sequence on the worker, free of Windows (glue/steam.cpp drives it,
// tests/native/online/saves/request_test.cpp checks it): "saves online <map> <n>" checks the title and reads
// sbo-online.txt, then asks the game thread for that shortcut save; when the template comes back the server's data is
// written into it (shell.h), put through the shell's whitelist, the save name switched to Onln and the pick held
// (pick.h). "saves online off" drops a write not done yet and asks the pick's release. The template that came back is
// kept for the game run: "saves online play <zone>" (on the Online map, the save name already on Onln) reads
// sbo-online.txt again, writes it into the kept template over the shell and asks the game thread for SB's reload of it,
// only while the client stands in that zone (play.h). "saves online hub <zone> <number>" is the same from a mission's
// zone. A reload its guard would refuse writes nothing (check()): the file would stand there with no load of it. No
// second shortcut load runs in game. "saves online back <zone>" (Back on the Online map's list) asks the game thread
// for SB's return to the title, under the same zone guard.
// pass(), each worker pass: at the title (not_title() empty) with the name on Onln, no shell write wanted and no
// connect under way, the name goes back to the one it held before the switch, the pick is released and SB's slot list
// is read again (play.h's list). That covers Back, SB's Quit to Title, sbo off on the map and a flow that stopped.
// A connect is under way from the switch until a save is loaded (world()) or "saves online off". Continue chosen is not
// enough: SB's fade or a slot popup can show the title with load mode 0 before the level change. A name put back then
// would make SB load her own file (SB's load 0x141cd8230 takes the file name from 0x141cf9520: the current
// GameSaveFileName, else StellarBladeSave, then the slot as %02d). The flow's stop_trip sends "saves online off" when
// SB refuses Continue. Until the title shows, every SB save request goes to the Online shell, never to her own files.
// Once a title visit: a refused try is said once and asked again at the next visit.
//
// G is the worker's view: not_title() (game/slot.h's not_title() on the worker's reads), world() (a save is loaded:
// Lua's world=1), account() (the Steam account is known), saves() (the save name), busy() (a coop saves pass under
// way), read(text) (sbo-online.txt, false when missing), ask_load(file) (the shortcut load's ask line), put(shell)
// (shell.h's put on the account's folder), swap() (the switch to Onln: empty or why not), hold(on) (the pick's line),
// check(zone) (play.h's guard now: empty or its word), reload(zone) and leave(zone) (play.h's asks: their lines),
// swap_back(coop) (the name back: empty or why not) and list() (play.h's list ask: its line).
#pragma once

#include <string>
#include <vector>

#include "game/slot.h" // Saves
#include "online/saves/shell.h"

namespace sbo::online_shell {

class Request {
public:
  template <class G> std::string ask(G &g, int file) {
    std::string why = g.not_title();
    if (why.empty() && !g.account())
      why = "the Steam account is not known yet";
    if (why.empty() && g.saves() != slot::Saves::main && g.saves() != slot::Saves::coop)
      why = std::string("the save name reads ") + slot::saves_name(g.saves());
    if (why.empty() && wanted_)
      why = "a shell is being written";
    if (why.empty() && g.busy())
      why = "a coop saves pass is under way";
    std::string text;
    if (why.empty() && !g.read(text))
      why = std::string(kInput) + " is missing";
    if (why.empty())
      if (const std::string bad = parse(text, data_); !bad.empty())
        why = std::string(kInput) + ": " + bad;
    if (!why.empty())
      return "online shell refused: " + why;
    const std::string asked = g.ask_load(file);
    wanted_ = asked.rfind("shortcut load asked", 0) == 0;
    return "online shell: " + std::to_string(data_.items.size()) + " items read from " + kInput + "; " + asked;
  }
  // "saves online off": a write not done yet dropped, the connect called off (pass() then puts the name back).
  template <class G> std::string off(G &g) {
    wanted_ = connecting_ = false;
    return g.hold(false);
  }
  // Whether the next shortcut load that comes back is the shell's template.
  bool wanted() const { return wanted_; }
  // The template's read came back (save empty: it failed): the shell written, the name switched, the pick held.
  template <class G> std::vector<std::string> written(G &g, const std::string &save) {
    wanted_ = false;
    if (!save.empty())
      template_ = save;
    Done done;
    std::string shell;
    std::string why = save.empty() ? std::string("the template could not be read") : write(save, data_, shell, done);
    if (why.empty())
      why = g.not_title();
    if (why.empty() && !g.account())
      why = "the Steam account is not known yet";
    if (why.empty() && g.busy())
      why = "a coop saves pass is under way";
    if (why.empty())
      why = g.put(shell);
    std::vector<std::string> lines;
    if (why.empty())
      lines.push_back(written_line(done, data_, shell.size()));
    const slot::Saves from = g.saves();
    if (why.empty())
      why = g.swap();
    if (!why.empty()) {
      lines.push_back("online shell refused: " + why);
      return lines;
    }
    from_ = from, connecting_ = true, tried_ = false;
    lines.push_back(std::string("online shell: the save name reads StellarBladeOnln; it goes back to ") +
                    slot::saves_name(from_) + " at the title once the Online flow ends");
    lines.push_back(g.hold(true));
    return lines;
  }

  // "saves online back <zone>": SB's return to the title from the Online map. Its line.
  template <class G> std::string back(G &g, uint64_t zone) {
    if (g.saves() != slot::Saves::online)
      return std::string("online back refused: the save name reads ") + slot::saves_name(g.saves());
    return g.leave(zone);
  }

  // Each worker pass (see the top): its lines, none most passes.
  template <class G> std::vector<std::string> pass(G &g) {
    if (g.saves() != slot::Saves::online || !g.not_title().empty()) {
      if (g.saves() == slot::Saves::online && g.world())
        connecting_ = false; // A save is loaded: the connect is done.
      tried_ = false;
      return {};
    }
    if (connecting_ || wanted_ || tried_)
      return {};
    tried_ = true;
    const bool coop = from_ == slot::Saves::coop;
    if (const std::string why = g.swap_back(coop); !why.empty())
      return {"online home refused: the save name stays StellarBladeOnln: " + why};
    return {std::string("online home: at the title with no Online flow: the save name reads ") +
                (coop ? "StellarBladeCoop" : "StellarBladeSave") + " again",
            g.hold(false), g.list()};
  }

  // "saves online play <zone>": the chosen character's shell written over StellarBladeOnln00.sav from the kept
  // template, then SB's reload asked. Its lines for the log.
  template <class G> std::vector<std::string> play(G &g, uint64_t zone) {
    std::string why;
    if (g.saves() != slot::Saves::online)
      why = std::string("the save name reads ") + slot::saves_name(g.saves());
    if (why.empty() && template_.empty())
      why = "no template was read this game run (the connect's saves online reads it)";
    if (why.empty() && wanted_)
      why = "a shell is being written";
    if (why.empty() && !g.account())
      why = "the Steam account is not known yet";
    if (why.empty() && g.busy())
      why = "a coop saves pass is under way";
    std::string text;
    if (why.empty() && !g.read(text))
      why = std::string(kInput) + " is missing";
    Data data;
    if (why.empty())
      if (const std::string bad = parse(text, data); !bad.empty())
        why = std::string(kInput) + ": " + bad;
    Done done;
    std::string shell;
    if (why.empty())
      why = write(template_, data, shell, done);
    if (why.empty())
      if (const std::string bad = g.check(zone); !bad.empty())
        why = "SB's reload would be refused " + bad + ", nothing was written";
    if (why.empty())
      why = g.put(shell);
    if (!why.empty())
      return {"online play refused: " + why};
    return {written_line(done, data, shell.size()), g.reload(zone)};
  }

private:
  bool wanted_ = false;
  bool connecting_ = false, tried_ = false; // See the top.
  slot::Saves from_ = slot::Saves::main;    // The name before the switch: main or coop.
  Data data_;
  std::string template_; // The last template read back this game run, cleaned (game/shortcut_load.h).
};

} // namespace sbo::online_shell
