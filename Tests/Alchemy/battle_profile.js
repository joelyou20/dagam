"use strict";
globalThis.AlchemyBattleTests = (() => {
  let checks = 0;
  const assert = (value, message) => {
    if (!value) throw Error(message);
    checks++;
  };
  const id = (n) => "FD-" + String(n).padStart(3, "0");
  function fresh() {
    const g = hexNewGame(Hex.starter, Hex.starter, 42, { context: { alchemy: true } });
    Object.assign(g, {
      turn: 5,
      phase: "pre",
      active: 0,
      tasks: [],
      stack: [],
      choice: null,
      attacks: [],
      winner: null,
    });
    for (const p of g.players)
      Object.assign(p, {
        hand: [],
        deck: [],
        board: Array(6).fill(null),
        artifacts: [null, null],
        discard: [],
        losses: 0,
        turns: 3,
      });
    return g;
  }
  function card(g, n, p = 0) {
    return { id: id(n), owner: p, originalOwner: p, uid: "new-" + ++g.serial, spent: {} };
  }
  function unit(g, n, p = 0, slot = 0) {
    const c = card(g, n, p),
      d = hexDef(c);
    Object.assign(c, {
      slot,
      hp: d.hp,
      maxHp: d.hp,
      shield: 0,
      mods: [],
      playedTurn: 0,
      playedOwnerTurn: 0,
    });
    g.players[p].board[slot] = c;
    return c;
  }
  function settle(g) {
    for (let i = 0; i < 100 && (g.choice || g.tasks.length || g.stack.length); i++) {
      if (g.choice) hexChoose(g, g.choice.player, 0);
      else if (g.stack.length) hexPass(g, g.stack.at(-1).priority);
      else hexPump(g);
    }
    assert(!g.choice && !g.tasks.length && !g.stack.length, "Effects settle");
  }
  function spell(g, n, target) {
    const c = card(g, n);
    g.players[0].hand.push(c);
    const options = hexPlayOptions(g, 0, c);
    const index = options.findIndex((o) => o.target === target.uid);
    assert(index >= 0, "Spell has clickable target: " + n);
    assert(hexPlay(g, 0, c.uid, index), "Spell can be played: " + n);
    settle(g);
    assert(g.players[0].discard.includes(c), "Played spell is discarded");
  }
  function regressions() {
    const catalogue = Hex.dispatch({ op: "catalog" });
    assert(catalogue.cards.length === 12, "Focused roster");
    assert(
      catalogue.cards.every((c) => HexAlchemy.ids.includes(c.id)),
      "No archived cards",
    );
    {
      const g = fresh(),
        c = card(g, 28);
      g.players[0].hand.push(c);
      assert(hexPlay(g, 0, c.uid, 0), "Play Living Boulder");
      settle(g);
      assert(c.hp === 8 && hexStats(g, c).attack === 0, "Boulder stats");
    }
    {
      const g = fresh(),
        c = unit(g, 32),
        other = unit(g, 33, 0, 1),
        enemy = unit(g, 33, 1);
      hexEntry(g, enemy);
      assert(hexStats(g, c).attack === 3, "Enemy Plants do not buff Attendent");
      hexEntry(g, other);
      assert(
        hexStats(g, c).attack === 4 && hexStats(g, c).maxHp === 4,
        "Friendly Plant buffs Attendent",
      );
      assert(c.hp === 4, "Gained HP is usable");
    }
    {
      const g = fresh(),
        c = unit(g, 43);
      hexEntry(g, c);
      assert(c.shield === 1 && hexWardRemaining(c) === 1, "Entry grants Shield and Ward");
      g.players[0].board[0] = null;
      c.owner = 1;
      c.slot = 0;
      g.players[1].board[0] = c;
      spell(g, 27, c);
      assert(!c.stoneUntil && hexWardRemaining(c) === 0, "Ward cancels enemy spell once");
    }
    {
      const g = fresh(),
        c = unit(g, 28, 1);
      spell(g, 27, c);
      assert(c.stunUntil >= g.turn + 2, "Stone stuns for two turns");
      hexDamage(g, [{ target: c.uid, amount: 4 }]);
      assert(c.hp === 6, "Stone halves incoming damage");
      g.turn = c.stoneUntil + 1;
      hexDamage(g, [{ target: c.uid, amount: 2 }]);
      assert(c.hp === 4, "Stone protection expires");
    }
    {
      const g = fresh(),
        c = unit(g, 28);
      c.hp = 3;
      spell(g, 36, c);
      assert(c.hp === 5, "Harvest heals two");
      spell(g, 49, c);
      assert(c.shield === 2, "Preserve grants two Shield");
    }
    {
      const g = fresh(),
        c = card(g, 33);
      c.stoneUntil = 99;
      g.players[0].discard.push(c);
      spell(g, 40, c);
      assert(
        g.players[0].hand.includes(c) && !c.stoneUntil,
        "Unearth resets and recovers exact card",
      );
    }
    {
      const g = fresh(),
        c = unit(g, 47),
        top = card(g, 28),
        bottom = card(g, 33);
      g.players[0].deck = [top, bottom];
      hexEntry(g, c);
      assert(g.choice?.options.length === 2, "Tox offers top or bottom");
      hexChoose(g, 0, 1);
      settle(g);
      assert(g.players[0].deck[1] === top, "Tox can put top card on bottom");
    }
    {
      const g = fresh(),
        c = unit(g, 48),
        target = unit(g, 28, 0, 1);
      target.hp = 3;
      hexExecute(g, { kind: "draw", owner: 0, skip: true });
      assert(c.supply === 1, "Supply accrues even on skipped opening draw phase");
      hexExecute(g, { kind: "draw", owner: 1 });
      assert(c.supply === 1, "Enemy draw cannot accrue Supply");
      hexDamage(g, [{ target: c.uid, amount: 99 }]);
      settle(g);
      assert(target.hp === 4, "Destroyed Stripetail heals its Supply");
    }
    {
      const g = fresh(),
        c = unit(g, 50);
      hexDamage(g, [{ target: c.uid, amount: 99 }]);
      settle(g);
      const summoned = g.players[0].board.filter(Boolean)[0];
      assert(summoned?.id === id(48) && hexHasType(summoned, "Summon"), "Oak summons Stripetail");
      assert(g.players[0].losses === 1, "Oak counts as one death");
      hexDamage(g, [{ target: summoned.uid, amount: 99 }]);
      settle(g);
      assert(
        g.players[0].losses === 1 && !g.players[0].discard.includes(summoned),
        "Summon is removed without a loss",
      );
    }
    {
      const g = fresh(),
        c = unit(g, 54),
        target = unit(g, 28, 1);
      hexDamage(g, [{ target: target.uid, amount: 3, source: c, combat: true }]);
      settle(g);
      assert(
        hexStats(g, target).attack === -1 || hexStats(g, target).attack === 0,
        "Attack cannot become useful from a penalty",
      );
      const victim = unit(g, 32, 1, 1);
      hexDamage(g, [{ target: victim.uid, amount: 1, source: c, combat: true }]);
      settle(g);
      assert(hexStats(g, victim).attack === 2, "Farmhand reduces damaged creature Attack");
    }
    return { checks };
  }
  function match(seed) {
    Hex.dispatch({ op: "new", seed });
    const g = Hex.dispatch({ op: "save" }).game;
    hexCallCoin(g, "heads");
    hexChooseFirst(g, g.coin.winner);
    hexKeep(g);
    const seen = new Set();
    for (let steps = 0; steps < 700 && g.winner === null; steps++) {
      for (const p of g.players)
        for (const c of [...p.hand, ...p.board, ...p.discard].filter(Boolean)) seen.add(c.id);
      const side = g.choice?.player ?? g.stack.at(-1)?.priority ?? g.active;
      if (!hexAscendedStep(g, side)) throw Error("AI stalled in " + g.phase);
      if (steps === 699) throw Error("Match exceeded step limit");
    }
    assert(g.winner !== null, "Practice reaches a result");
    return { seed, winner: g.winner, turn: g.turn, seen: [...seen] };
  }
  return { regressions, match };
})();
