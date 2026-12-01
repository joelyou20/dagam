"use strict";
globalThis.TownCardTests = (() => {
  let checks = 0;
  const seen = new Set();
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  function assert(value, message) {
    if (!value) throw Error(message);
    checks++;
  }
  function fresh() {
    const g = hexNewGame(Hex.starter, Hex.starter, 67, { context: { alchemy: true } });
    Object.assign(g, {
      turn: 5,
      phase: "pre",
      active: 0,
      winner: null,
      choice: null,
      stack: [],
      tasks: [],
      attacks: [],
    });
    for (const p of g.players)
      Object.assign(p, {
        hand: [],
        deck: [],
        discard: [],
        exile: [],
        board: Array(6).fill(null),
        artifacts: [null, null],
        turns: 3,
        losses: 0,
      });
    return g;
  }
  function card(g, n, owner = 0) {
    seen.add(n);
    return { id: id(n), uid: "town-" + ++g.serial, owner, originalOwner: owner, spent: {} };
  }
  function unit(g, n, owner = 0, slot = 0) {
    const c = card(g, n, owner),
      d = HEX_CARD[c.id];
    Object.assign(c, {
      slot,
      hp: d.hp,
      maxHp: d.hp,
      shield: 0,
      mods: [],
      attackBonus: 0,
      playedTurn: 0,
      playedOwnerTurn: 0,
    });
    g.players[owner].board[slot] = c;
    hexRefresh(g);
    return c;
  }
  function settle(g) {
    for (let i = 0; i < 300 && g.winner === null; i++) {
      if (g.choice) hexChoose(g, g.choice.player, 0);
      else if (g.stack.length) hexPass(g, g.stack.at(-1).priority);
      else if (g.tasks.length) hexPump(g);
      else return;
    }
    if (g.winner === null) throw Error("Town effects did not settle");
  }
  function spell(g, n, target, owner = 0) {
    const c = card(g, n, owner);
    hexExecuteTask(g, { kind: "play", owner, card: c, option: { target: target?.uid } });
    return c;
  }
  function artifact(g, n, owner = 0, slot = 0) {
    const c = card(g, n, owner);
    hexExecuteTask(g, { kind: "play", owner, card: c, option: { slot } });
    return c;
  }
  function equip(g, n, c) {
    const tool = card(g, n, c.owner);
    hexExecuteTask(g, { kind: "play", owner: c.owner, card: tool, option: { target: c.uid } });
    return tool;
  }
  function activate(g, predicate) {
    const i = hexActiveOptions(g, g.active).findIndex(predicate);
    assert(i >= 0, "Requested activation is available");
    assert(hexActivate(g, g.active, i), "Activation succeeds");
  }
  function regressions() {
    assert(
      Hex.dispatch({ op: "catalog" }).cards.length === 79,
      "All seventy-nine cards are installed",
    );
    {
      const g = fresh(),
        cat = unit(g, 36),
        enemy = unit(g, 36, 1),
        can = artifact(g, 31),
        fly = card(g, 32),
        book = card(g, 33);
      g.players[0].discard.push(fly, book);
      const recycles = hexActiveOptions(g, 0).filter((o) => o.task?.op === "recycle");
      assert(
        recycles.every((o) => o.label.startsWith("Recycle") && o.task.cardUid === fly.uid),
        "Recycle choices belong to their discard source",
      );
      activate(g, (o) => o.task?.op === "recycle" && o.task.slot === 1);
      settle(g);
      assert(
        hexStats(g, cat).attack === 4 && hexStats(g, enemy).attack === 3,
        "Alley Cat grows only when its own controller recycles",
      );
      assert(
        hexActiveOptions(g, 0).some(
          (o) => o.task?.source === can.uid && o.label.startsWith("Garbage Can"),
        ),
        "Garbage Can remains available after recycling a Black Fly",
      );
      activate(g, (o) => o.task?.op === "garbageStart" && o.task.target === fly.uid);
      settle(g);
      assert(
        g.players[0].exile.some((c) => c.uid === fly.uid),
        "Sacrificing a recycled Black Fly removes it from the game",
      );
      assert(
        g.players[0].hand.some((c) => c.uid === book.uid),
        "Garbage Can recovers the other discarded card",
      );
      assert(g.players[0].losses === 0, "Expendable recycled sacrifices add no Loss");
    }
    {
      const g = fresh(),
        tom = unit(g, 37);
      tom.playedTurn = g.turn;
      hexEntry(g, tom);
      assert(!hexReady(g, tom), "A lone Tomcat has no Sprint");
      unit(g, 36, 0, 1);
      hexEntry(g, tom);
      assert(hexReady(g, tom), "Tomcat gains Sprint with another friendly Cat");
      const lynx = card(g, 38, 1);
      g.players[1].hand.push(lynx);
      g.phase = "combat";
      hexQueueEvent(g, { kind: "combatStart", actor: 0 });
      assert(
        hexSpecialOptions(g, 1, lynx).some((o) => o.slot === 0),
        "Lynx can Ambush before opposing attacks are declared",
      );
    }
    {
      const g = fresh(),
        ocelot = unit(g, 39),
        found = card(g, 47),
        other = card(g, 1);
      g.players[0].deck = [found, other];
      hexEntry(g, ocelot);
      assert(
        g.choice?.options.every((o) => o.task.target === found.uid),
        "Ocelot searches only Cat units",
      );
      settle(g);
      assert(
        hexFind(g, found.uid)?.owner === 0 && !g.players[0].deck.some((c) => c.uid === found.uid),
        "Ocelot puts the selected Cat onto a friendly empty slot",
      );
      assert(!hexHasType(found, "Summon"), "A searched card is not a Summon");
    }
    {
      const g = fresh(),
        cat = unit(g, 37),
        tree = artifact(g, 40);
      assert(tree.itemStacks.scratch === 3, "Cat Tree enters with three Scratch stacks");
      spell(g, 1, cat, 1);
      assert(
        g.choice?.player === 0 && g.choice.options.some((o) => o.task?.op === "scratch"),
        "Cat Tree offers its controller a protection choice",
      );
      settle(g);
      assert(
        cat.hp === 3 && tree.itemStacks.scratch === 2,
        "Consuming Scratch ignores the entire enemy Spell",
      );
      spell(g, 1, cat, 1);
      hexChoose(g, 0, g.choice.options.length - 1);
      settle(g);
      assert(
        cat.hp === 2 && tree.itemStacks.scratch === 2,
        "Declining protection preserves Scratch and resolves the Spell",
      );
      const snapshot = JSON.parse(JSON.stringify(g));
      assert(
        snapshot.players[0].artifacts[0].itemStacks.scratch === 2,
        "Scratch state is serializable",
      );
    }
    {
      const g = fresh(),
        cat = unit(g, 37),
        tree = artifact(g, 40);
      spell(g, 1, cat, 1);
      const restored = JSON.parse(JSON.stringify(g));
      settle(restored);
      assert(
        restored.players[0].board[0].hp === 3 &&
          restored.players[0].artifacts[0].itemStacks.scratch === 2,
        "A saved pending Cat Tree decision resolves without closures or lost state",
      );
      assert(
        tree.itemStacks.scratch === 3,
        "Resolving the restored choice does not mutate its original snapshot",
      );
    }
    {
      const g = fresh(),
        cat = unit(g, 37);
      spell(g, 41, cat);
      settle(g);
      assert(
        hexStats(g, cat).attack === 4 && hexReady(g, cat),
        "Catnip doubles Attack without stunning the current attack",
      );
      hexExecuteTask(g, { kind: "endTurn", owner: 0 });
      settle(g);
      assert(cat.stunUntil >= 6, "Catnip applies its delayed Stun after the turn");
      g.turn = 7;
      g.active = 0;
      g.phase = "combat";
      assert(
        hexStats(g, cat).attack === 2 && !hexReady(g, cat),
        "Catnip expires and Stun blocks the next eligible attack",
      );
    }
    {
      const g = fresh(),
        mosquito = unit(g, 42),
        victim = unit(g, 8, 1),
        wounded = unit(g, 8, 0, 1);
      wounded.hp = 1;
      hexDamage(g, [{ source: { ...mosquito }, target: victim.uid, amount: 2, combat: true }]);
      const i = g.choice.options.findIndex((o) => o.task.target === wounded.uid);
      assert(i >= 0, "Mosquito combat damage offers a heal target");
      hexChoose(g, 0, i);
      settle(g);
      assert(wounded.hp === 3, "Mosquito heals the amount of combat HP damage actually dealt");
      const dragonfly = unit(g, 43, 0, 2);
      dragonfly.playedTurn = g.turn;
      hexEntry(g, dragonfly);
      g.phase = "combat";
      assert(hexReady(g, dragonfly), "Dragonfly has Sprint");
      hexExecuteTask(g, { kind: "endTurn", owner: 0 });
      settle(g);
      assert(
        !hexFind(g, dragonfly.uid) && g.players[0].losses === 1,
        "Doomed Dragonfly is sacrificed at end of turn",
      );
    }
    {
      const g = fresh(),
        tomb = artifact(g, 44);
      g.players[0].deck = [card(g, 1)];
      for (let i = 0; i < 3; i++) {
        const c = unit(g, 32);
        c.hp = 0;
        for (const dead of hexDeaths(g)) hexDeathTriggers(g, dead);
        settle(g);
      }
      assert(
        tomb.itemStacks.rip === 3 && g.players[0].losses === 0,
        "Tombstone counts friendly deaths including Expendable units",
      );
      activate(g, (o) => o.task?.op === "tombstone");
      settle(g);
      assert(
        tomb.itemStacks.rip === 0 && g.players[0].hand.length === 1,
        "Tombstone consumes exactly three RIP to draw",
      );
    }
    {
      const g = fresh();
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 45), option: {} });
      const mine = unit(g, 32),
        enemy = unit(g, 37, 1);
      mine.hp = 0;
      enemy.hp = 0;
      hexDeaths(g);
      assert(
        g.players.every((p) => !p.discard.length) && g.players.every((p) => p.exile.length === 1),
        "Empty Grave removes deaths for both players",
      );
      spell(g, 33);
      settle(g);
      assert(!g.players[0].discard.length, "Empty Grave also removes resolved Spells");
      hexExecuteTask(g, { kind: "play", owner: 1, card: card(g, 16, 1), option: {} });
      assert(
        g.players[0].exile.some((c) => c.id === id(45)),
        "Replacing Empty Grave removes the old Battlefield instead of discarding it",
      );
    }
    {
      const g = fresh(),
        bearer = unit(g, 37),
        victim = unit(g, 32, 1),
        insect = card(g, 19);
      g.players[0].discard.push(insect);
      const tool = equip(g, 46, bearer);
      hexDamage(g, [{ source: { ...bearer }, target: victim.uid, amount: 3, combat: true }]);
      settle(g);
      assert(
        g.players[0].hand.some((c) => c.uid === insect.uid),
        "Shovel recovers an Insect after the bearer destroys an enemy",
      );
      assert(
        !gear(bearer).some((c) => c.uid === tool.uid) &&
          g.players[0].exile.some((c) => c.uid === tool.uid),
        "Shovel removes itself after triggering",
      );
    }
    {
      const g = fresh(),
        fish = unit(g, 47);
      hexEntry(g, fish);
      assert(
        hexStats(g, fish).attack === 1 && fish.shield === 0,
        "Catfish does not qualify from itself",
      );
      unit(g, 37, 0, 1);
      unit(g, 5, 0, 2);
      hexEntry(g, fish);
      assert(
        hexStats(g, fish).attack === 3 && fish.shield === 2,
        "Other friendly Cat and Fish grant Catfish's separate bonuses",
      );
      const pole = equip(g, 48, fish),
        enemy = unit(g, 5, 1);
      hexExecuteTask(g, { kind: "attackTrigger", owner: 0, attacker: fish.uid, target: enemy.uid });
      assert(
        g.choice?.options.some((o) => o.task?.visualSource?.uid === pole.uid),
        "Fishing Pole offers a Fish return when the geared unit attacks",
      );
      const index = g.choice.options.findIndex((o) => o.task?.target === enemy.uid);
      hexChoose(g, 0, index);
      settle(g);
      assert(
        g.players[1].hand.some((c) => c.uid === enemy.uid),
        "Fishing Pole returns Fish to its original owner",
      );
    }
    {
      const g = fresh(),
        c = unit(g, 37);
      equip(g, 49, c);
      assert(hexWardRemaining(c) === 1, "Wooden Stool grants Ward 1");
      spell(g, 1, c, 1);
      settle(g);
      hexRefresh(g);
      assert(
        c.hp === 3 && hexWardRemaining(c) === 0,
        "Ward blocks once and does not refresh during recalculation",
      );
      spell(g, 1, c, 1);
      settle(g);
      assert(c.hp === 2, "A later hostile effect is not blocked by spent Ward");
    }
    {
      const g = fresh();
      for (const [owner, player] of g.players.entries()) {
        player.hand = [card(g, 1, owner), card(g, 2, owner)];
        player.deck = Array.from({ length: 6 }, () => card(g, 1, owner));
      }
      spell(g, 50);
      settle(g);
      assert(
        g.players.every((p) => p.hand.length === 5 && p.deck.length === 1),
        "Wagon Wheel replaces both hands with five fresh cards",
      );
    }
    {
      const g = fresh(),
        front = unit(g, 8),
        back = unit(g, 8, 0, 3);
      equip(g, 51, front);
      hexDamage(g, [{ source: card(g, 1, 1), target: front.uid, amount: 5 }]);
      settle(g);
      assert(
        front.hp === 4 && back.hp === 4,
        "Saddle splits odd damage evenly, rounding each half down",
      );
      spell(g, 52, front);
      settle(g);
      assert(front.shield === 1, "Brick grants Shield 1");
    }
    {
      const g = fresh(),
        c = unit(g, 8);
      c.hp = 1;
      artifact(g, 54);
      spell(g, 53, c);
      settle(g);
      spell(g, 53, c);
      settle(g);
      assert(
        c.itemStacks.hearty === 2 && c.shield === 3 && c.hp === 4,
        "Turnip grows Hearty and Shield; Turnip Seeds heals according to each new total",
      );
      artifact(g, 56, 0, 1);
      const before = c.itemStacks.hearty;
      spell(g, 52, c);
      settle(g);
      assert(
        c.itemStacks.hearty === before + 1 && c.hp === 6,
        "Melon Seeds increases an existing unit stack and triggers its Hearty healing",
      );
      const alone = unit(g, 37, 0, 1);
      spell(g, 55, alone);
      settle(g);
      const count = g.townSpells.count;
      assert(
        hexStats(g, alone).attack === 2 + count,
        "Melon counts all Spells played this turn, including itself",
      );
      unit(g, 37, 0, 4);
      assert(
        hexStats(g, alone).attack === 2,
        "Stalwart turns off when another friendly unit enters the lane",
      );
    }
    {
      const g = fresh(),
        crate = unit(g, 13),
        enemy = unit(g, 8, 1);
      equip(g, 15, crate);
      g.phase = "combat";
      assert(
        hexStats(g, crate).attack === 2 && !hexReady(g, crate),
        "Inanimate forbids attacking even when Attack is increased",
      );
      hexDamage(g, [{ source: { ...crate }, target: enemy.uid, amount: 2, combat: true }]);
      assert(enemy.hp === 4, "Inanimate does not remove retaliation damage");
      for (const n of [4, 7, 8]) {
        const c = unit(g, n, 0, 1);
        assert(!hexReady(g, c), "Printed Inanimate units cannot attack");
      }
    }
    assert(
      Array.from({ length: 20 }, (_, i) => i + 37).every((n) => seen.has(n)),
      "Every new town card appears in behavioural tests",
    );
    return { checks, cards: [...seen].sort((a, b) => a - b) };
  }
  const gear = (c) => HexItemExpansion.gear(c);
  function displayFixture() {
    const g = fresh();
    unit(g, 18);
    unit(g, 42, 0, 1);
    unit(g, 8, 1);
    artifact(g, 31);
    const tomb = artifact(g, 44, 0, 1);
    tomb.itemStacks = { rip: 3 };
    g.players[0].hand = [card(g, 38), card(g, 53), card(g, 55)];
    g.players[0].discard = [card(g, 32), card(g, 27), card(g, 5), card(g, 33)];
    g.players[0].deck = Array.from({ length: 5 }, () => card(g, 1));
    g.tasks = [];
    g.stack = [];
    g.choice = null;
    Hex.dispatch({ op: "load", game: g });
    return "ok";
  }
  function match(seed) {
    const deck = [37, 38, 39, 40, 41, 47, 49, 51, 53, 55].flatMap((n) => [id(n), id(n)]);
    const enemy = [42, 43, 44, 45, 46, 48, 50, 52, 54, 56].flatMap((n) => [id(n), id(n)]);
    const g = hexNewGame(deck, enemy, seed, {
      interactiveCoin: true,
      context: { alchemy: true, opponentAI: "ascended" },
    });
    Hex.dispatch({ op: "load", game: g });
    hexCallCoin(g, "heads");
    hexChooseFirst(g, g.coin.winner);
    hexKeep(g);
    const played = new Set();
    for (let step = 0; step < 1800 && g.winner === null; step++) {
      for (const player of g.players)
        for (const card of [
          ...player.board,
          ...player.artifacts,
          ...player.discard,
          ...(player.exile || []),
        ].filter(Boolean))
          played.add(card.id);
      const side = g.choice?.player ?? g.stack.at(-1)?.priority ?? g.active;
      if (!hexAscendedStep(g, side)) throw Error("Expansion AI stalled in " + g.phase);
    }
    assert(g.winner !== null, "Expansion match reaches a result");
    return { seed, winner: g.winner, turn: g.turn, cards: [...played].sort() };
  }
  return { regressions, displayFixture, match };
})();
