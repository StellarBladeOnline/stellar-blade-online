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
// only while the client stands in that zone (play.h). No second shortcut load runs in game.
//
// G is the worker's view: not_title() (game/slot.h's not_title() on the worker's reads), account() (the Steam account
// is known), saves() (the save name), busy() (a coop saves pass under way), read(text) (sbo-online.txt, false when
// missing), ask_load(file) (the shortcut load's ask line), put(shell) (shell.h's put on the account's folder),
// swap() (the switch to Onln: empty or why not), hold(on) (the pick's line) and reload(zone) (play.h's ask: its line).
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
  template <class G> std::string off(G &g) {
    wanted_ = false;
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
    if (why.empty())
      why = g.swap();
    if (!why.empty()) {
      lines.push_back("online shell refused: " + why);
      return lines;
    }
    lines.push_back("online shell: the save name reads StellarBladeOnln; leaving Online needs a game restart");
    lines.push_back(g.hold(true));
    return lines;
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
      why = g.put(shell);
    if (!why.empty())
      return {"online play refused: " + why};
    return {written_line(done, data, shell.size()), g.reload(zone)};
  }

private:
  bool wanted_ = false;
  Data data_;
  std::string template_; // The last template read back this game run, cleaned (game/shortcut_load.h).
};

} // namespace sbo::online_shell
