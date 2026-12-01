"use strict";
globalThis.ItemExpansionTests = (() => {
  let checks = 0;
  const seen = new Set();
  const id = (n) => "IT-" + String(n).padStart(3, "0");
  function assert(value, label) {
    if (!value) throw Error(label);
    checks++;
  }
  function card(g, n, p = 0) {
    seen.add(n);
    return { id: id(n), uid: "expansion-" + ++g.serial, owner: p, originalOwner: p, spent: {} };
  }
  function fresh() {
    const g = hexNewGame(Hex.starter, Hex.starter, 42, { context: { alchemy: true } });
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
  function unit(g, n, p = 0, slot = 0) {
    const c = card(g, n, p),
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
    g.players[p].board[slot] = c;
    hexRefresh(g);
    return c;
  }
  function settle(g) {
    for (let i = 0; i < 200 && g.winner === null; i++) {
      if (g.choice) hexChoose(g, g.choice.player, 0);
      else if (g.stack.length) hexPass(g, g.stack.at(-1).priority);
      else if (g.tasks.length) hexPump(g);
      else return;
    }
    if (g.winner === null) throw Error("Expansion effects did not settle");
  }
  function choose(g, uid) {
    const index = g.choice.options.findIndex((o) => o.task.target === uid);
    assert(index >= 0, "Requested card is a valid choice");
    hexChoose(g, g.choice.player, index);
    settle(g);
  }
  function spell(g, n, target, p = 0) {
    const c = card(g, n, p);
    hexExecuteTask(g, { kind: "play", owner: p, card: c, option: { target: target?.uid } });
    settle(g);
    return c;
  }
  function activate(g, p, predicate) {
    const index = hexActiveOptions(g, p).findIndex(predicate);
    assert(index >= 0, "Ability is available");
    assert(hexActivate(g, p, index), "Ability activation succeeds");
  }
  function equip(g, n, bearer) {
    const c = card(g, n, bearer.owner);
    hexExecuteTask(g, {
      kind: "play",
      owner: bearer.owner,
      card: c,
      option: { target: bearer.uid },
    });
    return c;
  }
  function regressions() {
    assert(
      Hex.dispatch({ op: "catalog" }).cards.length === 56,
      "Expanded catalog contains 56 cards",
    );
    {
      const g = fresh();
      g.players[0].artifacts[0] = card(g, 22);
      const insect = unit(g, 32);
      hexEntry(g, insect);
      assert(insect.shield === 1, "Log shields a newly played Insect");
      const enemy = unit(g, 28, 1);
      hexEntry(g, enemy);
      assert(enemy.shield === 0, "Log does not shield opposing Insects");
      g.players[0].artifacts[1] = card(g, 22);
      const another = unit(g, 19, 0, 1);
      g.players[0].deck = [card(g, 1)];
      hexEntry(g, another);
      settle(g);
      assert(another.shield === 2, "Multiple friendly Logs each grant one Shield");
      assert(insect.shield === 1, "A new Log does not refresh existing Shield");
    }
    {
      const g = fresh(),
        enemy = unit(g, 8, 1),
        spider = unit(g, 23);
      enemy.shield = 50;
      hexEntry(g, spider);
      assert(
        g.choice.options.some((o) => o.task.target === spider.uid),
        "Destroy 1 can target any unit",
      );
      choose(g, enemy.uid);
      assert(
        !hexFind(g, enemy.uid) && g.players[1].discard.some((c) => c.uid === enemy.uid),
        "Wolf Spider destroys through Shield",
      );
      assert(g.players[1].losses === 0, "Destroy 1 does not add a Loss");
    }
    {
      const g = fresh(),
        occupied = unit(g, 8),
        tarantula = card(g, 24);
      assert(
        hexPlayOptions(g, 0, tarantula).every((o) => o.slot !== 0 && o.slot !== 3),
        "Large requires an entirely empty lane",
      );
      const large = unit(g, 24, 0, 1),
        small = card(g, 26);
      assert(
        hexPlayOptions(g, 0, small).every((o) => o.slot !== 4),
        "Another unit cannot enter a Large unit's lane",
      );
      assert(
        !hexSwap(g, 0, 0, 4) && hexFind(g, occupied.uid).slot === 0,
        "Movement cannot fill a reserved Large lane",
      );
      hexExecuteTask(g, { kind: "play", owner: 0, card: small, option: { slot: 4 } });
      assert(
        !g.players[0].board[4] && g.players[0].hand.some((c) => c.uid === small.uid),
        "Resolution rechecks Large restrictions",
      );
      assert(hexStats(g, large).attack === 6 && large.hp === 6, "Tarantula has its authored stats");
      const spiderling = unit(g, 26, 1, 2);
      hexEntry(g, spiderling);
      assert(
        spiderling.hp === 1 && hexStats(g, spiderling).attack === 3 && !g.choice,
        "Spiderling is a vanilla 3/1",
      );
    }
    {
      const g = fresh(),
        web = unit(g, 25, 0, 1);
      unit(g, 8, 0, 0);
      unit(g, 8, 0, 2);
      unit(g, 9, 0, 4);
      const enemy = unit(g, 5, 1, 1),
        other = unit(g, 5, 1, 0),
        aerial = unit(g, 21, 1, 4);
      assert(
        hexLegalTargets(g, enemy).every((c) => c.slot % 3 === 1),
        "Orb Weaver restricts enemy attacks in its lane",
      );
      assert(
        hexLegalTargets(g, aerial).every((c) => c.slot % 3 === 1),
        "The web also restricts Aerial attacks",
      );
      assert(
        hexLegalTargets(g, other).some((c) => c.slot % 3 !== 0),
        "Other enemy lanes remain unrestricted",
      );
      g.players[0].board[1] = null;
      assert(
        hexLegalTargets(g, enemy).some((c) => c.slot % 3 !== 1),
        "The lane restriction ends when Orb Weaver leaves",
      );
      assert(web.hp === 5, "Orb Weaver has five HP");
    }
    {
      const g = fresh(),
        enemy = unit(g, 24, 1);
      unit(g, 9);
      spell(g, 27, enemy);
      assert(hexStats(g, enemy).attack === 3, "Maggot gives -3 Attack");
      g.turn++;
      assert(hexStats(g, enemy).attack === 6, "Maggot expires at end of turn");
      const recycled = g.players[0].discard.find((c) => c.id === id(27));
      activate(g, 0, (o) => o.task.op === "recycle" && o.task.target === enemy.uid);
      settle(g);
      assert(
        g.players[0].exile.some((c) => c.uid === recycled.uid) &&
          !g.players[0].discard.some((c) => c.uid === recycled.uid),
        "A recycled Maggot is removed after resolving",
      );
    }
    {
      const g = fresh(),
        ladybug = unit(g, 28);
      g.players[0].artifacts[0] = card(g, 22);
      const can = card(g, 31, 1);
      g.players[1].artifacts[0] = can;
      hexDamage(g, [{ target: ladybug.uid, amount: 3 }]);
      choose(g, can.uid);
      assert(
        !g.players[1].artifacts[0] && g.players[1].discard.some((c) => c.uid === can.uid),
        "Ladybug's death destroys the selected Trinket",
      );
      assert(
        g.players[0].artifacts[0] && g.players[0].losses === 1,
        "The unselected Trinket survives; Ladybug counts as a Loss",
      );
    }
    {
      const g = fresh(),
        gull = unit(g, 29),
        fish = card(g, 5),
        enemyFish = card(g, 6, 1);
      g.players[0].discard = [fish, card(g, 26)];
      g.players[1].discard = [enemyFish];
      hexEntry(g, gull);
      assert(
        g.choice.options.some((o) => o.label === "Skip") &&
          !g.choice.options.some((o) => o.task.target === enemyFish.uid),
        "Seagull's Fish payment is optional and friendly only",
      );
      choose(g, fish.uid);
      assert(
        hexStats(g, gull).attack === 3 && g.players[0].exile.some((c) => c.uid === fish.uid),
        "Seagull gains +2 Attack after removing a Fish",
      );
      assert(g.players[1].discard.length === 1, "Enemy discard is untouched");
      const h = fresh(),
        skipped = unit(h, 29);
      h.players[0].discard = [card(h, 5)];
      hexEntry(h, skipped);
      hexChoose(
        h,
        0,
        h.choice.options.findIndex((o) => o.label === "Skip"),
      );
      settle(h);
      assert(
        hexStats(h, skipped).attack === 1 && h.players[0].discard.length === 1,
        "Skipping the payment grants no bonus",
      );
    }
    {
      const g = fresh();
      g.field = card(g, 30);
      const top = card(g, 1),
        drawn = card(g, 33),
        last = card(g, 2);
      g.players[0].deck = [top, drawn, last];
      g.players[1].deck = [card(g, 1, 1), card(g, 2, 1)];
      hexExecuteTask(g, { kind: "draw", owner: 0 });
      assert(
        g.players[0].discard[0].uid === top.uid && g.players[0].hand[0].uid === drawn.uid,
        "Trash mills before its controller's phase draw",
      );
      hexDraw(g, 0);
      assert(
        g.players[0].hand[1].uid === last.uid && g.players[0].discard.length === 1,
        "Drawing outside the draw phase does not mill",
      );
      hexExecuteTask(g, { kind: "draw", owner: 1 });
      assert(
        g.players[1].discard.length === 1 && g.players[1].hand.length === 1,
        "Trash mills before drawing for both players",
      );
    }
    {
      const g = fresh(),
        fly = unit(g, 32),
        can = card(g, 31),
        book = card(g, 33);
      g.players[0].artifacts[0] = can;
      g.players[0].discard = [book];
      activate(g, 0, (o) => o.task.op === "garbageStart" && o.task.target === fly.uid);
      choose(g, book.uid);
      assert(
        g.players[0].hand.some((c) => c.uid === book.uid) &&
          g.players[0].discard.some((c) => c.uid === fly.uid),
        "Garbage Can sacrifices first, then recovers a card",
      );
      assert(g.players[0].losses === 0, "Expendable sacrifices do not add a Loss");
      assert(
        !hexActiveOptions(g, 0).some((o) => o.task.op === "garbageStart"),
        "Garbage Can cannot activate twice on the same turn",
      );
      unit(g, 9, 0, 1);
      g.phase = "post";
      assert(
        !hexActiveOptions(g, 0).some((o) => o.task.op === "garbageStart"),
        "Post-combat shares the same once-per-turn allowance",
      );
      const saved = JSON.parse(JSON.stringify(g));
      assert(
        !hexActiveOptions(saved, 0).some((o) => o.task.op === "garbageStart"),
        "The spent allowance survives a save/load",
      );
      g.turn += 2;
      g.phase = "pre";
      assert(
        hexActiveOptions(g, 0).some((o) => o.task.op === "garbageStart"),
        "The allowance resets on the next turn",
      );
    }
    {
      const g = fresh(),
        fly = unit(g, 32);
      unit(g, 9, 0, 1);
      hexDamage(g, [{ target: fly.uid, amount: 1 }]);
      settle(g);
      assert(
        g.players[0].losses === 0 && g.players[0].discard.some((c) => c.uid === fly.uid),
        "A normal Black Fly death discards it without a Loss",
      );
      activate(
        g,
        0,
        (o) => o.task.op === "recycle" && o.task.cardUid === fly.uid && o.task.slot === 3,
      );
      settle(g);
      assert(
        g.players[0].board[3]?.uid === fly.uid && fly.itemRecycled,
        "A recycled unit remains on the board",
      );
      hexDamage(g, [{ target: fly.uid, amount: 10 }]);
      assert(
        g.players[0].exile.some((c) => c.uid === fly.uid) &&
          !g.players[0].discard.some((c) => c.uid === fly.uid) &&
          g.players[0].losses === 0,
        "Recycled Black Fly is removed on death without a Loss",
      );
    }
    {
      const g = fresh(),
        target = unit(g, 9);
      target.hp = 1;
      g.players[0].artifacts[0] = card(g, 10);
      g.players[0].deck = [card(g, 1), card(g, 2), card(g, 4)];
      spell(g, 33);
      assert(
        g.players[0].hand.length === 2 && g.players[0].deck.length === 1,
        "Book draws exactly two cards",
      );
      assert(target.hp === 2, "Both Book draws trigger existing seed Trinkets");
    }
    {
      const g = fresh(),
        bearer = unit(g, 5),
        pack = equip(g, 34, bearer),
        one = equip(g, 15, bearer),
        two = equip(g, 15, bearer);
      assert(
        HexItemExpansion.gear(bearer).length === 3 && hexStats(g, bearer).attack === 5,
        "Backpack supports two extra Gear cards and both stat bonuses",
      );
      hexBuff(g, bearer, -3);
      assert(
        hexStats(g, bearer).attack === 2,
        "Maggot penalties reduce the combined Gear total before clamping",
      );
      hexBuff(g, bearer, -3);
      assert(
        hexStats(g, bearer).attack === 0,
        "Multiple penalties cannot be bypassed by extra Gear",
      );
      const options = hexPlayOptions(g, 0, card(g, 15));
      assert(
        options.length === 2 && options.every((o) => o.gearReplace && o.gearReplace !== pack.uid),
        "A full Backpack offers valid replacements without overfilling capacity",
      );
      hexDamage(g, [{ target: bearer.uid, amount: 10 }]);
      for (const c of [pack, one, two])
        assert(
          g.players[0].discard.filter((d) => d.uid === c.uid).length === 1,
          "Every attached Gear goes to discard exactly once",
        );
    }
    {
      const g = fresh(),
        target = unit(g, 6);
      spell(g, 35, target);
      assert(
        hexStats(g, target).attack === 5 && target.hp === 2 && hexStats(g, target).maxHp === 2,
        "Ale applies +2 Attack and -1 HP",
      );
      g.turn++;
      hexRefresh(g);
      assert(
        hexStats(g, target).attack === 3 && hexStats(g, target).maxHp === 3 && target.hp === 3,
        "Ale expires at end of turn and restores temporary HP",
      );
      const fragile = unit(g, 26, 1);
      spell(g, 35, fragile);
      assert(
        !hexFind(g, fragile.uid) && g.players[1].losses === 1,
        "Ale's HP reduction can destroy a one-HP unit",
      );
    }
    {
      const g = fresh(),
        first = unit(g, 37);
      first.playedTurn = g.turn;
      unit(g, 36, 1);
      hexEntry(g, first);
      assert(!hexReady(g, first), "An opposing Cat does not grant Sprint");
      const second = unit(g, 37, 0, 1);
      second.playedTurn = g.turn;
      hexEntry(g, second);
      assert(hexReady(g, second), "Another friendly Cat grants Sprint on play");
      assert(!hexReady(g, first), "Cat entry does not retroactively grant Sprint to existing Cats");
    }
    {
      const g = fresh();
      const cat = unit(g, 36);
      assert(hexStats(g, cat).attack === 3, "Alley Cat starts with its printed Attack");
    }
    assert(
      Array.from({ length: 15 }, (_, i) => i + 22).every((n) => seen.has(n)),
      "Every new card is represented",
    );
    return { checks, cards: [...seen].filter((n) => n >= 22).sort((a, b) => a - b) };
  }
  function match(seed) {
    const deck = [15, 22, 23, 24, 25, 27, 28, 29, 31, 34].flatMap((n) => [id(n), id(n)]);
    const enemy = [15, 22, 26, 27, 28, 30, 32, 33, 35, 36].flatMap((n) => [id(n), id(n)]);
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
  return { regressions, match };
})();
