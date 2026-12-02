(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  Object.assign(g, {
    phase: "pre",
    turn: 1,
    active: 0,
    coin: null,
    tasks: [],
    stack: [],
    choice: null,
  });
  for (const p of g.players)
    Object.assign(p, {
      hand: [],
      planePlayed: false,
      board: Array(6).fill(null),
      planes: Array.from({ length: 6 }, () => hexPlane(["Earth"], 0)),
    });
  function card(id, owner = 0) {
    return { id, owner, originalOwner: owner, uid: "hc-" + ++g.serial, spent: {} };
  }
  for (const side of [0, 1]) {
    hexExecute(g, { kind: "play", owner: side, card: card("LT-006", side), option: { slot: 0 } });
    hexPump(g);
  }
  g.players[0].hand = ["FD-022", "FD-023", "FD-024", "SA-002"].map((id) => card(id));
})();
