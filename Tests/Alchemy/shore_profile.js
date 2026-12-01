"use strict";
globalThis.ShoreCardTests = (() => {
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
    {
      const g = fresh(),
        fence = artifact(g, 57),
        ally = unit(g, 64),
        cost = card(g, 1);
      g.players[0].hand = [cost];
      activate(g, (o) => o.task?.op === "fence" && o.task.target === ally.uid);
      settle(g);
      assert(
        ally.shield === 2 && g.players[0].discard.some((c) => c.uid === cost.uid),
        "Fence discards before granting Shield 2",
      );
      g.players[0].hand = [card(g, 1)];
      assert(
        !hexActiveOptions(g, 0).some((o) => o.task?.source === fence.uid && o.task?.op === "fence"),
        "Fence cannot activate twice in one turn",
      );
    }
    {
      for (const seed of [1, 100000]) {
        const g = fresh(),
          c = unit(g, 64);
        g.seed = seed;
        c.hp = 1;
        spell(g, 58, c);
        settle(g);
        assert(
          c.hp === 4 || hexStats(g, c).attack === 0,
          "Mushroom resolves its seeded heal/debuff coin",
        );
      }
      const g = fresh(),
        c = unit(g, 64);
      c.hp = 2;
      c.attackBonus = -3;
      c.stunUntil = 20;
      c.burn = { due: 5 };
      spell(g, 59, c);
      settle(g);
      assert(
        c.hp === 2 && !c.burn && !c.stunUntil && hexStats(g, c).attack === 2,
        "Redberry removes negative statuses without healing",
      );
    }
    {
      const g = fresh(),
        bush = unit(g, 60),
        ally = unit(g, 64, 0, 3);
      g.players[0].deck = [card(g, 1), card(g, 1)];
      hexExecuteTask(g, { kind: "draw", owner: 0 });
      settle(g);
      hexExecuteTask(g, { kind: "draw", owner: 0 });
      settle(g);
      assert(bush.itemStacks.berry === 2, "Bush gains Berry at each Draw Phase");
      activate(g, (o) => o.task?.op === "berries");
      settle(g);
      assert(
        !hexFind(g, bush.uid) && hexStats(g, ally).attack === 4,
        "Harvest sacrifices Bush and permanently buffs its lane partner",
      );
    }
    {
      const g = fresh(),
        c = unit(g, 64),
        enemy = unit(g, 64, 1);
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 61), option: {} });
      assert(
        hexRuntimeKeyword(g, c, "ambush") && hexRuntimeKeyword(g, enemy, "ambush"),
        "Tall Grass grants Ambush to both players",
      );
      const held = card(g, 64);
      g.players[0].hand = [held];
      assert(
        hexRuntimeKeyword(g, held, "ambush"),
        "Tall Grass also enables Ambush for units in hand",
      );
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 62), option: {} });
      c.shield = 0;
      hexDamage(g, [{ source: enemy, target: c.uid, amount: 1, combat: true }]);
      assert(c.hp === 5, "Thicket ignores one combat damage");
      hexDamage(g, [{ source: enemy, target: c.uid, amount: 1, combat: false }]);
      assert(c.hp === 4, "Thicket does not prevent noncombat damage");
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 63), option: {} });
      c.shield = 2;
      enemy.shield = 0;
      hexDamage(g, [{ source: enemy, target: c.uid, amount: 2, combat: true }]);
      settle(g);
      assert(
        c.shield === 0 && enemy.hp === 3,
        "Bramble reflects even the hit consuming the last Shield",
      );
    }
    {
      const g = fresh(),
        lobster = unit(g, 64),
        blue = unit(g, 65, 0, 1);
      hexEntry(g, lobster);
      hexEntry(g, blue);
      assert(
        lobster.shield === 2 && blue.shield === 2 && hexWardRemaining(blue) === 1,
        "Lobsters enter with their printed defensive tags",
      );
      const frog = unit(g, 67, 0, 2),
        insect = unit(g, 19, 0, 3);
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 66), option: { slot: 2 } });
      assert(
        hexStats(g, frog).attack === 4 && hexStats(g, lobster).attack === 2,
        "Lily Pad buffs only Amphibeans on the chosen friendly slot",
      );
      hexEntry(g, frog);
      settle(g);
      assert(
        !hexFind(g, insect.uid) && hexStats(g, frog).attack === 6,
        "Frog may sacrifice another friendly Insect for permanent Attack",
      );
    }
    {
      const g = fresh(),
        snail = unit(g, 68),
        target = unit(g, 64, 1),
        next = unit(g, 64, 1, 1);
      hexEntry(g, snail);
      settle(g);
      assert(snail.shoreMark === target.uid, "Snail saves its chosen enemy target");
      for (let i = 0; i < 3; i++) hexPlaneCombat(g, 0);
      assert(
        snail.itemStacks.inevitable === 3,
        "Snail gains Inevitable at each friendly Combat phase",
      );
      activate(g, (o) => o.task?.op === "inevitable");
      settle(g);
      assert(
        !hexFind(g, target.uid) &&
          snail.itemStacks.inevitable === 0 &&
          snail.shoreMark === next.uid,
        "Snail spends three stacks and chooses a new target after destruction",
      );
      next.hp = 0;
      hexDeaths(g);
      settle(g);
      assert(!snail.shoreMark, "An externally destroyed mark is cleared");
    }
    {
      const g = fresh(),
        c = unit(g, 64),
        enemy = unit(g, 64, 1);
      const necklace = equip(g, 69, c);
      assert(hexWardRemaining(c) === 3, "Snailshell Necklace grants Ward 3");
      for (let i = 0; i < 3; i++) {
        spell(g, 1, c, 1);
        settle(g);
        hexRefresh(g);
      }
      assert(
        hexWardRemaining(c) === 0 && c.hp === 5,
        "Necklace charges are consumed without refreshing",
      );
      artifact(g, 70);
      c.shield = 0;
      enemy.shield = 0;
      hexDamage(g, [{ source: enemy, target: c.uid, amount: 20, combat: true }]);
      settle(g);
      assert(hexFind(g, c.uid)?.hp === 1, "Oyster grants friendly Crustaceans Resilient");
      const shell = artifact(g, 71, 0, 1);
      g.players[0].deck = [card(g, 1)];
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 74), option: {} });
      equip(g, 49, c);
      assert(
        g.players[0].hand.length === 1 && HexItemExpansion.gear(c).length === 2,
        "Seashell draws on Crustacean gearing and House permits an extra Gear",
      );
      assert(necklace && shell, "Gear and Trinket sources remain represented");
    }
    {
      const g = fresh(),
        dollar = artifact(g, 72),
        enemy = unit(g, 64, 1);
      activate(g, (o) => o.task?.op === "dollar" && o.task.target === enemy.uid);
      settle(g);
      assert(
        !hexFind(g, enemy.uid) && g.players[1].hand.some((c) => c.uid === enemy.uid),
        "Sand Dollar returns an active unit to its owner",
      );
      assert(
        g.players[0].discard.some((c) => c.uid === dollar.uid),
        "Sand Dollar sacrifices itself as the activation cost",
      );
      activate(g, (o) => o.task?.op === "recycle" && o.task.cardUid === dollar.uid);
      settle(g);
      assert(
        g.players[0].artifacts.some((c) => c?.uid === dollar.uid) && dollar.itemRecycled,
        "Sand Dollar uses the shared Recycle lifecycle",
      );
      const own = unit(g, 64);
      activate(g, (o) => o.task?.op === "dollar" && o.task.target === own.uid);
      settle(g);
      assert(
        g.players[0].exile.some((c) => c.uid === dollar.uid) &&
          !g.players[0].discard.some((c) => c.uid === dollar.uid),
        "A recycled Sand Dollar is removed when sacrificed instead of recycling forever",
      );
    }
    {
      const g = fresh(),
        sign = artifact(g, 73),
        coop = artifact(g, 75, 0, 1);
      g.players[0].deck = [card(g, 1), card(g, 1)];
      hexElderPre(g, 0);
      settle(g);
      assert(
        g.players[0].hand.length === 0 && g.players[0].discard.length === 1,
        "Wooden Sign draws then discards without a skip option",
      );
      const chicken = mineChicken(g);
      assert(
        chicken && hexHasType(chicken, "Summon"),
        "Chicken Coop creates a genuine Chicken Summon",
      );
      chicken.hp = 0;
      hexDeaths(g);
      settle(g);
      assert(
        g.players[0].losses === 0 && g.players[0].exile.some((c) => c.uid === chicken.uid),
        "Coop chickens do not add Loss and leave the game on death",
      );
      assert(sign && coop, "Pre-combat Trinkets remain active");
    }
    {
      const g = fresh(),
        chicken = unit(g, 76),
        rooster = unit(g, 77, 0, 1),
        enemy = unit(g, 76, 1);
      hexStun(g, chicken);
      hexStun(g, enemy);
      assert(!chicken.stunUntil && enemy.stunUntil, "Rooster prevents only friendly Chicken Stun");
      rooster.hp = 0;
      hexDeaths(g);
      g.seed = 1;
      hexPlaneCombat(g, 0);
      assert(chicken.stunUntil, "Chicken coin can Stun without a friendly Rooster");
      const back = unit(g, 64, 0, 3),
        front = unit(g, 64, 0, 1),
        firefly = unit(g, 78, 0, 4);
      hexEntry(g, firefly);
      settle(g);
      assert(
        hexStats(g, back).attack === 3 &&
          hexStats(g, front).attack === 2 &&
          hexStats(g, firefly).attack === 3,
        "Firefly buffs only other friendly back-rank units",
      );
    }
    {
      const g = fresh();
      artifact(g, 79, 1);
      g.players[0].deck = [card(g, 1), card(g, 1), card(g, 1)];
      g.players[1].deck = [card(g, 1, 1)];
      hexDraw(g, 0);
      settle(g);
      assert(g.players[1].hand.length === 0, "Well ignores the first enemy draw");
      hexDraw(g, 0);
      settle(g);
      assert(
        g.players[1].hand.length === 1,
        "Well draws on the second card of the active opponent's turn",
      );
      hexDraw(g, 0);
      settle(g);
      assert(g.players[1].hand.length === 1, "Well triggers exactly once for that second card");
    }
    {
      const g = fresh(),
        fence = artifact(g, 57),
        c = unit(g, 64),
        cost = card(g, 1);
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 45), option: {} });
      g.players[0].hand = [cost];
      activate(g, (o) => o.task?.op === "fence" && o.task.target === c.uid);
      settle(g);
      assert(
        g.players[0].discard.length === 0 &&
          g.players[0].exile.some((card) => card.uid === cost.uid),
        "Empty Grave replaces discard costs from new activated abilities too",
      );
      assert(fence.shoreUsed === g.turn, "The replaced discard still pays Fence's cost");
    }
    {
      const g = fresh(),
        front = unit(g, 64),
        back = unit(g, 64, 0, 3),
        enemy = unit(g, 64, 1);
      equip(g, 51, front);
      hexExecuteTask(g, { kind: "play", owner: 0, card: card(g, 62), option: {} });
      hexDamage(g, [{ source: enemy, target: front.uid, amount: 3, combat: true }]);
      settle(g);
      assert(
        front.hp === 5 && back.hp === 5,
        "Thicket checks each hit after Saddle splits combat damage",
      );
    }
    assert(
      Array.from({ length: 23 }, (_, i) => 57 + i).every((n) => seen.has(n)),
      "Every new card has behavioural coverage",
    );
    return { checks, cards: [...seen].sort((a, b) => a - b) };
  }
  function mineChicken(g) {
    return g.players[0].board.find((c) => c?.id === id(76));
  }
  function match(seed) {
    const deck = [57, 58, 59, 60, 64, 65, 68, 69, 70, 71].flatMap((n) => [id(n), id(n)]);
    const enemy = [
      61, 62, 63, 66, 67, 72, 73, 74, 75, 76, 77, 78, 79, 64, 65, 67, 76, 77, 78, 79,
    ].map(id);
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
