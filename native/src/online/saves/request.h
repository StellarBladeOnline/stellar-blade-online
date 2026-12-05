// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// The Online request's sequence on the worker, free of Windows (glue/steam.cpp drives it,
// tests/native/online/saves/request_test.cpp checks it): "saves online <map> <n>" checks the title and reads
// coop-online.txt, then asks the game thread for that shortcut save; when the template comes back the server's data is
// written into it (shell.h), put through the shell's whitelist, the save name switched to Onln and the pick held
// (pick.h). "saves online off" drops a write not done yet and asks the pick's release.
//
// G is the worker's view: not_title() (game/slot.h's not_title() on the worker's reads), account() (the Steam account
// is known), saves() (the save name), busy() (a co-op saves pass under way), read(text) (coop-online.txt, false when
// missing), ask_load(file) (the shortcut load's ask line), put(shell) (shell.h's put on the account's folder),
// swap() (the switch to Onln: empty or why not) and hold(on) (the pick's line).
#pragma once

#include <string>
#include <vector>

#include "game/slot.h" // Saves
#include "online/saves/shell.h"

namespace coop::online_shell {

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
      why = "a co-op saves pass is under way";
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
    Done done;
    std::string shell;
    std::string why = save.empty() ? std::string("the template could not be read") : write(save, data_, shell, done);
    if (why.empty())
      why = g.not_title();
    if (why.empty() && !g.account())
      why = "the Steam account is not known yet";
    if (why.empty() && g.busy())
      why = "a co-op saves pass is under way";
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

private:
  bool wanted_ = false;
  Data data_;
};

} // namespace coop::online_shell
